# frozen_string_literal: true

module Ferrum
  class Page
    #
    # Sets the page's viewport and window size, and reads the viewport,
    # pixel ratio and document size back.
    #
    module Viewport
      #
      # Overrides the device screen dimensions and emulates the viewport according to the parameters.
      #
      # Read more [here](https://chromedevtools.github.io/devtools-protocol/tot/Emulation/#method-setDeviceMetricsOverride).
      #
      # @param [Integer] width width value in pixels. 0 disables the override
      #
      # @param [Integer] height height value in pixels. 0 disables the override
      #
      # @param [Float] scale_factor device scale factor value. 0 disables the override
      #
      # @param [Boolean, nil] mobile `true` emulates a mobile device with touch, `false` a desktop without touch, `nil`
      #   a desktop and leaves touch emulation as is. Turning touch off resets hover and pointer to the detected input
      #   devices, which undoes `--blink-settings` overrides until the next navigation
      #
      # @return [nil]
      #
      # @raise [TimeoutError]
      #
      def set_viewport(width: 0, height: 0, scale_factor: 0, mobile: nil)
        command("Emulation.setTouchEmulationEnabled", enabled: mobile, maxTouchPoints: 1) unless mobile.nil?

        command(
          "Emulation.setDeviceMetricsOverride",
          slowmoable: true,
          width: width,
          height: height,
          deviceScaleFactor: scale_factor,
          mobile: mobile || false
        )
        nil
      end

      #
      # Resizes the window and emulates the viewport accordingly, optionally
      # switching to fullscreen.
      #
      # @param [Integer, nil] width width value in pixels.
      #
      # @param [Integer, nil] height height value in pixels.
      #
      # @param [Boolean] fullscreen whether to put the window into fullscreen
      #   mode. When `true`, `width` and `height` are read from
      #   {#document_size} instead of the given arguments.
      #
      # @return [nil]
      #
      # @raise [TimeoutError]
      #
      # @example
      #   page.resize(width: 1024, height: 768)
      #
      # @example
      #   page.resize(fullscreen: true)
      #
      def resize(width: nil, height: nil, fullscreen: false)
        if fullscreen
          width, height = document_size
          self.window_bounds = { window_state: "fullscreen" }
        else
          self.window_bounds = { window_state: "normal" }
          self.window_bounds = { width: width, height: height }
        end

        set_viewport(width: width, height: height)
      end

      #
      # Current viewport size.
      #
      # @return [(Integer, Integer)]
      #   The width, height of the viewport.
      #
      # @raise [TimeoutError]
      #
      # @example
      #   page.viewport_size # => [1024, 768]
      #
      def viewport_size
        evaluate <<~JS
          [window.innerWidth, window.innerHeight]
        JS
      end

      #
      # The ratio of the resolution in physical pixels to the resolution in
      # CSS pixels for the current display device.
      #
      # @return [Float]
      #
      # @raise [TimeoutError]
      #
      # @example
      #   page.device_pixel_ratio # => 1.0
      #
      def device_pixel_ratio
        evaluate <<~JS
          window.devicePixelRatio
        JS
      end

      #
      # Full size of the document, including the part that is not visible in
      # the viewport.
      #
      # @return [(Integer, Integer)]
      #   The scroll width, scroll height of the document.
      #
      # @raise [TimeoutError]
      #
      # @example
      #   page.document_size # => [1024, 4000]
      #
      def document_size
        evaluate <<~JS
          [document.documentElement.scrollWidth,
           document.documentElement.scrollHeight]
        JS
      end
    end
  end
end
