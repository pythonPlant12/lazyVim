;; extends

; Zed Dark (colors/zed-dark.lua): `null` and `undefined` as types are builtin
; types, as in Zed. Other themes leave @zed.* undefined, so this changes nothing
; there.
((literal_type [(null) (undefined)] @zed.keyword) (#set! priority 102))
