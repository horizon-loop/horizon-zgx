# horizon/openui: OpenUI Lang 1.0 for horizon-zgx

A model writes a UI as an [OpenUI Lang](https://www.openui.com/docs/openui-lang) program (spec 1.0) with HorizonUI's
component library; a **session** parses it in Luau as it streams in, evaluates it and keeps its state, forms,
actions and queries; **`HzOpenUISurface`** draws it with the renderers `horizon.a2ui` draws A2UI surfaces with (the
same views, nothing converted to A2UI). The parser and runtime are a Luau port of horizon-gpui's `horizon-openui`
crate, itself a port of `@openuidev/lang-core` 1.3.0 (same parse results, errors, evaluation and conformance results).

The library rules hold: no network, no host calls (`ui.call`, `ui.invoke`, `ui.action`), no `ui.shared` keys. The
app owns the transport and the tools.

## Sessions

```lua
local horizon = require("@horizon")
local openui = horizon.openui

local session = openui.session {
	id = "chat-42",                         -- optional: the user's edits survive zgx reloads (below)
	on_action = function(event, text) end,  -- lang-core's ActionEvent (plain) and its JSON
	on_errors = function(errors, text) end, -- the errors once the stream ends; {} when a new stream begins
	on_state = function(state, text) end,   -- the state after a user edit, @Set or @Reset
	tools = function(tool, args, done) end, -- Query and Mutation calls: done(true, result) or done(false, failure)
	library = nil,                          -- default openui.library(), HorizonUI's (67 components, root Column)
	state = nil,                            -- a state saved from on_state (its JSON text or plain data) to restore
}

-- as the reply streams in (the whole reply so far), and once more with `false` when it ends:
session:update(reply_so_far, true)
session:update(reply, false)
-- or chunk by chunk:
session:append(delta)
session:finish()

return openui.HzOpenUISurface { session = session, w_full = true }
-- at a UI size of its own (HzTheme `scale`); left out, the enclosing one:
-- openui.HzOpenUISurface { session = session, scale = "small" }
```

- `session:update(text, streaming)` takes the whole message so far: appended when it extends the last text, otherwise
  it replaces the message (an edit, a regenerated reply: the state and query results carry over, running plans stop).
  While streaming, what has arrived draws (statements complete as their lines end; the pending one is parsed again
  with each chunk); queries wait and no error is reported. `streaming` false ends the stream: queries run and the
  errors are reported.
- **Events** (`on_action`): lang-core's `ActionEvent` as plain data, `{ type, params, humanFriendlyMessage,
  formState?, formName? }`, and its exact JSON. `type` is `continue_conversation` (send `humanFriendlyMessage`, and
  `params.context` if any, to the assistant), `open_url` (`params.url`, a user gesture) or a custom action's name
  with its `params`. A press of a component with no action sends its label (`<Component>.<prop>`, plus ` <JSON>` of
  the item's data for an item action: `Tree.onNodeClick {"nodeId":"src"}`), as the web's renderer does.
- **Errors** (`on_errors`, `session:errors()`): lang-core's `OpenUIError` objects (`source`, `code`, `message`,
  `statementId?`, `component?`, `path?`, `toolName?`, `hint?`, `severity?`): send them to the model to fix its
  program. Reported when the list changes, and once with an empty list when a new stream begins after errors.
- **State** (`on_state`, `session:state()`): `$variables` (bound two-way props, `@Set`, `@Reset`) and form fields
  (`<statement>.<prop>`: a two-way prop given a literal), as plain data and JSON. Hand the JSON back as `state` to
  restore a message later.
- **Tools** (`tools`): `Query(tool, args, defaults, refresh)` and `Mutation(tool, args)` call
  `tools(tool, args, done)`; answer with `done(true, result)` (plain data), or `done(false, failure)`: a message (a
  `tool-error`), `{ available = { names… } }` (an unknown tool: `tool-not-found`) or `{ mcp = message }` (an MCP
  tool's error). `done` may be called later (an async tool). A query reads its defaults until it has an answer and is
  fetched again when its args change; one with `refresh` (seconds, at least 1) polls while an `HzOpenUISurface`
  shows the session. Without `tools` queries read their defaults and mutations do not run.
  `session:retry_queries()` fetches the failed ones again; `session:close()` stops queries and plans (the message
  left the screen).
- `session.runtime` is the runtime (below); `session:snapshot()` and `session:subscribe(fn) -> unsubscribe` are what
  the view reads.

### Reloads

`openui.session { id = "chat-42", … }` keeps a record in `ui.state` (or in `store = { get(key), set(key, record) }`):
the state as JSON after each user edit, and the errors last reported. The session made after a reload, given the
same id, restores the state before the app replays the message (`$variables` win over their declared defaults, form
fields come back), and does not report the same errors again. Nothing else needs replaying: an OpenUI message sends
nothing until the user acts. Without an id nothing is kept.

### In Zeron's app (Apollo)

The app owns the stream and the agent; this glue belongs to the app, never to `horizon/`:

```lua
local reply = ui.shared("apollo.openui.reply", { text = "", streaming = true })
local session = openui.session {
	id = "apollo.openui." .. message_id, -- stable across reloads: the user's edits survive them
	on_action = function(_, text) ui.invoke("openui.action", text) end,
	on_errors = function(_, text) ui.invoke("openui.errors", text) end,
}
ui.effect(function()
	local r = reply:get()
	session:update(r.text, r.streaming)
end)
return openui.HzOpenUISurface { session = session, w_full = true }
```

## How the views get their props

The session builds, for each evaluated element, the snapshot node an A2UI instance has (horizon/a2ui/API.md,
"Writing a component renderer"), as the web's `@horizonloop/a2ui/openui` hands its views their props:

- every element in the props (a child slot, a list of children, a component inside a list item: `tabs[i].child`,
  `items[i].content`) is a child instance keyed by its path from the root (`root/children.0/tabs.1.child`); the prop
  holds that key where an A2UI component holds a child id, and `ctx:children`, `ctx:slot` and `ctx:child` draw it;
- two-way props (those whose signature prints `$binding<…>`) always write: a bound `$variable` is read and written, a
  literal is the field `<statement or component>.<prop>`'s first value (react-lang `useStateField`);
- action props read as a marker table (`ctx:action` and `ctx:has_action` see it); a data object with a `steps` list
  (a Blueprint flow) is data;
- validation rules (`rules`) check the component's first two-way prop: the first failing rule shows in
  `ctx:checks()` once the user has changed the value (HorizonUI's library has no form);
- any other prop a view writes (an open tab, an expanded item) is view state, as in A2UI.

No renderer knows which language it draws. An OpenUI Row has no `weight`; the Row renderer lays such a row out as the
web does (each child at its content width, a single-line field 190 wide), so A2UI rows without weights draw so too.

## The parser and runtime

Pure Luau, no `ui.*` (`openui.lang.*`): ports of horizon-gpui's `lang/` modules, one per lang-core file, and its
`runtime.rs`.

| Module | What | lang-core |
| --- | --- | --- |
| `value` | values with JavaScript's semantics (`undefined`, `typeof`, `==`, `String(v)`, `Number(v)`), JSON | |
| `ast` | the expression tree | `parser/ast.ts` |
| `lexer` | tokens, `autoClose`, the statement splitter | `parser/lexer.ts`, `statements.ts` |
| `expressions` | the Pratt expression parser | `parser/expressions.ts` |
| `builtins` | `@Count`… `@Each`, the action steps, `@Sort`'s collation | `parser/builtins.ts` |
| `library` | a `LibrarySpec` as the parser's catalog; `library.horizon()` | `library.ts` |
| `validation` | schema checks and their messages | `parser/validation.ts` |
| `materialize` | references resolved, args named and checked | `parser/materialize.ts` |
| `parser` | `parse(text, library)`, `stream(library)` (`push`, `set`, `result`), `strip_fences` | `parser/parser.ts` |
| `evaluator` | expressions, element props with bindings kept | `runtime/evaluator.ts`, `evaluate-*.ts` |
| `store` | `$variables` and fields | `runtime/store.ts` |
| `rules` | validation rules (`required`, `email`, `url`, `numeric`, `min`, `max`, `minLength`, `maxLength`, `pattern`) | `utils/validation.ts` |
| `queries` | Query and Mutation calls | `runtime/queryManager.ts` |
| `merge` | an edit patch merged into a program | `parser/merge.ts` |
| `serialize` | a tree back to OpenUI Lang | `parser/serialize.ts` |
| `runtime` | one message: text, parse, state, forms, actions, queries, errors (`Runtime.new(library, has_tools)`) | react-lang `useOpenUIState` |

Values: `undefined` and `null` are `value.UNDEF` and `value.NULL`; booleans, numbers and strings are Luau's; arrays,
objects (insertion-ordered: `{ k = "obj", keys, map }`), elements, expressions, bindings and plans are tables with a
`k` kind. `value.to_json(v)` and `value.from_json(j)` convert to and from `a2ui.json` values.
`library_spec.luau` holds horizon-ui's `openui/library.json` as text, generated by `tools/openui_suites.py`
(`--check`).

Where it differs from lang-core:

- Values are typed: an action plan is a plan of typed steps, so a data object with a `steps` list stays an object and
  keeps all its fields (a Blueprint flow), as lang-core keeps it.
- A plain list of actions in an action prop is data the component receives, with no error, as in lang-core (spec
  1.0, section 6.3).
- Strings are UTF-8: a lone UTF-16 surrogate escape (`"\uD800"`) reads as U+FFFD.
- `@Sort` compares text with a root-collation approximation (base letters, then accents, then case), not ICU.
- The `pattern` rule matches with `horizon.a2ui`'s ECMAScript regex subset; a pattern outside it passes, as an
  invalid `RegExp` does. The `url` rule approximates WHATWG `new URL`.
- OpenUI Cloud response bundles (`]]>openui:` markers, `openui-js` scripts) are not read: only OpenUI Lang.
- Queries poll at most once a second.

**Conformance:** `tests/openui.test.luau` runs OpenUI's spec 1.0 cases (59 programs, 12 interaction cases) and
HorizonUI's fixtures (9 programs, 27 streams), from horizon-ui's `openui/` (`tools/openui_suites.py` converts them).
**Cost:** `tests/openui_stream.test.luau` streams the largest fixture one token per chunk and fails when a chunk's
parse takes a frame (docs/OpenUI.md has the numbers).
