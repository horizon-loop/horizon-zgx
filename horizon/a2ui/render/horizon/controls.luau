--!nonstrict
-- HorizonUI catalog controls drawn with horizon-zgx components, as
-- horizon-ui's web renderer draws them (packages/a2ui/src/views.tsx): Tray,
-- IconButton, ButtonGroup, SegmentedControl, Link, FormField, TextArea,
-- NumberField, RadioGroup, Switch, Select, TagInput and FileDrop
-- (horizon-gpui: render/horizon/controls.rs).
--
-- Inputs write the user's edits back through two-way bindings (`value`,
-- Switch's `checked`). Failing checks ring an input and show their messages
-- under it, joined by spaces (the web's `Field`); a FormField around an input
-- adds its label, hint and its own `message` and `validation` only, as the
-- web's does. What zgx draws differently is in docs/Gaps.md (A2UI).

local F = require("../../functions")
local render = require("../init")
local a2icons = require("../icon_names")
local icons = require("../../../icons")
local control = require("../../../control")
local HzTray = require("../../../tray")
local HzIconButton = require("../../../icon_button")
local HzButtonGroup = require("../../../button_group").HzButtonGroup
local HzSegmented = require("../../../segmented")
local HzLink = require("../../../link")
local HzFormField = require("../../../form_field")
local HzTextArea = require("../../../text_area")
local HzNumberField = require("../../../number_field")
local HzRadioGroup = require("../../../radio_group")
local HzSwitch = require("../../../switch")
local HzSelect = require("../../../select")
local HzTagInput = require("../../../tag_input")
local HzFileDrop = require("../../../file_drop")

local register = render.register

-- hz-literal: a check message's glyph, 12 as FormField's `size-3` (web).
local MESSAGE_ICON = 12

-- A function keyed on some props, for `ctx:rebuild` (Hz props read once).
local function shape(ctx, names: { string }): () -> string
	return function()
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local parts = {}
		for _, name in names do
			local v = node.props[name]
			table.insert(parts, name .. "=" .. (if v == nil then "" else F.to_text(v)))
		end
		return table.concat(parts, ";")
	end
end

local function text_of(v: any): string?
	if v == nil then
		return nil
	end
	local s = F.to_text(v)
	return if s == "" then nil else s
end

-- The accessible name the agent gave (`@accessibility.label`).
local function a11y_label(ctx): string?
	local node = ctx:peek()
	return node and node.a11y and text_of(node.a11y.label)
end

local function invalid(ctx): () -> string?
	local checks = ctx:checks()
	return function()
		local c = checks:get()
		return if c ~= nil and not c.valid then "error" else nil
	end
end

-- The web's `Field` without a label: the input, then its failed checks'
-- messages (joined with spaces) in the danger ink with the error glyph.
local function with_checks(ctx, input: Node): Node
	local checks = ctx:checks()
	return ui.column {
		gap = "$horizon.space.6",
		w_full = true,
		min_w = 0,
		input,
		ui.show(function(): boolean
			local c = checks:get()
			return c ~= nil and not c.valid and #c.messages > 0
		end, function(): Node
			return ui.row {
				gap = "$horizon.space.4",
				items = "center",
				icons.svg("error", { size = MESSAGE_ICON, tint = "$horizon.color.danger_fg" }),
				control.text {
					function(): string
						local c = checks:get()
						return if c then table.concat(c.messages, " ") else ""
					end,
					wrap = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.xs.size",
					line_height = "$horizon.text.xs.line",
					color = "$horizon.color.danger_fg",
				},
			}
		end),
	}
end

local function size_of(v: any, sizes: { [string]: boolean }, default: string): any
	return if type(v) == "string" and sizes[v] then v else default
end

local SIZES = { sm = true, md = true, lg = true }

-- An options prop as plain `{ value, label, … }` tables (non-objects and
-- options without a value skipped; the label defaults to the value).
local function options_of(list: any, extra: { string }): { { [string]: any } }
	local out = {}
	if type(list) ~= "table" then
		return out
	end
	for _, item in list do
		if type(item) == "table" and item.value ~= nil then
			local value = F.to_text(item.value)
			local option: { [string]: any } = { value = value, label = text_of(item.label) or value }
			for _, key in extra do
				if key == "icon" then
					option.icon = a2icons.name(item.icon)
				elseif item[key] ~= nil then
					option[key] = item[key]
				end
			end
			table.insert(out, option)
		end
	end
	return out
end

-- A value string ↔ the 1-based index of its option (0 for none).
local function index_binding(ctx, options: { { [string]: any } })
	return ctx:bind("value", {
		default = "",
		to_view = function(v): number
			local s = F.to_text(v)
			for i, option in options do
				if option.value == s then
					return i
				end
			end
			return 0
		end,
		from_view = function(i: number): string
			local option = options[i]
			return if option then option.value else ""
		end,
	})
end

local function strings_of(v: any): { string }
	local out = {}
	if type(v) == "table" then
		for _, item in v do
			local s = F.to_text(item)
			if s ~= "" then
				table.insert(out, s)
			end
		end
	elseif type(v) == "string" and v ~= "" then
		table.insert(out, v)
	end
	return out
end

-- ---- Layout ----

register("Tray", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "padding", "radius" }), function(): Node
		return HzTray {
			padding = size_of(ctx:read("padding"), { sm = true, md = true }, "md"),
			radius = size_of(ctx:read("radius"), { key = true, tray = true, full = true }, "tray"),
			ctx:children("children"),
		}
	end)
