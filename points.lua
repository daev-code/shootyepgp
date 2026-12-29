-- The EPGP rules of shootyepgp 3.60, as plain functions on note texts. Nothing here touches the game.
-- tests/test_epgp.py runs these side by side with the original 1.12 addon; do not "improve" them.
local _, ns = ...
local P = {}
ns.Points = P

P.BASE_GP = 100
P.NOTE_MAX = 31

function P.round(i) return math.floor(i + 0.5) end

function P.parse(note) -- ep, gp, exists
  local _, _, ep, gp = string.find(note or "", ".*{(%d+):(%d+)}.*")
  return ep and tonumber(ep) or 0, gp and tonumber(gp) or P.BASE_GP, (ep and gp) and true or false
end

function P.format(ep, gp)
  return string.format("{%d:%d}", tonumber(ep) or 0, tonumber(gp) or P.BASE_GP)
end

-- 12 characters are kept free for {xxxxx:yyyy}, and the points always end up last
function P.sanitize(prefix, epgp, postfix)
  local rest = prefix .. postfix
  return string.sub(rest, 1, math.min(P.NOTE_MAX - 12, string.len(rest))) .. epgp
end

function P.clean(note) -- what the old addon stores before it changes the numbers
  note = note or ""
  local _, _, exists = P.parse(note)
  if not exists then note = note .. P.format(0, P.BASE_GP) end
  return (string.gsub(note, "(.*)({%d+:%d+})(.*)", P.sanitize))
end

function P.update(note, ep, gp) -- new note; ep or gp may be nil = unchanged
  note = P.clean(note)
  local pattern = "(.*{)(%d+)(:)(%d+)(}.*)"
  if ep then
    ep = math.max(0, ep)
    note = string.gsub(note, pattern, function(head, _, sep, oldgp, tail) return head .. ep .. sep .. oldgp .. tail end)
  end
  if gp then
    gp = math.max(P.BASE_GP, gp)
    note = string.gsub(note, pattern, function(head, oldep, sep, _, tail) return head .. oldep .. sep .. gp .. tail end)
  end
  return note
end

function P.add(note, ep, gp)
  local oldep, oldgp = P.parse(note)
  return P.update(note, ep and oldep + ep, gp and oldgp + gp)
end

function P.decay(note, factor)
  local ep, gp = P.parse(note)
  return P.update(note, P.round(ep * factor), P.round(gp * factor))
end

function P.altName(note) -- "{Main}" in the note of an alt
  local _, _, _, main = string.find(note or "", "(.*){(%a%a%a+)}(.*)")
  if main and string.len(main) < 13 then return main end
end

function P.rank(note) -- "[Rank]" in the note overrides the guild rank
  local _, _, _, rank = string.find(note or "", "(.*)%[(.+)%](.*)")
  return rank
end

function P.capcalc(ep, gp, decay)
  local after = P.round(ep * decay) / math.max(P.BASE_GP, P.round(gp * decay))
  local change = tonumber(string.format("%.03f", ep / gp)) - tonumber(string.format("%.03f", after))
  if change < 0.5 then return 0 end
  return -tonumber(string.format("%.02f", change))
end

function P.rankIndex(table, rank, spec, ep) -- 1 = first; nil = rank not in ranks.lua
  local wanted = rank .. "(" .. spec .. ")"
  for i, group in ipairs(table) do
    for _, entry in ipairs(group) do
      if entry == wanted then return i end
      local _, _, name, limit = string.find(entry, "(.*)>(%d+)")
      if name == wanted and ep > tonumber(limit) then return i end
    end
  end
end

-- Order of standings and bids. Records need rankIndex, ep, pr.
function P.before(a, b, minep)
  if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
  if minep > 0 then
    local a_over, b_over = a.ep >= minep, b.ep >= minep
    if a_over ~= b_over then return a_over end
  end
  if a.pr == b.pr then return a.ep > b.ep end
  return a.pr > b.pr
end

function P.offspec(price, discount) return math.floor(price * discount) end

-- Addon messages: "who;what;amount"
function P.message(text)
  local who, what, amount
  for a, b, c in string.gmatch(text, "([^;]+);([^;]+);([^;]+)") do who, what, amount = a, b, tonumber(c) end
  if who and what and amount then return who, what, amount end
end

function P.settings(text)
  local progress, discount, decay, minep, alts, altpercent = string.match(text, "([^:]+):([^:]+):([^:]+):([^:]+):([^:]+):([^:]+)")
  discount, decay, minep, altpercent = tonumber(discount), tonumber(decay), tonumber(minep), tonumber(altpercent)
  if not (progress and string.find(progress, "^T%d%.?%d?$")) then return end
  if not (discount and discount >= 0 and discount <= 1 and decay and decay > 0 and decay <= 1) then return end
  if not (minep and minep >= 0 and altpercent and altpercent >= 0 and altpercent <= 1) then return end
  return { progress = progress, discount = discount, decay = decay, minep = minep, altspool = alts == "true", altpercent = altpercent }
end
