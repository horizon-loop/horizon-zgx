-- HzStepper: a numbered wizard. The steps run across the top (done steps a
-- check, the current one the accent ring, connectors filling as it advances),
-- the current step's child under them on a soft card, and Back and Next (on
-- the last step, Finish) under that (web: horizon-ui `Stepper`,
-- components/overlays/Stepper.tsx; A2UI `Stepper`; no native counterpart).
--
--   HzStepper { steps = { { id = "repo", label = "Connect repository" }, … },
--     current = step, on_finish = launch, RepoForm {}, AgentForm {}, … }
--
-- `current` is the current step, 1-based: a state the stepper reads and
-- writes, or a plain number (it keeps its own). Children are one per step;
-- a step without one shows its description (else "Step 2 of 4"). A done
-- step's node is a button back to it; steps ahead are not. A change of step
-- slides the new card up (`horizon.duration.3`), not its first.

local control = require("@self/control")
local progress = require("@self/progress_steps")
local Button = require("@self/button")

export type Step = { id: string, label: string, description: string? }

export type Props = {
	steps: { Step },
	current: any?,
	on_finish: (() -> ())?,
	[number]: Node,
	children: { Node }?,
}

return ui.component(function(props: Props): Node
	local steps = props.steps
	local n = #steps
	local current = control.binding(props.current, 1)
	local children = props.children or {}

	-- The current step, held to the steps.
	local function index(): number
		return math.clamp(current:get(), 1, math.max(1, n))
	end
	local function go(i: number)
		if current:peek() ~= i then
			current:set(i)
		end
	end

	local list: { [any]: any } = { role = "list", label = "Steps", w_full = true, items = "start" }
	for i, step in steps do
		local function status(): progress.Status
			local at = index()
			return if i < at then "done" elseif i == at then "active" else "pending"
		end
		local function ahead(): boolean
			return i > index()
		end
		local last = i == n
		table.insert(
			list,
			ui.column {
				role = "listitem",
				selected = function(): boolean
					return status() == "active"
				end,
				-- The web's `flex-1` (the last `flex-none`, as wide as its text).
				grow = if last then 0 else 1,
				basis = if last then nil else 0,
				shrink = if last then 0 else 1,
				min_w = 0,
				ui.row {
					items = "center",
					ui.row {
						role = "button",
						label = function(): string
							return if status() == "done"
								then `{step.label}, {progress.STATUS_TEXT.done}`
								else step.label
						end,
						min_w = 0,
						rounded = "$radius.full",
						focus = control.ring,
						focusable = function(): boolean
							return not ahead()
						end,
						disabled = ahead,
						cursor = "default",
						on_click = function()
							if not ahead() then
								go(i)
							end
						end,
						on_key = function(e)
							if (e.key == " " or e.key == "Enter") and not ahead() then
								go(i)
								return true
							end
							return false
						end,
						progress.node(status, function(): number
							return i
						end, false),
					},
					if last
						then nil
						else progress.connector(function(): boolean
							return status() == "done"
						end, false),
				},
				progress.label(status, step.label, step.description, { mt = "$horizon.space.8", pr = "$horizon.space.8" }),
			}
		)
	end

	local function body(i: number): Node
		local child = children[i]
		if child == nil then
			local step = steps[i]
			child = control.text {
				if step and step.description then step.description else `Step {i} of {n}`,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				color = "$horizon.color.fg_muted",
				wrap = true,
			}
		end
		return ui.column {
			w_full = true,
			rounded = "$horizon.radius.card",
			bg = "$horizon.color.hover_2",
			p = "$horizon.space.16",
			child,
		}
	end
	local motion = control.motion("horizon.duration.3", "horizon.ease.out")

	return ui.column {
		w_full = true,
		gap = "$horizon.space.20",
		font = "$horizon.font.sans",
		ui.row(list),
		-- (web `hz-animate-slide-up`, keyed by the step: each new step's card
		-- rises 6 points and fades in; the first, as it mounts, doesn't.)
		ui.presence(index, body, {
			w_full = true,
			enter = if motion
				then {
					opacity = { 0, 1 },
					y = { control.points("$horizon.space.6"), 0 },
					duration = motion.duration,
					ease = motion.ease,
				}
				else nil,
		}),
		ui.row {
			w_full = true,
			items = "center",
			justify = "between",
			Button {
				title = "Back",
				variant = "ghost",
				disabled = function(): boolean
					return index() <= 1
				end,
				action = function()
					go(index() - 1)
				end,
			},
			ui.show(
				function(): boolean
					return index() < n
				end,
				Button {
					title = "Next",
					variant = "primary",
					action = function()
						go(index() + 1)
					end,
				},
				Button {
					title = "Finish",
					variant = "primary",
					action = function()
						if props.on_finish then
							props.on_finish()
						end
					end,
				}
			),
		},
	}
end)
