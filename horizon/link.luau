-- HzLink: an inline text link, the accent ink (or the muted ink for quiet
-- secondary navigation), underlined under the pointer; `external` adds the
-- external-link glyph (web: horizon-ui `Link`, components/actions/Link.tsx;
-- A2UI `Link`; no HorizonDesktop file).
--
--   HzLink { label = "Open documentation", href = "https://horizon.example/docs", external = true }
--   HzLink { label = "Status page", action = show_status, muted = true }
--
-- The text is a zgx link run (`ui.rich` span): a click (or Return while it
-- has focus) calls `action`, then opens `href` with the system's handler
-- when it is a web or mail link, as a browser's `<a>` does; its context
-- menu opens or copies it. Nothing is fetched.

local control = require("@self/control")
local icons = require("@self/icons")

export type Props = {
	label: string,
	href: string?,
	action: (() -> ())?,
	external: boolean?,
	muted: boolean?,
}

-- hz-literal: the glyph's 14 (web `size-3.5`) and the underline 2 below the
-- baseline (web `underline-offset-2`): literals there too.
local GLYPH = 14
local OFFSET = 2

return ui.component(function(props: Props): Node
	local color = if props.muted then "$horizon.color.fg_muted" else "$horizon.color.accent_fg"
	local hover = if props.muted then "$horizon.color.fg" else "$horizon.color.accent_fg"
	local action = props.action
	local span = ui.span {
		props.label,
		href = props.href,
		color = color,
		underline = false,
		underline_offset = OFFSET,
		hover = { underline = true, color = hover },
		-- (Its `action` first; the `href` opens after it.)
		on_click = function(): boolean?
			if action then
				action()
			end
			return nil
		end,
	}
	local row: { [any]: any } = {
		items = "center",
		gap = "$horizon.space.4",
		rounded = "$horizon.radius.chip",
		shrink = 0,
		control.rich {
			span,
			font = "$horizon.font.sans",
			-- (The web's link inherits the root's `text-hz-base`.)
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
		},
	}
	if props.external then
		table.insert(row, icons.svg("externalLink", { size = GLYPH, tint = color }))
	end
	return ui.row(row)
end)
