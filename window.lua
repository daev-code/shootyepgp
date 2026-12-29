-- One flat window with tabs instead of the old Tablet windows and FuBar menu.
local ADDON, ns = ...
local L, P, Color = ns.L, ns.Points, ns.Color
local LOOT = ns.LOOT
local ROWS, ROW_H, WIDTH = 20, 17, 560
local GOLD, GREY, GREEN, RED = "ffd9c27a", "ff8c8c8c", "ff6fa86f", "ffb86060"

local win, tab, offset = nil, "Standings", 0

local function Skin(frame, alpha)
  frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  frame:SetBackdropColor(0.06, 0.06, 0.06, alpha or 0.92)
  frame:SetBackdropBorderColor(0.25, 0.25, 0.25, 1)
end
local function Text(parent, size)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(STANDARD_TEXT_FONT, size or 12, "")
  fs:SetShadowOffset(1, -1)
  fs:SetWordWrap(false)
  return fs
end

-- Tooltips wait half a second and can be switched off in the Options tab.
local function Tip(frame, getText, instant) -- instant: without the wait, for the minimap button
  frame:HookScript("OnEnter", function(self)
    local function show()
      local text = not sepgp_window.hidetips and getText(self)
      if not text or not self:IsMouseOver() then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if string.find(text, "^item:") then GameTooltip:SetHyperlink(text) else GameTooltip:SetText(text, 0.9, 0.9, 0.9, 1, true) end
      GameTooltip:Show()
    end
    if instant then show() else self.tipWait = C_Timer.NewTimer(0.5, show) end
  end)
  frame:HookScript("OnLeave", function(self)
    if self.tipWait then self.tipWait:Cancel() self.tipWait = nil end
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end)
end

local function Button(parent, label, width, onClick, tip)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(width, 20)
  Skin(b, 1)
  b.text = Text(b)
  b.text:SetPoint("CENTER")
  b.text:SetText(label)
  b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(0.55, 0.5, 0.35, 1) end)
  b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.25, 0.25, 0.25, 1) end)
  b:SetScript("OnClick", onClick)
  if tip then Tip(b, function() return type(tip) == "function" and tip() or tip end) end
  return b
end

local function Dialog(name, width, height)
  local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  f:SetSize(width, height)
  f:SetPoint("CENTER", 0, 120)
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(true)
  Skin(f, 0.97)
  f.title = Text(f)
  f.title:SetPoint("TOPLEFT", 10, -10)
  f.title:SetPoint("TOPRIGHT", -10, -10)
  f.title:SetJustifyH("LEFT")
  f:Hide()
  tinsert(UISpecialFrames, name)
  return f
end
local function EditBox(parent, width)
  local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
  e:SetSize(width, 20)
  Skin(e, 1)
  e:SetFont(STANDARD_TEXT_FONT, 12, "")
  e:SetTextInsets(5, 5, 0, 0)
  e:SetAutoFocus(false)
  e:SetScript("OnEscapePressed", function() parent:Hide() end)
  return e
end

local confirm
function ns.Confirm(question, onYes, seconds)
  if not confirm then
    confirm = Dialog("shootyepgpConfirm", 340, 70)
    confirm.yes = Button(confirm, YES, 90, function() confirm:Hide() confirm.onYes() end)
    confirm.yes:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -5, 10)
    confirm.no = Button(confirm, NO, 90, function() confirm:Hide() end)
    confirm.no:SetPoint("BOTTOMLEFT", confirm, "BOTTOM", 5, 10)
  end
  if confirm.timer then confirm.timer:Cancel() confirm.timer = nil end
  confirm.title:SetText(question)
  confirm.onYes = onYes
  if seconds then confirm.timer = C_Timer.NewTimer(seconds, function() confirm:Hide() end) end
  confirm:Show()
end

