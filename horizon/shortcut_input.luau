-- HzShortcutInput: records a keyboard shortcut and shows it as HzKbd
-- keycaps (web: horizon-ui `ShortcutInput`, components/inputs/
-- ShortcutInput.tsx; no desktop or native counterpart).
--
--   local keys = ui.state("palette_keys", { "⌘", "⇧", "P" })
--   HzShortcutInput { keys = keys }
--
-- The field well (`size.field` tall, at least `horizon.shortcut.min_w`
-- wide), focusable and read-only (role textbox): the keys as md keycaps, or
-- the `placeholder` ("Not set") in fg_subtle. Focused, it records: "Press
-- keys…" in fg_muted while empty, the modifiers held (⌘ ⌥ ⌃ ⇧, in that order)
-- as they go down, and a key pressed with them sets `keys` to the modifiers
-- and the physical key (Option+P records P, not π); an accent ring pulses
-- out from the well (at rest under reduced motion or `horizon.static`).
-- Backspace alone clears it, Escape alone ends recording (focus leaves),
-- Tab moves on. `keys` is a list state it writes (or a list it keeps).

local HzKbd = require("@self/kbd")
local control = require("@self/control")
local well = require("@self/well")

export type Props = {
	keys: any?,
	placeholder: string?,
	disabled: any?,
	validation: any?,
	label: string?,
	id: string?,
}

-- Keys named by a glyph or word (web NAMED), by `e.key`.
local NAMED = {
	[" "] = "Space",
	ArrowUp = "↑",
	ArrowDown = "↓",
	ArrowLeft = "←",
	ArrowRight = "→",
	Enter = "↵",
	Tab = "⇥",
	Delete = "⌦",
}

-- Punctuation by physical key (web PUNCT), by `e.code`.
local PUNCT = {
	Comma = ",",
	Period = ".",
	Slash = "/",
	BracketLeft = "[",
	BracketRight = "]",
	Semicolon = ";",
	Quote = "'",
	Backquote = "`",
	Minus = "-",
	Equal = "=",
	Backslash = "\\",
}

-- The physical key's label, not the modified character (web `keyLabel`).
local function key_label(key: string, code: string?): string
	if code then
		local letter = string.match(code, "^Key(%u)$")
		if letter then
			return letter
		end
		local digit = string.match(code, "^Digit(%d)$")
		if digit then
			return digit
		end
		if PUNCT[code] then
			return PUNCT[code]
		end
	end
	return NAMED[key] or (if utf8.len(key) == 1 then string.upper(key) else key)
end

-- The modifiers held, in the web's order: ⌘ ⌥ ⌃ ⇧.
local function modifiers(meta: boolean, alt: boolean, ctrl: boolean, shift: boolean): { string }
	local out = {}
	if meta then
		table.insert(out, "⌘")
	end
	if alt then
		table.insert(out, "⌥")
	end
	if ctrl then
		table.insert(out, "⌃")
	end
	if shift then
		table.insert(out, "⇧")
	end
	return out
end

-- hz-literal: the recording pulse (motion.css hz-ring-pulse: a 0 to 6
-- spread fading out over 1.6 s), literals there too.
local PULSE_SPREAD = 6
local PULSE_MS = 1600

