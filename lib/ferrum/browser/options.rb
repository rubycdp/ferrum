# frozen_string_literal: true

require "ferrum/log"

module Ferrum
  class Browser
    #
    # Resolves and normalizes the options hash passed to {Browser.new},
    # applying defaults for connection settings (host, port, timeouts),
    # window size, and other launch behavior. Used throughout the browser to
    # look up user-configured settings.
    #
    class Options
      BROWSER_PORT = "0"
      BROWSER_HOST = "127.0.0.1"
      WINDOW_SIZE = [1024, 768].freeze
      BASE_URL_SCHEMES = %w[http https].freeze
      DEFAULT_TIMEOUT = ENV.fetch("FERRUM_DEFAULT_TIMEOUT", 5).to_f
      PROCESS_TIMEOUT = ENV.fetch("FERRUM_PROCESS_TIMEOUT", 10).to_i
      EXTENSIONS_DEPRECATED = "The :extensions option will be removed in Ferrum 1.0. Use :init_scripts instead."
      EXTENSIONS_READER_DEPRECATED = "extensions will be removed in Ferrum 1.0. Use init_scripts instead."
      ADD_EXTENSION_DEPRECATED = "add_extension will be removed in Ferrum 1.0. Use add_init_script instead."

      attr_reader :window_size, :logger, :log, :ws_max_receive_size,
                  :base_url, :slowmo,
                  :url, :ws_url, :env, :process_timeout, :browser_path,
                  :save_path, :proxy, :port, :host, :headless, :incognito, :dockerize, :browser_options,
                  :ignore_default_browser_options, :xvfb, :init_scripts, :ssl_context
      attr_accessor :timeout, :default_user_agent

      def initialize(options = nil)
        @options = Hash(options&.dup)

        @port = @options.fetch(:port, BROWSER_PORT)
        @host = @options.fetch(:host, BROWSER_HOST)
        @timeout = @options.fetch(:timeout, DEFAULT_TIMEOUT)
        @window_size = @options.fetch(:window_size, WINDOW_SIZE)
        @headless = @options.fetch(:headless, true)
        @incognito = @options.fetch(:incognito, true)
        @dockerize = @options.fetch(:dockerize, false)
        @process_timeout = @options.fetch(:process_timeout, PROCESS_TIMEOUT)
        @slowmo = @options[:slowmo].to_f

        @env = @options[:env]
        @xvfb = @options[:xvfb]
        @save_path = @options[:save_path]
        @browser_path = @options[:browser_path]
        @ws_max_receive_size = @options[:ws_max_receive_size]
        @ssl_context = @options[:ssl_context]
        @ignore_default_browser_options = @options[:ignore_default_browser_options]

        @proxy = validate_proxy(@options[:proxy])
        @logger, @log = parse_logger(@options[:logger])
        @base_url = parse_base_url(@options[:base_url]) if @options[:base_url]
        @url = @options[:url].to_s if @options[:url]
        @ws_url = @options[:ws_url].to_s if @options[:ws_url]
        @init_scripts = parse_init_scripts
        @page_handlers = [].freeze

        @options = @options.merge(window_size: @window_size).freeze
        @browser_options = @options.fetch(:browser_options, {}).freeze
      end

      #
      # Sets the base URL relative navigations are resolved against.
      #
      # @param [String] value
      #   An absolute URL including scheme, e.g. `"https://example.com"`.
      #
      # @return [Addressable::URI]
      #
      def base_url=(value)
        @base_url = parse_base_url(value)
      end

      #
      # Adds a script to run in every new document, before the document's own scripts. Applies to pages and
      # iframes attached after the call: pages already open keep the scripts they were attached with.
      #
      # @param [String, Hash] script
      #   A path to a JS file, or `{ source: "..." }`.
      #
      # @return [Array<String>]
      #   JS source code of every init script.
      #
      # @raise [Errno::ENOENT]
      #   If the file doesn't exist.
      #
      # @example
      #   browser.add_init_script("/path/to/stub.js")
      #   browser.add_init_script(source: "window.secret = 'top'")
      #
      def add_init_script(script)
        @init_scripts = [*@init_scripts, read_init_script(script)].freeze
      end

      #
      # Adds a script to run in every new document.
      #
      # @deprecated Use {#add_init_script}.
      #
      # @param [String, Hash] extension
      #   A path to a JS file, or `{ source: "..." }`.
      #
      # @return [Array<String>]
      #
      # @raise [Errno::ENOENT]
      #   If the file doesn't exist.
      #
      def add_extension(extension)
        Utils::Deprecate.warn(ADD_EXTENSION_DEPRECATED, user_code: true)
        add_init_script(extension)
      end

      #
      # JS source code of every init script.
      #
      # @deprecated Use {#init_scripts}.
      #
      # @return [Array<String>]
      #
      def extensions
        Utils::Deprecate.warn(EXTENSIONS_READER_DEPRECATED, user_code: true)
        init_scripts
      end

      #
      # Calls the block with every new page before Ferrum returns it, so the page can be set up before anything runs
      # on it. That covers pages you create and pages other pages open, like popups. Pages already open when you call
      # this aren't passed.
      #
      # @yieldparam [Page] page
      #
      # @return [nil]
      #
      # @raise [ArgumentError]
      #   If no block is given.
      #
      # @example
      #   browser.on_page { |page| page.on(:dialog, &:accept) }
      #
      def on_page(&block)
        raise ArgumentError, "on_page requires a block" unless block

        @page_handlers = [*@page_handlers, block].freeze
        nil
      end

      #
      # The blocks registered with {#on_page}.
      #
      # @return [Array<Proc>]
      #
      # @api private
      #
      attr_reader :page_handlers

      #
      # Validates the `:proxy` option, if given.
      #
      # @param [Hash, nil] options
      #   The `:proxy` option as passed to {#initialize}.
      #
      # @return [Hash, nil]
      #   The same `options`, unchanged.
      #
      # @raise [ArgumentError]
      #   If `options` is not a `Hash`, or is a `Hash` without `:host` or `:port`.
      #
      def validate_proxy(options)
        return unless options

        raise ArgumentError, "proxy options must be a Hash" unless options.is_a?(Hash)

        if options[:host].nil? && options[:port].nil?
          raise ArgumentError, "proxy options must be a Hash with at least :host | :port"
        end

        options
      end

      #
      # Raw options hash used to initialize the browser.
      #
      # @return [Hash{Symbol => Object}]
      #
      def to_h
        @options
      end

      private

      def parse_init_scripts
        Utils::Deprecate.warn(EXTENSIONS_DEPRECATED, user_code: true) if @options.key?(:extensions)
        [*@options[:extensions], *@options[:init_scripts]].map { |s| read_init_script(s) }.freeze
      end

      def read_init_script(script)
        (script.is_a?(Hash) && script[:source]) || File.read(script)
      end

      def parse_logger(logger)
        value = ENV.fetch("FERRUM_LOG", nil)
        settings = value ? Log.parse(value) : {}
        logger ||= $stdout.tap { |s| s.sync = true } if value && settings
        return [logger, nil] unless logger && settings

        [logger, Log.new(logger, **settings, format: Log.parse_format(ENV.fetch("FERRUM_LOG_FORMAT", nil)),
                                             color: Log.parse_color(ENV.fetch("FERRUM_LOG_COLOR", nil)))]
      end

      def parse_base_url(value)
        parsed = Addressable::URI.parse(value)
        unless BASE_URL_SCHEMES.include?(parsed&.normalized_scheme)
          raise ArgumentError, "`base_url` should be absolute and include scheme: #{BASE_URL_SCHEMES.join(' | ')}"
        end

        parsed
      end
    end
  end
end
