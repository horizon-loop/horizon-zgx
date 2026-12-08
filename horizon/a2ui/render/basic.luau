--!nonstrict
-- The A2UI Basic Catalog's 18 components drawn with horizon-zgx components,
-- as horizon-ui's web renderer draws them (packages/a2ui/src/views.tsx):
-- Text, Image, Icon, Video, AudioPlayer, Row, Column, List, Card, Tabs,
-- Modal, Divider, Button, TextField, CheckBox, ChoicePicker, Slider,
-- DateTimeInput. HorizonUI's catalog adds props to some (Card's title,
-- Button's variants, Row's gap…); these renderers take them too. What zgx
-- draws differently is in docs/Gaps.md (A2UI).

local F = require("../functions")
local L = require("../locale")
local render = require("./init")
local a2icons = require("./icon_names")
local icons = require("../../icons")
local control = require("../../control")
local stack = require("../../stack")
local HzButton = require("../../button")
local HzField = require("../../field")
local HzTextArea = require("../../text_area")
local HzCheckbox = require("../../checkbox")
local HzRadioGroup = require("../../radio_group")
local HzSlider = require("../../slider")
local HzTabs = require("../../tabs")
local HzDialog = require("../../dialog")
local HzCard = require("../../card")
local HzDivider = require("../../divider")
local HzLink = require("../../link")
local HzMarkdown = require("../../markdown")
local HzToggleButton = require("../../button_group").HzToggleButton
local well = require("../../well")

local register = render.register

-- The context a Modal gives the instances in its trigger: its open state, so
-- a Button trigger opens it as its own click runs (zgx gives a click to the
-- innermost handler alone; the web's dialog trigger hears the button's).
local MODAL = "horizon.a2ui.modal"

-- hz-literal: icon edges the web renderer sets in pixels (views.tsx: Icon 20,
-- a field's message glyph 12 as FormField's `size-3`, a media row's 16).
local ICON = 20
local MESSAGE_ICON = 12
local MEDIA_ICON = 16

-- hz-literal: the web's image boxes (views.tsx `IMAGE_SIZE`, CSS pixels);
-- a remote image's stand-in takes horizon-gpui's heights where the web lets
-- the picture size itself (render/basic.rs: medium 200, large 400).
local IMAGE = {
	icon = { w = 24, h = 24 },
	avatar = { w = 40, h = 40, round = true },
	smallFeature = { w = 96, h = 96 },
	mediumFeature = { w = 240, h = 200, max_w = "100%" },
	largeFeature = { w = "100%", h = 400 },
	header = { w = "100%", h = 200 },
}

local function encode(t: { [string]: any }): string
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	table.sort(keys)
	local parts = {}
	for _, k in keys do
		table.insert(parts, k .. "=" .. F.to_text(t[k]))
	end
	return table.concat(parts, ";")
end

-- A function keyed on some props, for `ctx:rebuild` (Hz props read once).
local function shape(ctx, names: { string }): () -> string
	return function()
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local t = {}
		for _, name in names do
			local v = node.props[name]
			if v ~= nil then
				t[name] = if type(v) == "table" then F.to_text(v) else v
			end
		end
		return encode(t)
	end
end

-- `color` nil: the text takes the colour of where it sits, as the web's body
-- Text does (the surface's fg; a tab panel's muted ink).
local function text_node(content: any, step: string, color: string?): Node
	return control.text {
		content,
		wrap = true,
		font = "$horizon.font.sans",
		text_size = `$horizon.text.{step}.size`,
		line_height = `$horizon.text.{step}.line`,
		color = color,
	}
end

local function icon_node(name: string?, size: number, tint: string): Node?
	local mapped = a2icons.name(name)
	if mapped == nil then
		return nil
	end
	return icons.svg(mapped :: any, { size = size, tint = tint })
end

-- The web renderer's `Field`: the label, the input, and the failed checks'
-- messages (joined with spaces) in the danger ink, as HzFormField draws
-- them; the messages follow the checks as the data changes. `outer` is the
-- enclosing HzFormField's context (a HorizonUI FormField around a basic
-- field without a label of its own): its label names the input, and its
-- validation and `required` hold unless the field's own checks fail.
local function field(ctx, input: Node, label: (() -> string?)?, outer: well.Context?): Node
	local checks = ctx:checks()
	local name = ctx:read("label")
	local parts: { [any]: any } = {
		gap = "$horizon.space.6",
		w_full = true,
		min_w = 0,
		-- What HzFormField gives the fields inside: the ring and the accessible name.
		provide = {
			[well.CONTEXT] = {
				validation = function(): string
					local c = checks:get()
					if c ~= nil and not c.valid then
						return "error"
					end
					return if outer then control.value(outer.validation) or "none" else "none"
				end,
				required = if outer then outer.required else false,
				label = if name ~= nil then F.to_text(name) elseif outer then outer.label else nil,
			},
		},
	}
	if label then
		table.insert(
			parts,
			ui.show(function(): boolean
				local l = label()
				return l ~= nil and l ~= ""
			end, function(): Node
				return text_node(function()
					return label() or ""
				end, "sm", "$horizon.color.fg")
			end)
		)
	end
	table.insert(parts, input)
	table.insert(
		parts,
		ui.show(function(): boolean
			local c = checks:get()
			return c ~= nil and not c.valid and #c.messages > 0
		end, function(): Node
			return ui.row {
				gap = "$horizon.space.6",
				items = "start",
				icons.svg("error", { size = MESSAGE_ICON, tint = "$horizon.color.danger_fg" }),
				text_node(function()
					local c = checks:get()
					return if c then table.concat(c.messages, " ") else ""
				end, "xs", "$horizon.color.danger_fg"),
			}
		end)
	)
	return ui.column(parts)