end)

-- ---- Actions ----

local ICON_VARIANTS = { ghost = true, secondary = true, ai = true }

register("IconButton", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "icon", "label", "variant", "size", "tooltip" }), function(): Node
		local selected = ctx:prop("selected", false)
		local loading = ctx:prop("loading", false)
		local disabled = ctx:prop("disabled", false)
		return HzIconButton {
			-- (An unknown name draws no glyph, as the web's.)
			icon = a2icons.name(ctx:read("icon")),
			label = text_of(ctx:read("label")) or "",
			variant = size_of(ctx:read("variant"), ICON_VARIANTS, "ghost"),
			size = size_of(ctx:read("size"), SIZES, "md"),
			is_on = function(): boolean
				return selected() == true
			end,
			is_loading = function(): boolean
				return loading() == true
			end,
			disabled = function(): boolean
				return disabled() == true
			end,
			tooltip = ctx:read("tooltip") ~= false,
			action = ctx:action("onClick") or function() end,
		}
	end)
end)

register("ButtonGroup", function(ctx): Node
	local keys = ctx:list("children")
	return ctx:rebuild(function(): string
		local attached = ctx:prop("attached", false)() == true
		-- Attached, each button reads its place from the group: one box per child.
		return if attached then "attached\0" .. table.concat(keys:get(), "\0") else "detached"
	end, function(look: string): Node
		if look == "detached" then
			return HzButtonGroup { label = a11y_label(ctx), ctx:children("children") }
		end
		local group: { [any]: any } = { attached = true, label = a11y_label(ctx) }
		for _, key in keys:peek() do
			table.insert(group, render.Instance { surface = ctx.surface, instance = key })
		end
		return HzButtonGroup(group)
	end)
end)

register("SegmentedControl", function(ctx): Node
	local function look(): string
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local parts = { F.to_text(node.props.size or "") }
		for _, option in options_of(node.props.options, { "icon", "disabled" }) do
			table.insert(
				parts,
				option.value .. "\0" .. option.label .. "\0" .. (option.icon or "") .. "\0" .. tostring(
					option.disabled == true
				)
			)
		end
		return table.concat(parts, "\n")
	end
	return ctx:rebuild(look, function(): Node
		local options = options_of(ctx:read("options"), { "icon", "disabled" })
		for _, option in options do
			option.disabled = option.disabled == true
		end
		-- (The web draws no checks under it: no `Field`.)
		return HzSegmented {
			options = options,
			selection = index_binding(ctx, options),
			size = size_of(ctx:read("size"), SIZES, "md"),
			disabled = ctx:prop("disabled", false),
			label = a11y_label(ctx),
		}
	end)
end)

