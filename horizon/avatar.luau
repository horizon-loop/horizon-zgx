-- HzAvatar: a person or an agent. Initials (semibold, on-fill) on a
-- categorical colour picked from the name, or the Bot glyph on the AI
-- gradient; an optional presence dot on the corner, ringed with the surface
-- colour. Sizes 16, 20, 24, 32, 40 (desktop: HorizonDesktop `HzAvatar`,
-- Components/Data/HzAvatar.swift; web: horizon-ui `Avatar`,
-- components/data/Avatar.tsx; remote pictures are not drawn: no network).
--
-- HzAvatarStack: overlapping avatars, each ringed with the surface colour,
-- and a "+N" chip for the rest (web `AvatarStack`; no desktop counterpart).
--
--   HzAvatar { name = "Ada Lovelace", size = 32, status = "online" }
--   HzAvatar { name = "Claude", bot = true }
--   HzAvatarStack { people = { { name = "Ada Lovelace" }, { name = "Grace Hopper" } }, max = 3 }

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Status = "online" | "busy" | "away" | "offline"

export type Props = {
	name: string,
	-- 16, 20, 24, 32 or 40 (others take the nearest step's type).
	size: number?,
	status: Status?,
	bot: boolean?,
}

export type Person = { name: string }

export type StackProps = {
	people: { Person },
	max: number?,
	size: number?,
}

-- hz-literal: the avatar sizes (web AvatarSize) and where the desktop's
-- type steps change between them; the default size; the name hash (web
-- `hash`: h * 31 + code point, unsigned 32-bit) over the eight colours.
local DEFAULT = 24
local function step(size: number): string
	if size < 18 then
		return "16"
	elseif size < 22 then
		return "20"
	elseif size < 28 then
		return "24"
	elseif size < 36 then
		return "32"
	end
	return "40"
end
local function hue(name: string): string
	local h = 0
	for _, cp in utf8.codes(name) do
		h = (h * 31 + cp) % 4294967296
	end
	return `$horizon.color.cat_{h % 8 + 1}`
end

-- The web's initials: the first letters of the first and last word, or the
-- first two of a single word, upper-cased (words split on anything not a
-- letter or a digit; non-ASCII letters count as letters).
local function first(word: string): string
	for _, cp in utf8.codes(word) do
		return utf8.char(cp)
	end
	return ""
end
local function initials(name: string): string
	local words = {}
	for word in string.gmatch(name, "[%w\128-\255]+") do
		table.insert(words, word)
	end
	local letters = ""
	if #words > 1 then
		letters = first(words[1]) .. first(words[#words])
	elseif words[1] then
		local word = words[1]
		letters = first(word)
		letters ..= first(string.sub(word, #letters + 1))
	end
	return string.upper(letters)
end

local STATUS: { [Status]: string } = {
	online = "$horizon.color.success",
	busy = "$horizon.color.danger",
	away = "$horizon.color.warning",
	offline = "$horizon.color.fg_subtle",
}

local function type_props(key: string, color: string): { [string]: any }
	-- (leading-none: the line is the type's size.)
	return {
		font = "$horizon.font.sans",
		text_size = `$horizon.avatar.{key}.text`,
		line_height = `$horizon.avatar.{key}.text`,
		weight = "$horizon.weight.semibold",
		color = color,
	}
end

local function render(props: Props): Node
	local size = props.size or DEFAULT
	local key = step(size)
	local face: { [any]: any } = {
		w = size,
		h = size,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		overflow = "hidden",
	}
	if props.bot then
		for k, v in hzDepth.ai_fill() do
			face[k] = v
		end
		table.insert(
			face,
			icons.svg("bot", { size = `$horizon.avatar.{key}.glyph`, tint = "$horizon.color.on_fill", aria_hidden = true })
		)
	else
		face.bg = hue(props.name)
		local t = type_props(key, "$horizon.color.on_fill")
		table.insert(t, initials(props.name))
		t.literal = true
		table.insert(face, control.text(t))
	end
	local p: { [any]: any } = {
		relative = true,
		shrink = 0,
		w = size,
		h = size,
		role = "img",
		label = if props.name ~= "" then props.name else nil,
		ui.div(face),
	}
	if props.status then
		local dot = `$horizon.avatar.{key}.dot`
		table.insert(
			p,
			ui.div {
				absolute = true,
				right = 0,
				bottom = 0,
				w = dot,
				h = dot,
				rounded = "$radius.full",
				bg = STATUS[props.status],
				outline = "$horizon.avatar.ring",
				outline_color = "$horizon.color.surface",
				aria_hidden = true,
			}
		)
	end
	return ui.div(p)
end

-- An avatar in a stack, ringed with the surface colour (`ring-2
-- ring-hz-surface`), all but the first pulled over the one before.
local function ringed(child: Node, size: number, pulled: boolean): Node
	return ui.div {
		shrink = 0,
		w = size,
		h = size,
		rounded = "$radius.full",
		outline = "$horizon.avatar.ring",
		outline_color = "$horizon.color.surface",
		ml = if pulled then "$horizon.avatar.overlap" else nil,
		child,
	}
end

-- hz-literal: the web AvatarStack's default `max`.
local MAX = 3

local function stack(props: StackProps): Node
	local size = props.size or DEFAULT
	local max = props.max or MAX
	local p: { [any]: any } = { items = "center", shrink = 0 }
	for i, person in props.people do
		if i > max then
			break
		end
		table.insert(p, ringed(render { name = person.name, size = size }, size, i > 1))
	end
	local extra = #props.people - math.min(#props.people, max)
	if extra > 0 then
		local t = type_props(step(size), "$horizon.color.fg_muted")
		table.insert(t, `+{extra}`)
		t.tabular = true
		t.literal = true
		table.insert(
			p,
			ringed(
				ui.div {
					w = size,
					h = size,
					items = "center",
					justify = "center",
					rounded = "$radius.full",
					bg = "$horizon.color.hover_2",
					role = "img",
					label = `{extra} more`,
					control.text(t),
				},
				size,
				#p > 0
			)
		)
	end
	return ui.row(p)
end

return {
	HzAvatar = ui.component(render),
	HzAvatarStack = ui.component(stack),
	-- The web's `initials(name)` (HzResourceChip's monogram too).
	initials = initials,
}
