--!nonstrict
-- HorizonUI's controls on an A2UI surface (horizon/a2ui/render/horizon/controls.luau), for
-- tests/a2ui/controls.test.luau: Tray, IconButton, ButtonGroup, SegmentedControl, Link,
-- FormField, TextArea, NumberField, RadioGroup, Switch, Select, TagInput, FileDrop. What the
-- session sends goes to `sent` (JSON text), the data model to `model`. `required_marks`: what
-- a field's `required` tells assistive technology (`well.required`, the accessible description
-- HzSelect and HzTagInput carry; zgx's test tree doesn't list descriptions).

local horizon = require("@horizon")
horizon.HzTheme.setup()
local a2ui = horizon.a2ui
local J = a2ui.json
local well = require("@horizon/well")

ui.state("required_marks", {
	own = well.required(true, nil) or "",
	from_field = well.required(nil, { required = true }) or "",
	own_off = well.required(false, { required = true }) or "",
	neither = well.required(nil, { required = false }) or "",
})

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
 "dataModel":{"view":"code","note":"Draft","count":5,"strategy":"merge","wrap":false,"sdk":"","labels":["ui"],"busy":false,
  "drop":"idle","mode":"a","locked":true}}},
{"version":"1.0","updateComponents":{"surfaceId":"s","components":[
 {"id":"root","component":"Column","children":["tray","group","attached","segmented","locked","link","field","count","strategy","wrap","sdk","labels","drop"]},
 {"id":"tray","component":"Tray","padding":"sm","radius":"full","children":["refresh","mystery","in_tray"]},
 {"id":"mystery","component":"IconButton","icon":"NoSuchIcon","label":"Mystery","onClick":{"event":{"name":"mystery"}}},
 {"id":"refresh","component":"IconButton","icon":"Refresh","label":"Refresh","variant":"secondary","selected":{"@path":"/busy"},
  "onClick":{"event":{"name":"refresh"}}},
 {"id":"in_tray","component":"Text","text":"In the tray"},
 {"id":"group","component":"ButtonGroup","children":["day","week"]},
 {"id":"day","component":"Button","child":"day_label","action":{"event":{"name":"day"}}},
 {"id":"day_label","component":"Text","text":"Day"},
 {"id":"week","component":"Button","child":"week_label","action":{"event":{"name":"week"}}},
 {"id":"week_label","component":"Text","text":"Week"},
 {"id":"attached","component":"ButtonGroup","attached":true,"children":["bold","italic"]},
 {"id":"bold","component":"IconButton","icon":"Bold","label":"Bold","onClick":{"event":{"name":"bold"}}},
 {"id":"italic","component":"IconButton","icon":"Italic","label":"Italic","onClick":{"event":{"name":"italic"}}},
 {"id":"segmented","component":"SegmentedControl","value":{"@path":"/view"},"@accessibility":{"label":"View"},
  "options":[{"value":"code","label":"Code"},{"value":"split","label":"Split"},{"value":"preview","label":"Preview","disabled":true}]},
 {"id":"locked","component":"SegmentedControl","value":{"@path":"/mode"},"disabled":{"@path":"/locked"},"@accessibility":{"label":"Mode"},
  "options":[{"value":"a","label":"Alpha"},{"value":"b","label":"Beta"}]},
 {"id":"link","component":"Link","label":"Read the docs","href":"https://horizon.example/docs","external":true},
 {"id":"field","component":"FormField","label":"Notes","hint":"Plain text","message":"Saved as a draft","validation":"warning",
  "required":true,"child":"notes"},
 {"id":"notes","component":"TextArea","value":{"@path":"/note"},"minRows":2,
  "@checks":[{"condition":{"@call":"required","args":{"value":{"@path":"/note"}}},"message":"Notes are required."}]},
 {"id":"count","component":"NumberField","value":{"@path":"/count"},"min":0,"max":10,"step":1,"unit":"s","mono":true,
  "@accessibility":{"label":"Timeout"}},
 {"id":"strategy","component":"RadioGroup","value":{"@path":"/strategy"},"@accessibility":{"label":"Strategy"},
  "options":[{"value":"merge","label":"Merge"},{"value":"rebase","label":"Rebase","description":"Linear history"}]},
 {"id":"wrap","component":"Switch","label":"Wrap lines","checked":{"@path":"/wrap"}},
 {"id":"sdk","component":"Select","value":{"@path":"/sdk"},"placeholder":"Select SDK","required":true,"@accessibility":{"label":"SDK"},
  "options":[{"value":"r21","label":"Runtime 21"},{"value":"r17","label":"Runtime 17","group":"Old"}]},
 {"id":"labels","component":"TagInput","value":{"@path":"/labels"},"suggestions":["backend","docs"],"placeholder":"Add a label","required":true,
  "@accessibility":{"label":"Labels"}},
 {"id":"drop","component":"FileDrop","title":"Drop files","hint":"or click to browse","multiple":true,"status":{"@path":"/drop"},
  "onFiles":{"event":{"name":"files"}}}
]}}
]]=]):gsub("CATALOG", a2ui.HORIZON_CATALOG_ID)

session:process(text)

return horizon.HzTheme {
	theme = "light",
	ui.column {
		id = "controls",
		w = 760,
		p = "$horizon.space.24",
		bg = "$horizon.color.surface",
		a2ui.HzA2uiSurface { session = session, surface = "s", w_full = true },
	},
}
