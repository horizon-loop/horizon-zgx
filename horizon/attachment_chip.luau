-- HzAttachmentChip: one attachment: a 24 tall keycap chip (radius key)
-- holding the file icon, the name (sm, truncated, the chip at most 224
-- wide) and the token count or size (subtle, tabular), 6 apart. With
-- `on_remove` it ends in a 16 round remove button (a 12 ×, subtle, ink on
-- hover) (desktop: HorizonDesktop `HzAttachmentChip`,
-- Components/AI/HzAttachmentChip.swift; web: horizon-ui `AttachmentChip`,
-- components/ai/AttachmentChip.tsx).
--
--   HzAttachmentChip { attachment = { id = "a1", name = "Main.kt", tokens = 1240 } }
--   HzAttachmentChip { attachment = file, on_remove = function() remove(file.id) end }
--
-- `attachment` is native `HzAttachment`: `id`, `name`, `kind` (an
-- HzFileIcon kind; from the name when nil), `size` (a label) and `tokens`
-- (a count, shown compact: 1.2k; it wins over `size`).

local HzFileIcon = require("@self/file_icon")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Attachment = {
	id: string,
	name: string,
	kind: HzFileIcon.Kind?,
	size: string?,
	tokens: number?,
}

export type Props = {
	attachment: Attachment,
	on_remove: (() -> ())?,
	disabled: any?,
}

local M = {}

-- A number as JS prints `+x.toFixed(n)`: no trailing zeros or point.
local function trimmed(x: number): string
	local s = string.format("%.2f", x)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

-- hz-literal: the web's `formatTokens` steps: under 1000 as is, then
-- thousands to one decimal (k), then millions to two (M).
function M.format_tokens(n: number): string
	if math.abs(n) < 1000 then
		return tostring(n)
	end
	local k = math.round(n / 100) / 10
	if math.abs(k) < 1000 then
		return `{trimmed(k)}k`
	end
	return `{trimmed(math.round(n / 10000) / 100)}M`
end

-- hz-literal: the remove glyph's 12 edge (web `size-3`, a literal there).
local CLOSE = 12

local function render(props: Props): Node
	local a = props.attachment
	local detail = if a.tokens ~= nil then M.format_tokens(a.tokens) else a.size
	local p: { [any]: any } = {
		shrink = 0,
		h = "$horizon.attachment.h",
		max_w = "$horizon.attachment.max_w",
		pl = "$horizon.space.8",
		pr = if props.on_remove then "$horizon.space.4" else "$horizon.space.8",
		gap = "$horizon.space.6",
		items = "center",
		color = "$horizon.color.fg",
		role = "listitem",
		label = if detail then `{a.name}, {detail}` else a.name,
		HzFileIcon { kind = a.kind or HzFileIcon.kind_from_name(a.name) },
		control.text {
			a.name,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			truncate = true,
		},
	}
	if detail then
		table.insert(
			p,
			control.text {
				detail,
				literal = true,
				shrink = 0,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				tabular = true,
				color = "$horizon.color.fg_subtle",
			}
		)
	end
	if props.on_remove then
		local function is_disabled(): boolean
			return control.value(props.disabled) == true
		end
		table.insert(
			p,
			ui.div {
				role = "button",
				label = `Remove {a.name}`,
				w = "$horizon.attachment.remove",
				h = "$horizon.attachment.remove",
				shrink = 0,
				items = "center",
				justify = "center",
				rounded = "$radius.full",
				color = "$horizon.color.fg_subtle",
				hover = { color = "$horizon.color.fg" },
				focusable = function(): boolean
					return not is_disabled()
				end,
				focus = control.ring,
				disabled = is_disabled,
				opacity = function(): number
					return if is_disabled() then control.DISABLED_OPACITY else 1
				end,
				on_click = function()
					if not is_disabled() and props.on_remove then
						props.on_remove()
					end
				end,
				icons.svg("close", { size = CLOSE, aria_hidden = true }),
			}
		)
	end
	return ui.row(hzDepth("key", p))
end

M.render = render

local HzAttachmentChip = ui.component(render)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzAttachmentChip(props)
	end,
})
