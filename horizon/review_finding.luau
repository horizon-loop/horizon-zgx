-- HzReviewFinding: one code review finding, ready to act on: the severity,
-- the title and file:line, the excerpt with the flagged lines tinted, the
-- reasoning, the suggested fix as a diff, Apply fix / Reply / Dismiss and the
-- replies. The review's other findings collapse into a list under it;
-- choosing one opens it in the card. A resolved or dismissed finding
-- collapses, struck through, with Reopen (desktop: horizon-native
-- HzReviewFinding, Components/AI/HzReviewFinding.swift, rules
-- HzReviewFindingLogic; web: horizon-ui `ReviewFinding`,
-- components/ai/ReviewFinding.tsx).
--
--   HzReviewFinding {
--       findings = { { id = "double-charge", severity = "blocker", title = "…", file = "src/payments/retry.ts",
--                      line = 43, end_line = 45, code = source, code_start = 40, reasoning = "…", fix = { … } } },
--       on_apply_fix = function(id) … end,
--   }
--
-- A finding is native `HzFinding` in snake_case: `id severity title file
-- line end_line? reviewer? category? code? code_start? reasoning? fix?
-- fix_start? status? resolution? replies?` (`fix` unified diff lines, each
-- starting "+", "-" or " "). `findings` is a list or a list state; `active`
-- a binding of the open finding's id (default: the first unsettled). The
-- user's Apply fix, Dismiss and Reopen show at once and hold until the
-- finding's `status` changes; a reply shows at once and stays until its
-- `replies` change. Under 512 wide (a container query) it takes the narrow
-- layout.

local HzButton = require("@self/button")
local agent = require("@self/agent_thread")
local control = require("@self/control")
local icons = require("@self/icons")
local syntax = require("@self/syntax")

export type Severity = "blocker" | "major" | "minor" | "nit"
export type Status = "open" | "applying" | "resolved" | "dismissed"
export type Finding = {
	id: string,
	severity: Severity,
	title: string,
	file: string,
	line: number,
	end_line: number?,
	reviewer: string?,
	category: string?,
	code: string?,
	code_start: number?,
	reasoning: string?,
	fix: { string }?,
	fix_start: number?,
	status: Status?,
	resolution: string?,
	replies: { agent.Reply }?,
}

export type Props = {
	findings: any,
	active: any?,
	-- A note beside the actions (what Apply fix does).
	apply_hint: string?,
	disabled: any?,
	on_apply_fix: ((id: string) -> ())?,
	on_reply: ((id: string, text: string) -> ())?,
	on_dismiss: ((id: string) -> ())?,
	on_reopen: ((id: string) -> ())?,
	id: string?,
}

local M = {}

-- Each severity's badge (fill, ink, icon) and flagged-line tint (web
-- SEVERITY).
local SEVERITY = {
	blocker = {
		label = "Blocker",
		fill = "$horizon.color.danger",
		fg = "$horizon.color.on_fill",
		icon = "alertCircle",
		flag = "$horizon.depth.flag_blocker",
	},
	major = {
		label = "Major",
		fill = "$horizon.color.warning_tint",
		fg = "$horizon.color.warning_fg",
		icon = "alert",
		flag = "$horizon.depth.flag_major",
	},
	minor = {
		label = "Minor",
		fill = "$horizon.color.info_tint",
		fg = "$horizon.color.info_fg",
		icon = "info",
		flag = "$horizon.depth.flag_minor",
	},
	nit = {
		label = "Nit",
		fill = "$horizon.color.hover_2",
		fg = "$horizon.color.fg_muted",
		icon = "minus",
		flag = "$horizon.color.hover_2",
	},
}

-- The extensions the web highlights (web EXT_LANGUAGE); anything else is
-- plain text.
local EXT_LANGUAGE: { [string]: string } = {
	ts = "typescript",
	mts = "typescript",
	cts = "typescript",
	tsx = "tsx",
	js = "javascript",
	mjs = "javascript",
	jsx = "javascript",
	kt = "kotlin",
	kts = "kotlin",
	go = "go",
	rs = "rust",
	py = "python",
	json = "json",
	sh = "bash",
	bash = "bash",
	zsh = "bash",
}

