-- The editor: a zgx textarea per open file, bound to the file's buffer and
-- coloured by horizon's tokenizer (the one HzCodeEditor and HzCodeBlock
-- use, `@horizon/syntax`), dressed as HzCodeEditor (surface, mono, the
-- caret row, line numbers). HzCodeEditor itself only displays code, so the
-- typing is the textarea's: selection, undo, IME and the clipboard.
--
-- Every open tab keeps its textarea mounted (hidden while another is
-- shown), so each file keeps its caret, scroll and undo history.

local horizon = require("@horizon")
local syntax = require("@horizon/syntax")
local project = require("./project")
local S = require("./state")

-- Font sizes the settings offer, and their tokens (HzCodeEditor's).
local SIZES = {
	[12] = { "$horizon.text.sm.size", "$horizon.shell.editor.line.sm" },
	[13] = { "$horizon.text.base.size", "$horizon.shell.editor.line.base" },
	[14] = { "$horizon.text.md.size", "$horizon.shell.editor.line.md" },
}

local function size(i: number): () -> string
	return function(): string
		local s = SIZES[S.font_size:get()] or SIZES[13]
		return s[i]
	end
end

-- A `highlight` for `language`: each line's tokens as styled byte spans.
-- The state carried to the next line is 1 inside a block comment.
local function highlighter(language: string): (line: string, state: any) -> ({ any }, any)
	return function(line: string, state: any): ({ any }, any)
		local inside = state == 1
		local text = if inside then "/*" .. line else line
		local shift = if inside then 2 else 0
		local spans = {}
		local at = 1
		local last: syntax.Token? = nil
		for _, line_tokens in syntax.highlight(text, language) do
			for _, t in line_tokens.tokens do
				local stop = at + #t.text - 1
				-- Plain text gets its colour too: a highlighted textarea keeps a
				-- line's shape until the line changes, so text without a span
				-- would keep the colour of the theme it was shaped in.
				local from = math.max(at - shift, 1)
				local to = stop - shift
				if to >= from then
					local span: { [any]: any } = { from, to, syntax.COLOR[t.kind or "plain"] }
					if t.kind == "comment" or t.kind == "doc" then
						span.italic = true
					end
					table.insert(spans, span)
				end
				at = stop + 1
				last = t
			end
		end
		local open = last ~= nil
			and (last.kind == "comment" or last.kind == "doc")
			and string.find(last.text, "/*", 1, true) ~= nil
			and string.sub(last.text, -2) ~= "*/"
		return spans, if open then 1 else 0
	end
end

local function editor(id: string): Node
	local file = project.BY_ID[id]
	local buffer = S.buffers[id]
	local ref = ui.ref()
	S.editor_refs[id] = ref
	ui.effect(function()
		buffer:get()
		S.saved:get()
		S.sync_dirty(id)
	end)
	return ui.textarea {
		id = `editor-{id}`,
		ref = ref,
		value = buffer,
		label = `Code editor, {file.name}`,
		hidden = function(): boolean
			return S.active:get() ~= id
		end,
		w_full = true,
		h_full = true,
		grow = 1,
		min_h = 0,
		px = "$horizon.space.10",
		py = "$horizon.space.10",
		rounded = 0,
		-- Flush in the frame's editor area (its glass under window glass).
		bg = horizon.hzDepth.pane_clear("$horizon.color.surface"),
		color = "$horizon.color.fg",
		caret_color = "$horizon.color.fg",
		current_line = "$horizon.color.caret_row",
		font = "$horizon.font.mono",
		text_size = size(1),
		line_height = size(2),
		line_numbers = true,
		tab = "    ",
		overscroll = "contain",
		highlight = highlighter(file.language),
		on_caret = function(line: number, column: number)
			if S.active:peek() == id then
				S.caret:set({ line = line, column = column })
			end
		end,
	}
end

-- The editor area: tabs, the path of the shown file, its editor (or an
-- empty state when every tab is closed).
return ui.component(function(): Node
	return ui.column {
		grow = 1,
		min_h = 0,
		w_full = true,
		horizon.hzContextMenu(
			horizon.HzEditorTabs {
				tabs = S.tabs,
				active = S.active,
				on_close = S.close,
				on_reorder = S.move_tab,
			},
			{
					horizon.HzMenu.item("close", "Close tab", {
						shortcut = "⌘W",
						action = function()
							local id = S.active:peek()
							if id then
								S.close(id)
							end
						end,
					}),
					horizon.HzMenu.item("close-others", "Close other tabs", {
						action = function()
							local keep = S.active:peek()
							for i = S.tabs:len(), 1, -1 do
								local t = S.tabs:peek()[i]
								if t.id ~= keep and not t.is_pinned then
									S.tabs:remove(i)
								end
							end
						end,
					}),
					horizon.HzMenu.separator("sep"),
					horizon.HzMenu.item("left", "Move tab left", {
						shortcut = "⌃⇧PgUp",
						action = function()
							local at = S.tab_index(S.active:peek() or "")
							if at then
								S.move_tab(at, at - 1)
							end
						end,
					}),
					horizon.HzMenu.item("right", "Move tab right", {
						shortcut = "⌃⇧PgDn",
						action = function()
							local at = S.tab_index(S.active:peek() or "")
							if at then
								S.move_tab(at, at + 1)
							end
						end,
					}),
			}
		),
		ui.show(function(): boolean
			return S.active:get() ~= nil
		end, ui.column {
			grow = 1,
			min_h = 0,
			w_full = true,
			ui.switch(S.active, (function()
				local cases = {}
				for _, f in project.FILES do
					local segments = {}
					local parts = string.split(f.path, "/")
					for i, part in parts do
						table.insert(segments, {
							label = part,
							kind = if i == #parts then horizon.HzFileIcon.kind_from_name(part) else "folder",
						})
					end
					cases[f.id] = horizon.HzPathBar { segments = segments }
				end
				return cases
			end)()),
			-- (The row as a state: a tab's dirty dot changing doesn't rebuild,
			-- and so reset, its editor.)
			ui.each(S.tabs, function(t: S.Tab, _i: number, _row: any): Node
				return editor(t.id)
			end, {
				key = function(t: S.Tab): string
					return t.id
				end,
				grow = 1,
				min_h = 0,
				w_full = true,
			}),
		}, horizon.HzEmptyState {
			icon = "fileCode",
			title = "No file open",
			description = "Open a file from the project tree, or press ⌘K.",
		}),
	}
end)
