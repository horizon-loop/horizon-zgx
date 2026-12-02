-- HzBlueprint's stories: the web demo diagram (horizon-ui fixtures.ts
-- DEMO_BLUEPRINT) at its demo step, in its second flow, with a group
-- opened, in a phone-width column, and gpui's release diagram at a set
-- height. Reduced motion holds the current edge's dashes still.

local horizon = require("@horizon")
local demo = require("../blueprint_demo")

local HzBlueprint = horizon.HzBlueprint
local D, R = demo.DEMO, demo.RELEASE

local function blueprint(d: any, extra: { [string]: any }): () -> Node
	return function(): Node
		local props: { [string]: any } = {
			title = d.title,
			nodes = d.nodes,
			groups = d.groups,
			edges = d.edges,
			flows = d.flows,
		}
		for k, v in extra do
			props[k] = v
		end
		return ui.column { p = "$horizon.space.16", HzBlueprint(props) }
	end
end

return {
	{
		id = "blueprint",
		component = "HzBlueprint",
		w = 816,
		h = 556,
		bg = "$horizon.color.canvas",
		build = blueprint(D, { step = 3 }),
	},
	{
		id = "blueprint-flow",
		component = "HzBlueprint",
		w = 816,
		h = 556,
		bg = "$horizon.color.canvas",
		build = blueprint(D, { flow = "answer", step = 2 }),
	},
	{
		id = "blueprint-group",
		component = "HzBlueprint",
		w = 816,
		h = 562,
		bg = "$horizon.color.canvas",
		build = blueprint(D, { step = 3, level = "client" }),
	},
	{
		id = "blueprint-narrow",
		component = "HzBlueprint",
		w = 390,
		h = 624,
		bg = "$horizon.color.canvas",
		build = blueprint(D, { step = 3, level = "client" }),
	},
	{
		id = "blueprint-own",
		component = "HzBlueprint",
		w = 816,
		h = 436,
		bg = "$horizon.color.canvas",
		build = blueprint(R, { step = 2, height = 300 }),
	},
}
