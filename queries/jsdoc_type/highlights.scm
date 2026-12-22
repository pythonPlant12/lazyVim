; inherits: typescript

; The text is a type, parsed as an expression: every name in it is a type,
; also `string` in `{string}`.
([(identifier) (property_identifier)] @type
  (#set! priority 101))
