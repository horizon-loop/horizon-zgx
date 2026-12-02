-- HzDialog: a modal dialog centred over the scrim (web: horizon-ui `Dialog`,
-- components/overlays/Dialog.tsx on `DialogShell`; desktop `hzDialog` /
-- HzDialogPanel, Overlays/HzDialog.swift).
--
--   HzDialog { is_presented = renaming, title = "Rename file", description = "…",
--       footer = { HzButton { title = "Cancel", variant = "ghost", … }, HzButton { … } },
--       body… }
--   HzDialog.Panel { title = "Rename file", size = "sm", on_close = …, body… }  -- the panel alone
--
-- The panel is HzSheet's (DialogShell): the dialog fill, elevation 4, the
-- window radius on every corner, `size` wide (sm 400, md 520, lg 680, xl
-- 880, `horizon.dialog.*`), at most `horizon.dialog.max` of the window
-- tall, the body scrolling. A header 20 in (title lg semibold, description
-- md muted, a small ghost close button when dismissible), the body 20 in,
-- an optional footer bar on the panel colour, its actions at the end.
--
-- Presented on zgx's `ui.modal` while `is_presented` (a state) is true:
-- Escape, a click on the scrim and the close button close it when
-- `is_dismissible` (default), and `on_dismiss` is told; otherwise only the
-- footer's actions do (they set `is_presented` false). Tab stays inside it
-- while open; it opens with the panel focused (never the close button: a
-- field that wants focus takes it with `autofocus`), and focus goes back to
-- what had it as it closes.

local sheet = require("@self/sheet")

export type Size = "sm" | "md" | "lg" | "xl"
export type Props = {
	is_presented: any?,
	title: string?,
	description: string?,
	size: Size?,
	is_dismissible: boolean?,
	on_dismiss: (() -> ())?,
	-- The panel alone (`HzDialog.Panel`): the close button's action.
	on_close: (() -> ())?,
	footer: { Node }?,
	[number]: Node,
}

local SIZES = { sm = true, md = true, lg = true, xl = true }

local function width(props: Props): string
	local size: Size = props.size or "md"
	assert(SIZES[size], `HzDialog: size is "sm", "md", "lg" or "xl", not "{size}"`)
	return `$horizon.dialog.{size}`
end

-- DialogShell as a dialog: every corner round (HzSheet's floating style).
local function panel(props: Props, close: () -> (), extra: { [string]: any }): Node
	local shell = table.clone(props) :: any
	shell.style = "floating"
	shell.side = "bottom"
	shell.open = nil
	extra.w = width(props)
	return sheet.panel(shell, close, extra)
end

local Panel = ui.component(function(props: Props): Node
	return panel(props, function()
		if props.on_close then
			props.on_close()
		end
	end, {})
end)

local HzDialog = ui.component(function(props: Props): Node
	local open = props.is_presented
	assert(open ~= nil, "HzDialog: is_presented (a state) is required; HzDialog.Panel draws the panel alone")
	local dismissible = props.is_dismissible ~= false
	local function close()
		open:set(false)
		if props.on_dismiss then
			props.on_dismiss()
		end
	end
	local max = ui.theme.get("horizon.dialog.max") :: number
	return ui.div {
		-- (zgx's modal dims with the `backdrop` token: Horizon's scrim here.)
		theme = { backdrop = "{horizon.color.scrim}" },
		ui.modal {
			-- Controlled: its closing (Escape, the scrim) comes to `on_close`,
			-- which closes it only when it is dismissible.
			open = function(): boolean
				return open:get()
			end,
			on_close = function()
				if dismissible then
					close()
				end
			end,
			dismiss_on_backdrop = dismissible,
			-- The panel focused as it opens, never the close button.
			autofocus = false,
			label = props.title or "Dialog",
			w = width(props),
			p = 0,
			gap = 0,
			bg = "$horizon.depth.clear",
			border = 0,
			rounded = 0,
			shadow = false,
			-- (Built once, with the dialog: the caller's children are nodes, each
			-- used once. A closed modal keeps it.)
			panel(props, close, {
				w_full = true,
				-- zgx-lint: allow(window-size-layout)
				max_h = function()
					return ((ui.window :: any).size:get().height) * max
				end,
			}),
		},
	}
end)

return setmetatable({ Panel = Panel }, {
	__call = function(_, props: Props): Node
		return HzDialog(props)
	end,
})
