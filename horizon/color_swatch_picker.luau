-- HzColorSwatchPicker: a radio group of categorical colour swatches (web:
-- horizon-ui `ColorSwatchPicker`, components/inputs/ColorSwatchPicker.tsx;
-- no desktop or native counterpart).
--
--   local label = ui.state("label", "cat_3")
--   HzColorSwatchPicker { selection = label, label = "Label colour" }
--
-- `colors` are categorical colour names (`cat_1` … `cat_8`, all eight by
-- default), `selection` the chosen one's name (a state it writes or a value
-- it keeps; "" for none), `labels` accessible names by colour (default the
-- hues: Blue, Violet, Pink, Orange, Amber, Green, Teal, Slate). Swatches
-- are `horizon.swatch.size` circles 8 apart, wrapping; the chosen one ringed
-- 2 in fg, 2 off its edge; 95% bright under the pointer, 90% pressed; the
-- focus ring 4 off. One Tab stop (the chosen swatch); the arrows move to the
-- next swatch and choose it, as Radix's radio group; a click or Space
-- chooses. `disabled` dims the group and takes no choice.

local control = require("@self/control")

export type Props = {
	colors: { string }?,
	labels: { [string]: string }?,
	selection: any?,
	disabled: any?,
	label: string?,
}

local CATEGORICAL = { "cat_1", "cat_2", "cat_3", "cat_4", "cat_5", "cat_6", "cat_7", "cat_8" }

-- The default hues' names (web tokens.ts: blue 256, violet 295, pink 350,
-- orange 50, amber 85, green 150, teal 195, slate 264).
local NAMES = {
	cat_1 = "Blue",
	cat_2 = "Violet",
	cat_3 = "Pink",
	cat_4 = "Orange",
	cat_5 = "Amber",
	cat_6 = "Green",
	cat_7 = "Teal",
	cat_8 = "Slate",
}

-- hz-literal: the web's `hover:brightness-[0.95]`, `active:scale-90` and
-- `focus-visible:outline-offset-4`, literals there too.
local HOVER = 0.95
local PRESS = 0.9
local FOCUS_OFFSET = 4

return ui.component(function(props: Props): Node
	local colors = props.colors or CATEGORICAL
	local selection = control.binding(props.selection, "")
	local function is_disabled(): boolean
		return control.value(props.disabled) == true
	end
	local ring = table.clone(control.ring)
	ring.outline_offset = FOCUS_OFFSET

	local group: { [any]: any } = {
		role = "radiogroup",
		label = props.label,
		focus_group = "horizontal",
		flex_wrap = true,
		items = "center",
		gap = "$horizon.space.8",
		-- Dimmed as one layer, so the chosen ring stays behind its swatch.
		layer = props.disabled ~= nil or nil,
		opacity = function(): number
			return if is_disabled() then control.DISABLED_OPACITY else 1
		end,
	}
	for _, c in colors do
		local function chosen(): boolean
			return selection:get() == c
		end
		local function choose()
			if not is_disabled() and selection:peek() ~= c then
				selection:set(c)
			end
		end
		table.insert(group, ui.div {
			role = "radio",
			label = (props.labels and props.labels[c]) or NAMES[c] or c,
			checked = chosen,
			selected = chosen,
			focusable = function(): boolean
				return not is_disabled()
			end,
			disabled = is_disabled,
			focus = ring,
			w = "$horizon.swatch.size",
			h = "$horizon.swatch.size",
			shrink = 0,
			rounded = "$radius.full",
			bg = `$horizon.color.{c}`,
			shadow = function(): string | boolean
				return if chosen() then "$horizon.depth.swatch_ring" else false
			end,
			cursor = function(): string
				return if is_disabled() then "not_allowed" else "pointer"
			end,
			hover = { brightness = HOVER },
			active = { scale = PRESS },
			on_click = choose,
			-- Arrows that move focus here choose it (Radix).
			on_focus = choose,
		})
	end
	return ui.row(group)
end)
