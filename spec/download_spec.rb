# frozen_string_literal: true

describe Ferrum::Download do
  let(:save_path) { "/tmp/ferrum-downloads" }

  after { FileUtils.rm_rf(save_path) }

  describe "#path" do
    it "returns where the file was saved under its suggested name" do
      download = download_with(:allow)

      expect(download.path).to eq("#{save_path}/attachment.pdf")
    end

    it "returns the file named after the guid with allow_and_name" do
      download = download_with(:allow_and_name)

      expect(download.path).to eq("#{save_path}/#{download.guid}")
      expect(File.exist?(download.path)).to be(true)
    end

    def download_with(behavior)
      browser.downloads.set_behavior(save_path: save_path, behavior: behavior)
      page.await_download! { page.go_to("/attachment.pdf") }
    end
  end

  describe "#to_h" do
    it "returns the params of every event of the download" do
      browser.downloads.set_behavior(save_path: save_path)

      download = page.await_download! { page.go_to("/attachment.pdf") }

      expect(download.to_h).to include("guid" => download.guid, "state" => "completed", "receivedBytes" => 4911)
    end
  end
end
