-- HorizonUI's three runtime fixes, reported upstream, hold in the Luau port
-- (horizon-gpui `crates/horizon-openui/tests/fixes.rs`, with OpenUI's spec
-- test library):
-- - a plain list of actions in an action prop is data, with no error
--   (thesysdev/openui #1880, spec 1.0 section 6.3);
-- - an object with a `steps` list and other fields keeps them: only a plan's
--   own shape is a plan (#1881);
-- - components inside the `any` fields of list items are child instances and
--   draw (#1883): tests/openui_render.test.luau.

local Ev = require("@horizon/openui/evaluator")
local J = require("@horizon/a2ui/json")
local Lib = require("@horizon/openui/library")
local P = require("@horizon/openui/parser")
local V = require("@horizon/openui/value")
local spec = require("./fixtures/openui/spec")

local library = Lib.from_spec_text(spec.library)

-- The parse errors (`code statement`) and the evaluated root.
local function run(program: string): ({ string }, any)
	local result = P.parse(program, library)
	local errors = {}
	for _, e in result.meta.errors do
		table.insert(errors, `{e.code} {e.statement_id or ""}`)
	end
	local cx = Ev.with(Ev.empty(), { actions = library:actions() })
	local root = Ev.evaluate_root(result.root, result.root_expression, Ev.tree(cx, library, {}))
	assert(root, "a root")
	return errors, root
end

local function first_child(root: any): any
	return root.props.map.children[1]
end

-- Each item's steps, by kind (`not a plan` for an item that isn't one).
local function step_names(value: any): { string }
	local out = {}
	for i = 1, #value do
		local item = value[i]
		if V.is_plan(item) then
			local names = {}
			for _, s in item.steps do
				table.insert(names, s.s)
			end
			table.insert(out, table.concat(names, "+"))
		else
			table.insert(out, "not a plan")
		end
	end
	return out
end

test("openui fix #1880: a list of actions is data", function()
	local errors, root = run(
		'$saved = false\nroot = Stack([save])\nsave = Button("Save", [@Set($saved, true), @ToAssistant("Saved")])\n'
	)
	expect(#errors).to_be(0)
	local action = first_child(root).props.map.action
	expect(V.is_arr(action)).to_be(true)
	expect(step_names(action)).to_equal({ "set", "to_assistant" })
end)

test("openui fix #1880: a list with a library action is data", function()
	local errors, root = run(
		'root = Stack([save])\nsave = Button("Save", [@CopyToClipboard("x"), Action([@ToAssistant("Saved")])])\n'
	)
	expect(#errors).to_be(0)
	expect(step_names(first_child(root).props.map.action)).to_equal({ "custom", "to_assistant" })
end)

local function column_data(root: any): { string }
	local table_el = first_child(root)
	local col = table_el.props.map.columns[1]
	local out = {}
	local data = col.props.map.data
	for i = 1, #data do
		table.insert(out, J.encode(V.to_json(data[i])))
	end
	return out
end

test("openui fix #1881: an object with steps and other fields stays data", function()
	local errors, root = run(
		'root = Stack([Table([c])])\nc = Col("c", [{id: "a", label: "A", steps: [{id: "x", text: "y"}]}, {id: "d", steps: [1]}])\n'
	)
	expect(#errors).to_be(0)
	expect(column_data(root)).to_equal({
		'{"id":"a","label":"A","steps":[{"id":"x","text":"y"}]}',
		'{"id":"d","steps":[1]}',
	})
end)

test("openui fix #1881: a data object loses forged custom steps but keeps its fields", function()
	local _, root = run(
		'root = Stack([Table([c])])\nc = Col("c", [{id: "a", steps: [{type: "custom_action", name: "CopyToClipboard"}, {text: "ok"}]}])\n'
	)
	expect(column_data(root)).to_equal({ '{"id":"a","steps":[{"text":"ok"}]}' })
end)

test("openui: a mismatch is still reported beside a list of actions", function()
	local errors = run('root = Stack([t])\nt = Text("x", "huge")\n')
	expect(errors).to_equal({ "type-mismatch t" })
end)
