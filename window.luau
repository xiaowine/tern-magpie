local tern = require("tern")
local t = require("./i18n")
local quota = require("./quota")

-- Format in the window VM so the UI and palette use the same system locale.
local settingsText = {}
for _, key in {"settings", "sidebar_hint", "select_all", "select_all_hint", "clear", "clear_hint", "close", "cancel", "save"} do
	settingsText[key] = t("ui." .. key)
end

-- Rail uses the tab strip instead of #sidebar. Reserve space only in windows
-- containing the matching panel. tern.css sheets are shared across windows.
local railStyle = [[
html.lay-rail.tabs-h {
  --mp-rail-width: calc(var(--rail-w) - 20px);
  --mp-limit: min(354px, 40vh);
}
html.lay-rail.tabs-h #tabbar > .tb-in { margin-bottom: min(var(--mp-space, 0px), var(--mp-limit)); }
html.lay-rail.tabs-h .plugin-mount[data-plugin='tern-magpie'][data-slot='overlay.panel'] {
  top: auto; right: auto; bottom: 10px; left: 10px;
  -webkit-app-region: no-drag;
}
]]
local rules = {railStyle}
for units = 3, 32 do
	table.insert(rules, string.format("html.lay-rail.tabs-h:has(.mp.sidebar.space-%d) { --mp-space: %dpx; }", units, 34 + units * 10))
end
tern.css("rail", table.concat(rules, "\n"))

local function loadSelection()
	local settings = tern.kv.get("settings") or {}
	-- Earlier versions stored the displayed Chinese labels for these two options.
	if not settings.selected then return nil end
	local legacy = {["余额"] = "balance", ["额度"] = "quota"}
	local changed = false
	for _, periods in settings.selected do
		if type(periods) == "table" then
			for old, id in legacy do
				if periods[old] then
					periods[id], periods[old] = true, nil
					changed = true
				end
			end
		end
	end
	if changed then tern.kv.set("settings", settings) end
	return settings.selected
end

local selected = loadSelection()
local sidebar, current, draft
local hidden = false
local accounts = {}
local loading, failure, fetched, lastRequest
local port = tonumber(tern.getenv("TERN_MAGPIE_PORT")) or 3425
local endpoint = `http://127.0.0.1:{port}/v1/magpie/quotas`

local function readLayout(cx)
	local side
	if cx.settings:get("tabs") == "Vertical" then side = "sidebar.panel"
	elseif cx.settings:get("layout") == "Rail" then side = "overlay.panel" end
	if sidebar == side then return false end
	sidebar = side
	return true
end

local function statusMessage()
	if failure then return failure end
	if not fetched then return t("status.loading") end
	if #accounts == 0 then return t("status.empty") end
	return nil
end