-- The web's `safeUrl`: only http(s), mailto and inline images get an href.
local function safe_url(url: any): string?
	if type(url) ~= "string" then
		return nil
	end
	local u = string.match(url, "^%s*(.-)%s*$")
	local lower = string.lower(u)
	if
		string.find(lower, "^https?:")
		or string.find(lower, "^mailto:")
		or string.find(lower, "^data:image/")
	then
		return u
	end
	return nil
end

register("Link", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "label", "href", "external", "muted" }), function(): Node
		return HzLink {
			label = text_of(ctx:read("label")) or "",
			href = safe_url(ctx:read("href")),
			external = ctx:read("external") == true,
			muted = ctx:read("muted") == true,
		}
	end)
end)

-- ---- Inputs ----

local VALIDATION = { none = true, error = true, warning = true, success = true }

register("FormField", function(ctx): Node
	return ctx:rebuild(
		shape(ctx, { "label", "hint", "message", "validation", "required", "orientation" }),
		function(): Node
			local field: { [any]: any } = {
				label = text_of(ctx:read("label")),
				hint = text_of(ctx:read("hint")),
				message = text_of(ctx:read("message")),
				validation = size_of(ctx:read("validation"), VALIDATION, "none"),
				is_required = ctx:read("required") == true,
				orientation = if ctx:read("orientation") == "horizontal" then "horizontal" else "vertical",
			}
			local child = ctx:slot("child")
			if child then
				table.insert(field, child)
			end
			return HzFormField(field)
		end
	)
end)

register("TextArea", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "placeholder", "autoGrow", "minRows", "maxRows", "mono" }), function(): Node
		local min_rows = ctx:read("minRows")
		min_rows = if type(min_rows) == "number" and min_rows >= 1 then math.floor(min_rows) else 3 -- hz-literal: views.tsx TextArea's `minRows` default, a count
		local max_rows = ctx:read("maxRows")
		max_rows = if type(max_rows) == "number" and max_rows >= 1 then math.floor(max_rows) else 12 -- hz-literal: TextArea's `maxRows` default, a count
		if ctx:read("autoGrow") == false then
			-- Fixed at `minRows` lines (the web's textarea without auto-grow).
			max_rows = min_rows
		end
		return with_checks(
			ctx,
			HzTextArea {
				text = ctx:bind("value", {
					default = "",
					to_view = function(v): string
						return F.to_text(v)
					end,
				}),
				placeholder = text_of(ctx:read("placeholder")),
				min_rows = min_rows,
				max_rows = math.max(min_rows, max_rows),
				mono = ctx:read("mono") == true,
				disabled = ctx:prop("disabled", false),
				validation = invalid(ctx),
				label = a11y_label(ctx),
			}
		)
	end)
end)

register("NumberField", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "min", "max", "step", "unit", "size", "mono" }), function(): Node
		local min = ctx:read("min")
		min = if type(min) == "number" then min else 0
		local max = ctx:read("max")
		max = if type(max) == "number" then math.max(min, max) else math.max(min, 100) -- hz-literal: NumberField's `max` default, a value
		local step = ctx:read("step")
		step = if type(step) == "number" and step > 0 then step else 1
		return with_checks(
			ctx,
			HzNumberField {
				value = ctx:bind("value", {
					default = min,
					to_view = function(v): number
						return if type(v) == "number" then v else (tonumber(v) or min)
					end,
				}),
				min = min,
				max = max,
				step = step,
				unit = text_of(ctx:read("unit")),
				size = size_of(ctx:read("size"), SIZES, "md"),
				mono = ctx:read("mono") == true,
				disabled = ctx:prop("disabled", false),
				validation = invalid(ctx),
				label = a11y_label(ctx),
			}
		)
	end)
end)

register("RadioGroup", function(ctx): Node
	local function look(): string
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local parts = { F.to_text(node.props.orientation or "") }
		for _, option in options_of(node.props.options, { "description", "disabled" }) do
			table.insert(
				parts,
				option.value .. "\0" .. option.label .. "\0" .. F.to_text(option.description or "") .. "\0" .. tostring(
					option.disabled == true
				)
			)
		end
		return table.concat(parts, "\n")
	end
	return ctx:rebuild(look, function(): Node
		local options = options_of(ctx:read("options"), { "description", "disabled" })
		for _, option in options do
			option.description = text_of(option.description)
			option.disabled = option.disabled == true
		end
		return with_checks(
			ctx,
			HzRadioGroup {
				options = options,
				selection = index_binding(ctx, options),
				orientation = if ctx:read("orientation") == "horizontal" then "horizontal" else "vertical",
				disabled = ctx:prop("disabled", false),
				label = a11y_label(ctx),
			}
		)
	end)
end)

