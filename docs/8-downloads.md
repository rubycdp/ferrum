---
sidebar_position: 8
---

# Downloads

Chrome decides where and whether to save files per context, so `context.downloads` controls that and tracks the
downloads of every page in the context. `browser.downloads` does the same for the default context. `page.downloads`
tracks only the downloads a single page started, from its own frames or from a popup it opened.

Without `:save_path`, Chrome cancels downloads. They still show up in `files` and `await_download` as `canceled?`.

## context.downloads

#### set_behavior(\*\*options)

Sets where and whether every page of the context saves files. The `:save_path` browser option sets it for every
context Ferrum creates and for the browser's own.

* options `Hash`
    * :save_path `String` absolute path of where to store the files, required for `:allow` and `:allow_and_name`
    * :behavior `Symbol` `:allow` (default), `:allow_and_name` names every file after its `guid`, `:deny`, or
      `:default`, Chrome's own behavior

```ruby
browser.downloads.set_behavior(save_path: "/tmp")
context = browser.contexts.create
context.downloads.set_behavior(behavior: :deny)
```

#### files `Array<Ferrum::Download>`

Every download any page of the context started, finished or not.

```ruby
browser.downloads.set_behavior(save_path: "/tmp")
browser.create_page.go_to("http://localhost/attachment.pdf")
browser.downloads.files # => [#<Ferrum::Download @guid="11a68745-..." @suggested_filename="attachment.pdf" @state=:completed>]
```

#### await_download(timeout: 5) { } : `Ferrum::Download` | `nil`

Runs the block and waits for the download it starts in any page of the context to finish, `completed?` or
`canceled?`. Returns `nil` if it doesn't finish within `timeout`, 5 seconds by default. `await_download!` raises
`Ferrum::TimeoutError` instead.

## page.downloads

#### files `Array<Ferrum::Download>`

Every download the page started, finished or not.

#### await_download(timeout: 5) { } : `Ferrum::Download` | `nil`

Same as above, for the downloads the page starts, including those from popups it opens. Also available on `page` and
`browser`, where it uses the page's downloads.

```ruby
browser.downloads.set_behavior(save_path: "/tmp")
page.go_to("http://localhost/page")
download = page.await_download { page.at_css("#download").click }
download.path # => "/tmp/attachment.pdf"
page.await_download! { page.go_to("http://localhost/attachment.pdf") }
```

## Ferrum::Download

* `guid` `String` the download's id
* `url` `String` where the file is downloaded from
* `suggested_filename` `String` the name the server or the link suggested
* `frame_id` `String` the frame that started the download
* `path` `String | nil` where Chrome saved the file once it's completed, named after `guid` with
  `behavior: :allow_and_name`
* `state` `Symbol | nil` `:in_progress`, `:completed` or `:canceled`, with `completed?` and `canceled?`
* `received_bytes`, `total_bytes` `Integer | nil`
* `to_h` `Hash` the raw CDP event params
