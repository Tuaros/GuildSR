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

-- Ktoré písmo z hry vie nakresliť č, ľ, ť...: chýbajúce písmeno hra kreslí ako štvorček rovnakej šírky
-- ako iné chýbajúce písmeno (U+FFFF), takže porovnáme šírky. Výsledok sa zapamätá.
-- Arial Narrow (písmo chatu) má všetky tieto písmená; Friz s cyrilikou kreslí š ako "љ", preto nie je v zozname
local CANDIDATES = { "Fonts\\ARIALN.TTF", "TOOLTIP", "Fonts\\FRIENDS.TTF" }
local probe, extFile, extTried
local function Width(file, text)
    if not probe then
        local f = CreateFrame("Frame", nil, UIParent)
        f:Hide()
        probe = f:CreateFontString(nil, "OVERLAY")
    end
    local ok = pcall(probe.SetFont, probe, file, 14, "")
    if not ok then return nil end
    local f2 = probe:GetFont()
    -- súbor, ktorý v hre nie je, hra nenačíta a nechá predošlé písmo
    if type(f2) ~= "string" or f2:lower():gsub("/", "\\") ~= file:lower():gsub("/", "\\") then return nil end
    probe:SetText(text)
    return probe:GetStringWidth() or 0
end
function ns.ExtFontFile()
    if extTried then return extFile end
    extTried = true
    ns.extFontReport = {}
    for _, c in ipairs(CANDIDATES) do
        local file = c
        if c == "TOOLTIP" then file = GameTooltipText and GameTooltipText.GetFont and GameTooltipText:GetFont() end
        if file then
            local good = Width(file, "\196\141\196\190\197\165\197\161\197\190") -- č ľ ť š ž
            local bad = Width(file, "\239\191\191\239\191\191\239\191\191\239\191\191\239\191\191")
            local plain = Width(file, "clts z")
            local has = good and bad and good > 0 and math.abs(good - bad) > 4 -- tesný rozdiel = aj tak štvorčeky
            ns.extFontReport[#ns.extFontReport + 1] = string.format("%s: %s (%.1f / missing %.1f)", tostring(file), has and "OK" or "no", good or -1, bad or -1)
            if has and not extFile then extFile = file end
        end
    end
    return extFile
end

local function ExtFont(base)
    if extFonts[base] then return extFonts[base] end
    local file = ns.ExtFontFile()
    if not file then return base end
    extN = extN + 1
    local f = CreateFont("GuildSRExtFont" .. extN)
    f:CopyFontObject(base)
    local _, size, flags = base:GetFont()
    local bump = file:lower():find("arialn") and 1 or 0 -- Arial Narrow je užšie: o bod väčšie
    f:SetFont(file, (tonumber(size) or 12) + bump, flags or "")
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

-- tlačidlo: písmo pre všetky stavy tlačidla (normálne, myš nad ním, vypnuté), inak ho hra vráti späť
function ns.SetFitButton(b, text)
    if not b then return end
    local fs = b:GetFontString()
    if not fs then b:SetText(text) return end
    if not fs.gsrFont then fs.gsrFont = fs:GetFontObject() end
    local base = fs.gsrFont
    local obj = base
    if base and ns.HasExtChars(text) then
        local ok, f = pcall(ExtFont, base)
        if ok and f then obj = f end
    end
    if obj then
        for _, m in ipairs({ "SetNormalFontObject", "SetHighlightFontObject", "SetDisabledFontObject" }) do
            if b[m] then pcall(b[m], b, obj) end
        end
        fs:SetFontObject(obj)
    end
    b:SetText(text)
    if ns.UI and ns.UI.W and ns.UI.W.PaintBtn then ns.UI.W.PaintBtn(b) end -- farba textu podľa štýlu
end
