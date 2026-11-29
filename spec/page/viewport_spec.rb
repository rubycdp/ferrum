# frozen_string_literal: true

describe Ferrum::Page::Viewport do
  describe "#set_viewport" do
    it "overrides the viewport size" do
      page.set_viewport(width: 500, height: 300, scale_factor: 2)

      expect(page.viewport_size).to eq([500, 300])
      expect(page.device_pixel_ratio).to eq(2)
    end

    def is_mobile?
      page.evaluate("'ontouchstart' in window || navigator.maxTouchPoints > 0")
    end

    it "enables touch/mobile emulation with mobile: true without changing the window size" do
      page.go_to("/")

      expect do
        page.set_viewport(mobile: true)
        page.refresh
      end.to change { is_mobile? }.to(true)
    end

    it "does not enable touch/mobile emulation with mobile: false" do
      page.go_to("/")

      expect do
        page.set_viewport(mobile: false)
        page.refresh
      end.not_to(change { is_mobile? })
    end

    it "keeps the pointer type set with --blink-settings when mobile is not given", :launch do
      browser = Ferrum::Browser.new(browser_options: { "blink-settings" => "primaryPointerType=2,availablePointerTypes=2" })
      browser.go_to(base_url)

      expect do
        browser.set_viewport(width: 500, height: 300)
      end.not_to(change { browser.evaluate("matchMedia('(pointer: coarse)').matches") }.from(true))
    ensure
      browser&.quit
    end

    it "disables touch/mobile emulation with mobile: false after mobile: true" do
      page.go_to("/")
      page.set_viewport(mobile: true)
      page.refresh

      expect do
        page.set_viewport(mobile: false)
        page.refresh
      end.to change { is_mobile? }.from(true).to(false)
    end
  end

  describe "#viewport_size" do
    it "has a size of 1024x768 by default" do
      browser.go_to

      expect(browser.viewport_size).to eq([1024, 681])
    end

    it "supports specifying viewport size with an option", :launch do
      browser = Ferrum::Browser.new(window_size: [800, 600])
      browser.go_to(base_url)
      expect(browser.viewport_size).to eq([800, 513])
    ensure
      browser&.quit
    end
  end

  describe "#device_pixel_ratio" do
    it "returns 1 by default" do
      page.go_to

      expect(page.device_pixel_ratio).to eq(1)
    end

    it "returns the emulated scale factor" do
      page.go_to
      page.set_viewport(width: 500, height: 300, scale_factor: 3)

      expect(page.device_pixel_ratio).to eq(3)
    end
  end

  describe "#document_size" do
    it "returns the full size of the document beyond the viewport" do
      page.go_to("/custom_html_size")

      expect(page.document_size).to eq([1280, 1024])
    end
  end
end
