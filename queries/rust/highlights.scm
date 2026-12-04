;; extends

; Zed's Rust query rules, for the Zed Dark theme (colors/zed-dark.lua). Other
; themes leave the @zed.* groups undefined, so these captures change nothing
; there.

; Attribute names and their arguments are attribute-colored: #[derive(...)],
; #[cfg(test)], #[diesel(table_name = users)].
((attribute_item (attribute (identifier) @zed.attribute)) (#set! priority 101))
((inner_attribute_item (attribute (identifier) @zed.attribute)) (#set! priority 101))
((attribute_item (attribute (token_tree (identifier) @zed.attribute))) (#set! priority 101))
((attribute_item (attribute (token_tree (token_tree (identifier) @zed.attribute)))) (#set! priority 101))
((attribute_item (attribute (token_tree (token_tree (token_tree (identifier) @zed.attribute))))) (#set! priority 101))

; `crate` and `super` are keywords (use crate::..., pub(crate)).
([(crate) (super)] @zed.keyword (#set! priority 101))

; Lifetimes are plain text.
((lifetime ["'" (identifier)] @zed.variable) (#set! priority 104))

; Capitalized names are types (enum variants, Some/Ok, Self::new, derive
; names); ALL_CAPS names are constants.
((identifier) @zed.type (#lua-match? @zed.type "^[A-Z]") (#set! priority 102))
((identifier) @zed.constant (#lua-match? @zed.constant "^_*[A-Z][A-Z%d_]*$") (#set! priority 103))
