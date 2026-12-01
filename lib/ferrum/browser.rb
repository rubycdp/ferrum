# frozen_string_literal: true

require "base64"
require "forwardable"
require "ferrum/page"
require "ferrum/worker"
require "ferrum/client"
require "ferrum/contexts"
require "ferrum/browser/xvfb"
require "ferrum/browser/options"
require "ferrum/browser/process"
require "ferrum/browser/binary"
require "ferrum/browser/version_info"

module Ferrum
  #
  # The main entry point of the library. Instantiating it spawns (or connects
  # to) a browser process and opens a CDP connection to it, exposing a single
  # default {Page} that most of the top-level methods (`go_to`, `at_css`,
  # `screenshot`, etc.) are delegated to for convenience.
  #
  # @note A `Browser` can host multiple {Context}s (like incognito profiles)
  #   and multiple {Page}s within each of them, reachable through {#contexts}
  #   and {#create_page}.
  #
  class Browser
    extend Forwardable

    RESET_DEPRECATED = "browser.reset will be removed in Ferrum 1.0. Use browser.contexts.reset instead."

    delegate %i[default_context] => :contexts
    delegate %i[targets create_target page pages await_page await_page! workers service_workers
                attach_target close_target cookies downloads] => :default_context
    delegate %i[go_to go_to! back back! forward forward! refresh refresh! stop
                await_navigation await_navigation! await_download await_download! wait_until wait_until!
                at_css at_xpath css xpath wait_css wait_css! wait_xpath wait_xpath!
                url title html doctype content=
                headers network console accessibility tracing
                mouse keyboard
                screenshot pdf mhtml viewport_size device_pixel_ratio document_size
                start_screencast stop_screencast
                frames frame_by main_frame
                evaluate evaluate_handle execute isolated_world
                add_script_tag add_style_tag bypass_csp=
                evaluate_on_new_document remove_script_on_new_document
                on off position position= window_bounds window_bounds= activate
                playback_rate playback_rate=
                javascript= javascript? set_viewport resize] => :page

    attr_reader :client, :process, :contexts, :options

    delegate %i[timeout timeout= base_url base_url= default_user_agent default_user_agent= init_scripts
                add_init_script extensions add_extension on_page] => :options

    #
    # Initializes the browser.
    #
    # @param [Hash{Symbol => Object}, nil] options
    #   Additional browser options.
    #
    # @option options [Boolean] :headless (true)
    #   Set browser as headless or not.
    #
    # @option options [Boolean] :incognito (true)
    #   Create an incognito profile for the browser startup window.
    #
    # @option options [Boolean] :dockerize (false)
    #   Add CLI flags to a browser to run in a container.
    #
    # @option options [Boolean] :xvfb (false)
    #   Run browser in a virtual framebuffer.
    #
    # @option options [(Integer, Integer)] :window_size ([1024, 768])
    #   The size of the browser window, `[width, height]`. It's the outer window, so the viewport is smaller by
    #   Chrome's toolbars, use {Page#resize} for an exact viewport. With `:xvfb` it's the virtual screen size too.
    #   Only applies to a Chrome that Ferrum starts.
    #
    # @option options [Array<String, Hash>] :init_scripts
    #   Paths to JS files or JS source code to run in every page and iframe before their own scripts, e.g.
    #   `["/path/to/script.js", { source: "window.secret = 'top'" }]`.
    #
    # @option options [Array<String, Hash>] :extensions
    #   Deprecated, use `:init_scripts`.
    #
    # @option options [#puts, Logger] :logger
    #   When present, debug output is written to this object, see {Log}.
    #
    # @option options [Integer, Float] :slowmo
    #   Set a delay in seconds to wait before sending a command.
    #   Useful companion of a headless option, so that you have time to see
    #   changes.
    #
    # @option options [Numeric] :timeout (5)
    #   How long a call waits for the browser, in seconds: navigations, JS evaluation, DOM queries, dispatching
    #   input, etc. `go_to`, `refresh` and `await_navigation` wait for the page to load within it. A call that
    #   only sends commands waits for the browser's answer. A call that runs out raises {TimeoutError}.
    #   `FERRUM_DEFAULT_TIMEOUT` sets the default. Pass `timeout:` to `go_to`, `refresh` or `await_navigation` to
    #   change it for one call, or wrap calls in {Deadline.within} to bound them together.
    #
    # @option options [String] :browser_path
    #   Path to Chrome binary, you can also set ENV variable as
    #   `BROWSER_PATH=some/path/chrome bundle exec rspec`.
    #
    # @option options [Hash] :browser_options
    #   Additional command line options, [see them all](https://peter.sh/experiments/chromium-command-line-switches/)
    #   e.g. `{ "ignore-certificate-errors" => nil }`
    #
    # @option options [Boolean] :ignore_default_browser_options
    #   Ferrum has a number of default options it passes to the browser,
    #   if you set this to `true` then only options you put in
    #   `:browser_options` will be passed to the browser, except required ones
    #   of course.
    #
    # @option options [Integer] :port
    #   Remote debugging port for headless Chrome.
    #
    # @option options [String] :host
    #   Remote debugging address for headless Chrome.
    #
    # @option options [String] :url
    #   URL for a running instance of Chrome. If this is set, a browser process
    #   will not be spawned.
    #
    # @option options [Integer] :process_timeout
    #   How long to wait for the Chrome process to respond on startup, or to
    #   connect to the browser at `:url` or `:ws_url`.
    #
    # @option options [Integer] :ws_max_receive_size
    #   How big messages to accept from Chrome over the web socket, in bytes.
    #   Defaults to 64MB. Incoming messages larger this will cause a
    #   {Ferrum::DeadBrowserError}.
    #
    # @option options [OpenSSL::SSL::SSLContext] :ssl_context
    #   TLS settings for connecting to the browser at an `https` `:url` or a
    #   `wss` `:ws_url`. By default the certificate and the host name are
    #   verified against the system's trusted certificates. Pass a context
    #   that trusts your own certificate, or one with `verify_mode`
    #   `OpenSSL::SSL::VERIFY_NONE` to skip verification.
    #
    # @option options [Hash] :proxy
    #   Specify proxy settings, [read more](https://docs.rubycdp.com/docs/ferrum/proxy).
    #
    # @option options [String] :save_path
    #   Path to save attachments with [Content-Disposition](https://developer.mozilla.org/en-US/docs/Web/HTTP/Headers/Content-Disposition)
    #   header.
    #
    # @option options [Hash] :env
    #   Environment variables you'd like to pass through to the process.
    #
    def initialize(options = nil)
      @options = Options.new(options)
      @client = @process = @contexts = nil

      start
    end

    #
    # Creates a new page.
    #
    # @param [Boolean] new_context
    #   Whether to create a page in a new context or not.
    #
    # @param [Boolean] new_window
    #   Whether to open the page in a window of its own instead of a tab.
    #
    # @param [Hash] proxy
    #   Whether to use proxy for a page. The page will be created in a new context if so.
    #
    # @return [Ferrum::Page]
    #   Created page.
    #
    # @raise [TimeoutError]
    #
    def create_page(new_context: false, new_window: false, proxy: nil)
      page = if new_context || proxy
               params = {}

               if proxy
                 options.validate_proxy(proxy)
                 params.merge!(proxyServer: "#{proxy[:host]}:#{proxy[:port]}")
                 params.merge!(proxyBypassList: proxy[:bypass]) if proxy[:bypass]
               end

               context = contexts.create(**params)
               context.create_page(new_window: new_window, proxy: proxy)
             else
               default_context.create_page(new_window: new_window)
             end

      block_given? ? yield(page) : page
    ensure
      if block_given?
        page&.close
        context&.dispose if new_context
      end
    end

    #
    # Closes browser tabs opened by the `Browser` instance.
    #
    # @deprecated Use {Contexts#reset} via `browser.contexts.reset`.
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    def reset
      Utils::Deprecate.warn(RESET_DEPRECATED, user_code: true)
      contexts.reset
      nil
    end

    #
    # Restarts the browser process, keeping the same options.
    #
    def restart
      quit
      start
    end

    #
    # Closes the client connection and terminates the browser process Ferrum
    # launched. A remote browser, connected to with `:url` or `:ws_url`, is
    # only disconnected from and keeps running; see {#close} to shut it down.
    # Also stops a browser left running by {#disconnect}.
    #
    # @param [Boolean] wait
    #   Whether to block until the process is confirmed dead and its user
    #   data directory removed (the default), or return immediately and run
    #   that cleanup on a background thread instead. See {Process#stop}.
    #
    # @return [Thread, nil]
    #   The background cleanup thread when `wait: false`, `nil` otherwise.
    #
    def quit(wait: true)
      return if @client.nil? && @process.nil?

      begin
        disconnect
      ensure
        thread = @process&.stop(wait: wait)
        @process = nil
      end
      thread
    end

    #
    # Shuts the browser down for good: asks it to exit with {#close}, closes
    # the connection and, for a browser Ferrum launched, lets the process
    # exit on its own before killing it and removing its user data
    # directory. Unlike {#quit}, it also shuts down a remote browser,
    # connected to with `:url` or `:ws_url`.
    #
    # @param (see #quit)
    #
    # @return [Thread, nil]
    #   The background cleanup thread when `wait: false`, `nil` otherwise.
    #
    # @raise [TimeoutError]
    #   When the browser doesn't answer `Browser.close`, e.g. it hangs. A
    #   launched browser is killed before the error is raised, a remote one
    #   is left as it is.
    #
    def shutdown(wait: true)
      return if @client.nil? && @process.nil?

      begin
        close_browser if @client
      ensure
        begin
          disconnect
        ensure
          thread = @process&.stop(wait: wait, grace: Process::Killer::KILL_TIMEOUT)
          @process = nil
        end
      end
      thread
    end

    #
    # Closes the client connection, leaving the browser running, whether
    # Ferrum launched it or connected to it. A launched browser stays
    # reachable through {#process}, so it can be stopped later with
    # `browser.process.stop` or {#quit}.
    #
    # @return [nil]
    #
    # @example Shut a launched browser down gracefully
    #   browser.close
    #   browser.disconnect
    #   browser.process.stop
    #
    def disconnect
      return unless @client

      begin
        @client.close
      ensure
        @client = @contexts = nil
      end
      nil
    end

    #
    # Crashes browser.
    #
    def crash
      command("Browser.crash")
    end

    #
    # Shuts the browser down gracefully with the CDP `Browser.close` command,
    # a remote browser included. Only the browser exits: the connection and a
    # launched process are still to be cleaned up, with {#disconnect} and
    # `browser.process.stop`, or with {#quit}.
    #
    # @return [nil]
    #
    def close
      command("Browser.close")
      nil
    end

    #
    # Sends a CDP command to the browser itself, not to the default page like
    # most other `Browser` methods, {#on} included. Use `page.command` for page
    # domains such as `Page`, `Runtime` or `DOM`.
    #
    # @param [String] method
    #   The CDP method name, e.g. `"Browser.getVersion"`.
    #
    # @param [Numeric, Deadline, nil] timeout
    #   How long to wait for the response, the browser's `timeout` by default.
    #
    # @param [Hash] params
    #   The command's parameters.
    #
    # @return [Hash]
    #   The command's result.
    #
    # @raise [TimeoutError]
    #
    def command(method, timeout: nil, **params)
      client.command(method, timeout: timeout || self.timeout, **params)
    end

    #
    # Gets the version information from the browser.
    #
    # @return [VersionInfo]
    #
    # @raise [TimeoutError]
    #
    # @since 0.13
    #
    def version
      VersionInfo.new(command("Browser.getVersion"))
    end

    #
    # Opens headless session in the browser devtools frontend.
    #
    # @return [void]
    #
    # @since 0.16
    #
    def debug(bind = nil)
      ::Process.spawn(process.path, debug_url)

      bind ||= binding
      if bind.respond_to?(:pry)
        Pry.start(bind)
      else
        bind.irb
      end
    end

    private

    def close_browser
      close
    rescue DeadBrowserError
      nil
    end

    def start
      Utils::ElapsedTime.start
      @process = Process.new(options)
      started = false

      begin
        @process.start

        @client = Client.new(@process.ws_url, options)
        @options.default_user_agent = version.user_agent
        @contexts = Contexts.new(@client)
        started = true
      ensure
        unless started
          begin
            @client&.close
          ensure
            @process.stop
          end
        end
      end
    end

    def debug_url
      response = JSON.parse(Net::HTTP.get(URI(build_remote_debug_url(path: "/json"))))

      devtools_frontend_path = response[0]&.[]("devtoolsFrontendUrl")
      raise Error, "Could not generate debug url for remote debugging session" unless devtools_frontend_path

      build_remote_debug_url(path: devtools_frontend_path)
    end

    def build_remote_debug_url(path:)
      return path if Addressable::URI.parse(path).absolute?

      "http://#{process.host}:#{process.port}#{path}"
    end
  end
end
