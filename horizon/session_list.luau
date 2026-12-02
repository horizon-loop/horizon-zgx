-- HzSessionList: an agent's sessions (desktop `HzSessionList` and
-- `HzSessionListNavigation`, Components/AI/HzSessionList.swift; web:
-- horizon-ui `SessionList`, components/ai/SessionList.tsx). A header 36
-- tall ("Sessions", `text.base` medium, 10 in; a small secondary New
-- session button 4 from the end), then the rows 4 below: each 8 × 10
-- padded, the key corner, the selected one on `selected`. A row's first
-- line (10 apart): the status dot, the title (`text.base`; semibold when
-- unread), a warning dot while it waits for you, the update time (`text.xs`
-- subtle, tabular); its second line, 4 below and 18 in: the branch chip
-- (18 tall, mono `text.xs` muted on `hover_2`, the branch glyph) and the
-- line counts at the end (mono `text.xs`, +added success, −removed
-- danger). A raised highlight glides under the hovered row. Keyboard: one
-- focused row (it starts on the selection, else the first) moved by
-- Up/Down (no wrap), Home/End; Return or Space selects it; a click selects.
--
--   HzSessionList { sessions = list, selection = current, on_new = start }
--
-- `sessions` is a list (or a list state written in place): rows are a
-- keyed `ui.each` (`key = session.id`).

local control = require("@self/control")
local icons = require("@self/icons")
local roving = require("@self/roving")
local HzIconButton = require("@self/icon_button")
local HzStatusDot = require("@self/status_dot")

-- An agent's state (native `HzAgentState`, web `AgentState`).
export type AgentState = "idle" | "thinking" | "acting" | "waiting" | "error" | "done"

export type Session = {
	id: string,
	title: string,
	status: AgentState,
	-- When it last changed, already formatted ("now", "2m").
	updated: string,
	branch: string?,
	changes: { added: number, removed: number }?,
	unread: boolean?,
}

export type Props = {
	sessions: any,
	-- The selected id: a state the list reads and writes, or a plain value
	-- (the list keeps its own, starting there or at `default_selection`).
	selection: any?,
	default_selection: string?,
	on_new: (() -> ())?,
	-- Pins the hover highlight on a row (static mocks and screenshots).
	highlighted: any?,
	id: string?,
}

local RADIUS = "$horizon.radius.key"

-- The status dot of a session in each state (web `DOT`, native `sessionDot`).
local DOT = {
	idle = "idle",
	thinking = "ai",
	acting = "ai",
	waiting = "warning",
	error = "error",
	done = "success",
}

-- What a reader hears for each state (web `AGENT_STATE_TEXT`).
local SPOKEN = {
	idle = "Idle",
	thinking = "Thinking",
	acting = "Working",
	waiting = "Waiting for you",
	error = "Error",
	done = "Done",
}

