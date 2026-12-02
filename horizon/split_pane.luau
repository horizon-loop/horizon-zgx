-- HzSplitPane: two resizable panes (web: horizon-ui `SplitPane`,
-- components/foundations/SplitPane.tsx; desktop `HzSplitPane`,
-- Shell/HzSplitPane.swift). `size` belongs to the `fixed` pane, the other
-- fills the rest. The divider is a 1-point `line` with a 6-point hit area
-- that turns accent on hover, keyboard focus and drag; drag it, or Tab to it
-- and use the arrows (`$horizon.shell.split.step` a press), Home (`min`) and
-- End (`max`). With `fixed = "second"` the sized pane sits after the divider,
-- so moving the divider right (or down) shrinks it.
--
--   HzSplitPane { size = width, min = 200, max = 480, label = "Resize sidebar",
--       first = sidebar, second = editor }
--
-- `bare` is the floating-panel layout (HzAppFrame): unpadded panes and a
-- 6-point clear gap that shows a 2-point accent line on hover and drag and
-- the focus ring on keyboard focus. Otherwise each pane pads 12 and sets
-- its text small and muted. `collapsed` hides the sized pane and its divider;
-- with `animated` it slides open and shut (`horizon.duration.2`), its
-- content kept at the open size and clipped from the divider's side, and a
-- keyboard step eases too; a drag never eases, nothing moves on mount or
-- reload, and nothing moves under reduced motion.

local control = require("@self/control")

export type Fixed = "first" | "second"

export type Props = {
	-- `"horizontal"` puts the panes side by side, `"vertical"` stacks them.
	axis: ("horizontal" | "vertical")?,
	-- The fixed pane's size in points: a state the pane reads and writes, or
	-- nil to keep its own from `default_size`.
	size: any?,
	default_size: number?,
	min: number?,
	max: number?,
	fixed: Fixed?,
	bare: boolean?,
	-- A value, a state or a function.
	collapsed: any?,
	animated: boolean?,
	-- The divider's accessible name ("Resize sidebar").
	label: string?,
	first: Node?,
	second: Node?,
}

-- hz-literal: the web SplitPane's defaults (`defaultSize ?? 280`,
-- `min = 160`, `max = 640`), literals there too.
local DEFAULT_SIZE, MIN, MAX = 280, 160, 640

