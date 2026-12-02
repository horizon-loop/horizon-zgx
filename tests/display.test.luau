-- The display components (ZgxDisplay): HzBadge, HzAvatar, HzAvatarStack,
-- HzFileIcon, HzStatusPill, HzResourceChip, HzAttachmentChip, HzProgressBar,
-- HzStat, HzDeltaPill, HzSparkline, HzCaret: sizes from the tokens, what
-- they name for assistive technology, what they compute.

local function boxes(tree: string): { [string]: { x: number, y: number, w: number, h: number } }
	local out = {}
	for id, x, y, w, h in string.gmatch(tree, "#([%w-]+) [^\n]-(%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)") do
		out[id] = { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
	end
	return out
end

local FIXTURE = "tests/fixtures/display.luau"

test("badges are 22 tall at md and 16 at sm", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	local b = boxes(app:tree())
	expect(b["badge-md"].h).to_be(22)
	expect(b["badge-sm"].h).to_be(16)
	expect(b["badge-outline"].h).to_be(22)
end)

test("an avatar is its size, named by its name; a stack shows max and +N", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["avatar-16"].w).to_be(16)
	expect(b["avatar-32"].h).to_be(32)
	expect(app:has('role:img "Grace Hopper"')).to_be(true)
	expect(app:has('"GH"')).to_be(true)
	expect(app:has('role:img "2 more"')).to_be(true)
	expect(app:has('"+2"')).to_be(true)
	expect(app:has('role:img "Edsger Dijkstra"')).to_be(false)
	-- Three 24s and the chip, each after the first pulled 6 over the one before.
	expect(b["stack"].w).to_be(24 * 4 - 6 * 3)
end)

test("file kinds and initials are the web's fileKindFromName and initials", function()
	local app = mount(FIXTURE)
	expect(app:has('"tsx kotlin docker lock lock git env file file AL PS CL JS"')).to_be(true)
end)

test("a monogram badge is 15 square; a glyph takes its size", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["icon-kotlin"].w).to_be(15)
	expect(b["icon-kotlin"].h).to_be(15)
	expect(b["icon-folder"].w).to_be(14)
	expect(b["icon-file"].w).to_be(16)
	expect(app:has('"KT"')).to_be(true)
end)

test("a status pill is a 34 tall status, its text in caps", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["pill"].h).to_be(34)
	expect(app:has('role:status "Synced · 2m ago"')).to_be(true)
	expect(app:has('"SYNCED · 2M AGO"')).to_be(true)
end)

test("a resource chip is a button with an action, not without; disabled does nothing", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["chip-static"].h).to_be(24)
	expect(app:has('"PS"')).to_be(true)
	expect(app:has('role:button "payments-service"')).to_be(false)
	app:click('role:button "horizon-ui"')
	expect(app:state("opened")).to_be(1)
	app:click('role:button "Off"')
	expect(app:state("opened")).to_be(1)
end)

test("an attachment chip shows compact tokens, caps its width and removes", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["att"].h).to_be(24)
	expect(app:has('"1.2k"')).to_be(true)
	expect(b["att-remove"].w).to_be(224)
	app:click('role:button "Remove a-very-long-file-name-that-will-not-fit-the-chip.json"')
	expect(app:state("removed")).to_be(1)
end)

test("a delta pill prints the percent with an arrow by its sign", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["delta"].h).to_be(20)
	expect(app:has('role:img "1.2k up 12.4%"')).to_be(true)
	expect(app:has('role:img "0.0%"')).to_be(true)
	-- JS toFixed rounds 4.25 up.
	expect(app:has('role:img "down 4.3%"')).to_be(true)
end)

test("a progress bar's fill follows its value and eases to a new one", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["bar"].w).to_be(240)
	expect(b["bar"].h).to_be(4)
	expect(b["bar-busy"].h).to_be(2)
	expect(app:has('role:img "Upload, 50 percent"')).to_be(true)
	app:set_state("done", 60)
	app:frames(30)
	expect(app:has('role:img "Upload, 100 percent"')).to_be(true)
	app:set_state("busy", true)
	app:frames(2)
	expect(app:has('role:img "Progress, in progress"')).to_be(true)
end)

test("a stat stacks its label, value and full-width trend", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(app:has('"TOKENS TODAY"')).to_be(true)
	expect(app:has('"184,203"')).to_be(true)
	expect(app:has('role:img "up 8.1%"')).to_be(true)
	expect(b["stat"].w).to_be(240)
end)

test("a sparkline is 120 by 32, or as wide as its parent", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["spark"].w).to_be(120)
	expect(b["spark"].h).to_be(32)
	expect(b["spark-fill"].w).to_be(240)
	app:set_state("series", { 1, 2, 3 })
	app:frames(60)
	expect(app:error()).to_be_nil()
end)

test("the caret is a 2-wide line box of its text, 2 after it, level with it", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["caret"].w).to_be(2)
	expect(b["caret"].h).to_be(20)
	expect(b["caret"].y).to_be(b["streamed"].y)
	expect(b["caret"].x).to_be(b["streamed"].x + b["streamed"].w + 2)
end)
