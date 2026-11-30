# frozen_string_literal: true

describe Ferrum::Downloads do
  let(:filename) { "attachment.pdf" }
  let(:save_path) { "/tmp/ferrum-downloads" }

  after { FileUtils.rm_rf(save_path) }

  describe "#files" do
    it "lists the downloads of every page in the context" do
      browser.downloads.set_behavior(save_path: save_path)
      first = browser.create_page
      second = browser.create_page

      first.await_download! { first.go_to("/#{filename}") }
      second.await_download! { second.go_to("/#{filename}") }

      expect(browser.downloads.files.size).to eq(2)
      expect(first.downloads.files.size).to eq(1)
      expect(second.downloads.files.size).to eq(1)
    end
  end

  describe "#await_download" do
    it "returns a download started by any page of the context" do
      browser.downloads.set_behavior(save_path: save_path)

      download = browser.downloads.await_download { page.go_to("/#{filename}") }

      expect(download).to be_completed
      expect(download.path).to eq("#{save_path}/#{filename}")
    end

    it "returns a canceled download when no behavior is set" do
      download = browser.downloads.await_download { page.go_to("/#{filename}") }

      expect(download).to be_canceled
    end

    it "raises without a block" do
      expect { browser.downloads.await_download }.to raise_error(ArgumentError, /needs a block/)
    end
  end

  describe "#await_download!" do
    it "raises when the download doesn't finish in time" do
      browser.downloads.set_behavior(save_path: save_path)

      expect do
        browser.downloads.await_download!(timeout: 0.5) { page.go_to("/attachment") }
      end.to raise_error(Ferrum::TimeoutError)
    end
  end

  describe "#set_behavior" do
    it "saves the downloads of every page in the context" do
      browser.downloads.set_behavior(save_path: save_path)

      download = page.await_download! { page.go_to("/#{filename}") }

      expect(download.path).to eq("#{save_path}/#{filename}")
      expect(File.exist?(download.path)).to be true
    end

    it "keeps the behavior after a new page is created" do
      browser.downloads.set_behavior(save_path: save_path, behavior: :deny)
      browser.create_page

      expect(page.await_download! { page.go_to("/#{filename}") }).to be_canceled
    end

    it "keeps the behavior after the page that downloaded first closes" do
      browser.downloads.set_behavior(save_path: save_path)
      first = browser.create_page
      first.await_download! { first.go_to("/#{filename}") }
      first.close
      FileUtils.rm_rf(save_path)

      expect(page.await_download! { page.go_to("/#{filename}") }.path).to eq("#{save_path}/#{filename}")
    end

    it "saves each context's downloads to its own path" do
      context = browser.contexts.create
      context.downloads.set_behavior(save_path: "#{save_path}/other")
      browser.downloads.set_behavior(save_path: save_path)
      other = context.create_page

      expect(other.await_download! { other.go_to("/#{filename}") }.path).to eq("#{save_path}/other/#{filename}")
      expect(page.await_download! { page.go_to("/#{filename}") }.path).to eq("#{save_path}/#{filename}")
    end

    it "names the file after the guid with allow_and_name" do
      browser.downloads.set_behavior(save_path: save_path, behavior: :allow_and_name)

      download = page.await_download! { page.go_to("/#{filename}") }

      expect(download.path).to eq("#{save_path}/#{download.guid}")
    end

    it "cancels downloads with deny and no save_path" do
      browser.downloads.set_behavior(behavior: :deny)

      expect(page.await_download! { page.go_to("/#{filename}") }).to be_canceled
    end

    it "raises without save_path for allow" do
      expect { browser.downloads.set_behavior }.to raise_error(ArgumentError, "Supply `:save_path` for :allow")
    end

    it "raises for a relative save_path" do
      expect do
        browser.downloads.set_behavior(save_path: "spec/tmp")
      end.to raise_error(ArgumentError, "Supply absolute path for `:save_path` option")
    end

    it "raises for an unknown behavior" do
      expect do
        browser.downloads.set_behavior(save_path: save_path, behavior: :allowAndName)
      end.to raise_error(ArgumentError, /Unknown behavior :allowAndName/)
    end

    it "applies the save_path option to every context", :launch do
      with_external_browser(incognito: false) do |url|
        remote = Ferrum::Browser.new(url: url, base_url: base_url, save_path: save_path)
        implicit = remote.create_page
        other = remote.contexts.create.create_page

        expect(implicit.context_id).to be_nil
        expect(implicit.await_download! { implicit.go_to("/#{filename}") }.path).to eq("#{save_path}/#{filename}")
        FileUtils.rm_rf(save_path)
        expect(other.await_download! { other.go_to("/#{filename}") }.path).to eq("#{save_path}/#{filename}")
      ensure
        remote&.quit
      end
    end
  end
end
