---
sidebar_position: 8
---

# Downloads

`page.downloads`

#### files `Array<Ferrum::Download>`

Every download the page started, finished or not.

```ruby
page.go_to("http://localhost/attachment.pdf")
page.downloads.files # => [#<Ferrum::Download @guid="11a68745-..." @suggested_filename="attachment.pdf" @state=:completed>]
```

#### await_download(timeout: 5) { } : `Ferrum::Download` | `nil`

Runs the block and waits for the download it starts to finish, `completed?` or `canceled?`. Returns `nil` if it
doesn't finish within `timeout`, 5 seconds by default. `await_download!` raises `Ferrum::TimeoutError` instead. Also on
`page`.

```ruby
page.go_to("http://localhost/page")
download = page.await_download { page.at_css("#download").click }
download.path # => "/tmp/attachment.pdf"
page.await_download! { page.go_to("http://localhost/attachment.pdf") }
```

#### Ferrum::Download

* `guid` `String` the download's id
* `url` `String` where the file is downloaded from
* `suggested_filename` `String` the name the server or the link suggested
* `frame_id` `String` the frame that started the download
* `path` `String | nil` where Chrome saved the file once it's completed, named after `guid` with `behavior: :allowAndName`
* `state` `Symbol | nil` `:in_progress`, `:completed` or `:canceled`, with `completed?` and `canceled?`
* `received_bytes`, `total_bytes` `Integer | nil`
* `to_h` `Hash` the raw CDP event params

#### set_behavior(\*\*options)

Sets behavior in case of file to be downloaded.

* options `Hash`
    * :save_path `String` absolute path of where to store the file
    * :behavior `Symbol` `deny | allow | allowAndName | default`, `allow` by default

```ruby
page.go_to("https://example.com/")
page.downloads.set_behavior(save_path: "/tmp", behavior: :allow)
```
