-- HzSwitch: on/off, the approved E2 "grip key, oval": a pill track (a well
-- off, the accent fill on) and a (K+4)×K pill key with two grip ridges that
-- slides across (web: horizon-ui `Switch`, components/inputs/Switch.tsx;
-- desktop HzSwitch).
--
--   local wrap = ui.state("wrap", true)
--   HzSwitch { is_on = wrap, title = "Wrap lines" }
--
-- `is_on` is a state the switch writes (or a plain value for one it keeps
-- itself). Space and Return toggle it; a click on its title does too. The
-- key slides with `horizon.duration.3` / `horizon.ease.spring` and the fill
-- crossfades with `horizon.duration.1`, at once under reduced motion;
-- nothing moves as it appears. Pressed, the track shrinks to 90% (web
-- `active:scale-90`, a literal there too).

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Props = {
	is_on: any?,
	title: string?,
	size: ("sm" | "md")?,
	disabled: any?,
}

local PRESS = 0.9 -- hz-literal: the pressed key's scale (web `scale-90`)

local function with(base: { [string]: any }, more: { [any]: any }): { [any]: any }
	for k, v in base do
		more[k] = v
	end
	return more
end

return ui.component(function(props: Props): Node
	local size = props.size or "md"
	assert(size == "sm" or size == "md", `HzSwitch: size is "sm" or "md", not "{size}"`)
	local is_on = control.binding(props.is_on, false)
	local disabled = props.disabled
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end
	local function toggle()
		if not is_disabled() then
			is_on:set(not is_on:peek())
		end
	end
	local function on(): boolean
		return is_on:get() == true
	end
	local m = `$horizon.switch.{size}`
	local inset = "$horizon.switch.inset"
	local travel = control.points(`{m}.travel`)
	local slide = control.motion("horizon.duration.3", "horizon.ease.spring")
	local fade = control.motion("horizon.duration.1", "horizon.ease.out")

	-- Two 1-point ridges centred on the key (left edges at centre − 2 and
	-- centre + 1) over its middle 40% (web GRIP: `w-px`, `calc(50% − 2px)`,
	-- `inset-y-[30%]`, literals there too), one colour in both themes.
	local function ridge(dx: number): Node
		return ui.div {
			absolute = true,
			left = "50%",
			x = dx,
			top = "30%",
			bottom = "30%",
			w = 1,
			rounded = "$radius.full",
			bg = "$horizon.color.switch_grip",
		}
	end

	local key = ui.div(with(hzDepth.fill("horizon.gradient.thumb"), {
		absolute = true,
		-- (Insets take numbers: resolved from the token.)
		left = control.points(inset),
		top = control.points(inset),
		w = `{m}.key_w`,
		h = `{m}.key_h`,
		rounded = "$radius.full",
		bg = "$horizon.gradient.thumb.bottom",
		shadow = "$horizon.shadow.thumb",
		inset_shadow = "$horizon.inset.thumb",
		pointer_events = "none",
		x = if slide
			then ui.tween(is_on, { from = 0, to = travel, duration = slide.duration, ease = slide.ease })
			else function(): number
				return if on() then travel else 0
			end,
		-- hz-literal: the grip's two 1-point ridges, left edges at the
		-- centre −2 and +1 (web Switch, literals there too).
		ridge(-2),
		ridge(1),
	}))

	-- On: the accent fill (web `bg-hz-accent-fill shadow-hz-fill`), a layer
	-- over the well that fades in, so the fill shader never changes.
	local fill = ui.div(with(hzDepth.fill("horizon.gradient.accent"), {
		absolute = true,
		left = 0,
		top = 0,
		right = 0,
		bottom = 0,
		rounded = "$radius.full",
		bg = "$horizon.color.accent_solid",
		shadow = "$horizon.shadow.fill",
		inset_shadow = "$horizon.inset.fill",
		hover = { brightness = 1.1 }, -- hz-literal: web `hover:brightness-110`
		opacity = if fade
			then ui.tween(is_on, { from = 0, to = 1, duration = fade.duration, ease = fade.ease })
			else function(): number
				return if on() then 1 else 0
			end,
	}))

	-- Off: the well with a hairline ring (web `hz-well ring-1
	-- ring-hz-line-strong`), darker under the pointer.
	local track = ui.div {
		role = "switch",
		label = props.title,
		checked = on,
		focusable = function(): boolean
			return not is_disabled()
		end,
		disabled = is_disabled,
		focus = control.ring,
		relative = true,
		shrink = 0,
		w = `{m}.w`,
		h = `{m}.h`,
		rounded = "$radius.full",
		bg = "$horizon.color.well",
		shadow = function(): any
			return if on() then false else "$horizon.shadow.well"
		end,
		-- The hairline ring, off only: an outline at the edge (a 1-point ring
		-- outside it, as the web's `ring-1`); keyboard focus draws its ring
		-- instead.
		outline = function(): number
			return if on() then 0 else 1
		end,
		outline_offset = 0,
		outline_color = "$horizon.color.line_strong",
		inset_shadow = "$horizon.inset.well",
		hover = { bg = "$horizon.depth.well_hover" },
		active = { scale = PRESS },
		on_click = toggle,
		-- (A switch takes Space alone; the desktop's Return toggles too.)
		on_key = function(e): boolean
			if e.key == "Enter" then
				toggle()
				return true
			end
			return false
		end,
		fill,
		key,
	}

	-- Fill shaders ignore their node's `opacity`: a switch that can be
	-- disabled paints as one layer, which the dimming fades whole.
	local layered = disabled ~= nil and disabled ~= false
	local function dimmed(): number
		return if is_disabled() then control.DISABLED_OPACITY else 1
	end
	if not props.title then
		return ui.row {
			layer = layered or nil,
			opacity = dimmed,
			track,
		}
	end
	return ui.row {
		layer = layered or nil,
		gap = "$horizon.space.8",
		items = "center",
		cursor = function(): string
			return if is_disabled() then "not_allowed" else "pointer"
		end,
		opacity = dimmed,
		on_click = toggle,
		track,
		control.text {
			props.title,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			color = "$horizon.color.fg",
		},
	}
end)
