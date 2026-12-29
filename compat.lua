-- What the 1.12 addon got from Ace2 and the old client, in the small form this port needs.
local _, ns = ...

sepgp = {}
function sepgp:NewModule() return {} end -- prices.lua is used unchanged and asks for its module this way

-- Texts: localization.lua registers its tables here, unknown keys return themselves.
local texts = {}
ns.L = setmetatable({}, { __index = function(_, key) return texts[key] or key end })
rawset(ns.L, "RegisterTranslations", function(_, locale, build)
  if locale ~= "enUS" and locale ~= GetLocale() then return end
  for key, value in pairs(build()) do texts[key] = value == true and key or value end
end)

-- True when the client hides a value from addons (chat, notes and names can be hidden in boss fights).
function ns.Secret(...)
  if not issecretvalue then return false end
  for i = 1, select("#", ...) do
    if issecretvalue((select(i, ...))) then return true end
  end
  return false
end

-- "Name-Realm" or "Name - Realm" -> "Name": the 1.12 addon and the notes only know short names.
function ns.Short(name)
  if type(name) ~= "string" or ns.Secret(name) then return nil end
  name = string.match(name, "^%s*([^%-%s]+)")
  return name
end

function ns.CanEdit()
  return IsInGuild() and C_GuildInfo.CanEditOfficerNote() and true or false
end

function ns.CanView()
  return IsInGuild() and C_GuildInfo.CanViewOfficerNote() and true or false
end

function ns.LootMethod() -- "master" or nil, party index, raid index
  local method, party, raid = C_PartyInfo.GetLootMethod()
  if method == Enum.LootMethod.Masterlooter then return "master", party, raid end
end

-- Item links look like |cffa335ee|Hitem:1:0:0:0|h[X]|h|r on 1.12 and |cnIQ4:|Hitem:1::::|h[X]|h|r here.
local qualityByColor = { ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6 }
local LINKS = { "|c%x%x%x%x%x%x%x%x|Hitem:[^|]+|h%[[^%]|]*%]|h|r", "|cnIQ%d+:|Hitem:[^|]+|h%[[^%]|]*%]|h|r" }

function ns.FindLinks(text) -- first link, number of links, text with each link replaced by " ; "
  local first, count, at = nil, 0, nil
  for _, pattern in ipairs(LINKS) do
    local from = string.find(text, pattern)
    if from and (not at or from < at) then first, at = string.match(text, pattern), from end
  end
  for _, pattern in ipairs(LINKS) do
    local n
    text, n = string.gsub(text, pattern, " ; ")
    count = count + n
  end
  return first, count, text
end

function ns.LinkID(link) return link and tonumber(string.match(link, "item:(%d+)")) end
function ns.LinkName(link) return link and string.match(link, "%[(.-)%]") end
function ns.LinkQuality(link)
  if not link then return -1 end
  local q = string.match(link, "|cnIQ(%d+):")
  if q then return tonumber(q) end
  q = string.match(link, "|c%x%x(%x%x%x%x%x%x)")
  return q and qualityByColor[string.lower(q)] or -1
end

-- "bop", "boe", "none", or nil when the client does not know the item yet
function ns.Binding(link)
  local bind = select(14, C_Item.GetItemInfo(link))
  if not bind then return nil end
  if bind == Enum.ItemBind.None then return "none" end
  if bind == Enum.ItemBind.OnEquip or bind == Enum.ItemBind.OnUse then return "boe" end
  return "bop" -- picked up, quest, and anything newer: never treat as tradable
end

-- LOOT_ITEM ("%s receives loot: %s.") -> Lua pattern with captures
function ns.FormatPattern(format)
  local p = string.gsub(format, "([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
  p = string.gsub(p, "%%%d?%%?%$?s", "(.+)")
  p = string.gsub(p, "%%%d?%%?%$?d", "(%%d+)")
  return "^" .. p .. "$"
end

function ns.ClassColor(token)
  local c = token and RAID_CLASS_COLORS[token]
  if c then return string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) end
  return "ffaaaaaa"
end
function ns.Color(hex, text) return "|c" .. hex .. tostring(text) .. "|r" end
