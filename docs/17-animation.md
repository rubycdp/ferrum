---
sidebar_position: 17
---

# Animation

You can slow down or speed up CSS animations.

#### playback_rate : `Numeric`

Returns the playback rate of CSS animations, `1` by default.


#### playback_rate = value

Sets the playback rate of CSS animations.

* value `Numeric`

```ruby
page.playback_rate = 2000
page.go_to("https://google.com")
page.playback_rate # => 2000
```
