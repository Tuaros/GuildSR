-- GuildSR - jazyky (tooltipy a Help). Názvy tlačidiel a pojmy (SR, data owner, officer...) ostávajú anglicky.
-- Preklady sú v Locale_sk.lua / Locale_cs.lua (kľúč = presný anglický text) a v HowTo_sk.lua / HowTo_cs.lua.
local ADDON, ns = ...

ns.LOCALE = ns.LOCALE or {}
ns.LANGS = {
    { key = "en", label = "English" },
    { key = "sk", label = "Slovenčina" },
    { key = "cs", label = "Čeština" },
}

function ns.Lang()
    local l = GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.lang
    if l == "sk" or l == "cs" then return l end
    return "en"
end

function ns.LangLabel(l)
    for _, x in ipairs(ns.LANGS) do if x.key == (l or ns.Lang()) then return x.label end end
    return "English"
end

-- preklad textu (ak preklad nie je, vráti pôvodný anglický text)
function ns.L(s)
    if type(s) ~= "string" then return s end
    local l = ns.Lang()
    if l == "en" then return s end
    local t = ns.LOCALE[l]
    return (t and t[s]) or s
end

function ns.SetLang(l)
    GuildSRDB.ui.lang = (l == "sk" or l == "cs") and l or nil
    if ns.HowTo and ns.HowTo.frame and ns.HowTo.frame:IsShown() then ns.HowTo:Show(ns.HowTo.current) end
    if ns.UI and ns.UI.Refresh then pcall(ns.UI.Refresh, ns.UI) end
end