end

local function invalid(ctx): () -> string?
	local checks = ctx:checks()
	return function()
		local c = checks:get()
		return if c ~= nil and not c.valid then "error" else nil
	end
end

-- ---- Text ----

-- The web's MARKDOWN_HINT: `**`, `__`, a backtick, a link, or a line that is
-- a heading, a bullet or a numbered item.
local function looks_like_markdown(text: string): boolean
	if string.find(text, "**", 1, true) or string.find(text, "__", 1, true) or string.find(text, "`", 1, true) then
		return true
	end
	if string.find(text, "%[[^%]]+%]%(") then
		return true
	end
	for _, line in string.split(text, "\n") do
		local hashes = string.match(line, "^(#+) ")
		if hashes and #hashes <= 6 then -- hz-literal: Markdown's six heading levels, a count
			return true
		end
		if string.find(line, "^%s*[-*+] ") or string.find(line, "^%s*%d+%. ") then
			return true
		end
	end
	return false
end

register("Text", function(ctx): Node
	local content = ctx:text("text")
	return ui.switch(function(): string
		local node = ctx.node:get()
		if node and node.props.variant == "caption" then
			return "caption"
		end
		return if looks_like_markdown(content()) then "markdown" else "body"
	end, {
		caption = function(): Node
			return text_node(content, "sm", "$horizon.color.fg_muted")
		end,
		markdown = function(): Node
			return HzMarkdown { source = content }
		end,
		body = function(): Node
			return text_node(content, "md", nil)
		end,
	})
end)

-- ---- Media ----

-- horizon-gpui's `media_url`: http(s) with a host, `data:`, or a relative
-- path; nil for anything else (javascript:, file:, `//host`).
local function media_url(raw: any): string?
	if type(raw) ~= "string" then
		return nil
	end
	local url = string.gsub(raw, "^[%s%c]+", "")
	url = string.gsub(url, "[%s%c]+$", "")
	if url == "" or string.find(url, "[\t\n\r]") then
		return nil
	end
	local normal = string.gsub(url, "\\", "/")
	local scheme = string.match(normal, "^([%a%d+.-]+):")
	if scheme then
		scheme = string.lower(scheme)
		if scheme == "http" or scheme == "https" then
			return if string.match(normal, "^%a+://[^/?#]+") then url else nil
		end
		return if scheme == "data" then url else nil
	end
	if string.sub(normal, 1, 2) == "//" then -- hz-literal: a string offset
		return nil
	end
	return url
end

local FIT = { contain = "contain", cover = "cover", fill = "fill", none = "none", scaleDown = "scale_down" }

local function image_box(size, props: { [any]: any }): { [any]: any }
	props.w = size.w
	props.h = size.h
	props.max_w = size.max_w
	props.shrink = 0
	props.rounded = if size.round then "$radius.full" else "$horizon.radius.card"
	props.overflow = "hidden"
	return props
end

