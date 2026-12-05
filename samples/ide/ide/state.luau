-- The IDE's state, one place for every panel: open tabs and their buffers,
-- the tool windows, the caret, the run, the review, the overlays and the
-- settings. `ui.state` survives a reload; the settings persist across runs.

local project = require("./project")

export type Tab = { id: string, label: string, kind: string?, is_dirty: boolean?, is_pinned: boolean?, is_preview: boolean? }

local S = {}

local function tab(id: string, extra: { [string]: any }?): Tab
	local t: { [string]: any } = { id = id, label = project.BY_ID[id].name }
	for k, v in extra or {} do
		t[k] = v
	end
	return t :: Tab
end

-- Editor: tabs, the active one, each file's buffer and what was last saved.
S.tabs = ui.state("tabs", {
	tab("invoice"),
	tab("rates"),
	tab("rates-json", { is_preview = true }),
	tab("readme", { is_pinned = true }),
} :: { Tab })
S.active = ui.state("active", "invoice" :: string?)
S.buffers = {} :: { [string]: any }
for _, f in project.FILES do
	S.buffers[f.id] = ui.state(`buffer.{f.id}`, f.text)
end
S.saved = ui.state("saved", {} :: { [string]: string })
S.caret = ui.state("caret", { line = 1, column = 1 })
S.selected_file = ui.state("tree.selected", "invoice" :: string?)
S.expanded = ui.state("tree.expanded", project.EXPANDED)

-- The frame: which tool windows are open, and their sizes.
S.tool_windows = ui.state("tool_windows", {
	left_open = true,
	right_open = true,
	bottom_open = true,
	bottom_tool = "console",
})
S.left_width = ui.state("left_width", 240)
S.right_width = ui.state("right_width", 460)
S.bottom_height = ui.state("bottom_height", 200)

S.bottom_tab = ui.state("bottom.tab", "console")

-- The run (title bar's run widget, the console; ./run).
S.run_status = ui.state("run.status", "idle")
S.run_config = ui.state("run.config", "InvoiceServiceTest")
S.terminal = ui.state("terminal", project.TERMINAL)

-- Apollo's change under review.
S.diff = ui.state("diff", project.DIFF)
S.review_open = ui.state("review.open", false)

-- Overlays.
S.palette_open = ui.state("palette.open", false)
S.palette_query = ui.state("palette.query", "")
S.settings_open = ui.state("settings.open", false)

-- Settings (persisted): the theme, glass panels (horizon's prototype, on
-- here to compare), the editor's type size, Apollo's model and pace.
S.theme = ui.persist("settings.theme", "system")
S.glass = ui.persist("settings.glass", true)
-- Window glass: the window's own surfaces translucent over its glass.
S.window_glass = ui.persist("settings.window_glass", true)
S.font_size = ui.persist("settings.font_size", 13)
S.agent_speed = ui.persist("settings.agent_speed", 1)
S.model = ui.persist("settings.model", "Apollo Balanced")
-- The glass controls (ide/glass_bar.luau): shown (hidden at first: ⌥⌘G),
-- folded to one line.
S.glass_bar = ui.persist("glass_bar.open", false)
S.glass_bar_folded = ui.persist("glass_bar.folded", false)

function S.toggle_glass_bar()
	S.glass_bar:set(not S.glass_bar:peek())
end

-- Each open file's editor element (its ref), for revealing a line.
S.editor_refs = {} :: { [string]: any }

-- Opens or closes a tool window (`left_open`, `right_open`, `bottom_open`).
function S.toggle(panel: string)
	S.tool_windows:set_key(panel, not S.tool_windows:peek()[panel])
end

-- Dark to light and back (from the system's, the other one).
function S.toggle_theme()
	local dark = ui.theme.kind() ~= "light"
	S.theme:set(if dark then "light" else "dark")
end

-- The tab list's index of `id`, or nil.
function S.tab_index(id: string): number?
	for i, t in S.tabs:peek() do
		if t.id == id then
			return i
		end
	end
	return nil
end

-- Opens file `id` in a tab and shows it. `preview`: the tree's single click,
-- an italic tab the next preview replaces (a double click keeps it).
function S.open(id: string, preview: boolean?)
	if not project.BY_ID[id] then
		return
	end
	ui.batch(function()
		local at = S.tab_index(id)
		if at then
			if not preview and S.tabs:peek()[at].is_preview then
				S.tabs:set_key({ at, "is_preview" }, nil)
			end
		else
			local entry = tab(id, if preview then { is_preview = true } else nil)
			local replaced = false
			if preview then
				for i, t in S.tabs:peek() do
					if t.is_preview and not t.is_dirty then
						S.tabs:set_key(i, entry)
						replaced = true
						break
					end
				end
			end
			if not replaced then
				S.tabs:push(entry)
			end
		end
		S.active:set(id)
	end)
end

-- Closes tab `id`; the active tab moves to its neighbour.
function S.close(id: string)
	local at = S.tab_index(id)
	if not at then
		return
	end
	ui.batch(function()
		local list = S.tabs:peek()
		if S.active:peek() == id then
			local next = list[at + 1] or list[at - 1]
			S.active:set(if next then next.id else nil)
		end
		S.tabs:remove(at)
	end)
end

-- Moves tab `from` to position `to` (both from 1).
function S.move_tab(from: number, to: number)
	local n = S.tabs:len()
	if from == to or from < 1 or to < 1 or from > n or to > n then
		return
	end
	ui.batch(function()
		local item = S.tabs:remove(from)
		S.tabs:insert(to, item)
	end)
end

-- Whether file `id`'s buffer differs from what was last saved (or opened).
function S.is_dirty(id: string): boolean
	local saved = S.saved:peek()[id] or project.BY_ID[id].text
	return S.buffers[id]:peek() ~= saved
end

-- Keeps tab `id`'s dirty dot in step with its buffer.
function S.sync_dirty(id: string)
	local at = S.tab_index(id)
	if not at then
		return
	end
	local dirty = S.is_dirty(id)
	if (S.tabs:peek()[at].is_dirty == true) ~= dirty then
		S.tabs:set_key({ at, "is_dirty" }, if dirty then true else nil)
		-- An edited preview becomes a regular tab.
		if dirty and S.tabs:peek()[at].is_preview then
			S.tabs:set_key({ at, "is_preview" }, nil)
		end
	end
end

-- Saves file `id` (the active one by default).
function S.save(id: string?)
	local target = id or S.active:peek()
	if not target then
		return
	end
	S.saved:set_key(target, S.buffers[target]:peek())
	S.sync_dirty(target)
end

return S
