-- HzSegmented: an exclusive choice in a pill well; a raised keycap thumb
-- slides to the selected option (web: horizon-ui `SegmentedControl`,
-- components/actions/SegmentedControl.tsx; desktop HzSegmentedControl).
--
--   local view = ui.state("view", 1)
--   HzSegmented { options = { "Code", "Split", "Preview" }, selection = view, label = "View" }
--
-- `selection` is 1-based (a state the control writes, or a plain index for
-- one it keeps itself). The arrows move focus between the options (one Tab
-- stop), Space and Return select; choosing the current option does nothing.
-- `disabled` (a value, state or function) dims the options and the thumb
-- (web `opacity-45`) and takes no choice; an option's own `disabled` does so
-- for that option alone, which focus then skips.
-- The thumb moves with `horizon.duration.3` / `horizon.ease.out` (the
-- web's transition), at once under reduced motion; it is never animated as
-- the control appears.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Option = string | { value: any?, label: string, icon: icons.Name?, disabled: boolean? }
export type Props = {
	options: { Option },
	selection: any?,
	size: control.Size?,
	-- Accessible name of the group.
	label: string?,
	-- Share the width it is given equally between the options.
	fills_width: boolean?,
	-- The whole control: a value, state or function.
	disabled: any?,
}

-- hz-literal: per size (web ITEM), label type and icon edge (`[&_svg]:size-3`,
-- `-3.5`, `-4`: literals there too).
local TYPE = {
	sm = { size = "$horizon.text.xs.size", line = "$horizon.text.xs.line", icon = 12 },
	md = { size = "$horizon.text.sm.size", line = "$horizon.text.sm.line", icon = 14 },
	lg = { size = "$horizon.text.base.size", line = "$horizon.text.base.line", icon = 16 },
}

-- An option's ink: the selected one's full, the others muted until hovered.
local ITEM = ui.variants {
	base = {},
	variants = {
		chosen = {
			[true] = { color = "$horizon.color.fg" },
			[false] = { color = "$horizon.color.fg_muted", hover = { color = "$horizon.color.fg" } },
		},
	},
	defaults = { chosen = false },
}

return ui.component(function(props: Props): Node
	local size: control.Size = props.size or "md"
	local type_ = TYPE[size]
	assert(type_, `HzSegmented: size is "sm", "md" or "lg", not "{size}"`)
	local selection = control.binding(props.selection, 1)
	local fills = props.fills_width == true
	local item_h = `$horizon.segmented.item.{size}`
	local inset = "$horizon.segmented.inset"
	local function group_disabled(): boolean
		return control.value(props.disabled) == true
	end

	local refs: { any } = {}
	local items: { Node } = {}
	for i, option in props.options do
		local text: string = if type(option) == "string" then option else option.label
		local icon: icons.Name? = if type(option) == "table" then option.icon else nil
		local own_disabled = type(option) == "table" and option.disabled == true
		local function is_disabled(): boolean
			return own_disabled or group_disabled()
		end
		local function chosen(): boolean
			return selection:get() == i
		end
		local function choose()
			if not is_disabled() and selection:peek() ~= i then
				selection:set(i)
			end
		end
		local ref = ui.ref()
		table.insert(refs, ref)
		local item: { [any]: any } = {
			ref = ref,
			role = "radio",
			label = text,
			checked = chosen,
			selected = chosen,
			focusable = function(): boolean
				return not is_disabled()
			end,
			disabled = is_disabled,
			opacity = function(): number
				return if is_disabled() then control.DISABLED_OPACITY else 1
			end,
			cursor = function(): string
				return if is_disabled() then "not_allowed" else "default"
			end,
			variants = ITEM { chosen = chosen },
			h = item_h,
			px = `$horizon.segmented.px.{size}`,
			gap = "$horizon.space.6",
			items = "center",
			justify = "center",
			shrink = 0,
			grow = if fills then 1 else nil,
			basis = if fills then 0 else nil,
			min_w = if fills then 0 else nil,
			rounded = "$radius.full",
			focus = control.ring,
			on_click = choose,
			-- (A radio takes Space alone; the desktop's Return selects too.)
			on_key = function(e): boolean
				if e.key == "Enter" then
					choose()
					return true
				end
				return false
			end,
		}
		if icon then
			table.insert(item, icons.svg(icon, { size = type_.icon }))
		end
		table.insert(
			item,
			control.text {
				text,
				truncate = fills or nil,
				font = "$horizon.font.sans",
				text_size = type_.size,
				line_height = type_.line,
				weight = "$horizon.weight.medium",
			}
		)
		table.insert(items, ui.row(item))
	end

	local function width(i: number): number
		return refs[i].width or 0
	end
	-- The thumb waits for the options' widths, so it never grows in from
	-- nothing as the control appears.
	local function measured(): boolean
		for i in refs do
			if width(i) <= 0 then
				return false
			end
		end
		return true
	end
	local thumb_w = ui.computed(function(): number
		return width(selection:get())
	end)
	local thumb_x = ui.computed(function(): number
		local x = 0
		for i = 1, selection:get() - 1 do
			x += width(i)
		end
		return x
	end)
	local motion = control.motion("horizon.duration.3", "horizon.ease.out")
	local function moving(target: any): any
		return if motion then ui.tween(target, motion) else function(): number
			return target:get()
		end
	end

	-- The selected option's keycap (web `bg-hz-key shadow-hz-key`), under
	-- the labels; dimmed with the control (web `disabled && DISABLED`).
	local can_dim = props.disabled ~= nil
	local thumb = ui.show(
		measured,
		ui.div(hzDepth("key", {
			absolute = true,
			-- (Insets take numbers: resolved from the token.)
			left = control.points(inset),
			top = control.points(inset),
			h = item_h,
			rounded = "$radius.full",
			pointer_events = "none",
			aria_hidden = true,
			w = moving(thumb_w),
			x = moving(thumb_x),
			-- A fill shader ignores `opacity`: a thumb that can be dimmed
			-- paints as one layer, which the dimming fades whole.
			layer = can_dim or nil,
			opacity = if can_dim
				then function(): number
					return if group_disabled() then control.DISABLED_OPACITY else 1
				end
				else nil,
		}))
	)

	local track: { [any]: any } = hzDepth("well", {
		role = "radiogroup",
		label = props.label,
		focus_group = "horizontal",
		relative = true,
		p = inset,
		rounded = "$radius.full",
		items = "center",
		shrink = 0,
		w_full = fills or nil,
		self = if fills then nil else "start",
		thumb,
	})
	for _, item in items do
		table.insert(track, item)
	end
	return ui.row(track)
end)
