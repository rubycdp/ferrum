---
sidebar_position: 1
---

# Introduction

Ferrum is a high-level API to control Chrome in Ruby.

<img align="right"
     width="160" height="160"
     alt="Ferrum logo"
     src="https://raw.githubusercontent.com/rubycdp/ferrum/main/logo.svg?sanitize=true" />

It runs headless by default, and you can configure it to run in headful mode.
All you need is Ruby and [Chrome](https://www.google.com/chrome/) or [Chromium](https://www.chromium.org/).
Ferrum talks to the browser over the [CDP protocol](https://chromedevtools.github.io/devtools-protocol/), and there's _no_
Selenium/WebDriver/ChromeDriver dependency. Ferrum uses raw CDP because Chrome can
do many things that WebDriver barely supports, since WebDriver has to keep a
design that is consistent across browsers.

<br clear="right" />

## Installation

Don't install Chrome or Chromium from your Linux distribution's packages: they are
often outdated or unofficial. Download it from the official source for [Chrome](https://www.google.com/chrome/) or [Chromium](https://www.chromium.org/getting-involved/download-chromium).
The Chrome binary should be in `PATH` or `BROWSER_PATH`, or you can pass its path
to the browser instance, see `:browser_path` in
[Customization](/docs/ferrum/customization).

Add this to your `Gemfile` and run `bundle install`.

``` ruby
gem "ferrum"
```

## Docker

To skip installing Chrome, run it in a container with our images, `ghcr.io/rubycdp/chrome` or
`ghcr.io/rubycdp/chromium`, and connect with `Ferrum::Browser.new(url: "http://localhost:3000")`. See
[Docker](/docs/ferrum/docker) for that and for running Chrome in your own container.

## Quick start

Navigate to a website and save a screenshot:

```ruby
browser = Ferrum::Browser.new
browser.go_to("https://google.com")
browser.screenshot(path: "google.png")
browser.quit
```

When you work with a browser instance, Ferrum creates and maintains a default page for you. All the methods above
are in fact sent to the `page` instance created in the `default_context` of the `browser` instance. The preferred way
is to create a page yourself and work with it:

```ruby
browser = Ferrum::Browser.new
page = browser.create_page
page.go_to("https://google.com")
input = page.at_xpath("//input[@name='q']")
input.focus.type("Ruby headless driver for Chrome", :Enter)
page.at_css("a > h3").text # => "rubycdp/ferrum: Ruby Chrome/Chromium driver - GitHub"
browser.quit
```

Evaluate some JavaScript and get the full width and height:

```ruby
browser = Ferrum::Browser.new
page = browser.create_page
page.go_to("https://www.google.com/search?q=Ruby+headless+driver+for+Capybara")
width, height = page.evaluate <<~JS
  [document.documentElement.offsetWidth,
   document.documentElement.offsetHeight]
JS
# => [1024, 1931]
browser.quit
```

Move the mouse however you like:

```ruby
# Trace a 100x100 square
browser = Ferrum::Browser.new
page = browser.create_page
page.go_to("https://google.com")
page.mouse
    .move(x: 0, y: 0)
    .down
    .move(x: 0, y: 100)
    .move(x: 100, y: 100)
    .move(x: 100, y: 0)
    .move(x: 0, y: 0)
    .up

browser.quit
```

## Clean up

`browser.contexts.reset` closes the browser tabs opened by the `Browser` instance.

```ruby
# connect to a long-running Chrome process
browser = Ferrum::Browser.new(url: "http://localhost:9222")

browser.go_to("https://github.com/")

# clean up, lest the tab stays there hanging forever
browser.contexts.reset

browser.quit
```

`#quit` blocks by default until the browser process is confirmed dead and its user data directory removed. Killing a
stubborn process (one that ignores `TERM` and needs `KILL`) can take a couple of seconds, which matters if you're
quitting many browsers in a hot path. Pass `wait: false` to return immediately and run that cleanup on a background
thread instead:

```ruby
browser = Ferrum::Browser.new
thread = browser.quit(wait: false)
# ... do other work while the browser is killed and its directory removed in the background ...
thread.join # only needed if you must wait for cleanup to finish, e.g. before reusing a fixed port
```

`#quit` only disconnects from a remote browser, one connected to with `:url` or `:ws_url`, and leaves it running.
`#shutdown` always ends the browser: it asks Chrome to exit, waits for a launched one to do so on its own, which lets
it save a persistent `:user_data_dir`, and only then kills what's left. It shuts a remote browser down too, so use it
there only when nobody else is using that browser.

```ruby
browser.shutdown
```

Both are made of steps you can combine yourself: `#close` asks Chrome to exit through CDP, `#disconnect` closes the
connections and leaves the browser running, and `process.stop` kills a launched browser and removes its temporary
user data directory, after waiting `grace:` seconds for it to exit on its own. `#quit` is `#disconnect` followed by
`process.stop`, and `#shutdown` is the same as:

```ruby
browser.close
browser.disconnect
browser.process.stop(grace: 2)
```

## Raw CDP

Most `Browser` methods are shortcuts to its default page, `browser.on` included, but `browser.command` isn't: it
talks to the browser itself, for the `Browser.*`, `Target.*` and other browser-wide domains. Send page commands,
like `Page.*`, `Runtime.*` or `DOM.*`, through the page:

```ruby
browser.command("Browser.getVersion")

browser.page.command("Runtime.evaluate", expression: "1 + 1")
browser.on("Page.frameNavigated") { |params| puts params["frame"]["url"] } # same as browser.page.on
```

## Thread safety

Ferrum is fully thread-safe. You can create one browser or several and use them
from threads. The example below creates a few pages that share the same context.
A context is similar to an incognito profile, except you can have more than one;
think of it as an independent browser session:

```ruby
browser = Ferrum::Browser.new
context = browser.contexts.create

t1 = Thread.new(context) do |c|
  page = c.create_page
  page.go_to("https://www.google.com/search?q=Ruby+headless+driver+for+Capybara")
  page.screenshot(path: "t1.png")
end

t2 = Thread.new(context) do |c|
  page = c.create_page
  page.go_to("https://www.google.com/search?q=Ruby+static+typing")
  page.screenshot(path: "t2.png")
end

t1.join
t2.join

context.dispose
browser.quit
```

or you can create two independent contexts:

```ruby
browser = Ferrum::Browser.new

t1 = Thread.new(browser) do |b|
  context = b.contexts.create
  page = context.create_page
  page.go_to("https://www.google.com/search?q=Ruby+headless+driver+for+Capybara")
  page.screenshot(path: "t1.png")
  context.dispose
end

t2 = Thread.new(browser) do |b|
  context = b.contexts.create
  page = context.create_page
  page.go_to("https://www.google.com/search?q=Ruby+static+typing")
  page.screenshot(path: "t2.png")
  context.dispose
end

t1.join
t2.join

browser.quit
```

## Development

After checking out the repo, run `bundle install` to install dependencies.

Then run `bundle exec rake test` to run the tests. You can also run `bin/console` for an interactive prompt to
experiment in.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the
version number in `version.rb`, and then run `bundle exec rake release`, which creates a git tag for the version,
pushes git commits and the tag, and pushes the `.gem` file to [rubygems.org](https://rubygems.org).


## Contributing

Bug reports and pull requests are welcome on [GitHub](https://github.com/rubycdp/ferrum).