-- An image the library won't load (a remote URL: no network here, or one it
-- refuses): a still box with the image glyph, named by the description.
local function image_stand_in(size, description: string?): Node
	return ui.div(image_box(size, {
		bg = "$horizon.color.inset",
		items = "center",
		justify = "center",
		role = "img",
		label = description,
		icons.svg("image", { size = ICON, tint = "$horizon.color.fg_subtle" }),
	}))
end

register("Image", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "url", "variant", "fit", "description" }), function(): Node
		local size = IMAGE[ctx:read("variant", "mediumFeature")] or IMAGE.mediumFeature
		local description = ctx:read("description")
		local url = media_url(ctx:read("url"))
		local fit = FIT[ctx:read("fit", "fill")] or "fill"
		if url == nil or string.match(string.lower(url), "^https?:") then
			return image_stand_in(size, description)
		end
		if string.lower(string.sub(url, 1, 5)) == "data:" then -- hz-literal: a string offset
			local encoded = string.match(url, "^[^,]*;base64,(.*)$")
			if encoded == nil then
				return image_stand_in(size, description)
			end
			local bitmap = ui.use_state(nil :: any)
			local failed = ui.use_state(false)
			ui.decode_image(encoded):after(function(b)
				bitmap:set(b)
			end, function()
				failed:set(true)
			end)
			return ui.show(function(): boolean
				return bitmap:get() ~= nil
			end, function(): Node
				return ui.image(image_box(size, { src = bitmap:peek(), fit = fit, label = description }))
			end, function(): Node
				return image_stand_in(size, description)
			end)
		end
		return ui.image(image_box(size, {
			src = url,
			fit = fit,
			label = description,
			fallback = image_stand_in(size, description),
		}))
	end)
end)

register("Icon", function(ctx): Node
	return ctx:rebuild(function(): string
		local node = ctx.node:get()
		local name = node and node.props.name
		if type(name) == "table" then
			return "path:" .. tostring(name.svgPath)
		end
		return "name:" .. tostring(name)
	end, function(): Node
		local name = ctx:read("name")
		if type(name) == "table" and type(name.svgPath) == "string" then
			-- `{svgPath}`: a 24-unit path, filled.
			local path = string.gsub(name.svgPath, '"', "")
			return ui.svg {
				code = `<svg viewBox="0 0 24 24"><path d="{path}" fill="currentColor"/></svg>`,
				w = ICON,
				h = ICON,
				shrink = 0,
				tint = "$horizon.color.fg",
				aria_hidden = true,
			}
		end
		return icon_node(name, ICON, "$horizon.color.fg") or ui.div { w = ICON, h = ICON, shrink = 0 }
	end)
end)

-- Video and AudioPlayer: zgx has no player (docs/Gaps.md), so a row naming
-- the media with a link that opens it in the system's player.
local function media_row(ctx, glyph: string, kind: string): Node
	return ctx:rebuild(shape(ctx, { "url", "description" }), function(): Node
		local url = media_url(ctx:read("url"))
		local description = ctx:read("description")
		if description == nil or description == "" then
			local host = url and string.match(url, "^%a+://([^/?#]+)")
			description = if host then `{kind} · {host}` else kind
		end
		local row: { [any]: any } = {
			w_full = true,
			items = "center",
			gap = "$horizon.space.12",
			p = "$horizon.space.12",
			rounded = "$horizon.radius.card",
			bg = "$horizon.color.inset",
			icons.svg(glyph :: any, { size = MEDIA_ICON, tint = "$horizon.color.fg_muted" }),
			ui.div { grow = 1, min_w = 0, text_node(description, "sm", "$horizon.color.fg") },
		}
		if url and not string.match(string.lower(url), "^data:") then
			table.insert(row, HzLink { label = "Open", href = url, external = true })
		end
		return ui.row(row)
	end)
end

register("Video", function(ctx): Node
	return media_row(ctx, "play", "Video")
end)

register("AudioPlayer", function(ctx): Node
	return media_row(ctx, "volume2", "Audio")
end)

-- ---- Layout ----

local JUSTIFY = {
	start = "start",
	center = "center",
	["end"] = "end",
	spaceBetween = "between",
	spaceAround = "around",
	spaceEvenly = "evenly",
	stretch = "stretch",
}
local ALIGN = { start = "start", center = "center", ["end"] = "end", stretch = "stretch" }

local function gap(step: any): string
	-- The web's `gap ?? 3` (12): a step of HzStack's scale.
	local g = if type(step) == "number" then step else 3 -- hz-literal: views.tsx `gap ?? 3`, a step
	local ok, token = pcall(stack.gap, g)
	return if ok then token else stack.gap(3) -- hz-literal: the same default step