return ui.component(function(props: Props): Node
	local horizontal = props.axis ~= "vertical"
	local fixed: Fixed = props.fixed or "first"
	local lo = props.min or MIN
	local hi = math.max(lo, props.max or MAX)
	local sign = if fixed == "second" then -1 else 1
	local bare = props.bare == true
	local step = control.points("$horizon.shell.split.step")
	local size = control.binding(props.size, props.default_size or DEFAULT_SIZE)

	local function clamp(v: number): number
		return math.min(hi, math.max(lo, v))
	end
	local function collapsed(): boolean
		return control.value(props.collapsed) == true
	end
	-- The sized pane's size now: 0 while collapsed.
	local function target(): number
		return if collapsed() then 0 else clamp(size:get())
	end

	local hovered = ui.use_state(false)
	local focused = ui.use_state(false)
	local dragging = ui.use_state(false)
	local start: { pos: number, size: number }? = nil

	-- What the pane shows: the target, eased to it when animated (never on
	-- the first run, so mounting and reloading move nothing; never while a
	-- drag is under way).
	local shown = ui.use_state(target())
	ui.effect(function()
		local to = target()
		if shown:peek() == to then
			return
		end
		local motion = if props.animated and not dragging:peek()
			then control.motion("horizon.duration.2", "horizon.ease.out")
			else nil
		if not motion then
			shown:set(to)
			return
		end
		local moving = anime.animate(shown, { value = to, duration = motion.duration, ease = motion.ease })
		ui.on_cleanup(function()
			moving:cancel()
		end)
	end)

	local function set(v: number)
		size:set(clamp(v))
	end

	local function lit(): boolean
		return hovered:get() or focused:get() or dragging:get()
	end

	local function pane(which: Fixed, content: Node?): Node
		local body: { [any]: any } = if bare
			then { grow = 1, min_w = 0, min_h = 0, items = "stretch" }
			else {
				grow = 1,
				min_w = 0,
				min_h = 0,
				p = "$horizon.space.12",
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			}
		table.insert(body, content)
		local inner = if horizontal then ui.row(body) else ui.column(body)
		if which ~= fixed then
			local p: { [any]: any } = { grow = 1, min_w = 0, min_h = 0, overflow = "hidden", items = "stretch", inner }
			return if horizontal then ui.row(p) else ui.column(p)
		end
		-- The content keeps the open size and the pane clips it from the
		-- divider's side, so closing slides it out rather than squeezing it.
		local open = function(): number
			return clamp(size:get())
		end
		local holder: { [any]: any } = { shrink = 0, items = "stretch", inner }
		local outer: { [any]: any } = {
			shrink = 0,
			overflow = "hidden",
			items = "stretch",
			aria_hidden = collapsed,
			-- Away from the divider: a first pane is held at its end.
			justify = if which == "first" then "end" else "start",
		}
		if horizontal then
			holder.w = open
			holder.h_full = true
			outer.w = function(): number
				return shown:get()
			end
		else
			holder.h = open
			holder.w_full = true
			outer.h = function(): number
				return shown:get()
			end
		end
		table.insert(outer, if horizontal then ui.row(holder) else ui.column(holder))
		return if horizontal then ui.row(outer) else ui.column(outer)
	end

	local divider: { [any]: any } = {
		shrink = 0,
		relative = true,
		role = "slider",
		label = props.label or "Resize",
		value = function(): number
			return clamp(size:get())
		end,
		min = lo,
		max = hi,
		step = step,
		on_change = set,
		focusable = true,
		-- A press drags; only the keyboard focuses it (the web's
		-- focus-visible ring and line).
		focus_on_press = false,
		cursor = if horizontal then "col_resize" else "row_resize",
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
		on_focus = function()
			focused:set(true)
		end,
		on_blur = function()
			focused:set(false)
		end,
		on_press = function(e)
			start = { pos = if horizontal then e.x else e.y, size = clamp(size:peek()) }
			dragging:set(true)
		end,
		on_pointer_move = function(e)
			local s = start
			if s then
				set(s.size + sign * ((if horizontal then e.x else e.y) - s.pos))
			end
		end,
		on_release = function()
			start = nil
			dragging:set(false)
		end,
		on_key = function(e): boolean
			local current = clamp(size:peek())
			if e.key == "ArrowRight" or e.key == "ArrowDown" then
				set(current + step * sign)
			elseif e.key == "ArrowLeft" or e.key == "ArrowUp" then
				set(current - step * sign)
			elseif e.key == "Home" then
				set(lo)
			elseif e.key == "End" then
				set(hi)
			else
				return false
			end
			return true
		end,
	}
	local across = if horizontal then "w" else "h"
	if bare then
		-- A clear gap; its accent line shows while lit.
		divider[across] = "$horizon.shell.split.gap"
		divider.rounded = "$radius.full"
		divider.focus = control.ring
		local line: { [any]: any } = {
			absolute = true,
			rounded = "$radius.full",
			bg = "$horizon.color.accent",
			pointer_events = "none",
			opacity = function(): number
				return if lit() then 1 else 0
			end,
		}
		-- Centred on the gap: half the gap less half the line from its edge.
		local inset = (control.points("$horizon.shell.split.gap") - control.points("$horizon.shell.split.line")) / 2 -- hz-literal: halves
		if horizontal then
			line.top, line.bottom, line.left, line.w = 0, 0, inset, "$horizon.shell.split.line"
		else
			line.left, line.right, line.top, line.h = 0, 0, inset, "$horizon.shell.split.line"
		end
		table.insert(divider, ui.div(line))
	else
		-- A 1-point line, accent while lit; its hit area runs from 2 before it
		-- to 4 after it (web `-left-0.5 w-1.5`).
		divider[across] = 1
		divider.bg = function(): string
			return if lit() then "$horizon.color.accent" else "$horizon.color.line"
		end
		local area: { [any]: any } = {}
		if horizontal then
			area.top, area.bottom, area.left, area.w = 0, 0, -control.points("$horizon.space.2"), "$horizon.shell.split.gap"
		else
			area.left, area.right, area.top, area.h = 0, 0, -control.points("$horizon.space.2"), "$horizon.shell.split.gap"
		end
		area.absolute = true
		table.insert(divider, ui.div(area))
	end

	local root: { [any]: any } = {
		grow = 1,
		w_full = true,
		h_full = true,
		min_w = 0,
		min_h = 0,
		items = "stretch",
		pane("first", props.first),
		ui.show(function(): boolean
			return not collapsed()
		end, if horizontal then ui.row(divider) else ui.column(divider)),
		pane("second", props.second),
	}
	return if horizontal then ui.row(root) else ui.column(root)
end)
