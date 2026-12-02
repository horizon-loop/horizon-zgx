-- HzAvatar at every size, with presence and as an agent; HzAvatarStack
-- with its overflow chip. Web reference (Avatar, AvatarStack):
-- tools/references/stories.tsx `avatar`.

local horizon = require("@horizon")
local HzAvatar = horizon.HzAvatar
local HzAvatarStack = horizon.HzAvatarStack

local PEOPLE = {
	{ name = "Ada Lovelace" },
	{ name = "Grace Hopper" },
	{ name = "Alan Turing" },
	{ name = "Edsger Dijkstra" },
	{ name = "Barbara Liskov" },
}

return {
	{
		id = "avatar",
		component = "HzAvatar",
		w = 520,
		h = 80,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "center",
				HzAvatar { name = "Ada Lovelace", size = 16 },
				HzAvatar { name = "Grace Hopper", size = 20 },
				HzAvatar { name = "Alan Turing", size = 24, status = "online" },
				HzAvatar { name = "Edsger Dijkstra", size = 32, status = "busy" },
				HzAvatar { name = "Barbara Liskov", size = 40, status = "away" },
				HzAvatar { name = "Claude", size = 32, bot = true },
				HzAvatar { name = "Linus", size = 24, status = "offline" },
				HzAvatarStack { people = PEOPLE },
				HzAvatarStack { people = PEOPLE, max = 4, size = 32 },
			}
		end,
	},
}
