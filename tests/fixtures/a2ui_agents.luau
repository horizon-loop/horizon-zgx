--!nonstrict
-- HorizonUI's agent components on A2UI surfaces (horizon/a2ui/render/horizon/agents.luau),
-- for tests/a2ui/agents.test.luau: horizon-ui's fixtures approval-card, diff-review,
-- question, review-finding, blueprint and run-summary, and a surface of the rest (Markdown,
-- CodeBlock, PlanChecklist with onToggle, DecisionCard, WorkflowGraph, InsightCarousel).
-- What the session sends goes to `sent` (JSON text), each surface's data model to `models`.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local a2ui = horizon.a2ui
local J = a2ui.json
local fixtures = require("@self/a2ui/fixtures")

local sent = ui.state("sent", {} :: { string })
local models = ui.state("models", {} :: { [string]: any })

local session = a2ui.session {
	on_send = function(_, text)
		sent:push(text)
	end,
}

session:subscribe(function(id)
	local surface = session.processor:surface(id)
	models:set_key(id, if surface then J.to_plain(surface.data.root) else nil)
end)

local errors = 0
for _, name in { "approval-card", "diff-review", "question", "review-finding", "blueprint", "run-summary" } do
	errors += #session:process(fixtures[`{name}.json`])
end

local misc = ([=[[
{"version":"1.0","createSurface":{"surfaceId":"misc","catalogId":"CATALOG",
 "dataModel":{"applied":false,"choice":"","stream":true}}},
{"version":"1.0","updateComponents":{"surfaceId":"misc","components":[
 {"id":"root","component":"Column","children":["md","code","plan","decision"]},
 {"id":"md","component":"Markdown","source":"Some **bold** words","streaming":{"@path":"/stream"}},
 {"id":"code","component":"CodeBlock","code":"fun main() {}","language":"kotlin","filename":"Main.kt",
  "applied":{"@path":"/applied"},"onApply":{"event":{"name":"code.apply"}},"onInsert":{"event":{"name":"code.insert"}}},
 {"id":"plan","component":"PlanChecklist","title":"Steps","onToggle":{"event":{"name":"plan.toggle"}},
  "items":[{"id":"s1","label":"Read the code","status":"done"},{"id":"s2","label":"Fix the bug","status":"pending"}]},
 {"id":"decision","component":"DecisionCard","title":"Pick one","value":{"@path":"/choice"},"onConfirm":{"event":{"name":"decision.confirm","context":{"choice":{"@path":"/choice"}}}},
  "options":[{"id":"a","title":"Option A","description":"The first"},{"id":"b","title":"Option B","description":"The second"}]}]}},
{"version":"1.0","createSurface":{"surfaceId":"flow","catalogId":"CATALOG",
 "dataModel":{"call":{"id":"t9","tool":"bash","title":"Run the suite","status":"success",
  "args":{"zeta":"last first","alpha":2,"mid":{"b":1,"a":[true]}}}}}},
{"version":"1.0","updateComponents":{"surfaceId":"flow","components":[
 {"id":"root","component":"Column","children":["tool","carousel","graph"]},
 {"id":"tool","component":"ToolRun","call":{"@path":"/call"}},
 {"id":"graph","component":"WorkflowGraph","onNodeClick":{"event":{"name":"graph.click"}},
  "nodes":[{"id":"start","label":"Start","kind":"trigger","status":"done"},{"id":"work","label":"Work","kind":"agent","status":"running"}],
  "edges":[{"from":"start","to":"work"}]},
 {"id":"carousel","component":"InsightCarousel","pageSize":1,
  "insights":[{"id":"i1","title":"Latency","value":"120 ms","delta":-4},{"id":"i2","title":"Errors","value":"0.2%"}]}]}},
{"version":"1.0","createSurface":{"surfaceId":"ask","catalogId":"CATALOG",
 "dataModel":{"label":"Pick this","hint":"What about search?","more":""}}},
{"version":"1.0","updateComponents":{"surfaceId":"ask","components":[
 {"id":"root","component":"Question","title":"Where should notes live?","allowMore":true,
  "options":[{"id":"sqlite","label":"SQLite"},{"id":"json","label":"JSON files"}],
  "moreText":{"@path":"/more"},"morePlaceholder":{"@path":"/hint"},"submitLabel":{"@path":"/label"}}]}},
{"version":"1.0","createSurface":{"surfaceId":"plain","catalogId":"CATALOG"}},
{"version":"1.0","updateComponents":{"surfaceId":"plain","components":[
 {"id":"root","component":"Question","title":"Ship it?","allowMore":true,
  "options":[{"id":"yes","label":"Yes"},{"id":"no","label":"No"}]}]}}
]]=]):gsub("CATALOG", a2ui.HORIZON_CATALOG_ID)
errors += #session:process(misc)

-- The test drives the data: `applied` marks the CodeBlock applied.
local applied = ui.state("applied", false)
ui.effect(function()
	if applied:get() then
		session:process([=[{"version":"1.0","updateDataModel":{"surfaceId":"misc","path":"/applied","value":true}}]=])
	end
end)
ui.state("errors", errors)

-- Which surface shows (the test sets it): one at a time, so all of it is on screen.
local view = ui.state("view", "approval")

local function surface(id: string): Node
	return ui.column {
		id = "surface",
		w = 760,
		p = "$horizon.space.24",
		bg = "$horizon.color.surface",
		a2ui.HzA2uiSurface { session = session, surface = id, w_full = true },
	}
end

return horizon.HzTheme {
	theme = "light",
	ui.switch(view, {
		approval = function(): Node
			return surface("approval")
		end,
		review = function(): Node
			return surface("review")
		end,
		["retry-policy"] = function(): Node
			return surface("retry-policy")
		end,
		["review-212"] = function(): Node
			return surface("review-212")
		end,
		architecture = function(): Node
			return surface("architecture")
		end,
		run = function(): Node
			return surface("run")
		end,
		misc = function(): Node
			return surface("misc")
		end,
		flow = function(): Node
			return surface("flow")
		end,
		ask = function(): Node
			return surface("ask")
		end,
		plain = function(): Node
			return surface("plain")
		end,
	}),
}
