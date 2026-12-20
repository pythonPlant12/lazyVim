-- Load autocmd feature modules in their original registration order.
require("autocmds.window")
require("autocmds.formatting")
require("autocmds.window_state")
require("autocmds.diff_wrap")
require("features.diff_cursor").setup() -- the other diff pane's cursor stays on a shown line
require("themes.engine") -- applies theme colors to plugin UIs (was autocmds/highlights.lua)
require("features.import_hl").setup() -- imported names take their LSP token color
require("features.caps_constant").setup() -- ALL_CAPS variables keep the constant color
require("features.theme_cursor").setup() -- the theme's cursor colors
require("autocmds.matchpairs")
require("autocmds.winbar")
require("autocmds.integrations")
require("autocmds.buffers")
require("autocmds.macro_recording")
require("autocmds.diagnostics")