local function xs(s: string, color: string, extra: { [string]: any }?): Node
	local p: { [any]: any } = {
		s,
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

-- The branch chip (web `h-4.5 rounded-hz-chip bg-hz-hover-2 px-1.5`).
local function branch(name: string): Node
	return ui.row {
		-- hz-literal: the web's chip is `h-4.5` (18), a literal there too.
		h = 18,
		min_w = 0,
		items = "center",
		gap = "$horizon.space.4",
		px = "$horizon.space.6",
		rounded = "$horizon.radius.chip",
		bg = "$horizon.color.hover_2",
		class = "hz-session-branch",
		-- hz-literal: the web's glyph is `size-3` (12), a literal there too.
		icons.svg("branch", { size = 12, tint = "$horizon.color.fg_muted", aria_hidden = true }),
		xs(name, "$horizon.color.fg_muted", { font = "$horizon.font.mono", truncate = true, min_w = 0 }),
	}
end

-- One session's two lines.
local function lines(s: Session): { Node }
	local first: { [any]: any } = {
		w_full = true,
		min_w = 0,
		items = "center",
		gap = "$horizon.space.10",
		ui.row { shrink = 0, aria_hidden = true, HzStatusDot { status = DOT[s.status] or "idle" } },
		control.text {
			s.title,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
			weight = if s.unread then "$horizon.weight.semibold" else "$horizon.weight.regular",
			color = "$horizon.color.fg",
			grow = 1,
			basis = 0,
			min_w = 0,
			truncate = true,
		},
	}
	if s.status == "waiting" then
		-- The waiting badge (web `size-2 rounded-full bg-hz-warning ring-2
		-- ring-hz-surface`). hz-literal: the web's 8-point dot and 2-point ring
		-- are literals too.
		table.insert(first, ui.div {
			w = 8,
			h = 8,
			shrink = 0,
			rounded = "$radius.full",
			bg = "$horizon.color.warning",
			outline = 2,
			outline_color = "$horizon.color.surface",
			aria_hidden = true,
			class = "hz-session-waiting",
		})
	end
	table.insert(first, xs(s.updated, "$horizon.color.fg_subtle", { tabular = true, shrink = 0 }))
	local out = { ui.row(first) }
	if s.branch or s.changes then
		local second: { [any]: any } = {
			grow = 1,
			min_w = 0,
			items = "center",
			gap = "$horizon.space.8",
		}
		if s.branch then
			table.insert(second, branch(s.branch))
		end
		table.insert(second, ui.div { grow = 1 })
		if s.changes then
			table.insert(second, ui.row {
				shrink = 0,
				gap = "$horizon.space.6",
				xs(`+{s.changes.added}`, "$horizon.color.success_fg", { font = "$horizon.font.mono", tabular = true }),
				xs(`−{s.changes.removed}`, "$horizon.color.danger_fg", { font = "$horizon.font.mono", tabular = true }),
			})
		end
		-- The web's `pl-[18px]`, under the title (dot 8 + gap 10), as a spacer:
		-- the free indent has no space token. hz-literal: a literal on the web too.
		table.insert(out, ui.row { w_full = true, min_w = 0, ui.div { w = 18, shrink = 0 }, ui.row(second) })
	end
	return out
end

return ui.component(function(props: Props): Node
	local sessions = if control.is_state(props.sessions) then props.sessions else ui.use_state(props.sessions or {})
	local selection = control.binding(props.selection, props.default_selection)
	local hovered = ui.use_state(nil :: string?)
	-- The row keyboard focus is on, once moved or clicked.
	local cursor = ui.use_state(nil :: string?)
	local focused = ui.use_state(false)
	local keyboard = ui.use_state(false)
	local glide = roving.glide()

	local function ids(): { string }
		local out = {}
		for _, s in sessions:get() do
			table.insert(out, s.id)
		end
		return out
	end
	local function tab_stop(): string?
		return roving.tab_stop(cursor:get(), selection:get(), ids())
	end

	local function row(s: Session): Node
		local id = s.id
		local function on(): boolean
			return selection:get() == id
		end
		local spoken = { s.title, SPOKEN[s.status] }
		if s.unread then
			table.insert(spoken, "Unread")
		end
		if s.branch then
			table.insert(spoken, s.branch)
		end
		table.insert(spoken, s.updated)
		local r: { [any]: any } = {
			role = "option",
			label = table.concat(spoken, ", "),
			selected = on,
			class = "hz-session-row",
			relative = true,
			w_full = true,
			min_w = 0,
			justify = "center",
			gap = "$horizon.space.4",
			px = "$horizon.space.10",
			py = "$horizon.space.8",
			rounded = RADIUS,
			on_hover = function(inside: boolean)
				if inside then
					hovered:set(id)
				end
			end,
			on_click = function()
				keyboard:set(false)
				cursor:set(id)
				selection:set(id)
			end,
			ui.show(function(): boolean
				return (control.value(props.highlighted) or hovered:get()) == id
			end, roving.highlight(glide, RADIUS)),
			roving.fill(on, "$horizon.color.selected", RADIUS),
			roving.ring(function(): boolean
				return focused:get() and keyboard:get() and tab_stop() == id
			end, RADIUS),
		}
		for _, line in lines(s) do
			table.insert(r, line)
		end
		return ui.column(r)
	end

	return ui.column {
		id = props.id,
		w_full = true,
		min_w = 0,
		gap = "$horizon.space.4",
		ui.row {
			-- hz-literal: the web header is `h-9` (36), a literal there too.
			h = 36,
			w_full = true,
			items = "center",
			justify = "between",
			pl = "$horizon.space.10",
			pr = "$horizon.space.4",
			control.text {
				"Sessions",
				role = "heading",
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.fg",
			},
			HzIconButton {
				icon = "plus",
				label = "New session",
				variant = "secondary",
				size = "sm",
				action = function()
					if props.on_new then
						props.on_new()
					end
				end,
			},
		},
		ui.column {
			role = "listbox",
			label = "Sessions",
			relative = true,
			w_full = true,
			min_w = 0,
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
			end,
			on_key = function(e): boolean
				if roving.modified(e) then
					return false
				end
				local key = roving.key(e.key)
				if key and key ~= "page_up" and key ~= "page_down" then
					local to = roving.target(key, tab_stop(), ids())
					if to == nil then
						return false
					end
					keyboard:set(true)
					cursor:set(to)
					return true
				end
				if e.key ~= "Enter" and e.key ~= " " then
					return false
				end
				local id = tab_stop()
				if id == nil then
					return false
				end
				keyboard:set(true)
				cursor:set(id)
				selection:set(id)
				return true
			end,
			ui.each(sessions, row, {
				key = function(s: Session): string
					return s.id
				end,
				w_full = true,
			}),
		},
	}
end)
