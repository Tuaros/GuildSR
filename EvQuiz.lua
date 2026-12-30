-- GuildSR - kvíz (event)
-- data = { q = { { t = otázka, a = { A, B, C, D }, k = správna (zakódovaná) } }, secs, pr, pf, cur, openAt, reveal = { [i] = true } }
-- Odpovede: e.me[meno].ans[i] = { a = 1..4, dt = sekundy } (každý za seba cez addon, alebo šepotom hostovi "!a B")
-- Správna odpoveď je v dátach zakódovaná, aby ju nikto nevidel len tak (pre zábavu, nie pre tajomstvo).
local ADDON, ns = ...
local E = ns.Events
local QZ = {}
E.Quiz = QZ

local LETTERS = { "A", "B", "C", "D" }

local function D(e) return type(e.data) == "table" and e.data or {} end
local function Update(e, fn)
    local d = ns.DeepCopy(D(e))
    fn(d)
    return ns:DoOp({ op = "evset", id = e.id, data = d })
end

function QZ.Encode(i, c) return ((c - 1 + i * 3) % 4) + 1 end
function QZ.Decode(i, k) return ((k - 1 - i * 3) % 4 + 4) % 4 + 1 end

function QZ.IsOpen(e)
    local d = D(e)
    if e.status ~= "live" or not d.cur or not d.openAt then return false end
    if d.reveal and d.reveal[d.cur] then return false end
    return ns.Now() <= (tonumber(d.openAt) or 0) + (tonumber(d.secs) or 20)
end

-- odpoveď hráča: iba na otvorenú otázku, iba raz, v čase (+3 s na oneskorenie správ)
E.MeCheck.quiz = function(e, who, op, sender, cur)
    local d = D(e)
    local q, a = tonumber(op.q), tonumber(op.a)
    if not q or q ~= tonumber(d.cur) or not a or a < 1 or a > 4 or a % 1 ~= 0 then return nil, "no open question" end
    if d.reveal and d.reveal[q] then return nil, "the answer was already shown" end
    local dt = ns.OpNow() - (tonumber(d.openAt) or 0)
    -- (hodiny hráčov sa môžu trochu líšiť)
    if dt < -30 or dt > (tonumber(d.secs) or 20) + 8 then return nil, "too late" end
    if dt < 0 then dt = 0 end
    local new = ns.DeepCopy(cur)
    new.ans = type(new.ans) == "table" and new.ans or {}
    if new.ans[q] then return nil, "already answered" end
    new.ans[q] = { a = a, dt = dt }
    return new
end

