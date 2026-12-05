-- HzTerminal: a terminal pane, output only (web: horizon-ui `Terminal`,
-- components/shell/Terminal.tsx, without its input line, session tabs and
-- ANSI parsing; desktop `HzTerminal`, HorizonDesktop Shell/HzTerminal.swift
-- with `HzTerminalLine`). JetBrains Mono sm on 20-point lines on the inset
-- colour, 12 from the sides and 8 from the top and bottom; each line in its
-- tone. Prompt lines start with the prompt glyph (muted) and the working
-- directory (accent), 8 apart. Long lines wrap, spaces kept (pre-wrap).
--
--   HzTerminal { cwd = "~/kotlin-service", lines = {
--       { text = "./build test", is_prompt = true },
--       { text = "✓ rounds half up", tone = "success" },
--   } }
--
-- `lines` is a list or a state of one; a state's rows are keyed by each
-- line's `id` where it has one, else by position, so output appended to it
-- builds only the new rows. `follow = true` keeps the newest output in
-- view while the reader is at the bottom (zgx's scroll `follow`; the web's
-- pane doesn't follow). It's a styled view, as the native's is: zgx's
-- `ui.terminal` drives a live shell session, a host power (docs/Gaps.md).

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Tone = "default" | "muted" | "success" | "warning" | "danger" | "info" | "accent"
export type Line = {
	text: string,
	tone: Tone?,
	is_prompt: boolean?,
	-- A zgx extension: the row's key when `lines` is a state.
	id: (string | number)?,
}
export type Props = {
	lines: any,
	prompt: string?,
	cwd: string?,
	follow: boolean?,
}

local TONE = {
	default = "$horizon.color.fg",
	muted = "$horizon.color.fg_muted",
	success = "$horizon.color.success_fg",
	warning = "$horizon.color.warning_fg",
	danger = "$horizon.color.danger_fg",
	info = "$horizon.color.info_fg",
	accent = "$horizon.color.accent_fg",
}

type Entry = { key: string | number, line: Line }

return ui.component(function(props: Props): Node
	local prompt = props.prompt or "❯"
	local cwd = props.cwd

	-- Rows as entries; an unchanged line at the same place keeps its entry,
	-- so `each` keeps its row.
	local kept: { [any]: Entry } = setmetatable({}, { __mode = "k" }) :: any
	local function entries(list: { Line }): { Entry }
		local out: { Entry } = {}
		for i, line in list do
			local e = kept[line]
			if not e or (line.id == nil and e.key ~= i) then
				e = { key = line.id or i, line = line }
				kept[line] = e
			end
			out[i] = e
		end
		return out
	end
	local rows: any = if control.is_state(props.lines)
		then ui.computed(function()
			return entries(props.lines:get())
		end)
		else entries(props.lines or {})

	local function text(s: string, color: string?): Node
		return control.text {
			s,
			literal = true,
			shrink = 0,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.shell.terminal.line",
			color = color,
		}
	end

	local function row(e: Entry): Node
		local line = e.line
		local out: { [any]: any } = {
			min_h = "$horizon.shell.terminal.min_h",
			gap = "$horizon.space.8",
			items = "start",
			color = TONE[line.tone or "default"],
		}
		if line.is_prompt then
			table.insert(out, text(prompt, "$horizon.color.fg_muted"))
			if cwd then
				table.insert(out, text(cwd, "$horizon.color.accent_fg"))
			end
		end
		-- An empty line is its 16-point minimum (web `min-h-4`).
		if line.text ~= "" then
			table.insert(out, control.text {
				line.text,
				literal = true,
				wrap = true,
				min_w = 0,
				font = "$horizon.font.mono",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.shell.terminal.line",
			})
		end
		return ui.row(out)
	end

	return ui.scroll {
		role = "group",
		label = "Terminal output",
		follow = props.follow == true,
		grow = 1,
		min_h = 0,
		px = "$horizon.space.12",
		py = "$horizon.space.8",
		-- Flush in its pane: nothing of its own under window glass.
		bg = hzDepth.pane_clear("$horizon.color.inset"),
		color = "$horizon.color.fg",
		font = "$horizon.font.mono",
		text_size = "$horizon.text.sm.size",
		ui.each(rows, row, {
			key = function(e: Entry): string | number
				return e.key
			end,
		}),
	}
end)
