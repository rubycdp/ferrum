# frozen_string_literal: true

RSpec.shared_context "Global helpers" do
  attr_reader :browser

  def server
    Ferrum::Server.server
  end

  def base_url(*args)
    server.base_url(*args)
  end

  def page
    @page ||= @browser.create_page
  end

  def network
    page.network
  end

  def traffic
    network.traffic.reject { |e| e.request&.to_h&.fetch("documentURL") == "chrome-error://chromewebdata/" }
  end

  def first_exchange
    traffic.first
  end

  def last_exchange
    traffic.last
  end

  def wait_for_target(&block)
    start = Ferrum::Utils::ElapsedTime.monotonic_time
    target = nil

    until target
      target = browser.targets.values.find(&block)
      raise Ferrum::TimeoutError if Ferrum::Utils::ElapsedTime.timeout?(start, browser.timeout)

      sleep 0.05
    end

    target
  end

  def wait_until
    start = Ferrum::Utils::ElapsedTime.monotonic_time

    until yield
      raise Ferrum::TimeoutError if Ferrum::Utils::ElapsedTime.timeout?(start, browser.timeout)

      sleep 0.05
    end
  end

  def reset
    @browser.contexts.reset
    @page = nil
  end

  def with_timeout(new_timeout)
    old_timeout = browser.timeout
    browser.timeout = new_timeout
    yield
  ensure
    browser.timeout = old_timeout
  end

  def slow_commands(delay)
    allow(browser.page.client).to receive(:command).and_wrap_original do |original, *args, **options|
      sleep(delay)
      original.call(*args, **options)
    end
  end

  def hang_commands
    allow(browser.page.client).to receive(:command) do |*, timeout:, **|
      sleep(Ferrum::Deadline.wrap(timeout).remaining)
      raise Ferrum::TimeoutError
    end
  end

  def with_external_browser(host: "127.0.0.1", port: 32_001, incognito: true)
    options = Ferrum::Browser::Options.new(host: host, port: port, window_size: [1400, 1400],
                                           headless: true, incognito: incognito)
    process = Ferrum::Browser::Process.new(options)

    begin
      process.start
      yield "http://#{host}:#{port}", process
    ensure
      process.stop
    end
  end

  def web_socket_debugger_url(url)
    uri = Addressable::URI.parse(url)
    url = uri.join("/json/version").to_s
    JSON.parse(Net::HTTP.get(URI(url)))["webSocketDebuggerUrl"]
  rescue JSON::ParserError
    # nop
  end

  def with_env(env)
    original = env.keys.to_h { |name| [name, ENV.fetch(name, nil)] }
    ENV.update(env)
    yield
  ensure
    ENV.update(original) if original
  end
end
