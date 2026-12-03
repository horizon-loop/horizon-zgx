-- HzSelectionToolbar: the floating actions over a text selection (web:
-- horizon-ui `SelectionToolbar`, components/ai/SelectionToolbar.tsx; desktop
-- HzSelectionToolbar).
--
--   HzSelectionToolbar { text = "rates.lookup(currency)", actions = HzSelectionToolbar.defaults,
--       on_action = function(id, text) … end }
--
-- A raised pill tray (`hz-tray`, `horizon.selection_toolbar.h` 48 tall, 16
-- in at the start and 6 at the end, 6 apart): a "Describe edits" prompt
-- (a 32-tall pill, a 14 pen in fg_subtle and text.sm fg_muted, fg on hover)
-- and the `actions` as small ghost buttons, an AI action leading with the
-- sparkle in `ai_2`, a shortcut trailing as keycaps (leading modifier glyphs
-- each a key of their own). Above it (`anchor = "above"`, the default) or
-- below, centred 8 apart, the selected text: mono text.base on `selected`,
-- radius chip, 4 in. `on_action(id, text)` hears a press, `"describe"` for
-- the prompt. `open` (a boolean or a state; default true) shows the tray.
-- One Tab stop: Left and Right (Home, End) move between its items; a
-- `toolbar` named "Selection actions". It appears without the web's pop-in
-- (nothing animates on mount).

local HzButton = require("@self/button")
local HzKbd = require("@self/kbd")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Action = { id: string, label: string, icon: (icons.Name | Node)?, shortcut: string?, ai: boolean? }
export type Props = {
	text: string?,
	actions: { Action }?,
	on_action: ((id: string, text: string) -> ())?,
	open: any?,
	anchor: ("above" | "below")?,
}

local DESCRIBE = "describe"

-- The web's demo actions (SelectionToolbar.tsx DEFAULT_ACTIONS).
local DEFAULTS: { Action } = {
	{ id = "ask", label = "Ask", ai = true },
	{ id = "explain", label = "Explain", ai = true },
	{ id = "refactor", label = "Refactor", ai = true },
	{ id = "add-to-chat", label = "Add to chat" },
	{ id = "copy", label = "Copy" },
}

local MODIFIERS = { ["⌘"] = true, ["⇧"] = true, ["⌥"] = true, ["⌃"] = true }

-- "⌘⇧D" → { "⌘", "⇧", "D" }; "⌘Tab" → { "⌘", "Tab" } (web `keysOf`).
local function keys_of(shortcut: string): { string }
	local chars: { string } = {}
	for _, code in utf8.codes(shortcut) do
		table.insert(chars, utf8.char(code))
	end
	local n = 0
	while n < #chars - 1 and MODIFIERS[chars[n + 1]] do
		n += 1
	end
	local keys = table.move(chars, 1, n, 1, {})
	table.insert(keys, table.concat(chars, "", n + 1))
	return keys
end

-- hz-literal: the button's glyph at sm (web Button SIZE `[&_svg]:size-3.5`)
-- and the prompt's pen (`size-3.5`), literals there too.
local GLYPH = 14

local function describe(text: string, on_action: ((string, string) -> ())?): Node
	return ui.row {
		role = "button",
		label = "Describe edits",
		focusable = true,
		cursor = "pointer",
		h = "$horizon.selection_toolbar.item",
		shrink = 0,
		pr = "$horizon.space.8",
		gap = "$horizon.space.8",
		items = "center",
		rounded = "$radius.full",
		color = "$horizon.color.fg_muted",
		hover = { color = "$horizon.color.fg" },
		focus = control.ring,
		on_click = function()
			if on_action then
				on_action(DESCRIBE, text)
			end
		end,
		on_key = function(e): boolean
			if (e.key == "Enter" or e.key == " ") and on_action then
				on_action(DESCRIBE, text)
				return true
			end
			return false
		end,
		icons.svg("penLine", { size = GLYPH, tint = "$horizon.color.fg_subtle", aria_hidden = true }),
		control.text {
			"Describe edits",
			literal = true,
			wrap = false,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
		},
	}
end

local function toolbar(props: Props, text: string): Node
	local tray: { [any]: any } = hzDepth("tray", {
		role = "toolbar",
		label = "Selection actions",
		focus_group = "horizontal",
		h = "$horizon.selection_toolbar.h",
		shrink = 0,
		pl = "$horizon.space.16",
		pr = "$horizon.space.6",
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$radius.full",
		describe(text, props.on_action),
	})
	for _, a in props.actions or {} do
		local icon: any = if a.ai
			then icons.svg("spark", { size = GLYPH, tint = "$horizon.color.ai_2", aria_hidden = true })
			else a.icon
		table.insert(
			tray,
			HzButton {
				title = a.label,
				variant = "ghost",
				size = "sm",
				icon = icon,
				trailing = if a.shortcut then HzKbd { keys = keys_of(a.shortcut) } else nil,
				action = function()
					if props.on_action then
						props.on_action(a.id, text)
					end
				end,
			}
		)
	end
	return ui.row(tray)
end

local HzSelectionToolbar = ui.component(function(props: Props): Node
	local text = props.text or ""
	local below = props.anchor == "below"
	assert(
		props.anchor == nil or below or props.anchor == "above",
		`HzSelectionToolbar: anchor is "above" or "below", not "{props.anchor}"`
	)
	local sample = control.text {
		text,
		literal = true,
		wrap = false,
		px = "$horizon.space.4",
		rounded = "$horizon.radius.chip",
		bg = "$horizon.color.selected",
		color = "$horizon.color.fg",
		font = "$horizon.font.mono",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
	}
	-- The tray with its 8 apart from the text on the text's side, so a
	-- closed tray leaves no gap.
	local function shown(): Node
		return ui.column {
			items = "center",
			mt = if below then "$horizon.space.8" else nil,
			mb = if below then nil else "$horizon.space.8",
			toolbar(props, text),
		}
	end
	local open = props.open
	local bar: Node? = if control.is_state(open) or type(open) == "function"
		then ui.presence(function(): string?
			local on = if type(open) == "function" then open() else open:get()
			return if on then "open" else nil
		end, shown)
		elseif open == false then nil
		else shown()
	local column: { [any]: any } = { items = "center", self = "start" }
	table.insert(column, if below then sample else bar)
	table.insert(column, if below then bar else sample)
	return ui.column(column)
end)

return setmetatable({ defaults = DEFAULTS, keys_of = keys_of }, {
	__call = function(_, props: Props): Node
		return HzSelectionToolbar(props)
	end,
})
