-- The Apollo panel (the frame's right slot, AdeScreen's `right`): the
-- agent's status, the conversation (HzChatThread) with the latest answer's
-- A2UI surface after it, and the composer. Review changes opens from its
-- header. The scripted agent is ../agent/engine.

local horizon = require("@horizon")
local A = require("../agent/engine")
local S = require("./state")

local SUGGESTIONS = {}
for i, s in A.scenarios do
	-- hz-literal: how many prompts the empty state offers (a count).
	if i > 4 then
		break
	end
	table.insert(SUGGESTIONS, s.prompt)
end
table.insert(SUGGESTIONS, "Explain the open file")
table.insert(SUGGESTIONS, "Review your change")

local KIND: { [string]: string } = {}
for _, s in A.scenarios do
	KIND[s.id] = s.kind
end

local draft = ui.state("apollo.draft", "")

local function pending_hunks(): number
	local n = 0
	for _, f in S.diff:get() do
		for _, h in f.hunks do
			if (h.status or "pending") == "pending" then
				n += 1
			end
		end
	end
	return n
end

-- The latest answer's surface, tagged with its kind (the site's `hero-a2ui`).
local surface = ui.presence(function(): string?
	local shown = A.shown:get()
	return if shown then shown.message else nil
end, function(message: string): Node
	local shown = A.shown:peek()
	local scenario = if shown then shown.scenario else ""
	return ui.column {
		id = "a2ui",
		w_full = true,
		gap = "$horizon.space.8",
		items = "start",
		horizon.HzBadge { text = `A2UI · {KIND[scenario] or "Surface"}`, tone = "ai", icon = "sparkles", size = "sm" },
		horizon.HzA2uiSurface { session = A.session(message), surface = scenario, w_full = true },
	}
end, { w_full = true })

return ui.component(function(): Node
	return horizon.HzDockPanel {
		title = "Apollo",
		scrolls = false,
		actions = {
			ui.presence(pending_hunks, function(n: number): Node
				return horizon.HzButton {
					id = "review-button",
					title = if n > 0 then `Review changes ({n})` else "Review changes",
					variant = "secondary",
					size = "sm",
					icon = "diff",
					action = function()
						S.review_open:set(true)
					end,
				}
			end),
			horizon.HzIconButton {
				icon = "trash",
				label = "Clear conversation",
				size = "sm",
				action = A.clear,
			},
		},
		on_hide = function()
			S.tool_windows:set_key("right_open", false)
		end,
		ui.column {
			w_full = true,
			h_full = true,
			min_h = 0,
			ui.row {
				w_full = true,
				shrink = 0,
				px = "$horizon.space.12",
				pb = "$horizon.space.8",
				ui.presence(function(): string
					local state, detail = A.status()
					return `{state}|{detail}`
				end, function(key: string): Node
					local state, detail = string.match(key, "^([^|]*)|(.*)$")
					return horizon.HzAgentStatus {
						name = "Apollo",
						model = "apollo-balanced",
						state = state :: any,
						detail = detail,
					}
				end, { w_full = true }),
			},
			horizon.HzChatThread {
				messages = A.messages,
				assistant_name = "Apollo",
				suggestions = SUGGESTIONS,
				on_suggestion = A.send,
				on_copy = function(text: string)
					ui.clipboard.write(text)
					horizon.HzToast.show { message = "Copied", tone = "success" }
				end,
				footer = surface,
			},
			ui.column {
				w_full = true,
				shrink = 0,
				p = "$horizon.space.12",
				gap = "$horizon.space.8",
				horizon.HzComposer {
					placeholder = "Ask Apollo, or pick a suggestion",
					text = draft,
					variant = "rounded",
					busy = A.busy,
					assistant_name = "Apollo",
					on_send = function()
						A.send(draft:peek())
					end,
					on_stop = A.stop,
					on_attach = function()
						horizon.HzToast.show {
							message = "Attachments aren't wired in this demo",
							description = "Apollo reads the open files already.",
							tone = "info",
						}
					end,
				},
			},
		},
	}
end)
