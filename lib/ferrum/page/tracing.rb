# frozen_string_literal: true

module Ferrum
  class Page
    #
    # Records a Chrome performance trace for the page via the CDP
    # [Tracing](https://chromedevtools.github.io/devtools-protocol/tot/Tracing/)
    # domain, optionally including screenshots, and streams the resulting
    # trace data to disk or memory once recording stops.
    #
    class Tracing
      EXCLUDED_CATEGORIES = %w[*].freeze
      SCREENSHOT_CATEGORIES = %w[disabled-by-default-devtools.screenshot].freeze
      INCLUDED_CATEGORIES = %w[devtools.timeline v8.execute disabled-by-default-devtools.timeline
                               disabled-by-default-devtools.timeline.frame toplevel blink.console
                               blink.user_timing latencyInfo disabled-by-default-devtools.timeline.stack
                               disabled-by-default-v8.cpu_profiler disabled-by-default-v8.cpu_profiler.hires].freeze
      DEFAULT_TRACE_CONFIG = {
        includedCategories: INCLUDED_CATEGORIES,
        excludedCategories: EXCLUDED_CATEGORIES
      }.freeze

      def initialize(page)
        @page = page
        @subscribed_tracing_complete = false
      end

      #
      # Records a trace while the block runs and by default returns the trace data from the
      # `Tracing.tracingComplete` event.
      #
      # @param [String, nil] path
      #   The path to save the trace data to.
      #
      # @param [:binary, :base64] encoding
      #   Return the data as Base64 or raw.
      #
      # @param [Numeric, Deadline, nil] timeout
      #   How long to wait for the file streaming to finish before raising an
      #   error, the page timeout by default.
      #
      # @param [Boolean] screenshots
      #   Whether to capture screenshots in the trace.
      #
      # @param [Hash{String => Object}] trace_config
      #   Config for the [trace](https://chromedevtools.github.io/devtools-protocol/tot/Tracing/#type-TraceConfig),
      #   for categories see [getCategories](https://chromedevtools.github.io/devtools-protocol/tot/Tracing/#method-getCategories).
      #   Only one trace config can be active at a time per browser.
      #
      # @return [String, true]
      #   The trace data from the `Tracing.tracingComplete` event.
      #   When `path` is given, stores the trace data in the file and returns
      #   `true`.
      #
      # @raise [TimeoutError]
      #
      def record(path: nil, encoding: :binary, timeout: nil, trace_config: nil, screenshots: false)
        @path = path
        @encoding = encoding
        @pending = Concurrency::Cell.new
        @failure = nil
        trace_config ||= DEFAULT_TRACE_CONFIG.dup

        if screenshots
          included = trace_config.fetch(:includedCategories, [])
          trace_config.merge!(includedCategories: included | SCREENSHOT_CATEGORIES)
        end

        subscribe_tracing_complete

        start(trace_config)
        yield
        stop

        @pending.wait(timeout || @page.timeout)
        raise @failure if @failure

        @pending.value
      end

      private

      def start(config)
        @page.command("Tracing.start", transferMode: "ReturnAsStream", traceConfig: config)
      end

      def stop
        @page.command("Tracing.end")
      end

      def subscribe_tracing_complete
        return if @subscribed_tracing_complete

        @page.on("Tracing.tracingComplete") do |event|
          @pending.set(stream_handle(event["stream"]))
        rescue StandardError => e
          @failure = e
          @pending.close
        end

        @subscribed_tracing_complete = true
      end

      def stream_handle(handle)
        @page.stream_to(path: @path, encoding: @encoding, handle: handle)
      end
    end
  end
end
