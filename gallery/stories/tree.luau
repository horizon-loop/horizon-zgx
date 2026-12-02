-- HzTree: the web's demo project (its nodes, open folders and selected
-- file) with the hover highlight pinned on a row; and a flat list of search
-- hits with icons and guides off, matches emphasised, meta and a badge, the
-- selection inactive. Web references: tools/references/stories.tsx `tree`,
-- `tree-flat`.

local horizon = require("@horizon")

local P = "kotlin-service/src/main/kotlin/com/horizonloop/billing"

-- The web's `DEFAULT_NODES` (native `HzTreeNode.demo`).
local DEMO = {
	{
		id = "kotlin-service",
		label = "kotlin-service",
		kind = "module",
		children = {
			{
				id = "kotlin-service/src",
				label = "src",
				kind = "folder",
				children = {
					{
						id = "kotlin-service/src/main",
						label = "main",
						kind = "folder",
						children = {
							{
								id = "kotlin-service/src/main/kotlin",
								label = "kotlin",
								kind = "source-folder",
								children = {
									{ id = `{P}/Application.kt`, label = "Application.kt", kind = "kotlin" },
									{ id = `{P}/InvoiceService.kt`, label = "InvoiceService.kt", kind = "kotlin", status = "modified" },
									{ id = `{P}/PaymentGateway.kt`, label = "PaymentGateway.kt", kind = "kotlin", status = "added" },
									{ id = `{P}/LegacyClient.kt`, label = "LegacyClient.kt", kind = "kotlin", status = "deleted" },
								},
							},
							{
								id = "kotlin-service/src/main/resources",
								label = "resources",
								kind = "resources",
								children = {
									{
										id = "kotlin-service/src/main/resources/application.yaml",
										label = "application.yaml",
										kind = "yaml",
									},
								},
							},
						},
					},
					{
						id = "kotlin-service/src/test",
						label = "test",
						kind = "test-folder",
						children = {
							{
								id = "kotlin-service/src/test/InvoiceServiceTest.kt",
								label = "InvoiceServiceTest.kt",
								kind = "kotlin",
								status = "conflict",
							},
						},
					},
				},
			},
			{
				id = "kotlin-service/build",
				label = "build",
				kind = "folder",
				status = "ignored",
				children = { { id = "kotlin-service/build/classes", label = "classes", kind = "folder" } },
			},
			{ id = "kotlin-service/build.config", label = "build.config", kind = "config" },
			{ id = "kotlin-service/README.md", label = "README.md", kind = "md" },
		},
	},
}

-- The web's `DEFAULT_EXPANDED`.
local OPEN = {
	"kotlin-service",
	"kotlin-service/src",
	"kotlin-service/src/main",
	"kotlin-service/src/main/kotlin",
	"kotlin-service/src/main/resources",
}

local HITS = {
	{ id = "invoice", label = "InvoiceService.kt", meta = "billing", label_matches = { { 1, 7 } } },
	{ id = "invoice-test", label = "InvoiceServiceTest.kt", meta = "test", label_matches = { { 1, 7 } } },
	{ id = "invoices", label = "invoices.sql", meta = "db", badge = "3", label_matches = { { 1, 7 } } },
	{ id = "legacy", label = "LegacyInvoice.kt", status = "deleted", label_matches = { { 7, 13 } } },
	{ id = "archived", label = "InvoiceArchive.kt", disabled = true, label_matches = { { 1, 7 } } },
}

return {
	{
		id = "tree",
		component = "HzTree",
		w = 280,
		h = 376,
		bg = "$horizon.color.surface",
		build = function(): Node
			return horizon.HzTree {
				nodes = DEMO,
				default_expanded = OPEN,
				default_selected = `{P}/InvoiceService.kt`,
				highlighted = `{P}/PaymentGateway.kt`,
			}
		end,
	},
	{
		id = "tree-flat",
		component = "HzTree",
		w = 280,
		h = 146,
		bg = "$horizon.color.surface",
		build = function(): Node
			return horizon.HzTree {
				nodes = HITS,
				default_selected = "invoice-test",
				focused = false,
				shows_icons = false,
				indent_guides = false,
				label = "Results",
			}
		end,
	},
}
