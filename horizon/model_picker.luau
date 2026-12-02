-- HzModelPicker: chooses the model tier (web: horizon-ui `ModelPicker`,
-- components/ai/ModelPicker.tsx; desktop HzModelPicker, AI/HzModelPicker.swift).
--
--   local model = ui.state("model", "apollo-deep")
--   HzModelPicker { selection = model }
--   HzModelPicker { selection = model, compact = true }   -- a toolbar's small ghost trigger
--
-- The trigger: a keycap button (compact: a small ghost one) naming the chosen
-- model with a chevron. It opens an HzPopover (`horizon.model_picker.width`
-- wide, 6 in) below it (above when compact) listing the tiers: the name (md
-- medium) with its HzBadge and a check on the chosen one, the description
-- (sm, fg_muted), then the context size and three-dot speed and depth meters
-- (xs, fg_subtle). Rows 2 apart, 8 / 10 in; the active row a raised keycap.
--
-- Models `{ id, name, provider?, description?, context?, badge?, speed?,
-- intelligence? }` (1 to 3; default the three Apollo tiers,
-- `HzModelPicker.defaults`). The list takes focus as it opens, its active row
-- the chosen model: Up/Down (wrapping), Home and End move it, Return or Space
-- choose it and close; Escape closes; focus goes back to the trigger.
-- `is_presented` (a state) controls the list from outside.

local HzBadge = require("@self/badge")
local HzButton = require("@self/button")
local HzPopover = require("@self/popover")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Model = {
	id: string,
	name: string,
	provider: string?,
	description: string?,
	context: string?,
	badge: string?,
	speed: number?,
	intelligence: number?,
}
export type Props = {
	models: { Model }?,
	selection: any,
	is_presented: any?,
	compact: boolean?,
	disabled: any?,
}

local DEFAULTS: { Model } = {
	{
		id = "apollo-deep",
		name = "Apollo Deep",
		description = "Hardest refactors and long investigations",
		context = "200K",
		badge = "Most capable",
		speed = 1,
	-- hz-literal: the meters' 1 to 3 scale (web `1 | 2 | 3`), a count.
		intelligence = 3,
	},
	{
		id = "apollo-balanced",
		name = "Apollo Balanced",
		description = "Everyday edits, reviews and tests",
		context = "200K",
		speed = 2,
		intelligence = 2,
	},
	{
		id = "apollo-fast",
		name = "Apollo Fast",
		description = "Quick questions and small fixes",
		context = "128K",
		badge = "Fastest",
		speed = 3,
		intelligence = 1,
	},
}

local function xs(text: string): Node
	return control.text {
		text,
		literal = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		color = "$horizon.color.fg_subtle",
		tabular = true,
	}
end

-- Three dots, `value` filled in fg_muted, the rest the groove (web `Meter`).
local function meter(label: string, value: number): Node
	-- hz-literal: the meters' 1 to 3 scale, a count.
	local n = math.clamp(math.floor(value), 1, 3)
	local dots: { [any]: any } = { gap = "$horizon.space.2", aria_hidden = true }
	for i = 1, 3 do
		-- hz-literal: the web's 6-point dots (`size-1.5`).
		table.insert(dots, ui.div {
			w = 6,
			h = 6,
			rounded = "$radius.full",
			bg = if i <= n then "$horizon.color.fg_muted" else "$horizon.gradient.groove.top",
		})
	end
	return ui.row {
		role = "img",
		label = `{label} {n} of 3`,
		gap = "$horizon.space.4",
		items = "center",
		xs(label),
		ui.row(dots),
	}
end

