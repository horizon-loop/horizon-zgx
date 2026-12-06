# horizon/a2ui: A2UI 1.0 for horizon-zgx

An agent sends A2UI 1.0 messages (a flat list of components from a catalog, plus a data model); a **session** applies
them and keeps each surface resolved; **`HzA2uiSurface`** draws one surface with horizon-zgx components; the user's
actions, agent function calls and errors go back through the app's `on_send`. A Luau port of horizon-gpui's
`horizon-a2ui` crate (same validation, errors, functions, regex subset and conformance results).

The library rules hold: no network, no host calls (`ui.call`, `ui.invoke`, `ui.action`), no `ui.shared` keys. The
app owns the transport.

## Sessions

```lua
local horizon = require("@horizon")
local a2ui = horizon.a2ui

local session = a2ui.session {
	-- every renderer → agent message: `message` plain Luau (null keys dropped), `text` its exact JSON,
	-- `data_model` the `a2uiRendererDataModel` metadata when a surface asked for `sendDataModel`
	on_send = function(message, text, data_model) end,
	open_url = function(url) end,       -- `openUrl` calls (user gestures); nil ignores them
	validation = "relaxed",             -- "relaxed" (progressive rendering, default), "strict", or a config table
	catalogs = nil,                     -- default { a2ui.catalog.basic(), a2ui.catalog.horizon() }
	functions = { getScreenSize = function(args, ctx) return a2ui.json.obj("w", 1200) end },
	null = ui.null,                     -- what a JSON null in a list becomes in snapshots (default false)
}

local errors = session:process(text)   -- one envelope, an array, {"messages": […]} or JSON Lines; or a table
return a2ui.HzA2uiSurface { session = session, surface = "main", w_full = true }
-- at a UI size of its own (HzTheme `scale`); left out, the enclosing one:
-- a2ui.HzA2uiSurface { session = session, surface = "main", scale = "small" }
```

- `session:process(input)` applies messages and returns the errors (each also sent as an `error` message). A failing
  message changes nothing; in JSON Lines, later lines still apply. Tables (`ui.json.decode` output) are accepted;
  text is better: zgx's decoder loses key order and `null`, which the core's own reader (`a2ui.json`) keeps.
- `session:surface_ids()`, `session:snapshot(id)`, `session:subscribe(fn(id)) -> unsubscribe`,
  `session:capabilities(include_inline)` (`a2uiRendererCapabilities`), `session.processor` (the protocol core).
- A session lives as long as the script that made it. After a reload the app replays its messages (they are
  deterministic), so keep them, not the session. To keep the user's edits too, give the session an `id` (below).

### Reloads

`a2ui.session { id = "chat", … }` keeps a record in `ui.state` (or in `store = { get(key), set(key, record?) }`):
how many messages the session applied and their rolling hash, a journal of the user's data model writes (two-way
bindings, local function calls in actions; each after the message it followed, coalesced to the last value per path
between two messages) and each surface's agent calls. The session made after a reload, given the same id, replays:

- it applies each journaled write after the same message, so agent updates and user edits interleave as they did;
- it sends nothing (no `callAgentFunction` or `error` again) and draws nothing until it reaches the recorded count,
  then takes the agent calls back (calls made before the reload settle when their answers arrive; nothing is asked
  twice) and draws once;