end

-- The width a single-line field gives its subtree as a web flex item: an
-- `<input>` is 20 characters of its font whatever it holds (HTML's default
-- `size`), 166px of `text-hz-md` in Chromium, so the well is 190 with its 12 +
-- 12 padding; 24 more with a leading icon, 28 with the clear button. A Column
-- takes its widest such child. Nil where the subtree's own content sets its
-- width (horizon-native `a2uiInputBasis`, horizon-gpui `field_basis`).
-- hz-literal: the web field's flex basis, its leading icon's and its clear button's share
local FIELD_BASIS, FIELD_LEADING, FIELD_CLEAR = 190, 24, 28

local function field_basis(nodes: { [string]: any }, key: string, depth: number): number?
	local node = nodes[key]
	if node == nil or depth > 64 then -- hz-literal: the tree depth limit, a count
		return nil
	end
	if node.type == "TextField" and node.props.variant ~= "longText" then
		local w = FIELD_BASIS
		if a2icons.name(node.props.leading) then
			w += FIELD_LEADING
		end
		local value = node.props.value
		if node.props.clearable == true and type(value) == "string" and value ~= "" then
			w += FIELD_CLEAR
		end
		return w
	elseif node.type == "Column" then
		local best = nil
		for _, child in node.lists.children or {} do
			local b = field_basis(nodes, child, depth + 1)
			if b and (best == nil or b > best) then
				best = b
			end
		end
		return best
	end
	return nil
end

-- A Row none of whose children has a weight (OpenUI Lang has none: its rows
-- are always this), unwrapped, as the web's row (HorizonUI `Inline`): each
-- child a flex item at its max-content width, none growing, all shrinking in
-- proportion when the row overflows, as zgx lays out a row. But a zgx field
-- is as wide as its text where an `<input>` is as wide as 20 characters: a
-- child whose width a field sets gets that as its basis. The bases by child
-- key; empty for any other row.
local function row_bases(ctx): any
	local surface = ctx.surface
	return ui.computed(function(): { [string]: number }
		local node = ctx.node:get()
		local snap = surface.snap:get()
		if node == nil or snap == nil or node.props.wrap == true then
			return {}
		end
		local keys = node.lists.children or {}
		for _, key in keys do
			local child = snap.nodes[key]
			local weight = child and child.props.weight
			if type(weight) == "number" and weight > 0 then
				return {}
			end
		end
		local out = {}
		for _, key in keys do
			out[key] = field_basis(snap.nodes, key, 0)
		end
		return out
	end)
end

register("Row", function(ctx): Node
	local bases = row_bases(ctx)
	local row_shape = shape(ctx, { "gap", "align", "justify", "wrap" })
	return ctx:rebuild(function(): string
		return row_shape() .. (if next(bases:get()) ~= nil then "|basis" else "")
	end, function(): Node
		local children
		if next(bases:peek()) == nil then
			children = ctx:children("children")
		else
			local surface = ctx.surface
			children = ui.each(ctx:list("children"), function(key: string): Node
				return ui.presence(function(): string
					return tostring(bases:get()[key] or 0)
				end, function(basis: string): Node
					local child = render.Instance { surface = surface, instance = key }
					if basis == "0" then
						return child
					end
					return ui.column { basis = tonumber(basis), items = "stretch", child }
				end)
			end, {
				display = "contents",
				key = function(key: string): string
					return key
				end,
			})
		end
		return ui.row {
			gap = gap(ctx:read("gap")),
			items = ALIGN[ctx:read("align", "center")] or "center",
			justify = JUSTIFY[ctx:read("justify", "start")] or "start",
			flex_wrap = if ctx:read("wrap") == true then true else nil,
			min_w = 0,
			children,
		}
	end)
end)

register("Column", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "gap", "align", "justify" }), function(): Node
		return ui.column {
			gap = gap(ctx:read("gap")),
			items = ALIGN[ctx:read("align", "stretch")] or "stretch",
			justify = JUSTIFY[ctx:read("justify", "start")] or "start",
			min_w = 0,
			ctx:children("children"),
		}
	end)
end)

