-- HzInlineSuggestion: a code excerpt with a ghosted AI suggestion (web:
-- horizon-ui `InlineSuggestion`, components/ai/InlineSuggestion.tsx; no
-- desktop or native counterpart).
--
--   HzInlineSuggestion {
--   	before = "fun post(invoice: Invoice): Receipt {",
--   	suggestion = "    return Receipt(invoice.id)\n}",
--   	language = "kotlin",
--   	on_accept = accept, on_next = next_alternative, index = 1, total = 3,
--   }
--
-- `before` (the code above the cursor) and `suggestion` (the suggested
-- lines) are code strings (values, states or functions), `before` coloured
-- by `language` (syntax.luau). On a surface card (radius card, elevation 1,
-- 10 above and below) in mono `text.base` on `horizon.suggestion.line`
-- lines, numbered in a 40 gutter (`text.xs` fg_subtle, tabular): the
-- suggestion italic fg_subtle with a 2-point AI bar at its left, the card in
-- the AI ring, and a tray of key hints (Tab accept, Esc dismiss, ⌥↓ next
-- (`index`/`total`) when there are more) over its bottom edge, 12 from the
-- end. While pending the group (focusable, role group "Inline suggestion")
-- owns Tab (accept: the lines turn to code, `on_accept`), Escape (dismiss:
-- they go, `on_reject`) and Option+Down (`on_next`, with more than one); then
-- it owns nothing. A new `suggestion` is pending again.

local HzKbd = require("@self/kbd")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local syntax = require("@self/syntax")

export type Props = {
	before: any?,
	suggestion: any?,
	language: string?,
	on_accept: (() -> ())?,
	on_reject: (() -> ())?,
	on_next: (() -> ())?,
	index: any?,
	total: any?,
	id: string?,
}

type State = "pending" | "accepted" | "dismissed"
type Row = { key: string, tokens: { syntax.Token }, ghost: boolean, number: number }

local CODE = {
	font = "$horizon.font.mono",
	text_size = "$horizon.text.base.size",
	line_height = "$horizon.suggestion.line",
}

local function lines(code: string, language: string): { syntax.Line }
	if code == "" then
		return {}
	end
	return syntax.highlight(code, language)
end

-- A row's code (web `whitespace-pre pr-4`): coloured, or ghosted plain.
local function code_text(row: Row): Node
	local props: { [any]: any } = {
		literal = true,
		font = CODE.font,
		text_size = CODE.text_size,
		line_height = CODE.line_height,
		italic = row.ghost or nil,
		color = if row.ghost then "$horizon.color.fg_subtle" else "$horizon.color.fg",
		pr = "$horizon.space.16",
		shrink = 0,
	}
	if #row.tokens == 0 then
		table.insert(props, ui.span { " ", literal = true })
	end
	for _, t in row.tokens do
		table.insert(props, ui.span {
			t.text,
			literal = true,
			color = if row.ghost then nil else syntax.COLOR[t.kind or "plain"],
		})
	end
	return control.rich(props)
end

local function line(row: Row): Node
	local cells: { [any]: any } = {
		relative = true,
		h = "$horizon.suggestion.line",
		items = "start",
	}
	if row.ghost then
		-- The ghost's AI bar (web `w-0.5 bg-hz-ai`, the AI gradient).
		local bar: { [any]: any } = hzDepth.ai_fill()
		bar.absolute = true
		bar.left = 0
		bar.top = 0
		bar.bottom = 0
		bar.w = "$horizon.suggestion.bar"
		bar.aria_hidden = true
		table.insert(cells, ui.div(bar))
	end
	-- The number (web `w-10 pr-3 text-right text-hz-xs`, its own 14 line at
	-- the top of the row; italic on a ghost line, as the line is).
	table.insert(cells, ui.row {
		aria_hidden = true,
		w = "$horizon.suggestion.gutter",
		pr = "$horizon.space.12",
		shrink = 0,
		justify = "end",
		control.text {
			tostring(row.number),
			literal = true,
			font = CODE.font,
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			italic = row.ghost or nil,
			tabular = true,
			color = "$horizon.color.fg_subtle",
		},
	})
	table.insert(cells, code_text(row))
	return ui.row(cells)
end

-- One key hint (web `flex items-center gap-1`): keycaps, then what they do.
local function hint(keys: { string }, text: any): Node
	return ui.row {
		items = "center",
		gap = "$horizon.space.4",
		HzKbd { keys = keys },
		control.text {
			text,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			color = "$horizon.color.fg_muted",
		},
	}
