--!nonstrict
-- HorizonUI catalog renderers, data display and feedback: Badge, Tag,
-- ResourceChip, Avatar, AvatarStack, StatusPill, DeltaPill, Stat, Sparkline,
-- ProgressBar, InlineAlert, Banner, EmptyState, ErrorCard, drawn as the web
-- renderer draws them (horizon-ui packages/a2ui/src/views.tsx). What zgx
-- draws differently is in docs/Gaps.md (A2UI).
--
-- The Hz components read most props once, so each is rebuilt (ctx:rebuild)
-- when the props it shows change; a value that eases or draws in on change
-- (ProgressBar's value, Sparkline's data) is passed as a function instead, so
-- a change animates and the first build doesn't. Local view state that must
-- outlive a rebuild (Banner's dismissal, ErrorCard's trace) lives in the
-- instance.

local F = require("../../functions")
local render = require("../init")
local a2icons = require("../icon_names")
local icons = require("../../../icons")
local control = require("../../../control")
local HzBadge = require("../../../badge")
local HzResourceChip = require("../../../resource_chip")
local avatar = require("../../../avatar")
local HzStatusPill = require("../../../status_pill")
local HzDeltaPill = require("../../../delta_pill")
local HzStat = require("../../../stat")
local HzSparkline = require("../../../sparkline")
local HzProgressBar = require("../../../progress_bar")
local HzInlineAlert = require("../../../inline_alert")
local HzBanner = require("../../../banner")
local HzEmptyState = require("../../../empty_state")
local HzErrorCard = require("../../../error_card")

local register = render.register

-- hz-literal: icon edges the web renderer passes (views.tsx `icon(p.icon, 12)`
-- for Tag; the Tag's remove button `size-3.5`).
local TAG_ICON = 12
local REMOVE_BOX = 14

-- A key of the props `names` and the reference props `refs`, for
-- `ctx:rebuild` (Hz props read once).
local function shape(ctx, names: { string }, refs: { string }?): () -> string
	return function()
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local parts = {}
		for _, name in names do
			local v = node.props[name]
			if v ~= nil then
				table.insert(parts, name .. "=" .. F.to_text(v))
			end
		end
		for _, name in refs or {} do
			table.insert(parts, name .. "@" .. table.concat(node.lists[name] or {}, ","))
		end
		return table.concat(parts, ";")
	end
end

local function str(v: any): string?
	if v == nil then
		return nil
	end
	return F.to_text(v)
end

local function num(v: any): number?
	return if type(v) == "number" then v else nil
end

-- ---- Data ----

register("Badge", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "label", "tone", "variant", "size", "icon" }), function(): Node
		return HzBadge {
			text = str(ctx:read("label")) or "",
			tone = ctx:read("tone", "accent"),
			variant = ctx:read("variant", "soft"),
			size = ctx:read("size", "md"),
			icon = a2icons.name(ctx:read("icon")),
		}
	end)
end)

-- The web's Tag: a neutral chip (hover_2, muted sm text) with an optional
-- categorical dot, icon and remove button ("Remove <text>"). HzTag is a
-- status label in a tone, without the dot colours or the remove button, so
-- the renderer composes the web's chip from tokens.
register("Tag", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "label", "color", "icon", "onRemove" }), function(): Node
		local text = str(ctx:read("label")) or ""
		local color = ctx:read("color")
		local p: { [any]: any } = {
			shrink = 0,
			h = "$horizon.badge.h",
			px = "$horizon.badge.px",
			gap = "$horizon.badge.gap",
			items = "center",
			rounded = "$radius.full",
			bg = "$horizon.color.hover_2",
			color = "$horizon.color.fg_muted",
		}
		if type(color) == "string" and string.match(color, "^cat%-[1-8]$") then
			table.insert(p, ui.div {
				w = "$horizon.dot",
				h = "$horizon.dot",
				shrink = 0,
				rounded = "$radius.full",
				bg = `$horizon.color.{(string.gsub(color, "-", "_"))}`,
				aria_hidden = true,
			})
		end
		local glyph = a2icons.name(ctx:read("icon"))
		if glyph then
			table.insert(p, icons.svg(glyph :: any, { size = TAG_ICON, aria_hidden = true }))
		end
		table.insert(p, control.text {
			text,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
		})
		local remove = ctx:action("onRemove")
		if remove then
			table.insert(p, ui.div {
				w = REMOVE_BOX,
				h = REMOVE_BOX,
				shrink = 0,
				items = "center",
				justify = "center",
				rounded = "$radius.full",
				color = "$horizon.color.fg_subtle",
				hover = { color = "$horizon.color.fg" },
				role = "button",
				label = `Remove {if text ~= "" then text else "tag"}`,
				focusable = true,
				focus = control.ring,
				on_click = function()
					remove()
				end,
				icons.svg("close", { size = TAG_ICON, aria_hidden = true }),
			})
		end
		return ui.row(p)
	end)
