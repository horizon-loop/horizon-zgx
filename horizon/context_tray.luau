-- HzContextTray: the things an agent can see, as cards (web: horizon-ui
-- `ContextTray`, components/ai/ContextTray.tsx; desktop HzContextTray).
--
--   HzContextTray { items = context, on_remove = drop, on_pin_change = pin }
--   HzContextTray { items = context, layout = "grid" }
--
-- `items` (a list, or a state of one: a keyed `ui.each`, key `id`) are
-- `{ id, kind, label, detail?, tokens?, file_kind?, pinned? }`, `kind` one
-- of `file selection symbol url doc terminal image`. The host owns the
-- list: removing and pinning are callbacks, `on_remove(id)` and
-- `on_pin_change(id, pinned)`. Each card is `horizon.context_tray.card`
-- (200) wide on the surface (radius card, elevation 1, 10 in, rows 4
-- apart): the kind's glyph (a file's HzFileIcon, else a 16 icon in
-- fg_muted) and the label (text.base medium, one line), then the detail
-- (text.sm fg_muted) and the token count (mono text.xs fg_subtle, tabular,
-- `1.2k`). Hovered, a card lifts a point to elevation 2. Pin and Remove,
-- 20-point square buttons (radius chip, 14 glyphs, fg_muted; `hover`
-- fill and fg on hover) at the top right, show while the card is hovered
-- or focus is inside it; a pinned card's pin always shows, sunk (`inset`,
-- fg, the pin filled, `pressed` said), and the label leaves them room.
-- `layout`: `row` (the default; one line that scrolls sideways, 8 apart, 4
-- in) or `grid` (as many 200-wide columns as fit). Cards appear without the
-- web's staggered pop-in (nothing animates on mount).

local HzFileIcon = require("@self/file_icon")
local context_meter = require("@self/context_meter")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Kind = "file" | "selection" | "symbol" | "url" | "doc" | "terminal" | "image"
export type Item = {
	id: string,
	kind: Kind,
	label: string,
	detail: string?,
	tokens: number?,
	file_kind: HzFileIcon.Kind?,
	pinned: boolean?,
}
export type Props = {
	items: any,
	on_remove: ((id: string) -> ())?,
	on_pin_change: ((id: string, pinned: boolean) -> ())?,
	layout: ("row" | "grid")?,
}

-- The web's KIND_ICON (Icons.TextCursor, Hash, Globe, FileText, Terminal
-- (Lucide square-terminal), Image).
local KIND_ICON: { [string]: icons.Name } = {
	selection = "textCursor",
	symbol = "hash",
	url = "globe",
	doc = "fileText",
	terminal = "squareTerminal",
	image = "image",
}