end

return ui.component(function(props: Props): Node
	local language = props.language or "plain"
	local state = ui.use_state("pending" :: State)
	local seen = { value = control.value(props.suggestion) }
	-- A new suggestion (the host moved to the next alternative) is pending again.
	ui.effect(function()
		local now = control.value(props.suggestion)
		if now ~= seen.value then
			seen.value = now
			state:set("pending")
		end
	end)
	local function pending(): boolean
		return state:get() == "pending"
	end
	local function total(): number
		return control.value(props.total) or 1
	end

	local rows = ui.computed(function(): { Row }
		local out: { Row } = {}
		for _, l in lines(control.value(props.before) or "", language) do
			table.insert(out, { key = `b{#out + 1}`, tokens = l.tokens, ghost = false, number = #out + 1 })
		end
		local s = state:get()
		if s ~= "dismissed" then
			local ghost = s == "pending"
			for _, l in lines(control.value(props.suggestion) or "", language) do
				-- (Ghosted lines are plain text: web `SYNTAX_CLASS` only off the ghost.)
				table.insert(out, { key = `s{#out + 1}{if ghost then "g" else ""}`, tokens = l.tokens, ghost = ghost, number = #out + 1 })
			end
		end
		return out
	end)

	local code = ui.column {
		rounded = "$horizon.radius.card",
		bg = "$horizon.color.surface",
		shadow = "$horizon.shadow.elevation1",
		inset_shadow = "$horizon.inset.elevation1",
		py = "$horizon.space.10",
		overflow = "hidden",
		-- The AI ring while pending (web `hz-ai-ring`: Gaps.md).
		border = 1,
		border_over = true,
		border_color = function(): string
			return if pending() then "$horizon.depth.ai_ring" else "$horizon.depth.clear"
		end,
		ui.scroll_x {
			w_full = true,
			ui.column {
				min_w = "100%",
				ui.each(rows, function(row: Row): Node
					return line(row)
				end, {
					key = function(row: Row): string
						return row.key
					end,
				}),
			},
		},
	}

	-- The key hints (web `hz-tray absolute bottom-0 right-3 h-6 rounded-full
	-- px-2.5 gap-2`), shown at once: nothing pops in.
	local hints = ui.row {
		absolute = true,
		left = 0,
		right = 0,
		bottom = 0,
		justify = "end",
		pr = "$horizon.space.12",
		aria_hidden = true,
		pointer_events = "none",
		ui.row(hzDepth("tray", {
			h = "$horizon.suggestion.hints",
			px = "$horizon.space.10",
			gap = "$horizon.space.8",
			items = "center",
			rounded = "$radius.full",
			hint({ "Tab" }, "accept"),
			hint({ "Esc" }, "dismiss"),
			ui.show(function(): boolean
				return total() > 1
			end, function(): Node
				return hint({ "⌥", "↓" }, function(): string
					return `next ({control.value(props.index) or 1}/{total()})`
				end)
			end),
		})),
	}

	return ui.column {
		id = props.id,
		role = "group",
		label = "Inline suggestion",
		w_full = true,
		focusable = true,
		focus = control.ring,
		relative = true,
		rounded = "$horizon.radius.card",
		pb = "$horizon.space.12",
		on_key = function(e: KeyEvent): boolean
			if state:peek() ~= "pending" then
				return false
			end
			local plain = not (e.shift or e.alt or e.ctrl or e.meta)
			if e.key == "Tab" and plain then
				state:set("accepted")
				if props.on_accept then
					props.on_accept()
				end
				return true
			elseif e.key == "Escape" then
				state:set("dismissed")
				if props.on_reject then
					props.on_reject()
				end
				return true
			elseif e.key == "ArrowDown" and e.alt and not (e.shift or e.ctrl or e.meta) and total() > 1 then
				if props.on_next then
					props.on_next()
				end
				return true
			end
			return false
		end,
		-- What a decision did, for assistive technology (web's sr-only status).
		ui.div {
			role = "status",
			absolute = true,
			w = 0,
			h = 0,
			overflow = "hidden",
			label = function(): string
				local s = state:get()
				return if s == "accepted"
					then "Suggestion accepted"
					elseif s == "dismissed" then "Suggestion dismissed"
					else ""
			end,
		},
		code,
		ui.show(pending, hints),
	}
end)
