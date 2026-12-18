# frozen_string_literal: true

describe Ferrum::Page::Frames do
  describe "#main_frame" do
    it "returns the top frame of the page" do
      page.go_to("/frame_parent")

      expect(page.main_frame.main?).to be(true)
      expect(page.main_frame.url).to eq(base_url("/frame_parent"))
    end
  end

  describe "#frames" do
    def attach_popup(path, state: "complete")
      page.go_to("/simple")
      page.execute("window.popup = window.open('#{path}')")
      wait_until { page.evaluate("popup.location.pathname === '#{path}' && popup.document.readyState === '#{state}'") }
      wait_for_target { |target| target.page? && target.opener_id == page.target_id }.page
    end

    it "waits for an iframe inserted after connecting to a loaded popup" do
      popup = attach_popup("/simple")
      popup.execute(<<~JS)
        document.querySelector('#nav').onclick = () => {
          const child = document.createElement('iframe');
          child.src = '/frame_one';
          document.body.appendChild(child);
          return false;
        };
      JS
      popup.at_css("#nav").click

      expect(popup.frames.map(&:title)).to contain_exactly("Test", "This is the title of frame one")
    end

    it "removes existing child frames when a loaded popup navigates" do
      popup = attach_popup("/frame_parent")
      expect(popup.frames.count(&:main?)).to eq(1)
      child = popup.frames.find { |frame| frame.parent == popup.main_frame }
      expect(popup.frames.map(&:parent)).to contain_exactly(nil, popup.main_frame, child, child)

      popup.go_to("/simple")

      expect(popup.frames).to eq([popup.main_frame])
    end

    it "keeps a popup busy while its image is loading at attachment" do
      popup = attach_popup("/visit_timeout", state: "interactive")

      expect(popup.main_frame).not_to be_idle
      wait_until { popup.main_frame.idle? }
    end

    it "returns the main frame and all nested frames" do
      page.go_to("/frame_parent")

      expect(page.frames.map(&:title)).to contain_exactly(
        "This is the parent frame title",
        "This is the child frame title",
        "This is the title of frame one",
        "This is the title of frame two"
      )
    end
  end

  describe "#frame_by" do
    it "returns the frame with the given id" do
      page.go_to("/frame_parent")
      frame = page.at_css("#childFrame").frame

      expect(page.frame_by(id: frame.id)).to equal(frame)
    end

    it "returns the frame with the given name" do
      page.go_to("/frames")

      expect(page.frame_by(name: "frame").url).to end_with("/slow")
    end

    it "returns the frame with the given execution id" do
      page.go_to("/frame_parent")
      frame = page.at_css("#childFrame").frame

      expect(page.frame_by(execution_id: frame.execution_id)).to equal(frame)
    end

    it "returns nil for an unknown frame without waiting for it" do
      page.go_to

      frame = page.frame_by(name: "omg")

      expect(frame).to be_nil
    end
  end
end
