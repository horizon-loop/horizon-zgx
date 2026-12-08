--!nonstrict
-- OpenUI Lang for horizon-zgx: a model writes a UI as an OpenUI Lang program
-- (https://www.openui.com/docs/openui-lang, spec 1.0) with HorizonUI's
-- component library; this module parses it in Luau, evaluates it, and draws
-- it with the renderers `horizon.a2ui` draws A2UI surfaces with. The public
-- API is in API.md beside this file.
--
--   local openui = require("@horizon").openui
--   local session = openui.session { on_action = function(event) … end }
--   session:update(reply_so_far, true) -- as the reply streams in, and once with `false` when it ends
--   return openui.HzOpenUISurface { session = session }
--
-- The parser and runtime (`lang`) are a Luau port of horizon-gpui's
-- `horizon-openui` (itself a port of `@openuidev/lang-core` 1.3.0, MIT,
-- github.com/thesysdev/openui, tag `@openuidev/lang-core@1.3.0`, commit
-- `fa0fc41`). Where it differs from lang-core:
-- - Values are typed: an action plan is a plan of typed steps, so a data
--   object with a `steps` list stays an object and keeps all its fields (a
--   Blueprint flow), as lang-core keeps it.
-- - A plain list of actions in an action prop is data the component
--   receives, with no error, as in lang-core (spec 1.0, section 6.3).
-- - Strings are UTF-8: a lone UTF-16 surrogate escape (`"\uD800"`) reads as U+FFFD.
-- - `@Sort` compares text with a root-collation approximation (base
--   letters, then accents, then case), not ICU.
-- - The `pattern` rule matches with `horizon.a2ui`'s ECMAScript regex
--   subset; a pattern outside it passes, as an invalid `RegExp` does. The
--   `url` rule approximates WHATWG `new URL`.
-- - OpenUI Cloud response bundles (`]]>openui:` markers, `openui-js`
--   scripts) are not read: only OpenUI Lang.
-- - Queries poll at most once a second.

local Lib = require("@self/library")
local render = require("@self/render")

return table.freeze({
	-- Sessions and their view.
	session = render.session,
	HzOpenUISurface = render.HzOpenUISurface,
	-- HorizonUI's library (67 components, root `Column`), parsed once, and
	-- the spec text it is parsed from: what the backend builds the model's
	-- system prompt from.
	library = Lib.horizon,
	LIBRARY_JSON = require("@self/library_spec"),
	-- The parser and runtime, for hosts and tests.
	lang = table.freeze({
		value = require("@self/value"),
		ast = require("@self/ast"),
		error = require("@self/error"),
		lexer = require("@self/lexer"),
		expressions = require("@self/expressions"),
		builtins = require("@self/builtins"),
		library = Lib,
		validation = require("@self/validation"),
		materialize = require("@self/materialize"),
		parser = require("@self/parser"),
		evaluator = require("@self/evaluator"),
		store = require("@self/store"),
		rules = require("@self/rules"),
		queries = require("@self/queries"),
		merge = require("@self/merge"),
		serialize = require("@self/serialize"),
		runtime = require("@self/runtime"),
	}),
})