register("List", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "direction", "align" }), function(): Node
		local horizontal = ctx:read("direction") == "horizontal"
		return (if horizontal then ui.row else ui.column) {
			gap = "$horizon.space.12",
			items = ALIGN[ctx:read("align", "stretch")] or "stretch",
			flex_wrap = if horizontal then true else nil,
			min_w = 0,
			ctx:children("children"),
		}
	end)
end)

-- A2UI elevation 0–4 → HzCard's (the web Card's `elevation` levels).
-- hz-literal: A2UI's elevation levels (indices, not sizes).
local ELEVATION = { [0] = "flat", [1] = "card", [2] = "raised", [3] = "popover", [4] = "dialog" }

register("Card", function(ctx): Node
	return ctx:rebuild(
		shape(ctx, { "title", "description", "padding", "elevation", "interactive", "disabled" }),
		function(): Node
			local elevation = ctx:read("elevation", 1)
			local props: { [any]: any } = {
				padding = ctx:read("padding", "md"),
				title = ctx:read("title"),
				description = ctx:read("description"),
				elevation = ELEVATION[elevation] or "card",
				interactive = ctx:read("interactive") == true or ctx:has_action("onClick") or nil,
				disabled = ctx:read("disabled") == true or nil,
				action = ctx:action("onClick"),
				actions = ctx:slot("actions"),
				footer = ctx:slot("footer"),
			}
			local child = ctx:slot("child")
			if child then
				table.insert(props, child)
			end
			return HzCard(props)
		end
	)
end)

register("Tabs", function(ctx): Node
	local function titles(): string
		local node = ctx.node:get()
		local parts = {}
		for _, tab in (node and node.props.tabs) or {} do
			table.insert(parts, F.to_text(tab.title or "") .. "\0" .. tostring(tab.child))
		end
		return table.concat(parts, "\n") .. "|" .. tostring(node and node.props.variant) .. "|" .. tostring(node and node.props.size)
	end
	return ctx:rebuild(titles, function(): Node
		local items, panels = {}, {}
		for i, tab in ctx:read("tabs", {}) do
			local value = tostring(i - 1)
			table.insert(items, { value = value, label = F.to_text(tab.title or "") })
			table.insert(panels, HzTabs.HzTabPanel { value = value, ctx:child(tab.child) })
		end
		local props: { [any]: any } = {
			items = items,
			selection = ui.use_state("0"),
			variant = ctx:read("variant", "pill"),
			size = ctx:read("size", "md"),
		}
		for _, panel in panels do
			table.insert(props, panel)
		end
		return HzTabs.HzTabs(props)
	end)
end)

register("Modal", function(ctx): Node
	local open = ui.use_state(false)
	return ui.row {
		items = "start",
		ui.div {
			provide = { [MODAL] = open },
			on_click = function()
				open:set(true)
			end,
			ctx:slot("trigger"),
		},
		HzDialog {
			is_presented = open,
			size = "md",
			label = "Dialog",
			ctx:slot("content"),
		},
	}
end)

register("Divider", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "axis", "variant", "label" }), function(): Node
		return HzDivider {
			orientation = if ctx:read("axis") == "vertical" then "vertical" else "horizontal",
			variant = if ctx:read("variant") == "dashed" then "dashed" else "solid",
			label = ctx:read("label"),
		}
	end)
end)

-- ---- Inputs ----

local BUTTON_VARIANT = {
	default = "secondary",
	borderless = "ghost",
	primary = "primary",
	accent = "accent",
	secondary = "secondary",
	soft = "soft",
	ghost = "ghost",
	danger = "danger",
	ai = "ai",
}

register("Button", function(ctx): Node
	local open = ui.use_context(MODAL, nil)
	local run = ctx:action("action")
	local checks = ctx:checks()
	local title = ctx:slot_label("child")
	local function look(): string
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local p = node.props
		return encode({
			title = (if p.label ~= nil then F.to_text(p.label) else title()) or "",
			variant = p.variant or "default",
			size = p.size or "md",
			leading = p.leading or "",
			full = p.fullWidth == true,
		})
	end
	return ctx:rebuild(look, function(): Node
		local label = ctx:read("label")
		local text = if label ~= nil then F.to_text(label) else ctx:slot_label("child")()
		local leading = a2icons.name(ctx:read("leading")) or a2icons.name(ctx:slot_icon("child"))
		return HzButton {
			title = if text ~= nil and text ~= "" then text else nil,
			label = if text == nil or text == "" then ctx:peek().a11y.label else nil,
			variant = BUTTON_VARIANT[ctx:read("variant", "default")] or "secondary",
			size = ctx:read("size", "md"),
			icon = leading,
			full_width = ctx:read("fullWidth") == true,
			is_loading = ctx:prop("loading", false),
			disabled = function(): boolean
				local c = checks:get()
				return ctx:prop("disabled", false)() == true or (c ~= nil and not c.valid)
			end,
			action = function()
				if open then
					open:set(true)
				end
				if run then
					run()
				end
			end,
		}
	end)
end)

