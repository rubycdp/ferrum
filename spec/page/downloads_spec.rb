# frozen_string_literal: true

describe Ferrum::Page::Downloads do
  let(:filename) { "attachment.pdf" }
  let(:save_path) { "/tmp/ferrum-downloads" }

  before { browser.downloads.set_behavior(save_path: save_path) }

  after { FileUtils.rm_rf(save_path) }

  describe "#files" do
    it "lists the page's downloads" do
      page.await_download { page.go_to("/#{filename}") }

      expect(page.downloads.files.size).to eq(1)
      expect(page.downloads.files[0]).to have_attributes(suggested_filename: filename,
                                                         total_bytes: 4911,
                                                         url: base_url("/attachment.pdf"))
    end

    it "leaves out the downloads of other pages" do
      other = browser.create_page
      other.await_download! { other.go_to("/#{filename}") }

      expect(page.downloads.files).to be_empty
    end
  end

  describe "#await_download" do
    it "returns the download the block starts" do
      download = page.await_download { page.go_to("/#{filename}") }

      expect(download).to have_attributes(suggested_filename: filename, state: :completed)
      expect(download.path).to eq("#{save_path}/#{filename}")
      expect(File.exist?(download.path)).to be true
    end

    it "returns the download started by a click" do
      page.go_to("/attachment")

      expect(page.await_download { page.at_css("#download").click }).to be_completed
    end

    it "returns the download started by an iframe" do
      download = page.await_download { page.go_to("/attachment_iframe") }

      expect(download).to be_completed
      expect(download.frame_id).not_to eq(page.main_frame.id)
    end

    it "returns the download of a popup the page opened" do
      page.go_to("/attachment")

      expect(page.await_download { page.at_css("#download_popup").click }).to be_completed
    end

    it "returns nil when no download finishes in time" do
      start = Concurrent.monotonic_time

      expect(page.downloads.await_download(timeout: 1) { page.go_to("/attachment") }).to be_nil
      expect(Ferrum::Utils::ElapsedTime.elapsed_time(start)).to be > 1
    end

    it "raises without a block" do
      expect { page.await_download }.to raise_error(ArgumentError, /needs a block/)
    end
  end

  describe "#await_download!" do
    it "returns the download the block starts" do
      expect(page.await_download! { page.go_to("/#{filename}") }).to be_completed
    end

    it "raises when the download doesn't finish in time" do
      expect { page.await_download!(timeout: 0.5) { page.go_to("/attachment") } }.to raise_error(Ferrum::TimeoutError)
    end
  end
end