-- The rules (native `HzReviewFindingLogic`).
M.logic = {}

function M.logic.base_name(path: string): string
	return string.match(path, "([^/]*)$") or path
end

function M.logic.language(path: string): string
	local ext = string.match(path, "%.([^./]*)$")
	return if ext then EXT_LANGUAGE[string.lower(ext)] or "plain" else "plain"
end

-- "43–45", or "43" for one line.
function M.logic.span(f: Finding): string
	if f.end_line and f.end_line ~= f.line then
		return `{f.line}–{f.end_line}`
	end
	return tostring(f.line)
end

-- "Found by Reviewer · correctness".
function M.logic.found(f: Finding): string
	local parts = {}
	if f.reviewer and f.reviewer ~= "" then
		table.insert(parts, `Found by {f.reviewer}`)
	end
	if f.category and f.category ~= "" then
		table.insert(parts, f.category)
	end
	return table.concat(parts, " · ")
end

function M.logic.settled(s: Status): boolean
	return s == "resolved" or s == "dismissed"
end

export type FixRow = { text: string, sign: ("+" | "-")?, old: number?, new: number? }

-- The fix's rows, numbered from `fix_start` (else `code_start`, else `line`)
-- on both sides.
function M.logic.fix_rows(f: Finding): { FixRow }
	local old = f.fix_start or f.code_start or f.line
	local new = old
	local out = {}
	for _, raw in f.fix or {} do
		local first = string.sub(raw, 1, 1)
		local sign = if first == "+" or first == "-" then first else nil
		-- hz-literal: past the sign, a string offset.
		local text = if sign or first == " " then string.sub(raw, 2) else raw
		if sign == "+" then
			table.insert(out, { text = text, sign = "+", new = new })
			new += 1
		elseif sign == "-" then
			table.insert(out, { text = text, sign = "-", old = old })
			old += 1
		else
			table.insert(out, { text = text, old = old, new = new })
			old += 1
			new += 1
		end
	end
	return out
end

-- The fixed code (context and added lines), as Copy writes it.
function M.logic.fixed_text(rows: { FixRow }): string
	local out = {}
	for _, r in rows do
		if r.sign ~= "-" then
			table.insert(out, r.text)
		end
	end
	return table.concat(out, "\n")
end

-- A finding's status: the user's while the host's is unchanged, else the
-- host's (default open). `local_` maps ids to `{ base, status }`, `base`
-- the host's status then ("" for none).
function M.logic.status_of(f: Finding, local_: { [string]: any }): Status
	local mine = local_[f.id]
	if mine and mine.base == (f.status or "") then
		return mine.status
	end
	return f.status or "open"
end

-- "4 more findings in retry.ts" (the file only when they share one).
function M.logic.others_title(others: { Finding }): string
	local files: { [string]: boolean } = {}
	local count = 0
	for _, x in others do
		local name = M.logic.base_name(x.file)
		if not files[name] then
			files[name] = true
			count += 1
		end
	end
	local noun = if #others == 1 then "finding" else "findings"
	local only = next(files)
	return `{#others} more {noun}` .. (if count == 1 then ` in {only}` else "")
end

-- hz-literal: the badge's height and icon, the location chip's height and
-- icon, the code rows' icons, the settled icon (web `h-[18px]`,
-- `size-[11px]`, `h-[22px]`, `size-3`, `size-3.5`, `size-4`; literals
-- there too).
local BADGE_H = 18
local BADGE_ICON = 11
local LOCATION_H = 22
local LOCATION_ICON = 12
local HEAD_ICON = 14
local SETTLED_ICON = 16

-- The severity badge (web `SeverityBadge`): 18 tall, 7 sideways, a pill,
-- xs medium, an 11 icon. `width`: a fixed width, the content centred.
function M.badge(severity: Severity, width: any?): Node
	local s = SEVERITY[severity]
	assert(s, `HzReviewFinding: no severity "{severity}"`)
	return ui.row {
		h = BADGE_H,
		w = width,
		shrink = 0,
		items = "center",
		justify = "center",
		gap = "$horizon.space.4",
		px = "$horizon.agent.badge_px",
		rounded = "$radius.full",
		bg = s.fill,
		color = s.fg,
		label = s.label,
		class = "hz-severity",
		icons.svg(s.icon, { size = BADGE_ICON, shrink = 0 }),
		control.text {
			s.label,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			weight = "$horizon.weight.medium",
		},
	}
