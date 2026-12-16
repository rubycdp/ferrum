---
sidebar_position: 24
---

# Upgrading to 1.0

This page lists every breaking change from 0.20 to 1.0. 0.21, 0.22 and 1.0 each remove what the release before them
deprecated, and change some behavior without a warning. [CHANGELOG.md](https://github.com/rubycdp/ferrum/blob/main/CHANGELOG.md)
has the full list of each release.

## Step by step

The quickest way is to go through the releases one at a time:

1. Upgrade to the next release: 0.20.2, then 0.21, then 0.22.
2. Run your code or suite with `FERRUM_DEPRECATION_WARNINGS=raise`. Every deprecated call then raises and names the
   line that made it. Fix them until nothing raises.
3. Read that release's part of [Changes without a warning](#changes-without-a-warning) and check your code against it.

Then upgrade to 1.0, which removes what 0.22 deprecated.

## Removed APIs

| Removed | Use instead | Gone in |
|---|---|---|
| `evaluate_async`, `evaluate_func`, `evaluate_on` | `evaluate`, `node.evaluate`, see [JavaScript](#javascript) | 0.21 |
| `FERRUM_JS_API` | nothing, the new API is the only one | 0.21 |
| `headers.add(permanent:)`, `page.referrer`, `page.referrer=` | `go_to(url, referrer:)` | 0.21 |
| `:browser_name` | `:browser_path` to run Edge or Opera | 0.21 |
| `cookie.sameparty?`, `same_party?` | nothing, Chrome dropped SameParty cookies | 0.21 |
| `Ferrum::ServerError`, `Browser::Options::Base` | nothing raises it, `Browser::Options::Chrome` | 0.21 |
| `Mouse::CLICK_WAIT`, `Page::GOTO_WAIT` | `Page::NAVIGATION_WAIT` | 0.21 |
| `goto`, `go`, `reload`, `reload!` | `go_to`, `refresh`, `refresh!` | 0.22 |
| `current_url`, `current_title` | `url`, `title`, or `frame.page.url` for the top window | 0.22 |
| `body` | `html` | 0.22 |
| `frame.set_content` | `content=` | 0.22 |
| `wait_for_navigation`, `wait_for_navigation!`, `wait_for_reload` | `await_navigation(watch:)`, `await_navigation { }` | 0.22 |
| `wait_for_selector` | `wait_css`, `wait_xpath` | 0.22 |
| `network.wait_for_idle`, `wait_for_idle!` | `wait_idle`, `wait_idle!`, `duration:` is `interval:` | 0.22 |
| `network.idle?(n)` | `idle?(connections: n)` | 0.22 |
| `downloads.wait` | `page.await_download { }` | 0.22 |
| `node.wait_for_stop_moving` | `wait_still` | 0.22 |
| `node.scroll_into_view`, `node.axnode`, `node[name]` | `scroll`, `ax_node`, `property(name)` | 0.22 |
| `node.find_position` | `pinpoint`, offsets are from the center unless `position: :top` | 0.22 |
| `click(mode:, keys:)` | `button: :right`, `count: 2`, `modifiers:` | 0.22 |
| `click(wait:)`, `mouse.up(wait:)`, `mouse.down(wait:)` | `navigation_wait:` | 0.22 |
| `mouse.scroll_by(x, y)`, `scroll_to(x, y)` | `scroll_by(x:, y:)`, `scroll_to(x:, y:)` | 0.22 |
| `accessibility.enable`, `disable` | `accessibility.enabled = true/false` | 0.22 |
| `cookies.all` | `to_a`, or `map(&:name)` for the names | 0.22 |
| `contexts.each { \|id, context\| }` | `each { \|context\| }`, `context.id` | 0.22 |
| `context.windows`, `browser.windows`, `target.window?` | `await_page { }`, `pages(&:opener_id)`, `target.opener_id` | 0.22 |
| `request_id` of intercepted and auth requests | `id` | 0.22 |
| `post_data` of requests | `body` | 0.22 |
| `type`, `type?` of requests and responses | `resource_type`, `resource_type?` | 0.22 |
| `timestamp`, `monotonic_time` of `Network::Error` | `time` | 0.22 |
| `disable_javascript`, `bypass_csp(enabled:)`, `network.cache(disable:)` | `javascript = false`, `bypass_csp =`, `cache =` | 0.22 |
| `offline_mode`, `emulate_network_conditions` | `offline = true`, `throttle` | 0.22 |
| `{ "objectId" => id }` passed to `evaluate` | the `RemoteObject` from `evaluate_handle` | 0.22 |
| `:js_errors` | `page.console` with `source: :exception`, `page.on(:console)` | 0.22 |
| `:pending_connection_errors`, `PendingConnectionsError` | `go_to!`, it raises `NavigationTimeoutError` | 0.22 |
| `flatten: false` | nothing, every page shares one connection | 0.22 |
| `:protocol_timeout`, `browser.protocol_timeout`, `FERRUM_PROTOCOL_TIMEOUT` | `:timeout` | 0.22 |
| `FERRUM_DEBUG` | `FERRUM_LOG=*` | 0.22 |
| `FERRUM_CLICK_WAIT`, `FERRUM_GOTO_WAIT` | `FERRUM_NAVIGATION_WAIT` | 0.22 |
| `Ferrum::NotImplementedError` | nothing raises it | 0.22 |
| `page.close_connection`, `worker.close_connection` | nothing, events stop once Chrome detaches the page | 0.22 |
| `Target#page=` | `create_page`, set pages up with `browser.on_page` | 0.22 |
| `Network::AUTHORIZE_BLOCK_MISSING` | nothing, `authorize` takes an optional block | 0.22 |
| `Browser::Options::BASE_URL_SCHEMA` | `BASE_URL_SCHEMES` | 0.22 |
| `:extensions`, `browser.add_extension`, `browser.extensions` | `:init_scripts`, `add_init_script`, `init_scripts` | 1.0 |
| `network.clear(:traffic)`, `network.clear(:cache)` | `clear_traffic`, `clear_cache` | 1.0 |
| `browser.reset` | `browser.contexts.reset` | 1.0 |

## Changes without a warning

### 0.21

#### JavaScript

Every script runs the new way: keyword arguments are named parameters, promises are awaited, every statement runs and
the last one's value is returned, and `node.evaluate` returns nodes and dates. Plain expressions and positional
arguments, such as `evaluate("document.title")` or `evaluate("arguments[0] + 1", 1)`, work as before. Run your suite on
0.20 with `FERRUM_JS_API=new` to get 0.21's behavior before you upgrade. These scripts behave differently:

| Script | < 0.21 | >= 0.21 | Notes |
|---|---|---|---|
| `evaluate("arguments[0].foo", foo: 1)` | `1` | `nil` | keywords are named parameters now, write `evaluate("foo", foo: 1)` |
| `evaluate("[arguments[0], arguments[1]]", 1, foo: 2)` | `[1, { "foo" => 2 }]` | `ArgumentError` | positional and keyword arguments can't be mixed, pass `{ foo: 2 }` in braces |
| `evaluate("a(); b")` | `a()`'s value, `b` never runs | `b`'s value | every statement runs, the last one's value is returned |
| `evaluate("\n  window.ran = true\n")` | `nil`, nothing runs | `true` | the line break no longer ends the `return`, check it's safe to run |
| `evaluate("Promise.resolve(1)")` | `{}` | `1` | promises are awaited, `void` keeps one from being awaited |
| `node.evaluate("this.parentNode")` | `{}` | `Ferrum::Node` | |
| `node.evaluate("new Date(0)")` | `{}` | `"1970-01-01T00:00:00.000Z"` | |
| `evaluate_async("arguments[0](1)", 5)` | `1` | `NoMethodError` | `evaluate("await …", timeout: 5)` |
| `evaluate_func("function(a) { return a }", 1)` | `1` | `NoMethodError` | `evaluate("function(a) { return a }", 1)`, with `on:` use `node.evaluate` |
| `evaluate_on(node: node, expression: "this.id")` | `"main"` | `NoMethodError` | `node.evaluate("this.id")` |
| `evaluate_on(node: link, expression: "this.click()", wait: 0.1)` | waits for the new page | `NoMethodError` | `page.await_navigation!(watch: 0.1) { link.evaluate("this.click()") }` |

#### Return values

- Commands without a result return `nil` instead of `true`, `self` or Chrome's response: `set_viewport`, `resize`,
  `stop`, `close`, `activate`, `execute`, `remove_script_on_new_document`, `dialog.accept`/`dismiss`,
  `network.intercept`/`emulate`, `headers.add`/`set`/`clear`, `cookies.set`/`remove`/`clear`/`load`, `console.clear`,
  `browser.close`, `context.dispose`, `contexts.dispose` and `worker.close`.
- `node.remove`, `select_file` and `execute` return the node.
- `refresh`, `back` and `forward` return `nil` when the page doesn't load in time; use `refresh!`, `back!` and
  `forward!` to raise.
- `browser.targets` and `context.targets` return a copy of the hash.
- `pdf(path:)` returns the number of bytes written, like `screenshot(path:)`.

#### Input

- `click(offset:)` and `hover(offset:)` measure `x` and `y` from the center; pass `position: :top` for the top-left
  corner.
- `node.click` takes `button:`, `count:` and `modifiers:` like `mouse.click`, and holds the keys of `keyboard.hold`.
- `keyboard.modifiers` and `held_modifiers` are internal; pass `modifiers:` as key names.
- `keyboard.down` and `up` raise `ArgumentError` for a modifier like `:shift`; use `hold`.

#### Callbacks and interception

- `on(:request)`, `on(:auth)` and `on(:dialog)` callbacks form a chain: they run in order, the rest are skipped once one
  handles the object, and an unhandled request is continued. They get only the object, without `index` and `total`;
  use `handled?`.
- `on` with a raw CDP event yields only the params.

#### Cookies

`page.cookies` holds the cookies the page sees; it used to return every cookie in the context. Use `browser.cookies`
or the context's `cookies` for those. `set` and `remove` default to the page's host, `clear` keeps other domains, and
`store`/`load` are on the context only.

#### Timeouts and commands

- One `timeout` covers the whole call for `go_to`, `refresh`, `click`, `keyboard.type`, `wait_css`, the script methods
  and others. They used to restart it for each command they sent.
- Creating pages and contexts follows `timeout`.
- `client.command` needs `timeout:` and has no `async: true`; use `client.notify`. `page.command` doesn't take `wait:`;
  wrap it in `await_navigation`.
- `page.event` is `page.idle`, a `Ferrum::Concurrency::Cell`.
- `NoSuchPageError` is a `NoSuchTargetError`.

### 0.22

#### JavaScript

- A command cut off by a navigation raises `ExecutionContextDestroyedError` instead of `NodeNotFoundError` or
  `BrowserError`, and isn't retried.
- A `Node` or `RemoteObject` argument from a previous page or another isolated world raises `ForeignObjectError`
  instead of `NodeNotFoundError`.

#### Downloads

- `downloads.files` and `await_download` return `Ferrum::Download` objects instead of event hashes; `to_h` has the raw
  params.
- `set_behavior` moved from `page.downloads` to `context.downloads` and `browser.downloads`. It takes `:allow_and_name`
  instead of `:allowAndName`, and needs `save_path:` only for `:allow` and `:allow_and_name`.
- `page.downloads` lists only the page's own downloads.

#### Network

- The first `on(:request)` or `on(:auth)` turns interception on; `network.intercept` only narrows what's paused.
  `on(:request)` without `intercept` intercepts requests now.
- A pattern given to `intercept` narrows `authorize`, `blacklist=` and `whitelist=` too.
- `User-Agent` and `Accept-Language` set through `headers` are only sent with requests; they no longer change what
  `navigator` reports. Use `network.emulate(user_agent:, accept_language:)`.

#### Browser

- A `wss://` connection verifies the browser's certificate and host name. A self-signed one needs `:ssl_context`.
- `window_bounds` returns symbol keys with `window_state:`, the same shape `window_bounds=` takes.
- Bad arguments raise `ArgumentError` instead of `RuntimeError` or `Ferrum::Error`: an unknown mouse button,
  `cookies.remove` without `:domain` or `:url`, a relative `go_to` without `:base_url`, a relative `:save_path`.

### 1.0

- Ruby 3.3 or newer is required.
- `websocket-driver` 0.9.1, `concurrent-ruby` 1.3.7 and `addressable` 2.10 or newer are required.