-- The pin glyph filled (web `fill-current` on a pinned card's pin).
local PIN_FILLED = (string.gsub(icons.code.pin, 'fill="none"', 'fill="currentColor"', 1))

local function kind_icon(item: Item): Node
	if item.kind == "file" then
		return HzFileIcon { kind = item.file_kind or HzFileIcon.kind_from_name(item.label) }
	end
	local name = KIND_ICON[item.kind]
	assert(name, `HzContextTray: kind is file, selection, symbol, url, doc, terminal or image, not "{item.kind}"`)
	return ui.row {
		aria_hidden = true,
		shrink = 0,
		icons.svg(name, { tint = "$horizon.color.fg_muted" }),
	}
end

type Callbacks = { on_remove: ((string) -> ())?, on_pin_change: ((string, boolean) -> ())? }

local Card = ui.component(function(props: { item: Item, callbacks: Callbacks }): Node
	local item = props.item
	local pinned = item.pinned == true
	local hovered = ui.use_state(false)
	local focused = ui.use_state(0)
	local function revealed(): boolean
		return hovered:get() or focused:get() > 0
	end
	local function action(p: { [any]: any }): Node
		local on = p.on == true
		p.on = nil
		p.role = "button"
		p.focusable = true
		p.cursor = "pointer"
		p.w = "$horizon.context_tray.action"
		p.h = "$horizon.context_tray.action"
		p.items = "center"
		p.justify = "center"
		p.rounded = "$horizon.radius.chip"
		p.bg = if on then "$horizon.color.inset" else nil
		p.color = if on then "$horizon.color.fg" else "$horizon.color.fg_muted"
		p.hover = { bg = "$horizon.color.hover", color = "$horizon.color.fg" }
		p.focus = control.ring
		p.opacity = if on
			then nil
			else function(): number
				return if revealed() then 1 else 0
			end
		p.on_focus = function()
			focused:set(focused:peek() + 1)
		end
		p.on_blur = function()
			focused:set(math.max(0, focused:peek() - 1))
		end
		return ui.row(p)
	end
	local cb = props.callbacks
	local function pin()
		if cb.on_pin_change then
			cb.on_pin_change(item.id, not pinned)
		end
	end
	local function remove()
		if cb.on_remove then
			cb.on_remove(item.id)
		end
	end
	local function keys(run: () -> ()): (any) -> boolean
		return function(e): boolean
			if e.key == "Enter" or e.key == " " then
				run()
				return true
			end
			return false
		end
	end

	local detail: { [any]: any } = {
		gap = "$horizon.space.8",
		items = "baseline",
		min_w = 0,
		control.text {
			item.detail or "",
			literal = true,
			grow = 1,
			min_w = 0,
			truncate = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg_muted",
		},
	}
	if item.tokens ~= nil then
		table.insert(detail, control.text {
			context_meter.format_tokens(item.tokens),
			literal = true,
			shrink = 0,
			tabular = true,
			label = `{context_meter.format_tokens(item.tokens)} tokens`,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			color = "$horizon.color.fg_subtle",
		})
	end

	return ui.column(hzDepth("card", {
		role = "listitem",
		relative = true,
		w = "$horizon.context_tray.card",
		shrink = 0,
		p = "$horizon.space.10",
		gap = "$horizon.space.4",
		shadow = function(): string
			return if hovered:get() then "$horizon.shadow.elevation2" else "$horizon.shadow.elevation1"
		end,
		inset_shadow = function(): string
			return if hovered:get() then "$horizon.inset.elevation2" else "$horizon.inset.elevation1"
		end,
		y = function(): number
			return if hovered:get() then -1 else 0
		end,
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
		ui.row {
			gap = "$horizon.space.8",
			items = "center",
			min_w = 0,
			pr = function(): any
				return if pinned or revealed() then "$horizon.context_tray.reveal" else "$horizon.space.0"
			end,
			kind_icon(item),
			control.text {
				item.label,
				literal = true,
				grow = 1,
				min_w = 0,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.fg",
			},
		},
		ui.row {
			absolute = true,
			right = control.points("$horizon.space.8"),
			top = control.points("$horizon.space.10"),
			gap = "$horizon.space.2",
			action {
				on = pinned,
				label = `Pin {item.label}`,
				pressed = pinned,
				on_click = pin,
				on_key = keys(pin),
				ui.svg {
					code = if pinned then PIN_FILLED else icons.code.pin,
					w = "$horizon.context_tray.glyph",
					h = "$horizon.context_tray.glyph",
					tint = "currentColor",
					aria_hidden = true,
				},
			},
			action {
				label = `Remove {item.label}`,
				on_click = remove,
				on_key = keys(remove),
				icons.svg("close", {
					w = "$horizon.context_tray.glyph",
					h = "$horizon.context_tray.glyph",
					aria_hidden = true,
				}),
			},
		},
		ui.row(detail),
	}))
end)

return ui.component(function(props: Props): Node
	local layout = props.layout or "row"
	assert(layout == "row" or layout == "grid", `HzContextTray: layout is "row" or "grid", not "{layout}"`)
	local callbacks: Callbacks = { on_remove = props.on_remove, on_pin_change = props.on_pin_change }
	local cards = ui.each(props.items or {}, function(item: Item): Node
		return Card { item = item, callbacks = callbacks }
	end, {
		key = function(item: Item): string
			return item.id
		end,
		display = "contents",
	})
	if layout == "grid" then
		return ui.grid {
			role = "list",
			label = "Context",
			w_full = true,
			cols = `repeat(auto-fill, {control.points("$horizon.context_tray.card")}px)`,
			gap = "$horizon.space.8",
			p = "$horizon.space.4",
			cards,
		}
	end
	return ui.scroll_x {
		role = "list",
		label = "Context",
		w_full = true,
		gap = "$horizon.space.8",
		p = "$horizon.space.4",
		cards,
	}
end)
