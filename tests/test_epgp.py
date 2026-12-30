"""Runs the real 1.12 shootyepgp 3.60 and the Forever port side by side (simulated game, Lua 5.1)."""
import sys, pathlib, hashlib, random, re, subprocess
import lupa.lua51 as lupa
ROOT = pathlib.Path(__file__).resolve().parents[1]; new_dir = ROOT
def old_file(path):
    """A file of the untouched 1.12 addon, from the commit this version started from."""
    r = subprocess.run(["git", "-C", str(ROOT), "show", "c7f6fc75c14ddd64d1d84a3b4ca803a2b70c0ba9:" + path], capture_output=True)
    if r.returncode: raise SystemExit("This test needs the full history: git fetch --unshallow")
    return r.stdout
read = lambda p: (p if isinstance(p, bytes) else p.read_bytes()).removeprefix(b"\xef\xbb\xbf").decode("latin-1")  # bytes in, bytes out: notes may be cut inside a letter
passed = 0
def check(name, got, want):
    global passed
    if got != want: print("FAIL", name, "\n  got ", repr(got), "\n  want", repr(want)); sys.exit(1)
    passed += 1

# ------------------------------------------------------------------ old addon: its own files, 1.12 API mocked
O = lupa.LuaRuntime(unpack_returned_tuples=True, encoding="latin-1")
O.execute(r'''
string.gfind = string.gmatch; table.getn = function(t) return #t end
getglobal = function(k) return _G[k] end; TEXT = function(s) return s end
local quiet; quiet = setmetatable({}, { __index = function() return function() return quiet end end, __call = function() return quiet end })
local L = setmetatable({}, { __index = function(_, k) return k end })
local C = setmetatable({}, { __index = function() return function(_, a, b) return b or a end end })
AceLibrary = setmetatable({}, { __call = function(_, name)
  if name == "AceAddon-2.0" then return { new = function() return { SetModuleMixins=function() end, NewModule=function() return setmetatable({}, {__index=function() return function() end end}) end } end } end
  if name == "AceLocale-2.2" then return { new = function() return L end } end
  if name == "Crayon-2.0" or name == "Babble-Class-2.2" then return C end
  return quiet end })
ITEM_QUALITY_COLORS = {}; for i=-1,6 do ITEM_QUALITY_COLORS[i] = { hex = "|cff00000"..(i+1) } end
YES,NO,ACCEPT,CANCEL,OKAY,YOU = "Yes","No","Accept","Cancel","Okay","You"
ITEM_SPELL_TRIGGER_ONUSE,ITEM_BIND_ON_PICKUP,ITEM_BIND_QUEST,ITEM_BIND_ON_EQUIP,ITEM_BIND_ON_USE = "a","b","c","d","e"
StaticPopupDialogs, UISpecialFrames = {}, {}
CreateFrame = function() return quiet end
UnitName = function() return "Officer" end; CanEditOfficerNote = function() return true end; IsGuildLeader = function() return false end
GetTime = function() return 1 end; date = function() return "now" end
guild, said, sent = {}, {}, {}
GetNumGuildMembers = function() return #guild end
GetGuildRosterInfo = function(i) local m = guild[i]; if m then return m.name, m.rank or "Raider", 3, m.level or 60, "Mage", "", "", m.note, 1 end end
GuildRosterSetOfficerNote = function(i, note) guild[i].note = note end
SendChatMessage = function(m, c) said[#said+1] = m end
SendAddonMessage = function(p, m, c) sent[#sent+1] = { p, m, c } end
sepgp_log, sepgp_looted, sepgp_saychannel = {}, {}, "GUILD"
sepgp_decay, sepgp_minep, sepgp_progress, sepgp_discount, sepgp_altspool, sepgp_altpercent = 0.8, 0, "T1", 0.1, false, 1
''')
for f in ("shootyepgp.lua", "ranks.lua", "prices.lua"): O.execute(read(old_file(f)))
O.execute('''sepgp.debugPrint=function() end; sepgp.defaultPrint=function(_, m) printed = m end; sepgp.refreshPRTablets=function() end
sepgp_prices.GetPrice = sepgp_prices.GetPrice
function set(note) guild = { { name="Tester", note=note } } end''')
old = O.globals()

