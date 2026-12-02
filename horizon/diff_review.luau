-- HzDiffReview: a review surface for a multi-file change (web: horizon-ui
-- `DiffReview`, components/ai/DiffReview.tsx; desktop `HzDiffReview`,
-- Components/AI/HzDiffReview.swift). A summary tray (files changed,
-- +added −removed, the Unified / Split switch, Reject all and Accept all),
-- then a card per file: a disclosure whose header is the file icon and mono
-- path with its counts, holding the file's hunks. Each hunk has its `@@`
-- strip and Reject / Accept buttons that show while the pointer is on it or
-- focus is in it; a decided hunk collapses to a one-line receipt.
--
--   local files = ui.state("files", DIFF)
--   HzDiffReview { files = files, on_hunk_decision = function(file, hunk, decision) … end }
--
-- `files` is a list of files (`{ path, kind?, hunks = { { id, header,
-- lines = { { text, diff? } }, status? } } }`), plain or a state. A hunk's
-- `status` (`"pending" | "accepted" | "rejected"`) controls it; deciding a
-- hunk writes its `status` back into a `files` state (`set_key`, in place),
-- or for a plain list keeps the decision here. `on_hunk_decision(file,
-- hunk_id, decision)` is told either way (`file` 1-based). `on_accept_all` /
-- `on_reject_all`, when given, own the bulk decisions; without them the
-- bulk buttons decide every pending hunk here. `view` (a state of
-- `"unified" | "split"`, else `default_view`) is the layout. Line text is
-- coloured by the file's language (`syntax.luau`, from its kind).

local HzButton = require("@self/button")
local HzSegmented = require("@self/segmented")
local HzFileIcon = require("@self/file_icon")
local icons = require("@self/icons")
local syntax = require("@self/syntax")
local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Decision = "accepted" | "rejected"
export type Status = "pending" | "accepted" | "rejected"
export type View = "unified" | "split"
export type CodeLine = { text: string, diff: ("add" | "remove")? }
export type Hunk = { id: string, header: string, lines: { CodeLine }, status: Status? }
export type File = {
	path: string,
	kind: string?,
	language: string?,
	added: number?,
	removed: number?,
	hunks: { Hunk },
}
export type Props = {
	files: any,
	view: any?,
	default_view: View?,
	on_hunk_decision: ((file: number, hunk: string, decision: Decision) -> ())?,
	on_accept_all: (() -> ())?,
	on_reject_all: (() -> ())?,
}

-- A numbered line (native HzDiffReviewLogic.Row).
export type Row = { line: CodeLine, old: number?, new: number? }
export type SplitRow = { before: Row?, after: Row? }

local M = {}

-- Numbers a hunk's lines from its header's start lines (1 without them):
-- context counts on both sides, removals on the old, additions on the new.
function M.numbered(hunk: Hunk): { Row }
	local a, b = string.match(hunk.header, "@@ %-(%d+)[,%d]* %+(%d+)")
	local old, new = tonumber(a) or 1, tonumber(b) or 1
	local out: { Row } = {}
	for _, line in hunk.lines do
		if line.diff == "remove" then
			table.insert(out, { line = line, old = old })
			old += 1
		elseif line.diff == "add" then
			table.insert(out, { line = line, new = new })
			new += 1
		else
			table.insert(out, { line = line, old = old, new = new })
			old += 1
			new += 1
		end
	end
	return out
end

