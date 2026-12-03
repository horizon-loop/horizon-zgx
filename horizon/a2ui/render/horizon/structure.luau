--!nonstrict
-- HorizonUI catalog components that structure data and steps, drawn with
-- horizon-zgx components as horizon-ui's web renderer draws them
-- (packages/a2ui/src/views.tsx): PropertyGrid, Timeline, Tree,
-- ResourceTable, DataGrid, ProgressSteps, Accordion, Stepper.
--
-- Two-way props, as the web's setters: Tree `selected` (the node id),
-- DataGrid `selected` (the row ids), Stepper `current` (0-based in A2UI,
-- 1-based in HzStepper). Initial-only props, as the web's `default*`: Tree
-- `expanded`, DataGrid `sort`, Accordion `value`. Item actions: Tree
-- `onActivate` sends `{ nodeId }`, DataGrid `onRowActivate` `{ rowId }`.

local render = require("../init")
local a2icons = require("../icon_names")
local HzPropertyGrid = require("../../../property_grid")
local HzTimeline = require("../../../timeline")
local HzTree = require("../../../tree")
local HzResourceTable = require("../../../resource_table")
local HzDataGrid = require("../../../data_grid")
local HzProgressSteps = require("../../../progress_steps")
local HzAccordion = require("../../../accordion")
local HzStepper = require("../../../stepper")

local register = render.register

-- A canonical text of a plain value (keys sorted), for `ctx:rebuild` keys.
local function canon(v: any): string
	if type(v) ~= "table" then
		return tostring(v)
	end
	local keys = {}
	for k in v do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, k in keys do
		table.insert(parts, tostring(k) .. "=" .. canon(v[k]))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

-- A key over some props (Hz props read once at build).
local function shape(ctx, names: { string }): () -> string
	return function()
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local t = {}
		for _, name in names do
			t[name] = node.props[name]
		end
		return canon(t)
	end
end

-- A list prop as a state, mapped item by item (an empty list when absent).
local function list_state(ctx, name: string, map: ((any) -> any)?): any
	return ui.computed(function()
		local node = ctx.node:get()
		local v = node and node.props[name]
		if type(v) ~= "table" then
			return {}
		end
		if map == nil then
			return v
		end
		local out = {}
		for i, item in v do
			out[i] = map(item)
		end
		return out
	end)
end

local function with_icon(item: any): any
	if type(item) ~= "table" or item.icon == nil then
		return item
	end
	local out = table.clone(item)
	out.icon = a2icons.name(item.icon)
	return out
end

-- ---- PropertyGrid ----

register("PropertyGrid", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "collapsibleGroups" }), function(): Node
		return HzPropertyGrid {
			rows = list_state(ctx, "rows"),
			collapsible_groups = ctx:read("collapsibleGroups") == true,
		}
	end)
end)

-- ---- Timeline ----

register("Timeline", function(ctx): Node
	return HzTimeline { items = list_state(ctx, "items", with_icon) }
end)

-- ---- Tree ----

local function tree_node(n: any): any
	local out = with_icon(n)
	if type(n.children) == "table" then
		if out == n then
			out = table.clone(n)
		end
		local children = {}
		for i, c in n.children do
			children[i] = tree_node(c)
		end
		out.children = children
	end
	return out
end

register("Tree", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "indentGuides" }), function(): Node
		return HzTree {
			nodes = list_state(ctx, "nodes", tree_node),
			-- web `selected ?? ""`; HzTree holds nil for none.
			selected = ctx:bind("selected", {
				default = "",
				to_view = function(v)
					return if v == "" then nil else v
				end,
				from_view = function(v)
					return v or ""
				end,
			}),
			default_expanded = ctx:read("expanded"),
			indent_guides = ctx:read("indentGuides") ~= false,
			on_activate = ctx:action("onActivate", function(node)
				return { nodeId = node.id }
			end),
		}
	end)
end)

-- ---- ResourceTable ----

register("ResourceTable", function(ctx): Node
	return HzResourceTable { rows = list_state(ctx, "rows") }
end)

-- ---- DataGrid ----

register("DataGrid", function(ctx): Node
	local key = shape(ctx, { "columns", "selectable", "resizableColumns", "stickyHeader", "density", "maxHeight" })
	return ctx:rebuild(key, function(): Node
		local columns = {}
		for i, c in ctx:read("columns", {}) do
			columns[i] = {
				key = c.key,
				header = c.header,
				width = c.width,
				min_width = c.minWidth,
				align = c.align,
				sortable = c.sortable,
				mono = c.mono,
			}
		end
		local sort = ctx:read("sort")
		return HzDataGrid {
			columns = columns,
			rows = list_state(ctx, "rows"),
			default_sort = if type(sort) == "table" then { key = sort.key, direction = sort.dir } else nil,
			selectable = ctx:read("selectable") == true,
			selection = ctx:bind("selected", { default = {} }),
			resizable_columns = ctx:read("resizableColumns") == true,
			sticky_header = ctx:read("stickyHeader") ~= false,
			density = ctx:read("density", "comfortable"),
			max_height = ctx:read("maxHeight"),
			loading = ctx:prop("loading", false),
			on_row_activate = ctx:action("onRowActivate", function(row)
				return { rowId = row.id }
			end),
		}
	end)
end)

-- ---- ProgressSteps ----

register("ProgressSteps", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "orientation" }), function(): Node
		return HzProgressSteps {
			steps = list_state(ctx, "steps"),
			orientation = ctx:read("orientation", "horizontal"),
		}
	end)
end)

-- ---- Accordion ----

register("Accordion", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "items", "type", "variant" }), function(): Node
		local items = {}
		for i, item in ctx:read("items", {}) do
			items[i] = {
				value = item.value,
				title = item.title,
				content = ctx:child(item.content) or "",
				icon = a2icons.name(item.icon),
				meta = item.meta,
			}
		end
		local open = ctx:read("value", {})
		return HzAccordion {
			items = items,
			type = ctx:read("type", "multiple"),
			variant = ctx:read("variant", "plain"),
			-- web `defaultValue`: the sections open at first.
			value = table.clone(open),
		}
	end)
end)

-- ---- Stepper ----

register("Stepper", function(ctx): Node
	local key = function(): string
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		return canon({ steps = node.props.steps, children = node.lists.children })
	end
	return ctx:rebuild(key, function(): Node
		local steps = {}
		for i, s in ctx:read("steps", {}) do
			steps[i] = { id = s.id, label = s.label, description = s.description }
		end
		-- One child per step, as HzStepper's positional children.
		local props: { [any]: any } = {
			steps = steps,
			current = ctx:bind("current", {
				default = 0,
				to_view = function(v)
					return (tonumber(v) or 0) + 1
				end,
				from_view = function(v)
					return v - 1
				end,
			}),
			on_finish = ctx:action("onFinish"),
		}
		local node = ctx.node:peek()
		for _, k in (node and node.lists.children) or {} do
			table.insert(props, render.Instance { surface = ctx.surface, instance = k })
		end
		return HzStepper(props)
	end)
end)

return true
