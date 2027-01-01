local kit = tern.kit
local view = kit.view()
local el = kit.el
local reorderMotion = {flip = 150}
local dropped

local function label(parent, key, text, class)
	el(parent, key, "span", {text = text, class = class, title = text})
end

local function click(id)
	return {click = function(ui, ev) ui.send(ev.key, "click", id) end}
end

local function button(parent, id, caption, class, hint, icon)
	local node = el(parent, id, "button", {
		class = `mp-btn mp-{id} {class or ""}`, text = caption,
		["aria-label"] = hint or caption, title = hint,
		on = click(id),
	})
	if icon then el(node, "icon", "span", {icon = icon, class = "glyph"}) end
end

local function choice(parent, id, name, checked, hint)
	local node = el(parent, id, "button", {
		class = "line choice" .. (if checked then " selected" else ""),
		role = "checkbox", ["aria-checked"] = tostring(checked), ["aria-label"] = name,
		on = click(id),
	})
	local box = el(node, "check", "span", {class = "check"})
	if checked then
		local icon = if checked == "mixed" then "minus" else "check"
		el(box, icon, "span", {class = "mark", icon = icon})
	end
	label(node, "title", name, "grow")
	if hint then label(node, "hint", hint, "meta hint") end
end

local function settings(panel, m)
	local body = el(panel, "body", "div", {class = "body"})
	local text = m.text
	if not m.sidebar then label(body, "side", text.sidebar_hint, "note low") end
	local bar = el(body, "bar", "div", {class = "line bar"})
	label(bar, "count", m.count, "grow meta")
	button(bar, "all", text.select_all, "subtle", text.select_all_hint)
	button(bar, "none", text.clear, "subtle", text.clear_hint)
	if m.message then label(body, "message", m.message, "note meta") end
	local sortable = #m.choices > 1
	local scrollTarget
	local list = el(body, "choices", "div", {
		class = "choices",
		on = {drop = function(ui, ev)
			dropped = ev.value:match("^([^\t]+)")
			ui.send(ev.key, "drop", ev.value)
		end},
	})
	for _, a in m.choices do
		local id = "pick-" .. a.id
		local group = el(list, a.id, "div", {
			class = "account-choice", motion = reorderMotion,
			drag = if sortable then {payload = a.id, threshold = 5, axis = "y"} else nil,
		})
		if dropped == a.id then scrollTarget = group.key end
		local name = if a.login then `{a.title} · {a.login}` else a.title
		local hint = if #a.options == 1 then a.options[1].label else nil
		local row = el(group, "row", "div", {class = "line account-row"})
		choice(row, id, name, a.checked, hint)
		if sortable then
			local grip = el(row, "grip", "span", {
				class = "icon grip", title = text.reorder, ["aria-label"] = text.reorder,
			})
			el(grip, "icon", "span", {icon = "grip", class = "glyph"})
		end
		if #a.options > 1 then
			local options = el(group, "periods", "div", {class = "line periods"})
			for _, option in a.options do
				choice(options, id .. ":" .. option.id, option.label, option.checked)
			end
		end
	end
	local foot = el(panel, "foot", "div", {class = "line foot"})
	button(foot, "close", text.cancel)
	button(foot, "save", text.save, "primary")
	dropped = nil
	return scrollTarget
end

local function account(parent, i, row)
	local box = el(parent, i, "div", {class = "account"})
	local title = el(box, "title", "div", {class = "line title"})
	label(title, "name", row.title, if row.login then "name" else "grow name")
	if row.login then label(title, "login", row.login, "grow login meta") end
	if row.balance then label(title, "balance", row.balance, "balance") end
	if row.issue then label(box, "issue", row.issue, "issue low") end
	for j, w in row.windows do
		local line = el(box, j, "div", {class = "line metric " .. w.tone})
		label(line, "window", w.label, "window meta")
		local track = el(line, "track", "div", {class = "track"})
		el(track, "fill", "div", {class = "fill", ["--mp-width"] = `{w.left}%`})
		label(line, "pct", w.percent, "percent")
		if w.countdown then label(line, "reset", w.countdown, "time meta") end
	end
end

local function draw(ui, m)
	local scrollTarget
	view.render(ui, "", nil, function(root)
		local class = "mp " .. m.kind .. (if m.offline then " offline" else "")
		if m.kind == "sidebar" then
			-- Rail reserves the same space as the list, in 10px units.
			local units = if m.message then 3 else 0
			for _, row in m.rows do
				units += 3 + 2 * #row.windows + (if row.issue then 2 else 0)
			end
			class ..= ` space-{math.min(units, 32)}`
		end
		local panel = el(root, "panel", "div", {class = class})
		local head = el(panel, "head", "div", {class = "line head"})
		if m.kind == "settings" then
			label(head, "title", m.text.settings, "grow heading")
			button(head, "close", nil, "icon", m.text.close, "x")
			scrollTarget = settings(panel, m)
			return
		end
		el(head, "title", "span", {text = "Magpie", class = "heading"})
		label(head, "time", m.fetched or "", "grow meta stamp")
		button(head, "refresh", nil, "icon", m.refreshHint, if m.loading then "more" else "refresh")
		button(head, "settings", nil, "icon", m.settingsHint, "gear")
		local body = el(panel, "body", "div", {class = "body"})
		if m.message then label(body, "message", m.message, if m.offline then "note low" else "note meta") end
		for i, row in m.rows do account(body, i, row) end
	end)
	if scrollTarget then ui.scroll_into_view(scrollTarget, "nearest") end
end

return {mount = draw, update = draw, event = view.event}
