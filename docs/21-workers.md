---
sidebar_position: 21
---

# Workers

Ferrum discovers dedicated workers (`new Worker`), shared workers (`new SharedWorker`) and service workers
(`navigator.serviceWorker.register`) spawned anywhere in a context.

Ferrum connects to dedicated and shared workers automatically as soon as it discovers them, so there's no need to
wait for them. Service workers are different: attaching to a service worker's session keeps Chrome from ever
terminating it while the connection stays open, so Ferrum only discovers them and doesn't connect unless you ask for
it with `attach_target`.

#### workers : `Array<Worker>`

Returns all dedicated and shared workers spawned by pages in this context, already connected.

```ruby
page.execute <<~JS
  new Worker(URL.createObjectURL(new Blob(
    ["self.onmessage = () => self.postMessage(1 + 1)"],
    { type: "application/javascript" }
  )))
JS

sleep 0.1 # give Ferrum a moment to discover and connect to it

worker = browser.workers.first # => #<Ferrum::Worker @target_id="..." @url="blob:...">
worker.evaluate("1 + 1") # => 2
```

#### service_workers : `Array<Target>`

Returns service worker targets registered in this context. Unlike `workers`, these are plain `Target` objects and
aren't connected. Call `attach_target` first if you want to interact with one.

```ruby
page.evaluate(%(await navigator.serviceWorker.register("/sw.js")))

sleep 0.1

target = browser.service_workers.first # => #<Ferrum::Target @id="..." @type="service_worker">
target.connected? # => false
```

A response that came from the service worker instead of the network reports `from_service_worker?`:

```ruby
page.evaluate(%(await (await fetch("/cached")).text()))
page.network.response.from_service_worker? # => true
```

#### attach_target(target_id) : `Boolean`

Manually attaches to a target discovered via `service_workers`. Once attached, `target.worker` returns a connected
`Worker` for it, as it does for a dedicated or shared worker.

```ruby
target = browser.service_workers.first
browser.attach_target(target.id)
target.worker.evaluate("1 + 1") # => 2
```

Attaching keeps the service worker alive for as long as the connection is open, so only attach to the ones you intend
to talk to.

## Worker

A dedicated or shared worker spawned by a page. Unlike `Page`, it has no DOM, frames, mouse/keyboard or navigation
history. It has a single global execution context and its own network activity, reachable through `worker.network`.

#### target_id : `String`

The worker's CDP target id.

#### url : `String`

The worker's script URL, e.g. a `blob:` URL for a worker created from an inline `Blob`, which is common for dedicated
and shared workers.

#### network : `Network`

Same API as `page.network`, see [Network](/docs/ferrum/network). Use it to assert on requests the worker made on its
own, independently of the page that spawned it.

```ruby
worker.network.wait_idle
worker.network.traffic # => [#<Ferrum::Network::Exchange, ...]
```

#### console : `Console`

Same API as `page.console`, see [JavaScript](/docs/ferrum/javascript#console). It collects the worker's own
`console.*` calls and uncaught exceptions.

```ruby
worker.console.map(&:text) # => ["from worker"]
```

#### evaluate / execute / evaluate_handle

Same API as on `Page` and `Frame`, see [JavaScript](/docs/ferrum/javascript). A worker has a single execution
context, so there's no frame to target.

```ruby
worker.evaluate("1 + 1") # => 2
```

#### on(:request) / on(:auth) / on(:console)

Subscribes to the worker's own network interception events, like `page.on(:request)` (see the `intercept` method in
[Network](/docs/ferrum/network)), or to its new console messages.

#### close

Closes the underlying CDP target and the worker's own connection.

```ruby
worker.close
```

## Example

Spawn a worker from the page, wait for Ferrum to discover it, and read back a result it computes and posts to the page:

```ruby
page.go_to
page.execute <<~JS
  window.worker = new Worker(URL.createObjectURL(new Blob(
    ["self.onmessage = (e) => self.postMessage(e.data * 2)"],
    { type: "application/javascript" }
  )))
  window.worker.onmessage = (e) => { window.result = e.data }
JS

worker = nil
until worker
  worker = browser.workers.first
  sleep 0.05
end

page.execute("window.worker.postMessage(21)")
sleep 0.1
page.evaluate("window.result") # => 42
```