end)

register("ResourceChip", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "name", "monogram", "color", "onClick" }), function(): Node
		local monogram = str(ctx:read("monogram"))
		return HzResourceChip {
			name = str(ctx:read("name")) or "",
			monogram = if monogram ~= "" then monogram else nil,
			color = ctx:read("color", "cat-2"),
			action = ctx:action("onClick"),
			disabled = ctx:prop("disabled", false),
		}
	end)
end)

register("Avatar", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "name", "size", "status", "bot" }), function(): Node
		return avatar.HzAvatar {
			name = str(ctx:read("name")) or "",
			size = num(ctx:read("size")) or 24, -- hz-literal: the catalog's default avatar edge
			status = ctx:read("status"),
			bot = ctx:read("bot") == true,
		}
	end)
end)

register("AvatarStack", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "people", "max", "size" }), function(): Node
		local people = {}
		for _, person in ctx:read("people", {}) do
			if type(person) == "table" then
				table.insert(people, { name = str(person.name) or "" })
			end
		end
		return avatar.HzAvatarStack {
			people = people,
			max = num(ctx:read("max")) or 3, -- hz-literal: the catalog's default count
			size = num(ctx:read("size")) or 24, -- hz-literal: the catalog's default avatar edge
		}
	end)
end)

register("StatusPill", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "status", "label", "detail" }), function(): Node
		return HzStatusPill {
			status = ctx:read("status", "ok"),
			label = str(ctx:read("label")),
			detail = str(ctx:read("detail")),
		}
	end)
end)

-- `delta` is a percent (12.4 shows 12.4%), as the web's.
register("DeltaPill", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "value", "delta", "tone" }), function(): Node
		return HzDeltaPill {
			value = str(ctx:read("value")) or "",
			delta = num(ctx:read("delta")) or 0,
			tone = ctx:read("tone"),
		}
	end)
end)

local function numbers(v: any): { number }
	local out = {}
	if type(v) == "table" then
		for _, x in v do
			if type(x) == "number" then
				table.insert(out, x)
			end
		end
	end
	return out
end

register("Stat", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "label", "value", "delta", "unit", "spark", "tone", "icon" }), function(): Node
		local spark = ctx:read("spark")
		return HzStat {
			label = str(ctx:read("label")) or "",
			value = str(ctx:read("value")) or "—",
			unit = str(ctx:read("unit")),
			delta = num(ctx:read("delta")),
			spark = if spark ~= nil then numbers(spark) else nil,
			tone = ctx:read("tone"),
			icon = a2icons.name(ctx:read("icon")),
		}
	end)
end)

register("Sparkline", function(ctx): Node
	local data = ctx:computed(function(node)
		return numbers(node.props.data)
	end)
	return ctx:rebuild(shape(ctx, { "height", "tone", "area", "animate" }), function(): Node
		return HzSparkline {
			data = function()
				return data:get() or {}
			end,
			height = num(ctx:read("height")) or 32, -- hz-literal: the catalog's default height
			tone = ctx:read("tone", "accent"),
			area = ctx:read("area") ~= false,
			animate = ctx:read("animate") ~= false,
		}
	end)
end)