# ------------------------------------------------------------------ port: strict mock
N = lupa.LuaRuntime(unpack_returned_tuples=True, encoding="latin-1")
N.globals().read_only_notes = True
N.execute(r'''
now, timers, printed, chat, sent, hooks, frames, roster, lockdown, secrets = 0, {}, {}, {}, {}, {}, {}, {}, false, {}
date = os.date; strtrim = function(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end; tinsert = table.insert
GetTime = function() return now end; GetLocale = function() return "enUS" end
issecretvalue = function(v) return v ~= nil and secrets[v] == true end
local function timer(d, f, every, n) local t = { at = now + d, f = f, every = every, n = n }; t.Cancel = function(s) s.dead = true end; timers[#timers+1] = t; return t end
C_Timer = { After = function(d, f) timer(d, f) end, NewTimer = function(d, f) return timer(d, f) end, NewTicker = function(d, f, n) return timer(d, f, d, n) end }
function advance(s) local stop = now + s
  while true do local best; for _, t in ipairs(timers) do if not t.dead and t.at <= stop and (not best or t.at < best.at) then best = t end end
    if not best then break end
    now = best.at; if best.every and (not best.n or best.n > 1) then best.at = now + best.every; if best.n then best.n = best.n - 1 end else best.dead = true end; best.f() end
  now = stop end
local M = {}
local function method(n, f) M[n] = f end
for n in ("SetPoint ClearAllPoints SetFrameStrata SetFrameLevel EnableMouse SetClampedToScreen SetMovable RegisterForDrag StartMoving StopMovingOrSizing SetHighlightTexture SetVertexColor SetAllPoints SetTexture SetFont SetShadowOffset SetWordWrap SetTextColor SetJustifyH SetTextInsets SetAutoFocus SetFocus HighlightText EnableMouseWheel SetVerticalScroll SetScrollChild SetMultiLine RegisterForClicks SetBackdropBorderColor SetBackdropColor"):gmatch("%S+") do method(n, function() end) end
method("SetBackdrop", function(s) assert(s.template == "BackdropTemplate", "SetBackdrop without BackdropTemplate") end)
method("GetHighlightTexture", function(s) return CreateFrame("Texture") end)
method("SetSize", function(s, w, h) s.w, s.h = w, h end) method("SetWidth", function(s, w) s.w = w end) method("GetWidth", function(s) return s.w or 0 end)
method("GetFrameLevel", function() return 1 end) method("GetVerticalScroll", function() return 0 end) method("GetVerticalScrollRange", function() return 0 end)
method("GetPoint", function() return "CENTER", nil, "CENTER", 0, 0 end) method("IsMouseOver", function() return true end)
method("SetText", function(s, t) assert(type(t) == "string" or type(t) == "number", "SetText " .. type(t)); s.t = tostring(t); if s.scripts.OnTextChanged then s.scripts.OnTextChanged(s) end end)
method("GetText", function(s) return s.t or "" end)
method("IsShown", function(s) return s.shown end)
method("Show", function(s) if not s.shown then s.shown = true; if s.scripts.OnShow then s.scripts.OnShow(s) end end end)
method("Hide", function(s) s.shown = false end) method("SetShown", function(s, v) assert(type(v) == "boolean"); s.shown = v end)
method("SetScript", function(s, n, f) s.scripts[n] = f end)
method("HookScript", function(s, n, f) local o = s.scripts[n]; s.scripts[n] = function(...) if o then o(...) end f(...) end end)
method("RegisterEvent", function(s, e) assert(KNOWN[e], "unknown event " .. tostring(e)); s.events[e] = true end) method("UnregisterEvent", function(s, e) s.events[e] = nil end)
method("CreateFontString", function() return CreateFrame("FontString") end) method("CreateTexture", function() return CreateFrame("Texture") end)
CreateFrame = function(kind, name, parent, template) local f = setmetatable({ scripts = {}, events = {}, shown = true, template = template }, { __index = M }); frames[#frames+1] = f; if name then _G[name] = f end; return f end
function fire(e, ...) for _, f in ipairs(frames) do if f.events[e] then f.scripts.OnEvent(f, e, ...) end end end
UIParent, Minimap = CreateFrame("Frame"), CreateFrame("Frame"); STANDARD_TEXT_FONT, YES, NO, OKAY = "f", "Yes", "No", "Okay"
ShoppingTooltip1, ShoppingTooltip2 = {}, {}
GameTooltip = CreateFrame("GameTooltip"); GameTooltip.SetOwner = function() end; GameTooltip.IsOwned = function() return false end; GameTooltip.SetHyperlink = function(s, l) s.t = l end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) printed[#printed+1] = m end }
UISpecialFrames, SlashCmdList = {}, {}
Enum = { LootMethod = { Masterlooter = 2 }, ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3, Quest = 4 }, TooltipDataType = { Item = 0 }, ClubMemberPresence = { Online = 1 } }
RAID_CLASS_COLORS = { PALADIN = { r = .9, g = .5, b = .7 }, MAGE = { r = .4, g = .8, b = .9 }, WARRIOR = { r = .7, g = .6, b = .4 } }
LOOT_ITEM, LOOT_ITEM_SELF, LOOT_ITEM_MULTIPLE, LOOT_ITEM_SELF_MULTIPLE = "%s receives loot: %s.", "You receive loot: %s.", "%s receives loot: %sx%d.", "You receive loot: %sx%d."
MAX_TRADABLE_ITEMS = 6
edit, view, guilded = true, true, true
IsInGuild = function() return guilded end; GetGuildInfo = function() return "Test Guild" end
C_GuildInfo = setmetatable({ CanEditOfficerNote = function() return edit end, CanViewOfficerNote = function() return view end, GuildRoster = function() asked = (asked or 0) + 1 end },
  { __index = function(_, k) error("C_GuildInfo." .. k .. " must not be used") end })
C_ChatInfo = { RegisterAddonMessagePrefix = function(p) prefix = p end, SendAddonMessage = function(p, m, c) sent[#sent+1] = p .. "|" .. m .. "|" .. c end,
  InChatMessagingLockdown = function() return lockdown end, SendChatMessage = function(m, c, _, t) assert(not lockdown); chat[#chat+1] = c .. (t and ">" .. t or "") .. ":" .. m end }
raid = {}
IsInRaid = function() return #raid > 0 end; IsInGroup = IsInRaid; GetNumGroupMembers = function() return #raid end
UnitIsGroupLeader = function() return false end; UnitIsGroupAssistant = function() return false end
UnitName = function(u) if u == "player" then return "Dorn" end if u == "target" then return target end return raid[tonumber(u:match("^raid(%d+)$"))] end
UnitClass = function() return "Paladin", "PALADIN" end; UnitExists = function(u) return target ~= nil end; UnitIsFriend = function() return false end; UnitGUID = function() return target end
IsInInstance = function() return true, "raid" end; GetRealZoneText = function() return "Molten Core" end
master = 0
C_PartyInfo = { GetLootMethod = function() if master == 0 then return 3 end return 2, nil, master end }
GetNumGuildMembers = function() return #roster end
GetGuildRosterInfo = function(i) local m = roster[i]; return m[1] .. "-Test'Realm", m[2], 3, 60, m[3], "", "", m[4], true, 0, m[3]:upper() end
C_Club = { GetGuildClubId = function() return nil end }
binds = {}
C_Item = { GetItemInfo = function(l) local b = binds[tonumber(l:match("item:(%d+)"))]; if b then return "n", l, 4, 1, 1, "", "", 1, "", 1, 1, 1, 1, b end end }
loot = {}
GetNumLootItems = function() return #loot end; GetLootSlotLink = function(i) return loot[i] and loot[i][1] end
GetLootSlotInfo = function(i) if loot[i] then return 1, loot[i][1]:match("%[(.-)%]"), 1, nil, loot[i][2] end end
GetMasterLootCandidate = function(s, i) return raid[i] end
GiveMasterLoot = function(s, i) given = { s, i }; hooks.GiveMasterLoot(s, i) end
HandleModifiedItemClick = function() end
hooksecurefunc = function(n, f) assert(_G[n]); hooks[n] = f end
IsAltKeyDown = function() return alt == true end; IsControlKeyDown = function() return ctrl == true end; IsShiftKeyDown = function() return shift == true end
TooltipDataProcessor = { AddTooltipPostCall = function(_, f) tip = f end }; EventRegistry = { RegisterCallback = function(_, e, f, o) click = function(...) f(o, ...) end end }
channelID = 0
GetChannelName = function() return channelID end; JoinChannelByName = function() channelID = 5 end; LeaveChannelByName = function() channelID = 0 end
GetTradePlayerItemLink = function() end; GetClassInfo = function() return "Mage", "MAGE" end
KNOWN = {}
local optional = { alt = 1, ctrl = 1, shift = 1, target = 1, asked = 1, given = 1, prefix = 1, tip = 1 }
setmetatable(_G, { __index = function(_, k) if optional[k] or tostring(k):find("^sepgp_") then return nil end error("undefined global " .. tostring(k), 2) end })
''')
known = N.eval("function(e) KNOWN[e] = true end")
for e in re.search(r"^\[events\]\r?\n(.*)", read(ROOT / "tests/client_names.txt"), re.M | re.S)[1].split(): known(e)
load = N.eval("function(s, n, ...) local f, e = loadstring(s, n); if not f then error(e, 0) end; return f(...) end")
ns = N.table()
files = [l.strip() for l in read(new_dir / "shootyepgp.toc").splitlines() if l.strip() and not l.startswith("#")]
N.execute(read(ROOT / "tests/saved/shootyepgp.lua"))
for f in files: load(read(new_dir / f), "@" + f, "shootyepgp", ns)
P, g = ns.Points, N.globals()
run = N.execute

