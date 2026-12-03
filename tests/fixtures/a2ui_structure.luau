--!nonstrict
-- HorizonUI's structure components on an A2UI surface (horizon/a2ui/render/horizon/structure.luau),
-- for tests/a2ui/structure.test.luau: PropertyGrid, Timeline, Tree, ResourceTable, DataGrid,
-- ProgressSteps, Accordion, Stepper. What the session sends goes to `sent` (JSON text), the
-- data model to `model`.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local a2ui = horizon.a2ui
local J = a2ui.json

local sent = ui.state("sent", {} :: { string })
local model = ui.state("model", {} :: any)

local session = a2ui.session {
	on_send = function(_, text)
		sent:push(text)
	end,
}

session:subscribe(function(id)
	local surface = session.processor:surface(id)
	if surface then
		model:set(J.to_plain(surface.data.root))
	end
end)

local text = ([=[[
{"version":"1.0","createSurface":{"surfaceId":"s","catalogId":"CATALOG",
 "dataModel":{"sel":"","picked":[],"step":0,
  "steps":[{"id":"b","label":"Build","status":"done"},{"id":"t","label":"Test","status":"active"}]}}},
{"version":"1.0","updateComponents":{"surfaceId":"s","components":[
 {"id":"root","component":"Column","children":["grid","timeline","tree","resources","data","progress","accordion","stepper"]},
 {"id":"grid","component":"PropertyGrid","collapsibleGroups":true,
  "rows":[{"key":"Region","value":"eu-west-1","mono":true},{"key":"Owner","value":"Ana","group":"People"}]},
 {"id":"timeline","component":"Timeline",
  "items":[{"id":"e1","title":"Deployed","time":"12:00","status":"done","icon":"Check"},{"id":"e2","title":"Verifying","status":"active"}]},
 {"id":"tree","component":"Tree","selected":{"@path":"/sel"},"expanded":["src"],"onActivate":{"event":{"name":"open"}},
  "nodes":[{"id":"src","label":"src","kind":"folder","children":[{"id":"main","label":"main.rs","kind":"rust","status":"modified"}]},
   {"id":"readme","label":"README.md","kind":"md"}]},
 {"id":"resources","component":"ResourceTable",
  "rows":[{"id":"r1","name":"api-gateway","type":"Service","status":"ok","updated":"2m ago","size":"12 MB"}]},
 {"id":"data","component":"DataGrid","selectable":true,"selected":{"@path":"/picked"},"density":"compact",
  "sort":{"key":"n","dir":"desc"},"onRowActivate":{"event":{"name":"row"}},
  "columns":[{"key":"name","header":"Name","sortable":true},{"key":"n","header":"Runs","align":"right","sortable":true,"minWidth":60}],
  "rows":[{"id":"x1","name":"Alpha","n":3},{"id":"x2","name":"Beta","n":7}]},
 {"id":"progress","component":"ProgressSteps","orientation":"vertical","steps":{"@path":"/steps"}},
 {"id":"accordion","component":"Accordion","type":"single","variant":"card","value":["logs"],
  "items":[{"value":"logs","title":"Logs","content":"logs_body","meta":"3"},{"value":"env","title":"Environment","content":"env_body"}]},
 {"id":"logs_body","component":"Text","text":"Log body"},
 {"id":"env_body","component":"Text","text":"Env body"},
 {"id":"stepper","component":"Stepper","current":{"@path":"/step"},"children":["plan_body","apply_body"],"onFinish":{"event":{"name":"finish"}},
  "steps":[{"id":"plan","label":"Plan"},{"id":"apply","label":"Apply"}]},
 {"id":"plan_body","component":"Text","text":"Plan body"},
 {"id":"apply_body","component":"Text","text":"Apply body"}]}}
]]=]):gsub("CATALOG", a2ui.HORIZON_CATALOG_ID)
local errors = session:process(text)
ui.state("errors", #errors)

-- The test drives the data: `push` replaces the progress steps in the model.
local push = ui.state("push", 0)
ui.effect(function()
	if push:get() > 0 then
		session:process(([=[{"version":"1.0","updateDataModel":{"surfaceId":"s","path":"/steps",
 "value":[{"id":"b","label":"Build","status":"done"},{"id":"t","label":"Test","status":"done"},{"id":"d","label":"Deploy","status":"active"}]}}]=]))
	end
end)

return horizon.HzTheme {
	theme = "light",
	ui.column {
		id = "surface",
		w = 760,
		p = "$horizon.space.24",
		bg = "$horizon.color.surface",
		a2ui.HzA2uiSurface { session = session, surface = "s", w_full = true },
	},
}
