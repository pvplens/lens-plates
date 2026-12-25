-- Lens Plates translations, the same way BG Lens does them (BG Lens 0.2.29).
-- L["English text"] gives the text in the game's language, or the English text itself when
-- there is no translation, so English clients see exactly what they always did.
-- Each language file returns at once unless it is the game's language.

local ADDON, ns = ...

local L = setmetatable({}, { __index = function(_, key) return key end })
ns.L = L

local locale = GetLocale and GetLocale() or "enUS"
ns.locale = locale

-- L when tag (or one of aliases) is the game's language, otherwise nil.
function ns.NewLocale(tag, aliases)
	if tag == locale then return L end
	for _, alias in ipairs(aliases or {}) do
		if alias == locale then return L end
	end
end

-- Text for a setting's label, tooltip or choice: translated when it is a string, else as is.
function ns.T(text)
	if type(text) == "string" then return L[text] end
	return text
end
