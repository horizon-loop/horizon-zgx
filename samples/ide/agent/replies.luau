-- What the scripted agent answers when a surface's action reaches it: per
-- action name, the note the thread shows for the user's gesture and the
-- agent's reply (Markdown), from the action's context (bound values the
-- user edited, resolved by the renderer) and its HorizonUI metadata
-- (`metadata.extensions.horizonui`: the hunk, finding or node acted on).

export type Reply = { note: string, text: string }
export type Action = { name: string, context: { [string]: any }?, metadata: { [string]: any }? }

local function str(v: any, fallback: string): string
	if v == nil then
		return fallback
	end
	if type(v) == "table" then
		local parts = {}
		for _, x in v do
			table.insert(parts, tostring(x))
		end
		return if #parts > 0 then table.concat(parts, ", ") else fallback
	end
	return tostring(v)
end

local REPLIES: { [string]: (ctx: { [string]: any }, item: { [string]: any }) -> Reply } = {
	["deploy.decided"] = function(ctx, item)
		local decision = str(ctx.decision or item.decision, "allow-once")
		local release = str(ctx.release, "the release")
		if decision == "deny" then
			return {
				note = `Denied the deploy of {release}`,
				text = `Understood. **{release}** stays on staging; nothing reached production. Tell me what to check first and I'll run it.`,
			}
		end
		return {
			note = if decision == "allow-always"
				then `Always allowed deploys of {release}`
				else `Approved the deploy of {release}`,
			text = `Rolling out **{release}**: canary at 5% for 10 minutes, then the rest. I'll roll back on my own if the error rate passes 0.5%.`,
		}
	end,
	["diff.hunk"] = function(_, item)
		local decision = str(item.decision, "accepted")
		local hunk = str(item.hunkId, "the hunk")
		return {
			note = `{if decision == "rejected" then "Rejected" else "Accepted"} hunk {hunk}`,
			text = if decision == "rejected"
				then `Dropped hunk \`{hunk}\`. The other files keep \`accountId\`; I'll leave a shim so they still compile.`
				else `Kept hunk \`{hunk}\`.`,
		}
	end,
	["diff.acceptAll"] = function()
		return { note = "Accepted every hunk", text = "All hunks accepted. **Apply** writes them to the branch." }
	end,
	["diff.apply"] = function(ctx)
		local n = if type(ctx.files) == "table" then #ctx.files else 2
		return {
			note = "Applied the rename",
			text = `Applied to {n} files and pushed to \`rename-account-id\`. Typecheck is clean.`,
		}
	end,
	["diff.discard"] = function()
		return { note = "Discarded the rename", text = "Discarded. The branch is as it was before the rename." }
	end,
	["env.create"] = function(ctx)
		local env = ctx.env or {}
		local flags = str(env.flags, "none")
		return {
			note = `Create a preview of {str(env.branch, "the branch")}`,
			text = table.concat({
				`Creating **{str(env.branch, "the branch")}** in \`{str(env.region, "eu-west-2")}\`:`,
				"",
				`- size **{str(env.size, "m")}**, {str(env.replicas, "2")} replicas`,
				`- seed data: {if env.seed then "yes" else "no"}`,
				`- flags: {flags}`,
				`- expires in {str(env.ttl, "7")} days`,
				"",
				"I'll post the URL here when it's up.",
			}, "\n"),
		}
	end,
	["env.cancel"] = function()
		return { note = "Cancelled the preview", text = "Cancelled. Nothing was created." }
	end,
	["audit.answered"] = function(ctx)
		local value = str(ctx.value, "")
		local other = str(ctx.other, "")
		local choice = if other ~= "" then other elseif value ~= "" then value else "your choice"
		return {
			note = `Answered: {choice}`,
			text = `Going with **{choice}**. I'll write the migration and a retention job, and open a draft PR for you to review.`,
		}
	end,
	["audit.replied"] = function(_, item)
		return { note = `Replied: {str(item.text, "…")}`, text = "Thanks, I'll take that into account before I write the migration." }
	end,
	["incident.rollback"] = function(ctx)
		return {
			note = `Roll back {str(ctx.push, "the push")}`,
			text = `Rolling back **{str(ctx.push, "the config push")}**. Errors should fall within two minutes; I'll watch the checkout success rate.`,
		}
	end,
	["incident.page"] = function()
		return { note = "Paged on-call", text = "Paged the payments on-call. I added the timeline and the failing request IDs to the page." }
	end,
	["incident.retry"] = function()
		return { note = "Retried the failed payment", text = "Retried: it went through in 840 ms with the old timeout." }
	end,
	["incident.report"] = function()
		return { note = "Reported the error", text = "Filed INC-1142's error with the stack trace and the 14:02 diff attached." }
	end,
	["release.nodeOpened"] = function(_, item)
		local node = str(item.nodeId, "that step")
		return { note = `Opened {node}`, text = `**{node}**: its logs are clean so far. I'll stop the pipeline if it fails.` }
	end,
	["cache.chosen"] = function(ctx)
		local choice = str(ctx.choice, "swr")
		return {
			note = `Chose {choice}`,
			text = `Going with **{choice}**. I'll put it behind a flag on the pricing API and compare p95 for a day before rolling it out.`,
		}
	end,
}

local M = {}

-- The reply to `action` (the plain `action` object of an outbound message).
function M.reply(action: Action): Reply
	local ctx = action.context or {}
	local meta = action.metadata or {}
	local ext = if type(meta.extensions) == "table" then meta.extensions else {}
	local item = if type(ext.horizonui) == "table" then ext.horizonui else {}
	local reply = REPLIES[action.name]
	if reply then
		return reply(ctx, item)
	end
	return { note = action.name, text = `Got \`{action.name}\`. Nothing to do for it in this demo.` }
end

return M
