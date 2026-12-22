---
sidebar_position: 2
---

# Customization

Pass options to `Ferrum::Browser.new` to customize the browser, for example in your test setup:

``` ruby
Ferrum::Browser.new(options)
```

* options `Hash`
    * `:headless` (Boolean) - Whether to run the browser headless, `true` by default.
    * `:incognito` (Boolean) - Create an incognito profile for the browser startup window, `true` by default.
    * `:dockerize` (Boolean) - Pass the browser the flags it needs to run in a container, `false` by default.
    * `:xvfb` (Boolean) - Run the browser in a virtual framebuffer, `false` by default.
    * `:window_size` (Array) - The size of the browser window, `[width, height]`, `[1024, 768]` by default. It's
      the outer window, so the viewport is smaller by Chrome's toolbars: `[1024, 681]` headless with the default
      size. Use `page.resize(width:, height:)` to get an exact viewport. With `:xvfb` it's the virtual
      screen size too. It only applies to a Chrome that Ferrum starts. For a remote one, see
      [Docker](/docs/ferrum/docker#options-per-connection).
    * `:init_scripts` (Array[String | Hash]) - Paths to JS files or JS source code to run in every page and iframe
      before their own scripts, e.g. `["/path/to/script.js", { source: "window.secret = 'top'" }]`. Files are read in
      `Browser.new`. See `add_init_script` in [JavaScript](/docs/ferrum/javascript).
    * `:logger` (Object responding to `puts`, or a `Logger`) - When present, debug output is
      written to it, see [Logging](#logging).
    * `:slowmo` (Integer | Float) - Delay in seconds to wait before each command that acts on the page: input events,
      focus, file selection, script calls, viewport changes, reload, history navigation and dialog handling.
      Useful with a headful browser, so you have time to see the changes.
    * `:timeout` (Numeric) - How long a call waits for the browser, in seconds, `FERRUM_DEFAULT_TIMEOUT` or 5 by
      default. `go_to`, `refresh` and `await_navigation` wait for the page to load within it. A call that only sends
      commands, like `evaluate` or `at_css`, waits for the browser's answer. A call that runs out raises
      `Ferrum::TimeoutError`. Pass `timeout:` to `go_to`, `refresh` or `await_navigation` to change it for one
      call, or wrap calls in `Ferrum::Deadline.within` to bound them together, see [Timeouts](#timeouts).
    * `:browser_path` (String) - Path to the Chrome binary, or to an Opera or Edge one. You can also set the
      `BROWSER_PATH` environment variable, e.g. `BROWSER_PATH=some/path/chrome bundle exec rspec`.
    * `:browser_options` (Hash) - Additional command line options, e.g. `{ "ignore-certificate-errors" => nil }`,
      [see them all](https://peter.sh/experiments/chromium-command-line-switches/).
    * `:ignore_default_browser_options` (Boolean) - Ferrum passes a number of default
      options to the browser. Set this to `true` to pass only the options from
      `:browser_options`, plus the required ones.
    * `:port` (Integer) - Remote debugging port for headless Chrome.
    * `:host` (String) - Host Ferrum connects to when it spawns the browser, `127.0.0.1` by default.
      Chrome always listens on `127.0.0.1` regardless of this option, so the host must resolve to `127.0.0.1` for
      Ferrum to connect.
    * `:url` (String) - URL of a running Chrome instance. When it's set, Ferrum
      doesn't spawn a browser process.
    * `:ws_url` (String) - WebSocket URL of a running Chrome instance. When it's set, Ferrum
      doesn't spawn a browser process. It takes priority over `:url`, so there's no point in setting both.
    * `:process_timeout` (Integer) - How long to wait for the Chrome process to
      respond on startup, or to connect to the browser at `:url` or `:ws_url`.
    * `:ws_max_receive_size` (Integer) - The largest message to accept from Chrome
      over the WebSocket, in bytes, 64MB by default. A larger incoming message
      causes a `Ferrum::DeadBrowserError`.
    * `:ssl_context` (OpenSSL::SSL::SSLContext) - TLS settings for connecting to the
      browser at an `https` `:url` or a `wss` `:ws_url`. By default the certificate and
      the host name are verified against the system's trusted certificates. Pass a
      context that trusts your own certificate, or one with `verify_mode`
      `OpenSSL::SSL::VERIFY_NONE` to skip verification.
    * `:proxy` (Hash) - Proxy settings, [read more](/docs/ferrum/proxy)
    * `:save_path` (String) - Where every context saves downloaded files, see [Downloads](/docs/ferrum/downloads).
    * `:env` (Hash) - Environment variables to pass to the browser process

## Logging

With `:logger`, or `FERRUM_LOG` set to print to `$stdout`, Ferrum writes two channels:

* `protocol` - every CDP message sent (`▶`) and received (`◀`). String values longer than 1024 characters, such as
  Base64 screenshots, are cut; set `FERRUM_LOG_VALUE_LENGTH` to another length, or to `0` to keep them whole.
* `browser` - what the Chrome process Ferrum launched writes to stdout and stderr.

`FERRUM_LOG` picks what's written, as a comma-separated list:

```sh
FERRUM_LOG=*                         # everything, what to attach to a bug report
FERRUM_LOG=*,-browser                # everything but Chrome's output
FERRUM_LOG=*,-Network.*,-Target.*    # leave out CDP messages whose method matches
FERRUM_LOG=Page.*,Runtime.evaluate   # only CDP messages whose method matches
FERRUM_LOG=0                         # nothing, even with :logger
```

Items with a dot are CDP method patterns, a leading `-` leaves things out and wins over the rest, and a response is
kept or dropped with the command it answers. Without `FERRUM_LOG`, `:logger` gets everything.

`FERRUM_LOG_FORMAT` picks how CDP messages look. `json` writes each message as JSON alone, one per line and never
colored, for tools such as `jq`. `annotated` puts the command id and method in front of each CDP message, one line
each, and gives a response the method of its command and how long the answer took. Params, results and events stay
whole JSON:

```
▶ 1.623 #23 Page.navigate {"url":"http://127.0.0.1:5000/console_log"} @4E470240
    ◀ 1.637 #23 Page.navigate 14ms {"frameId":"325D8B09…","loaderId":"64738D2F…"} @4E470240
    ◀ 1.640 Runtime.consoleAPICalled {"type":"warning","args":[{"type":"string","value":"hey"}],…} @4E470240
```

Without `FERRUM_LOG_FORMAT`, lines look as they always have, `▶ 1.623 {"id":23,"method":"Page.navigate",...}`.

Written to a terminal, lines are colored with the basic ANSI colors, which follow the terminal's light or dark theme:
arrows are colored by kind (sent, response, error, event), methods are bold and times dimmed. The text stays the
same, and files, pipes, `StringIO` and `Logger`s get it without colors, as does a terminal when `NO_COLOR` is set.
`FERRUM_LOG_COLOR=always` or `never` overrides both.

A `Logger` gets every line at debug level, with `ferrum:protocol` or `ferrum:browser` as program name, and nothing is
built when its level is higher.

Console messages aren't logged. Subscribe to them with [`page.on(:console)`](/docs/ferrum/javascript#console) and
write them wherever you like.

Chrome's output is also kept when nothing is logged: `browser.process.output.lines` holds its last 100 lines, and
`ProcessTimeoutError#output` has them when Chrome doesn't start.

## The crashpad handler

Chrome starts two `chrome_crashpad_handler` processes per browser on Linux. Their only job is to collect and upload
crash reports, which an automated browser has no use for. Ferrum still doesn't disable them, because there is no safe
way to do it.

Handlers Chrome starts on Linux:

| Chrome | `--headless` | `--headless=new` | headful |
|---|---|---|---|
| 127 and older | 0 | 2 | 2 |
| 128 and newer | 2 | 2 | 2 |

New headless always starts them. What changed in 128 is what bare `--headless` *means*: before it, that selected old
headless, a separate lightweight shell with no crash handler; from 128 on it selects new headless, which is full
Chrome. Headful has always behaved like new headless.

### No flag turns them off safely

| Flag | What it does |
|---|---|
| `--disable-breakpad` | Stops crash *reporting*, not the handler process |
| `--disable-crash-reporter` | Same |
| `--no-crashpad` | Not a Chromium switch at all, so Chrome ignores it |
| `--disable-crashpad-for-testing` | Real, and it does stop them, but it breaks the browser |

:::danger
Do not pass `--disable-crashpad-for-testing`. It is named `for-testing` because it is meant for Chromium's own test
harness, where the process tree is fully controlled. In a normally launched browser, child processes die at startup
with `Crashing due to FD ownership violation`, and the network service crash-loops.

The failure is hard to spot: the browser process survives, so it starts normally and CDP answers every command.
There is no network service behind it, so every navigation returns `net::ERR_ABORTED` and the document stays
`about:blank`.
:::

### Operating system differences

On macOS one handler starts rather than two, and it exits when the browser does, so nothing accumulates.

It is also invisible to `pstree`, because it double-forks and reparents to launchd and is therefore never a
descendant of the process that started Chrome. Look for it globally instead:

```console
$ ps -Ao pid=,ppid=,comm= | grep crashpad
13270     1 .../Helpers/chrome_crashpad_handler
```

`ppid` is `1`, and the pid usually lands just after Chrome's own.

### Why this matters most in Docker

The handler is harmless outside a container. It is not in Chrome's process group, so the signal Ferrum sends on
teardown never reaches it. It doesn't need to, because it watches the browser and exits by itself once Chrome is gone.
What is left behind is an exit status, and because the handler double-forks away from Chrome its parent is pid 1.
Collecting it is the job of an init process at PID 1, and a container doesn't have one, so the handlers pile up as
`<defunct>` entries. See [Docker](/docs/ferrum/docker).

## Examples

```ruby
# Run in headful mode with custom window size
Ferrum::Browser.new(headless: false, window_size: [1920, 1080])

# Connect to an existing Chrome instance
Ferrum::Browser.new(url: "http://localhost:9222")

# Set custom timeout and slowmo for debugging
Ferrum::Browser.new(timeout: 10, slowmo: 0.5)

# Use custom Chrome binary
Ferrum::Browser.new(browser_path: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")

# Add custom browser options
Ferrum::Browser.new(browser_options: { "disable-web-security" => nil })
```

## Timeouts

Every call that talks to the browser can raise `Ferrum::TimeoutError`, and `Ferrum::DeadBrowserError` when the browser is
gone, even where nothing looks like a request, like `page.cookies.each`. Each call waits at most the `:timeout` option.

To bound a group of calls by one budget, wrap them in `Ferrum::Deadline.within`. Every call made in the block by the
same thread shares what is left of it, and a call can only shorten it, never extend it:

```ruby
Ferrum::Deadline.within(10) do
  page.go_to("https://example.com")
  page.cookies.to_a
  page.evaluate("document.title")
end
# => raises Ferrum::TimeoutError from the first call that runs out of the 10 seconds
```

Blocks nest, and the shorter budget wins. Other threads, such as event callbacks, don't inherit the budget, so open a
block of their own there.
