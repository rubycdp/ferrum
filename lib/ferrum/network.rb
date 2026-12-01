# frozen_string_literal: true

require "ferrum/network/exchange"
require "ferrum/network/intercepted_request"
require "ferrum/network/auth_request"
require "ferrum/network/error"
require "ferrum/network/request"
require "ferrum/network/response"

module Ferrum
  #
  # Tracks a page's network activity, exposing it as a list of {#traffic}
  # {Network::Exchange}s built from the underlying CDP `Network.*` events.
  # Also provides request interception/authorization (`intercept`,
  # `authorize`, `blacklist=`/`whitelist=`) and network condition emulation
  # (`throttle`, `offline=`), and user agent, language
  # platform and client hints emulation (`emulate`).
  #
  class Network
    WAIT_INTERVAL = 0.05
    CLEAR_TYPE = %i[traffic cache].freeze
    CLEAR_DEPRECATED = "network.clear will be removed in Ferrum 1.0. Use network.clear_traffic or " \
                       "network.clear_cache instead."
    EMULATE_KEYS = %i[user_agent accept_language platform metadata].freeze
    METADATA_REQUIRED = %i[platform platform_version architecture model mobile].freeze
    METADATA_OPTIONAL = %i[brands full_version_list full_version bitness wow64 form_factors].freeze
    AUTHORIZE_TYPE = %i[server proxy].freeze
    REQUEST_STAGES = %i[Request Response].freeze
    RESOURCE_TYPES = %i[Document Stylesheet Image Media Font Script TextTrack
                        XHR Fetch Prefetch EventSource WebSocket Manifest
                        SignedExchange Ping CSPViolationReport Preflight Other].freeze
    AUTHORIZE_TYPE_WRONG = ":type should be #{AUTHORIZE_TYPE.map(&:inspect).join(' | ')}".freeze
    ALLOWED_CONNECTION_TYPE = %w[none cellular2g cellular3g cellular4g bluetooth ethernet wifi wimax other].freeze

    # Network traffic.
    #
    # @return [Array<Exchange>]
    #   Returns all information about network traffic as {Exchange}
    #   instance which in general is a wrapper around `request`, `response` and
    #   `error`.
    #
    # @example
    #   browser.go_to("https://github.com/")
    #   browser.network.traffic # => [#<Ferrum::Network::Exchange, ...]
    #   browser.network.clear_traffic
    attr_reader :traffic

    def initialize(page)
      @page = page
      @traffic = []
      @exchange = nil
      @blacklist = nil
      @whitelist = nil
      @overrides = {}
      @mutex = Mutex.new
      @fetch_patterns = nil
      @handle_auth_requests = false
    end

    #
    # Polls {#idle?} until the network is idle.
    #
    # @param [Integer] connections
    #   How many connections may still be pending.
    #
    # @param [Numeric, Deadline, nil] timeout
    #   How long to keep trying, the page's `timeout` by default.
    #
    # @param [Numeric] interval
    #   Seconds to sleep between the attempts.
    #
    # @return [true, nil]
    #   `nil` when the network doesn't go idle in time.
    #
    # @example
    #   browser.go_to("https://example.com/")
    #   browser.at_xpath("//a[text() = 'No UI changes button']").click
    #   browser.network.wait_idle # => true
    #
    def wait_idle(connections: 0, timeout: nil, interval: WAIT_INTERVAL)
      Utils::Poll.call(timeout || @page.timeout, interval) { idle?(connections: connections) || nil }
    end

    #
    # Same as {#wait_idle}, but raises if the network doesn't go idle in time.
    #
    # @param [Hash] options
    #   The options of {#wait_idle}.
    #
    # @return [true]
    #
    # @raise [TimeoutError]
    #   If the network doesn't go idle in time.
    #
    def wait_idle!(**options)
      wait_idle(**options) || raise(TimeoutError)
    end

    #
    # Whether the network is idle, i.e. no more than `connections`
    # connections are still pending.
    #
    # @param [Integer] connections
    #   How many connections may still be pending.
    #
    # @return [Boolean]
    #
    def idle?(connections: 0)
      pending_connections <= connections
    end

    #
    # Total number of network connections seen since the traffic was last
    # cleared.
    #
    # @return [Integer]
    #
    def total_connections
      @traffic.size
    end

    #
    # Number of network connections that have finished, i.e. were blocked, got
    # a loaded response, errored, or are otherwise no longer pending.
    #
    # @return [Integer]
    #
    def finished_connections
      @traffic.count(&:finished?)
    end

    #
    # Number of network connections that are still pending, i.e. haven't
    # finished yet.
    #
    # @return [Integer]
    #
    def pending_connections
      total_connections - finished_connections
    end

    #
    # Page request of the main frame.
    #
    # @return [Request, nil]
    #
    # @example
    #   browser.go_to("https://github.com/")
    #   browser.network.request # => #<Ferrum::Network::Request...
    #
    def request
      @exchange&.request
    end

    #
    # Page response of the main frame.
    #
    # @return [Response, nil]
    #
    # @example
    #   browser.go_to("https://github.com/")
    #   browser.network.response # => #<Ferrum::Network::Response...
    #
    def response
      @exchange&.response
    end

    #
    # Contains the status code of the main page response (e.g., 200 for a
    # success). This is just a shortcut for `response.status`.
    #
    # @return [Integer, nil]
    #
    # @example
    #   browser.go_to("https://github.com/")
    #   browser.network.status # => 200
    #
    def status
      response&.status
    end

    #
    # Clear browser's cache or collected traffic.
    #
    # @deprecated Use {#clear_traffic} or {#clear_cache}.
    #
    # @param [:traffic, :cache] type
    #   The type of traffic to clear.
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    def clear(type)
      raise ArgumentError, ":type should be #{CLEAR_TYPE.map(&:inspect).join(' | ')}" unless CLEAR_TYPE.include?(type)

      Utils::Deprecate.warn(CLEAR_DEPRECATED, user_code: true)
      type == :traffic ? clear_traffic : clear_cache
    end

    #
    # Forgets the collected traffic, including the main frame's {#request} and
    # {#response}.
    #
    # @return [nil]
    #
    # @example
    #   browser.go_to("https://github.com/")
    #   browser.network.traffic.size # => 51
    #   browser.network.clear_traffic
    #   browser.network.traffic.size # => 0
    #
    def clear_traffic
      @mutex.synchronize { @traffic.clear }
      @exchange = nil
    end

    #
    # Clears the browser's HTTP cache, for every page, not only this one.
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser.network.clear_cache
    #
    def clear_cache
      @page.command("Network.clearBrowserCache")
      nil
    end

    #
    # Sets a list of patterns for URLs that should be blocked from loading.
    # Aborts any request whose URL matches one of the given patterns, and
    # continues all others. Can't be used together with `whitelist=`.
    #
    # @param [String, Regexp, Array<String, Regexp>] patterns
    #   One or more patterns matched against the request's URL, see
    #   {InterceptedRequest#match?}.
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser.network.blacklist = /jquery/
    #   browser.go_to("https://example.com/")
    #
    def blacklist=(patterns)
      @blacklist = Array(patterns)
      blacklist_subscribe
    end
    alias blocklist= blacklist=

    #
    # Sets a list of patterns for URLs that are the only ones allowed to load.
    # Continues any request whose URL matches one of the given patterns, and
    # aborts all others. Can't be used together with `blacklist=`.
    #
    # @param [String, Regexp, Array<String, Regexp>] patterns
    #   One or more patterns matched against the request's URL, see
    #   {InterceptedRequest#match?}.
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser.network.whitelist = /example/
    #   browser.go_to("https://example.com/")
    #
    def whitelist=(patterns)
      @whitelist = Array(patterns)
      whitelist_subscribe
    end
    alias allowlist= whitelist=

    #
    # Narrows which requests are intercepted. `on(:request)` turns interception
    # on for every request by itself, call this to pause only some of them.
    # The others reach no `on(:request)` or `on(:auth)` callback, {#authorize}
    # and {#blacklist=}/{#whitelist=} included. Once it's on, a request no
    # callback handles is continued.
    #
    # @param [String] pattern
    #   A wildcard URL pattern, `*` matches any characters and `?` a single one.
    #
    # @param [Symbol, nil] resource_type
    #   One of the [resource types](https://chromedevtools.github.io/devtools-protocol/tot/Network#type-ResourceType)
    #
    # @param [Symbol, nil] request_stage
    #   `:Request` to pause before the request is sent, `:Response` once its response headers arrive.
    #
    # @param [Boolean] handle_auth_requests
    #   Whether to pause on auth challenges too, so `on(:auth)` and {#authorize} can answer them.
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser = Ferrum::Browser.new
    #   browser.network.intercept(resource_type: :Document)
    #   browser.on(:request) do |request|
    #     if request.match?(/bla-bla/)
    #       request.abort
    #     elsif request.match?(/lorem/)
    #       request.respond(body: "Lorem ipsum")
    #     else
    #       request.continue
    #     end
    #   end
    #   browser.go_to("https://google.com")
    #
    def intercept(pattern: "*", resource_type: nil, request_stage: nil, handle_auth_requests: true)
      pattern = { urlPattern: pattern }

      if resource_type && RESOURCE_TYPES.none?(resource_type.to_sym)
        raise ArgumentError, "Unknown resource type '#{resource_type}' must be #{RESOURCE_TYPES.join(' | ')}"
      end

      if request_stage && REQUEST_STAGES.none?(request_stage.to_sym)
        raise ArgumentError, "Unknown request stage '#{request_stage}' must be #{REQUEST_STAGES.join(' | ')}"
      end

      pattern[:resourceType] = resource_type if resource_type
      pattern[:requestStage] = request_stage if request_stage
      enable_fetch([pattern], handle_auth_requests)
    end

    #
    # Turns request interception on with the defaults unless it's already on,
    # and makes sure it pauses on auth challenges when `auth` is set, keeping
    # the patterns given to {#intercept}.
    #
    # @param [Boolean] auth
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    # @api private
    def ensure_interception(auth: false)
      return if @fetch_patterns && (!auth || @handle_auth_requests)

      enable_fetch(@fetch_patterns || [{ urlPattern: "*" }], true)
    end

    #
    # Sets HTTP Basic-Auth credentials. Chrome only raises auth challenges
    # for the requests {#intercept} lets through, every request by default.
    #
    # @param [String] user
    #   The username to send.
    #
    # @param [String] password
    #   The password to send.
    #
    # @param [:server, :proxy] type
    #   Specifies whether the credentials are for a website or a proxy.
    #
    # @yield [request]
    #   Optional, added as an `on(:request)` callback. Requests no callback
    #   handles are continued.
    #
    # @yieldparam [InterceptedRequest] request
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser.network.authorize(user: "login", password: "pass")
    #   browser.go_to("http://example.com/authenticated")
    #   puts browser.network.status # => 200
    #   puts browser.html # => Welcome, authenticated client
    #
    def authorize(user:, password:, type: :server, &block)
      raise ArgumentError, AUTHORIZE_TYPE_WRONG unless AUTHORIZE_TYPE.include?(type)

      @authorized_ids ||= {}
      @authorized_ids[type] ||= []

      @page.on(:request, &block) if block

      @page.on(:auth) do |request|
        next unless request.auth_challenge?(type)

        response = authorized_response(@authorized_ids[type],
                                       request.id,
                                       user, password)

        @authorized_ids[type] << request.id
        request.continue(authChallengeResponse: response)
      end
    end

    #
    # Subscribes to the CDP events needed to keep track of `traffic`. Called
    # once when the page is initialized.
    #
    # @api private
    def subscribe
      subscribe_request_will_be_sent
      subscribe_response_received
      subscribe_loading_finished
      subscribe_loading_failed
      subscribe_log_entry_added
    end

    #
    # Builds the `authChallengeResponse` sent back to Chrome for an
    # authenticated request, used by `authorize`.
    #
    # @param [Array<String>] ids
    #   Request ids that were already given credentials, to avoid an infinite
    #   retry loop if the credentials are rejected.
    #
    # @param [String] request_id
    #
    # @param [String, nil] username
    #
    # @param [String, nil] password
    #
    # @return [Hash, nil]
    #
    # @api private
    def authorized_response(ids, request_id, username, password)
      if ids.include?(request_id)
        { response: "CancelAuth" }
      elsif username && password
        { response: "ProvideCredentials",
          username: username,
          password: password }
      end
    end

    #
    # Finds the exchanges in `traffic` with the given request id.
    #
    # @param [String] request_id
    #
    # @return [Array<Exchange>]
    #
    # @api private
    def select(request_id)
      @traffic.select { |e| e.id == request_id }
    end

    #
    # Builds a new {Exchange} for the given request id and appends it to
    # `traffic`.
    #
    # @param [String] id
    #
    # @return [Exchange]
    #
    # @api private
    def build_exchange(id)
      Network::Exchange.new(@page, id).tap { |e| @traffic << e }
    end

    # `Network.requestWillBeSent` and `Fetch.requestPaused` are handled on
    # separate threads (see `Concurrency::Dispatcher`), so the "find the existing
    # exchange for this id or build a new one" check has to be atomic,
    # otherwise both threads can race past the `select` before either has
    # appended, and end up building two exchanges for the same request.
    #
    # @api private
    def find_or_build_exchange(id)
      @mutex.synchronize { select(id).last || build_exchange(id) }
    end

    #
    # Slows the page's network down. Each call replaces the previous conditions and turns {#offline=} off, Chrome
    # keeps a single set of them.
    #
    # @param [Integer] latency
    #   Minimum latency from request sent to response headers received (ms).
    #
    # @param [Integer] download
    #   Maximal aggregated download throughput (bytes/sec), `-1` for no limit.
    #
    # @param [Integer] upload
    #   Maximal aggregated upload throughput (bytes/sec), `-1` for no limit.
    #
    # @param [String, nil] connection_type
    #   Connection type if known:
    #   * `"none"`
    #   * `"cellular2g"`
    #   * `"cellular3g"`
    #   * `"cellular4g"`
    #   * `"bluetooth"`
    #   * `"ethernet"`
    #   * `"wifi"`
    #   * `"wimax"`
    #   * `"other"`
    #
    # @return [void]
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser.network.throttle(latency: 300, download: 50_000, connection_type: "cellular2g")
    #   browser.go_to("https://github.com/")
    #
    def throttle(latency: 0, download: -1, upload: -1, connection_type: nil)
      network_conditions(offline: false, latency: latency, download: download, upload: upload,
                         connection_type: connection_type)
      nil
    end

    #
    # Takes the page offline or back online. It replaces the conditions set by {#throttle}, so going back online
    # leaves the network unthrottled, call {#throttle} again to restore them.
    #
    # @param [Boolean] offline
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser.network.offline = true
    #   browser.go_to("https://github.com/")
    #     # => Request to https://github.com/ failed (net::ERR_INTERNET_DISCONNECTED) (Ferrum::StatusError)
    #   browser.network.offline = false
    #
    def offline=(offline)
      network_conditions(offline: offline)
    end

    #
    # Overrides the user agent, the accept language, the platform and the
    # client hints the page reports, both in the request headers and to
    # JavaScript via `navigator`. Chrome replaces the whole override on every
    # call, so the values you don't pass keep their previous ones. Pass `nil`
    # to bring one back to the browser's default.
    #
    # While an override is active Chrome stops sending client hints
    # (`Sec-CH-UA-*` headers and `navigator.userAgentData`) unless you pass
    # `:metadata`. Once every option is back to `nil` the override is removed
    # and Chrome sends them again.
    #
    # Setting the `User-Agent` or `Accept-Language` through {Headers} goes
    # through here too, and the last one set wins.
    #
    # @param [Hash{Symbol => String, Hash, nil}] overrides
    #
    # @option overrides [String, nil] :user_agent
    #   The `User-Agent` header and `navigator.userAgent`.
    #
    # @option overrides [String, nil] :accept_language
    #   The `Accept-Language` header and `navigator.language`.
    #
    # @option overrides [String, nil] :platform
    #   `navigator.platform`, e.g. `"Win32"`.
    #
    # @option overrides [Hash{Symbol => Object}, nil] :metadata
    #   The client hints, needs all of `:platform`, `:platform_version`,
    #   `:architecture`, `:model` and `:mobile`. `:brands` and
    #   `:full_version_list` take an array of `{ brand:, version: }`, and
    #   `:full_version`, `:bitness`, `:wow64` and `:form_factors` are optional
    #   too.
    #
    # @return [nil]
    #
    # @raise [ArgumentError] on any other option, or a `:metadata` that is
    #   missing a key or has an unknown one.
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser.network.emulate(platform: "Win32", accept_language: "de-DE")
    #   browser.go_to("https://github.com/")
    #
    # @example Client hints that match the user agent:
    #   browser.network.emulate(
    #     user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/130.0.0.0 Safari/537.36",
    #     platform: "Win32",
    #     metadata: { platform: "Windows", platform_version: "15.0.0", architecture: "x86", model: "", mobile: false }
    #   )
    #
    def emulate(**overrides)
      unknown = overrides.keys - EMULATE_KEYS
      raise ArgumentError, "unknown keywords: #{unknown.map(&:inspect).join(', ')}" unless unknown.empty?

      validate_metadata(overrides[:metadata]) if overrides[:metadata]

      @overrides.merge!(overrides).compact!
      params = { userAgent: @overrides.empty? ? "" : @overrides[:user_agent] || @page.default_user_agent }
      params[:acceptLanguage] = @overrides[:accept_language] if @overrides[:accept_language]
      params[:platform] = @overrides[:platform] if @overrides[:platform]
      params[:userAgentMetadata] = camelize(@overrides[:metadata]) if @overrides[:metadata]

      @page.command("Network.setUserAgentOverride", **params)
      nil
    end

    #
    # Turns the browser cache on or off for the page's requests.
    #
    # @param [Boolean] enabled
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser.network.cache = false
    #
    def cache=(enabled)
      @page.command("Network.setCacheDisabled", cacheDisabled: !enabled)
    end

    private

    def network_conditions(offline:, latency: 0, download: -1, upload: -1, connection_type: nil)
      params = { offline: offline, latency: latency, downloadThroughput: download, uploadThroughput: upload }
      params[:connectionType] = connection_type if connection_type && ALLOWED_CONNECTION_TYPE.include?(connection_type)
      @page.command("Network.emulateNetworkConditions", **params)
    end

    def validate_metadata(metadata)
      missing = METADATA_REQUIRED - metadata.keys
      raise ArgumentError, "metadata is missing: #{missing.map(&:inspect).join(', ')}" unless missing.empty?

      unknown = metadata.keys - METADATA_REQUIRED - METADATA_OPTIONAL
      raise ArgumentError, "metadata has unknown keys: #{unknown.map(&:inspect).join(', ')}" unless unknown.empty?
    end

    def camelize(value)
      case value
      when Hash then value.to_h { |key, v| [camel_case(key), camelize(v)] }
      when Array then value.map { |v| camelize(v) }
      else value
      end
    end

    def camel_case(key)
      key.to_s.gsub(/_(\w)/) { Regexp.last_match(1).upcase }.to_sym
    end

    def subscribe_request_will_be_sent
      @page.on("Network.requestWillBeSent") do |params|
        request = Network::Request.new(params)

        # On redirects Chrome doesn't change `requestId` and there's no
        # `Network.responseReceived` event for such request. If there's already
        # exchange object with this id then we got redirected and params has
        # `redirectResponse` key which contains the response.
        if params["redirectResponse"] && (previous_exchange = select(request.id).last)
          response = Network::Response.new(@page, params)
          response.loaded = true
          previous_exchange.response = response
        end

        # We can build exchange in two places, here on the event or when request
        # is interrupted. So we have to be careful when to create new one. We
        # create a new exchange only if there's no with such an id or there's, but
        # it's filled with request which means this one is new but has a response
        # for a redirect. So we assign a response from the params to the previous
        # exchange and build a new exchange to assign this request to it.
        exchange = @mutex.synchronize do
          ex = select(request.id).last
          ex.nil? || !ex.blank? ? build_exchange(request.id) : ex
        end
        request.headers.merge!(Hash(exchange.request_extra_info&.dig("headers")))
        exchange.request = request

        if exchange.navigation_request?(@page.main_frame&.id)
          @exchange = exchange
          classify_pending_exchanges(exchange.loader_id)
        end
      end

      @page.on("Network.requestWillBeSentExtraInfo") do |params|
        exchange = find_or_build_exchange(params["requestId"])
        exchange.request_extra_info = params
        exchange.request&.headers&.merge!(params["headers"])
      end
    end

    def subscribe_response_received
      @page.on("Network.responseReceived") do |params|
        exchange = select(params["requestId"]).last
        next unless exchange

        response = Network::Response.new(@page, params)
        exchange.response = response
      end
    end

    def subscribe_loading_finished
      @page.on("Network.loadingFinished") do |params|
        exchange = select(params["requestId"]).last
        next unless exchange

        exchange.unknown = false

        if (response = exchange.response)
          response.loaded = true
          response.body_size = params["encodedDataLength"]
        end
      end
    end

    def subscribe_loading_failed
      @page.on("Network.loadingFailed") do |params|
        exchange = select(params["requestId"]).last
        next unless exchange

        exchange.error ||= Network::Error.new
        exchange.error.id = params["requestId"]
        exchange.error.type = params["type"]
        exchange.error.error_text = params["errorText"]
        exchange.error.monotonic_time = params["timestamp"]
        exchange.error.time ||= failed_at(exchange.request, params["timestamp"])
        exchange.error.canceled = params["canceled"]
      end
    end

    def failed_at(request, timestamp)
      started = request.to_h
      return Time.now unless started["wallTime"] && started["timestamp"] && timestamp

      Time.at(started["wallTime"] + (timestamp - started["timestamp"]))
    end

    def subscribe_log_entry_added
      @page.on("Log.entryAdded") do |params|
        entry = params["entry"] || {}
        if entry["source"] == "network" && entry["level"] == "error"
          exchange = select(entry["networkRequestId"]).last
          next unless exchange

          exchange.error ||= Network::Error.new
          exchange.error.id = entry["networkRequestId"]
          exchange.error.url = entry["url"]
          exchange.error.description = entry["text"]
          exchange.error.timestamp = entry["timestamp"]
        end
      end
    end

    def blacklist_subscribe
      return unless blacklist?
      raise ArgumentError, "You can't use blacklist along with whitelist" if whitelist?

      @blacklist_subscribe ||= begin
        @page.on(:request) do |request|
          if @blacklist.any? { |p| request.match?(p) }
            request.abort
          else
            request.continue
          end
        end

        true
      end
    end

    def whitelist_subscribe
      return unless whitelist?
      raise ArgumentError, "You can't use whitelist along with blacklist" if blacklist?

      @whitelist_subscribe ||= begin
        @page.on(:request) do |request|
          if @whitelist.any? { |p| request.match?(p) }
            request.continue
          else
            request.abort
          end
        end

        true
      end
    end

    def enable_fetch(patterns, handle_auth_requests)
      @page.subscribe_interception
      @page.command("Fetch.enable", patterns: patterns, handleAuthRequests: handle_auth_requests)
      @fetch_patterns = patterns
      @handle_auth_requests = handle_auth_requests
      nil
    end

    def blacklist?
      Array(@blacklist).any?
    end

    def whitelist?
      Array(@whitelist).any?
    end

    # When the main frame navigates Chrome doesn't send `Network.loadingFailed`
    # for pending async requests. Therefore, we mark pending connections as unknown since
    # they are not relevant to the current navigation.
    def classify_pending_exchanges(new_loader_id)
      @traffic.each do |exchange|
        break if exchange.loader_id == new_loader_id
        next unless exchange.pending?

        exchange.unknown = true
      end
    end
  end
end