-- Pairs each run of removals with the run of additions after it, so the
-- two columns line up (web `toSplit`).
function M.split(rows: { Row }): { SplitRow }
	local out: { SplitRow } = {}
	local i = 1
	while i <= #rows do
		if not rows[i].line.diff then
			table.insert(out, { before = rows[i], after = rows[i] })
			i += 1
		else
			local removed, added = {}, {}
			while i <= #rows and rows[i].line.diff == "remove" do
				table.insert(removed, rows[i])
				i += 1
			end
			while i <= #rows and rows[i].line.diff == "add" do
				table.insert(added, rows[i])
				i += 1
			end
			for k = 1, math.max(#removed, #added) do
				table.insert(out, { before = removed[k], after = added[k] })
			end
		end
	end
	return out
end

-- A file's added and removed counts: its own, else its hunks' lines.
function M.counts(file: File): (number, number)
	if file.added and file.removed then
		return file.added, file.removed
	end
	local added, removed = 0, 0
	for _, hunk in file.hunks do
		for _, line in hunk.lines do
			if line.diff == "add" then
				added += 1
			elseif line.diff == "remove" then
				removed += 1
			end
		end
	end
	return file.added or added, file.removed or removed
end

-- "1 file changed", "2 files changed".
function M.summary(count: number): string
	return `{count} {if count == 1 then "file" else "files"} changed`
end

-- The language a file kind's lines are coloured in (web `FileKind` names).
local LANGUAGE: { [string]: syntax.Language } = {
	kotlin = "kotlin",
	ts = "typescript",
	tsx = "tsx",
	js = "javascript",
	jsx = "javascript",
	python = "python",
	go = "go",
	rust = "rust",
	json = "json",
	shell = "bash",
}

local SIGN = { add = "+", remove = "\u{2212}" }
local SIGN_COLOR = { add = "$horizon.color.success_fg", remove = "$horizon.color.danger_fg" }
local TINT = { add = "$horizon.color.success_tint", remove = "$horizon.color.danger_tint" }
local SPOKEN = { add = "Added: ", remove = "Removed: " }

local MONO = "$horizon.font.mono"
local LINE = "$horizon.code.line"

-- A line's coloured runs; a removal's text is struck after its indentation
-- (web `Tokens` with `strike`).
local function code(line: CodeLine, language: syntax.Language, wrap: boolean): Node
	local tokens = (syntax.highlight(line.text, language)[1] or { tokens = {} }).tokens
	local strike = line.diff == "remove"
	local indent = if strike then #(string.match(line.text, "^%s*") or "") else 0
	local runs: { [any]: any } = {
		literal = true,
		label = if line.diff then SPOKEN[line.diff] .. line.text else line.text,
		font = MONO,
		text_size = "$horizon.text.sm.size",
		line_height = LINE,
		color = "$horizon.color.fg",
		wrap = wrap or nil,
		min_w = if wrap then 0 else nil,
		grow = if wrap then 1 else nil,
		basis = if wrap then 0 else nil,
	}
	if #tokens == 0 then
		table.insert(runs, ui.span { " ", literal = true })
	end
	for _, t in tokens do
		local color = syntax.COLOR[t.kind or "plain"]
		local lead = math.min(indent, #t.text)
		indent -= lead
		if lead > 0 then
			table.insert(runs, ui.span { string.sub(t.text, 1, lead), literal = true, color = color })
		end
		if lead < #t.text then
			table.insert(runs, ui.span { string.sub(t.text, lead + 1), literal = true, color = color, strike = strike })
		end
	end
	return control.rich(runs)
end

-- A line number (web NUM: `w-10 px-2 text-right text-hz-xs leading-5
-- text-hz-fg-subtle hz-tabular`), in the body's mono.
local function number(n: number?): Node
	return ui.row {
		w = "$horizon.diff.number",
		h = LINE,
		px = "$horizon.space.8",
		shrink = 0,
		justify = "end",
		items = "center",
		aria_hidden = true,
		control.text {
			if n then tostring(n) else "",
			literal = true,
			font = MONO,
			text_size = "$horizon.text.xs.size",
			color = "$horizon.color.fg_subtle",
			tabular = true,
		},
	}
end

-- Unified rows: both numbers, the sign column, the text 12 short of the
-- end; tints run the body's width under rows that scroll sideways (web
-- `w-full min-w-max`, as HzCodeBlock's backdrop does).
local function unified(rows: { Row }, language: syntax.Language): ({ Node }, { Node })
	local lines, tints = {}, {}
	for _, row in rows do
		local diff = row.line.diff
		table.insert(
			lines,
			ui.row {
				h = LINE,
				items = "start",
				number(row.old),
				number(row.new),
				ui.row {
					w = "$horizon.code.sign",
					shrink = 0,
					justify = "center",
					aria_hidden = true,
					control.text {
						if diff then SIGN[diff] else "",
						literal = true,
						font = MONO,
						text_size = "$horizon.text.sm.size",
						line_height = LINE,
						color = if diff then SIGN_COLOR[diff] else nil,
					},
				},
				ui.row { pr = "$horizon.space.12", code(row.line, language, false) },
			}
		)
		table.insert(tints, ui.div { h = LINE, bg = if diff then TINT[diff] else nil })
	end
	return lines, tints
end

-- One side of a split row: its number and its text, wrapping; a side with
-- no line there is panel-filled. The after side has a hairline down its
-- start (web `hz-hairline-l`, under its content).
local function cell(row: Row?, side: "before" | "after", language: syntax.Language): Node
	local diff = if row then row.line.diff else nil
	return ui.row {
		relative = true,
		grow = 1,
		basis = 0,
		min_w = 0,
		items = "start",
		bg = if row then (if diff then TINT[diff] else nil) else "$horizon.color.panel",
		if side == "after"
			then ui.div {
				absolute = true,
				left = 0,
				top = 0,
				bottom = 0,
				w = 1,
				bg = "$horizon.color.line",
				aria_hidden = true,
			}
			else nil,
		number(if row then (if side == "before" then row.old else row.new) else nil),
		if row then ui.row { grow = 1, basis = 0, min_w = 0, pr = "$horizon.space.12", code(row.line, language, true) } else nil,
	}
end

local function split(rows: { Row }, language: syntax.Language): Node
	local out: { [any]: any } = { py = "$horizon.space.4", w_full = true }
	for _, pair in M.split(rows) do
		table.insert(
			out,
			ui.row {
				items = "stretch",
				cell(pair.before, "before", language),
				cell(pair.after, "after", language),
			}
		)
	end
	return ui.column(out)
end

-- A decided hunk's one-line receipt (web `Receipt`): accepted on the
-- success tint in its ink, rejected subtle and struck through.
local function receipt(hunk: Hunk, status: Decision, refocus: { key: string? }, key: string): Node
	local accepted = status == "accepted"
	local strike = not accepted
	return ui.row {
		w_full = true,
		h = "$horizon.diff.receipt",
		gap = "$horizon.space.8",
		px = "$horizon.space.12",
		items = "center",
		bg = if accepted then "$horizon.color.success_tint" else nil,
		color = if accepted then "$horizon.color.success_fg" else "$horizon.color.fg_subtle",
		role = "group",
		label = `{if accepted then "Accepted" else "Rejected"} {hunk.header}`,
		focusable = true,
		focus = control.ring,
		-- Deciding unmounts the buttons that had focus: it lands here.
		on_mount = function(el)
			if refocus.key == key then
				refocus.key = nil
				el:focus()
			end
		end,
		icons.svg(if accepted then "check" else "x", { size = "$horizon.diff.receipt_icon" }),
		control.rich {
			literal = true,
			shrink = 0,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			weight = "$horizon.weight.medium",
			ui.span { if accepted then "Accepted" else "Rejected", literal = true, strike = strike },
		},
		control.rich {
			literal = true,
			grow = 1,
			min_w = 0,
			truncate = true,
			font = MONO,
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			ui.span { hunk.header, literal = true, strike = strike },
		},
	}
end

type Context = {
	view: any,
	status: (file: number, hunk: Hunk) -> Status,
	decide: (file: number, hunk: Hunk, decision: Decision, from_button: boolean) -> (),
	refocus: { key: string? },
}

-- A pending hunk: its `@@` strip on hover_2, the rows, and Reject / Accept
-- at its top end, shown while the pointer is on it or focus is in it.
local Pending = ui.component(function(props: { hunk: Hunk, file: number, path: string, language: syntax.Language, ctx: Context }): Node
	local hunk, ctx = props.hunk, props.ctx
	local hovered = ui.use_state(false)
	local focused = ui.use_state(false)
	local function shows(): boolean
		return hovered:get() or focused:get()
	end
	local rows = M.numbered(hunk)
	local lines, tints = unified(rows, props.language)
	return ui.column {
		relative = true,
		w_full = true,
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
		-- (Focus events reach the hunk from the buttons and rows in it.)
		on_focus = function()
			focused:set(true)
		end,
		on_blur = function()
			focused:set(false)
		end,
		ui.row {
			h = "$horizon.diff.hunk",
			px = "$horizon.space.12",
			items = "center",
			bg = "$horizon.color.hover_2",
			control.text {
				hunk.header,
				literal = true,
				truncate = true,
				min_w = 0,
				grow = 1,
				font = MONO,
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				color = "$horizon.color.fg_muted",
			},
		},
		ui.switch(function(): string
			return ctx.view:get()
		end, {
			unified = function(): Node
				return ui.overlay {
					role = "group",
					label = `Changes in {props.path}, {hunk.header}`,
					focusable = true,
					focus = control.ring,
					py = "$horizon.space.4",
					ui.column { table.unpack(tints) },
					ui.scroll_x { ui.column { table.unpack(lines) } },
				}
			end,
			split = function(): Node
				return split(rows, props.language)
			end,
		}),
		ui.row {
			absolute = true,
			top = control.points("$horizon.space.2"),
			right = control.points("$horizon.space.8"),
			gap = "$horizon.space.4",
			opacity = function(): number
				return if shows() then 1 else 0
			end,
			HzButton {
				title = "Reject",
				label = "Reject hunk",
				size = "sm",
				icon = icons.svg("x", { size = "$horizon.diff.receipt_icon", tint = "$horizon.color.danger_fg" }),
				action = function()
					ctx.decide(props.file, hunk, "rejected", true)
				end,
			},
			HzButton {
				title = "Accept",
				label = "Accept hunk",
				size = "sm",
				icon = icons.svg("check", { size = "$horizon.diff.receipt_icon", tint = "$horizon.color.success_fg" }),
				action = function()
					ctx.decide(props.file, hunk, "accepted", true)
				end,
			},
		},
	}
end)

-- One hunk under its hairline (web `hz-hairline-t`, an inset shadow: under
-- what the hunk paints), pending or its receipt as its status says.
local function hunk_view(hunk: Hunk, file: number, path: string, language: syntax.Language, ctx: Context): Node
	local key = `{file}:{hunk.id}`
	return ui.column {
		relative = true,
		w_full = true,
		ui.div { absolute = true, left = 0, right = 0, top = 0, h = 1, bg = "$horizon.color.line", aria_hidden = true },
		ui.switch(function(): string
			return ctx.status(file, hunk)
		end, {
			pending = function(): Node
				return Pending { hunk = hunk, file = file, path = path, language = language, ctx = ctx }
			end,
			accepted = function(): Node
				return receipt(hunk, "accepted", ctx.refocus, key)
			end,
			rejected = function(): Node
				return receipt(hunk, "rejected", ctx.refocus, key)
			end,
		}),
	}
end

local function counts_text(added: number, removed: number, size: string, line: string): { Node }
	return {
		control.text {
			`+{added}`,
			literal = true,
			tabular = true,
			text_size = size,
			line_height = line,
			color = "$horizon.color.success_fg",
		},
		control.text {
			SIGN.remove .. tostring(removed),
			literal = true,
			tabular = true,
			text_size = size,
			line_height = line,
			color = "$horizon.color.danger_fg",
		},
	}
end

-- A file's card (web: surface, shadow-hz-1, card radius, clipped) holding a
-- disclosure (web `Collapsible`, open by default): a 36 header (chevron,
-- file icon, mono path, counts) over the hunks.
local FileCard = ui.component(function(props: { file: File, index: number, ctx: Context }): Node
	local file, ctx = props.file, props.ctx
	local open = ui.use_state(true)
	local hovered = ui.use_state(false)
	local kind = file.kind or HzFileIcon.kind_from_name(file.path)
	local language: syntax.Language = (file.language :: any) or LANGUAGE[kind] or "plain"
	local added, removed = M.counts(file)
	local header: { [any]: any } = {
		role = "button",
		label = `{file.path}, {added} added, {removed} removed`,
		expanded = open,
		focusable = true,
		focus = control.ring,
		h = "$horizon.diff.header",
		px = "$horizon.space.8",
		gap = "$horizon.space.8",
		items = "center",
		rounded = "$horizon.radius.control",
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
		weight = "$horizon.weight.medium",
		color = "$horizon.color.fg",
		bg = function(): string?
			return if hovered:get() then "$horizon.color.hover_2" else nil
		end,
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
		on_click = function()
			open:set(not open:peek())
		end,
		icons.svg("chevronRight", {
			tint = "$horizon.color.fg_subtle",
			-- hz-literal: the web's `rotate-90` when open.
			rotate = function(): number
				return if open:get() then 90 else 0
			end,
		}),
		ui.row {
			grow = 1,
			min_w = 0,
			gap = "$horizon.space.8",
			items = "center",
			HzFileIcon { kind = kind },
			control.text {
				file.path,
				literal = true,
				truncate = true,
				min_w = 0,
				font = MONO,
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
			},
		},
	}
	table.insert(
		header,
		ui.row {
			shrink = 0,
			gap = "$horizon.space.8",
			weight = "$horizon.weight.regular",
			table.unpack(counts_text(added, removed, "$horizon.text.sm.size", "$horizon.text.sm.line")),
		}
	)
	return ui.column(hzDepth("card", {
		overflow = "hidden",
		ui.row(header),
		ui.show(
			open,
			ui.each(file.hunks, function(hunk: Hunk): Node
				return hunk_view(hunk, props.index, file.path, language, ctx)
			end, {
				key = function(hunk: Hunk): string
					return hunk.id
				end,
			})
		),
	}))
end)

local OPTIONS = { { value = "unified", label = "Unified" }, { value = "split", label = "Split" } }
local VIEWS: { View } = { "unified", "split" }

local Review = ui.component(function(props: Props): Node
	local view = control.binding(props.view, props.default_view or "unified")
	local own = ui.use_state({} :: { [string]: Decision })
	local refocus: { key: string? } = {}
	local function files(): { File }
		return control.value(props.files) or {}
	end

	-- A hunk's state: its own `status` (as `files` holds it now), else the
	-- decision kept here, else pending.
	local function status(file: number, hunk: Hunk): Status
		local f = files()[file]
		for _, h in (if f then f.hunks else {}) :: { Hunk } do
			if h.id == hunk.id and h.status then
				return h.status
			end
		end
		return own:get()[`{file}:{hunk.id}`] or "pending"
	end

	local function pending(): { { file: number, hunk: Hunk } }
		local out = {}
		for fi, f in files() do
			for _, h in f.hunks do
				if status(fi, h) == "pending" then
					table.insert(out, { file = fi, hunk = h })
				end
			end
		end
		return out
	end

	local function decide(file: number, hunk: Hunk, decision: Decision, from_button: boolean)
		local key = `{file}:{hunk.id}`
		if from_button then
			refocus.key = key
		end
		if control.is_state(props.files) then
			props.files:set_key({ file, "hunks", { id = hunk.id }, "status" }, decision)
		else
			own:set_key(key, decision)
		end
		if props.on_hunk_decision then
			props.on_hunk_decision(file, hunk.id, decision)
		end
	end

	local function decide_all(decision: Decision, host: (() -> ())?)
		if host then
			host()
			return
		end
		for _, p in pending() do
			decide(p.file, p.hunk, decision, false)
		end
	end

	local ctx: Context = { view = view, status = status, decide = decide, refocus = refocus }

	-- The switch's 1-based selection over the `view` state.
	-- hz-literal: Split is the second option (an index).
	local selection = setmetatable({
		get = function(_): number
			return if view:get() == "split" then 2 else 1
		end,
		peek = function(_): number
			return if view:peek() == "split" then 2 else 1
		end,
		set = function(_, i: number)
			view:set(VIEWS[i])
		end,
	}, {})

	local function none_pending(): boolean
		return #pending() == 0
	end

	-- The files as given (their hunks' statuses are read as they change).
	local list: { File } = if control.is_state(props.files) then props.files:peek() else props.files or {}
	local added, removed = 0, 0
	for _, f in list do
		local a, r = M.counts(f)
		added += a
		removed += r
	end

	return ui.column {
		role = "group",
		label = "Diff review",
		min_w = 0,
		gap = "$horizon.space.12",
		font = "$horizon.font.sans",
		-- The summary (web `hz-tray rounded-hz-card py-2 pl-3.5 pr-2 gap-3`).
		ui.row(hzDepth("tray", {
			rounded = "$horizon.radius.card",
			py = "$horizon.space.8",
			pl = "$horizon.diff.summary_pl",
			pr = "$horizon.space.8",
			gap = "$horizon.space.12",
			items = "center",
			ui.row {
				grow = 1,
				min_w = 0,
				gap = "$horizon.space.8",
				items = "baseline",
				control.text {
					M.summary(#list),
					literal = true,
					text_size = "$horizon.text.base.size",
					line_height = "$horizon.text.base.line",
					color = "$horizon.color.fg",
				},
				table.unpack(counts_text(added, removed, "$horizon.text.base.size", "$horizon.text.base.line")),
			},
			HzSegmented { options = OPTIONS, selection = selection, size = "sm", label = "Diff view" },
			HzButton {
				title = "Reject all",
				size = "sm",
				disabled = none_pending,
				action = function()
					decide_all("rejected", props.on_reject_all)
				end,
			},
			HzButton {
				title = "Accept all",
				size = "sm",
				variant = "ai",
				icon = "check",
				disabled = none_pending,
				action = function()
					decide_all("accepted", props.on_accept_all)
				end,
			},
		})),
		ui.each(list, function(file: File, index: number): Node
			return FileCard { file = file, index = index, ctx = ctx }
		end, {
			gap = "$horizon.space.12",
			key = function(file: File): string
				return file.path
			end,
		}),
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return Review(props)
	end,
})
