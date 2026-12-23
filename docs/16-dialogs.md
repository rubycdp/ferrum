---
sidebar_position: 16
---

# Dialogs

#### accept(text)

Accepts the dialog with the given text, or with the default prompt if there is one.

* text `String`

#### dismiss

Dismisses the dialog.

Callbacks run in the order they were added, and once one accepts or dismisses the dialog the rest are skipped. A dialog
that nobody handles is accepted with a warning.

```ruby
page.on(:dialog) do |dialog|
  if dialog.match?(/bla-bla/)
    dialog.accept
  else
    dialog.dismiss
  end
end
page.go_to("https://google.com")
```