register("TextField", function(ctx): Node
	local outer = ui.use_context(well.CONTEXT, nil)
	return ctx:rebuild(shape(ctx, { "variant", "placeholder", "size", "mono", "clearable", "leading" }), function(): Node
		local value = ctx:bind("value", { default = "" })
		local validation = invalid(ctx)
		local input
		if ctx:read("variant") == "longText" then
			input = HzTextArea {
				placeholder = ctx:read("placeholder"),
				text = value,
				mono = ctx:read("mono") == true,
				validation = validation,
				disabled = ctx:prop("disabled", false),
				label = ctx:read("label"),
			}
		else
			input = HzField {
				placeholder = ctx:read("placeholder", ""),
				text = value,
				icon = a2icons.name(ctx:read("leading")) :: any,
				size = ctx:read("size", "md"),
				clearable = ctx:read("clearable") == true,
				mono = ctx:read("mono") == true,
				secure = ctx:read("variant") == "obscured",
				validation = validation,
				disabled = ctx:prop("disabled", false),
			}
		end
		return field(ctx, input, ctx:text("label"), outer)
	end)
end)

register("CheckBox", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "label", "description" }), function(): Node
		local label = ctx:read("label")
		return field(
			ctx,
			HzCheckbox {
				title = if label ~= nil then F.to_text(label) else nil,
				description = ctx:read("description"),
				is_on = ctx:bind("value", {
					default = false,
					to_view = function(v)
						return v == true
					end,
				}),
				disabled = ctx:prop("disabled", false),
			}
		)
	end)
end)

local function contains(list: any, value: string): boolean
	return type(list) == "table" and table.find(list, value) ~= nil
end

-- An option's on/off state, following the picker's value list and writing it.
local function option_state(value, option: string, multiple: boolean)
	local on = ui.use_state(contains(value:peek(), option))
	ui.effect(function()
		local want = contains(value:get(), option)
		if want ~= on:peek() then
			on:set(want)
		end
	end)
	ui.effect(function()
		local now = on:get()
		local list = value:peek()
		if now == contains(list, option) then
			return
		end
		local next_list = {}
		if multiple then
			for _, v in (if type(list) == "table" then list else {}) do
				if v ~= option then
					table.insert(next_list, v)
				end
			end
			if now then
				table.insert(next_list, option)
			end
		elseif now then
			next_list = { option }
		end
		value:set(next_list)
	end)
	return on
end

register("ChoicePicker", function(ctx): Node
	local outer = ui.use_context(well.CONTEXT, nil)
	local filter = ui.use_state("")
	local function look(): string
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local p = node.props
		local parts = { p.variant or "", p.displayStyle or "", tostring(p.filterable), filter:get() }
		for _, option in p.options or {} do
			table.insert(parts, F.to_text(option.label or "") .. "\0" .. F.to_text(option.value or ""))
		end
		return table.concat(parts, "\n")
	end
	local body = ctx:rebuild(look, function(): Node
		local value = ctx:bind("value", { default = {} })
		local multiple = ctx:read("variant") == "multipleSelection"
		local needle = string.lower(filter:peek())
		local options = {}
		for _, option in ctx:read("options", {}) do
			local label = F.to_text(option.label or "")
			if needle == "" or string.find(string.lower(label), needle, 1, true) then
				table.insert(options, { value = F.to_text(option.value or ""), label = label })
			end
		end
		if ctx:read("displayStyle") == "chips" then
			local row: { [any]: any } = { gap = "$horizon.space.8", flex_wrap = true, items = "center" }
			for _, option in options do
				table.insert(row, HzToggleButton {
					title = option.label,
					size = "sm",
					is_on = option_state(value, option.value, multiple),
				})
			end
			return ui.row(row)
		elseif multiple then
			local column: { [any]: any } = { gap = "$horizon.space.8" }
			for _, option in options do
				table.insert(column, HzCheckbox {
					title = option.label,
					is_on = option_state(value, option.value, true),
				})
			end
			return ui.column(column)
		end
		local selection = ui.use_state(0)
		ui.effect(function()
			local list = value:get()
			local first = type(list) == "table" and list[1] or nil
			local index = 0
			for i, option in options do
				if option.value == first then
					index = i
				end
			end
			if index ~= selection:peek() then
				selection:set(index)
			end
		end)
		ui.effect(function()
			local index = selection:get()
			local option = options[index]
			local list = value:peek()
			local first = type(list) == "table" and list[1] or nil
			if option and option.value ~= first then
				value:set({ option.value })
			end
		end)
		return HzRadioGroup { options = options, selection = selection, label = ctx:read("label") }
	end)
	local content: { [any]: any } = { gap = "$horizon.space.8", w_full = true }
	if ctx:read("filterable") == true then
		table.insert(content, HzField { placeholder = "Filter", text = filter, icon = "search", size = "sm" })
	end
	table.insert(content, body)
	return field(ctx, ui.column(content), ctx:text("label"), outer)
end)

