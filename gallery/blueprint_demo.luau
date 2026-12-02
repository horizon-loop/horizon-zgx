-- HzBlueprint's specimens' data: horizon-ui's `DEMO_BLUEPRINT`
-- (components/ai/fixtures.ts), the diagram the web Blueprint previews, and
-- horizon-gpui's `release_blueprint` (kitchensink fixtures.rs), the
-- "your own diagram" story's. Shared by gallery/stories/blueprint.luau and
-- tests/fixtures/blueprint.luau.

local M = {}

M.DEMO = {
	title = "How a reply reaches the screen",
	groups = {
		{ id = "host", label = "Agent host" },
		{ id = "client", label = "Client app" },
		{ id = "renderer", label = "Renderer", parent = "client" },
	},
	nodes = {
		{ id = "model", label = "Model", detail = "tool use", kind = "agent", group = "host" },
		{ id = "sdk", label = "A2UI SDK", detail = "catalog", kind = "service", group = "host" },
		{ id = "tools", label = "Tool server", detail = "MCP", kind = "external" },
		{ id = "stream", label = "SSE stream", detail = "JSONL", kind = "stream" },
		{ id = "processor", label = "Processor", detail = "messages", kind = "function", group = "renderer" },
		{ id = "registry", label = "Registry", detail = "by type", kind = "service", group = "renderer" },
		{ id = "data", label = "Data model", detail = "bindings", kind = "store", group = "client" },
		{ id = "views", label = "HorizonUI", detail = "67 views", kind = "library", group = "client" },
	},
	edges = {
		{ from = "model", to = "sdk", label = "emit()" },
		{ from = "sdk", to = "stream", label = "JSONL" },
		{ from = "model", to = "tools", label = "call", kind = "async" },
		{ from = "stream", to = "processor", label = "createSurface" },
		{ from = "processor", to = "registry", label = "type" },
		{ from = "registry", to = "views", label = "Question", kind = "dependency" },
		{ from = "processor", to = "data", label = "update" },
		{ from = "data", to = "stream", label = "userAction", kind = "async" },
	},
	flows = {
		{
			id = "render",
			label = "Render a reply",
			steps = {
				{
					from = "model",
					to = "sdk",
					text = "The model answers with a tool call; the SDK turns it into A2UI messages.",
				},
				{ from = "sdk", to = "stream", text = "The SDK writes the messages to the stream, one JSON line each." },
				{
					from = "stream",
					to = "processor",
					text = "The processor takes the stream's message and opens a surface.",
				},
				{ from = "processor", to = "registry", text = "The registry finds each component's view by its type." },
				{ from = "registry", to = "views", text = "HorizonUI draws the Question with its own view." },
			},
		},
		{
			id = "answer",
			label = "Send an answer",
			steps = {
				{
					from = "processor",
					to = "data",
					text = "The user's pick is written to the bound path in the data model.",
				},
				{
					from = "data",
					to = "stream",
					text = "The action goes back up the stream with the answer in its context.",
				},
			},
		},
	},
}

M.RELEASE = {
	title = "From push to release",
	groups = { { id = "ci", label = "CI runner" }, { id = "cloud", label = "Cloud" } },
	nodes = {
		{ id = "push", label = "Git push", detail = "main", kind = "external" },
		{ id = "agent", label = "Review agent", detail = "reads the diff", kind = "agent", group = "ci" },
		{ id = "tests", label = "Test suite", detail = "./build test", kind = "function", group = "ci" },
		{ id = "queue", label = "Deploy queue", detail = "FIFO", kind = "stream", group = "cloud" },
		{ id = "db", label = "Releases", detail = "Postgres", kind = "store", group = "cloud" },
	},
	edges = {
		{ from = "push", to = "agent", label = "webhook", kind = "async" },
		{ from = "agent", to = "tests", label = "run" },
		{ from = "tests", to = "queue", label = "enqueue" },
		{ from = "queue", to = "db", label = "record", kind = "dependency" },
	},
	flows = {
		{
			id = "release",
			label = "Ship a release",
			steps = {
				{ from = "push", to = "agent", text = "A push wakes the review agent." },
				{ from = "agent", to = "tests", text = "The agent runs the tests on the change." },
				{ from = "tests", to = "queue", text = "A green run queues the deploy." },
			},
		},
	},
}

return M
