-- HzFileDrop: a dashed drop zone: files dragged in from Finder (or another
-- file manager) are taken on release, and a click, Return or Space opens
-- the system's file dialog (web: horizon-ui `FileDrop`,
-- components/inputs/FileDrop.tsx; A2UI `FileDrop`; no HorizonDesktop file).
--
--   HzFileDrop {
--   	title = "Drop files to add context",
--   	hint = "or click to browse · up to 20 MB",
--   	accept = ".png,.jpg,.pdf",
--   	multiple = true,
--   	on_files = function(files) … end,   -- each a zgx File { path, name, size, type }
--   }
--
-- `status` (its owner drives it; a value, state or function): `idle`
-- (dashed strong line, clear; the subtle line under the pointer), and while
-- files are dragged over an idle zone `dragging` (accent line on the accent
-- tint), `uploading` (the inset fill and a 2-point progress bar along the
-- bottom at `progress` of 100), `done` (success) and `error` (danger).
-- Uploading or disabled, it takes no files. zgx's `on_file_drop` /
-- `on_file_hover` and `ui.open_files` do the work: the zone fetches and
-- uploads nothing itself.

local control = require("@self/control")
local icons = require("@self/icons")

export type Status = "idle" | "dragging" | "uploading" | "done" | "error"

export type Props = {
	title: string?,
	hint: string?,
	accept: string?,
	multiple: boolean?,
	on_files: ((files: { any }) -> ())?,
	status: any?,
	progress: any?,
	disabled: any?,
}

-- hz-literal: the glyph's 20 (web `size-5`), the dashes of a 1-point dashed
-- border as Chromium draws them (3 on, 3 off), the progress bar's 2 (web
-- `h-0.5`) and its 0 to 100 (web `progress`): literals there too.
local GLYPH = 20
local DASH = { 3, 3 }
local BAR = 2
local FULL = 100

local LOOK: { [Status]: { line: string, bg: string, icon: string, glyph: icons.Name } } = {
	idle = { line = "$horizon.color.line_strong", bg = "$horizon.depth.clear", icon = "$horizon.color.fg_subtle", glyph = "upload" },
	dragging = { line = "$horizon.color.accent", bg = "$horizon.color.accent_tint", icon = "$horizon.color.accent", glyph = "upload" },
	uploading = { line = "$horizon.color.line_strong", bg = "$horizon.color.inset", icon = "$horizon.color.fg_subtle", glyph = "upload" },
	done = { line = "$horizon.color.success", bg = "$horizon.color.success_tint", icon = "$horizon.color.success_fg", glyph = "success" },
	error = { line = "$horizon.color.danger", bg = "$horizon.color.danger_tint", icon = "$horizon.color.danger_fg", glyph = "error" },
}

-- `accept` (web `<input accept>`: ".png,.jpg,image/*") as the dialog's
-- filter: the extensions it names (media types aside).
local function filters(accept: string?): { { any } }?
	if not accept then
		return nil
	end
	local exts = {}
	for part in string.gmatch(accept, "[^,%s]+") do
		local ext = string.match(part, "^%.(.+)$")
		if ext then
			table.insert(exts, ext)
		end
	end
	return if #exts > 0 then { { "Files", exts } } else nil
end

return ui.component(function(props: Props): Node
	local over = ui.use_state(false)
	local disabled = props.disabled
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end
	local function status(): Status
		return (control.value(props.status) or "idle") :: Status
	end
	-- What it shows: dragging while files are over an idle zone.
	local function shown(): Status
		local s = status()
		return if over:get() and s == "idle" and not is_disabled() then "dragging" else s
	end
	local function locked(): boolean
		return status() == "uploading" or is_disabled()
	end
	local function emit(files: { any })
		if #files == 0 or not props.on_files then
			return
		end
		props.on_files(if props.multiple then files else { files[1] })
	end
	local function browse()
		if locked() then
			return
		end
		ui.task(function()
			local files = ui.open_files({ multiple = props.multiple == true, filters = filters(props.accept) }):await()
			emit(files or {})
		end)
	end

	-- The glyph in the status's ink (web ICON_LOOK), one case per status.
	local cases: { [string]: Node } = {}
	for name, look in LOOK do
		cases[name] = icons.svg(look.glyph, { size = GLYPH, tint = look.icon })
	end
	local glyph = ui.switch(shown, cases)

	local zone: { [any]: any } = {
		role = "button",
		label = props.title or "Drop files",
		focusable = true,
		disabled = function(): boolean
			return locked()
		end,
		focus = control.ring,
		w_full = true,
		items = "center",
		gap = "$horizon.space.4",
		px = "$horizon.space.16",
		py = "$horizon.space.24",
		rounded = "$horizon.radius.card",
		border = 1,
		border_dash = DASH,
		border_color = function(): string
			return LOOK[shown()].line
		end,
		bg = function(): string
			return LOOK[shown()].bg
		end,
		cursor = function(): string
			return if is_disabled() then "not_allowed" elseif status() == "uploading" then "default" else "pointer"
		end,
		opacity = function(): number
			return if is_disabled() then control.DISABLED_OPACITY else 1
		end,
		on_click = browse,
		on_file_hover = function(inside: boolean)
			over:set(inside)
		end,
		on_file_drop = function(files: { any })
			over:set(false)
			if not locked() then
				emit(files)
			end
		end,
		glyph,
	}
	if props.title then
		table.insert(zone, control.text {
			props.title,
			literal = true,
			align = "center",
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg",
		})
	end
	if props.hint then
		table.insert(zone, control.text {
			props.hint,
			literal = true,
			align = "center",
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg_subtle",
		})
	end
	if props.disabled ~= true then
		-- Idle, the subtle line under the pointer (web `hover:border-hz-fg-subtle`).
		zone.hover = { border_color = "$horizon.color.fg_subtle" }
	end

	-- Uploading: the progress bar along the bottom (web `h-0.5 bg-hz-line-soft`
	-- holding `bg-hz-accent-fill` at the progress).
	local bar = ui.show(function(): boolean
		return shown() == "uploading"
	end, ui.div {
		-- (zgx has no progressbar role: a status read as its percentage.)
		role = "status",
		label = function(): string
			return `Upload progress {math.clamp(control.value(props.progress) or 0, 0, FULL)}%`
		end,
		absolute = true,
		left = 0,
		right = 0,
		bottom = 0,
		h = BAR,
		bg = "$horizon.color.line_soft",
		rounded_bl = "$horizon.radius.card",
		rounded_br = "$horizon.radius.card",
		overflow = "hidden",
		ui.div {
			h = "100%",
			bg = "$horizon.color.accent_solid",
			w = function(): string
				return `{math.clamp(control.value(props.progress) or 0, 0, FULL)}%`
			end,
		},
	})
	return ui.column { relative = true, w_full = true, ui.column(zone), bar }
end)
