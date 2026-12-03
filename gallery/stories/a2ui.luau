-- A2UI surfaces drawn by horizon/a2ui's renderer (HzA2uiSurface): the
-- Basic Catalog's components in horizon-native's basic-catalog-all, framed as
-- horizon-ui's A2UI preview page frames it (a 760 column, 24 padding, on the
-- canvas), and the specification's contact form, framed as horizon-gpui's
-- kitchensink frames it (560 wide, 16 padding). Web references:
-- tools/references/a2ui.tsx (horizon-ui's `HorizonA2UISurface` drawing the
-- same streams).

local horizon = require("@horizon")
local a2ui = horizon.a2ui
local streams = require("@self/a2ui_streams")

local function surface(stream: string, id: string, pad: string): Node
	local session = a2ui.session {}
	session:process(streams[stream])
	return ui.column {
		w_full = true,
		p = pad,
		a2ui.HzA2uiSurface { session = session, surface = id, w_full = true },
	}
end

return {
	{
		id = "a2ui-basic-catalog-all",
		component = "HzA2uiSurface",
		w = 760,
		h = 900,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return surface("basic-catalog-all", "basic-catalog-all", "$horizon.space.24")
		end,
	},
	{
		id = "a2ui-contact-form",
		component = "HzA2uiSurface",
		w = 560,
		h = 720,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return surface("contact-form", "contact_form_1", "$horizon.space.16")
		end,
	},
}
