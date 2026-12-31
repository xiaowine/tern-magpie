local tern = require("tern")

-- A window VM can default to English even on a Chinese desktop. Read the
-- app's message locale, never the environment of the active terminal pane.
local function systemLocale()
	for _, name in {"LC_ALL", "LC_MESSAGES", "LANGUAGE", "LANG"} do
		local value = tern.getenv(name)
		if value and value ~= "" then return value end
	end
	return tern.i18n.locale()
end

local language = systemLocale():lower():match("^%a+")
local locale = if language == "zh" then "zh" else "en"
local defaults = {locale = locale}

return function(key, args)
	if args then args.locale = locale end
	return tern.i18n.t(key, args or defaults)
end