local function sidebarModel()
	local rows = quota.rows(accounts, selected, os.time())
	return {
		kind = "sidebar", rows = rows, offline = failure ~= nil,
		message = statusMessage() or (if #rows == 0 then t("status.select") else nil),
		loading = loading == "force", fetched = fetched,
		refreshHint = t(if loading == "force" then "ui.refreshing" else "ui.refresh"),
		settingsHint = t("ui.choose"),
	}
end

local function periodChoices(account)
	local selection = not draft.selected or draft.selected[account.key]
	local options, active = {}, 0
	local function add(id, label)
		for _, option in options do
			if option.id == id then return end
		end
		local checked = selection == true or (selection ~= nil and selection[id] == true)
		if checked then active += 1 end
		table.insert(options, {id = id, label = label, checked = checked})
	end
	for _, w in account.windows do add(w.id, w.label) end
	if account.balance then add("balance", t("quota.balance")) end
	if #options == 0 then return options, selection ~= nil end
	return options, if active == 0 then false elseif active == #options then true else "mixed"
end

local function settingsModel()
	local choices, count = {}, 0
	for _, a in accounts do
		local options, checked = periodChoices(a)
		if checked then count += 1 end
		table.insert(choices, {
			id = a.key, title = a.title, login = a.login, options = options, checked = checked,
		})
	end
	return {
		kind = "settings", sidebar = sidebar ~= nil, choices = choices, text = settingsText,
		count = t("ui.accounts", {selected = count, total = #choices}),
		message = statusMessage(),
	}
end

local event
local function mount(id, slot, model)
	tern.ui.mount(id, {
		slot = slot, model = model, event = event,
		closed = function(reason, err, cx)
			if id == "settings" then draft = nil else current = nil end
			if reason == "failed" then
				tern.log.error("Magpie UI", err)
				cx:toast("error", t("notice.ui_error"), err)
			end
		end,
	})
end

local function redraw()
	local slot = if hidden then nil else sidebar
	if current ~= slot then
		if current then tern.ui.unmount("summary") end
		current = slot
		if slot then mount("summary", slot, sidebarModel()) end
	elseif slot then
		tern.ui.update("summary", sidebarModel())
	end
	if draft then tern.ui.update("settings", settingsModel()) end
end

local function closeSettings()
	tern.ui.unmount("settings")
	draft = nil
end

local function showSettings()
	if draft then return end
	draft = {selected = if selected then table.clone(selected) else nil}
	mount("settings", "overlay.modal", settingsModel())
end

local function gatewayError(res)
	if res.error then return t(if res.timed_out then "status.timeout" else "status.offline") end
	if res.status == 429 then return t("status.rate_limit") end
	if res.status ~= 200 then return t("status.gateway", {code = res.status}) end
	return nil
end

local function reportRefresh(cx, previous)
	if failure then cx:toast("warning", t("notice.failed"), failure); return end
	if #accounts == 0 then cx:toast("info", t("notice.empty")); return end
	local reads, failed, updated = {}, 0, 0
	for _, a in previous do reads[a.key] = a.readAt end
	for _, a in accounts do
		if a.issue then failed += 1
		elseif a.readAt and a.readAt ~= reads[a.key] then updated += 1 end
	end
	if failed > 0 then
		cx:toast("warning", t("notice.partial", {failed = failed, total = #accounts}), t("notice.retained"))
	elseif updated == 0 then
		cx:toast("info", t("notice.unchanged"), t("notice.cooldown"))
	else
		cx:toast("success", t("notice.updated", {count = updated}))
	end
end

local function finish(cx, data, err)
	local manual = loading == "force"
	local previous = accounts
	loading, lastRequest, failure = nil, tern.now(), err
	if data then
		accounts, fetched = data, os.date("%H:%M")
	end
	if manual then reportRefresh(cx, previous) end
	redraw()
end

local function readCache()
	local request = loading
	tern.fetch(endpoint .. "?holds=0&kept=1", {timeout_ms = 4000}, function(res, cx)
		-- A manual refresh supersedes any earlier background read.
		if loading ~= request then return end
		local err = gatewayError(res)
		if err then finish(cx, nil, err); return end
		local ok, data = pcall(quota.decode, res.body)
		if ok then finish(cx, data, nil) else finish(cx, nil, t("status.invalid")) end
	end)
end

local function forceRefresh()
	if loading == "force" then return end
	loading = "force"
	redraw()
	-- Only the quota report includes account pins and aliases.
	tern.fetch(endpoint .. "/refresh", {method = "POST", body = "", timeout_ms = 35000}, function(res, cx)
		local err = gatewayError(res)
		if err then finish(cx, nil, err) else readCache() end
	end)
end

local function toggle(cx)
	if not sidebar then
		cx:toast("info", t("notice.sidebar"), settingsText.sidebar_hint)
		return
	end
	hidden = not hidden
	redraw()
end

local function toggleSelection(key, period)
	if not draft.selected then
		draft.selected = {}
		for _, a in accounts do draft.selected[a.key] = true end
	end
	for _, a in accounts do
		if a.key ~= key then continue end
		local options, checked = periodChoices(a)
		if not period then
			draft.selected[key] = if checked == true then nil else true
			return
		end
		-- Replace the nested set so cancelling never changes the saved selection.
		local picked, count = {}, 0
		for _, option in options do
			if option.id == period then option.checked = not option.checked end
			if option.checked then
				picked[option.id] = true
				count += 1
			end
		end
		draft.selected[key] = if count == 0 then nil elseif count == #options then true else picked
		return
	end
end

event = function(ev)
	local action = ev.value
	if action == "close" then closeSettings()
	elseif action == "settings" then showSettings()
	elseif action == "refresh" then forceRefresh()
	elseif draft then
		if action == "save" then
			tern.kv.set("settings", draft)
			selected, hidden = draft.selected, false
			closeSettings()
			redraw()
			return
		elseif action == "all" then draft.selected = nil
		elseif action == "none" then draft.selected = {}
		elseif action:sub(1, 5) == "pick-" then
			local key, period = action:match("^pick%-([^:]+):?(.*)$")
			toggleSelection(key, if period == "" then nil else period)
		end
		tern.ui.update("settings", settingsModel())
	end
end

local function command(id, handler)
	tern.command({ id = id, title = t("commands." .. id), group = "Magpie", run = function(cx)
		if readLayout(cx) then redraw() end
		handler(cx)
	end })
end
command("settings", showSettings)
command("toggle", toggle)
command("refresh", forceRefresh)

-- No settings-changed event exists. Sample only layout preferences, independently
-- of the gateway refresh interval. A reload may not emit window_start.
local function tick(cx)
	if readLayout(cx) then redraw() end
	if (current or draft) and not loading and (not lastRequest or tern.now() - lastRequest >= 30000) then
		loading = "cache"
		readCache()
	end
	tern.timer(1000, tick)
end
tern.timer(0, tick)
