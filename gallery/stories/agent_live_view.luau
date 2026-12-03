-- HzAgentLiveView: the web's demo (acting on the billing dashboard, the
-- mock browser with its cursor at rest) and the design preview's `Done`
-- (the preview's Frame: the mock browser without a cursor). Rendered
-- static (`horizon.static`, the gallery's): the live dot rests. Web
-- references: tools/references/web_data.tsx.

local horizon = require("@horizon")
local HzAgentLiveView = horizon.HzAgentLiveView

local function noop() end

-- components/ai/fixtures.ts DEMO_LIVE_LOG.
local DEMO_LOG = {
	{ time = "10:42:07", text = "Opened Billing, then Plans" },
	{ time = "10:42:11", text = "Read the current plan table" },
	{ time = "10:42:19", text = "Selected the Pro plan row" },
	{ time = "10:42:26", text = "Changed the seat limit to 25" },
	{ time = "10:42:31", text = "Saving the draft" },
}

local DONE_LOG = {
	{ time = "10:42:07", text = "Opened Billing, then Plans" },
	{ time = "10:42:19", text = "Selected the Pro plan row" },
	{ time = "10:42:26", text = "Changed the seat limit to 25" },
	{ time = "10:42:31", text = "Saved the draft" },
	{ time = "10:42:40", text = "Published the plan change" },
}

local function pad(child: Node): Node
	return ui.column { w_full = true, p = "$horizon.space.16", child }
end

return {
	{
		id = "agent-live-view",
		component = "HzAgentLiveView",
		w = 760,
		h = 442,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(HzAgentLiveView {
				agent_name = "Apollo",
				task = "Updating billing dashboard",
				state = "acting",
				frame = HzAgentLiveView.MockBrowser { active = true },
				log = DEMO_LOG,
				progress = 45,
				on_pause = noop,
				on_stop = noop,
				on_take_over = noop,
			})
		end,
	},
	{
		id = "agent-live-view-done",
		component = "HzAgentLiveView",
		w = 760,
		h = 442,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(HzAgentLiveView {
				agent_name = "Apollo",
				task = "Updated the billing dashboard",
				state = "done",
				frame = HzAgentLiveView.MockBrowser { url = "billing.example.test/plans", cursor = false },
				log = DONE_LOG,
				progress = 100,
				on_take_over = noop,
			})
		end,
	},
}
