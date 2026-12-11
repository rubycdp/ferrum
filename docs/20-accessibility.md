---
sidebar_position: 20
---

# Accessibility

Ferrum wraps the CDP [Accessibility](https://chromedevtools.github.io/devtools-protocol/tot/Accessibility/) domain,
so you can read the accessibility (AX) tree that assistive technologies such as screen readers rely on. The query
methods below work without enabling the domain first; you only need `enabled = true` for live AX events.

`page.accessibility` returns the `Ferrum::Accessibility` instance for a page.

:::note
The node-scoped methods (`node_for`, `partial_tree`, and `query` with a `node:`) send their command to the session
of the page that owns the node. They support same-process (same-target) iframes. Nodes in an out-of-process iframe
(OOPIF, a separate CDP target) can't be resolved, so these methods raise an error or return an empty result.
:::

#### node_for(node) : `AXNode | nil`

Returns the single non-ignored `AXNode` for a DOM node, or `nil`.

* node `Ferrum::Node`

```ruby
node = page.at_css("button")
page.accessibility.node_for(node) # => #<Ferrum::Accessibility::AXNode ...>
```

You can also get it from the node itself:

#### ax_node : `AXNode | nil`

`Node#ax_node` is a shortcut for `page.accessibility.node_for(self)`.

```ruby
page.at_css("button").ax_node.role # => "button"
```

#### partial_tree(\*\*options) : `Array[AXNode]`

Returns the partial AX tree for a DOM node.

* options `Hash`
    * :node `Ferrum::Node` **required**
    * :fetch_relatives `Boolean` whether to include related nodes, `false` by default

```ruby
node = page.at_css("form")
page.accessibility.partial_tree(node: node)
```

#### snapshot(\*\*options) : `Array[AXNode]`

Returns the full AX tree for the page.

* options `Hash`
    * :depth `Integer` how many levels deep to fetch, unlimited by default
    * :frame_id `String` limits the snapshot to the given frame

```ruby
page.accessibility.snapshot
```

#### root(\*\*options) : `AXNode | nil`

Returns the root `AXNode` of the document, or of a frame's document.

* options `Hash`
    * :frame_id `String` limits the result to the given frame

```ruby
page.accessibility.root
```

#### query(\*\*options) : `Array[AXNode]`

Queries the AX tree by accessible name, role or both.

* options `Hash`
    * :name `String` accessible name to match
    * :role `String` AX role to match, e.g. `"button"`
    * :node `Ferrum::Node` limits the query to this node's subtree, the whole page by default

```ruby
page.accessibility.query(role: "button")
page.accessibility.query(name: "Submit", role: "button")
```

#### enabled=(enabled)

Turns the CDP Accessibility domain on or off. You only need it for live AX events; the query methods above work
without it.

```ruby
page.accessibility.enabled = true
page.on("Accessibility.nodesUpdated") { |params| puts params["nodes"].size }
```

## AXNode

Represents a single [AXNode](https://chromedevtools.github.io/devtools-protocol/tot/Accessibility/#type-AXNode)
from the CDP Accessibility domain. The methods above return instances; you don't construct them directly.

#### role : `String | nil`

The AX role, e.g. `"button"`, `"heading"`.

#### name : `String | nil`

The accessible name.

#### description : `String | nil`

The accessible description.

#### value : `String | Numeric | Boolean | nil`

The raw CDP `AXValue#value`. Its type depends on the control, e.g. a checkbox's value is a boolean.

#### properties : `Hash`

ARIA/computed properties flattened to `name => value`, e.g. `{"focusable" => true}`.

#### ignored? : `Boolean`

Whether the node is ignored by the accessibility tree.

#### ignored_reasons : `Array | nil`

Why the node is ignored, if it is.

#### node_id : `String | nil`
#### backend_dom_node_id : `Integer | nil`
#### child_ids : `Array | nil`

Ids linking the AX node back to its DOM node and children in the AX tree.

#### to_h : `Hash`

The raw CDP AXNode hash.
