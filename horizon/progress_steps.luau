-- HzProgressSteps: ordered build or task steps joined by connectors, each a
-- numbered node in its status's look: done a check on the success fill, error
-- a cross on the danger fill, active the accent ring around the spinner,
-- pending the step's number in a hairline ring; a connector's fill grows once
-- its step is done (web: horizon-ui `ProgressSteps`,
-- components/feedback/ProgressSteps.tsx; A2UI `ProgressSteps`; no native
-- counterpart). HzStepper draws its steps with the same parts (`node`,
-- `label`, `connector` below), as the web's Stepper shares STEP_NODE.
--
--   HzProgressSteps { steps = { { id = "build", label = "Build", status = "active" }, … } }
--
-- `steps` is a list, or a state holding one: then the steps are a keyed
-- `ui.each` (key `id`) and a step written in place (`set_key`) restyles its
-- row alone.

local control = require("@self/control")
local icons = require("@self/icons")

export type Status = "error" | "done" | "active" | "pending"
export type Step = { id: string, label: string, description: string?, status: Status }

export type Props = {
	steps: any,
	orientation: ("horizontal" | "vertical")?,
	label: string?,
}

-- Spoken status (web lib/stepStatus.ts STEP_STATUS_TEXT).
local STATUS_TEXT: { [Status]: string } = {
	done = "Completed",
	active = "In progress",
	pending = "Pending",
	error = "Failed",
}

-- hz-literal: the node's box and ring widths (web `size-6`, `ring-2`, `ring-1`,
-- literals there too).
local NODE_EDGE = 24
local RING_ACTIVE = 2
local RING_PENDING = 1
-- hz-literal: the node's glyphs (web `size-3.5` check and cross, Spinner 14).
local GLYPH = 14
-- hz-literal: the connector's thickness and the vertical one's least length
-- (web `h-0.5`/`w-0.5`, `min-h-4`).
local BAR = 2
local BAR_MIN = 16

-- The web STEP_NODE: the node's fill, ink and ring by status.
local NODE = ui.variants {
	base = {},
	variants = {
		status = {
			done = { bg = "$horizon.color.success", color = "$horizon.color.on_fill", outline = 0 },
			active = {
				bg = "$horizon.color.surface",
				color = "$horizon.color.accent",
				outline = RING_ACTIVE,
				outline_color = "$horizon.color.accent",
			},
			pending = {
				bg = "$horizon.color.surface",
				color = "$horizon.color.fg_subtle",
				outline = RING_PENDING,
				outline_color = "$horizon.color.line_strong",
			},
			error = { bg = "$horizon.color.danger", color = "$horizon.color.on_fill", outline = 0 },
		},
	},
	defaults = { status = "pending" },
}

-- The web STEP_LABEL: the label's ink and weight by status.
local LABEL = ui.variants {
	base = {},
	variants = {
		status = {
			done = { color = "$horizon.color.fg", weight = "$horizon.weight.regular" },
			active = { color = "$horizon.color.fg", weight = "$horizon.weight.medium" },
			pending = { color = "$horizon.color.fg_muted", weight = "$horizon.weight.regular" },
			error = { color = "$horizon.color.danger_fg", weight = "$horizon.weight.medium" },
		},
	},
	defaults = { status = "pending" },
}

-- The web Spinner (a 20% ring and a quarter arc, stroke 2 in a 16 box) in the
-- node's ink. Drawn still: the web's turns forever, which nothing here may do
-- while idle (docs/Gaps.md, Navigation).
local SPINNER = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" fill="none"><circle cx="8" cy="8" r="6" stroke="currentColor" stroke-opacity="0.2" stroke-width="2"/><path d="M8 2a6 6 0 0 1 6 6" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>]]

local M = {}

M.STATUS_TEXT = STATUS_TEXT

