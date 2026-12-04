;; extends

; Object keys written as strings take the key color, like JSON keys.
((pair
  key: (string) @property)
  (#set! priority 101))

; Zed's TS/JS query rules, for the Zed Dark theme (colors/zed-dark.lua). Other
; themes leave the @zed.* groups undefined, so these captures change nothing
; there.

; Capitalized names are types (also Date, Promise, Map: no builtin color);
; ALL_CAPS names are constants.
((identifier) @zed.type (#lua-match? @zed.type "^[A-Z]") (#set! priority 102))
((identifier) @zed.constant (#lua-match? @zed.constant "^_*[A-Z][A-Z%d_]*$") (#set! priority 103))

; window, document, console, ... are plain variables.
((identifier) @zed.variable
  (#any-of? @zed.variable "arguments" "module" "console" "window" "document")
  (#set! priority 102))

; Destructured names (const { t } = ...) are properties.
((object_pattern (shorthand_property_identifier_pattern) @zed.property) (#set! priority 102))
((object_pattern (object_assignment_pattern (shorthand_property_identifier_pattern) @zed.property))
  (#set! priority 102))

; Object keys written as strings stay strings.
((pair key: (string) @zed.string) (#set! priority 102))

; The `${` `}` of a template string are special (`?` of an optional name and
; other special punctuation stay text).
((template_substitution ["${" "}"] @zed.special) (#set! priority 102))
