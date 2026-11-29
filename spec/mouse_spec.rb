# frozen_string_literal: true

describe Ferrum::Mouse do
  let(:smooth_browser) do
    defaults = Ferrum::Browser::Options::Chrome.options.except("disable-smooth-scrolling")
    Ferrum::Browser.new(ignore_default_browser_options: true, browser_options: defaults.merge("no-sandbox" => nil))
  end

  def record_mouse_buttons
    browser.go_to("/simple")
    browser.execute(<<~JS)
      window.events = [];
      ["mousedown", "mouseup"].forEach(type =>
        document.addEventListener(type, e => events.push(`${type}:${e.button}:${e.detail}`)));
    JS
    browser.mouse.move(x: 10, y: 10)
  end

  describe "#click" do
    it "bounds the click by the given timeout" do
      browser.go_to("/click_coordinates")

      slow_commands(0.3)

      expect { browser.mouse.click(x: 100, y: 150, timeout: 0.5) }.to raise_error(Ferrum::TimeoutError)
    end

    it "lets the given timeout exceed the page timeout" do
      browser.go_to("/click_coordinates")

      with_timeout(0.5) do
        slow_commands(0.3)
        expect { browser.mouse.click(x: 100, y: 150, timeout: 5) }.not_to raise_error
      end
    end

    it "raises when the commands it sends take longer than the timeout together" do
      browser.go_to("/click_coordinates")

      with_timeout(0.5) do
        slow_commands(0.3)
        expect { browser.mouse.click(x: 100, y: 150) }.to raise_error(Ferrum::TimeoutError)
      end
    end

    it "supports clicking precise coordinates" do
      browser.go_to("/click_coordinates")
      browser.mouse.click(x: 100, y: 150)
      expect(browser.html).to include("x: 100, y: 150")
    end

    it "has no trouble clicking elements when the size of a document changes" do
      browser.go_to("/long_page")
      browser.at_css("#penultimate").scroll.click
      browser.execute <<~JS
        el = document.getElementById("penultimate")
        el.parentNode.removeChild(el)
      JS
      browser.at_xpath("//a[text() = 'Phasellus blandit velit']").scroll.click
      expect(browser.html).to include("Hello")
    end

    it "handles click when the target is in the view, but the document is smaller than the viewport" do
      browser.go_to("/simple")
      browser.at_xpath("//a[text() = 'Link']").click
      expect(browser.html).to include("Hello world")
    end

    it "handles clicks where a parent element has a border" do
      browser.go_to("/table")
      browser.at_xpath("//a[text() = 'Link']").click
      expect(browser.html).to include("Hello world")
    end

    context "on the click test page" do
      before do
        browser.go_to("/click_test")
      end

      after do
        browser.resize(width: 1024, height: 768)
        browser.contexts.reset
      end

      it "clicks elements scrolled into view" do
        browser.resize(width: 200, height: 200)
        log = browser.at_css("#log")

        instructions = %w[one four one two three]
        instructions.each do |instruction|
          browser.at_css("##{instruction}").scroll.click
          expect(log.text).to eq(instruction)
        end
      end

      it "clicks an element inside an svg" do
        expect { browser.at_css("#myrect").click }.not_to raise_error
      end
    end
  end

  describe "#scroll_by" do
    it "allows the page to be scrolled" do
      browser.go_to("/long_page")
      browser.resize(width: 10, height: 10)
      browser.mouse.scroll_by(x: 30, y: 70)
      browser.mouse.scroll_by(x: 40, y: -50)
      browser.mouse.scroll_by(x: -60)
      expect(
        browser.evaluate("[window.scrollX, window.scrollY]")
      ).to eq([10, 20])
    end

    context "with smooth scrolling", :launch do
      before do
        smooth_browser.go_to(base_url("/long_page"))
        smooth_browser.resize(width: 10, height: 10)
        smooth_browser.execute("document.documentElement.style.scrollBehavior = 'smooth'")
      end

      after { smooth_browser.quit }

      it "scrolls instantly" do
        smooth_browser.mouse.scroll_by(x: 30, y: 70)
        expect(smooth_browser.evaluate("[window.scrollX, window.scrollY]")).to eq([30, 70])
      end
    end
  end

  describe "#scroll_to" do
    it "allows the page to be scrolled" do
      browser.go_to("/long_page")
      browser.resize(width: 10, height: 10)
      browser.mouse.scroll_to(x: 200, y: 100)
      expect(
        browser.evaluate("[window.scrollX, window.scrollY]")
      ).to eq([200, 100])
    end

    it "keeps the current position on the axis that isn't given" do
      browser.go_to("/long_page")
      browser.resize(width: 10, height: 10)
      browser.mouse.scroll_to(x: 200, y: 100)

      browser.mouse.scroll_to(y: 50)

      expect(browser.evaluate("[window.scrollX, window.scrollY]")).to eq([200, 50])
    end

    context "with smooth scrolling", :launch do
      before do
        smooth_browser.go_to(base_url("/long_page"))
        smooth_browser.resize(width: 10, height: 10)
        smooth_browser.execute("document.documentElement.style.scrollBehavior = 'smooth'")
      end

      after { smooth_browser.quit }

      it "scrolls instantly" do
        smooth_browser.mouse.scroll_to(x: 200, y: 100)
        expect(smooth_browser.evaluate("[window.scrollX, window.scrollY]")).to eq([200, 100])
      end
    end
  end

  describe "#wheel" do
    def next_frame(expression)
      browser.evaluate("new Promise(r => requestAnimationFrame(() => requestAnimationFrame(() => r(#{expression}))))")
    end

    def wheel_at(x:, y:, **options)
      browser.go_to("/scroll")
      browser.mouse.move(x: x, y: y).wheel(**options)
      next_frame('[window.scrollY, document.getElementById("overflow-box").scrollTop]')
    end

    it "scrolls the page under the pointer" do
      expect(wheel_at(x: 10, y: 500, delta_y: 120)).to eq([120, 0])
    end

    it "scrolls the element under the pointer" do
      expect(wheel_at(x: 10, y: 50, delta_y: 60)).to eq([0, 60])
    end

    it "fires a wheel event with the given deltas and modifiers" do
      browser.go_to("/scroll")
      browser.execute(<<~JS)
        window.events = [];
        document.addEventListener("wheel", e => events.push([e.deltaX, e.deltaY, e.shiftKey, e.clientX, e.clientY]));
      JS

      browser.mouse.move(x: 10, y: 500).wheel(delta_x: 5, delta_y: 40, modifiers: [:shift])

      expect(next_frame("window.events")).to eq([[5, 40, true, 10, 500]])
    end

    it "doesn't scroll when the page cancels the wheel event" do
      browser.go_to("/scroll")
      browser.execute(<<~JS)
        document.addEventListener("wheel", e => e.preventDefault(), { passive: false });
      JS

      browser.mouse.move(x: 10, y: 500).wheel(delta_y: 120)

      expect(next_frame("window.scrollY")).to eq(0)
    end
  end

  describe "#down" do
    it "presses the left button by default" do
      record_mouse_buttons

      browser.mouse.down

      expect(browser.evaluate("events")).to eq(["mousedown:0:1"])
    end

    it "presses the given button with the given click count" do
      record_mouse_buttons

      browser.mouse.down(button: :right, count: 2)

      expect(browser.evaluate("events")).to eq(["mousedown:2:2"])
    end

    it "raises for an unknown button" do
      expect { browser.mouse.down(button: :wheel) }.to raise_error(ArgumentError, "Invalid button: wheel")
    end

    it "returns itself" do
      expect(browser.mouse.down).to eq(browser.mouse)
    end
  end

  describe "#up" do
    it "releases the left button by default" do
      record_mouse_buttons

      browser.mouse.down.up

      expect(browser.evaluate("events")).to eq(%w[mousedown:0:1 mouseup:0:1])
    end

    it "releases the given button with the given click count" do
      record_mouse_buttons

      browser.mouse.down(button: :right, count: 2).up(button: :right, count: 2)

      expect(browser.evaluate("events")).to eq(%w[mousedown:2:2 mouseup:2:2])
    end

    it "raises for an unknown button" do
      expect { browser.mouse.up(button: :wheel) }.to raise_error(ArgumentError, "Invalid button: wheel")
    end

    it "returns itself" do
      expect(browser.mouse.down.up).to eq(browser.mouse)
    end
  end

  describe "#move" do
    it "raises when the commands it sends take longer than the timeout together" do
      browser.go_to("/click_coordinates")

      with_timeout(0.5) do
        slow_commands(0.3)
        expect { browser.mouse.move(x: 100, y: 150, steps: 3) }.to raise_error(Ferrum::TimeoutError)
      end
    end

    it "moves in steps that take longer than the page timeout within the given timeout" do
      browser.go_to("/click_coordinates")

      with_timeout(0.5) do
        slow_commands(0.3)
        expect { browser.mouse.move(x: 100, y: 150, steps: 3, timeout: 5) }.not_to raise_error
      end
    end

    it "sends modifiers" do
      browser.go_to("/simple")
      browser.execute(<<~JS)
        window.events = [];
        ["mousemove", "mousedown", "mouseup"].forEach(type =>
          document.addEventListener(type, e => events.push(`${type}:${e.shiftKey}:${e.altKey}`)));
      JS

      browser.mouse.move(x: 10, y: 10, modifiers: 8)
      browser.keyboard.hold(:shift) { browser.mouse.move(x: 20, y: 20, modifiers: 1) }
      browser.mouse.click(x: 30, y: 30, modifiers: 8)

      expect(browser.evaluate("events")).to eq(
        %w[mousemove:true:false mousemove:false:true mousemove:true:false mousedown:true:false mouseup:true:false]
      )
    end

    it "sends modifiers given by name" do
      browser.go_to("/simple")
      browser.execute(<<~JS)
        window.events = [];
        ["mousemove", "mousedown", "mouseup"].forEach(type =>
          document.addEventListener(type, e => events.push(`${type}:${e.shiftKey}:${e.altKey}`)));
      JS

      browser.mouse.move(x: 10, y: 10, modifiers: [:shift])
      browser.mouse.click(x: 30, y: 30, modifiers: %i[alt shift])

      expect(browser.evaluate("events")).to eq(
        %w[mousemove:true:false mousemove:true:true mousedown:true:true mouseup:true:true]
      )
    end

    it "drags and drops with a button held" do
      browser.go_to("/html5_drag")

      browser.mouse.move(x: 10, y: 10).down.move(x: 250, y: 50, steps: 10).up

      expect(browser.evaluate("window.events")).to eq(%w[dragstart dragover drop dragend])
    end

    it "splits into steps" do
      browser.go_to("/simple")
      browser.mouse.move(x: 100, y: 100)
      browser.execute(<<~JS)
        window.result = [];
        document.addEventListener("mousemove", e => {
          window.result.push([e.clientX, e.clientY]);
        });
      JS

      browser.mouse.move(x: 200, y: 300, steps: 5)

      expect(browser.evaluate("window.result")).to eq([
        [120, 140],
        [140, 180],
        [160, 220],
        [180, 260],
        [200, 300]
      ])
    end

    it "sets buttons property" do
      browser.go_to("/simple")
      browser.mouse.move(x: 100, y: 100)
      browser.execute(<<~JS)
        window.result = [];
        ["move", "up", "down"].forEach(type =>
          document.addEventListener(`mouse${type}`, e => {
            window.result.push([type, e.clientX, e.clientY, e.buttons]);
          })
        );
      JS

      browser.mouse
             .move(x: 101, y: 102)
             .down(button: :left)
             .move(x: 103, y: 104)
             .down(button: :right)
             .move(x: 105, y: 106)
             .up(button: :left)
             .move(x: 107, y: 108)
             .up(button: :right)
             .move(x: 109, y: 110)

      expect(browser.evaluate("window.result")).to eq([
        ["move", 101, 102, 0], # none pressed
        ["down", 101, 102, 1], # left down
        ["move", 103, 104, 1], # left pressed
        ["down", 103, 104, 3], # right down, left pressed
        ["move", 105, 106, 3], # both pressed
        ["up",   105, 106, 2], # left up, right pressed
        ["move", 107, 108, 2], # right pressed
        ["up",   107, 108, 0], # right up
        ["move", 109, 110, 0] # none pressed
      ])
    end
  end
end