local ask
local function Ask(question, value, onDone)
  if not ask then
    ask = Dialog("shootyepgpAsk", 340, 90)
    ask.edit = EditBox(ask, 320)
    ask.edit:SetPoint("TOP", 0, -32)
    local function done() ask:Hide() ask.onDone(strtrim(ask.edit:GetText())) end
    ask.edit:SetScript("OnEnterPressed", done)
    ask.ok = Button(ask, OKAY, 90, done)
    ask.ok:SetPoint("BOTTOM", 0, 8)
  end
  ask.title:SetText(question)
  ask.onDone = onDone
  ask.edit:SetText(value or "")
  ask:Show()
  ask.edit:SetFocus()
end

local export
local function ShowExport()
  if not export then
    export = Dialog("shootyepgpExport", 360, 320)
    local scroll = CreateFrame("ScrollFrame", nil, export)
    scroll:SetPoint("TOPLEFT", 10, -30)
    scroll:SetPoint("BOTTOMRIGHT", -10, 10)
    local e = CreateFrame("EditBox", nil, scroll)
    e:SetMultiLine(true)
    e:SetFont(STANDARD_TEXT_FONT, 12, "")
    e:SetWidth(340)
    e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed", function() export:Hide() end)
    scroll:SetScrollChild(e)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
      self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 40)))
    end)
    export.edit = e
  end
  export.title:SetText(Color(GOLD, L["Ctrl-C to copy. Esc to close."]))
  export.edit:SetText(ns.Export())
  export:Show()
  export.edit:SetFocus()
  export.edit:HighlightText()
end

-- Works out the exact note the 1.12 addon would store. Nothing is saved; the officer decides what to do with it.
local calc
local function ShowCalculator(name)
  if not calc then
    calc = Dialog("shootyepgpCalculator", 380, 170)
    local function label(text, y)
      local fs = Text(calc)
      fs:SetPoint("TOPLEFT", 10, y)
      fs:SetText(text)
      return fs
    end
    calc.now = label("", -32)
    label("EP change", -57) label("GP change", -57):SetPoint("TOPLEFT", 190, -57)
    calc.ep, calc.gp, calc.note = EditBox(calc, 80), EditBox(calc, 80), EditBox(calc, 360)
    calc.ep:SetPoint("TOPLEFT", 90, -53)
    calc.gp:SetPoint("TOPLEFT", 270, -53)
    label("New officer note (copy)", -84)
    calc.note:SetPoint("TOPLEFT", 10, -100)
    calc.info = label("", -128)
    label(Color(GREY, "Only a calculation: this addon does not change notes."), -146)
    function calc:Update()
      local m = ns.Find(self.name)
      if not m then self:Hide() return end
      local function whole(box)
        local n = tonumber(box:GetText())
        return n and n == math.floor(n) and math.abs(n) < 100000 and n or nil
      end
      local note = P.add(m.note, whole(self.ep), whole(self.gp))
      local ep, gp = P.parse(note)
      self.now:SetText("Now: " .. Color("ffffffff", m.note == "" and "(empty note)" or m.note))
      self.note:SetText(note)
      self.info:SetText(#note > P.NOTE_MAX and Color(RED, "Too long for a guild note (31 characters).")
        or string.format("%d EP, %d GP, %.2f PR", ep, gp, ep / gp))
    end
    for _, box in ipairs({ calc.ep, calc.gp }) do box:SetScript("OnTextChanged", function() calc:Update() end) end
  end
  local main = sepgp_altspool and ns.MainOf(ns.Find(name))
  calc.name = main and main.name or name
  calc.title:SetText(Color(GOLD, "Note calculator: " .. calc.name))
  calc.ep:SetText("") calc.gp:SetText("")
  calc:Update()
  calc:Show()
end

