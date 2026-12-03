-- HzStack and HzInline: horizon-ui's design previews (Stack.tsx: build
-- summary, gaps; Inline.tsx: justify, wrap, icon and label). Web
-- references: tools/references/web_data.tsx.

local horizon = require("@horizon")
local HzStack, HzInline = horizon.HzStack, horizon.HzInline
local control = horizon.control
local icons = horizon.icons

local function text(s: string, step: string, color: string, extra: { [string]: any }?): Node
	local p: { [any]: any } = {
		s,
		literal = true,
		font = "$horizon.font.sans",
		text_size = `$horizon.text.{step}.size`,
		line_height = `$horizon.text.{step}.line`,
		color = color,
	}
	for k, v in extra or {} do
		p[k] = v
	end
	return control.text(p)
end

local function mono(s: string, step: string, color: string): Node
	return text(s, step, color, { font = "$horizon.font.mono" })
end

-- The previews' chip: `bg-hz-inset rounded-hz-chip px-2 py-1 text-hz-sm`.
local function chip(s: string): Node
	return ui.row {
		shrink = 0,
		px = "$horizon.space.8",
		py = "$horizon.space.4",
		rounded = "$horizon.radius.chip",
		bg = "$horizon.color.inset",
		text(s, "sm", "$horizon.color.fg"),
	}
end

local function pad(child: Node): Node
	return ui.column { w_full = true, p = "$horizon.space.16", child }
end

return {
	{
		id = "stack",
		component = "HzStack, HzInline",
		w = 320,
		h = 126,
		bg = "$horizon.color.surface",
		build = function(): Node
			return pad(HzStack {
				gap = 3,
				HzStack {
					gap = 1,
					text("Build #1284", "md", "$horizon.color.fg", { weight = "$horizon.weight.medium" }),
					text("Succeeded in 14s", "xs", "$horizon.color.fg_subtle"),
				},
				HzInline {
					gap = 2,
					justify = "between",
					text("Branch", "sm", "$horizon.color.fg_muted"),
					mono("feature/rate-table", "sm", "$horizon.color.fg"),
				},
				HzInline {
					gap = 2,
					justify = "between",
					text("Tests", "sm", "$horizon.color.fg_muted"),
					mono("42 passed", "sm", "$horizon.color.fg"),
				},
			})
		end,
	},
	{
		id = "stack-gaps",
		component = "HzStack, HzInline",
		w = 379,
		h = 190,
		bg = "$horizon.color.surface",
		build = function(): Node
			local columns = {}
			for _, g in { 1, 3, 6 } do -- hz-literal: the preview's gap steps
				table.insert(columns, HzStack {
					gap = g,
					mono(`gap {g}`, "xs", "$horizon.color.fg_subtle"),
					chip("InvoiceService"),
					chip("RateTable"),
					chip("TaxRule"),
				})
			end
			return pad(HzInline { gap = 6, align = "start", table.unpack(columns) })
		end,
	},
	{
		id = "inline-justify",
		component = "HzInline",
		w = 340,
		h = 216,
		bg = "$horizon.color.canvas",
		build = function(): Node
			local rows = {}
			for _, j in { "start", "center", "end", "between" } do
				table.insert(rows, HzInline {
					gap = 2,
					justify = j :: any,
					p = "$horizon.space.8",
					rounded = "$horizon.radius.field",
					bg = "$horizon.color.surface",
					-- (The preview's inset ring: drawn over, taking no room.)
					border = 1,
					border_over = true,
					border_color = "$horizon.color.line",
					mono(j, "xs", "$horizon.color.fg_subtle"),
					chip("Run"),
				})
			end
			return pad(HzStack { gap = 2, table.unpack(rows) })
		end,
	},
	{
		id = "inline-wrap",
		component = "HzInline",
		w = 260,
		h = 120,
		bg = "$horizon.color.surface",
		build = function(): Node
			local chips = {}
			for _, t in { "billing", "invoices", "rate-table", "tax", "refactor", "tests", "api", "ledger" } do
				table.insert(chips, chip(t))
			end
			return pad(HzInline { gap = 2, wrap = true, table.unpack(chips) })
		end,
	},
	{
		id = "inline-icons",
		component = "HzInline",
		w = 340,
		h = 96,
		bg = "$horizon.color.surface",
		build = function(): Node
			local function line(icon: string, label: string, color: string): Node
				return HzInline {
					gap = 2,
					color = color,
					-- hz-literal: the preview's `size={14}` icons.
					icons.svg(icon :: any, { size = 14 }),
					text(label, "sm", color),
				}
			end
			return pad(HzStack {
				gap = 2,
				line("gitBranch", "feature/rate-table", "$horizon.color.fg"),
				line("success", "42 tests passed", "$horizon.color.success"),
				line("clock", "Updated 2m ago", "$horizon.color.fg_muted"),
			})
		end,
	},
}