-- body: za správnu odpoveď pr, najrýchlejší správny +pf
function QZ:Scores(e)
    local d = D(e)
    local pr, pf = tonumber(d.pr) or 2, tonumber(d.pf) or 1
    local rows = {}
    for n, m in pairs(type(e.me) == "table" and e.me or {}) do
        rows[n] = { name = n, pts = 0, right = 0, answered = 0, time = 0 }
        for _ in pairs(type(m.ans) == "table" and m.ans or {}) do rows[n].answered = rows[n].answered + 1 end
    end
    for i, q in ipairs(d.q or {}) do
        if d.reveal and d.reveal[i] and q.k then
            local c = QZ.Decode(i, q.k)
            local fast, fastT
            for n, m in pairs(type(e.me) == "table" and e.me or {}) do
                local an = type(m.ans) == "table" and m.ans[i]
                if an and an.a == c then
                    rows[n].pts = rows[n].pts + pr
                    rows[n].right = rows[n].right + 1
                    rows[n].time = rows[n].time + (tonumber(an.dt) or 0)
                    if not fastT or (tonumber(an.dt) or 99) < fastT then fast, fastT = n, tonumber(an.dt) or 99 end
                end
            end
            if fast then rows[fast].pts = rows[fast].pts + pf end
        end
    end
    local list = {}
    for _, r in pairs(rows) do list[#list + 1] = r end
    table.sort(list, function(a, b)
        if a.pts ~= b.pts then return a.pts > b.pts end
        if a.time ~= b.time then return a.time < b.time end
        return a.name < b.name
    end)
    return list
end

local function GuildChat(msg) if E.Chat then E.Chat(msg, "GUILD") end end

function QZ:Ask(e, i)
    local d = D(e)
    local q = d.q and d.q[i]
    if not q then return end
    if e.status ~= "live" then ns:DoOp({ op = "evset", id = e.id, status = "live" }) end
    Update(e, function(dd) dd.cur, dd.openAt = i, ns.Now() end)
    local a = q.a or {}
    local l1 = string.format("[GSR] Quiz %d/%d: %s", i, #d.q, q.t or "")
    local l2 = string.format("A) %s  B) %s  C) %s  D) %s  - answer in GuildSR > Events or whisper %s !a B (%d s)", a[1] or "", a[2] or "", a[3] or "", a[4] or "",
        ns.PlayerName(), tonumber(d.secs) or 20)
    if #l1 > 250 then l1 = l1:sub(1, 247) .. "..." end
    if #l2 > 250 then l2 = l2:sub(1, 247) .. "..." end
    GuildChat(l1)
    C_Timer.After(0.3, function() GuildChat(l2) end)
end

function QZ:Reveal(e)
    local d = D(e)
    local i = d.cur
    local q = i and d.q and d.q[i]
    if not q then return end
    Update(e, function(dd) dd.reveal = type(dd.reveal) == "table" and dd.reveal or {} dd.reveal[i] = true end)
    local c = QZ.Decode(i, q.k or 1)
    local fast, fastT, right = nil, nil, 0
    for n, m in pairs(type(e.me) == "table" and e.me or {}) do
        local an = type(m.ans) == "table" and m.ans[i]
        if an and an.a == c then
            right = right + 1
            if not fastT or (tonumber(an.dt) or 99) < fastT then fast, fastT = n, tonumber(an.dt) or 99 end
        end
    end
    GuildChat(string.format("[GSR] Quiz %d: the answer is %s) %s - %d right%s.", i, LETTERS[c], (q.a or {})[c] or "", right,
        fast and (", fastest " .. fast .. string.format(" (%.1f s)", fastT)) or ""))
end

function QZ:Answer(e, a)
    local d = D(e)
    if not QZ.IsOpen(e) then ns:Print("No question is open right now.", "important") return end
    ns:DoOp({ op = "evme", id = e.id, q = d.cur, a = a })
end

-- šepot hostovi: "!a B"
ns:On("CHAT_MSG_WHISPER", function(msg, sender)
    if type(msg) ~= "string" or ns.IsSecret(msg) or type(sender) ~= "string" then return end
    local letter = msg:match("^%s*!a%s+([AaBbCcDd])%s*$")
    if not letter then return end
    local me = ns.PlayerName()
    for _, e in pairs(E:State().events) do
        if type(e) == "table" and e.kind == "quiz" and e.host and ns.SameName(e.host, me) and QZ.IsOpen(e) then
            local a = ({ a = 1, b = 2, c = 3, d = 4 })[letter:lower()]
            ns:DoOp({ op = "evme", id = e.id, name = ns.Short(sender), q = D(e).cur, a = a })
            return
        end
    end
end)

function QZ:Finish(e)
    local list = self:Scores(e)
    local first, second = list[1] and list[1].pts > 0 and list[1].name, list[2] and list[2].pts > 0 and list[2].name
    ns.UI.W.Ask("Winner " .. (first or "-") .. ", 2nd " .. (second or "-") .. ". Gold for them (e.g. 100 50) - 0 = no gold:", "0", function(txt)
        local g1, g2 = (txt or ""):match("(%d+)%D*(%d*)")
        -- body za účasť: každý, kto odpovedal aspoň raz
        local res, owed = E:BuildResults(e, first or nil, second or nil, g1, g2)
        local pts = e.pts or {}
        for _, r in ipairs(list) do
            if r.answered > 0 and not res[r.name] then res[r.name] = { pts = tonumber(pts.join) or 0 } end
        end
        ns:DoOp({ op = "evresult", id = e.id, results = res, owed = owed, finish = true })
    end)
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local UI = ns.UI
local W = UI.W
local C = W.C

local function Field(parent, label, w, x, y, ph)
    local l = W.Label(parent, label, "GameFontHighlightSmall", C.muted)
    l:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local e = W.EditBox(parent, w, ph)
    e:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -4)
    e:SetHeight(24)
    return e
end

E.KindUI.quiz = {
    tick = true,
    desc = "Questions are posted to guild chat; everyone answers A-D in the addon (or whispers the host !a B). Points for the right answer, extra for the fastest.",
    SetupBuild = function(f)
        local o = { q = {} }
        o.secs = Field(f, "Seconds per question", 60, 0, 0, "20")
        o.pr = Field(f, "Points: right", 60, 0, -48, "2")
        o.pf = Field(f, "Fastest bonus", 60, 90, -48, "1")
        local cap = W.Caption(f, "QUESTIONS (PLAYERS SEE THEM ONLY WHEN ASKED)")
        cap:SetPoint("TOPLEFT", f, "TOPLEFT", 220, 0)
        o.list = W.CreateList(f, { { w = 520 } }, 6, 24)
        o.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 220, -18)
        o.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 34)
        o.add = W.Btn(f, "Add question", 120, function()
            W.Ask("Question | answer A | B | C | D | right letter, e.g.  Who drops the Head of Onyxia? | Nefarian | Onyxia | Ragnaros | Vael | B", "", function(txt)
                local parts = {}
                txt = (txt or ""):gsub("||", "|")
                for p in ((txt or "") .. "|"):gmatch("(.-)|") do parts[#parts + 1] = strtrim(p) end
                local right = parts[6] and ({ A = 1, B = 2, C = 3, D = 4 })[parts[6]:upper()]
                if #parts < 6 or parts[1] == "" or not right then ns:Print("Write: question | A | B | C | D | right letter (A-D).", "important") return end
                o.q[#o.q + 1] = { t = parts[1], a = { parts[2], parts[3], parts[4], parts[5] }, c = right }
                o:Show()
            end)
        end, "primary", 26)
        o.add:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
        function o:Show()
            local data = {}
            for i, q in ipairs(self.q) do
                data[#data + 1] = { noIcon = true, cols = { i .. ". " .. q.t .. W.HEX.muted .. "  (" .. LETTERS[q.c] .. ")|r" },
                    btn = { text = "Remove", w = 70, style = "danger", fn = function() table.remove(self.q, i) self:Show() end } }
            end
            if #data == 0 then data[1] = { noIcon = true, wide = true, cols = { W.HEX.muted .. "No questions yet - add some. You can also add them later with Change event.|r" } } end
            self.list:SetData(data)
        end
        function o:Load(d)
            d = d or {}
            self.secs:SetText(tostring(d.secs or 20))
            self.pr:SetText(tostring(d.pr or 2))
            self.pf:SetText(tostring(d.pf or 1))
            self.q = {}
            for i, q in ipairs(d.q or {}) do self.q[i] = { t = q.t, a = q.a, c = q.k and QZ.Decode(i, q.k) or 1 } end
            self:Show()
        end
        function o:Get()
            local function n(b, lo, hi, def) local v = tonumber(strtrim(b:GetText() or "")) if not v then return def end return math.max(lo, math.min(hi, math.floor(v))) end
            local q = {}
            for i, x in ipairs(self.q) do q[i] = { t = x.t, a = x.a, k = QZ.Encode(i, x.c) } end
            return { secs = n(self.secs, 5, 120, 20), pr = n(self.pr, 0, 100, 2), pf = n(self.pf, 0, 100, 1), q = q }
        end
        return o
    end,
    Stats = function(e)
        local d = D(e)
        local n = #(d.q or {})
        local answered = 0
        for _, m in pairs(type(e.me) == "table" and e.me or {}) do if type(m.ans) == "table" and d.cur and m.ans[d.cur] then answered = answered + 1 end end
        return { { "QUESTION", (d.cur or 0) .. " / " .. n }, { "ANSWERED", tostring(answered) }, { "PRIZE", (e.prize and e.prize ~= "") and e.prize or "-" } }
    end,
    DetailBuild = function(f)
        local o = {}
        o.q = W.Label(f, "", "GameFontHighlightLarge", { 0.945, 0.957, 0.973 })
        o.q:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        o.q:SetPoint("RIGHT", f, "RIGHT", -300, 0)
        o.q:SetJustifyH("LEFT")
        o.btns = {}
        for i = 1, 4 do
            local b = W.Btn(f, "", 170, nil, nil, 30)
            b:GetFontString():SetJustifyH("LEFT")
            b:GetFontString():ClearAllPoints()
            b:GetFontString():SetPoint("LEFT", 8, 0)
            b:GetFontString():SetPoint("RIGHT", -8, 0)
            o.btns[i] = b
        end
        o.timer = W.Label(f, "", "GameFontNormal", C.yellow or C.text)
        o.cap = W.Caption(f, "SCOREBOARD")
        o.cap:SetPoint("TOPRIGHT", f, "TOPRIGHT", -200, 0)
        o.board = W.CreateList(f, { { w = 140 }, { w = 40, align = "RIGHT" }, { w = 60, align = "RIGHT" } }, 6, 22)
        o.board.sf:SetPoint("TOPLEFT", f, "TOPRIGHT", -280, -18)
        o.board.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 34)
        o.ask = W.Btn(f, "Ask next question", 140, nil, "primary", 26)
        o.ask:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
        W.Tip(o.ask, "Ask", "Posts the next question to guild chat and opens the answers for the set time.")
        o.rev = W.Btn(f, "Show answer", 110, nil, nil, 26)
        o.rev:SetPoint("RIGHT", o.ask, "LEFT", -6, 0)
        W.Tip(o.rev, "Show answer", "Closes the question, posts the right answer and the fastest player to guild chat, and counts the points.")
        o.info = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.info:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 6)
        o.info:SetPoint("RIGHT", o.rev, "LEFT", -12, 0)
        o.info:SetJustifyH("LEFT")
        function o:Refresh(e)
            local d = D(e)
            local qs = d.q or {}
            local i = d.cur
            local q = i and qs[i]
            local edit = E:CanEdit(e)
            local open = QZ.IsOpen(e)
            local mine = type(e.me) == "table" and e.me[ns.PlayerName()]
            local myAns = mine and type(mine.ans) == "table" and i and mine.ans[i]
            local revealed = i and d.reveal and d.reveal[i]
            local c = (revealed and q and q.k) and QZ.Decode(i, q.k) or nil
            o.q:SetText(q and ("Question " .. i .. " of " .. #qs .. "\n" .. (q.t or "")) or (W.HEX.muted .. (e.status == "live" and "Waiting for the first question..." or "The quiz hasn't started.") .. "|r"))
            local w = math.max(300, (f:GetWidth() or 600) - 300)
            local bw = math.floor((w - 8) / 2)
            for k, b in ipairs(o.btns) do
                b:SetShown(q ~= nil)
                if q then
                    b:SetWidth(bw)
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", f, "TOPLEFT", ((k - 1) % 2) * (bw + 8), -60 - math.floor((k - 1) / 2) * 36)
                    local txt = W.HEX.yellow .. LETTERS[k] .. "|r  " .. ((q.a or {})[k] or "")
                    if c == k then txt = W.HEX.green .. LETTERS[k] .. "  " .. ((q.a or {})[k] or "") .. "  · correct|r"
                    elseif myAns and myAns.a == k then txt = txt .. W.HEX.muted .. "  · your answer|r" end
                    b:SetText(txt)
                    b:SetEnabled(open and not myAns and true or false)
                    b:SetScript("OnClick", function() QZ:Answer(e, k) end)
                end
            end
            o.timer:ClearAllPoints()
            o.timer:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -136)
            local left = open and math.max(0, (tonumber(d.openAt) or 0) + (tonumber(d.secs) or 20) - ns.Now()) or nil
            o.timer:SetText(left and (left .. " s left" .. (myAns and ("  ·  you answered " .. LETTERS[myAns.a]) or "")) or "")
            local data = { { header = true, noIcon = true, cols = { "PLAYER", "PTS", "RIGHT" } } }
            for _, r in ipairs(QZ:Scores(e)) do
                data[#data + 1] = { noIcon = true, cols = { E.ColoredName(r.name), tostring(r.pts), r.right .. " / " .. r.answered } }
            end
            o.board:SetData(data)
            local live = e.status ~= "done" and e.status ~= "cancelled"
            local nextI = (i or 0) + 1
            o.ask:SetShown(edit and live and qs[nextI] ~= nil and (not i or revealed))
            o.ask:SetText("Ask question " .. nextI)
            o.ask:SetScript("OnClick", function() QZ:Ask(e, nextI) end)
            o.rev:SetShown(edit and live and i ~= nil and not revealed and ns.Now() > (tonumber(d.openAt) or 0) + (tonumber(d.secs) or 20) + 3)
            o.rev:SetScript("OnClick", function() QZ:Reveal(e) end)
            if edit and #qs == 0 then o.info:SetText("No questions yet - add them with ... > Change event.")
            elseif edit then o.info:SetText(#qs .. " questions. Ask one, wait for the answers, then Show answer.")
            else o.info:SetText("Answer with the buttons, or whisper " .. (e.host or "the host") .. " !a B.") end
        end
        return o
    end,
    Finish = function(e) QZ:Finish(e) end,
}
