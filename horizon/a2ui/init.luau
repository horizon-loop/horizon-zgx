--!nonstrict
-- A2UI 1.0 for horizon-zgx: an agent sends a flat list of components from a
-- catalog plus a data model; a session applies its messages and the views
-- draw them with horizon-zgx components, sending the user's actions back.
-- The public API is in API.md beside this file.
--
--   local a2ui = require("@horizon").a2ui
--   local session = a2ui.session { on_send = function(message, text) … end }
--   session:process(text)
--   return a2ui.HzA2uiSurface { session = session, surface = "main" }

local render = require("@self/render")
require("@self/render/basic")
require("@self/render/horizon")

return table.freeze({
	-- Sessions and their surfaces' views.
	-- With an `id` and no `store`, the session keeps its record in `ui.state`.
	session = function(options: any?)
		local o = options
		if o ~= nil and o.id ~= nil and o.store == nil then
			o = table.clone(o)
			o.store = render.state_store()
		end
		return require("@self/session").new(o)
	end,
	HzA2uiSurface = render.HzA2uiSurface,
	-- Component renderers: `register(name, render(ctx) -> Node)`.
	register = render.register,
	renderer = render.renderer,
	-- The protocol core, for hosts and tests.
	json = require("@self/json"),
	error = require("@self/error"),
	catalog = require("@self/catalog"),
	processor = require("@self/processor"),
	message = require("@self/message"),
	functions = require("@self/functions"),
	data_model = require("@self/data_model"),
	BASIC_CATALOG_ID = require("@self/catalog").BASIC_CATALOG_ID,
	HORIZON_CATALOG_ID = require("@self/catalog").HORIZON_CATALOG_ID,
})
