-- The UI sizes (HzTheme `scale`): a subtree's scale, a nested regular
-- restoring regular, a popup carrying its trigger's scale, and the declared
-- size (HzTheme.scale) moving what no subtree scales.

local function boxes(tree: string): { [string]: { x: number, y: number, w: number, h: number } }
	local out = {}
	for id, x, y, w, h in string.gmatch(tree, "#([%w-]+) [^\n]-(%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)") do
		out[id] = { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
	end
	return out
end

local function fixture()
	local app = mount("tests/fixtures/scale.luau")
	app:frames(2)
	expect(app:error()).to_be_nil()
	return app
end

test("a subtree's scale sets its control heights; a nested regular restores them", function()
	local app = fixture()
	local b = boxes(app:tree())
	-- control_md: regular 30, small 26, large 34 (the web's tables).
	expect(b.declared.h).to_be(30)
	expect(b.small.h).to_be(26)
	expect(b.restored.h).to_be(30)
	expect(b.large.h).to_be(34)
end)

test("the declared size moves what no subtree scales, and only that", function()
	local app = fixture()
	app:set_state("size", "large")
	app:frames(2)
	local b = boxes(app:tree())
	expect(b.declared.h).to_be(34)
	expect(b.small.h).to_be(26)
	expect(b.restored.h).to_be(30)
	app:set_state("size", "small")
	app:frames(2)
	expect(boxes(app:tree()).declared.h).to_be(26)
end)

test("a menu opened in a small subtree is small: rows list_row 28, tray padding 4", function()
	local app = fixture()
	app:click("#menu-trigger")
	app:frames(3)
	local b = boxes(app:tree())
	expect(b["menu-row-copy"].h).to_be(28)
	expect(b["menu-row-cut"].y - b["menu-row-copy"].y).to_be(28)
	expect(b["menu-row-copy"].x - b["menu-trigger"].x).to_be(4)
end)
