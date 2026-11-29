---
sidebar_position: 14
---

# Emulation

#### set_viewport

Overrides device screen dimensions and emulates viewport. When `:mobile` is
`true`, this also enables touch emulation (`navigator.maxTouchPoints`,
`ontouchstart`) alongside the mobile viewport metrics.

* options `Hash`
  * :width `Integer`, viewport width. `0` by default
  * :height `Integer`, viewport height. `0` by default
  * :scale_factor `Float`, device scale factor. `0` by default
  * :mobile `Boolean | nil`, `true` emulates a mobile device with touch, `false` a desktop without touch, `nil` a
    desktop and leaves touch emulation as is. `nil` by default

```ruby
page.set_viewport(width: 1000, height: 600, scale_factor: 3)
```

`:width`, `:height`, and `:scale_factor` all default to `0`, which per the
[DevTools protocol](https://chromedevtools.github.io/devtools-protocol/tot/Emulation/#method-setDeviceMetricsOverride)
disables overriding that particular value. This means `mobile:` can be
enabled on its own, at the page's current size, without specifying a device
size preset:

```ruby
page.set_viewport(mobile: true)
```

Turning touch emulation off with `mobile: false` makes Chrome reset hover and pointer media features to the
detected input devices, which undoes `--blink-settings` overrides such as `primaryHoverType` until the next
navigation. Leave `:mobile` out unless the page was switched to mobile before.

#### viewport_size : `Array<Integer>`

The width and height of the viewport, `window.innerWidth` and `window.innerHeight`.

```ruby
page.viewport_size # => [1024, 768]
```

#### device_pixel_ratio : `Float`

How many physical pixels make one CSS pixel, `window.devicePixelRatio`. `set_viewport(scale_factor:)` changes it.

```ruby
page.device_pixel_ratio # => 1.0
```

#### document_size : `Array<Integer>`

The scroll width and height of the whole document, including the part outside the viewport.

```ruby
page.document_size # => [1024, 4000]
```
