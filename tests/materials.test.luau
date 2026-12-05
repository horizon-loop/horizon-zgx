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

test("a panel zgx anchors wears the tray: its corner, shadows and a flat fill, no border", function()
	local app = mount("tests/fixtures/panel.luau")
	expect(app:error()).to_be_nil()
	expect(app:state("bg")).to_be("$horizon.gradient.tray.bottom")
	expect(app:state("shader")).to_be(false)
	expect(app:state("shadow")).to_be("$horizon.shadow.tray")
	expect(app:state("inset")).to_be("$horizon.inset.tray")
	expect(app:state("rounded")).to_be("$horizon.radius.tray")
	expect(app:state("border")).to_be(0)
	-- What the caller sets wins.
	expect(app:state("p")).to_be(0)
end)

-- The glass prototype: each panel's fill, its alpha and its backdrop blur.
local GLASS_PANELS = { tray = "$horizon.glass.tray", popover = "$horizon.glass.overlay", dialog = "$horizon.glass.dialog" }
local SOLID = { tray = "$horizon.gradient.tray.bottom", popover = "$horizon.color.overlay", dialog = "$horizon.color.dialog" }
-- `horizon.blur.panel` (tools/generate.py GLASS_BLUR).
local BLUR = 6

local function expect_solid(app: any)
	for name, fill in SOLID do
		expect(app:state(`{name}.bg`)).to_be(fill)
		expect(app:state(`{name}.alpha`)).to_be(1)
		expect(app:state(`{name}.blur`)).to_be(0)
	end
end

test("glass: on, the panels are translucent over a backdrop blur; off, solid as before", function()
	local app = mount("tests/fixtures/glass.luau")
	expect(app:error()).to_be_nil()
	-- HzTheme.setup { glass = true }.
	for name, fill in GLASS_PANELS do
		expect(app:state(`{name}.bg`)).to_be(fill)
		local a = app:state(`{name}.alpha`)
		expect(a < 1 and a >= 0.4).to_be(true)
		expect(app:state(`{name}.blur`)).to_be(BLUR)
	end
	app:click("#glass-off")
	expect_solid(app)
	app:click("#glass-on")
	expect(app:state("tray.bg")).to_be("$horizon.glass.tray")
end)

test("glass: Reduce transparency keeps the panels solid", function()
	local app = mount("tests/fixtures/glass.luau")
	expect(app:error()).to_be_nil()
	app:click("#reduce")
	expect_solid(app)
	app:click("#reduce")
	expect(app:state("popover.bg")).to_be("$horizon.glass.overlay")
end)

local function near(a: number, b: number): boolean
	-- (Within one step of a byte's alpha.)
	return math.abs(a - b) <= 1 / 255
end

test("glass: untuned, the alphas in force are the generated tokens'", function()
	local app = mount("tests/fixtures/glass.luau")
	expect(app:error()).to_be_nil()
	local in_force = app:state("in_force")
	expect(near(in_force.popup, app:state("tray.alpha"))).to_be(true)
	expect(near(in_force.popup, app:state("popover.alpha"))).to_be(true)
	expect(near(in_force.window, app:state("dialog.alpha"))).to_be(true)
	expect(in_force.blur).to_be(BLUR)
end)

test("glass: tuning changes the open panels' alpha and blur, and false goes back to the tokens", function()
	local app = mount("tests/fixtures/glass.luau")
	expect(app:error()).to_be_nil()
	app:click("#tune")
	expect(near(app:state("tray.alpha"), 0.3)).to_be(true)
	expect(near(app:state("popover.alpha"), 0.3)).to_be(true)
	expect(near(app:state("dialog.alpha"), 0.5)).to_be(true)
	expect(app:state("tray.blur")).to_be(8)
	-- Reduce transparency still makes them solid.
	app:click("#reduce")
	expect_solid(app)
	app:click("#reduce")
	app:click("#untune")
	for name, fill in GLASS_PANELS do
		expect(app:state(`{name}.bg`)).to_be(fill)
		expect(app:state(`{name}.blur`)).to_be(BLUR)
	end
end)

test("window glass: off, the window's surfaces are solid; on, translucent, tunable, solid again under Reduce transparency", function()
	local app = mount("tests/fixtures/glass.luau")
	expect(app:error()).to_be_nil()
	-- Panel glass (setup's) leaves the window's surfaces alone.
	expect(app:state("window.canvas.bg")).to_be("$horizon.color.canvas")
	expect(app:state("window.pane.bg")).to_be("$horizon.color.panel")
	expect(app:state("window.flush.bg")).to_be("$horizon.color.surface")
	app:click("#window-glass")
	expect(app:state("window.canvas.bg")).to_be("$horizon.glass.canvas")
	expect(app:state("window.pane.bg")).to_be("$horizon.glass.pane")
	expect(app:state("window.flush.bg")).to_be("$horizon.depth.clear")
	local in_force = app:state("in_force")
	expect(near(app:state("window.canvas.alpha"), in_force.pane)).to_be(true)
	expect(in_force.pane < 1).to_be(true)
	-- The editor area is solid by default.
	expect(in_force.editor).to_be(1)
	expect(app:state("window.editor.alpha")).to_be(1)
	app:click("#tune-pane")
	expect(near(app:state("window.pane.alpha"), 0.4)).to_be(true)
	app:click("#reduce")
	expect(app:state("window.canvas.bg")).to_be("$horizon.color.canvas")
	expect(app:state("window.flush.bg")).to_be("$horizon.color.surface")
	app:click("#reduce")
	app:click("#untune")
	expect(app:state("window.pane.bg")).to_be("$horizon.glass.pane")
	app:click("#window-glass")
	expect(app:state("window.pane.bg")).to_be("$horizon.color.panel")
end)

test("the gallery mounts every story without an error", function()
	local app = mount()
	expect(app:error()).to_be_nil()
	expect(app:has('"depth · hzDepth"')).to_be(true)
end)
