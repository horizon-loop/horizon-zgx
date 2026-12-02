-- HzTheme and hzDepth: the tokens resolve to Horizon's desktop sizes, a box
-- holding controls insets them evenly, and the gallery mounts clean.

-- `@<n> #id x,y wxh` lines of `app:tree()`, by id.
local function boxes(tree: string): { [string]: { x: number, y: number, w: number, h: number } }
	local out = {}
	for id, x, y, w, h in string.gmatch(tree, "#([%w-]+) (%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)") do
		out[id] = { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
	end
	return out
end

test("a keycap is the key size and its tray insets it evenly", function()
	local app = mount("tests/fixtures/depth.luau")
	expect(app:error()).to_be_nil()
	local b = boxes(app:tree())
	-- --spacing-hz-key is 40, the tray's padding 8 (space.8).
	expect(b.key.w).to_be(40)
	expect(b.key.h).to_be(40)
	expect(b.key.x - b.tray.x).to_be(8)
	expect(b.key.y - b.tray.y).to_be(8)
	-- Pressed sinks one point (tactile.css translateY(1px)).
	expect(b["key-down"].y - b.key.y).to_be(1)
	local right = b.tray.x + b.tray.w - (b["key-down"].x + b["key-down"].w)
	expect(right).to_be(8)
end)

test("the gallery mounts every story without an error", function()
	local app = mount()
	expect(app:error()).to_be_nil()
	expect(app:has('"depth · hzDepth"')).to_be(true)
end)
