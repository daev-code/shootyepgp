-- shootyepgp 3.60 for the Forever client: reads officer notes, listens to the 1.12 addon and shows the result.
-- It never writes guild notes: C_GuildInfo.SetNote is marked restricted for addons on this client, and an
-- award or decay that stops halfway would leave the guild with wrong points. Awards are made on 1.12.
local ADDON, ns = ...
local L, P, Secret, Short = ns.L, ns.Points, ns.Secret, ns.Short

local VERSION, MAJOR = "3.60", 3 -- the 1.12 version this one follows
local OURS = "3.60-forever.1" -- told to other players. The 1.12 version doesn't see it as newer, so it asks nobody to update; test that when changing it
local PREFIX = "SEPGP_PREFIX"
local MIN_LEVEL, MAX_LOG, AFK_SECONDS = 55, 500, 60
local PROGRESS = { "T1", "T2", "T2.5", "T3", "T3.5" }
local LOOT = { time = 1, player = 2, player_c = 3, item = 4, bind = 5, price = 6, off_price = 7, action = 8 }
local ACTIONS = { "Unassigned", "Mainspec GP", "Offspec GP", "Bank-D/E" }
ns.VERSION, ns.LOOT, ns.ACTIONS, ns.PROGRESS = VERSION, LOOT, ACTIONS, PROGRESS

local me
ns.roster, ns.byName = {}, {}
ns.bids, ns.bidItem = {}, nil
ns.reserves = {}

local function Mute(text) return (string.gsub(text, "|cffff0000", "|cffb86060")) end -- no bright red
function ns.Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff9664c8shootyepgp:|r " .. Mute(tostring(msg))) end
local Print = ns.Print
local function Refresh() if ns.RefreshWindow then ns.RefreshWindow() end end

local function Log(line)
  while #sepgp_log >= MAX_LOG do table.remove(sepgp_log, 1) end
  table.insert(sepgp_log, { date("%b/%d %H:%M:%S"), line })
end

function ns.Say(msg, channel, target)
  if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
    Print("Chat is locked for addons right now (boss fight). Nothing was sent.")
    return false
  end
  C_ChatInfo.SendChatMessage(msg, channel, nil, target and tostring(target))
  return true
end

function ns.Widest(msg)
  local channel = "SAY"
  if IsInRaid() then
    channel = (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) and "RAID_WARNING" or "RAID"
  elseif IsInGroup() then
    channel = "PARTY"
  end
  return ns.Say(msg, channel)
end

---------------------------------------------------------------- guild roster (read only)
local function AddMember(list, name, rank, level, class, token, note, online)
  if Secret(name, rank, level, class, token, note, online) then return false end
  name = Short(name)
  if name then
    local ep, gp, exists = P.parse(note)
    list[#list + 1] = { name = name, rank = rank or "", level = tonumber(level) or 0, class = class or "", token = token,
      note = note or "", online = online, ep = ep, gp = gp, exists = exists }
  end
  return true
end

local function ReadRoster()
  local list = {}
  if GetNumGuildMembers and GetGuildRosterInfo then
    for i = 1, GetNumGuildMembers() or 0 do
      local name, rank, _, level, class, _, _, note, online, _, token = GetGuildRosterInfo(i)
      if name and not AddMember(list, name, rank, level, class, token, note, online) then return nil end
    end
  end
  if #list == 0 and C_Club and C_Club.GetGuildClubId then -- the way Blizzard's own guild window reads it
    local club = C_Club.GetGuildClubId()
    local members = club and C_Club.GetClubMembers(club)
    if Secret(members) then return nil end
    for _, id in ipairs(members or {}) do
      if Secret(id) then return nil end
      local m = C_Club.GetMemberInfo(club, id)
      if Secret(m) then return nil end
      if m and (Secret(m.name, m.classID) or m.name) then
        if Secret(m.name, m.classID) then return nil end
        local class, token
        if m.classID then class, token = GetClassInfo(m.classID) end
        if not AddMember(list, m.name, m.guildRank, m.level, class, token, m.officerNote, not Secret(m.presence) and m.presence == Enum.ClubMemberPresence.Online) then return nil end
      end
    end
  end
  return list
