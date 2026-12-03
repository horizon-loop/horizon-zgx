--!nonstrict
-- HorizonUI's display and feedback components on an A2UI surface
-- (horizon/a2ui/render/horizon/display.luau), for tests/a2ui/display.test.luau:
-- Badge, Tag, ResourceChip, Avatar, AvatarStack, StatusPill, DeltaPill, Stat,
-- Sparkline, ProgressBar, InlineAlert, Banner, EmptyState, ErrorCard. What the
-- session sends goes to `sent` (JSON text); `errors` counts what processing
-- refused.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local a2ui = horizon.a2ui

local sent = ui.state("sent", {} :: { string })

local session = a2ui.session {
	on_send = function(_, text)
		sent:push(text)
	end,
}

local text = ([=[[
{"version":"1.0","createSurface":{"surfaceId":"s","catalogId":"CATALOG",
 "dataModel":{"status":"Deploying","progress":30,"trend":[1,3,2,5],"people":[{"name":"Ada Lovelace"},{"name":"Grace Hopper"}],
  "delta":12.4}}},
{"version":"1.0","updateComponents":{"surfaceId":"s","components":[
 {"id":"root","component":"Column","children":["badge","tag","tag_plain","chip","chip_off","avatar","stack","pill","delta","stat",
  "spark","bar","bar_busy","alert","banner","empty","error"]},
 {"id":"badge","component":"Badge","label":{"@path":"/status"},"tone":"success","variant":"solid","size":"sm","icon":"check"},
 {"id":"tag","component":"Tag","label":"frontend","color":"cat-3","icon":"GitBranch","onRemove":{"event":{"name":"untag"}}},
 {"id":"tag_plain","component":"Tag","label":"backend"},
 {"id":"chip","component":"ResourceChip","name":"horizon-ui","monogram":"HU","color":"cat-5","onClick":{"event":{"name":"open_repo"}}},
 {"id":"chip_off","component":"ResourceChip","name":"archived-repo","disabled":true,"onClick":{"event":{"name":"open_off"}}},
 {"id":"avatar","component":"Avatar","name":"Katherine Johnson","size":32,"status":"online"},
 {"id":"stack","component":"AvatarStack","people":{"@path":"/people"},"max":1},
 {"id":"pill","component":"StatusPill","status":"syncing","label":"Synced","detail":"2m ago"},
 {"id":"delta","component":"DeltaPill","value":"1.2k","delta":{"@path":"/delta"}},
 {"id":"stat","component":"Stat","label":"Tokens today","value":"184,203","unit":"tok","delta":-3.5,"spark":[4,2,6,3]},
 {"id":"spark","component":"Sparkline","data":{"@path":"/trend"},"tone":"ai","animate":false},
 {"id":"bar","component":"ProgressBar","value":{"@path":"/progress"},"label":"Indexing","tone":"ink"},
 {"id":"bar_busy","component":"ProgressBar","indeterminate":true,"label":"Waiting"},
 {"id":"alert","component":"InlineAlert","tone":"danger","title":"Quota","text":"You are over budget."},
 {"id":"banner","component":"Banner","tone":"info","title":"Heads up","text":"Maintenance at noon.","action":"banner_action",
  "onDismiss":{"event":{"name":"dismissed"}}},
 {"id":"banner_action","component":"Button","child":"banner_action_label","action":{"event":{"name":"details"}}},
 {"id":"banner_action_label","component":"Text","text":"Details"},
 {"id":"empty","component":"EmptyState","title":"No runs yet","description":"Start one to see it here.","icon":"inbox","size":"sm",
  "actions":"empty_action"},
 {"id":"empty_action","component":"Button","child":"empty_action_label","action":{"event":{"name":"start"}}},
 {"id":"empty_action_label","component":"Text","text":"Start run"},
 {"id":"error","component":"ErrorCard","title":"Build failed","message":"Cannot find RateTable","stack":"at main.rs:4",
  "onRetry":{"event":{"name":"retry"}},"onReport":{"event":{"name":"report"}}}]}}
]]=]):gsub("CATALOG", a2ui.HORIZON_CATALOG_ID)
local errors = session:process(text)
ui.state("errors", #errors)

-- The test drives the data: `push` updates the bound status, progress, delta and people.
local push = ui.state("push", 0)
ui.effect(function()
	if push:get() > 0 then
		session:process([=[[
{"version":"1.0","updateDataModel":{"surfaceId":"s","path":"/status","value":"Deployed"}},
{"version":"1.0","updateDataModel":{"surfaceId":"s","path":"/progress","value":75}},
{"version":"1.0","updateDataModel":{"surfaceId":"s","path":"/delta","value":-8}},
{"version":"1.0","updateDataModel":{"surfaceId":"s","path":"/people","value":[{"name":"Alan Turing"}]}}
]]=])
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