---------------------------------------------------------------- tabs: columns and rows
local function Cycle(list, value, step)
  for i, v in ipairs(list) do if v == value then return list[(i - 1 + step) % #list + 1] end end
  return list[1]
end
local function Named(m) return Color(ns.ClassColor(m.token), m.name) end
local QUALITY = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary" }

local function OptionRows()
  local rows, officer = {}, ns.CanEdit()
  local function head(text) rows[#rows + 1] = { Color(GOLD, text), "" } end
  local function add(label, value, tip, click) rows[#rows + 1] = { label, value, tip = tip, click = click } end
  local function toggle(label, global, tip, inverted)
    local on = not not _G[global]
    if inverted then on = not on end
    add(label, on and Color(GREEN, "on") or Color(GREY, "off"), tip, function() _G[global] = not _G[global] end)
  end
  local function number(label, value, tip, min, max, set)
    add(label, value, tip, officer and function()
      Ask(label .. " (" .. min .. " to " .. max .. ")", tostring((string.gsub(value, "%%", ""))), function(text)
        local n = tonumber(text)
        if n and n >= min and n <= max then set(n) ns.RefreshWindow() else ns.Print("Not a number from " .. min .. " to " .. max .. ".") end
      end)
    end)
  end
  head("You")
  add("Main character", sepgp_main or Color(RED, "not set"), L["Set your Main Character for Reserve List."], function()
    Ask("Main character", sepgp_main or "", function(text)
      local m = ns.Verify(text)
      if m then sepgp_main = m.name ns.RefreshWindow() end
    end)
  end)
  add("Reserves channel", ns.ChannelID() and Color(GREEN, "joined") or Color(GREY, "not joined"),
    "Join or leave " .. (sepgp_reservechannel or "the reserves channel") .. ", where officers ask who is on standby.", ns.ToggleChannel)
  add("Help tooltips", sepgp_window.hidetips and Color(GREY, "off") or Color(GREEN, "on"), "Show these explanations. The Help tab has them too.",
    function() sepgp_window.hidetips = not sepgp_window.hidetips end)
  head("Guild rules (sent by the guild leader's 1.12 addon)")
  local note = officer and "\nA change here is only for you and lasts until the guild leader's addon sends the rules again." or ""
  add("Raid progress", sepgp_progress, "Highest tier the guild raids. Sets item prices." .. note, officer and function(button)
    sepgp_progress = Cycle(ns.PROGRESS, sepgp_progress, button == "RightButton" and -1 or 1)
  end)
  number("Offspec price", string.format("%g%%", sepgp_discount * 100), "Part of the GP price paid for offspec items." .. note, 0, 100, function(n) sepgp_discount = n / 100 end)
  number("Minimum EP", tostring(sepgp_minep), "Members below this are sorted last." .. note, 0, 1000, function(n) sepgp_minep = n end)
  number("Decay", string.format("%g%%", P.round((1 - sepgp_decay) * 1000) / 10), "Used for the cap warning only. Decay itself is run on 1.12." .. note, 1, 50, function(n) sepgp_decay = 1 - n / 100 end)
  add("Alts use the main's points", sepgp_altspool and string.format("yes, %g%% EP", sepgp_altpercent * 100) or "no", "Set by the guild leader on 1.12.")
  if officer then
    head("Master looter")
    toggle("Announce loot", "sepgp_announce_off", L["Announce dropped items to raid/party chat when you open a corpse as master looter."], true)
    add("Announce from", QUALITY[tonumber(sepgp_announce_quality) or 2], L["Items at or above this quality are announced. Gray and white items are never announced."],
      function() sepgp_announce_quality = Cycle({ 2, 3, 4, 5 }, tonumber(sepgp_announce_quality) or 2, 1) end)
    add("Announce binding", ({ both = "BoP and BoE", bop = "BoP only", boe = "BoE only" })[sepgp_announce_bind or "both"], L["Which items to announce: BoP only, BoE only, or both. Quest items count as BoP, items without binding count as BoE."],
      function() sepgp_announce_bind = Cycle({ "both", "bop", "boe" }, sepgp_announce_bind or "both", 1) end)
    toggle("Auto-loot trash", "sepgp_autoloot", L["Automatically hand off items at or below the chosen quality to a designated player when the loot window opens."])
    add("Auto-loot up to", QUALITY[tonumber(sepgp_autoloot_quality) or 2], "BoP and quest items are always skipped.",
      function() sepgp_autoloot_quality = Cycle({ 0, 1, 2, 3, 4 }, tonumber(sepgp_autoloot_quality) or 2, 1) end)
    add("Auto-loot target", sepgp_autoloot_target and sepgp_autoloot_target ~= "" and sepgp_autoloot_target or "yourself", L["Character to receive auto-looted trash. Leave blank to keep it yourself."],
      function() Ask("Auto-loot target", sepgp_autoloot_target or "", function(text) sepgp_autoloot_target = text ns.RefreshWindow() end) end)
  end
  return rows
end

local HELP = {
  "Points are read from the officer notes. This edition never writes them:",
  "awards, GP, decay, rank overrides, import and reset are done on the 1.12 client.",
  "",
  "Item tooltips show the GP price and what buying it does to your PR.",
  "When the master looter asks for bids, click Mainspec or Offspec in chat.",
  "Bids show PR = EP / GP; rank priority comes first (ranks.lua).",
  "",
  "Master looter: Alt+click an item in the loot window or a BoE in your bags to ask for bids.",
  "Bids tab: click a bid to announce the winner, Ctrl+click to give the item,",
  "Shift+click to add it to the Loot tab.",
  "Loot tab: click a drop to change its GP type. It is a list of what to enter on 1.12.",
  "Officers: right-click a name in Standings for the note calculator.",
  "Reserves tab: AFK check asks the reserves channel who is on standby.",
  "",
  "Minimap button: left-click standings, right-click options.",
  "Officers: Ctrl reserves, Alt bids, Shift loot, Ctrl+Alt alts, Ctrl+Shift logs.",
  "/shooty opens and closes this window.",
}

local TABS = {
  Standings = { columns = { { "Name", 180 }, { "Rank", 140 }, { "EP", 60, "RIGHT" }, { "GP", 60, "RIGHT" }, { "PR", 90, "RIGHT" } },
    empty = function()
      if not IsInGuild() then return "You are not in a guild." end
      if not ns.CanView() then return "Your guild rank can't see officer notes on this client, so points can't be read." end
      return "Nobody with more than 100 EP found. The guild list may still be loading."
    end,
    rows = function()
      local rows, last = {}, nil
      if not ns.CanView() then return rows end
      for _, s in ipairs(ns.Standings()) do
        local group = ns.GroupText(s.group)
        if group and group ~= last then rows[#rows + 1] = { Color(GREEN, group) } last = group end
        local low = sepgp_minep > 0 and s.ep < sepgp_minep
        local pr = string.format("%.4g", s.pr)
        if low then pr = Color(RED, pr) end
        local name = Named(s)
        if s.name == ns.me or s.name == sepgp_main then
          name = "(*)" .. name
          local change = P.capcalc(s.ep, s.gp, sepgp_decay)
          if change < 0 then pr = pr .. Color(RED, string.format("(%.4g)", change)) end
        end
        rows[#rows + 1] = { name, s.rank, low and Color(RED, s.ep) or s.ep, s.gp, pr, tip = ns.CanEdit() and "Right-click: note calculator.",
          click = function(button) if button == "RightButton" and ns.CanEdit() then ShowCalculator(s.name) end end }
      end
      return rows
    end,
    buttons = {
      { function() return sepgp_raidonly and "Raid only" or "Everyone" end, 90, function() sepgp_raidonly = not sepgp_raidonly end, "Show the whole guild or only members in your raid." },
      { function() return "Group: " .. (sepgp_groupbyclass and "class" or sepgp_groupbyarmor and "armor" or sepgp_groupbyrole and "role" or "none") end, 110, function()
        local now = sepgp_groupbyclass and "class" or sepgp_groupbyarmor and "armor" or sepgp_groupbyrole and "role" or "none"
        local new = Cycle({ "none", "class", "armor", "role" }, now, 1)
        sepgp_groupbyclass, sepgp_groupbyarmor, sepgp_groupbyrole = new == "class", new == "armor", new == "role"
      end, "Sort the list into groups." },
      { "Refresh", 80, function() ns.RequestRoster() ns.UpdateRoster() end, "Ask the server for the guild list again." },
      { "Export", 80, function() ShowExport() end, L["Export standings to csv."] } } },
  Bids = { officer = true, columns = { { "Name", 170 }, { "MS/OS", 60 }, { "Rank", 140 }, { "PR", 60, "RIGHT" }, { "Main", 100 } },
    empty = function() return "No bids. Alt+click an item in the loot window to ask for them." end,
    rows = function()
      local rows, item = {}, ns.bidItem
      if not item then return rows end
      local price = sepgp_prices:GetPrice(item.id, sepgp_progress)
      rows[1] = { item.link, "", price and string.format("%d GP, offspec %d", price, P.offspec(price, sepgp_discount)) or "no price", "", ns.countText or "", tip = "item:" .. item.id }
      for _, bid in ipairs(ns.bids) do
        local low = sepgp_minep > 0 and bid.ep < sepgp_minep
        local pr = string.format("%.4g", bid.pr)
        rows[#rows + 1] = { Named(bid) .. (bid.main and "(" .. L["Alt"] .. ")" or ""), bid.spec, bid.rank, low and Color(RED, pr) or pr, bid.main or "",
          tip = "Click: announce as winner.\nCtrl+click: give the item from the open corpse.\nShift+click: add to the Loot tab.",
          click = function()
            if IsControlKeyDown() then ns.GiveBidItem(bid)
            elseif IsShiftKeyDown() then ns.RecordLoot(bid.name, item.link, "bids")
            else ns.Widest(string.format("Winning Bid: %s %s (%.03f PR)", bid.name, bid.rank .. "(" .. bid.spec .. ")", bid.pr)) end
          end }
      end
      return rows
    end,
    buttons = { { "Countdown", 90, function() ns.Countdown() end, "Count down from 5 in raid chat." }, { "Clear", 70, function() ns.ClearBids() end, "Forget this item and its bids." } } },
  Loot = { officer = true, columns = { { "Time", 100 }, { "Item", 180 }, { "Binds", 50 }, { "Looter", 90 }, { "GP to enter on 1.12", 120 } },
    empty = function() return "No loot recorded." end,
    rows = function()
      local rows = {}
      for i = #sepgp_looted, 1, -1 do
        local d = sepgp_looted[i]
        local action, gp = d[LOOT.action] or ns.ACTIONS[1], nil
        if action == ns.ACTIONS[2] then gp = d[LOOT.price] elseif action == ns.ACTIONS[3] then gp = d[LOOT.off_price] end
        local shown = gp and action .. ": " .. gp or action
        if action == ns.ACTIONS[1] then shown = Color(RED, action) end
        rows[#rows + 1] = { d[LOOT.time], d[LOOT.item], d[LOOT.bind], d[LOOT.player_c], shown, tip = "Click to change the GP type. This is only a note for yourself; no GP is given.",
          click = function(button) d[LOOT.action] = Cycle(ns.ACTIONS, action, button == "RightButton" and -1 or 1) end }
      end
      return rows
    end,
    buttons = { { "Clear", 70, function() ns.Confirm("Clear the recorded loot?", function() sepgp_looted = {} ns.RefreshWindow() end) end, L["Clear Loot."] } } },
  Reserves = { officer = true, columns = { { "Name", 200 }, { "Rank", 170 }, { "On alt", 150 } },
    empty = function() return ns.AfkLeft() and "Waiting for answers: " .. ns.AfkLeft() .. " sec" or "No reserves. Run an AFK check to build the list." end,
    rows = function()
      local rows = {}
      for _, r in ipairs(ns.reserves) do rows[#rows + 1] = { Named(r), r.rank, r.alt or "" } end
      table.sort(rows, function(a, b) return a[1] < b[1] end)
      if #rows > 0 and ns.AfkLeft() then table.insert(rows, 1, { Color(GOLD, ns.AfkLeft() .. " sec left") }) end
      return rows
    end,
    buttons = { { "AFK check", 90, function() ns.AfkCheck() end, "Ask the reserves channel who is available. Answers are taken for 60 seconds." } } },
  Alts = { officer = true, columns = { { "Main", 160 }, { "Alts", 370 } },
    empty = function() return "No alts. An alt's officer note names the main like {Main}." end,
    rows = function()
      local rows = {}
      for _, entry in ipairs(ns.Alts()) do
        local names = {}
        for _, m in ipairs(entry.alts) do names[#names + 1] = Named(m) end
        rows[#rows + 1] = { Named(entry.main), table.concat(names, ", ") }
      end
      return rows
    end },
  Logs = { officer = true, columns = { { "Time", 110 }, { "Action", 420 } },
    empty = function() return "Nothing logged." end,
    rows = function()
      local rows = {}
      for i = #sepgp_log, 1, -1 do rows[#rows + 1] = { Color(GREY, sepgp_log[i][1]), sepgp_log[i][2], tip = sepgp_log[i][2] } end
      return rows
    end,
    buttons = { { "Clear", 70, function() ns.Confirm("Clear the log?", function() sepgp_log = {} ns.RefreshWindow() end) end, L["Clear Logs."] } } },
  Options = { columns = { { "Option", 330 }, { "Value (click to change)", 200 } }, rows = OptionRows },
  Help = { columns = { { "Help", 530 } }, rows = function()
    local rows = {}
    for i, line in ipairs(HELP) do rows[i] = { line } end
    return rows
  end },
}
local ORDER = { "Standings", "Bids", "Loot", "Reserves", "Alts", "Logs", "Options", "Help" }

---------------------------------------------------------------- the window
local function Label(button, spec)
  button.text:SetText(type(spec[1]) == "function" and spec[1]() or spec[1])
end

local function Allowed(name) -- a master looter without note rights still needs the bids
  return not TABS[name].officer or ns.CanEdit() or name == "Bids" and ns.IsMaster()
end

local function Draw()
  if not (win and win:IsShown()) then return end
  if not Allowed(tab) then tab = "Standings" end
  local x = 8
  for _, name in ipairs(ORDER) do
    local b = win.tabs[name]
    b:SetShown(Allowed(name))
    if b:IsShown() then
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", x, -30)
      x = x + b:GetWidth() + 4
    end
    if name == tab then b.text:SetTextColor(0.9, 0.78, 0.45) else b.text:SetTextColor(0.7, 0.7, 0.7) end
    for i, button in ipairs(b.actions) do
      button:SetShown(name == tab)
      if name == tab then Label(button, TABS[name].buttons[i]) end
    end
  end
  local def = TABS[tab]
  local rows = def.rows()
  offset = math.max(0, math.min(offset, #rows - ROWS))
  local function place(row, cells, header)
    local left = 0
    for i = 1, 5 do
      local fs, column = row.cells[i], def.columns[i]
      if column then
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", left + 4, 0)
        fs:SetWidth((cells and not header and #cells == 1) and 530 or column[2] - 6)
        fs:SetJustifyH(column[3] or "LEFT")
        fs:SetText(cells and cells[i] ~= nil and tostring(cells[i]) or "")
        left = left + column[2]
      else
        fs:SetText("")
      end
    end
  end
  local titles = {}
  for i, column in ipairs(def.columns) do titles[i] = Color(GOLD, column[1]) end
  place(win.header, titles, true)
  for i = 1, ROWS do
    local row, cells = win.rows[i], rows[i + offset]
    row.data = cells
    row:SetShown(cells ~= nil)
    if cells then place(row, cells) end
  end
  win.empty:SetText(#rows == 0 and def.empty and def.empty() or "")
  win.count:SetText(#rows > ROWS and string.format("%d-%d of %d", offset + 1, math.min(#rows, offset + ROWS), #rows) or "")
end
ns.RefreshWindow = Draw

local function Create()
  win = CreateFrame("Frame", "shootyepgpFrame", UIParent, "BackdropTemplate")
  win:Hide()
  win:SetSize(WIDTH, ROWS * ROW_H + 112)
  win:SetFrameStrata("HIGH")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relative, x, y = self:GetPoint()
    sepgp_window.point = { point, relative, x, y }
  end)
  local p = sepgp_window.point
  if p then win:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else win:SetPoint("CENTER") end
  Skin(win)
  tinsert(UISpecialFrames, "shootyepgpFrame")
  local title = Text(win, 13)
  title:SetPoint("TOPLEFT", 10, -9)
  title:SetText("|cff9664c8shootyepgp|r  " .. Color(GREY, "read-only on Forever"))
  local close = Button(win, "x", 20, function() win:Hide() end)
  close:SetPoint("TOPRIGHT", -6, -5)

  win.tabs = {}
  for _, name in ipairs(ORDER) do
    local b = Button(win, name, 64, function() tab, offset = name, 0 Draw() end)
    b.actions = {}
    local x = 10
    for i, spec in ipairs(TABS[name].buttons or {}) do
      local action = Button(win, "", spec[2], function() spec[3]() Draw() end, spec[4])
      action:SetPoint("BOTTOMLEFT", x, 8)
      x = x + spec[2] + 5
      b.actions[i] = action
    end
    win.tabs[name] = b
  end

  local function Row(y)
    local row = CreateFrame("Button", nil, win)
    row:SetSize(WIDTH - 20, ROW_H)
    row:SetPoint("TOPLEFT", 10, y)
    row.cells = {}
    for i = 1, 5 do row.cells[i] = Text(row) end
    return row
  end
  win.header = Row(-56)
  win.rows = {}
  for i = 1, ROWS do
    local row = Row(-58 - i * ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
    row:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.06)
    row:SetScript("OnClick", function(self, button)
      if self.data and self.data.click then self.data.click(button) Draw() end
    end)
    Tip(row, function(self) return self.data and self.data.tip end)
    win.rows[i] = row
  end
  win:EnableMouseWheel(true)
  win:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta * 3 Draw() end)
  win.empty = Text(win)
  win.empty:SetPoint("CENTER")
  win.empty:SetWidth(WIDTH - 40)
  win.empty:SetWordWrap(true)
  win.empty:SetTextColor(0.6, 0.6, 0.6)
  win.count = Text(win, 11)
  win.count:SetPoint("BOTTOMRIGHT", -10, 12)
  win.count:SetTextColor(0.55, 0.55, 0.55)
  win:SetScript("OnShow", function() ns.RequestRoster() ns.UpdateRoster() Draw() end)
end

function ns.Open(name)
  if not win then Create() end
  if name ~= tab then tab, offset = name, 0 end
  if win:IsShown() then Draw() else win:Show() end
end
function ns.Toggle(name)
  name = name or "Standings"
  if win and win:IsShown() and tab == name then win:Hide() else ns.Open(name) end
end

function ns.CreateMinimapButton()
  local b = CreateFrame("Button", "shootyepgpMinimapButton", Minimap)
  b:SetSize(24, 24)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(Minimap:GetFrameLevel() + 8)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexture("Interface\\PetitionFrame\\GuildCharter-Icon")
  b.icon = icon
  b:SetPoint("CENTER", Minimap, "LEFT", 0, 0) -- the old default place; OldLayout moves it into its drawer
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(_, button)
    local ctrl, alt, shift, officer = IsControlKeyDown(), IsAltKeyDown(), IsShiftKeyDown(), ns.CanEdit()
    if button == "RightButton" then ns.Toggle("Options")
    elseif officer and ctrl and shift then ns.Toggle("Logs")
    elseif officer and ctrl and alt then ns.Toggle("Alts")
    elseif officer and ctrl then ns.Toggle("Reserves")
    elseif officer and shift then ns.Toggle("Loot")
    elseif officer and alt then ns.Toggle("Bids")
    else ns.Toggle("Standings") end
  end)
  Tip(b, function() return "|cff9664c8shootyepgp|r\nClick: standings\nRight-click: options" end, true)
end

SLASH_SHOOTYEPGP1, SLASH_SHOOTYEPGP2, SLASH_SHOOTYEPGP3 = "/shooty", "/sepgp", "/shootyepgp"
SlashCmdList.SHOOTYEPGP = function() ns.Toggle() end
