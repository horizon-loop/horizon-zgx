-- HzDecisionCard: a choice for the user to make, Question's single-answer
-- case with Question's rows: the recommended one starred and picked at
-- first, the picked row open with its gains and costs, Confirm at the end
-- (desktop: horizon-native HzDecisionCard, Components/AI/HzQuestion.swift;
-- web: horizon-ui `DecisionCard`, components/ai/DecisionCard.tsx).
--
--   HzDecisionCard {
--       title = "How should I fix the flaky test?",
--       options = { { id = "fake-clock", label = "Inject a fake clock", recommended = true, … }, … },
--       on_confirm = function(id) … end,
--   }
--
-- `options` are HzQuestion's (`label` is the web option's `title`, which is
-- taken too). `value` is a binding (a state of the picked id) or a plain
-- id; without it the recommended option, else the first, starts picked.
-- Picking a row opens it (closing the other); the chevron opens and closes
-- a row alone; Up and Down move between the answers and pick them; Confirm
-- is disabled with nothing picked and doesn't collapse the card.

local HzButton = require("@self/button")
local HzQuestion = require("@self/question")
local agent = require("@self/agent_thread")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Props = {
	title: string,
	options: { HzQuestion.Option },
	value: any?,
	on_confirm: ((id: string) -> ())?,
	id: string?,
}

local M = {}

-- The choice picked at first (native `HzDecisionLogic.initialValue`): the
-- recommended option, else the first.
function M.initial_value(options: { HzQuestion.Option }): string
	for _, o in options do
		if o.recommended then
			return o.id
		end
	end
	return if options[1] then options[1].id else ""
end

-- An option with the web's `title` read as its label.
local function option(o: any): HzQuestion.Option
	if o.label == nil and o.title ~= nil then
		local out = table.clone(o)
		out.label = o.title
		return out
	end
	return o
end

local HzDecisionCard = ui.component(function(props: Props): Node
	local options: { HzQuestion.Option } = {}
	for _, o in props.options or {} do
		table.insert(options, option(o))
	end
	local value = control.binding(props.value, M.initial_value(options))
	local start = value:peek()
	local open = ui.use_state(if start == "" then nil else start)

	local function pick(id: string)
		value:set(id)
		open:set(id)
	end
	local ctx: HzQuestion.RowContext = {
		multiple = false,
		picked = function(id: string): boolean
			return value:get() == id
		end,
		open = function(id: string): boolean
			return open:get() == id
		end,
		locked = function(): boolean
			return false
		end,
		pick = pick,
		set_open = function(id: string, next: boolean)
			open:set(if next then id else nil)
		end,
	}

	-- Confirm: sm; narrow control_lg tall, base type, `agent.narrow_px` sides
	-- (web `@max-[32rem]:h-hz-control-lg px-4 text-hz-base`).
	local function confirm_button(narrow: boolean): Node
		return HzButton {
			title = "Confirm",
			variant = "primary",
			size = "sm",
			tall = narrow,
			px = if narrow then "$horizon.agent.narrow_px" else nil,
			disabled = function(): boolean
				return value:get() == ""
			end,
			action = function()
				if props.on_confirm then
					props.on_confirm(value:peek())
				end
			end,
		}
	end

	-- The outer box is the query container; the card follows its width.
	return ui.column {
		id = props.id,
		w_full = true,
		min_w = 0,
		container = true,
		ui.column(hzDepth("card", {
			w_full = true,
			gap = "$horizon.space.12",
			p = "$horizon.space.16",
			queries = agent.narrow { p = "$horizon.agent.narrow_p" },
			role = "group",
			label = props.title,
			class = "hz-decision",
			-- The title: a 16 AI sparkle and the title (md semibold), 6 apart.
			ui.row {
				w_full = true,
				items = "center",
				gap = "$horizon.space.6",
				-- hz-literal: the web's `size-4` sparkle.
				icons.svg("sparkles", { size = 16, tint = "$horizon.color.ai_2", shrink = 0 }),
				control.text {
					props.title,
					literal = true,
					role = "heading",
					heading = 3, -- hz-literal: a heading level (web aria-level 3)
					wrap = true,
					min_w = 0,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.md.size",
					line_height = "$horizon.text.md.line",
					weight = "$horizon.weight.semibold",
					color = "$horizon.color.fg",
				},
			},
			HzQuestion.list({
				ui.each(options, function(o: HzQuestion.Option, i: number): Node
					return HzQuestion.row(o, ctx, i > 1)
				end, {
					key = function(o: HzQuestion.Option): string
						return o.id
					end,
					w_full = true,
				}),
			}, {
				role = "radiogroup",
				label = props.title,
				on_key = function(e): boolean
					if e.editing or #options == 0 or (e.key ~= "ArrowDown" and e.key ~= "ArrowUp") then
						return false
					end
					local current = 0
					for i, o in options do
						if o.id == value:peek() then
							current = i
						end
					end
					local next = if e.key == "ArrowDown"
						then math.min(current + 1, #options)
						else math.max(current - 1, 1)
					pick(options[next].id)
					return true
				end,
			}),
			-- Confirm at the end (sm; narrow lg).
			ui.row {
				w_full = true,
				justify = "end",
				ui.row(agent.only_wide { confirm_button(false) }),
				ui.row(agent.only_narrow { confirm_button(true) }),
			},
		})),
	}
end)

M.HzDecisionCard = HzDecisionCard

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzDecisionCard(props)
	end,
})
