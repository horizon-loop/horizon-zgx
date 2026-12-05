-- HzProblemsList: the project's diagnostics as a tree (desktop
-- `HzProblemsList`, `HzProblem` and `HzProblemsListLogic`,
-- Shell/HzProblemsList.swift; web: horizon-ui `ProblemsList`,
-- components/shell/ProblemsList.tsx). A `size.row` summary strip ("2
-- errors · 1 warning", 12 in, sm muted, a `line` hairline under), then the
-- problems grouped under collapsible file rows (or, `group_by_file =
-- false`, a flat list naming each problem's file), padded 6 on `surface`.
--
-- File rows: 6 in, a 12 chevron in 16 that turns as the group opens, the
-- 14 file icon, the name base medium, its count. Problem rows: the
-- severity's icon 14 in its glyph colour, the message, then the file (flat
-- only, sm), source (xs) and line:column (sm, tabular) muted 8 apart, and a
-- `control_sm` slot whose lightbulb shows on hover and keyboard focus.
-- Rows `size.row` tall, chip corners, a raised highlight gliding under the
-- hovered row.
--
-- One Tab stop: Up, Down, Home, End move; Left and Right collapse, expand
-- and step between a file and its problems; Enter or Space opens a problem
-- (toggles a file); Right on a problem with a fix focuses its lightbulb
-- (Escape or Left comes back, Enter applies it).
--
--   HzProblemsList { problems = diagnostics, on_open = reveal, on_quick_fix = apply_fix }
--
-- The visible rows are a keyed `ui.each`: a file row is `f:<file>`, a
-- problem row `p:<id>`; opening or closing a group inserts or removes its
-- rows in place.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")
local roving = require("@self/roving")
local tone = require("@self/tone")
local HzCounter = require("@self/counter")
local HzFileIcon = require("@self/file_icon")
local HzIconButton = require("@self/icon_button")

export type Severity = "error" | "warning" | "info" | "hint"

-- A diagnostic (native `HzProblem`, web `Problem`).
export type Problem = {
	id: string,
	severity: Severity,
	message: string,
	file: string,
	line: number,
	column: number?,
	-- The tool that reported it (compiler, lint).
	source: string?,
	-- Label of an available fix: a lightbulb shows on hover and keyboard focus of the row.
	quick_fix: string?,
}

export type Props = {
	-- A list, or a state of one.
	problems: any,
	group_by_file: boolean?,
	on_open: ((problem: Problem) -> ())?,
	on_quick_fix: ((problem: Problem) -> ())?,
	id: string?,
}

-- A visible row (native `HzProblemsNode`): a file group's row or a problem's.
export type Node_ = {
	id: string,
	kind: "file" | "problem",
	file: string,
	problem: Problem?,
	-- File rows: whether the group is open, how many problems it holds.
	is_open: boolean?,
	count: number?,
	-- The last problem row of an open group (the group's 4 below it).
	group_end: boolean?,
}

-- What a key does (native `HzProblemsListLogic.Effect`): `focus` a row
-- (`node`), `set_open` a file (`file`, `open`), `open` a problem
-- (`problem`, its id), `focus_fix` (`on`: to the lightbulb, or back), or
-- `none`.
export type Effect = {
	kind: "focus" | "set_open" | "open" | "focus_fix" | "none",
	node: string?,
	file: string?,
	open: boolean?,
	problem: string?,
	on: boolean?,
}

export type Key = "up" | "down" | "home" | "end" | "left" | "right" | "enter" | "space" | "escape"

local RADIUS = "$horizon.radius.chip"

local SEVERITY: { [Severity]: { icon: icons.Name, tone: tone.DesktopTone, label: string } } = {
	error = { icon = "error", tone = "danger", label = "Error" },
	warning = { icon = "warning", tone = "warning", label = "Warning" },
	info = { icon = "info", tone = "info", label = "Info" },
	hint = { icon = "help", tone = "neutral", label = "Hint" },
}

local KEYS: { [string]: Key } = {
	ArrowUp = "up",
	ArrowDown = "down",
	Home = "home",
	End = "end",
	ArrowLeft = "left",
	ArrowRight = "right",
	Enter = "enter",
	[" "] = "space",
	Escape = "escape",
}

-- hz-literal: the web's glyph edges (`size-3.5` severity icons and file
-- icon, the chevron's `size={12}`), literals there too.
local ICON = 14
local CHEVRON = 12
-- hz-literal: the chevron's turn when open (web `rotate-90`), degrees.
local OPEN_TURN = 90

-- The keyboard and tree rules (native `HzProblemsListLogic`), pure
-- functions over the problems, whether they are grouped and the closed
-- files (a set).
local Logic = {}

local function file_id(file: string): string
	return `f:{file}`
end
local function problem_id(id: string): string
	return `p:{id}`
end

-- Files in first-seen order.
function Logic.files(problems: { Problem }): { string }
	local seen: { [string]: boolean } = {}
	local out: { string } = {}
	for _, p in problems do
		if not seen[p.file] then
			seen[p.file] = true
			table.insert(out, p.file)
		end
	end
	return out
end

-- The visible rows, in order.
function Logic.nodes(problems: { Problem }, group_by_file: boolean, closed: { [string]: boolean }): { Node_ }
	local out: { Node_ } = {}
	if not group_by_file then
		for _, p in problems do
			table.insert(out, { id = problem_id(p.id), kind = "problem", file = p.file, problem = p })
		end
		return out
	end
	for _, file in Logic.files(problems) do
		local group: { Problem } = {}
		for _, p in problems do
			if p.file == file then
				table.insert(group, p)
			end
		end
		local open = not closed[file]
		table.insert(out, { id = file_id(file), kind = "file", file = file, is_open = open, count = #group })
		if open then
			for i, p in group do
				table.insert(out, {
					id = problem_id(p.id),
					kind = "problem",
					file = file,
					problem = p,
					group_end = i == #group,
				})
			end
		end
	end
	return out
end

-- "1 error · 1 warning · 1 info", or "No problems".
function Logic.summary(problems: { Problem }): string
	if #problems == 0 then
		return "No problems"
	end
	local counts: { [string]: number } = {}
	for _, p in problems do
		counts[p.severity] = (counts[p.severity] or 0) + 1
	end
	local parts: { string } = {}
	local function add(severity: Severity, one: string, many: string)
		local n = counts[severity] or 0
		if n > 0 then
			table.insert(parts, `{n} {if n == 1 then one else many}`)
		end
	end
	add("error", "error", "errors")
	add("warning", "warning", "warnings")
	add("info", "info", "info")
	add("hint", "hint", "hints")
	return table.concat(parts, " · ")
end

local function find(problems: { Problem }, id: string): Problem?
	for _, p in problems do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- `key` on the row `node` (an id, `f:…` or `p:…`); `on_fix`: focus is on
-- that row's lightbulb.
function Logic.handle(
	key: Key,
	node: string,
	problems: { Problem },
	group_by_file: boolean,
	closed: { [string]: boolean },
	on_fix: boolean?
): Effect
	if on_fix then
		return if key == "escape" or key == "left" then { kind = "focus_fix", on = false } else { kind = "none" }
	end
	local rows = Logic.nodes(problems, group_by_file, closed)
	local index: number? = nil
	for i, r in rows do
		if r.id == node then
			index = i
		end
	end
	if index == nil then
		return if rows[1] then { kind = "focus", node = rows[1].id } else { kind = "none" }
	end
	local row = rows[index]
	local nxt = rows[index + 1]
	if key == "down" then
		return if nxt then { kind = "focus", node = nxt.id } else { kind = "none" }
	elseif key == "up" then
		return if index > 1 then { kind = "focus", node = rows[index - 1].id } else { kind = "none" }
	elseif key == "home" then
		return { kind = "focus", node = rows[1].id }
	elseif key == "end" then
		return { kind = "focus", node = rows[#rows].id }
	elseif key == "right" then
		if row.kind == "file" then
			if closed[row.file] then
				return { kind = "set_open", file = row.file, open = true }
			end
			return if nxt and nxt.kind == "problem" then { kind = "focus", node = nxt.id } else { kind = "none" }
		end
		local p = row.problem :: Problem
		return if p.quick_fix ~= nil then { kind = "focus_fix", on = true } else { kind = "none" }
	elseif key == "left" then
		if row.kind == "file" then
			return if closed[row.file] then { kind = "none" } else { kind = "set_open", file = row.file, open = false }
		end
		return if group_by_file then { kind = "focus", node = file_id(row.file) } else { kind = "none" }
	elseif key == "enter" or key == "space" then
		if row.kind == "file" then
			return { kind = "set_open", file = row.file, open = closed[row.file] == true }
		end
		return { kind = "open", problem = (row.problem :: Problem).id }
	end
	return { kind = "none" }
end

local function text(value: any, step: string, color: string, extra: { [string]: any }?): Node
	local p: { [any]: any } = {
		value,
		literal = true,
		font = "$horizon.font.sans",
		text_size = `$horizon.text.{step}.size`,
		line_height = `$horizon.text.{step}.line`,
		color = color,
	}
	for k, v in extra or {} do
		p[k] = v
	end
	return control.text(p)
end

-- A problem's place: line:column (the column 1 when not given).
local function place(p: Problem): string
	return `{p.line}:{p.column or 1}`
end

local HzProblemsList = ui.component(function(props: Props): Node
	local source = props.problems
	local group_by_file = props.group_by_file ~= false
	local function problems(): { Problem }
		return control.value(source) or {}
	end
	local closed = ui.use_state({} :: { [string]: boolean })
	-- The keyboard's row (nil: the first), whether focus is on its lightbulb.
	local current = ui.use_state(nil :: string?)
	local on_fix = ui.use_state(false)
	local hovered = ui.use_state(nil :: string?)
	local focused = ui.use_state(false)
	local keyboard = ui.use_state(false)
	local glide = roving.glide()

	local rows = ui.computed(function(): { Node_ }
		return Logic.nodes(problems(), group_by_file, closed:get())
	end)

	local function set_open(file: string, open: boolean)
		local set = table.clone(closed:peek())
		set[file] = if open then nil else true
		closed:set(set)
	end
	local function tab_row(): string?
		local cur = current:get()
		local visible = rows:get()
		for _, r in visible do
			if r.id == cur then
				return cur
			end
		end
		return if visible[1] then visible[1].id else nil
	end
	-- The row draws keyboard focus (native `isFocused`).
	local function is_focused(id: string): boolean
		return focused:get() and keyboard:get() and tab_row() == id
	end
	local function open_problem(p: Problem)
		if props.on_open then
			props.on_open(p)
		end
	end

	-- What every row shares: its box, the hover highlight under it and the
	-- focus ring around it (not while its lightbulb has focus).
	local function row_box(id: string, p: { [any]: any }): Node
		p.class = "hz-problems-row"
		p.relative = true
		p.w_full = true
		p.h = "$horizon.size.row"
		p.items = "center"
		p.rounded = RADIUS
		p.on_hover = function(inside: boolean)
			if inside then
				hovered:set(id)
			end
		end
		table.insert(
			p,
			1,
			ui.show(function(): boolean
				return hovered:get() == id
			end, roving.highlight(glide, RADIUS))
		)
		table.insert(
			p,
			roving.ring(function(): boolean
				return is_focused(id) and not on_fix:get()
			end, RADIUS)
		)
		return ui.row(p)
	end

	local function file_row(item: Node_, live: any): Node
		local id = item.id
		local function r(): Node_
			return live:get()
		end
		-- The chevron's turn: eased on a toggle (horizon.duration.1, the web's
		-- `hz-transition`), at once as the row is built or under reduced motion.
		local turn = ui.use_state(if item.is_open then OPEN_TURN else 0)
		ui.effect(function()
			local target = if r().is_open then OPEN_TURN else 0
			if turn:peek() == target then
				return
			end
			local motion = control.motion("horizon.duration.1", "horizon.ease.out")
			if not motion then
				turn:set(target)
				return
			end
			local moving = anime.animate(turn, { value = target, duration = motion.duration, ease = motion.ease })
			ui.on_cleanup(function()
				moving:cancel()
			end)
		end)
		return row_box(id, {
			role = "treeitem",
			label = function(): string
				return r().file
			end,
			expanded = function(): boolean
				return r().is_open == true
			end,
			pl = "$horizon.space.6",
			pr = "$horizon.space.8",
			gap = "$horizon.space.6",
			on_click = function()
				keyboard:set(false)
				on_fix:set(false)
				current:set(id)
				set_open(r().file, not r().is_open)
			end,
			ui.row {
				w = "$horizon.space.16",
				h = "$horizon.space.16",
				shrink = 0,
				items = "center",
				justify = "center",
				aria_hidden = true,
				icons.svg("chevronRight", {
					size = CHEVRON,
					tint = "$horizon.color.fg_subtle",
					rotate = function(): number
						return turn:get()
					end,
				}),
			},
			ui.presence(function(): string
				return HzFileIcon.kind_from_name(r().file)
			end, function(kind: string): Node
				return HzFileIcon { kind = kind, size = ICON }
			end, { shrink = 0 }),
			text(function(): string
				return r().file
			end, "base", "$horizon.color.fg", {
				weight = "$horizon.weight.medium",
				truncate = true,
				grow = 1,
				min_w = 0,
			}),
			ui.presence(function(): number
				return r().count or 0
			end, function(count: number): Node
				return HzCounter.render({ count = count }, { hidden = true })
			end, { shrink = 0 }),
		})
	end

	local function problem_row(item: Node_, live: any): Node
		local id = item.id
		local function r(): Node_
			return live:get()
		end
		local function shows_fix(): boolean
			return hovered:get() == id or is_focused(id)
		end
		-- The row's content, built again when the problem changes.
		local function content(p: Problem): Node
			local severity = SEVERITY[p.severity] or SEVERITY.hint
			local meta: { [any]: any } = {
				shrink = 0,
				items = "center",
				gap = "$horizon.space.8",
				pl = "$horizon.space.8",
			}
			if not group_by_file then
				table.insert(meta, text(p.file, "sm", "$horizon.color.fg_muted"))
			end
			if p.source then
				table.insert(meta, text(p.source, "xs", "$horizon.color.fg_muted"))
			end
			table.insert(meta, text(place(p), "sm", "$horizon.color.fg_muted", { tabular = true }))
			local slot: { [any]: any } = {
				w = "$horizon.size.control_sm",
				shrink = 0,
				items = "center",
				justify = "center",
			}
			if p.quick_fix then
				-- Shown on hover and keyboard focus; with focus on it (Right) it
				-- draws the ring the row gives up.
				table.insert(
					slot,
					ui.show(
						shows_fix,
						ui.row {
							rounded = "$horizon.radius.control",
							outline = function(): number
								return if on_fix:get() and is_focused(id) then control.points(control.ring.outline) else 0
							end,
							outline_offset = control.ring.outline_offset,
							outline_color = control.ring.outline_color,
							HzIconButton {
								icon = "lightbulb",
								label = `Quick fix: {p.quick_fix}`,
								size = "sm",
								action = function()
									if props.on_quick_fix then
										props.on_quick_fix(p)
									end
								end,
							},
						}
					)
				)
			end
			return ui.row {
				w_full = true,
				h_full = true,
				items = "center",
				gap = "$horizon.space.8",
				description = `{p.file} {p.source or ""} {place(p)}`,
				icons.svg(severity.icon, { size = ICON, tint = tone.desktop(severity.tone).glyph, aria_hidden = true }),
				text(p.message, "base", "$horizon.color.fg", { truncate = true, grow = 1, min_w = 0 }),
				ui.row(meta),
				ui.row(slot),
			}
		end
		local function signature(p: Problem): string
			return table.concat({
				p.severity,
				p.message,
				p.file,
				place(p),
				p.source or "",
				p.quick_fix or "",
			}, "\0")
		end
		return ui.column {
			w_full = true,
			row_box(id, {
				role = "treeitem",
				label = function(): string
					local p = r().problem :: Problem
					local severity = SEVERITY[p.severity] or SEVERITY.hint
					return `{severity.label}: {p.message}`
				end,
				pl = if group_by_file then "$horizon.space.24" else "$horizon.space.12",
				on_click = function()
					keyboard:set(false)
					on_fix:set(false)
					current:set(id)
					open_problem(r().problem :: Problem)
				end,
				ui.presence(function(): string
					return signature(r().problem :: Problem)
				end, function(): Node
					return content(r().problem :: Problem)
				end, { grow = 1, min_w = 0, h_full = true }),
			}),
			ui.show(function(): boolean
				return r().group_end == true
			end, ui.div { h = "$horizon.space.4", w_full = true }),
		}
	end

	local function row(item: Node_, _: number, live: any): Node
		if item.kind == "file" then
			return file_row(item, live)
		end
		return problem_row(item, live)
	end

	local function on_key(e: KeyEvent): boolean
		if roving.modified(e) then
			return false
		end
		local key = KEYS[e.key]
		if key == nil then
			return false
		end
		local visible = rows:peek()
		local cur = current:peek()
		local at: Node_? = nil
		for _, r in visible do
			if r.id == cur then
				at = r
			end
		end
		at = at or visible[1]
		if at == nil then
			return false
		end
		local node = at.id
		if key == "enter" and on_fix:peek() and at.problem then
			if props.on_quick_fix then
				props.on_quick_fix(at.problem)
			end
			return true
		end
		keyboard:set(true)
		local list = problems()
		local effect = Logic.handle(key, node, list, group_by_file, closed:peek(), on_fix:peek())
		if effect.kind == "focus" then
			current:set(effect.node)
			on_fix:set(false)
		elseif effect.kind == "set_open" then
			set_open(effect.file :: string, effect.open == true)
			current:set(node)
		elseif effect.kind == "open" then
			local p = find(list, effect.problem :: string)
			if p then
				open_problem(p)
			end
		elseif effect.kind == "focus_fix" then
			on_fix:set(effect.on == true)
		else
			return key ~= "escape"
		end
		return true
	end

	return ui.column {
		id = props.id,
		w_full = true,
		h_full = true,
		min_h = 0,
		-- Flush in its pane: nothing of its own under window glass.
		bg = hzDepth.pane_clear("$horizon.color.surface"),
		ui.row {
			class = "hz-problems-summary",
			relative = true,
			w_full = true,
			h = "$horizon.size.row",
			shrink = 0,
			px = "$horizon.space.12",
			items = "center",
			text(function(): string
				return Logic.summary(problems())
			end, "sm", "$horizon.color.fg_muted", { truncate = true }),
			-- The hairline under it (web `hz-hairline-b`, an inset line that
			-- takes no room).
			ui.div {
				absolute = true,
				left = 0,
				right = 0,
				bottom = 0,
				h = 1,
				bg = "$horizon.color.line",
				aria_hidden = true,
			},
		},
		ui.show(
			function(): boolean
				return #problems() > 0
			end,
			ui.scroll {
				grow = 1,
				min_h = 0,
				w_full = true,
				ui.column {
					role = "tree",
					label = "Issues",
					class = "hz-problems-tree",
					relative = true,
					w_full = true,
					p = "$horizon.space.6",
					focusable = true,
					on_hover = function(inside: boolean)
						if not inside then
							hovered:set(nil)
						end
					end,
					on_focus = function()
						focused:set(true)
						keyboard:set(true)
					end,
					on_blur = function()
						focused:set(false)
						keyboard:set(false)
						on_fix:set(false)
					end,
					on_key = on_key,
					ui.each(rows, row, {
						key = function(r: Node_): string
							return r.id
						end,
						w_full = true,
					}),
				},
			}
		),
	}
end)

return setmetatable({ Logic = Logic }, {
	__call = function(_, props: Props): Node
		return HzProblemsList(props)
	end,
})
