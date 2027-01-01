local t = require("./i18n")
local Quota = {}

-- Tern's os.time(table) uses local time. Magpie sends RFC 3339 with a Z or
-- numeric offset, so count Gregorian days directly, starting in March.
local function epoch(iso)
	if type(iso) ~= "string" then return nil end
	local y, m, d, h, min, s, zone = iso:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)T(%d%d):(%d%d):(%d%d)%.?%d*(.*)$")
	if not y then return nil end
	local offset = 0
	if zone ~= "Z" then
		local sign, hours, minutes = zone:match("^([+-])(%d%d):(%d%d)$")
		if not sign then return nil end
		offset = (tonumber(hours) * 60 + tonumber(minutes)) * (if sign == "+" then 60 else -60)
	end
	y, m = tonumber(y), tonumber(m)
	if m <= 2 then y -= 1; m += 12 end
	local days = y * 365 + y // 4 - y // 100 + y // 400 + (153 * (m - 3) + 2) // 5 + tonumber(d) - 719469
	return days * 86400 + tonumber(h) * 3600 + tonumber(min) * 60 + tonumber(s) - offset
end

local function countdown(seconds)
	if seconds <= 0 then return t("quota.pending") end
	if seconds < 3600 then return "<1h" end
	local hours = seconds // 3600
	return if hours < 24 then `{hours}h` else `{hours // 24}d`
end

local names = { ["5 hours"] = "5h", ["7 days"] = "7d", Weekly = "7d", Daily = "1d" }
local providers = { codex = "Codex", claude = "Claude", deepseek = "DeepSeek", copilot = "Copilot" }

function Quota.decode(body)
	local response = tern.json.decode(body)
	assert(type(response.data) == "table", "missing data")
	local accounts, counts, occurrences = {}, {}, {}
	for _, item in ipairs(response.data) do
		local provider = item.provider or item.name or "Magpie"
		counts[provider] = (counts[provider] or 0) + 1
		-- Local accounts have a stable pin. Shared cards may only have a login or alias.
		local login = if item.user and item.user ~= "" then item.user else nil
		local alias = if item.alias and item.alias ~= "" then item.alias else nil
		local identity = if item.pin and item.pin ~= "" then item.pin else `{provider}/{login or alias or counts[provider]}`
		-- Shared cards can repeat a login. Keep every card addressable.
		local occurrence = (occurrences[identity] or 0) + 1
		occurrences[identity] = occurrence
		if occurrence > 1 then identity ..= `\0{occurrence}` end
		local account = {
			provider = provider, index = counts[provider], alias = alias,
			balance = if item.balance ~= nil and item.balance ~= "" then tostring(item.balance) else nil,
			key = tern.sha256(identity), windows = {},
			login = login,
			readAt = item.readAt,
			issue = if item.error and item.error ~= "" then t("quota.failed")
				elseif item.readError and item.readError ~= "" then t("quota.stale") else nil,
		}
		for _, w in ipairs(item.windows or {}) do
			local left = tonumber(w.remaining)
			if not left then
				local used = tonumber(w.used)
				if used then left = 100 - used end
			end
			if left then
				local period = names[w.name] or w.name
				table.insert(account.windows, {
					id = period or "quota", label = period or t("quota.unnamed"),
					left = math.clamp(left, 0, 100), reset = epoch(w.resetsAt),
				})
			end
		end
		table.insert(accounts, account)
	end
	for _, account in ipairs(accounts) do
		local label = account.alias
		if not label then
			label = if not account.login and counts[account.provider] > 1 then `#{account.index}` else ""
		end
		local provider = providers[account.provider] or account.provider
		account.title = provider .. (if label ~= "" and label ~= account.login then " · " .. label else "")
	end
	return accounts
end

-- A missing filter follows all accounts. Each selected account is either
-- fully visible (true) or limited to the named periods and balance.
function Quota.rows(accounts, order, selected, now)
	local rows = {}
	for _, key in ipairs(order) do
		local account = accounts[key]
		if not account then continue end
		local selection = not selected or selected[key]
		if not selection then continue end
		local all = selection == true
		local row = {
			title = account.title, login = account.login, windows = {}, issue = account.issue,
			balance = if all or selection.balance then account.balance else nil,
		}
		for _, w in ipairs(account.windows) do
			if not all and not selection[w.id] then continue end
			local expired = w.reset and w.reset <= now
			local tone = if expired or account.issue then "muted" elseif w.left <= 10 then "critical" elseif w.left <= 20 then "low" else "good"
			table.insert(row.windows, {
				label = w.label, left = w.left, percent = `{math.round(w.left)}%`, tone = tone,
				countdown = if w.reset then countdown(w.reset - now) else nil,
			})
		end
		if #row.windows == 0 and not row.balance and not row.issue then
			if not all then continue end
			row.issue = t("quota.missing")
		end
		table.insert(rows, row)
	end
	return rows
end

return Quota
