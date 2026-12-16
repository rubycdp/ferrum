---
sidebar_position: 19
---

# Tracing

`tracing.record` creates a trace file that you can open in Chrome DevTools or in the
[timeline viewer](https://chromedevtools.github.io/timeline-viewer/).

```ruby
page.tracing.record(path: "trace.json") do
  page.go_to("https://www.google.com")
end
```

#### tracing.record(\*\*options) : `String` | `true`

Records a trace while the block runs and returns the trace data from the `Tracing.tracingComplete` event. When `path`
is given, it saves the data to that file and returns `true` instead.

* options `Hash`
    * :path `String` file to save the data to, `nil` by default
    * :encoding `Symbol` `:base64` | `:binary` return the data as Base64 or raw. `:binary` by default
    * :timeout `Float` how long to wait for the data to finish streaming before raising an error, the page timeout by default
    * :screenshots `Boolean` capture screenshots in the trace, `false` by default
    * :trace_config `Hash<String, Object>` config for
      [trace](https://chromedevtools.github.io/devtools-protocol/tot/Tracing/#type-TraceConfig), for categories
      see [getCategories](https://chromedevtools.github.io/devtools-protocol/tot/Tracing/#method-getCategories),
      only one trace config can be active per browser at a time.
