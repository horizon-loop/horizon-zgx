-- HzInlineAlert: a tinted callout placed inside content, a note or warning
-- about what is around it (web: horizon-ui `InlineAlert`,
-- components/feedback/InlineAlert.tsx; A2UI `InlineAlert`).
--
--   HzInlineAlert { tone = "warning", title = "Unsaved changes", text = "3 files have changes that aren't committed." }
--   HzInlineAlert { tone = "danger", title = "Request failed", text = "…", HzButton { title = "Retry", size = "sm" } }
--
-- The tone's soft fill and text with a hairline ring in its hue (web
-- `ring-1`), radius card, padding 12; the tone's glyph (or `icon`) 2 down,
-- 10 before a column of the title (semibold) over the text (2 below it),
-- both base, wrapping; children go under the text. `danger` is announced as
-- an alert, the other tones as a status.

local callout = require("@self/callout")
local control = require("@self/control")
local icons = require("@self/icons")

export type Props = {
	tone: callout.Tone?,
	title: string?,
	-- The message (web children, A2UI `text`).
	text: string?,
	icon: icons.Name?,
	[number]: Node,
	children: { Node }?,
}

local function line(text: string, props: { [string]: any }?): Node
	local p: { [any]: any } = {
		text,
		literal = true,
		wrap = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
	}
	for k, v in props or {} do
		p[k] = v
	end
	return control.text(p)
end

return ui.component(function(props: Props): Node
	local tone: callout.Tone = props.tone or "warning"
	local look = callout.of(tone)
	local body: { [any]: any } = { grow = 1, min_w = 0 }
	if props.title then
		table.insert(body, line(props.title, { weight = "$horizon.weight.semibold" }))
	end
	if props.text then
		table.insert(body, line(props.text, { mt = if props.title then "$horizon.space.2" else nil }))
	end
	for _, child in props.children or {} do
		table.insert(body, child)
	end
	return ui.row {
		w_full = true,
		role = callout.role(tone),
		items = "start",
		gap = "$horizon.space.10",
		p = "$horizon.space.12",
		rounded = "$horizon.radius.card",
		bg = look.bg,
		color = look.fg,
		-- Web `ring-1`: a 1-point ring just outside the edge.
		outline = 1,
		outline_offset = 0,
		outline_color = look.ring,
		class = "hz-inline-alert",
		ui.row {
			mt = "$horizon.space.2",
			shrink = 0,
			aria_hidden = true,
			icons.svg((props.icon or look.glyph) :: any, { tint = look.icon }),
		},
		ui.column(body),
	}
end)
