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

---------------------------------------------------------------------------
-- Písmo pre č, ď, ľ, ň, ř, š, ť, ů, ž, ě...: hlavné písmo hry (Friz Quadrata) ich nemá a ukáže štvorčeky.
-- V UTF-8 tieto písmená (Latin Extended-A, U+0100-U+017F) začínajú bajtom 0xC4 alebo 0xC5.
-- Text s nimi sa vykreslí písmom tooltipov (to ich má), v rovnakej veľkosti, inak ostane pôvodné písmo.
---------------------------------------------------------------------------
local extFonts, extN = {}, 0
function ns.HasExtChars(s)
    return type(s) == "string" and s:find("[\196\197]") ~= nil
end
local function ExtFont(base)
    if extFonts[base] then return extFonts[base] end
    extN = extN + 1
    local f = CreateFont("GuildSRExtFont" .. extN)
    f:CopyFontObject(base)
    local file = GameTooltipText and GameTooltipText.GetFont and GameTooltipText:GetFont()
    local _, size, flags = base:GetFont()
    f:SetFont(file or "Fonts\\ARIALN.TTF", (tonumber(size) or 12) + 1, flags or "")
    extFonts[base] = f
    return f
end
-- nastaví text a podľa neho písmo (pôvodné si zapamätá pri prvom volaní)
function ns.SetFitText(fs, text)
    if not fs then return end
    if not fs.gsrFont then fs.gsrFont = fs:GetFontObject() end
    local base = fs.gsrFont
    if base and ns.HasExtChars(text) then
        local ok, f = pcall(ExtFont, base)
        fs:SetFontObject(ok and f or base)
    elseif base then
        fs:SetFontObject(base)
    end
    fs:SetText(text)
end