# ------------------------------------------------------------------ 1. nothing can write notes
code = "\n".join(re.sub(r"--.*", "", read(new_dir / f)) for f in files)
for word in ("SetNote", "SetOfficerNote", "SetPublicNote", "SetClubMemberNote", "SetMOTD", "SetInfoText"):
    check("no " + word, word in code, False)
# ------------------------------------------------------------------ 2. data files identical to the guild's version
lines = lambda b: b.replace(b"\r\n", b"\n")
for f in ("prices.lua", "bosslist.lua"):
    check(f, hashlib.sha256(lines((new_dir / f).read_bytes())).hexdigest(), hashlib.sha256(lines(old_file(f))).hexdigest())
ids = [int(i) for i in re.findall(r"^\s*\[(\d+)\] = \{", read(old_file("prices.lua")), re.M)]
for tier in ("T1", "T2", "T2.5", "T3", "T3.5"):
    for i in ids:
        want = old.sepgp_prices.GetPrice(old.sepgp_prices, "|cffa335ee|Hitem:%d:0:0:0|h[X]|h|r" % i, tier)
        if want is None or g.sepgp_prices.GetPrice(g.sepgp_prices, i, tier) != want: check(f"price {i} {tier}", None, want)
        for d in (0, .1, .25, .35, 1):
            if P.offspec(want, d) != O.eval("math.floor")(want * d): check("offspec", 0, 1)