-- A step's node: a 24-point circle in its status's look holding a check
-- (done), a cross (error), the spinner (active, when `spinner`; else its
-- number, as the web Stepper's) or its number. `status` and `index` are
-- functions, so the node follows them in place.
function M.node(status: () -> Status, index: () -> number, spinner: boolean): Node
	local function number(): Node
		return control.text(function(): string
			return tostring(index())
		end)
	end
	return ui.row {
		aria_hidden = true,
		w = NODE_EDGE,
		h = NODE_EDGE,
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		variants = NODE { status = status },
		font = "$horizon.font.sans",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		weight = "$horizon.weight.medium",
		tabular = true,
		ui.switch(status, {
			done = icons.svg("check", { size = GLYPH }),
			error = icons.svg("x", { size = GLYPH }),
			active = if spinner
				then ui.svg { code = SPINNER, w = GLYPH, h = GLYPH, shrink = 0, tint = "currentColor" }
				else number(),
			pending = number(),
		}),
	}
end

-- A step's text: the label in its status's look, the description under it.
function M.label(status: () -> Status, label: string, description: string?, box: { [any]: any }): Node
	box.min_w = 0
	box.font = "$horizon.font.sans"
	box.text_size = "$horizon.text.sm.size"
	box.line_height = "$horizon.text.sm.line"
	box.wrap = true
	table.insert(box, control.text {
		label,
		literal = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		variants = LABEL { status = status },
	})
	if description then
		table.insert(
			box,
			control.text {
				description,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				color = "$horizon.color.fg_subtle",
			}
		)
	end
	return ui.column(box)
end

-- The connector after a step (web StepConnector): a 2-point pill of
-- `line_strong` whose success fill grows along it (260 ms, the web's
-- transition) when `filled` turns true; at once under reduced motion, and
-- never as it mounts.
function M.connector(filled: () -> boolean, vertical: boolean): Node
	local fill: { [any]: any } = {
		w_full = true,
		h_full = true,
		rounded = "$radius.full",
		bg = "$horizon.color.success",
		-- hz-literal: grows from the start, centred across (fractions of the box,
		-- no size).
		origin = if vertical then { 0.5, 0 } else { 0, 0.5 },
	}
	local axis = if vertical then "scale_y" else "scale_x"
	local motion = control.motion("horizon.duration.3", "horizon.ease.out")
	if motion then
		fill[axis] = ui.tween(ui.computed(filled), { duration = motion.duration, ease = motion.ease })
	else
		fill[axis] = function(): number
			return if filled() then 1 else 0
		end
	end
	local bar: { [any]: any } = {
		aria_hidden = true,
		overflow = "hidden",
		rounded = "$radius.full",
		bg = "$horizon.color.line_strong",
		grow = 1,
		ui.div(fill),
	}
	if vertical then
		bar.w = BAR
		bar.min_h = BAR_MIN
		bar.mt = "$horizon.space.4"
	else
		bar.h = BAR
		bar.mx = "$horizon.space.8"
	end
	return ui.div(bar)
end

-- Where a step stands in `steps` (a list or a state holding one), from 1.
local function position(steps: any, id: string): number
	for i, s in control.value(steps) do
		if s.id == id then
			return i
		end
	end
	return 0
end

local function count(steps: any): number
	return #control.value(steps)
end

local Steps = ui.component(function(props: Props): Node
	local steps = props.steps
	local vertical = props.orientation == "vertical"
	assert(
		props.orientation == nil or vertical or props.orientation == "horizontal",
		`HzProgressSteps: orientation is "horizontal" or "vertical", not "{props.orientation}"`
	)

	local function row(item: Step, _: number, state: any?): Node
		local id = item.id
		local function step(): Step
			return if state then state:get() else item
		end
		local function status(): Status
			return step().status
		end
		local function index(): number
			return position(steps, id)
		end
		local function last(): boolean
			return index() == count(steps)
		end
		local function done(): boolean
			return status() == "done"
		end
		local label = function(): string
			return `{step().label} ({STATUS_TEXT[status()]})`
		end
		local function joined(): Node
			return ui.show(function(): boolean
				return not last()
			end, M.connector(done, vertical))
		end
		if vertical then
			return ui.row {
				role = "listitem",
				label = label,
				selected = function(): boolean
					return status() == "active"
				end,
				gap = "$horizon.space.12",
				ui.column {
					items = "center",
					M.node(status, index, true),
					joined(),
				},
				M.label(status, item.label, item.description, { pb = "$horizon.space.16" }),
			}
		end
		return ui.column {
			role = "listitem",
			label = label,
			selected = function(): boolean
				return status() == "active"
			end,
			-- The web's `flex-1` (the last `flex-none`, as wide as its text).
			grow = function(): number
				return if last() then 0 else 1
			end,
			basis = function(): any
				return if last() then "auto" else 0
			end,
			shrink = function(): number
				return if last() then 0 else 1
			end,
			min_w = 0,
			ui.row {
				items = "center",
				M.node(status, index, true),
				joined(),
			},
			M.label(status, item.label, item.description, { mt = "$horizon.space.8", pr = "$horizon.space.8" }),
		}
	end

	local list: { [any]: any } = {
		role = "list",
		label = props.label or "Progress",
		direction = if vertical then "column" else "row",
		items = if vertical then "stretch" else "start",
		w_full = true,
	}
	if control.is_state(steps) then
		-- (`each` lays its rows out as the list does; it spans the list.)
		table.insert(
			list,
			ui.each(steps, row, {
				key = function(s: Step): string
					return s.id
				end,
				w_full = true,
			})
		)
	else
		for i, s in steps :: { Step } do
			table.insert(list, row(s, i))
		end
	end
	return ui.div(list)
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return Steps(props)
	end,
})