-- ---- Feedback ----

-- The web's ProgressBar: a row of the label (muted) and the rounded percent
-- (subtle, tabular), 6 over the bar; the row shows when there is a label, or
-- a value to show (`showValue`, not indeterminate). HzProgressBar is the bar.
register("ProgressBar", function(ctx): Node
	local value = ctx:prop("value", 0)
	local max = ctx:prop("max", 100) -- hz-literal: the catalog's default max
	local function percent(): string
		local v, m = value(), max()
		v = if type(v) == "number" then v else 0
		m = if type(m) == "number" then m else 100 -- hz-literal: the catalog's default max
		if m <= 0 then
			return "0%"
		end
		return `{math.round(math.clamp(v, 0, m) / m * 100)}%` -- hz-literal: a percentage
	end
	return ctx:rebuild(shape(ctx, { "max", "indeterminate", "tone", "size", "label", "showValue" }), function(): Node
		local indeterminate = ctx:read("indeterminate") == true
		local label = str(ctx:read("label"))
		local show_value = ctx:read("showValue") ~= false and not indeterminate
		local tone = ctx:read("tone")
		local parts: { [any]: any } = { w_full = true, gap = "$horizon.space.6" }
		if label or show_value then
			table.insert(parts, ui.row {
				w_full = true,
				items = "baseline",
				justify = "between",
				gap = "$horizon.space.12",
				if label
					then control.text {
						label,
						literal = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_muted",
					}
					else ui.div {},
				if show_value
					then control.text {
						percent,
						tabular = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_subtle",
					}
					else nil,
			})
		end
		table.insert(parts, HzProgressBar {
			value = if indeterminate
				then nil
				else function()
					local v = value()
					return if type(v) == "number" then v else 0
				end,
			total = num(ctx:read("max")) or 100, -- hz-literal: the catalog's default max
			tone = if tone == "ink" then "neutral" else tone,
			size = ctx:read("size", "sm"),
			label = label,
		})
		return ui.column(parts)
	end)
end)

register("InlineAlert", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "tone", "title", "text", "icon" }), function(): Node
		return HzInlineAlert {
			tone = ctx:read("tone", "warning"),
			title = str(ctx:read("title")),
			text = str(ctx:read("text")),
			icon = a2icons.name(ctx:read("icon")),
		}
	end)
end)

-- Dismissing runs `onDismiss` (when there is one) and closes the banner, as
-- the web's; the dismissal outlives rebuilds.
register("Banner", function(ctx): Node
	local open = ui.use_state(true)
	return ctx:rebuild(shape(ctx, { "tone", "title", "text", "onDismiss" }, { "action" }), function(): Node
		return HzBanner {
			tone = ctx:read("tone", "info"),
			title = str(ctx:read("title")),
			text = str(ctx:read("text")),
			action = ctx:slot("action"),
			open = open,
			on_dismiss = ctx:action("onDismiss"),
		}
	end)
end)

register("EmptyState", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "title", "description", "icon", "size" }, { "actions" }), function(): Node
		return HzEmptyState {
			title = str(ctx:read("title")),
			description = str(ctx:read("description")),
			icon = a2icons.name(ctx:read("icon")),
			actions = ctx:slot("actions"),
			size = ctx:read("size", "md"),
		}
	end)
end)

register("ErrorCard", function(ctx): Node
	local open = ui.use_state(false)
	return ctx:rebuild(shape(ctx, { "title", "message", "stack", "onRetry", "onReport" }), function(): Node
		return HzErrorCard {
			title = str(ctx:read("title")),
			message = str(ctx:read("message")),
			stack = str(ctx:read("stack")),
			on_retry = ctx:action("onRetry"),
			on_report = ctx:action("onReport"),
			open = open,
		}
	end)
end)

return true