check("prices compared", len(ids) > 500, True)
# ------------------------------------------------------------------ 3. note formats: old <-> new
rnd = random.Random(1)
notes = ["", "{0:100}", "{250:340}", "Main tank {1200:4500}", "{120:100} old text behind", "{Mainchar}{300:200}", "[Officer Alt]{Dorn}{40:100}", "a very long officer note, 31 chr", "{12345:6789}", "{1:2} {30:400}",
         "50% off {10:100}", "%1 {10:150}", "[Alt] x {7:100} {Foo}", "{:}", "{a:b}", "{10:50}", "Bjørn {99999:9999}", "æøåæøåæøåæøå{5:100}", "{ 5:100}"]
for _ in range(3000):
    notes.append("".join(rnd.choice(["{", "}", "[", "]", ":", "%", " ", "a", "Bc", "1", "{%d:%d}" % (rnd.randint(0, 99999), rnd.randint(0, 9999)), "{Dorn}", "[Alt]"]) for _ in range(rnd.randint(0, 7)))[:31])
def oldnote(): return O.eval("guild[1].note")
S = old.sepgp
for note in (n.encode("utf-8").decode("latin-1") for n in notes):
    a, b = S.parse_epgp_v3(S, note), P.parse(note)
    check("parse " + note, (a[0], a[1], bool(a[2])), tuple(b))
    for ep, gp in ((5, None), (None, 7), (-1000, None), (None, -9000), (12, 34)):
        old.set(note)
        if ep is not None: S.givename_ep(S, "Tester", ep)
        if gp is not None: S.givename_gp(S, "Tester", gp)
        new = P.add(note, ep, None) if ep is not None else note
        if gp is not None: new = P.add(new, None, gp)
        check(f"award {note!r} {ep} {gp}", new, oldnote())
    for d in (0.8, 0.9, 0.85, 0.5):
        old.sepgp_decay = d
        old.set(note); S.decay_epgp_v3(S)
        check(f"decay {note!r} {d}", P.decay(note, d), oldnote())
        # round trip: new writes, old reads and changes, new reads
        old.set(P.decay(note, d)); S.givename_ep(S, "Tester", 40)
        check("round trip", oldnote(), P.add(P.decay(note, d), 40, None))
    old.sepgp_decay = 0.8
    ep, gp = P.parse(note)[:2]
    if gp > 0: check("cap " + note, P.capcalc(ep, gp, 0.8), S.capcalc(S, ep, gp)[0])
    check("rank " + note, P.rank(note), S.parseRank(S, "Tester", note))
    old.set("x"); O.execute("guild[2]={name='Dorn',note=''} guild[3]={name='Mainchar',note=''}")
    main = P.altName(note); omain = S.parseAlt(S, "Tester", note)
    check("alt " + note, main if main in ("Dorn", "Mainchar") else None, omain[0] if omain else None)