end

function ns.UpdateRoster()
  if not IsInGuild() then ns.roster, ns.byName = {}, {} return end
  local list = ReadRoster()
  if not list or #list == 0 then return end -- hidden or still loading: keep what we had
  local by = {}
  for _, m in ipairs(list) do by[string.lower(m.name)] = m end
  ns.roster, ns.byName = list, by
end

local lastRequest
function ns.RequestRoster()
  if not IsInGuild() then return end
  local now = GetTime()
  if lastRequest and now - lastRequest < 2 then return end
  lastRequest = now
  C_GuildInfo.GuildRoster()
end

function ns.Find(name)
  return type(name) == "string" and ns.byName[string.lower(name)] or nil
end
local Find = ns.Find

function ns.Verify(name, silent) -- guild member of raiding level
  local m = Find(name)
  if m and m.level >= MIN_LEVEL then return m end
  if name and name ~= "" and not silent then Print(string.format(L["%s not found in the guild or not max level!"], name)) end
end

function ns.MainOf(m) -- the main's record when m's note names one
  local main = m and P.altName(m.note)
  return main and Find(main)
end

local warnedRank = {}
function ns.RankOf(m, spec, ep)
  local rank = P.rank(m.note) or m.rank
  local index = P.rankIndex(sepgp.rank_prio, rank, spec, ep or m.ep)
  if not index and not warnedRank[rank] then
    warnedRank[rank] = true
    Print("Unknown rank prio for " .. rank .. ", consider editing ranks.lua")
  end
  return rank, index or 1000
end

local ARMOR = { PALADIN = 4, WARRIOR = 4, HUNTER = 3, SHAMAN = 3, DRUID = 2, ROGUE = 2, MAGE = 1, PRIEST = 1, WARLOCK = 1 }
local ARMOR_TEXT = { L["CLOTH"], L["LEATHER"], L["MAIL"], L["PLATE"] }
local ROLES = { PALADIN = { 2, 4, 1, 3 }, PRIEST = { 2, 3 }, DRUID = { 2, 1, 4, 3 }, SHAMAN = { 2, 4, 3 }, MAGE = { 3 }, WARLOCK = { 3 },
  ROGUE = { 4 }, HUNTER = { 4 }, WARRIOR = { 1, 4 } }
local ROLE_TEXT = { L["TANK"], L["HEALER"], L["CASTER"], L["PHYS DPS"] }

local function RaidNames()
  local names = {}
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do
      local name = Short((UnitName("raid" .. i)))
      if name then names[name] = true end
    end
  end
  return names
end
function ns.InRaid(name) return name and RaidNames()[name] or false end