register("Slider", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "min", "max", "steps", "showValue", "tone", "marks" }), function(): Node
		local min = ctx:read("min", 0)
		local max = ctx:read("max", 100) -- hz-literal: views.tsx Slider `max ?? 100`, a value
		local steps = ctx:read("steps")
		local step
		if type(steps) == "number" and steps >= 1 then
			step = (max - min) / steps
		elseif max - min > 10 then -- hz-literal: views.tsx Slider's range threshold, a value
			step = 1
		else
			-- hz-literal: the web renderer's hundredth of the range (views.tsx Slider).
			step = (max - min) / 100
		end
		local marks = ctx:read("marks")
		return field(
			ctx,
			HzSlider {
				value = ctx:bind("value", { default = min }),
				min = min,
				max = max,
				step = step,
				show_value = ctx:read("showValue") ~= false,
				marks = if type(marks) == "table" then marks else nil,
				tone = if ctx:read("tone") == "ai" then "ai" else "accent",
				label = ctx:read("label"),
				disabled = ctx:prop("disabled", false),
			},
			ctx:text("label")
		)
	end)
end)

register("DateTimeInput", function(ctx): Node
	local key = shape(ctx, { "enableDate", "enableTime" })
	-- Built again in another locale.
	return ctx:rebuild(function()
		return key() .. "|" .. L.tag()
	end, function(k): Node
		local kind = L.kind(ctx:read("enableDate") == true, ctx:read("enableTime") == true)
		-- Web: the browser's date or time input, showing the locale's short
		-- form (`24.12.2026`, `12/24/2026, 02:30 PM`); the data model keeps ISO
		-- 8601. A value that is no moment of the kind shows as written.
		local locale = L.for_tag(string.match(k, "|([^|]*)$") or "")
		local function value_of(node): string
			local v = node and node.props.value
			return if v == nil then "" else F.to_text(v)
		end
		local function shown(v: string): string
			return locale:format(kind, v) or v
		end
		local last = F.to_text(ctx:read("value", ""))
		local text = ui.use_state(shown(last))
		-- The data into the field when it changes, unless the field already
		-- holds that moment (as typed).
		ui.effect(function()
			local v = value_of(ctx.node:get())
			if v ~= last then
				last = v
				if locale:parse(kind, text:peek()) ~= v then
					text:set(shown(v))
				end
			end
		end)
		-- The shown form or ISO goes back as ISO, an emptied field as "";
		-- anything else stays in the field as an error.
		ui.effect(function()
			local s = text:get()
			local iso = locale:parse(kind, s)
			if iso == nil and string.find(s, "^%s*$") then
				iso = ""
			end
			if iso ~= nil and iso ~= value_of(ctx.node:peek()) then
				ctx:write("value", iso)
			end
		end)
		local checks = ctx:checks()
		return field(
			ctx,
			HzField {
				placeholder = locale:placeholder(kind),
				text = text,
				validation = function(): string?
					local c = checks:get()
					local s = text:get()
					if (locale:parse(kind, s) == nil and not string.find(s, "^%s*$")) or (c ~= nil and not c.valid) then
						return "error"
					end
					return nil
				end,
				trailing = icons.svg(if kind == "time" then "clock" else "calendar", {
					size = MEDIA_ICON,
					tint = "$horizon.color.fg_subtle",
				}),
			},
			ctx:text("label")
		)
	end)
end)

return true
