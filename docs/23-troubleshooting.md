---
sidebar_position: 23
---

# Troubleshooting

Find the error or the symptom below. Most sections point to the chapter that explains it in full.

## Look first

Before changing anything, see what Ferrum and Chrome are doing:

```sh
FERRUM_LOG=* bundle exec ruby script.rb    # every CDP message and Chrome's own output
```

```ruby
browser = Ferrum::Browser.new(headless: false, slowmo: 0.5)  # watch it, with a pause before each command
browser.debug                                                # open the page in Chrome's DevTools
browser.process.output.lines                                 # Chrome's last 100 lines of output
browser.version                                              # the Chrome and protocol versions
```

[Logging](/docs/ferrum/customization#logging) explains how to narrow the log down.

## Chrome doesn't start

**`Ferrum::BinaryNotFoundError`**: Ferrum looks for Chrome and Chromium in the usual install locations and on `PATH`.
Point it to the binary:

```ruby
Ferrum::Browser.new(browser_path: "/usr/bin/chromium")
```

or set `BROWSER_PATH=/usr/bin/chromium` for every browser.

**`Ferrum::ProcessTimeoutError`**: Chrome started but didn't print its WebSocket URL in time. Its output is in the error:

```ruby
rescue Ferrum::ProcessTimeoutError => e
  puts e.output
```

- A slow or loaded machine, a first start on CI: raise `:process_timeout`, or set `FERRUM_PROCESS_TIMEOUT`.
- `Running as root without --no-sandbox is not supported`: pass `dockerize: true` or set `FERRUM_CHROME_DOCKERIZE=true`,
  or better, run as a regular user. See [Docker](/docs/ferrum/docker#in-your-apps-container).
- Chrome can't write its profile or crash dumps: `HOME` must point to a writable directory.
- Chromium aborts on Alpine (musl) and crashes under amd64 emulation on ARM. Use a Debian-based image for your
  machine's architecture, or [our images](/docs/ferrum/docker#our-images-recommended).

## Connecting to a remote browser

**`Ferrum::NoWebSocketUrlError`**: `:url` asks `/json/version` for the WebSocket URL. Some services don't serve it or
return an address you can't reach, like `0.0.0.0`. Pass the WebSocket URL directly with `:ws_url`.

**`Ferrum::ConnectTimeoutError`**: nothing answered within `:process_timeout`. Check the host, the port and the
firewall.

**TLS errors** on `https` and `wss`: Ferrum verifies the certificate and the host name. For a self-signed certificate
pass an `OpenSSL::SSL::SSLContext` that trusts it as `:ssl_context`.

**Options that do nothing**: Ferrum doesn't start a remote browser, so `:browser_path`, `:browser_options`,
`:window_size`, `:headless` and the `:proxy` server don't reach it. Set them on the service; for our images, see
[Options per connection](/docs/ferrum/docker#options-per-connection). A proxy can still be set per
context with `browser.create_page(new_context: true, proxy: { ... })`.

**Downloads and uploads**: paths are on the browser's machine, not yours. Share a directory between the two; see
[Files](/docs/ferrum/docker#files).

## `Ferrum::DeadBrowserError`

The connection to Chrome was lost. Read the message and the log for why:

- **Chrome crashed.** Usually memory: a container limit, or a small `/dev/shm` if you dropped Ferrum's
  `disable-dev-shm-usage` flag. Give the container more memory or close pages you no longer need.
- **The message names `ws_max_receive_size`.** A message from Chrome, such as a huge screenshot or `evaluate` result,
  went over the limit. Raise `:ws_max_receive_size` or return less.
- **A remote service ended the session**, e.g. by a session timeout or a concurrency limit. Check its settings.
- **Something else quit the browser**, like another thread or test worker sharing it.

## `Ferrum::TimeoutError`

Every call waits at most `:timeout`, 5 seconds by default. Raise it with the option or `FERRUM_DEFAULT_TIMEOUT`, pass
`timeout:` to a single call, or bound a group of calls with `Ferrum::Deadline.within`. See
[Timeouts](/docs/ferrum/customization#timeouts).

`go_to` returns `nil` instead of raising when the page doesn't load in time. Use `go_to!` to get a
`Ferrum::NavigationTimeoutError`. A page that never stops loading, e.g. because of a long-polling request, can be
loaded with `go_to` and checked with `network.wait_idle` or `wait_until`.

## JavaScript errors

| Error | What happened |
|---|---|
| `Ferrum::JavaScriptError` | The script threw; `class_name`, `message` and `stack_trace` say what and where |
| `Ferrum::NoExecutionContextError` | No JavaScript context to run in: the frame is gone or still navigating |
| `Ferrum::ExecutionContextDestroyedError` | The page navigated while the script ran; the script may have run already, so it isn't retried |
| `Ferrum::NodeNotFoundError` | The node was removed from the page; find it again |
| `Ferrum::ForeignObjectError` | A `Node` or `RemoteObject` from a previous page or another isolated world was passed as an argument |
| `Ferrum::ResultTooDeepError` | The returned object is nested too deeply to serialize; return less of it |

## Clicking and typing

**`Ferrum::NodeMovingError`**: the node kept moving, e.g. during an animation. Wait with `node.wait_still` first.

**`Ferrum::CoordinatesNotFoundError`**: the node has no box on the page because it's hidden, detached or zero-sized.

**The click lands on something else**: `click` clicks at the node's position, so whatever is on top of it gets the
click. Scroll it into view with `node.scroll` and check for overlays.

## Processes pile up

Check whether the leftover Chrome processes are dead or alive (see [Diagnosing](/docs/ferrum/docker#diagnosing)):

- **`<defunct>`**: your Ruby process is pid 1 in a container, and nothing collects Chrome's finished children. Run the
  container with an init, see [An init is required](/docs/ferrum/docker#an-init-is-required).
- **Alive**: the browsers were never quit. Call `browser.quit` in an `ensure`, or `at_exit` for a browser shared by
  tests.

Don't add `--disable-crashpad-for-testing` to get rid of `chrome_crashpad_handler` processes: it breaks Chrome's
network service. See [The crashpad handler](/docs/ferrum/customization#the-crashpad-handler).

## Reporting a bug

Open an issue at [rubycdp/ferrum](https://github.com/rubycdp/ferrum/issues) with:

- The versions of Ferrum, Chrome (from `browser.version`) and Ruby, and the OS.
- The smallest script that shows the problem.
- Its output with `FERRUM_LOG=*`.