end

-- The location (web `Location`): 22 tall, 8 sideways, chip corner, hover_2,
-- mono sm accent_fg after a 12 file icon.
local function location(f: Finding, extra: { [any]: any }): Node
	local p: { [any]: any } = {
		h = LOCATION_H,
		min_w = 0,
		shrink = 0,
		items = "center",
		gap = "$horizon.agent.location_gap",
		px = "$horizon.space.8",
		rounded = "$horizon.radius.chip",
		bg = "$horizon.color.hover_2",
		color = "$horizon.color.accent_fg",
		icons.svg("fileCode", { size = LOCATION_ICON, shrink = 0 }),
		control.text {
			`{f.file}:{M.logic.span(f)}`,
			literal = true,
			truncate = true,
			min_w = 0,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
		},
	}
	for k, v in extra do
		p[k] = v
	end
	return ui.row(p)
end

local function caption(text: string, color: string, extra: { [any]: any }?): Node
	local p: { [any]: any } = {
		text,
		literal = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		color = color,
	}
	for k, v in extra or {} do
		p[k] = v
	end
	return control.text(p)
end

-- hz-literal: a narrow code row (web `@max-[32rem]:leading-[18px]`).
local NARROW_LINE = 18

-- hz-literal: the number columns (web `w-10` excerpt, `w-[34px]` fix; literals
-- there too).
local EXCERPT_NUMBER = 40
local FIX_NUMBER = 34

-- The minus sign a removed line and the count take (web "−").
local MINUS = "−"

-- A line number (web `NUM`): mono xs subtle tabular, right-aligned in
-- `width` with `pad` after it (narrow 30 wide, `narrow_pad` after).
local function number(n: number?, width: number, pad: string, narrow_pad: string): Node
	return ui.row {
		w = width,
		h = "$horizon.code.line",
		pr = pad,
		-- hz-literal: the narrow number column (web `@max-[32rem]:w-[30px]`).
		queries = agent.narrow { w = 30, pr = narrow_pad, h = NARROW_LINE },
		shrink = 0,
		items = "center",
		justify = "end",
		aria_hidden = true,
		control.text {
			if n then tostring(n) else "",
			literal = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			color = "$horizon.color.fg_subtle",
			tabular = true,
		},
	}
end

