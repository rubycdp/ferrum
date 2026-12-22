---
sidebar_position: 9
---

# Proxy

You can set a proxy with a `:proxy` option:

```ruby
Ferrum::Browser.new(proxy: { host: "x.x.x.x", port: "8800", user: "user", password: "pa$$" })
```

`:bypass` takes a semicolon-separated list of hosts that shouldn't go through the proxy:

```ruby
Ferrum::Browser.new(proxy: { host: "x.x.x.x", port: "8800", bypass: "*.google.com;*foo.com" })
```

Passing a proxy option when you create a browser starts the browser with proxy command-line flags, so the proxy
applies to all pages and contexts. You can also create a page in a new context with its own proxy settings:

```ruby
browser = Ferrum::Browser.new

browser.create_page(proxy: { host: "x.x.x.x", port: 31337, user: "user", password: "password" }) do |page|
  page.go_to("https://api.ipify.org")
  page.at_css("body").text # => "x.x.x.x"
end

browser.create_page(proxy: { host: "y.y.y.y", port: 31337, user: "user", password: "password" }) do |page|
  page.go_to("https://api.ipify.org")
  page.at_css("body").text # => "y.y.y.y"
end
```

## Intercepting requests behind a proxy

A proxy with `:user` and `:password` is authorized through request interception, so Ferrum continues every request
that nothing else handles. Your `on(:request)` callbacks, `network.blacklist` and `network.whitelist` run first and can
continue, respond to or abort a request. Ferrum continues the rest:

```ruby
browser = Ferrum::Browser.new(proxy: { host: "x.x.x.x", port: "8800", user: "user", password: "pa$$" })
browser.on(:request) { |request| request.abort if request.resource_type == "Image" }
browser.go_to("https://github.com/")
```

## Built-in proxy server

Ferrum also ships a small forwarding proxy server, `Ferrum::Proxy`, which is handy
for tests or when you need to rotate upstream proxies at runtime:

```ruby
require "ferrum/proxy"

proxy = Ferrum::Proxy.start(host: "127.0.0.1", port: 0)
browser = Ferrum::Browser.new(proxy: { host: proxy.host, port: proxy.port })
```

`Ferrum::Proxy` is built on top of [`webrick`](https://rubygems.org/gems/webrick),
which is not a dependency of Ferrum. If you use it, add webrick to your Gemfile:

```ruby
gem "webrick"
```
