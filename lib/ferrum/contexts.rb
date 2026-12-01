# frozen_string_literal: true

require "ferrum/context"

module Ferrum
  #
  # Owns the browser's whole collection of {Context}s, keyed by their
  # `browserContextId`. Subscribes to the CDP `Target.*` events, creates
  # {Context}s and {Target}s as they're discovered/attached, and routes
  # target lifecycle updates (info changed, destroyed, crashed) to the
  # {Context} they belong to.
  #
  class Contexts
    ALLOWED_TARGET_TYPES = %w[page iframe worker shared_worker service_worker].freeze
    RECURSIVE_AUTO_ATTACH_TYPES = %w[page iframe worker shared_worker].freeze

    include Enumerable

    # @api private
    attr_reader :contexts

    def initialize(client)
      @client = client
      @contexts = Concurrent::Map.new
      @manually_attached = Concurrent::Map.new
      @downloads = Concurrent::Map.new
      @default_context = find_implicit_context
      @client.on_close { @contexts.each_value { |c| c.targets.each_value(&:release_waiters) } }
      subscribe
      auto_attach
      discover
    end

    # Marks a target, so the next time we see it attached, we leave its session alone instead of {#detach}ing it.
    # Used by {Context#attach_target} right before it manually attaches to a service worker on the caller's behalf.
    #
    # @api private
    def manually_attached(target_id)
      @manually_attached[target_id] = true
    end

    # The context we work in unless told otherwise: the browser's implicit
    # context when it came up with a startup window (see {#find_implicit_context}),
    # otherwise one of our own, created lazily.
    #
    # @return [Context]
    def default_context
      @default_context ||= create
    end

    # Iterates over the contexts; returns an `Enumerator` if no block is given.
    #
    # @yieldparam [Context] context
    #
    # @return [self, Enumerator]
    def each(&block)
      return enum_for(__method__) unless block

      @contexts.each_value(&block)
      self
    end

    # The context with the given id, if any.
    #
    # @param [String] id
    #
    # @return [Context, nil]
    def [](id)
      @contexts[id]
    end

    # The context that owns the given target, if any.
    #
    # @param [String] target_id
    #
    # @return [Context, nil]
    #
    # @api private
    def find_by(target_id:)
      context = nil
      @contexts.each_value { |c| context = c if c.target?(target_id) }
      context
    end

    # Creates a new browser context (like an incognito profile).
    #
    # @param [Hash] options
    #   Keyword arguments forwarded to `Target.createBrowserContext`.
    #
    # @return [Context]
    #
    # @raise [TimeoutError]
    def create(**options)
      response = @client.command("Target.createBrowserContext", timeout: @client.timeout, **options)
      context_id = response["browserContextId"]
      context = Context.new(@client, self, context_id)
      @contexts[context_id] = context
      prepare_downloads(context)
      context
    end

    # Disposes a browser context and all of its targets. The browser's implicit
    # context is not ours to dispose, see {Context#implicit?}.
    #
    # The context is forgotten even if Chrome fails to dispose it in time: its
    # targets are disconnected by then, and asking again only gets
    # `Disposal of browser context ... is already pending` back.
    #
    # @param [String] context_id
    #
    # @return [nil]
    #
    # @raise [TimeoutError, BrowserError]
    def dispose(context_id)
      context = @contexts[context_id]
      return unless context
      return if context.implicit?

      begin
        @client.command("Target.disposeBrowserContext", timeout: @client.timeout, browserContextId: context.id)
      ensure
        @contexts.delete(context_id)
      end

      nil
    end

    # Disposes every context still known to the browser, closing the pages
    # opened in them. A context that fails to dispose doesn't stop the others
    # from being disposed; the first error is raised once all of them have
    # been tried.
    #
    # @return [void]
    #
    # @raise [TimeoutError, BrowserError]
    #
    # @example
    #   # connect to a long-running Chrome process
    #   browser = Ferrum::Browser.new(url: "http://localhost:9222")
    #   browser.go_to("https://github.com/")
    #
    #   # clean up, lest the tab stays there hanging forever
    #   browser.contexts.reset
    #   browser.quit
    def reset
      error = nil
      context_ids = @client.command("Target.getBrowserContexts", timeout: @client.timeout)["browserContextIds"]
      @default_context = nil if context_ids.include?(@default_context&.id)
      (@contexts.keys & context_ids).each do |id|
        dispose(id)
      rescue BrowserError, TimeoutError => e
        error ||= e
      end
      raise error if error
    end

    # Number of known contexts.
    #
    # @return [Integer]
    def size
      @contexts.size
    end

    private

    def subscribe
      subscribe_attached_target(@client)
      subscribe_target_created
      subscribe_downloads
    end

    # Chrome reports the downloads of every context we set the behavior of
    # on the browser's own session, not on the page's, and tells only the
    # frame that started one.
    def subscribe_downloads
      @client.on("Browser.downloadWillBegin") do |params|
        views = download_views(params["frameId"])
        next if views.empty?

        download = Download.new(params)
        @downloads[download.guid] = [download, views]
        views.each { |v| v.track(download) }
      end

      @client.on("Browser.downloadProgress") do |params|
        download, views = @downloads[params["guid"]]
        next unless download

        download.update(params)
        next unless download.completed? || download.canceled?

        @downloads.delete(download.guid)
        views.each { |v| v.finish(download) }
      end
    end

    # The context and the connected page whose frame started a download. A
    # popup we never connected to reports it on the page that opened it.
    def download_views(frame_id)
      each do |context|
        owner = context.find_target { |t| t.page? && t.connected? && t.page.frame_by(id: frame_id) }
        return [context.downloads, owner.page.downloads] if owner

        popup = context.target(frame_id)
        next unless popup

        opener = context.target(popup.opener_id) if popup.opener_id
        return [context.downloads, (opener.page.downloads if opener&.page? && opener.connected?)].compact
      end
      []
    end

    # Sets the context's download behavior over the browser's session, which
    # outlives every page, so Chrome reports its downloads on it.
    def prepare_downloads(context)
      save_path = @client.options.save_path
      if save_path
        context.downloads.set_behavior(save_path: save_path)
      else
        context.downloads.set_behavior(behavior: :default)
      end
    end

    # Registered once on the top-level client, and again on every page's/
    # worker's own session once we re-arm auto-attach on it.
    def subscribe_attached_target(client)
      client.on("Target.attachedToTarget") do |params|
        info, session_id = params.values_at("targetInfo", "sessionId")
        next detach_untracked(session_id, client) unless ALLOWED_TARGET_TYPES.include?(info["type"])

        context_id = info["browserContextId"]
        add_context(context_id)
        target = @contexts[context_id]&.add_target(session_id: session_id, params: info, attached: true)

        rearm_auto_attach(session_id, info["type"])
        handle_attach(target, session_id, params, client)
      end

      client.on("Target.detachedFromTarget") do |params|
        forget_session(params["targetId"], params["sessionId"])
      end
    end

    def subscribe_target_created
      @client.on("Target.targetCreated") do |params|
        info = params["targetInfo"]
        next unless ALLOWED_TARGET_TYPES.include?(info["type"])

        context_id = info["browserContextId"]
        add_context(context_id)

        if info["type"] == "iframe" && (target = find_frame_owner(context_id, info["targetId"]))
          @contexts[context_id]&.add_target(session_id: target.session_id, params: info)
        else
          @contexts[context_id]&.add_target(params: info)
        end
      end

      @client.on("Target.targetInfoChanged") do |params|
        info = params["targetInfo"]
        next unless ALLOWED_TARGET_TYPES.include?(info["type"])

        context_id, target_id = info.values_at("browserContextId", "targetId")
        @contexts[context_id]&.update_target(target_id, info)
      end

      @client.on("Target.targetDestroyed") do |params|
        context = find_by(target_id: params["targetId"])
        context&.delete_target(params["targetId"])
      end

      @client.on("Target.targetCrashed") do |params|
        context = find_by(target_id: params["targetId"])
        context&.delete_target(params["targetId"])
      end
    end

    def find_frame_owner(context_id, frame_id)
      @contexts[context_id]&.find_target do |target|
        (target.page? || target.iframe?) && target.connected? && target.page.frame_by(id: frame_id)
      end
    end

    def rearm_auto_attach(session_id, type)
      return unless RECURSIVE_AUTO_ATTACH_TYPES.include?(type)

      client = @client.session(session_id)
      client.notify("Target.setAutoAttach", autoAttach: true, waitForDebuggerOnStart: true, flatten: true)
      subscribe_attached_target(client)
    end

    def handle_attach(target, session_id, params, parent)
      return unless target

      if target.service_worker?
        detach_unless_manually_attached(target, session_id, parent)
      elsif target.worker? || target.shared_worker?
        connect_worker(target)
      else
        add_init_scripts_and_resume(session_id, params["waitingForDebugger"])
      end
    end

    # A page or iframe is paused until we resume it, so the init scripts we
    # register now run before any script of its first document. An
    # out-of-process iframe ignores them until the Page domain is enabled.
    def add_init_scripts_and_resume(session_id, waiting)
      scripts = @client.options.init_scripts
      session = @client.session(session_id)
      session.notify("Page.enable") if scripts.any?
      scripts.each do |source|
        session.notify("Page.addScriptToEvaluateOnNewDocument", source: source)
      end
      resume(session_id) if waiting
    end

    # Auto-attach pauses every target it attaches to, including the types
    # we don't track: Chrome's own `browser_ui` targets, for instance. We
    # never resume those, so left alone they stay attached and paused for
    # the lifetime of the browser. Resume them and drop the session.
    def detach_untracked(session_id, parent)
      silent_detach(session_id, parent)
    end

    # Attaching keeps a service worker alive forever, so unless the caller
    # explicitly asked to connect to it (via Context#attach_target), we
    # just resume it and let go.
    def detach_unless_manually_attached(target, session_id, parent)
      return if @manually_attached.delete(target.id)

      forget_session(target.id, session_id)
      silent_detach(session_id, parent)
    end

    # Workers have no events to notify us when they're ready, so we
    # connect right away. Worker#prepare enables the Network domain and
    # only then resumes the debugger itself.
    def connect_worker(target)
      target.worker
    rescue BrowserError, TimeoutError
      nil
    end

    def resume(session_id)
      @client.session(session_id).notify("Runtime.runIfWaitingForDebugger")
    end

    def forget_session(target_id, session_id)
      @client.session(session_id).unsubscribe
      target = find_by(target_id: target_id)&.target(target_id)
      return unless target&.session_id == session_id

      target.session_id = nil
      target.release_waiters
    end

    def silent_detach(session_id, parent)
      Utils::Thread.spawn do
        @client.session(session_id).command("Runtime.runIfWaitingForDebugger", timeout: Client::PROTOCOL_TIMEOUT)
        parent.command("Target.detachFromTarget", timeout: Client::PROTOCOL_TIMEOUT, sessionId: session_id)
      rescue Error
        nil
      end
    end

    def discover
      @client.command("Target.setDiscoverTargets", timeout: Client::PROTOCOL_TIMEOUT, discover: true)
    end

    def auto_attach
      @client.command("Target.setAutoAttach", timeout: Client::PROTOCOL_TIMEOUT, autoAttach: true,
                                              waitForDebuggerOnStart: true, flatten: true)
    end

    def add_context(context_id)
      return if @contexts[context_id]

      @contexts[context_id] = Context.new(@client, self, context_id)
    end

    # The browser's implicit context, the context Chrome uses for its startup window.
    # We register it so events for that window are routed to it.
    # `Target.getBrowserContexts` reports every context created with
    # `Target.createBrowserContext`, ours and those of anyone else driving the same
    # browser, so the context holding targets that it doesn't report is the implicit
    # one. Chrome also reports its id as `defaultBrowserContextId`, but only since
    # 145 and only as an experimental field, so we don't rely on it.
    #
    # Returns nil if the browser has no startup window, which happens when it is
    # launched with `--no-startup-window` (used for `incognito: true`). In that case,
    # we create our own context instead.
    #
    # @return [Context, nil]
    def find_implicit_context
      created_ids = @client.command("Target.getBrowserContexts", timeout: Client::PROTOCOL_TIMEOUT)["browserContextIds"]
      target_infos = @client.command("Target.getTargets", timeout: Client::PROTOCOL_TIMEOUT)["targetInfos"]
      implicit_id = (target_infos.filter_map { |t| t["browserContextId"] } - created_ids).first
      return unless implicit_id

      context = Context.new(@client, self, implicit_id, implicit: true)
      @contexts[implicit_id] = context
      prepare_downloads(context)
      context
    end
  end
end
