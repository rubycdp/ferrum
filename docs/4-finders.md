---
sidebar_position: 4
---

# Finders

#### at_css(selector, \*\*options) : `Node` | `nil`

Finds the first node that matches the selector. Runs `document.querySelector`
within the document, or within the `:within` node when it's given.

* selector `String`
* options `Hash`
  * :within `Node` | `nil`

```ruby
page.go_to("https://github.com/")
page.at_css("a[aria-label='Issues you created']") # => Node
```

#### css(selector, \*\*options) : `Array<Node>` | `[]`

Finds all nodes that match the selector. Runs `document.querySelectorAll`
within the document, or within the `:within` node when it's given.

* selector `String`
* options `Hash`
  * :within `Node` | `nil`

```ruby
page.go_to("https://github.com/")
page.css("a[aria-label='Issues you created']") # => [Node]
```

#### at_xpath(selector, \*\*options) : `Node` | `nil`

Finds the first node that matches the XPath.

* selector `String`
* options `Hash`
  * :within `Node` | `nil`

```ruby
page.go_to("https://github.com/")
page.at_xpath("//a[@aria-label='Issues you created']") # => Node
```

#### xpath(selector, \*\*options) : `Array<Node>` | `[]`

Finds all nodes that match the XPath.

* selector `String`
* options `Hash`
  * :within `Node` | `nil`

```ruby
page.go_to("https://github.com/")
page.xpath("//a[@aria-label='Issues you created']") # => [Node]
```

#### wait_css(selector, \*\*options) : `Node` | `nil`

#### wait_xpath(selector, \*\*options) : `Node` | `nil`

Polls `at_css` or `at_xpath` until a node matches the selector and returns it, or `nil` if none does within
`timeout`. `wait_css!` and `wait_xpath!` raise `Ferrum::TimeoutError` instead.

* selector `String`
* options `Hash`
  * :within `Node` | `nil`
  * :timeout `Numeric` how long to keep trying, the page timeout by default
  * :interval `Numeric` seconds to sleep between attempts, `0.05` by default

```ruby
page.go_to("https://github.com/")
page.wait_css("a[aria-label='Issues you created']") # => Node
page.wait_xpath!("//a[@aria-label='Issues you created']") # => Node
```

#### url : `String`

Returns the page's `location.href`. On a frame, `url` returns the frame's own URL, see [Frames](/docs/ferrum/frames).

```ruby
page.go_to("https://google.com/")
page.url # => "https://www.google.com/"
```

#### title : `String`

Returns the page's title.

```ruby
page.go_to("https://google.com/")
page.title # => "Google"
```

#### html : `String`

Returns the HTML of the whole document, `<html>` included.

```ruby
page.go_to("https://google.com/")
page.html # => '<html itemscope="" itemtype="http://schema.org/WebPage" lang="ru"><head>...
```
