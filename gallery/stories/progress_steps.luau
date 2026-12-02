-- HzProgressSteps: horizon-ui's demo build across (two done, one running,
-- one waiting), and a deploy down the side with descriptions and a failed
-- step. Web reference: tools/references/stories.tsx `progress-steps`,
-- `progress-steps-vertical`.

local horizon = require("@horizon")

return {
	{
		id = "progress-steps",
		component = "HzProgressSteps",
		w = 560,
		h = 88,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				horizon.HzProgressSteps {
					steps = {
						{ id = "deps", label = "Resolve dependencies", status = "done" },
						{ id = "compile", label = "Compile", status = "done" },
						{ id = "test", label = "Run tests", status = "active" },
						{ id = "package", label = "Package", status = "pending" },
					},
				},
			}
		end,
	},
	{
		id = "progress-steps-vertical",
		component = "HzProgressSteps",
		w = 320,
		h = 240,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				horizon.HzProgressSteps {
					orientation = "vertical",
					steps = {
						{ id = "build", label = "Build image", description = "2 min 14 s", status = "done" },
						{ id = "push", label = "Push to registry", description = "38 s", status = "done" },
						{ id = "migrate", label = "Run migrations", description = "Lock timeout on users", status = "error" },
						{ id = "deploy", label = "Deploy", status = "pending" },
					},
				},
			}
		end,
	},
}
