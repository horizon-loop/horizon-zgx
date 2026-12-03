-- HzScrollArea: horizon-ui's design previews (ScrollArea.tsx: a file list
-- and a log, each taller than its area). The scrollbars rest hidden, as the
-- web's do with no pointer over them. Web references:
-- tools/references/web_data.tsx.

local horizon = require("@horizon")
local HzScrollArea = horizon.HzScrollArea
local control = horizon.control

local FILES = {
	"billing/InvoiceService.kt",
	"billing/RateTable.kt",
	"billing/RateTableTest.kt",
	"billing/TaxRule.kt",
	"billing/Currency.kt",
	"billing/LineItem.kt",
	"billing/Discount.kt",
	"billing/InvoiceRepository.kt",
	"billing/PaymentGateway.kt",
	"billing/Refund.kt",
	"billing/Statement.kt",
	"billing/Ledger.kt",
	"billing/Proration.kt",
	"billing/Subscription.kt",
	"billing/Webhook.kt",
	"billing/Audit.kt",
}

local function files(): Node
	local rows = { w_full = true, p = "$horizon.space.12" }
	for _, f in FILES do
		table.insert(rows, ui.row {
			items = "center",
			gap = "$horizon.space.8",
			py = "$horizon.space.2",
			horizon.HzFileIcon { kind = "kotlin", size = 14 }, -- the preview's `size={14}`
			control.text {
				f,
				literal = true,
				font = "$horizon.font.mono",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			},
		})
	end
	return ui.column(rows)
end

return {
	{
		id = "scroll-area",
		component = "HzScrollArea",
		w = 320,
		h = 194,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				w_full = true,
				p = "$horizon.space.16",
				HzScrollArea {
					max_height = 140, -- the preview's `maxHeight={140}`
					w_full = true,
					rounded = "$horizon.radius.field",
					bg = "$horizon.color.inset",
					files(),
				},
				control.text {
					"16 files · maxHeight 140, scrollbar appears on hover",
					literal = true,
					mt = "$horizon.space.8",
					font = "$horizon.font.sans",
					text_size = "$horizon.text.xs.size",
					line_height = "$horizon.text.xs.line",
					color = "$horizon.color.fg_subtle",
				},
			}
		end,
	},
	{
		id = "scroll-area-log",
		component = "HzScrollArea",
		w = 320,
		h = 152,
		bg = "$horizon.color.surface",
		build = function(): Node
			local lines = { w_full = true, p = "$horizon.space.12" }
			for i = 1, 14 do -- the preview's fourteen lines
				table.insert(lines, control.rich {
					py = "$horizon.space.2",
					font = "$horizon.font.mono",
					text_size = "$horizon.text.xs.size",
					line_height = "$horizon.text.xs.line",
					color = "$horizon.color.fg_muted",
					ui.span { string.format("12:04:%02d", 9 + i), literal = true, color = "$horizon.color.fg_subtle" },
					ui.span { ` lookup tier {i} `, literal = true },
					ui.span { "PASSED", literal = true, color = "$horizon.color.success" },
				})
			end
			return ui.column {
				w_full = true,
				p = "$horizon.space.16",
				HzScrollArea {
					max_height = 120, -- the preview's `maxHeight={120}`
					w_full = true,
					rounded = "$horizon.radius.field",
					bg = "$horizon.color.panel",
					ui.column(lines),
				},
			}
		end,
	},
}
