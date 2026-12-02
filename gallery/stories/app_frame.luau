-- HzAppFrame: the floating mock window (embedded): title bar, the default
-- stripes, a Project panel at the left, the editor (tabs and path bar over
-- an empty surface), a Console panel at the bottom, and the demo status
-- bar; the right panel closed. Web reference: tools/references/stories.tsx
-- `app-frame`.

local horizon = require("@horizon")

local TABS = {
	{ id = "invoice", label = "InvoiceService.kt", kind = "kotlin", is_dirty = true },
	{ id = "rates", label = "RateTable.kt", kind = "kotlin" },
}

local function note(text: string): Node
	return ui.text { text, literal = true, p = "$horizon.space.12", color = "$horizon.color.fg_muted" }
end

return {
	{
		id = "app-frame",
		component = "HzAppFrame",
		w = 1000,
		h = 600,
		bg = "$horizon.color.surface",
		build = function(): Node
			return horizon.HzAppFrame {
				style = "embedded",
				title_bar = horizon.HzTitleBar { project = "kotlin-service", branch = "feature/rate-table" },
				left = horizon.HzDockPanel { title = "Project", note("billing / service") },
				bottom = function(tool: string): Node
					return horizon.HzDockPanel {
						title = if tool == "issues" then "Issues" else "Console",
						note("Compiling 14 sources"),
					}
				end,
				editor = ui.column {
					grow = 1,
					min_h = 0,
					horizon.HzEditorTabs { tabs = TABS },
					horizon.HzPathBar {
						segments = {
							{ label = "billing", kind = "module" },
							{ label = "InvoiceService", kind = "kotlin" },
							{ label = "post()" },
						},
					},
				},
				status_bar = horizon.HzStatusBar {},
			}
		end,
	},
}
