---
sidebar_position: 12
---

# Headers

`page.headers`

#### get : `Hash`

Returns all headers.

#### set(headers)

Replaces all headers with the given ones.

* headers `Hash` key-value pairs, for example `"User-Agent" => "Browser"`

`User-Agent` and `Accept-Language` are only sent with requests, like any other header; `navigator` and the client
hints stay as they are. Use [network.emulate(user_agent:, accept_language:)](/docs/ferrum/network)
to override both the header and what the page reports.

#### add(headers)

Adds the given headers to the ones already set.

* headers `Hash` key-value pairs, for example `"Referer" => "http://example.com"`

#### clear

Clears all headers, along with the user agent or language they set.
