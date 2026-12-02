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
	-- Controls (CONTRACT.md order).
	HzButton = require("@self/button"),
	HzIconButton = require("@self/icon_button"),
	HzSegmented = require("@self/segmented"),
	HzChip = require("@self/chip"),
	HzTag = require("@self/tag"),
	HzSwitch = require("@self/switch"),
	HzField = require("@self/field"),
	icons = require("@self/icons"),
	tone = require("@self/tone"),
	control = require("@self/control"),
	tokens = require("@self/tokens"),
	-- Structure (CONTRACT.md order).
	HzListGroup = require("@self/list").HzListGroup,
	HzRow = require("@self/list").HzRow,
	HzCard = require("@self/card"),
	HzSectionLabel = require("@self/section_label"),
	HzLargeTitle = require("@self/large_title"),
	HzNavBar = require("@self/nav_bar"),
	HzTabBar = require("@self/tab_bar"),
	-- Composite (CONTRACT.md order).
	HzSheet = require("@self/sheet"),
	HzToast = require("@self/toast"),
	HzComposer = require("@self/composer"),
	HzActionBar = require("@self/action_bar"),
	HzCodeBlock = require("@self/code_block"),
}
