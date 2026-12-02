-- HzToolRun and HzToolRunGroup: the tools an agent called (web: horizon-ui
-- `ToolRun`, `ToolRunGroup`, components/ai/ToolRun.tsx; desktop
-- `HzToolRun`, `HzToolRunGroup`, Components/AI/HzToolRun.swift).
--
--   HzToolRun { call = { id = "t1", tool = "read_file", title = "Read InvoiceService.kt", status = "success", duration_ms = 120 } }
--   HzToolRunGroup { calls = calls }
--
-- A call is `{ id, tool, title?, args?, result?, result_kind?, status,
-- duration_ms?, error? }` (native `HzToolRunData`): `status` is `pending
-- running success error denied`, `result_kind` `text code diff json` (it
-- picks the result block's language), `args` a list of `{ key, value }`
-- (native `HzToolRunArgument`, in order) or a table (sorted by key); a value
-- that is no string shows as JSON.
--
-- HzToolRun: a keycap row a large control tall (the tool's glyph, the title,
-- the status mark, the duration, a chevron that turns when open) that opens
-- to the arguments (a mono key / value grid), the error and the result in an
-- HzCodeBlock. HzToolRunGroup: "Used N tools", a keycap pill with "N in
-- progress" and "N failed" badges beside it, opening to the rows; open by
-- default while a call is in flight. `open` is a boolean state either
-- toggles (else its own, starting at `default_open`).

local HzBadge = require("@self/badge")
local HzCodeBlock = require("@self/code_block")
local HzSpinner = require("@self/spinner")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Status = "pending" | "running" | "success" | "error" | "denied"
export type ResultKind = "text" | "code" | "diff" | "json"
export type Argument = { key: string, value: any }
export type Call = {
	id: string,
	tool: string,
	title: string?,
	args: any?,
	result: string?,
	result_kind: ResultKind?,
	status: Status,
	duration_ms: number?,
	error: string?,
}
export type Props = {
	call: Call,
	open: any?,
	default_open: boolean?,
	on_open_change: ((open: boolean) -> ())?,
}
export type GroupProps = {
	calls: { Call },
	open: any?,
	default_open: boolean?,
	on_open_change: ((open: boolean) -> ())?,
}

local M = {}

-- web STATUS_TEXT: what a call's mark says.
M.SPOKEN = { pending = "Queued", running = "Running", success = "Done", error = "Failed", denied = "Denied" }

-- web TOOL_ICON (desktop HzToolRunLogic.icon): a known tool's glyph, else the wrench.
local ICON: { [string]: icons.Name } = {
	read_file = "fileText",
	edit_file = "edit",
	bash = "squareTerminal",
	search = "search",
	web = "globe",
}
function M.icon(tool: string): icons.Name
	return ICON[tool] or "tool"
end

-- web RESULT_LANGUAGE.
local LANGUAGE: { [ResultKind]: string } = { text = "plain", code = "kotlin", diff = "diff", json = "json" }

-- web `formatDuration`: "340ms" under a second, "4.2s" from one up.
function M.format_duration(ms: number): string
	-- hz-literal: milliseconds a second; one decimal (`toFixed(1)`).
	if ms < 1000 then
		return `{math.floor(ms + 0.5)}ms`
	end
	return string.format("%.1fs", ms / 1000)
end

function M.active_count(calls: { Call }): number
	local n = 0
	for _, c in calls do
		if c.status == "running" or c.status == "pending" then
			n += 1
		end
	end
	return n
end

function M.failed_count(calls: { Call }): number
	local n = 0
	for _, c in calls do
		if c.status == "error" then
			n += 1
		end
	end
	return n
end

-- "Used 1 tool", "Used 3 tools".
function M.group_label(calls: { Call }): string
	return `Used {#calls} {if #calls == 1 then "tool" else "tools"}`
end

-- A value as JSON (web `JSON.stringify`): strings quoted, lists and
-- tables as arrays and objects (keys sorted).
local function json(v: any): string
	local t = type(v)
	if t == "string" then
		local s = string.gsub(v, '[%c"\\]', function(c: string): string
			local named = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r" }
			return named[c] or string.format("\\u%04x", string.byte(c))
		end)
		return `"{s}"`
	elseif t == "number" then
		-- hz-literal: whole numbers print without a point, as JSON's do, up to
		-- the doubles' exact integers (2^53), a bound and no size.
		return if v == math.floor(v) and math.abs(v) < 2 ^ 53 then string.format("%d", v) else tostring(v)
	elseif t == "boolean" then
		return tostring(v)
	elseif t == "table" then
		if #v > 0 or next(v) == nil then
			local parts = {}
			for _, item in v do
				table.insert(parts, json(item))
			end
			return `[{table.concat(parts, ",")}]`
		end
		local keys = {}
		for k in v do
			table.insert(keys, tostring(k))
		end
		table.sort(keys)
		local parts = {}
		for _, k in keys do
			table.insert(parts, `{json(k)}:{json(v[k])}`)
		end
		return `\{{table.concat(parts, ",")}}`
	end
	return "null"
end

-- The arguments in order, each value as shown (web `show`).
function M.arguments(args: any): { { key: string, value: string } }
	local out = {}
	if type(args) ~= "table" then
		return out
	end
	if #args > 0 then
		for _, a in args do
			local v = a.value
			table.insert(out, { key = a.key, value = if type(v) == "string" then v else json(v) })
		end
		return out
	end
	local keys = {}
	for k in args do
		table.insert(keys, k)
	end
	table.sort(keys)
	for _, k in keys do
		local v = args[k]
		table.insert(out, { key = k, value = if type(v) == "string" then v else json(v) })
	end
	return out
end

-- hz-literal: the row's glyph (web `[&_svg]:size-4`), marks and chevrons
-- (`size-3.5`), the running spinner (`size={12}`), the pending dot
-- (`size-1.5`), the chevron's quarter turn (`rotate-90`), the result's
-- greatest height (`maxHeight={240}`): literals there too.
local GLYPH = 16
local MARK = 14
local SPIN = 12
local DOT = 6
local TURN = 90
local RESULT_MAX = 240

local function mark(status: Status): Node
	if status == "running" then
		return HzSpinner { size = SPIN, tone = "ai" }
	elseif status == "success" then
		return icons.svg("check", { size = MARK, tint = "$horizon.color.success_fg" })
	elseif status == "error" then
		return icons.svg("error", { size = MARK, tint = "$horizon.color.danger_fg" })
	elseif status == "denied" then
		return icons.svg("ban", { size = MARK, tint = "$horizon.color.fg_muted" })
	end
	return ui.div { w = DOT, h = DOT, shrink = 0, rounded = "$radius.full", bg = "$horizon.color.fg_subtle" }
end

-- The chevron, a quarter turn while `open`.
local function chevron(open: any): Node
	local motion = control.motion("horizon.duration.1", "horizon.ease.out")
	local turn = if motion
		then ui.tween(open, { from = 0, to = TURN, duration = motion.duration, ease = motion.ease })
		else function(): number
			return if open:get() then TURN else 0
		end
	return icons.svg("chevronRight", { size = MARK, tint = "$horizon.color.fg_subtle", rotate = turn })
end

local function toggle(open: any, changed: ((boolean) -> ())?): () -> ()
	return function()
		local now = not open:peek()
		open:set(now)
		if changed then
			changed(now)
		end
	end
end

-- A section's caps heading (web `hz-caps text-hz-xs text-hz-fg-subtle`).
local function caps(text: string): Node
	return control.text {
		string.upper(text),
		literal = true,
		role = "heading",
		font = "$horizon.font.mono",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		letter_spacing = "$horizon.text.xs.caps",
		weight = "$horizon.weight.caps",
		color = "$horizon.color.fg_subtle",
	}
end

local function mono(text: string, color: string, wrap: boolean): Node
	return control.text {
		text,
		literal = true,
		wrap = wrap,
		font = "$horizon.font.mono",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = color,
	}
end

-- web: `flex-col gap-2.5 px-1 pb-1 pt-1`: Args, the error, Result (or "No
-- details.").
local function details(call: Call): Node
	local parts: { Node } = {}
	local args = M.arguments(call.args)
	if #args > 0 then
		local cells: { Node } = {}
		for _, a in args do
			table.insert(cells, mono(a.key, "$horizon.color.fg_muted", false))
			table.insert(cells, ui.column { min_w = 0, mono(a.value, "$horizon.color.fg", true) })
		end
		table.insert(
			parts,
			ui.column {
				gap = "$horizon.space.4",
				label = "Arguments",
				caps("Args"),
				-- web `grid-cols-[auto_minmax(0,1fr)] gap-x-3 gap-y-0.5`.
				ui.div {
					grid = true,
					w_full = true,
					cols = "auto minmax(0, 1fr)",
					gap_x = "$horizon.space.12",
					gap_y = "$horizon.space.2",
					table.unpack(cells),
				},
			}
		)
	end
	if call.error then
		table.insert(
			parts,
			ui.column {
				px = "$horizon.space.12",
				py = "$horizon.space.8",
				bg = "$horizon.color.danger_tint",
				rounded = "$horizon.radius.field",
				control.text {
					call.error,
					literal = true,
					wrap = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
					color = "$horizon.color.danger_fg",
				},
			}
		)
	end
	if call.result and call.result ~= "" then
		table.insert(
			parts,
			ui.column {
				gap = "$horizon.space.4",
				label = "Output",
				caps("Result"),
				HzCodeBlock {
					code = call.result,
					language = LANGUAGE[call.result_kind or "text"],
					max_height = RESULT_MAX,
					label = "Result",
				},
			}
		)
	end
	if #parts == 0 then
		table.insert(
			parts,
			control.text {
				"No details.",
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			}
		)
	end
	return ui.column { w_full = true, p = "$horizon.space.4", gap = "$horizon.space.10", table.unpack(parts) }
end

local HzToolRun = ui.component(function(props: Props): Node
	local call = props.call
	local open = control.binding(props.open, props.default_open == true)
	local running = call.status == "running"
	local trigger: { [any]: any } = {
		role = "button",
		label = `{call.title or call.tool}, {M.SPOKEN[call.status]}`,
		expanded = function(): boolean
			return open:get()
		end,
		w_full = true,
		min_w = 0,
		h = "$horizon.size.control_lg",
		-- (A column short of room squeezes what may shrink; the web's flex
		-- items keep their content's height.)
		shrink = 0,
		px = "$horizon.space.10",
		gap = "$horizon.space.8",
		items = "center",
		focusable = true,
		focus = control.ring,
		color = "$horizon.color.fg",
		on_click = toggle(open, props.on_open_change),
		icons.svg(M.icon(call.tool), { size = GLYPH, tint = "$horizon.color.fg_muted" }),
		control.text {
			call.title or call.tool,
			literal = true,
			truncate = true,
			grow = 1,
			min_w = 0,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
			-- (Running: the web's `hz-ai-shimmer`, at rest; Gaps.md.)
			color = if running then "$horizon.depth.shimmer" else "$horizon.color.fg",
		},
		mark(call.status),
		if call.duration_ms
			then control.text {
				M.format_duration(call.duration_ms),
				literal = true,
				shrink = 0,
				tabular = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_subtle",
			}
			else nil,
		chevron(open),
	}
	hzDepth.live_key(trigger)
	return ui.column {
		w_full = true,
		gap = "$horizon.space.6",
		ui.row(trigger),
		ui.show(open, function(): Node
			return details(call)
		end),
	}
end)

local HzToolRunGroup = ui.component(function(props: GroupProps): Node
	local calls = props.calls
	local active, failed = M.active_count(calls), M.failed_count(calls)
	local default = if props.default_open ~= nil then props.default_open else active > 0
	local open = control.binding(props.open, default)
	local trigger: { [any]: any } = {
		role = "button",
		label = M.group_label(calls),
		expanded = function(): boolean
			return open:get()
		end,
		h = "$horizon.chat.pill",
		pl = "$horizon.space.10",
		pr = "$horizon.space.8",
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$radius.full",
		focusable = true,
		focus = control.ring,
		color = "$horizon.color.fg",
		on_click = toggle(open, props.on_open_change),
		icons.svg("tool", { size = MARK, tint = "$horizon.color.fg_muted" }),
		control.text {
			M.group_label(calls),
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			weight = "$horizon.weight.medium",
		},
		chevron(open),
	}
	hzDepth.live_key(trigger)
	local rows: { Node } = {}
	for _, c in calls do
		table.insert(rows, HzToolRun { call = c })
	end
	return ui.column {
		w_full = true,
		gap = "$horizon.space.6",
		ui.row {
			flex_wrap = true,
			items = "center",
			gap = "$horizon.space.6",
			ui.row(trigger),
			if active > 0 then HzBadge { text = `{active} in progress`, tone = "ai", size = "sm" } else nil,
			if failed > 0 then HzBadge { text = `{failed} failed`, tone = "danger", size = "sm" } else nil,
		},
		ui.show(
			open,
			ui.column {
				w_full = true,
				gap = "$horizon.space.6",
				pt = "$horizon.space.2",
				label = "Tool calls",
				table.unpack(rows),
			}
		),
	}
end)

M.HzToolRun = HzToolRun
M.HzToolRunGroup = HzToolRunGroup

return M
