# frozen_string_literal: true

require "ferrum/rgba"

module Ferrum
  class Page
    #
    # Captures screenshots, PDFs, and MHTML snapshots of the page.
    #
    module Screenshot
      FULL_WARNING = "Ignoring :selector or :area in #screenshot since full: true was given at %s"
      AREA_WARNING = "Ignoring :area in #screenshot since selector: was given at %s"

      DEFAULT_SCREENSHOT_FORMAT = "png"
      SUPPORTED_SCREENSHOT_FORMAT = %w[png jpeg jpg webp].freeze
      DEFAULT_RENDER_TIMEOUT = 60

      DEFAULT_PDF_OPTIONS = {
        landscape: false,
        paper_width: 8.5,
        paper_height: 11,
        scale: 1.0
      }.freeze

      PAPER_FORMATS = {
        letter: { width: 8.50, height: 11.00 },
        legal: { width: 8.50, height: 14.00 },
        tabloid: { width: 11.00, height: 17.00 },
        ledger: { width: 17.00, height: 11.00 },
        A0: { width: 33.10, height: 46.80 },
        A1: { width: 23.40, height: 33.10 },
        A2: { width: 16.54, height: 23.40 },
        A3: { width: 11.70, height: 16.54 },
        A4: { width: 8.27, height: 11.70 },
        A5: { width: 5.83, height: 8.27 },
        A6: { width: 4.13, height: 5.83 }
      }.freeze

      #
      # Saves a screenshot to disk or returns it as Base64.
      #
      # @param [Hash{Symbol => Object}] opts
      #
      # @option opts [String] :path
      #  The path to save the screenshot to. `:encoding` is set to
      #  `:binary` automatically.
      #
      # @option opts [:base64, :binary] :encoding
      #   The encoding the image should be returned in.
      #
      # @option opts ["jpeg", "jpg", "png", "webp"] :format
      #   The format the image should be returned in.
      #
      # @option opts [Integer] :quality
      #   The image quality, 0-100, for jpeg and webp only. 75 by default.
      #
      # @option opts [Boolean] :full
      #   Whether to capture the full page or only the viewport.
      #
      # @option opts [String] :selector
      #   CSS selector of the element to capture.
      #
      # @option opts [Hash] :area
      #   The x, y, width and height of an area to capture.
      #
      # @option opts [Float] :scale
      #   Zoom in/out.
      #
      # @option opts [Ferrum::RGBA] :background_color
      #   Sets the background color.
      #
      # @param [Numeric] timeout
      #   How long to wait for the screenshot to be captured. Defaults to
      #   {DEFAULT_RENDER_TIMEOUT} since a full-page capture is a known slow
      #   outlier among CDP commands.
      #
      # @raise [TimeoutError]
      #
      # @example
      #   page.go_to("https://google.com/")
      #
      # @example Save to disk as PNG:
      #   page.screenshot(path: "google.png") # => 134660
      #
      # @example Save to disk as JPG:
      #   page.screenshot(path: "google.jpg") # => 30902
      #
      # @example Save to Base64 as WebP with reduced quality:
      #   page.screenshot(format: "webp", quality: 60) # "iVBORw0KGgoAAAANS...
      #
      # @example Save the whole page, not only the viewport, to Base64 with reduced quality:
      #   page.screenshot(full: true, format: "jpeg", quality: 60) # "iVBORw0KGgoAAAANS...
      #
      # @example Save with a specific background color:
      #   page.screenshot(background_color: Ferrum::RGBA.new(0, 0, 0, 0.0))
      #
      def screenshot(timeout: DEFAULT_RENDER_TIMEOUT, **opts)
        path, encoding = common_options(**opts)
        options = screenshot_options(path, **opts)
        data = capture_screenshot(options, opts[:full], opts[:background_color], timeout)
        return data if encoding == :base64

        bin = Base64.decode64(data)
        save_file(path, bin)
      end

      #
      # Saves a PDF to disk or returns it as Base64.
      #
      # @param [Hash{Symbol => Object}] opts
      #
      # @option opts [String] :path
      #  The path to save the PDF to. `:encoding` is set to
      #  `:binary` automatically.
      #
      # @option opts [:base64, :binary] :encoding
      #   The encoding the PDF should be returned in.
      #
      # @option opts [Boolean] :landscape (false)
      #   Page orientation.
      #
      # @option opts [Float] :scale
      #   Zoom in/out.
      #
      # @option opts [:letter, :legal, :tabloid, :ledger, :A0, :A1, :A2, :A3, :A4, :A5, :A6] :format
      #   The standard paper size.
      #
      # @option opts [Float] :paper_width
      #   Sets the paper's width.
      #
      # @option opts [Float] :paper_height
      #   Sets the paper's height.
      #
      # @raise [TimeoutError]
      #
      # @note
      #   See other [native options](https://chromedevtools.github.io/devtools-protocol/tot/Page#method-printToPDF) you
      #   can pass.
      #
      # @param [Numeric] timeout
      #   How long to wait for the PDF to be generated. Defaults to
      #   {DEFAULT_RENDER_TIMEOUT} since large documents are a known slow
      #   outlier among CDP commands.
      #
      # @example
      #   page.go_to("https://google.com/")
      #   # Save to disk as a PDF
      #   page.pdf(path: "google.pdf", paper_width: 1.0, paper_height: 1.0) # => 4911
      #
      def pdf(timeout: DEFAULT_RENDER_TIMEOUT, **opts)
        path, encoding = common_options(**opts)
        options = pdf_options(**opts).merge(transferMode: "ReturnAsStream")
        handle = command("Page.printToPDF", timeout: timeout, **options).fetch("stream")
        stream_to(path: path, encoding: encoding, handle: handle)
      end

      #
      # Saves MHTML to disk or returns it as a string.
      #
      # @param [String, nil] path
      #   The path to save the file to.
      #
      # @raise [TimeoutError]
      #
      # @example
      #   page.go_to("https://google.com/")
      #   page.mhtml(path: "google.mhtml") # => 87742
      #
      def mhtml(path: nil)
        data = command("Page.captureSnapshot", format: :mhtml).fetch("data")
        return data if path.nil?

        save_file(path, data)
      end

      private

      def save_file(path, data)
        return data unless path

        File.binwrite(path.to_s, data)
      end

      def common_options(encoding: :base64, path: nil, **_)
        encoding = encoding.to_sym
        encoding = :binary if path
        [path, encoding]
      end

      def pdf_options(**opts)
        format = opts.delete(:format)
        options = DEFAULT_PDF_OPTIONS.merge(opts)

        if format
          if opts[:paper_width] || opts[:paper_height]
            raise ArgumentError, "Pass either :format or :paper_width and :paper_height, not both"
          end

          dimension = PAPER_FORMATS.fetch(format)
          options.merge!(paper_width: dimension[:width],
                         paper_height: dimension[:height])
        end

        options.transform_keys { |k| to_camel_case(k) }
      end

      def screenshot_options(path = nil, format: nil, scale: 1.0, **options)
        screenshot_options = {}

        format, quality = format_options(format, path, options[:quality])
        screenshot_options.merge!(quality: quality) if quality
        screenshot_options.merge!(format: format)

        clip = area_options(options[:full], options[:selector], scale, options[:area])
        screenshot_options.merge!(clip: clip) if clip

        screenshot_options
      end

      def format_options(format, path, quality)
        if !format && path # try to infer from path
          extension = File.extname(path).delete(".").downcase
          format = extension unless extension.empty?
        end

        format ||= DEFAULT_SCREENSHOT_FORMAT
        format = format.to_s
        raise Ferrum::InvalidScreenshotFormatError, format unless SUPPORTED_SCREENSHOT_FORMAT.include?(format)

        format = "jpeg" if format == "jpg"

        # Chrome supports screenshot qualities for JPEG and WebP
        quality ||= 75 if format != "png"

        [format, quality]
      end

      def area_options(full, selector, scale, area = nil)
        warn(FULL_WARNING % caller(1..1).first) if full && (selector || area)
        warn(AREA_WARNING % caller(1..1).first) if selector && area

        clip = if full
                 full_window_area || viewport_area
               elsif selector
                 bounding_rect(selector)
               elsif area
                 area
               else
                 viewport_area
               end

        clip.merge!(scale: scale)

        clip
      end

      def full_window_area
        width, height = document_size
        { x: 0, y: 0, width: width, height: height } if width.positive? && height.positive?
      end

      def viewport_area
        x, y, width, height = evaluate("[window.scrollX, window.scrollY, window.innerWidth, window.innerHeight]")
        { x: x, y: y, width: width, height: height }
      end

      def bounding_rect(selector)
        rect = evaluate(<<~JS, selector)
          function(selector) {
            const {x, y, width, height} = document
                                            .querySelector(selector)
                                            .getBoundingClientRect();
            return [x, y, width, height];
          }
        JS

        { x: rect[0], y: rect[1], width: rect[2], height: rect[3] }
      end

      def to_camel_case(option)
        return :preferCSSPageSize if option == :prefer_css_page_size

        option.to_s.gsub(%r{(?:_|(/))([a-z\d]*)}) { "#{Regexp.last_match(1)}#{Regexp.last_match(2).capitalize}" }.to_sym
      end

      def capture_screenshot(options, full, background_color, timeout)
        options = options.merge(captureBeyondViewport: true) if full

        with_background_color(background_color) do
          command("Page.captureScreenshot", timeout: timeout, **options)
        end.fetch("data")
      end

      def with_background_color(color)
        if color
          unless color.is_a?(RGBA)
            raise ArgumentError, ":background_color should be a Ferrum::RGBA, got #{color.inspect}"
          end

          command("Emulation.setDefaultBackgroundColorOverride", color: color.to_h)
        end

        yield
      ensure
        command("Emulation.setDefaultBackgroundColorOverride") if color
      end
    end
  end
end
