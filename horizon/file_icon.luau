-- HzFileIcon: a file or folder icon. Structural kinds (folders, a module, an
-- image, a plain file) draw a tinted Lucide glyph; languages a 15 × 15
-- two-letter monogram badge, 7-point bold on the kind's categorical colour
-- with a lit top edge (desktop: HorizonDesktop `HzFileIcon`,
-- Components/Data/HzFileIcon.swift; web: horizon-ui `FileIcon`,
-- icons/fileTypes.tsx). Decorative: hidden from assistive technology.
--
--   HzFileIcon { kind = "kotlin" }
--   HzFileIcon { kind = HzFileIcon.kind_from_name("src/App.tsx"), size = 14 }

local control = require("@self/control")
local icons = require("@self/icons")

export type Kind =
	"folder"
	| "folder-open"
	| "module"
	| "source-folder"
	| "test-folder"
	| "resources"
	| "ts"
	| "tsx"
	| "js"
	| "jsx"
	| "json"
	| "css"
	| "html"
	| "md"
	| "kotlin"
	| "java"
	| "go"
	| "rust"
	| "python"
	| "swift"
	| "yaml"
	| "toml"
	| "xml"
	| "sql"
	| "shell"
	| "docker"
	| "git"
	| "lock"
	| "image"
	| "env"
	| "config"
	| "file"

export type Props = {
	kind: Kind?,
	-- The glyph's edge (a monogram badge is always 15 × 15, as the web's).
	size: number?,
}

-- File extensions (web EXT, desktop `extensions`).
local EXT: { [string]: Kind } = {
	ts = "ts",
	mts = "ts",
	cts = "ts",
	tsx = "tsx",
	js = "js",
	mjs = "js",
	cjs = "js",
	jsx = "jsx",
	json = "json",
	jsonc = "json",
	css = "css",
	scss = "css",
	html = "html",
	htm = "html",
	md = "md",
	mdx = "md",
	kt = "kotlin",
	kts = "kotlin",
	java = "java",
	go = "go",
	rs = "rust",
	py = "python",
	swift = "swift",
	yaml = "yaml",
	yml = "yaml",
	toml = "toml",
	xml = "xml",
	sql = "sql",
	sh = "shell",
	bash = "shell",
	zsh = "shell",
	lock = "lock",
	png = "image",
	jpg = "image",
	jpeg = "image",
	gif = "image",
	svg = "image",
	webp = "image",
	env = "env",
	config = "config",
	conf = "config",
	cfg = "config",
	ini = "config",
}

local LOCKS = {
	["package-lock.json"] = true,
	["yarn.lock"] = true,
	["pnpm-lock.yaml"] = true,
	["cargo.lock"] = true,
	["go.sum"] = true,
}

-- Monograms of the language kinds (web MONO).
local MONO: { [string]: string } = {
	ts = "TS",
	tsx = "TX",
	js = "JS",
	jsx = "JX",
	json = "{}",
	css = "CS",
	html = "<>",
	md = "MD",
	kotlin = "KT",
	java = "JV",
	go = "GO",
	rust = "RS",
	python = "PY",
	swift = "SW",
	yaml = "YM",
	toml = "TM",
	xml = "XM",
	sql = "SQ",
	shell = "SH",
	docker = "DK",
	git = "GT",
	lock = "LK",
	env = "EV",
	config = "CF",
}

-- Glyphs of the structural kinds (web GLYPH).
local GLYPH: { [string]: icons.Name } = {
	folder = "folder",
	["folder-open"] = "folderOpen",
	["source-folder"] = "folder",
	["test-folder"] = "folder",
	resources = "folder",
	module = "box",
	image = "image",
	file = "filePlain",
}

local function cat(n: number): string
	return `$horizon.color.cat_{n}`
end

-- Each kind's colour (web COLOR): the badge's fill, or the glyph's tint.
-- hz-literal: the categorical colours' numbers (cat_1…cat_8), no size.
local COLOR: { [string]: string } = {
	folder = "$horizon.color.fg_subtle",
	["folder-open"] = "$horizon.color.fg_subtle",
	file = "$horizon.color.fg_subtle",
	module = cat(1),
	["source-folder"] = cat(1),
	ts = cat(1),
	tsx = cat(1),
	js = cat(1),
	jsx = cat(1),
	kotlin = cat(2),
	swift = cat(2),
	image = cat(3),
	html = cat(3),
	css = cat(3),
	java = cat(4),
	rust = cat(4),
	resources = cat(5),
	json = cat(5),
	yaml = cat(5),
	toml = cat(5),
	env = cat(5),
	["test-folder"] = cat(6),
	go = cat(6),
	python = cat(6),
	config = cat(6),
	shell = cat(6),
	xml = cat(7),
	sql = cat(7),
	docker = cat(7),
	md = cat(8),
	lock = cat(8),
	git = cat(8),
}

local function render(props: Props): Node
	local kind = props.kind or "file"
	local color = COLOR[kind]
	assert(color, `HzFileIcon: no kind "{kind}"`)
	local mono = MONO[kind]
	if mono then
		return ui.div {
			w = "$horizon.file_icon.box",
			h = "$horizon.file_icon.box",
			shrink = 0,
			items = "center",
			justify = "center",
			rounded = "$horizon.radius.chip",
			bg = color,
			inset_shadow = "$horizon.inset.hi",
			aria_hidden = true,
			control.text {
				mono,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.file_icon.text",
				line_height = "$horizon.file_icon.text",
				letter_spacing = "$horizon.file_icon.tracking",
				weight = "$horizon.file_icon.weight",
				color = "$horizon.color.fg_on_accent",
			},
		}
	end
	return icons.svg(GLYPH[kind], { size = props.size, tint = color, aria_hidden = true })
end

local M = {}

-- The kind a file name implies (web `fileKindFromName`, desktop
-- `HzFileKind.from(name:)`); unknown names are "file".
-- hz-literal: string offsets (the prefixes' lengths).
function M.kind_from_name(filename: string): Kind
	local name = string.lower(string.match(filename, "[^/]*$") or filename)
	if name == "dockerfile" or string.sub(name, 1, 11) == "dockerfile." or name == "docker-compose.yml" or name == "docker-compose.yaml" then
		return "docker"
	end
	if LOCKS[name] then
		return "lock"
	end
	if string.sub(name, 1, 4) == ".git" then
		return "git"
	end
	if name == ".env" or string.sub(name, 1, 5) == ".env." then
		return "env"
	end
	local ext = string.match(name, "%.([^.]+)$")
	return if ext then EXT[ext] or "file" else "file"
end

M.render = render

local HzFileIcon = ui.component(render)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzFileIcon(props)
	end,
})