for rank in ("Guild Master", "Raider", "Member", "Ny i skallet", "Officer Alt", "Alt", "Nope"):
    for spec in ("MS", "OS"): check("rank order", P.rankIndex(g.sepgp.rank_prio, rank, spec, 500), S.rankPrio_index(S, rank, spec, 500))
# ------------------------------------------------------------------ 4. login: no writes, one version message the old addon accepts
run('''roster = { {"Dorn","Raider","Paladin","{500:200}"}, {"Boss","Guild Master","Mage","{900:300}"}, {"Zed","Member","Warrior","[Raider]{400:100}"}, {"Low","Alt","Mage","{Boss}{50:100}"} }
fire("ADDON_LOADED", "shootyepgp"); fire("PLAYER_LOGIN"); fire("GUILD_ROSTER_UPDATE"); advance(10)''')
check("prefix", g.prefix, S.VARS.prefix)
check("login messages", list(g.sent.values()), ["SEPGP_PREFIX|VERSION;3.60-forever.1;3|GUILD"])
S._versionString = "3.60"; O.execute("printed = nil; guild={{name='Dorn',note=''}}")
S.addonComms(S, "SEPGP_PREFIX", "VERSION;3.60-forever.1;3", "GUILD", "Dorn")
check("old addon does not nag", O.eval("printed"), None)
check("settings kept", (g.sepgp_decay, g.sepgp_discount, g.sepgp_progress, g.sepgp_main), (0.8, 0.1, "T1", "Dorn"))
check("channel", g.sepgp_reservechannel, "TestGuildReserves")
# ------------------------------------------------------------------ 5. messages made by the old addon
def last(): return list(g.printed.values())[-1]
old.sepgp_progress, old.sepgp_discount, old.sepgp_minep, old.sepgp_altspool = "T2.5", 0.35, 150, True
O.execute("sent = {}"); S.shareSettings(S, True)
fire = g.fire
fire("CHAT_MSG_ADDON", "SEPGP_PREFIX", O.eval("sent[1][2]"), "GUILD", "Boss-Test'Realm")
check("settings from old", (g.sepgp_progress, g.sepgp_discount, g.sepgp_minep, g.sepgp_altspool, g.sepgp_decay), ("T2.5", 0.35, 150, True, 0.8))
fire("CHAT_MSG_ADDON", "SEPGP_PREFIX", "SETTINGS;T1:0.1:0.9:0:false:1;1", "GUILD", "Stranger")
fire("CHAT_MSG_ADDON", "OTHER", "SETTINGS;T1:0.1:0.9:0:false:1;1", "GUILD", "Boss")
fire("CHAT_MSG_ADDON", "SEPGP_PREFIX", "SETTINGS;T1:9:0:x:false:1;1", "GUILD", "Boss")
check("bad settings ignored", (g.sepgp_progress, g.sepgp_decay), ("T2.5", 0.8))
O.execute("sent = {}"); old.set("{10:100}"); O.execute("guild[1].name='Dorn'; sepgp_altspool=false"); S.givename_gp(S, "Dorn", 41); S.givename_ep(S, "Dorn", -5); S.decay_epgp_v3(S)
msgs = [O.eval(f"sent[{i}][2]") for i in (1, 2, 3)]
for m, want in zip(msgs, ("You have gained 41 GP.", "You have received a -5 EP penalty.", "20% decay to EP and GP.")):
    fire("CHAT_MSG_ADDON", "SEPGP_PREFIX", m, "GUILD", "Boss"); check(m, last().endswith(want), True)