- messages that differ from the recorded ones (another hash) drop the journal: the session goes on as a fresh one;
- `session:caught_up()` says the app has replayed everything it had: a replay still short of the recorded count is
  dropped then (a user's first action says it too).

Past `journal_cap` (2000) distinct edits the record is dropped and the session keeps nothing more. Without an id
nothing is kept (a reload starts from the messages alone).

### In Zeron's app (Apollo)

Rust appends raw JSON/JSONL to a shared inbox; an app-level effect drains it into the session; outbound messages go
to a host action. This glue belongs to the app, never to `horizon/`:

```lua
local inbox = ui.shared("apollo.a2ui.inbox", {} :: { { seq: number, text: string } })
local session = a2ui.session {
	id = "apollo.chat", -- stable across reloads: the user's edits survive them
	on_send = function(_, text) ui.invoke("a2ui.send", text) end,
	open_url = function(url) ui.open_url(url) end,
}
local cursor = 0
ui.effect(function()
	for _, entry in inbox:get() do
		if entry.seq > cursor then
			cursor = entry.seq
			session:process(entry.text)
		end
	end
	session:caught_up() -- the inbox is drained: a reload's replay is over
end)
```

## The protocol core

Pure Luau, no `ui.*` (`a2ui.processor`, `a2ui.json`, `a2ui.catalog`, `a2ui.message`, `a2ui.functions`,
`a2ui.data_model`, `a2ui.error`): ports of `processor.rs`, `message.rs`, `eval.rs`, `resolve.rs`,
`data_model.rs`, `expression.rs`, `functions.rs`, `regex_subset.rs`, `catalog.rs`, `error.rs`.

- **JSON values** (`json.luau`): objects keep key order (`J.object()`, write with `J.set`/`J.remove`, read `o[k]`,
  walk `J.keys(o)`), arrays are `J.array{…}` (from 1), `null` is `J.NULL`. `J.decode`, `J.encode`, `J.equal`,
  `J.clone`, `J.to_plain`, `J.from_plain(t, null?, orders?)`; `J.orders(v)` is the key order of every object in `v`
  by JSON Pointer (what `to_plain` drops; `from_plain` given it puts it back), `J.pointer_key(k)` a key as a pointer
  segment.
- **Errors** (`error.luau`) are raised (`E.raise`) and caught (`E.try`); public processor and session methods return
  them instead.
- **Catalogs** load at run time from 1.0 documents (`catalog.from_json`); `catalogs.luau` holds the Basic and HorizonUI
  catalogs as JSON text, generated by `tools/a2ui_catalog.py` (`--check`), with `xid.luau` (UAX #31 tables).
- **Conformance:** `tests/a2ui.test.luau` replays the A2UI project's suites, the Basic Catalog's 43 examples, the
  specification's contact form, HorizonUI's seven fixtures and basic-catalog-all (`tools/a2ui_suites.py` converts them).

## Writing a component renderer (phase 2)

A renderer turns one component instance into a zgx node. Register it by the catalog's component name; a later
registration replaces an earlier one (the Basic Catalog's are in `render/basic.luau`; HorizonUI's catalog components
go in `render/horizon/*.luau`, required from `init.luau` after `render/basic`).

```lua
local render = require("./init")            -- from a file in horizon/a2ui/render/
render.register("Badge", function(ctx): Node
	return ctx:rebuild(function() return ctx:text("tone")() end, function(): Node
		return HzBadge { text = ctx:text("text"), tone = ctx:read("tone", "neutral") }
	end)
end)
```

The instance is built once per instance key (component id + `_<index>` per enclosing template) and kind; when its
type changes it is built again. Its props follow the data through `ctx`:

| Method | What |
| --- | --- |
| `ctx.node` | a state of the instance's snapshot node: `{ id, type, props, orders, paths, lists, checks, valid, messages, notices, a11y, scope }` (`props` resolved and plain; actions and child references as written; `orders` their objects' key order, `J.orders`) |
| `ctx:read(name, default?)` | a prop now, not followed: for builds inside `ctx:rebuild` keyed on it |
| `ctx:json(name)` | a prop now as an `a2ui.json` value, its objects in the key order the agent sent (ToolRun lists `args` so) |
| `ctx:prop(name, default?)` | a function reading a prop, followed (pass it to Hz props that take a function) |
| `ctx:text(name, default?)` | the same as display text |
| `ctx:computed(fn(node))` | a computed of the node |
| `ctx:rebuild(key_fn, build)` | builds `build(key)` again when `key_fn()` changes (Hz props read once: titles, options) |
| `ctx:children(name, box?)` | a `ChildList`/`Child` prop's instances as keyed `ui.each` rows (`display = "contents"` unless `box` says otherwise) |
| `ctx:slot(name)` | the first instance of a single reference prop (`child`, `content`), or nil |
| `ctx:child(id)` | the instance of component `id` in this scope (references nested in props: `tabs[i].child`) |
| `ctx:list(name)` | a state of a reference prop's instance keys |
| `ctx:label(key_or_id)`, `ctx:slot_label(name)`, `ctx:slot_icon(name)` | the first text / icon a child subtree shows (a Button's label from its Text child) |
| `ctx:bind(name, { default, to_view, from_view })` | a two-way state: the data flows in, what the user sets is written to the prop's bound path (`{"@path"}`), or kept locally for a literal |
| `ctx:write(name, value)` | writes a prop's bound path now (a decision written before its action fires) |
| `ctx:action(name, item?)` | a handler running the action prop as a user gesture; `item` (a table or a function of the handler's arguments returning one) goes to the agent as `action.metadata.extensions.horizonui` (`itemId`, `nodeId`, `fileIndex`/`hunkId`/`decision`, `findingId`, `text`); nil when the component has none |
| `ctx:has_action(name)` | whether it holds one |
| `ctx:checks()` | a state `{ valid, messages, notices }`: show `messages` on fields, block buttons while not `valid` |
| `ctx.session`, `ctx.surface_id`, `ctx.key`, `ctx.id`, `ctx.type` | |

Rules for renderers: tokens only (CONTRACT.md Rules 3; `hz-literal:` for what the web types in), nothing animates on
mount, no timers at rest, keyed `ui.each` for lists (key by the item's id), item actions via `ctx:action(name, item)`.
A component that writes props back before firing (PermissionPrompt `decided`, DiffReview hunk `status`, Question
`value`…) uses `ctx:write` then the action, as horizon-gpui's `render/horizon/agents.rs` documents. Unregistered
components draw "Unsupported component X"; referenced components not yet sent draw a still placeholder line.
