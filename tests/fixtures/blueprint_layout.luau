-- HzBlueprint's layout run on the web demo's diagram (and the release one)
-- at every level and width tests/blueprint.test.luau checks, each result
-- written out as text in a state: the same text tools wrote from
-- blueprintLayout.ts run on the same data.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local L = require("@horizon/blueprint_layout")
local demo = require("@gallery/blueprint_demo")

local function n(v: number | boolean): string
	if type(v) == "boolean" then
		return tostring(v)
	end
	if v == math.floor(v) then
		return string.format("%d", v)
	end
	return tostring(v)
end
local function box(b: L.Box): string
	return `{n(b.x)},{n(b.y)} {n(b.w)}x{n(b.h)}`
end
local function join(list: { string }): string
	return table.concat(list, "; ")
end

local function written(d: any, level: string, narrow: boolean): { [string]: string }
	local lay = L.layout {
		nodes = d.nodes,
		groups = d.groups,
		edges = d.edges,
		level = level,
		narrow = narrow,
		margin = L.margin(narrow),
	}
	local nodes, groups, ports, edges, outline = {}, {}, {}, {}, {}
	for _, x in lay.nodes do
		table.insert(nodes, `{x.vid} {box(x.box)}`)
	end
	for _, g in lay.groups do
		table.insert(groups, `{g.vid} {box(g.box)} {g.depth} {g.count} {g.nodes} {n(g.collapsed)}`)
	end
	for _, p in lay.ports do
		table.insert(ports, `{p.vid} {box(p.box)} {p.dir} {p.label}`)
	end
	for _, e in lay.edges do
		local label = if e.label then `{n(e.label.x)},{n(e.label.y)} {e.label.text}` else "-"
		table.insert(edges, `{e.key}|{e.d}|{label}|{e.kind}`)
	end
	for _, b in lay.outline do
		table.insert(outline, box(b))
	end
	return {
		size = `{n(lay.width)}x{n(lay.height)}`,
		nodes = join(nodes),
		groups = join(groups),
		ports = join(ports),
		edges = join(edges),
		outline = join(outline),
	}
end

local cases = {
	wide = { demo.DEMO, "", false },
	client = { demo.DEMO, "client", false },
	renderer = { demo.DEMO, "renderer", false },
	narrow = { demo.DEMO, "", true },
	narrowClient = { demo.DEMO, "client", true },
	release = { demo.RELEASE, "", false },
	releaseNarrow = { demo.RELEASE, "", true },
}
for name, c in cases do
	for field, text in written(c[1], c[2], c[3]) do
		ui.state(`{name}.{field}`, text)
	end
end

return ui.column {}
