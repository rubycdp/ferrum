---
sidebar_position: 15
---

# Frames

Frames let you work with iframes and nested documents within a page. Each frame has its own execution context, and you
can interact with each one independently.

#### frames : `Array[Frame] | []`

Returns all the frames of the current page.

```ruby
page.go_to("https://www.w3schools.com/tags/tag_frame.asp")
page.frames # =>
# [
#   #<Ferrum::Frame @id="C6D104CE454A025FBCF22B98DE612B12" @parent_id=nil @name=nil @state=:stopped_loading @execution_id=1>,
#   #<Ferrum::Frame @id="C09C4E4404314AAEAE85928EAC109A93" @parent_id="C6D104CE454A025FBCF22B98DE612B12" @state=:stopped_loading @execution_id=2>,
#   #<Ferrum::Frame @id="2E9C7F476ED09D87A42F2FEE3C6FBC3C" @parent_id="C6D104CE454A025FBCF22B98DE612B12" @state=:stopped_loading @execution_id=3>,
#   ...
# ]
```

#### main_frame : `Frame`

Returns the page's main frame, the top of the tree and the parent of all other frames.

#### frame_by(\*\*options) : `Frame | nil`

Finds a frame by the given options.

* options `Hash`
    * :id `String` - the frame's unique id provided by the browser
    * :name `String` - the frame's name, if it has one

```ruby
page.frame_by(id: "C6D104CE454A025FBCF22B98DE612B12")
```

## Frame

#### id : `String`

The frame's unique id.

#### parent_id : `String | nil`

The parent frame's id if this frame is nested in another one.

#### parent : `Frame | nil`

The parent frame if this frame is nested in another one.

#### frame_element : `Node | nil`

Returns the element in which the window is embedded. It's `nil` for the main
frame and for a frame from a different origin than its parent, since the
same-origin policy hides `window.frameElement` from a cross-origin frame.

#### execution_id : `Integer`

The id of the execution context JS runs in. Each frame has its own context in
which JS evaluates.

#### name : `String | nil`

The frame's name, if it was given one.

#### state : `Symbol | nil`

The frame's current state, one of:

* `:started_loading`
* `:navigated`
* `:stopped_loading`
* `:canceled`

#### loader_id : `String | nil`

The id of the loader for the frame's current navigation, set once the frame navigates.

#### idle? : `Boolean`

Whether the frame has finished loading (`:stopped_loading` state). Frames in the `:canceled` state (execution context
torn down mid-navigation) aren't considered idle.

```ruby
page.go_to("https://example.com")
page.main_frame.idle? # => true
```

#### url : `String`

Returns the frame's location href.

```ruby
page.go_to("https://developer.mozilla.org/en-US/docs/Web/HTML/Element/iframe")
frame = page.frames[1]
frame.url # => https://interactive-examples.mdn.mozilla.net/pages/tabbed/iframe.html
```

#### title

Returns the frame's title.

```ruby
page.go_to("https://developer.mozilla.org/en-US/docs/Web/HTML/Element/iframe")
frame = page.frames[1]
frame.title # => HTML Demo: <iframe>
```

#### main? : `Boolean`

Whether the frame is the main frame of the page (the top of the tree).

```ruby
page.go_to("https://www.w3schools.com/tags/tag_frame.asp")
frame = page.frame_by(id: "C09C4E4404314AAEAE85928EAC109A93")
frame.main? # => false
```

#### page : `Page`

The page the frame belongs to. Use `frame.page.url` and `frame.page.title` for the top window.

```ruby
page.go_to("https://www.w3schools.com/tags/tag_frame.asp")
frame = page.frame_by(id: "C09C4E4404314AAEAE85928EAC109A93")
frame.page.url # => "https://www.w3schools.com/tags/tag_frame.asp"
```

#### html : `String`

Returns the HTML of the frame's whole document, `<html>` included.

```ruby
page.go_to("https://www.w3schools.com/tags/tag_frame.asp")
frame = page.frame_by(id: "C09C4E4404314AAEAE85928EAC109A93")
frame.html # => "<html><head></head><body></body></html>"
```

#### doctype

Returns the frame's doctype.

```ruby
page.go_to("https://www.w3schools.com/tags/tag_frame.asp")
page.main_frame.doctype # => "<!DOCTYPE html>"
```

#### content = html

Sets the frame's content.

* html `String`

```ruby
page.go_to("https://developer.mozilla.org/en-US/docs/Web/HTML/Element/iframe")
frame = page.frames[1]
frame.html # <html lang="en"><head><style>body {transition: opacity ease-in 0.2s; }...
frame.content = "<html><head></head><body><p>lol</p></body></html>"
frame.html # => <html><head></head><body><p>lol</p></body></html>
```

## Example

You can access a frame and then use finders to locate elements within that frame:

```ruby
page.go_to("https://example.com/page-with-iframe")
frame = page.at_xpath("//iframe").frame # => Frame
frame.at_xpath("//a[text() = 'Log in']") # => Node
```
