--!nonstrict
-- Icon names an agent writes, as horizon-zgx icons (horizon/icons.luau): the
-- A2UI Basic Catalog's Material-style names (`arrowBack`, `moreVert`) drawn
-- as the web renderer draws them (horizon-ui packages/a2ui/src/icons.tsx), and
-- HorizonUI's PascalCase icon names (`GitBranch`) as their camelCase cases.

local icons = require("../../icons")

local M = {}

-- The Basic Catalog's names → horizon icons (web: icons.tsx `BASIC`).
M.BASIC = table.freeze({
	accountCircle = "user",
	add = "plus",
	arrowBack = "arrowLeft",
	arrowForward = "arrowRight",
	attachFile = "clip",
	calendarToday = "calendar",
	call = "phone",
	camera = "image",
	check = "check",
	close = "close",
	delete = "trash",
	download = "download",
	edit = "edit",
	event = "calendar",
	error = "error",
	fastForward = "fastForward",
	favorite = "heart",
	favoriteOff = "heartOff",
	folder = "folder",
	help = "help",
	home = "home",
	info = "info",
	locationOn = "mapPin",
	lock = "lock",
	lockOpen = "unlock",
	mail = "mail",
	menu = "menu",
	moreVert = "moreVertical",
	moreHoriz = "more",
	notificationsOff = "bellOff",
	notifications = "bell",
	pause = "pause",
	payment = "creditCard",
	person = "user",
	phone = "phone",
	photo = "image",
	play = "play",
	print = "printer",
	refresh = "refresh",
	rewind = "rewind",
	search = "search",
	send = "paperPlane",
	settings = "settings",
	share = "share",
	shoppingCart = "shoppingCart",
	skipNext = "skipForward",
	skipPrevious = "skipBack",
	star = "star",
	starHalf = "starHalf",
	starOff = "starOff",
	stop = "stop",
	upload = "upload",
	visibility = "eye",
	visibilityOff = "eyeOff",
	volumeDown = "volume1",
	volumeMute = "volumeX",
	volumeOff = "volumeOff",
	volumeUp = "volume2",
	warning = "warning",
})

-- HorizonUI icon names whose horizon-zgx case is not their camelCase.
local HORIZON = table.freeze({
	MoreHorizontal = "more",
	Send = "paperPlane",
	Image = "image",
	Settings = "settings",
	Unlock = "unlock",
	Paperclip = "clip",
	Terminal = "squareTerminal",
	Shield = "shieldPlain",
	GitBranch = "gitBranch",
	ArrowLeft = "arrowLeft",
	ArrowRight = "arrowRight",
	-- (Glyphs the set holds under another name: web Icons.File is Lucide file,
	-- Profiler activity, Context layers, Coverage shield-check, Expand
	-- chevrons-up-down, Sparkle sparkle, Loader loader-circle.)
	File = "filePlain",
	Profiler = "activity",
	Context = "layers",
	Coverage = "shieldCheck",
	Expand = "chevronsUpDown",
	Sparkle = "spark",
	Loader = "run",
})

-- The horizon icon an agent's name stands for, or nil (HorizonUI's name
-- first, as the web renderer looks it up).
function M.name(name: any): string?
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local mapped = HORIZON[name]
	if mapped == nil and string.match(name, "^%u") then
		mapped = string.lower(string.sub(name, 1, 1)) .. string.sub(name, 2) -- hz-literal: a string offset
	end
	if mapped and icons.code[mapped] then
		return mapped
	end
	mapped = M.BASIC[name]
	if mapped and icons.code[mapped] then
		return mapped
	end
	if icons.code[name] then
		return name
	end
	return nil
end

return M