-- A code line's tokens as runs; `strike` strikes the text after its
-- indentation (a removed fix line).
local function code_text(tokens: { syntax.Token }, strike: boolean): Node
	local props: { [any]: any } = {
		literal = true,
		font = "$horizon.font.mono",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.code.line",
		color = "$horizon.color.fg",
		queries = agent.narrow { text_size = "$horizon.text.xs.size", line_height = NARROW_LINE },
	}
	if #tokens == 0 then
		table.insert(props, ui.span { " ", literal = true })
	end
	local indent = 0
	if strike then
		local all = {}
		for _, t in tokens do
			table.insert(all, t.text)
		end
		indent = #(string.match(table.concat(all), "^%s*") or "")
	end
	for _, t in tokens do
		local color = syntax.COLOR[t.kind or "plain"]
		local lead = math.min(indent, #t.text)
		indent -= lead
		if lead > 0 then
			table.insert(props, ui.span { string.sub(t.text, 1, lead), literal = true, color = color })
		end
		if lead < #t.text then
			table.insert(
				props,
				ui.span { string.sub(t.text, lead + 1), literal = true, color = color, strike = strike or nil }
			)
		end
	end
	return control.rich(props)
end

-- A row's backdrop: its tint (or nothing) the body's width.
local function backdrop(fill: string?): Node
	return ui.div {
		h = "$horizon.code.line",
		queries = agent.narrow { h = NARROW_LINE },
		bg = fill,
	}
end

-- A code block of the card (web `BLOCK`, `BLOCK_HEAD`, `BODY`): the inset
-- well, line_soft ring, card corner, clipped; a 32 panel header (12 in, 6 at
-- the end, 8 apart) over a line_soft line; the body 6 above and below. The
-- body is two layers of rows at the same heights (as HzCodeBlock's): the
-- tints span the body's width and stay, the text over them scrolls sideways.
local function block(head: { Node }, rows: { Node }, tints: { Node }, label: string): Node
	local header: { [any]: any } = {
		w_full = true,
		h = "$horizon.code.header",
		shrink = 0,
		relative = true,
		items = "center",
		gap = "$horizon.space.8",
		pl = "$horizon.space.12",
		pr = "$horizon.space.6",
		bg = "$horizon.color.panel",
		ui.div {
			absolute = true,
			left = 0,
			right = 0,
			bottom = 0,
			h = 1,
			bg = "$horizon.color.line_soft",
			aria_hidden = true,
		},
	}
	for _, n in head do
		table.insert(header, n)
	end
	return ui.column {
		-- (A clipped box would shrink below its rows in a short column.)
		shrink = 0,
		w_full = true,
		bg = "$horizon.color.inset",
		rounded = "$horizon.radius.card",
		overflow = "hidden",
		outline = 1,
		outline_offset = 0,
		outline_color = "$horizon.color.line_soft",
		role = "group",
		label = label,
		ui.row(header),
		ui.overlay {
			w_full = true,
			py = "$horizon.space.6",
			ui.column { w_full = true, table.unpack(tints) },
			ui.scroll_x { w_full = true, ui.column { table.unpack(rows) } },
		},
	}
end

-- The excerpt: the file's name, its language tag, "lines a–b"; numbered
-- rows, the flagged ones tinted by severity.
local function excerpt(f: Finding): Node
	local start = f.code_start or f.line
	local language = M.logic.language(f.file)
	local lines = syntax.highlight(f.code or "", language)
	local last = f.end_line or f.line
	local name = M.logic.base_name(f.file)
	local rows, tints = {}, {}
	for i, line in lines do
		local n = start + i - 1
		local flagged = n >= f.line and n <= last
		table.insert(
			rows,
			ui.row {
				items = "start",
				label = if flagged then "Flagged" else nil,
				number(n, EXCERPT_NUMBER, "$horizon.space.12", "$horizon.space.8"),
				ui.row { pr = "$horizon.space.12", code_text(line.tokens, false) },
			}
		)
		table.insert(tints, backdrop(if flagged then SEVERITY[f.severity].flag else nil))
	end
	local head: { Node } = {
		icons.svg("fileCode", { size = HEAD_ICON, tint = "$horizon.color.fg_muted", shrink = 0 }),
		control.text {
			name,
			literal = true,
			truncate = true,
			min_w = 0,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg",
		},
	}
	if language ~= "plain" then
		local ext = string.match(name, "%.([^.]*)$") or name
		table.insert(head, agent.caps(ext))
	end
	table.insert(head, ui.div { grow = 1 })
	table.insert(head, caption(`lines {start}–{start + #lines - 1}`, "$horizon.color.fg_subtle", { shrink = 0 }))
	return block(head, rows, tints, `{name}, lines {start} to {start + #lines - 1}`)
end

-- hz-literal: the round copy button (web `size="sm"` `w-hz-control-sm px-0`,
-- a pill; its icon `[&_svg]:size-3.5`).
local COPY_ICON = 14

-- A 26 round ghost button (native `hzRoundButton`): fg_muted, the hover fill
-- and fg under the pointer.
local function round_ghost(icon: () -> string, label: () -> string, action: () -> (), tint: () -> string): Node
	return ui.row {
		role = "button",
		label = label,
		w = "$horizon.size.control_sm",
		h = "$horizon.size.control_sm",
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		color = "$horizon.color.fg_muted",
		focusable = true,
		focus = control.ring,
		hover = { bg = "$horizon.color.hover", color = "$horizon.color.fg" },
		active = { bg = "$horizon.color.pressed", color = "$horizon.color.fg" },
		on_click = action,
		ui.presence(icon, function(name: string): Node
			return icons.svg(name :: any, { size = COPY_ICON, tint = tint() })
		end),
	}
end

-- The suggested fix: "+N −N", Copy; two number columns, the sign column,
-- added rows success_tint, removed rows danger_tint struck after their
-- indentation.
local function fix(f: Finding, copied: any, copy: (string) -> ()): Node
	local language = M.logic.language(f.file)
	local rows_data = M.logic.fix_rows(f)
	local added, removed = 0, 0
	local rows, tints = {}, {}
	for _, r in rows_data do
		if r.sign == "+" then
			added += 1
		elseif r.sign == "-" then
			removed += 1
		end
		local tokens = (syntax.highlight(r.text, language)[1] or { tokens = {} }).tokens
		table.insert(
			rows,
			ui.row {
				items = "start",
				label = if r.sign == "+" then "Added" elseif r.sign == "-" then "Removed" else nil,
				number(r.old, FIX_NUMBER, "$horizon.space.8", "$horizon.space.8"),
				number(r.new, FIX_NUMBER, "$horizon.space.8", "$horizon.space.8"),
				ui.row {
					w = "$horizon.code.sign",
					shrink = 0,
					justify = "center",
					aria_hidden = true,
					control.text {
						if r.sign == "-" then MINUS elseif r.sign == "+" then "+" else "",
						literal = true,
						font = "$horizon.font.mono",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.code.line",
						color = if r.sign == "+" then "$horizon.color.success_fg" else "$horizon.color.danger_fg",
						queries = agent.narrow { text_size = "$horizon.text.xs.size", line_height = NARROW_LINE },
					},
				},
				ui.row { pr = "$horizon.space.12", code_text(tokens, r.sign == "-") },
			}
		)
		table.insert(
			tints,
			backdrop(
				if r.sign == "+"
					then "$horizon.color.success_tint"
					elseif r.sign == "-" then "$horizon.color.danger_tint"
					else nil
			)
		)
	end
	local fixed = M.logic.fixed_text(rows_data)
	local head: { Node } = {
		icons.svg("wand", { size = HEAD_ICON, tint = "$horizon.color.ai_2", shrink = 0 }),
		control.text {
			"Suggested fix",
			literal = true,
			shrink = 0,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg",
		},
		control.rich {
			literal = true,
			shrink = 0,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			weight = "$horizon.weight.medium",
			ui.span { `+{added}`, literal = true, color = "$horizon.color.success_fg" },
			ui.span { " ", literal = true },
			ui.span { `{MINUS}{removed}`, literal = true, color = "$horizon.color.danger_fg" },
		},
		ui.div { grow = 1 },
		round_ghost(function(): string
			return if copied:get() then "check" else "copy"
		end, function(): string
			return if copied:get() then "Copied" else "Copy fix"
		end, function()
			copy(fixed)
		end, function(): string
			return if copied:peek() then "$horizon.color.success_fg" else "currentColor"
		end),
	}
	return block(head, rows, tints, "Suggested fix")
end

-- A resolved or dismissed finding's row pieces (web `Settled`): the 16
-- check-circle (success) or ban (subtle) 28 in on each side (narrow none),
-- the struck title (sm muted), the note (xs subtle; narrow under the title),
-- a ghost Reopen.
local function settled(f: Finding, status: () -> Status, reopen: () -> (), disabled: any): { Node }
	local function dismissed(): boolean
		return status() == "dismissed"
	end
	local function note(): string
		return f.resolution or (if dismissed() then "Dismissed" else "Resolved")
	end
	return {
		ui.row {
			shrink = 0,
			mx = "$horizon.agent.settled_mx",
			queries = agent.narrow { mx = "$horizon.space.0" },
			aria_hidden = true,
			ui.show(
				dismissed,
				icons.svg("ban", { size = SETTLED_ICON, tint = "$horizon.color.fg_subtle" }),
				icons.svg("checkCircle", { size = SETTLED_ICON, tint = "$horizon.color.success" })
			),
		},
		ui.row {
			grow = 1,
			min_w = 0,
			items = "center",
			gap = "$horizon.space.10",
			queries = agent.narrow { direction = "column", items = "start", gap = "$horizon.space.0" },
			label = function(): string
				return `{if dismissed() then "Dismissed" else "Resolved"}: {f.title}, {note()}`
			end,
			control.rich {
				literal = true,
				grow = 1,
				min_w = 0,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
				ui.span { f.title, literal = true, strike = true },
			},
			caption(note(), "$horizon.color.fg_subtle", { shrink = 0 }),
		},
		HzButton {
			title = "Reopen",
			label = `Reopen: {f.title}`,
			variant = "ghost",
			size = "sm",
			disabled = disabled,
			action = reopen,
		},
	}
end

local function key(item: any): string
	return item.id
end

local HzReviewFinding = ui.component(function(props: Props): Node
	local function findings(): { Finding }
		return (control.value(props.findings) or {}) :: { Finding }
	end
	local function is_disabled(): boolean
		return control.value(props.disabled) == true
	end
	-- The user's status changes, by id: `{ base, status }`.
	local local_ = ui.use_state({} :: { [string]: any })
	local echo = ui.use_state({} :: { [string]: any })
	local replying = ui.use_state(false)
	local copied = ui.use_state(false)
	ui.effect(function()
		if copied:get() then
			-- (Web ReviewFinding holds "Copied" 1500 ms, as CodeBlock does.)
			ui.on_cleanup(ui.after(ui.theme.get("horizon.code.copied") :: number, function()
				copied:set(false)
			end))
		end
	end)

	local function status_of(f: Finding): Status
		return M.logic.status_of(f, local_:get())
	end
	local function find(id: string): Finding?
		for _, f in findings() do
			if f.id == id then
				return f
			end
		end
		return nil
	end
	local function first(): Finding?
		local all = findings()
		for _, f in all do
			if not M.logic.settled(status_of(f)) then
				return f
			end
		end
		return all[1]
	end
	-- (Uncontrolled, the first unsettled finding at first, as the web's
	-- default; a bound one falls back to it while it names none.)
	local start = first()
	local active = control.binding(props.active, if start then start.id else "")
	local function current(): Finding?
		return find(active:get()) or first()
	end
	local function set(id: string, status: Status)
		local f = find(id)
		local next = table.clone(local_:peek())
		next[id] = { base = if f then f.status or "" else "", status = status }
		local_:set(next)
	end
	local function open(id: string)
		replying:set(false)
		active:set(id)
	end
	local function copy(text: string)
		if ui.clipboard.write(text) then
			copied:set(false)
			copied:set(true)
		end
	end

	-- The open finding's card, built again as another opens or it settles.
	local function card(f: Finding): Node
		local function status(): Status
			local now = find(f.id)
			return status_of(now or f)
		end
		local function busy(): boolean
			return is_disabled() or status() == "applying"
		end
		local found = M.logic.found(f)
		local has_fix = f.fix ~= nil and #f.fix > 0
		local shown = ui.computed(function(): { any }
			local now = find(f.id) or f
			return agent.shown(now.replies or {}, echo:get()[f.id])
		end)

		local function apply()
			set(f.id, "resolved")
			if props.on_apply_fix then
				props.on_apply_fix(f.id)
			end
		end
		local function dismiss()
			replying:set(false)
			set(f.id, "dismissed")
			if props.on_dismiss then
				props.on_dismiss(f.id)
			end
		end
		-- sm; narrow control_lg tall with base type, sm's sides, each a third
		-- (web `[&>button]:h-hz-control-lg flex-1 text-hz-base`).
		local function actions(narrow: boolean): Node
			local row: { [any]: any } = {
				w_full = true,
				items = "center",
				gap = "$horizon.space.8",
			}
			if has_fix then
				table.insert(
					row,
					HzButton {
						title = "Apply fix",
						variant = "primary",
						size = "sm",
						tall = narrow,
						icon = "check",
						full_width = narrow,
						is_loading = function(): boolean
							return status() == "applying"
						end,
						disabled = props.disabled,
						action = apply,
					}
				)
			end
			table.insert(
				row,
				HzButton {
					title = "Reply",
					variant = "secondary",
					size = "sm",
					tall = narrow,
					icon = "reply",
					full_width = narrow,
					disabled = busy,
					action = function()
						replying:set(true)
					end,
				}
			)
			table.insert(
				row,
				HzButton {
					title = "Dismiss",
					variant = "ghost",
					size = "sm",
					tall = narrow,
					icon = "x",
					full_width = narrow,
					disabled = busy,
					action = dismiss,
				}
			)
			if props.apply_hint and not narrow then
				table.insert(
					row,
					caption(props.apply_hint, "$horizon.color.fg_subtle", {
						grow = 1,
						min_w = 0,
						truncate = true,
						align = "right",
					})
				)
			end
			if narrow then
				-- Each takes what its label needs, then a share of the rest (the
				-- web's are equal thirds, `flex-1`; zgx's labels run wider than
				-- Chromium's, so thirds would cut "Apply fix": Gaps.md).
				for i = 1, #row do
					row[i] = ui.row { grow = 1, row[i] }
				end
			end
			return ui.row(row)
		end

		local body: { [any]: any } = {
			w_full = true,
			gap = "$horizon.space.12",
			p = "$horizon.space.16",
			queries = agent.narrow { p = "$horizon.agent.narrow_p" },
			role = "article",
			label = f.title,
			class = "hz-finding",
			-- The header: badge, title over "Found by …", the location.
			ui.row {
				w_full = true,
				items = "start",
				gap = "$horizon.space.10",
				ui.column {
					shrink = 0,
					-- (The web's `mt-px`.)
					ui.div { h = 1 },
					M.badge(f.severity),
				},
				ui.column {
					grow = 1,
					min_w = 0,
					gap = "$horizon.space.2",
					control.text {
						f.title,
						literal = true,
						role = "heading",
						heading = 3, -- hz-literal: a heading level (web h3)
						wrap = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.md.size",
						line_height = "$horizon.text.md.line",
						weight = "$horizon.weight.semibold",
						color = "$horizon.color.fg",
					},
					if found ~= "" then caption(found, "$horizon.color.fg_subtle") else nil,
				},
				location(f, agent.only_wide { max_w = "45%" }),
			},
			location(f, agent.only_narrow { self = "start" }),
		}
		if f.code then
			table.insert(body, excerpt(f))
		end
		if f.reasoning then
			table.insert(body, agent.text(f.reasoning, { step = "base", line = "$horizon.agent.reasoning_line" }))
		end
		if has_fix then
			table.insert(body, fix(f, copied, copy))
		end
		table.insert(body, ui.row(agent.only_wide { w_full = true, actions(false) }))
		table.insert(body, ui.row(agent.only_narrow { w_full = true, actions(true) }))
		table.insert(
			body,
			ui.show(
				function(): boolean
					return #shown:get() > 0 or replying:get()
				end,
				agent.section {
					ui.show(function(): boolean
						return #shown:get() > 0
					end, agent.HzThreadMessages { replies = shown }),
					ui.show(
						replying,
						agent.HzReplyField {
							placeholder = "Reply to the reviewer…",
							label = `Reply to: {f.title}`,
							disabled = props.disabled,
							auto_focus = true,
							on_send = function(text: string)
								local now = find(f.id) or f
								local next = table.clone(echo:peek())
								next[f.id] = agent.adding(text, now.replies or {}, next[f.id])
								echo:set(next)
								if props.on_reply then
									props.on_reply(f.id, text)
								end
							end,
							on_cancel = function()
								replying:set(false)
							end,
						}
					),
				}
			)
		)
		return ui.column(agent.card(body))
	end

	-- A settled open finding: one row (min 48, 8 16 8 12).
	local function settled_card(f: Finding): Node
		local p: { [any]: any } = {
			w_full = true,
			-- hz-literal: the settled card's height (web `min-h-12`).
			min_h = 48,
			items = "center",
			gap = "$horizon.space.10",
			py = "$horizon.space.8",
			pl = "$horizon.space.16",
			pr = "$horizon.space.12",
			queries = agent.narrow { pl = "$horizon.agent.narrow_p" },
			class = "hz-finding-settled",
			M.badge(f.severity),
		}
		for _, n in
			settled(f, function(): Status
				return status_of(find(f.id) or f)
			end, function()
				set(f.id, "open")
				if props.on_reopen then
					props.on_reopen(f.id)
				end
			end, props.disabled)
		do
			table.insert(p, n)
		end
		return ui.row(agent.card(p))
	end

	-- The others: their count and file, "K resolved", a row each.
	local others = ui.computed(function(): { Finding }
		local c = current()
		local out = {}
		for _, x in findings() do
			if not c or x.id ~= c.id then
				table.insert(out, x)
			end
		end
		return out
	end)
	local function other_row(x: Finding): Node
		local function status(): Status
			return status_of(find(x.id) or x)
		end
		local function is_settled(): boolean
			return M.logic.settled(status())
		end
		local function frame(children: { Node }, extra: { [any]: any }?): Node
			local p: { [any]: any } = {
				w_full = true,
				relative = true,
				-- hz-literal: a row's least height (web `min-h-10`).
				min_h = 40,
				items = "center",
				gap = "$horizon.space.10",
				pl = "$horizon.space.16",
				pr = "$horizon.space.12",
				queries = agent.narrow { pl = "$horizon.agent.narrow_p" },
				agent.hairline("$horizon.color.line_soft"),
			}
			for k, v in extra or {} do
				p[k] = v
			end
			for _, c in children do
				table.insert(p, c)
			end
			return ui.row(p)
		end
		local open_row = frame({
			ui.row(agent.only_wide { shrink = 0, M.badge(x.severity, 72) }),
			ui.row(agent.only_narrow { shrink = 0, M.badge(x.severity) }),
			control.text {
				x.title,
				literal = true,
				grow = 1,
				min_w = 0,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg",
			},
			caption(
				`{M.logic.base_name(x.file)}:{x.line}`,
				"$horizon.color.fg_subtle",
				agent.only_wide { font = "$horizon.font.mono", shrink = 0 }
			),
			icons.svg("chevronDown", { size = HEAD_ICON, tint = "$horizon.color.fg_subtle", shrink = 0 }),
		}, {
			role = "button",
			label = `{SEVERITY[x.severity].label}: {x.title}, {M.logic.base_name(x.file)}:{M.logic.span(x)}`,
			rounded = "$horizon.radius.control",
			focusable = true,
			focus = control.ring,
			hover = { bg = "$horizon.color.hover" },
			on_click = function()
				open(x.id)
			end,
			class = "hz-other-finding",
		})
		local done = frame(settled(x, status, function()
			set(x.id, "open")
			if props.on_reopen then
				props.on_reopen(x.id)
			end
		end, props.disabled))
		return ui.show(is_settled, done, open_row)
	end
	local others_card = ui.column(agent.card {
		w_full = true,
		py = "$horizon.space.4",
		class = "hz-other-findings",
		ui.row {
			w_full = true,
			items = "center",
			gap = "$horizon.space.8",
			px = "$horizon.space.16",
			py = "$horizon.space.8",
			queries = agent.narrow { px = "$horizon.agent.narrow_p" },
			control.text {
				function(): string
					return M.logic.others_title(others:get())
				end,
				grow = 1,
				min_w = 0,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				weight = "$horizon.weight.semibold",
				color = "$horizon.color.fg",
			},
			ui.show(
				function(): boolean
					return M.closed(others:get(), local_:get()) > 0
				end,
				caption(function(): string
					return `{M.closed(others:get(), local_:get())} resolved`
				end, "$horizon.color.fg_subtle", { shrink = 0 })
			),
		},
		ui.each(others, function(x: Finding): Node
			return other_row(x)
		end, { key = key, w_full = true, role = "list", label = "Other findings" }),
	})

	return ui.column {
		id = props.id,
		w_full = true,
		min_w = 0,
		container = true,
		gap = "$horizon.space.12",
		role = "group",
		label = "Review findings",
		ui.presence(function(): string?
			local f = current()
			if not f then
				return nil
			end
			return `{f.id}\31{if M.logic.settled(status_of(f)) then "settled" else "open"}`
		end, function(k: string): Node
			local id = string.match(k, "^(.-)\31") :: string
			local f = find(id) :: Finding
			return if M.logic.settled(status_of(f)) then settled_card(f) else card(f)
		end, { w_full = true }),
		ui.show(function(): boolean
			return #others:get() > 0
		end, others_card),
	}
end)

-- How many of `others` are resolved or dismissed.
function M.closed(others: { Finding }, local_: { [string]: any }): number
	local n = 0
	for _, x in others do
		if M.logic.settled(M.logic.status_of(x, local_)) then
			n += 1
		end
	end
	return n
end

M.HzReviewFinding = HzReviewFinding

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzReviewFinding(props)
	end,
})