function ns.Standings()
  local list, raid = {}, RaidNames()
  local raidOnly = sepgp_raidonly and next(raid)
  for _, m in ipairs(ns.roster) do
    if m.ep > 100 and (not raidOnly or raid[m.name]) then
      local rank, index = ns.RankOf(m, "MS")
      local groups = { 0 }
      if sepgp_groupbyclass then groups = { m.class }
      elseif sepgp_groupbyarmor then groups = { ARMOR[m.token] or 0 }
      elseif sepgp_groupbyrole then groups = ROLES[m.token] or groups end
      for _, group in ipairs(groups) do
        list[#list + 1] = { member = m, name = m.name, token = m.token, rank = rank, rankIndex = index, ep = m.ep, gp = m.gp, pr = m.ep / m.gp, group = group }
      end
    end
  end
  table.sort(list, function(a, b)
    if a.group ~= b.group then return a.group > b.group end
    return P.before(a, b, sepgp_minep)
  end)
  return list
end
function ns.GroupText(group)
  if sepgp_groupbyarmor then return ARMOR_TEXT[group] end
  if sepgp_groupbyrole then return ROLE_TEXT[group] end
end

function ns.Alts() -- { {main record, {alt records}} }
  local by, list = {}, {}
  for _, m in ipairs(ns.roster) do
    local main = ns.MainOf(m)
    if main then
      if not by[main.name] then by[main.name] = { main = main, alts = {} } list[#list + 1] = by[main.name] end
      table.insert(by[main.name].alts, m)
    end
  end
  table.sort(list, function(a, b) return a.main.name < b.main.name end)
  return list
end

function ns.Export()
  local list = {}
  for _, m in ipairs(ns.roster) do if m.ep > 0 then list[#list + 1] = m end end
  table.sort(list, function(a, b) return a.ep / a.gp > b.ep / b.gp end)
  local lines = { "Name;EP;GP;PR" }
  for _, m in ipairs(list) do lines[#lines + 1] = string.format("%s;%d;%d;%.4f", m.name, m.ep, m.gp, m.ep / m.gp) end
  return table.concat(lines, "\n") .. "\n"
end

local function MyPoints(forMain)
  C_GuildInfo.GuildRoster()
  C_Timer.After(3, function()
    ns.UpdateRoster()
    Refresh()
    local m = Find(forMain and sepgp_main or me)
    if not (m and ns.CanView()) then Print("Your points can't be read: officer notes are not visible to you here.") return end
    Print(string.format(L["You now have: %d EP %d GP |cffffff00%.03f|r|cffff7f00PR|r."], m.ep, m.gp, m.ep / m.gp))
    local change = P.capcalc(m.ep, m.gp, sepgp_decay)
    if change < 0 then Print(string.format(L["Close to EPGP Cap. Next Decay will change your |cffff7f00PR|r by |cffff0000%.4g|r."], change)) end
  end)
end

---------------------------------------------------------------- messages from the 1.12 addon
local function OnSettings(what, m)
  local s = P.settings(what)
  if not s then return end
  local changes = {}
  local function take(global, value, text)
    if _G[global] ~= value then _G[global] = value changes[#changes + 1] = text end
  end
  take("sepgp_progress", s.progress, "raid progress " .. s.progress)
  take("sepgp_discount", s.discount, string.format("offspec price %g%%", s.discount * 100))
  take("sepgp_minep", s.minep, "minimum EP " .. s.minep)
  take("sepgp_decay", s.decay, string.format("decay %g%%", (1 - s.decay) * 100))
  take("sepgp_altspool", s.altspool, "alts " .. (s.altspool and "on" or "off"))
  take("sepgp_altpercent", s.altpercent, string.format("alts EP %g%%", s.altpercent * 100))
  if #changes > 0 then
    Print("New " .. table.concat(changes, ", ") .. string.format(L[" settings accepted from %s"], m.name .. "(" .. m.rank .. ")"))
    Refresh()
  end
end

local function NewerThanOurs(other)
  local function parts(v)
    local a, b, c = string.match(v, "(%d+)[^%d]?(%d*)[^%d]?(%d*)")
    return { tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0 }
  end
  local x, y = parts(other), parts(VERSION)
  for i = 1, 3 do if x[i] ~= y[i] then return x[i] > y[i] end end
  return false
end

local toldVersion
local function OnAddonMessage(prefix, text, _, sender)
  if Secret(prefix, text, sender) or prefix ~= PREFIX then return end
  sender = Short(sender)
  if not sender or sender == me then return end
  local m = ns.Verify(sender, true)
  if not m then return end -- only guild members
  local who, what, amount = P.message(text)
  if not who then return end
  if who == "SETTINGS" then return OnSettings(what, m) end
  if who == "VERSION" then
    if NewerThanOurs(what) and not toldVersion then
      toldVersion = true
      Print(string.format("%s uses shootyepgp %s, this port follows %s.", sender, what, VERSION))
    end
    return
  end
  local forMain = sepgp_main and who == sepgp_main
  local msg
  if who == me or forMain then
    if what == "EP" then
      msg = string.format(amount < 0 and L["You have received a %d EP penalty."] or L["You have been awarded %d EP."], amount)
    elseif what == "GP" then
      msg = string.format(L["You have gained %d GP."], amount)
    end
  elseif who == "ALL" and what == "DECAY" then msg = string.format(L["%s%% decay to EP and GP."], amount)
  elseif who == "RAID" and what == "AWARD" then msg = string.format(L["%d EP awarded to Raid."], amount)
  elseif who == "RESERVES" and what == "AWARD" then msg = string.format(L["%d EP awarded to Reserves."], amount)
  end
  if msg then
    Print(msg)
    Log(sender .. ": " .. msg)
    MyPoints(forMain)
  end
end

---------------------------------------------------------------- bids
local CALLS = { -- text of the master looter's call, main spec, off spec
  { "Whisper %s a + (Main Spec) or - (Off Spec) for %s", true, true },
  { "Whisper %s a + for %s (mainspec)", true, false },
  { "Whisper %s a - for %s (offspec)", false, true },
  { "Whisper %s a + or - for %s (mainspec or offspec)", true, true },
}
for _, call in ipairs(CALLS) do
  local p = string.gsub(L[call[1]], "([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
  call.pattern = "^" .. string.gsub(p, "%%s", ".-") .. "$"
end

function ns.MasterLooter()
  local method, party, raid = ns.LootMethod()
  if not method then return nil end
  local unit
  if raid and IsInRaid() then unit = "raid" .. raid
  elseif party == 0 then unit = "player"
  elseif party then unit = "party" .. party end
  return unit and Short((UnitName(unit)))
end
function ns.IsMaster() local ml = ns.MasterLooter() return ml ~= nil and ml == me end

local bidTimer
function ns.ClearBids()
  ns.bids, ns.bidItem = {}, nil
  if bidTimer then bidTimer:Cancel() bidTimer = nil end
  ns.StopCountdown()
  Refresh()
end

local function OnRaidChat(text, sender)
  if Secret(text, sender) or not string.find(text, "|Hitem:", 1, true) then return end
  local ml, short = ns.MasterLooter(), Short(sender)
  if not ml or short ~= ml then return end
  local link, count = ns.FindLinks(text)
  if count ~= 1 or ns.LinkQuality(link) < 3 then return end
  local ms, os
  for _, call in ipairs(CALLS) do
    if string.find(text, call.pattern) then ms, os = call[2], call[3] break end
  end
  if ms == nil then return end
  if short == me then
    ns.ClearBids()
    ns.bidItem = { link = link, id = ns.LinkID(link), name = ns.LinkName(link) }
    bidTimer = C_Timer.NewTimer(300, ns.ClearBids)
    Print("Capturing Bids for 5min.")
    ns.Open("Bids")
  end
  local parts = {}
  if ms then parts[#parts + 1] = "|cffc05050|Haddon:" .. ADDON .. ":1:" .. sender .. "|h[Mainspec/NEED]|h|r" end
  if os then parts[#parts + 1] = "|cff4f9a4f|Haddon:" .. ADDON .. ":2:" .. sender .. "|h[Offspec/GREED]|h|r" end
  Print("Click " .. table.concat(parts, " or ") .. " for " .. link)
end

local function OnLinkClick(_, link)
  local addon, spec, target = string.match(link, "^addon:([^:]+):(%d):(.+)$")
  if addon ~= ADDON then return end
  if ns.InRaid(Short(target)) then ns.Say(spec == "1" and "+" or "-", "WHISPER", target) end
end

local function OnWhisper(text, sender)
  if not ns.bidItem or Secret(text, sender) then return end
  if not (ns.IsMaster() or UnitIsGroupLeader("player")) then return end
  local m = Find(Short(sender))
  if not (m and ns.InRaid(m.name)) then return end
  text = string.lower(text)
  local ms = string.find(text, "+", 1, true) or string.find(text, "ms", 1, true) or string.find(text, "need", 1, true)
  local os = string.find(text, "-", 1, true) or string.find(text, "os", 1, true) or string.find(text, "greed", 1, true)
  if not (ms or os) then return end
  for _, bid in ipairs(ns.bids) do if bid.name == m.name then return end end
  local spec = ms and "MS" or "OS"
  local rank, index = ns.RankOf(m, spec)
  local main = sepgp_altspool and ns.MainOf(m)
  local ep, gp = (main or m).ep, (main or m).gp
  table.insert(ns.bids, { name = m.name, token = m.token, rank = rank, spec = spec, rankIndex = index, ep = ep, pr = ep / gp, main = main and main.name })
  table.sort(ns.bids, function(a, b) return P.before(a, b, sepgp_minep) end)
  ns.Open("Bids")
end

local countTicker
function ns.StopCountdown()
  if countTicker then countTicker:Cancel() countTicker = nil end
  ns.countText = nil
end
function ns.Countdown()
  ns.StopCountdown()
  if not IsInRaid() then return end
  local n = 6
  ns.countText = "Starting"
  countTicker = C_Timer.NewTicker(1, function()
    n = n - 1
    if n > 0 then
      ns.countText = tostring(n)
      ns.Widest(ns.countText)
    else
      ns.StopCountdown()
      ns.countText = "Finished"
    end
    Refresh()
  end, 6)
  Refresh()
end

function ns.CallBids(link)
  return ns.Widest(string.format(L["Whisper %s a + (Main Spec) or - (Off Spec) for %s"], me, link))
end

local function LootSlotOf(id)
  for slot = 1, GetNumLootItems() do
    local link = GetLootSlotLink(slot)
    if link and ns.LinkID(link) == id then return slot, link end
  end
end
local function CandidateIndex(slot, name)
  for i = 1, 40 do
    if Short((GetMasterLootCandidate(slot, i))) == name then return i end
  end
end

function ns.GiveBidItem(bid)
  local slot = ns.bidItem and LootSlotOf(ns.bidItem.id)
  local index = slot and CandidateIndex(slot, bid.name)
  if index then GiveMasterLoot(slot, index) else Print("Open the corpse with the item first; " .. bid.name .. " must be able to loot it.") end
end

-- Alt+click on an item in the loot window or your bags, as master looter in a raid
local function OnItemClick(link)
  if Secret(link) or type(link) ~= "string" or not IsAltKeyDown() or not IsInRaid() or not ns.LinkID(link) then return end
  if not ns.IsMaster() then return end
  local inLoot = LootSlotOf(ns.LinkID(link))
  if inLoot and ns.LinkQuality(link) >= 3 or not inLoot and ns.Binding(link) == "boe" then ns.CallBids(link) end
end

---------------------------------------------------------------- loot record
local lastLoot = {}
function ns.RecordLoot(player, link, source)
  player = Short(player)
  local id = ns.LinkID(link)
  local price = id and sepgp_prices:GetPrice(id, sepgp_progress)
  if not (player and price and price > 0) then return end
  local key, now = player .. id, GetTime()
  if lastLoot.key == key and now - lastLoot.time < 3 and lastLoot.source ~= source then return end
  local token
  if player == me then token = select(2, UnitClass("player"))
  else
    local m = ns.Verify(player, true)
    if not m then return end
    token = m.token
  end
  lastLoot = { key = key, time = now, source = source }
  local bind = ns.Binding(link)
  table.insert(sepgp_looted, { date("%b/%d %H:%M:%S"), player, ns.Color(ns.ClassColor(token), player), link,
    bind == "bop" and "BoP" or bind == "boe" and "BoE" or bind and "NoBind" or "?", price, P.offspec(price, sepgp_discount), ACTIONS[1] })
  Print(string.format("%s got %s (%d GP). Choose the GP type in the Loot tab.", player, link, price))
  Refresh()
end

local lootOther, lootSelf, lootOtherMany, lootSelfMany
local function OnLootChat(text)
  if Secret(text) or not (IsInRaid() and ns.IsMaster() and ns.CanEdit()) then return end
  if string.find(text, lootOtherMany) or string.find(text, lootSelfMany) then return end
  local link = string.match(text, lootSelf)
  if link then return ns.RecordLoot(me, link, "chat") end
  local player
  player, link = string.match(text, lootOther)
  if link then ns.RecordLoot(player, link, "chat") end
end

local function OnGiveLoot(slot, index)
  if not ns.CanEdit() then return end
  local link = GetLootSlotLink(slot)
  local _, _, quantity, _, quality = GetLootSlotInfo(slot)
  local player = GetMasterLootCandidate(slot, index)
  if link and player and quantity == 1 and quality and quality >= 3 then ns.RecordLoot(player, link, "masterloot") end
end

local function OnTrade(mine, theirs) -- a BoE that was still unassigned changes hands
  if mine ~= 1 or theirs ~= 1 or not (IsInRaid() and ns.IsMaster() and ns.CanEdit()) then return end
  local link
  for i = 1, MAX_TRADABLE_ITEMS do link = link or GetTradePlayerItemLink(i) end
  local target = Short((UnitName("NPC"))) or Short((UnitName("target")))
  local m = target and target ~= me and ns.Verify(target, true)
  if not (link and m and ns.Binding(link) == "boe") then return end
  for _, data in ipairs(sepgp_looted) do
    if ns.LinkID(data[LOOT.item]) == ns.LinkID(link) and data[LOOT.action] == ACTIONS[1] then
      data[LOOT.time], data[LOOT.player], data[LOOT.player_c] = date("%b/%d %H:%M:%S"), m.name, ns.Color(ns.ClassColor(m.token), m.name)
      Print(string.format("%s now has %s. Choose the GP type in the Loot tab.", m.name, link))
      return Refresh()
    end
  end
end

local toldBoss = {}
local function BossHint() -- the old "award raid?" question, as a hint only
  local inside, kind = IsInInstance()
  if not (inside and kind == "raid" and ns.CanEdit()) then return end
  local target, names = UnitName("target"), {}
  if Secret(target) then target = nil end
  for i = 1, GetNumLootItems() do
    local _, name = GetLootSlotInfo(i)
    if name then names[name] = true end
  end
  for _, boss in ipairs(sepgp.boss_list[GetRealZoneText()] or {}) do
    local hit = boss[1] == target
    for _, item in ipairs(boss[3] or {}) do hit = hit or names[item] end
    if hit and boss[2] > 0 and not toldBoss[boss[1]] then
      toldBoss[boss[1]] = true
      return Print(string.format("%s is worth %d EP for the raid. Award it on the 1.12 client.", boss[1], boss[2]))
    end
  end
end

local announced = {}
local function Announce()
  if sepgp_announce_off then return end
  local guid = UnitGUID("target")
  if guid and not Secret(guid) then
    if announced[guid] then return end
    announced[guid] = true
  end
  local min, filter = math.max(2, tonumber(sepgp_announce_quality) or 2), sepgp_announce_bind or "both"
  local counts, order, total = {}, {}, 0
  for slot = 1, GetNumLootItems() do
    local link = GetLootSlotLink(slot)
    local _, _, quantity, _, quality = GetLootSlotInfo(slot)
    if link and ns.LinkID(link) and quality and quality >= min then
      local bop = filter ~= "both" and ns.Binding(link) == "bop"
      if filter == "both" or (filter == "bop") == bop then
        if not counts[link] then counts[link] = 0 order[#order + 1] = link end
        counts[link] = counts[link] + (quantity or 1)
        total = total + (quantity or 1)
      end
    end
  end
  if #order == 0 then return end
  local channel = IsInRaid() and "RAID" or "PARTY"
  local target = UnitExists("target") and not UnitIsFriend("player", "target") and UnitName("target")
  local head
  if target and not Secret(target) then
    head = string.format(total == 1 and L["%s dropped %d item:"] or L["%s dropped %d items:"], target, total)
  else
    head = string.format(total == 1 and L["%d item dropped:"] or L["%d items dropped:"], total)
  end
  if not ns.Say(head, channel) then return end
  local shown = #order > 6 and 5 or #order
  local rest = total
  for i = 1, shown do
    local link = order[i]
    rest = rest - counts[link]
    ns.Say(counts[link] > 1 and string.format("%d. %dx%s", i, counts[link], link) or string.format("%d. %s", i, link), channel)
  end
  if shown < #order then ns.Say(string.format(rest == 1 and L["and %d more item..."] or L["and %d more items..."], rest), channel) end
end

local function AutoLoot()
  if not sepgp_autoloot then return end
  local max = tonumber(sepgp_autoloot_quality) or 2
  local target = sepgp_autoloot_target
  if not target or target == "" then target = me end
  for slot = GetNumLootItems(), 1, -1 do
    local link = GetLootSlotLink(slot)
    local _, _, _, _, quality = GetLootSlotInfo(slot)
    local bind = link and ns.LinkID(link) and ns.Binding(link)
    if bind and bind ~= "bop" and quality and quality <= max then -- an item the client doesn't know yet is left alone
      local index = CandidateIndex(slot, target)
      if not index then
        return Print(string.format(L["Auto-loot: could not find %s among the master loot candidates for this corpse."], target))
      end
      GiveMasterLoot(slot, index)
    end
  end
end

---------------------------------------------------------------- reserves (standby list)
local afkEnds, afkTicker
function ns.ChannelID()
  local id = sepgp_reservechannel and GetChannelName(sepgp_reservechannel)
  return id and id ~= 0 and id or nil
end
function ns.ToggleChannel()
  if ns.ChannelID() then LeaveChannelByName(sepgp_reservechannel) else JoinChannelByName(sepgp_reservechannel) end
  C_Timer.After(1, Refresh)
end
function ns.AfkLeft() return afkEnds and math.max(0, math.ceil(afkEnds - GetTime())) end

function ns.AfkCheck()
  if afkEnds then return end
  local id = ns.ChannelID()
  if not id then return Print("Join the reserves channel first.") end
  if not ns.Say(string.format(L["{shootyepgp}Type \"+\" if on main, or \"+<YourMainName>\" (without quotes) if on alt within %dsec."], AFK_SECONDS), "CHANNEL", id) then return end
  ns.reserves = {}
  afkEnds = GetTime() + AFK_SECONDS
  afkTicker = C_Timer.NewTicker(1, function()
    if GetTime() >= afkEnds then afkEnds = nil afkTicker:Cancel() end
    Refresh()
  end)
  Refresh()
end

function ns.AnswerReserves()
  local id = ns.ChannelID()
  if id and sepgp_main then ns.Say(sepgp_main == me and "+" or "+" .. sepgp_main, "CHANNEL", id) end
end

local function OnChannel(text, sender, _, _, _, _, _, _, channel)
  if Secret(channel) or channel ~= sepgp_reservechannel or Secret(text, sender) then return end
  sender = Short(sender)
  local name = string.match(text, "^%+(%a*)$")
  if name and afkEnds then
    local member = ns.Verify(name ~= "" and name or sender)
    if not member or ns.InRaid(member.name) then return end
    local alt = member.name ~= sender and sender or nil
    for _, r in ipairs(ns.reserves) do
      if r.sender == sender or r.name == member.name then
        return Print(string.format(L["|cffff0000%s|r has already been added to Reserves. Discarding!"], sender))
      end
    end
    table.insert(ns.reserves, { name = member.name, token = member.token, rank = member.rank, alt = alt, sender = sender })
    Refresh()
  elseif not afkEnds and string.find(text, L["^{shootyepgp}Type"]) and not ns.InRaid(sender) then
    ns.Confirm("Reserves AFK check. Are you available?", ns.AnswerReserves, AFK_SECONDS - 1)
  end
end

---------------------------------------------------------------- item tooltips
local function OnItemTooltip(tooltip, data)
  if not data or Secret(data) or Secret(data.id) or not data.id then return end
  if tooltip == ShoppingTooltip1 or tooltip == ShoppingTooltip2 or not tooltip.AddDoubleLine then return end
  local price = sepgp_prices:GetPrice(data.id, sepgp_progress)
  if not price then return end
  local off = P.offspec(price, sepgp_discount)
  tooltip:AddLine(" ")
  tooltip:AddDoubleLine("|cff9664c8shootyepgp|r", string.format(L["gp:|cff32cd32%d|r gp_os:|cff20b2aa%d|r"], price, off))
  local m = Find(me)
  if m and ns.CanView() then
    local pr, ms, os = m.ep / m.gp, m.ep / (m.gp + price), m.ep / (m.gp + off)
    tooltip:AddDoubleLine(" ", Mute(string.format(L["pr:|cffff0000%.02f|r(%.02f) pr_os:|cffff0000%.02f|r(%.02f)"], ms - pr, ms, os - pr, os)))
  end
  if IsInRaid() and ns.IsMaster() then tooltip:AddDoubleLine("|cffd0c060Alt+Click|r", "Ask the raid for bids") end
end

---------------------------------------------------------------- start
local function Defaults()
  local function default(name, value) if _G[name] == nil then _G[name] = value end end
  default("sepgp_saychannel", "GUILD") default("sepgp_decay", 0.9) default("sepgp_minep", 0) default("sepgp_progress", "T1")
  default("sepgp_discount", 0.25) default("sepgp_altspool", false) default("sepgp_altpercent", 1)
  default("sepgp_log", {}) default("sepgp_looted", {}) default("sepgp_window", {})
end

local wasInRaid
local handlers = {
  GUILD_ROSTER_UPDATE = function() ns.UpdateRoster() Refresh() end,
  GROUP_ROSTER_UPDATE = function()
    local now = IsInRaid()
    if wasInRaid and not now and #sepgp_looted > 0 then
      Print(string.format("%d loot drops are stored. Clear them in the Loot tab before the next raid.", #sepgp_looted))
    end
    wasInRaid = now
    Refresh()
  end,
  CHAT_MSG_ADDON = OnAddonMessage,
  CHAT_MSG_RAID = OnRaidChat, CHAT_MSG_RAID_LEADER = OnRaidChat, CHAT_MSG_RAID_WARNING = OnRaidChat,
  CHAT_MSG_WHISPER = OnWhisper, CHAT_MSG_LOOT = OnLootChat, CHAT_MSG_CHANNEL = OnChannel,
  TRADE_ACCEPT_UPDATE = OnTrade,
  LOOT_OPENED = function()
    if ns.IsMaster() then BossHint() Announce() AutoLoot() end
  end,
}

local function LateStart() -- guild name and channels are known a few seconds after login
  if not IsInGuild() then return end
  local guild = GetGuildInfo("player")
  if guild and guild ~= "" then sepgp_reservechannel = string.gsub(guild, " ", "") .. "Reserves" end
  sepgp_reservechannel = sepgp_reservechannel or "Reserves"
  ns.UpdateRoster()
  -- The guild leader's 1.12 addon answers this with the guild's current settings.
  C_ChatInfo.SendAddonMessage(PREFIX, string.format("VERSION;%s;%d", OURS, MAJOR), "GUILD")
  if not sepgp_main or sepgp_main == "" then Print("Set your main character in the Options tab to take part in reserve checks.") end
  Refresh()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, ...)
  if event == "ADDON_LOADED" then
    if ... == ADDON then self:UnregisterEvent("ADDON_LOADED") Defaults() end
  elseif event == "PLAYER_LOGIN" then
    me = UnitName("player")
    ns.me = me
    lootOther, lootSelf = ns.FormatPattern(LOOT_ITEM), ns.FormatPattern(LOOT_ITEM_SELF)
    lootOtherMany, lootSelfMany = ns.FormatPattern(LOOT_ITEM_MULTIPLE), ns.FormatPattern(LOOT_ITEM_SELF_MULTIPLE)
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    for name in pairs(handlers) do self:RegisterEvent(name) end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemTooltip)
    EventRegistry:RegisterCallback("SetItemRef", OnLinkClick, ns)
    if GiveMasterLoot then hooksecurefunc("GiveMasterLoot", OnGiveLoot) end
    if HandleModifiedItemClick then hooksecurefunc("HandleModifiedItemClick", OnItemClick) end
    wasInRaid = IsInRaid()
    ns.CreateMinimapButton()
    ns.RequestRoster()
    C_Timer.After(5, LateStart)
  else
    handlers[event](...)
  end
end)