run("advance(5)"); check("my points", "500 EP 200 GP" in last(), True)
run('g_ = "hidden"; secrets[g_] = true; fire("CHAT_MSG_ADDON", "SEPGP_PREFIX", g_, "GUILD", "Boss"); fire("CHAT_MSG_RAID", g_, "Boss"); fire("CHAT_MSG_WHISPER", g_, g_); fire("CHAT_MSG_CHANNEL", g_, g_, "", "", "", "", 0, 5, "TestGuildReserves")')
# a hidden roster keeps the last known points
run('secrets["{900:300}"] = true; fire("GUILD_ROSTER_UPDATE"); secrets["{900:300}"] = nil')
check("roster kept", ns.Find("boss").ep, 900)
# ------------------------------------------------------------------ 6. bids both ways
old_link = "|cffa335ee|Hitem:16864:0:0:0|h[Belt of Might]|h|r"; new_link = "|cnIQ4:|Hitem:16864::::::::60:1486:::::::::|h[Belt of Might]|h|r"
run('raid = { "Dorn", "Boss", "Zed", "Low" }; master = 2')
call = "Whisper Boss a + (Main Spec) or - (Off Spec) for "
for link in (old_link, new_link):
    n = len(g.printed); fire("CHAT_MSG_RAID", call + link, "Boss-Test'Realm"); check("bid links shown", len(g.printed), n + 1)