local HzShortcutInput = ui.component(function(props: Props): Node
	local keys = control.binding(props.keys, {})
	local placeholder = props.placeholder or "Not set"
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	-- A combination just recorded: held modifiers don't show over it until
	-- a key comes up (web `setHeld([])`, then `onKeyUp`).
	local latched = ui.use_state(false)
	local box = ui.ref()
	local ctx = well.context()
	local still = ui.use_context("horizon.static", false) or ui.prefers.reduced_motion:peek()
	local function is_disabled(): boolean
		return control.value(props.disabled) == true
	end
	-- The modifiers held while recording (`ui.modifiers` is read only once
	-- focused, so an unfocused input tracks nothing).
	local function held(): { string }
		if not focused:get() or latched:get() then
			return {}
		end
		local m = ui.modifiers
		return modifiers(m.meta:get(), m.alt:get(), m.control:get(), m.shift:get())
	end
	local function shown(): { string }
		local h = held()
		return if #h > 0 then h else keys:get()
	end

	-- The pulse: an accent ring spreading 6 out from behind the well and
	-- fading, again and again, while recording (three loops in step, eased in
	-- Rust: no script runs for it).
	local function pulse(): Node
		local ease = ui.theme.get("horizon.ease.out") :: string
		-- hz-literal: the spread grows both sides, a count.
		local w, h = box.width or 0, box.height or 0
		local grow_x = if w > 0 then (w + 2 * PULSE_SPREAD) / w else 1
		local grow_y = if h > 0 then (h + 2 * PULSE_SPREAD) / h else 1
		return ui.div {
			absolute = true,
			left = 0,
			top = 0,
			right = 0,
			bottom = 0,
			aria_hidden = true,
			pointer_events = "none",
			rounded = "$horizon.radius.field",
			bg = "$horizon.depth.pulse_accent",
			scale_x = ui.loop { from = 1, to = grow_x, duration = PULSE_MS, ease = ease, yoyo = false },
			scale_y = ui.loop { from = 1, to = grow_y, duration = PULSE_MS, ease = ease, yoyo = false },
			opacity = ui.loop { from = 1, to = 0, duration = PULSE_MS, ease = ease, yoyo = false },
		}
	end

	local p = well.apply({
		ref = box,
		id = props.id,
		-- (zgx has no textbox role for a box: a group named by its label,
		-- holding the keys' label or the placeholder; docs/Gaps.md.)
		role = "group",
		label = props.label or (ctx and ctx.label) or "Keyboard shortcut",
		-- Every key reaches it while recording, ⌘-combinations included.
		capture_keys = true,
		focusable = function(): boolean
			return not is_disabled()
		end,
		disabled = is_disabled,
		relative = true,
		h = well.HEIGHT.md,
		min_w = "$horizon.shortcut.min_w",
		px = "$horizon.space.12",
		items = "center",
		on_focus = function()
			focused:set(true)
			latched:set(false)
		end,
		on_blur = function()
			focused:set(false)
			latched:set(false)
		end,
		on_key_up = function()
			latched:set(false)
		end,
		on_key = function(e: KeyEvent): boolean
			if is_disabled() then
				return false
			end
			local mods = modifiers(e.meta, e.alt, e.ctrl, e.shift)
			if e.key == "Escape" and #mods == 0 then
				local el = box:peek()
				if el then
					el:blur()
				end
				return true
			elseif e.key == "Tab" then
				return false
			elseif e.key == "Backspace" and #mods == 0 then
				keys:set({})
				return true
			end
			local combo = table.clone(mods)
			table.insert(combo, key_label(e.key, e.code))
			keys:set(combo)
			latched:set(true)
			return true
		end,
		ui.show(function(): boolean
			return #shown() > 0
		end, function(): Node
			return ui.row {
				-- (One keyed entry: new keys build a new HzKbd.)
				ui.each(ui.computed(function(): { { keys: { string } } }
					return { { keys = shown() } }
				end), function(item: { keys: { string } }): Node
					return HzKbd { keys = item.keys, size = "md" }
				end, {
					key = function(item: { keys: { string } }): string
						return table.concat(item.keys, " ")
					end,
				}),
			}
		end, control.text {
			function(): string
				return if focused:get() then "Press keys…" else placeholder
			end,
			literal = true,
			font = well.TEXT.font,
			text_size = well.TEXT.text_size,
			line_height = well.TEXT.line_height,
			color = function(): string
				return if focused:get() then "$horizon.color.fg_muted" else "$horizon.color.fg_subtle"
			end,
		}),
	}, {
		focused = focused,
		hovered = hovered,
		disabled = is_disabled,
		validation = well.validation(props.validation, ctx),
	})
	-- A recorder, not a text field: the pointer (web `cursor-pointer`), and
	-- keyboard focus seen as the well's lift.
	p.cursor = function(): string
		return if is_disabled() then "not_allowed" else "pointer"
	end
	return ui.row {
		relative = true,
		ui.show(function(): boolean
			return focused:get() and not still
		end, pulse),
		ui.row(p),
	}
end)

-- `HzShortcutInput.key_label(key, code)`: the label recorded for a key.
return setmetatable({ key_label = key_label }, {
	__call = function(_, props: Props): Node
		return HzShortcutInput(props)
	end,
})
