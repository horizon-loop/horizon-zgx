-- horizon-zgx: HorizonUI's components for zgx.
--
--   local horizon = require("@horizon")
--   horizon.HzTheme.setup()
--
-- Every module here requires its siblings with `@self/…`, so the library
-- works wherever it is put: required as `@horizon/…` (a `.luaurc` alias or a
-- host package) or as `@app/horizon/…`. Components are added below, one line
-- each, in the order of CONTRACT.md's list.

return {
	HzTheme = require("@self/theme"),
	hzDepth = require("@self/depth"),
	control = require("@self/control"),
	tokens = require("@self/tokens"),
}