n = len(g.printed)
fire("CHAT_MSG_RAID", "SR+ for " + new_link, "Boss"); fire("CHAT_MSG_RAID", call + new_link, "Zed"); fire("CHAT_MSG_RAID", call + new_link + new_link, "Boss")
check("other chat ignored", len(g.printed), n)
fire("CHAT_MSG_RAID", call + new_link, "Boss-Test'Realm")
a1, a2 = re.findall(r"\|H(addon:[^|]+)\|h", last())
g.click(a1, "", "LeftButton"); g.click(a2, "", "LeftButton")
check("bid whispers", list(g.chat.values())[-2:], ["WHISPER>Boss-Test'Realm:+", "WHISPER>Boss-Test'Realm:-"])
run("lockdown = true"); g.click(a1, "", "LeftButton"); check("lockdown", "locked" in last(), True); run("lockdown = false")
# this client as master looter
run('master = 1; alt = true; loot = {{ %r, 4 }}; binds[16864] = 1' % new_link); g.hooks.HandleModifiedItemClick(new_link); run("alt = false")
said = list(g.chat.values())[-1]; check("our call", said, "RAID:Whisper Dorn a + (Main Spec) or - (Off Spec) for " + new_link)
check("old addon knows our call", S.isOwnBidCall(S, said[5:]), True)
run("sepgp_minep = 0; sepgp_altspool = true"); fire("CHAT_MSG_RAID", said[5:], "Dorn-Test'Realm")
for who, t in (("Zed", "+"), ("Boss", "- pls"), ("Low", "+"), ("Zed", "-"), ("Stranger", "+")): fire("CHAT_MSG_WHISPER", t, who + "-Test'Realm")
check("bid order", [(b.name, b.spec, b.main) for b in ns.bids.values()], [("Zed", "MS", None), ("Boss", "OS", None), ("Low", "MS", "Boss")])
row = N.eval("shootyepgpFrame.rows[2]"); click = lambda b="LeftButton": row.scripts.OnClick(row, b)
click(); check("winner", list(g.chat.values())[-1], "RAID:Winning Bid: Zed Raider(MS) (4.000 PR)")
run("ctrl = true"); click(); run("ctrl = false"); check("give", tuple(g.given.values()), (1, 3))
check("loot recorded", (len(g.sepgp_looted), g.sepgp_looted[1][2]), (1, "Zed"))
fire("CHAT_MSG_LOOT", "Zed receives loot: " + new_link + "."); check("no duplicate", len(g.sepgp_looted), 1)
run("advance(10)"); fire("CHAT_MSG_LOOT", "You receive loot: " + new_link + "."); check("own loot", g.sepgp_looted[2][2], "Dorn")
# ------------------------------------------------------------------ 7. loot window
run('chat = {}; target = "Lucifron"; loot = { { %r, 4 }, { "|cnIQ2:|Hitem:5::::|h[Green]|h|r", 2 }, { "|cnIQ2:|Hitem:6::::|h[Unknown]|h|r", 2 } }; binds[5] = 2; given = nil; sepgp_autoloot = true; sepgp_autoloot_quality = 4; fire("LOOT_OPENED")' % new_link)
check("announce", [c[:28] for c in g.chat.values()], ["RAID:Lucifron dropped 3 item", "RAID:1. |cnIQ4:|Hitem:16864:", "RAID:2. |cnIQ2:|Hitem:5::::|", "RAID:3. |cnIQ2:|Hitem:6::::|"])
check("auto-loot only the known BoE", tuple(g.given.values()), (2, 1))
check("boss hint", "Lucifron is worth 40 EP" in " ".join(g.printed.values()), True)
# ------------------------------------------------------------------ 8. reserves
run('ns_open = true; raid = {}; master = 0; fire("GROUP_ROSTER_UPDATE"); channelID = 5')
fire("CHAT_MSG_CHANNEL", '{shootyepgp}Type "+" if on main, or "+<YourMainName>" (without quotes) if on alt within 60sec.', "Boss", "", "", "", "", 0, 5, "TestGuildReserves")
run('shootyepgpConfirm.yes.scripts.OnClick(shootyepgpConfirm.yes)'); check("standby answer", list(g.chat.values())[-1], "CHANNEL>5:+")
ns.AfkCheck(); fire("CHAT_MSG_CHANNEL", "+", "Zed-Test'Realm", "", "", "", "", 0, 5, "TestGuildReserves"); fire("CHAT_MSG_CHANNEL", "+Boss", "Low", "", "", "", "", 0, 5, "TestGuildReserves")
check("reserves", [(r.name, r.alt) for r in ns.reserves.values()], [("Zed", None), ("Boss", "Low")]); run("advance(70)"); check("afk over", ns.AfkLeft(), None)
# ------------------------------------------------------------------ 9. tooltip and every tab
run('lines = {}; local t = { AddLine = function() end, AddDoubleLine = function(_, a, b) lines[#lines+1] = b end }; sepgp_progress = "T1"; sepgp_discount = 0.1; tip(t, { id = 16864 }); tip(t, { id = 1 })')
price = old.sepgp_prices.GetPrice(old.sepgp_prices, 16864, "T1"); check("tooltip", re.findall(r"cff\w{6}(\d+)\|r", g.lines[1]), [str(price), str(int(price * .1))])
for officer in ("true", "false"):
    run(f"edit = {officer}")
    for t in ("Standings", "Bids", "Loot", "Reserves", "Alts", "Logs", "Options", "Help"):
        ns.Open(t)
        for i in range(1, 21):
            r = N.eval(f"shootyepgpFrame.rows[{i}]")
            if r.data and t in ("Options", "Loot", "Alts", "Help"):
                r.scripts.OnClick(r, "LeftButton"); r.scripts.OnClick(r, "RightButton")
            r.scripts.OnEnter(r); run("advance(1)"); r.scripts.OnLeave(r)
run('edit = true; for _, t in ipairs({"sepgp_groupbyclass","sepgp_groupbyarmor","sepgp_groupbyrole"}) do sepgp_groupbyclass, sepgp_groupbyarmor, sepgp_groupbyrole = nil, nil, nil; _G[t] = true; shootyepgpFrame:Hide(); shootyepgpFrame:Show() end; sepgp_groupbyrole = nil; sepgp_altspool = false')
ns.Open("Standings"); r = N.eval("shootyepgpFrame.rows[1]"); r.scripts.OnClick(r, "RightButton")
name = r.data[1]
check("standings order", "Zed" in name or "Boss" in name, True)
check("export", ns.Export().splitlines()[:2], ["Name;EP;GP;PR", "Zed;400;100;4.0000"])
run("view = false; shootyepgpFrame:Hide(); shootyepgpFrame:Show()"); check("no note access", "can't see officer notes" in N.eval("shootyepgpFrame.empty.t"), True)
check("only one addon message ever sent", len(g.sent), 1)
print("all passed:", passed, "checks,", len(notes), "notes,", len(ids), "prices x 5 tiers")