register("Switch", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "label", "size" }), function(): Node
		return with_checks(
			ctx,
			HzSwitch {
				is_on = ctx:bind("checked", {
					default = false,
					to_view = function(v): boolean
						return v == true
					end,
				}),
				title = text_of(ctx:read("label")),
				size = if ctx:read("size") == "sm" then "sm" else "md",
				disabled = ctx:prop("disabled", false),
			}
		)
	end)
end)

register("Select", function(ctx): Node
	local function look(): string
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local p = node.props
		local parts = { F.to_text(p.size or ""), F.to_text(p.placeholder or ""), tostring(p.required == true) }
		for _, option in options_of(p.options, { "icon", "description", "disabled", "group" }) do
			table.insert(
				parts,
				table.concat({
					option.value,
					option.label,
					option.icon or "",
					F.to_text(option.description or ""),
					tostring(option.disabled == true),
					F.to_text(option.group or ""),
				}, "\0")
			)
		end
		return table.concat(parts, "\n")
	end
	return ctx:rebuild(look, function(): Node
		local options = options_of(ctx:read("options"), { "icon", "description", "disabled", "group" })
		for _, option in options do
			option.description = text_of(option.description)
			option.group = text_of(option.group)
			option.disabled = option.disabled == true
		end
		return with_checks(
			ctx,
			HzSelect {
				options = options,
				selection = ctx:bind("value", {
					default = "",
					to_view = function(v): string
						return F.to_text(v)
					end,
				}),
				placeholder = text_of(ctx:read("placeholder")),
				size = size_of(ctx:read("size"), SIZES, "md"),
				disabled = ctx:prop("disabled", false),
				-- (Unset: the FormField's around it, as the web's `useFieldWiring`.)
				required = if ctx:read("required") == true then true else nil,
				validation = invalid(ctx),
				label = a11y_label(ctx),
			}
		)
	end)
end)

register("TagInput", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "suggestions", "placeholder", "max", "required" }), function(): Node
		local max = ctx:read("max")
		return with_checks(
			ctx,
			HzTagInput {
				value = ctx:bind("value", { default = {}, to_view = strings_of }),
				suggestions = strings_of(ctx:read("suggestions")),
				placeholder = text_of(ctx:read("placeholder")),
				max = if type(max) == "number" and max >= 1 then math.floor(max) else nil,
				disabled = ctx:prop("disabled", false),
				required = if ctx:read("required") == true then true else nil,
				validation = invalid(ctx),
				label = a11y_label(ctx),
			}
		)
	end)
end)

local STATUS = { idle = true, dragging = true, uploading = true, done = true, error = true }

register("FileDrop", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "title", "hint", "accept", "multiple" }), function(): Node
		local status = ctx:prop("status", "idle")
		local progress = ctx:prop("progress", 0)
		-- The web's `onFiles({ files: [{ name, size, type }] })`, as the action's metadata.
		local on_files = ctx:action("onFiles", function(files: { any })
			local list = {}
			for _, file in files do
				table.insert(list, { name = file.name or "", size = file.size or 0, type = file.type or "" })
			end
			return { files = list }
		end)
		return HzFileDrop {
			title = text_of(ctx:read("title")),
			hint = text_of(ctx:read("hint")),
			accept = text_of(ctx:read("accept")),
			multiple = ctx:read("multiple") == true,
			status = function(): string
				local s = status()
				return if type(s) == "string" and STATUS[s] then s else "idle"
			end,
			progress = function(): number
				local p = progress()
				return if type(p) == "number" then math.clamp(p, 0, 100) else 0 -- hz-literal: FileDrop's 0 to 100, a value
			end,
			disabled = ctx:prop("disabled", false),
			on_files = on_files,
		}
	end)
end)

return true
