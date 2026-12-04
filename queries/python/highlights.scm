;; extends

; Dict keys written as strings take the key color, like JSON keys.
((pair
  key: (string) @property)
  (#set! priority 101))

; Zed Dark (colors/zed-dark.lua): dict keys written as strings stay strings,
; as in Zed. Other themes leave @zed.string undefined, so this changes nothing
; there.
((pair key: (string) @zed.string) (#set! priority 102))
