# Ferrum - high-level API to control Chrome in Ruby

## [Documentation](https://docs.rubycdp.com/docs/ferrum/introduction)

<img align="right"
     width="160" height="160"
     alt="Ferrum logo"
     src="https://raw.githubusercontent.com/rubycdp/ferrum/main/logo.svg?sanitize=true">

Ferrum is a clean, high-level Ruby API for Chrome. It runs headless by default,
and you can switch it to headful mode. All you need is Ruby and [Chrome](https://www.google.com/chrome/) or [Chromium](https://www.chromium.org/).
Ferrum talks to the browser over the [Chrome DevTools Protocol](https://chromedevtools.github.io/devtools-protocol/), with _no_
Selenium, WebDriver or ChromeDriver in between. Ferrum uses raw CDP because Chrome
can do many things through it that WebDriver barely supports, since WebDriver
has to keep one design across all browsers.

* [Cuprite](https://github.com/rubycdp/cuprite) is a pure Ruby driver for [Capybara](https://github.com/teamcapybara/capybara) built on Ferrum.
* [Vessel](https://github.com/rubycdp/vessel) is a high-level web crawling framework built on Ferrum and Mechanize.

<br clear="right">

<a href="https://gem.coop/updates/2026-fellowship/"><img align="left" width="80" alt="Gem Fellowship 2026 winner" src="https://gem.coop/updates/2026-fellowship/2026.png"></a>

Ferrum 1.0 was funded by the [Gem Fellowship](https://gem.coop/fellowship/) 2026, a grant program by
[gem.coop](https://gem.coop) and [Contributed Systems](https://contribsys.com).
Thank you!

<br clear="left">

## Install

Don't install Chrome or Chromium from your Linux distribution's packages: they are
often outdated or unofficial. Download it from the official source for [Chrome](https://www.google.com/chrome/) or [Chromium](https://www.chromium.org/getting-involved/download-chromium).
Ferrum looks for the Chrome binary in `PATH` or `BROWSER_PATH`, or you can pass its
path to the browser instance with `:browser_path`, see
[Customization](https://docs.rubycdp.com/docs/ferrum/customization).

Add this to your `Gemfile` and run `bundle install`.

``` ruby
gem "ferrum"
```

Or skip installing Chrome and run it in a container with our images, see
[Docker](https://docs.rubycdp.com/docs/ferrum/docker#our-images-recommended):

```shell
docker run --rm -p 3000:3000 ghcr.io/rubycdp/chromium
```

```ruby
browser = Ferrum::Browser.new(url: "http://localhost:3000")
```

## Quick start

Navigate to a website and save a screenshot:

```ruby
browser = Ferrum::Browser.new
browser.go_to("https://google.com")
browser.screenshot(path: "google.png")
browser.quit
```

When you call methods on the browser, Ferrum creates and keeps a default page for you: all the methods above go to
the `page` created in the browser's `default_context`. Creating a page yourself and working with it is preferred:

```ruby
browser = Ferrum::Browser.new
page = browser.create_page
page.go_to("https://google.com")
input = page.at_xpath("//input[@name='q']")
input.focus.type("Ruby headless driver for Chrome", :Enter)
page.at_css("a > h3").text # => "rubycdp/ferrum: Ruby Chrome/Chromium driver - GitHub"
browser.quit
```

Evaluate some JavaScript to get the full width and height of the page:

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

Pass arguments by name, and the script can use them as variables instead of
reading `arguments[0]`:

```ruby
page.evaluate("a + b", a: 1, b: 2) # => 3
page.evaluate("el.getAttribute(name)", el: page.at_css("a"), name: "href")
```

A script that is a function or arrow declaration is used as-is and takes its
arguments positionally, in the order it declares them:

```ruby
page.evaluate(<<~JS, 1, 2)
  function(a, b) {
    const sum = a + b;
    return sum * 3;
  }
JS
```

You can use `await` directly, and Ferrum awaits the promise a function
declaration returns:

```ruby
page.evaluate("await fetch(url).then(r => r.text())", url: "/api")
```

`timeout:` limits how long the script may run, in seconds, before Ferrum raises
`Ferrum::ScriptTimeoutError`. It defaults to the page timeout and is the only
reserved keyword.

Use `#execute` when you only want the side effects, `#evaluate_handle` when you
want to keep a value in the browser and pass it back in later, and
`Ferrum::Node#evaluate` to run a script with `this` bound to an element:

```ruby
page.execute("window.scrollBy(0, 100)")

list = page.evaluate_handle("document.querySelectorAll('li')")
page.evaluate("Array.from(nodes).map(n => n.textContent)", nodes: list)

page.at_css("input").evaluate("this.value")
```

Some scripts written for Ferrum before 0.21 behave differently now, see
[upgrading](docs/24-upgrading.md#javascript).

Move the mouse any way you like:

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

## Development

After checking out the repo, run `bundle install` to install dependencies.

Then run `bundle exec rake test` to run the tests, or `bin/console` for an interactive prompt to experiment in.

To install this gem on your machine, run `bundle exec rake install`. To release a new version, update the version
number in `version.rb` and run `bundle exec rake release`. It creates a git tag for the version, pushes the commits
and the tag, and pushes the `.gem` file to [rubygems.org](https://rubygems.org).


## Contributing

Bug reports and pull requests are welcome on [GitHub](https://github.com/rubycdp/ferrum).

## Sponsorship

If you or your company use Ferrum, please consider [sponsoring its development](https://github.com/sponsors/rubycdp).
Sponsorship pays for maintenance, bug fixes and new features.

We don't sell advertising: no backlinks, SEO placements, banners or promotion of any kind in the README, documentation
or website. Please don't email us about it.

## License

The gem is available as open source under the terms of the
[MIT License](https://opensource.org/licenses/MIT).
