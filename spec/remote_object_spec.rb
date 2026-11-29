# frozen_string_literal: true

describe Ferrum::RemoteObject do
  describe "#value" do
    it "serializes the handle into a Ruby value" do
      handle = browser.evaluate_handle("({ list: [1, 'a'], flag: true })")

      expect(handle.value).to eq("list" => [1, "a"], "flag" => true)
    end

    it "resolves nodes into Node objects" do
      browser.go_to("/index")
      handle = browser.evaluate_handle("Array.from(document.querySelectorAll('a'))")

      expect(handle.value).to eq(browser.css("a"))
    end
  end

  describe "#evaluate" do
    it "binds this to the handle" do
      handle = browser.evaluate_handle("new Map([[1, 'a']])")

      expect(handle.evaluate("this.get(key)", key: 1)).to eq("a")
    end
  end

  describe "#evaluate_handle" do
    it "returns a handle to the result" do
      handle = browser.evaluate_handle("({ inner: new Set([1, 2]) })")

      inner = handle.evaluate_handle("this.inner")

      expect(inner).to be_a(Ferrum::RemoteObject)
      expect(inner.evaluate("this.size")).to eq(2)
    end
  end

  describe "#execute" do
    it "runs the script for its side effects and returns the handle" do
      handle = browser.evaluate_handle("window.store = {}")

      expect(handle.execute("this.name = name", name: "ferrum")).to be(handle)
      expect(browser.evaluate("window.store.name")).to eq("ferrum")
    end
  end

  describe "#release" do
    it "makes the handle unusable" do
      handle = browser.evaluate_handle("({ a: 1 })")

      expect(handle.release).to be_nil
      expect { handle.value }.to raise_error(Ferrum::BrowserError)
    end

    it "returns nil when the handle is already released" do
      handle = browser.evaluate_handle("({ a: 1 })")
      handle.release

      expect(handle.release).to be_nil
    end
  end
end