-- One tier's row (web `OPTION` as `h-auto flex-col items-stretch gap-1 py-2`).
local function row(model: Model, chosen: boolean, active: () -> boolean, on_enter: () -> (), choose: () -> ()): Node
	local head: { [any]: any } = {
		gap = "$horizon.space.8",
		items = "center",
		h = "$horizon.text.md.line",
		control.text {
			model.name,
			literal = true,
			truncate = true,
			min_w = 0,
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg",
		},
	}
	if model.badge then
		table.insert(head, HzBadge { text = model.badge, tone = "neutral", size = "sm" })
	end
	if chosen then
		-- hz-literal: the web's 14 check (`size-3.5`).
		table.insert(head, ui.div { grow = 1 })
		table.insert(head, icons.svg("check", { size = 14, tint = "$horizon.color.fg", aria_hidden = true }))
	end
	local body: { [any]: any } = {
		id = `model-{model.id}`,
		role = "option",
		label = model.name,
		selected = chosen,
		relative = true,
		gap = "$horizon.space.4",
		px = "$horizon.space.10",
		py = "$horizon.space.8",
		rounded = "$horizon.radius.key",
		cursor = "default",
		on_hover = function(inside: boolean)
			if inside then
				on_enter()
			end
		end,
		on_click = choose,
		ui.show(
			active,
			ui.div(hzDepth("key", {
				absolute = true,
				left = 0,
				top = 0,
				right = 0,
				bottom = 0,
				aria_hidden = true,
				pointer_events = "none",
			}))
		),
		ui.row(head),
	}
	if model.description then
		table.insert(
			body,
			control.text {
				model.description,
				literal = true,
				wrap = true,
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			}
		)
	end
	if model.context or model.speed or model.intelligence then
		local meta: { [any]: any } = { gap = "$horizon.space.12", items = "center", wrap = true }
		if model.context then
			table.insert(meta, xs(`{model.context} context`))
		end
		if model.speed then
			table.insert(meta, meter("Speed", model.speed))
		end
		if model.intelligence then
			table.insert(meta, meter("Depth", model.intelligence))
		end
		table.insert(body, ui.row(meta))
	end
	return ui.column(body)
end

-- The open list: a focusable listbox of tier rows (native HzModelList).
local List = ui.component(function(props: { models: { Model }, selection: string, choose: (id: string) -> () }): Node
	local models = props.models
	local start = 1
	for i, m in models do
		if m.id == props.selection then
			start = i
		end
	end
	local active = ui.use_state(start)
	local list = ui.ref()
	-- Focus moves into the list as it opens (not in a static specimen).
	if not ui.use_context("horizon.static", false) then
		ui.effect(function()
			local el = list:get()
			if el then
				el:focus({ scroll = false })
			end
		end)
	end
	local out: { [any]: any } = {
		ref = list,
		role = "listbox",
		label = "Model",
		focusable = true,
		focus = control.ring,
		rounded = "$horizon.radius.key",
		gap = "$horizon.space.2",
		font = "$horizon.font.sans",
		active_descendant = function(): string?
			local m = models[active:get()]
			return if m then `model-{m.id}` else nil
		end,
		on_key = function(e: KeyEvent): boolean
			local n = #models
			if n == 0 then
				return false
			end
			local i = active:peek()
			if e.key == "ArrowDown" then
				active:set(i % n + 1)
			elseif e.key == "ArrowUp" then
				-- hz-literal: a wrap of row places, a count.
				active:set((i - 2) % n + 1)
			elseif e.key == "Home" then
				active:set(1)
			elseif e.key == "End" then
				active:set(n)
			elseif e.key == "Enter" or e.key == " " then
				props.choose(models[i].id)
			else
				return false
			end
			return true
		end,
	}
	for i, m in models do
		table.insert(
			out,
			row(m, m.id == props.selection, function(): boolean
				return active:get() == i
			end, function()
				active:set(i)
			end, function()
				props.choose(m.id)
			end)
		)
	end
	return ui.column(out)
end)

local HzModelPicker = ui.component(function(props: Props): Node
	local models = props.models or DEFAULTS
	local selection = control.binding(props.selection, if models[1] then models[1].id else "")
	local open = control.binding(props.is_presented, false)
	local function current(): Model?
		local id = selection:get()
		for _, m in models do
			if m.id == id then
				return m
			end
		end
		return models[1]
	end
	local compact = props.compact == true
	-- The trigger names the chosen model (its title follows the selection).
	local name = function(): string
		local m = current()
		return if m then m.name else "Model"
	end
	return HzPopover {
		is_presented = open,
		anchor = HzButton {
			title = name :: any,
			variant = if compact then "ghost" else "secondary",
			size = if compact then "sm" else "md",
			trailing = "chevronDown",
			disabled = props.disabled,
			action = function()
				open:set(not open:peek())
			end,
		},
		side = if compact then "top" else "bottom",
		align = "start",
		width = "$horizon.model_picker.width",
		padding = "$horizon.space.6",
		label = "Model",
		build = function(): Node
			local m = current()
			return List {
				models = models,
				selection = if m then m.id else "",
				choose = function(id: string)
					selection:set(id)
					open:set(false)
				end,
			}
		end,
	}
end)

-- `HzModelPicker.List { models, selection, choose }`: the open list alone
-- (inside an HzPopover.Panel of `horizon.model_picker.width`, 6 in).
return setmetatable({ defaults = DEFAULTS, List = List }, {
	__call = function(_, props: Props): Node
		return HzModelPicker(props)
	end,
})
