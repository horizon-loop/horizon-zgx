--!nonstrict
-- A2UI surfaces drawn by horizon/a2ui's render layer, for
-- tests/a2ui_render.test.luau: horizon-native's basic-catalog-all (every
-- Basic Catalog component but the media ones), the specification's contact
-- form, a template list and a media/image sampler. What the session sends
-- goes to the `sent` state (JSON text), the data models to `models`.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local a2ui = horizon.a2ui
local J = a2ui.json
local fixtures = require("@self/a2ui/fixtures")
local examples = require("@self/a2ui/examples")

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

session:process(fixtures["basic-catalog-all.json"])
local lines = {}
for _, line in string.split(examples["contact_form_example.jsonl"], "\n") do
	if string.find(line, "%S") then
		table.insert(lines, line)
	end
end
-- All but the last line (which deletes the surface).
table.remove(lines)
session:process(table.concat(lines, "\n"))
session:process([=[[
{"version":"1.0","createSurface":{"surfaceId":"list","catalogId":"https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json",
 "dataModel":{"items":[{"name":"Alpha"},{"name":"Beta"}]}}},
{"version":"1.0","updateComponents":{"surfaceId":"list","components":[
 {"id":"root","component":"Column","children":{"componentId":"item","path":"/items"}},
 {"id":"item","component":"Row","children":["item_name","item_pick"]},
 {"id":"item_name","component":"Text","text":{"@path":"name"}},
 {"id":"item_pick","component":"Button","child":"item_pick_label","action":{"event":{"name":"pick","context":{"name":{"@path":"name"}}}}},
 {"id":"item_pick_label","component":"Text","text":"Pick"}]}},
{"version":"1.0","createSurface":{"surfaceId":"media","catalogId":"https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json"}},
{"version":"1.0","updateComponents":{"surfaceId":"media","components":[
 {"id":"root","component":"Column","children":["remote","video","audio","icon_path"]},
 {"id":"remote","component":"Image","url":"https://example.com/cat.png","description":"A cat","variant":"smallFeature"},
 {"id":"video","component":"Video","url":"https://example.com/clip.mp4"},
 {"id":"audio","component":"AudioPlayer","url":"https://example.com/talk.mp3","description":"The talk"},
 {"id":"icon_path","component":"Icon","name":{"svgPath":"M12 2L2 22h20z"}}]}},
{"version":"1.0","createSurface":{"surfaceId":"gate","catalogId":"https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json",
 "dataModel":{"title":""}}},
{"version":"1.0","updateComponents":{"surfaceId":"gate","components":[
 {"id":"root","component":"Column","children":["title","save"]},
 {"id":"title","component":"TextField","label":"Title","value":{"@path":"/title"}},
 {"id":"save","component":"Button","child":"save_label","action":{"event":{"name":"save"}},
  "@checks":[{"condition":{"@call":"required","args":{"value":{"@path":"/title"}}},"message":"A title is required."}]},
 {"id":"save_label","component":"Text","text":"Save"}]}}
]]=])

-- Which surface shows (the test sets it): one at a time, so all of it is on screen.
local view = ui.state("view", "basic-catalog-all")

local function surface(id: string, test_id: string): Node
	return ui.column {
		id = test_id,
		w = 760,
		p = "$horizon.space.24",
		bg = "$horizon.color.surface",
		a2ui.HzA2uiSurface { session = session, surface = id, w_full = true },
	}
end

return horizon.HzTheme {
	theme = "light",
	ui.switch(view, {
		["basic-catalog-all"] = function(): Node
			return surface("basic-catalog-all", "all")
		end,
		contact_form_1 = function(): Node
			return surface("contact_form_1", "contact")
		end,
		list = function(): Node
			return surface("list", "list")
		end,
		media = function(): Node
			return surface("media", "media")
		end,
		gate = function(): Node
			return surface("gate", "gate")
		end,
	}),
}
