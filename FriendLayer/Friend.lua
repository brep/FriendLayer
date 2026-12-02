local _, LA = ...

-- Joining a Battle.net friend's layer.
--
-- Both players run FriendLayer. The one who wants to move (the seeker) asks the friend (the anchor) over Battle.net,
-- which reaches across factions:
--   same faction: the anchor invites the seeker, and the group moves the seeker onto the anchor's layer
--   other faction: the two can't group, so the anchor sends the names of players of the seeker's faction it can see.
--     Players you can see share your layer, so an invite from any of them moves the seeker onto it. The seeker asks
--     them through the layer networks (LayerSwap, VoidNet, Layer Hop); hosts among them invite automatically. If none
--     answers, the seeker is offered a whisper to each, to send by hand.
-- After a move, both sides look for each other: seeing the other's character is the only proof left on Forever that
-- two players share a layer.
--
-- Messages, "|"-separated, prefix FriendLayer:
--   ASK|<version>|<seeker faction>|<seeker zone>|<seeker name>    seeker -> anchor
--   INV|<anchor name>|<zone>                                     anchor invited the seeker (same faction)
--   SEEN|<anchor name>|<zone>|<name>,<name>,...                  players of the seeker's faction near the anchor
--   ZONE|<anchor name>|<zone>                                    the seeker is in another zone
--   BUSY|<why>                                                   the anchor can't help right now
--   LOOK|<name>|<faction>                                        look out for <name> for a while
--   MET|<name>                                                   <name> saw the other player

local Friend = {}
LA.Friend = Friend

local PREFIX, VERSION = "FriendLayer", 1
local REPLY_WAIT, ASK_GAP, SEEN_FOR, SEEN_MAX, DATA_MAX = 8, 5, 120, 40, 3800
local REVEAL_WAIT, LOOK_FOR, MANUAL_FOR, MET_FOR = 0.4, 60, 180, 12
local LOOK_SWEEPS = { 1, 4, 10, 20, 35, 50 }
local RESULT = Enum.SendAddonMessageResult
local WOW = BNET_CLIENT_WOW or "WoW"
local SHOW_ENEMIES = { nameplateShowAll = "1", nameplateShowEnemies = "1" }
local SHOW_FRIENDS = { nameplateShowAll = "1", nameplateShowFriendlyPlayers = "1" }
local UNIT_EVENTS = {
  UPDATE_MOUSEOVER_UNIT = "mouseover", PLAYER_TARGET_CHANGED = "target", PLAYER_FOCUS_CHANGED = "focus",
  PLAYER_SOFT_ENEMY_CHANGED = "softenemy", PLAYER_SOFT_FRIEND_CHANGED = "softfriend",
}
-- the inviter keeps their layer and whoever joins is moved, so the stranger has to be the one who invites
local WHISPER_TEXT = "[FriendLayer] Hey, do you mind inviting me to your group for a second so I can join your layer?"
local BUSY_TEXT = {
  off = "%s isn't answering friend requests", instance = "%s is in an instance", nozone = "%s isn't in the open world",
  group = "%s is in a group they don't lead", version = "%s needs to update FriendLayer",
}
local EMPTY = {}

local seen = {}       -- players near us: key -> { name, faction, zone, at }
local watching = {}   -- characters we're looking out for: key -> { id, label, untilAt, seeker }
local job             -- the seeker's current request
local manual          -- names to whisper by hand after no host answered
local metFlashUntil = 0

local function myFaction() return (LA.Safe(UnitFactionGroup("player"))) end

local function otherFaction(faction) return faction == "Alliance" and "Horde" or "Alliance" end

local function factionText(faction) return faction and _G["FACTION_" .. faction:upper()] or faction or "?" end

local function myFullName()
  local name, realm = UnitFullName("player")
  name, realm = LA.Safe(name), LA.Safe(realm)
  if not name then return nil end
  if not realm or realm == "" then realm = LA.Safe(GetNormalizedRealmName()) end
  return (realm and realm ~= "") and (name .. "-" .. realm) or name
end

local function send(id, ...)
  local text = table.concat({ ... }, "|")
  local ok, result = pcall(C_BattleNet.SendGameData, id, PREFIX, text)
  if not ok then
    LA.Log("error", "friend send", result)
    return false
  end
  LA.Log("friend-send", id, text:sub(1, 80), result)
  return result == nil or result == RESULT.Success
end

-- Battle.net friends -----------------------------------------------------------------------------------------------

local function gameAccounts(i)
  local n, j = LA.Safe(C_BattleNet.GetFriendNumGameAccounts(i)) or 0, 0
  return function()
    j = j + 1
    if j > n then return nil end
    return C_BattleNet.GetFriendGameAccountInfo(i, j) or EMPTY
  end
end

local function inThisGame(g)
  if LA.Safe(g.clientProgram) ~= WOW or not LA.Safe(g.isOnline) or not LA.Safe(g.characterName) then return false end
  local project = LA.Safe(g.wowProjectID)
  return WOW_PROJECT_ID == nil or project == nil or project == WOW_PROJECT_ID
end

function Friend.Online()
  local out = {}
  for i = 1, LA.Safe((BNGetNumFriends())) or 0 do
    local a = C_BattleNet.GetFriendAccountInfo(i)
    local tag = a and LA.Safe(a.battleTag)
    if tag then
      for g in gameAccounts(i) do
        if inThisGame(g) then
          out[#out + 1] = {
            tag = tag, short = tag:match("^[^#]+") or tag, id = LA.Safe(g.gameAccountID), name = LA.Safe(g.characterName),
            faction = LA.Safe(g.factionName), area = LA.Safe(g.areaName),
          }
        end
      end
    end
  end
  table.sort(out, function(x, y) return x.short:lower() < y.short:lower() end)
  return out
end

local function find(query)
  query = (query or ""):match("^%s*(.-)%s*$")
  if query == "" then return nil, "Type a friend's BattleTag" end
  local low, key, loose = query:lower(), LA.NameKey(query), {}
  for _, f in ipairs(Friend.Online()) do
    if f.id and f.tag:lower() == low then return f end
    if f.id and (f.short:lower() == low or (key and LA.NameKey(f.name) == key)) then loose[#loose + 1] = f end
  end
  if #loose == 1 then return loose[1] end
  if #loose > 1 then return nil, "More than one friend matches – use the full BattleTag" end
  return nil, query .. " isn't online in this game"
end

-- Seeing players -----------------------------------------------------------------------------------------------------

-- chat always; with alerts on, a big success also goes to the middle of the screen with a sound
local function announce(text, big)
  LA.Print(text)
  if not (big and LA.Setting("friendAlerts")) then return end
  local color = ChatTypeInfo and ChatTypeInfo.RAID_WARNING
  if RaidWarningUtil and RaidWarningUtil.AddMessage then
    pcall(RaidWarningUtil.AddMessage, text, color)
  elseif RaidNotice_AddMessage then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, text, color)
  end
  pcall(PlaySound, SOUNDKIT.RAID_WARNING)
end

local function succeeded(w)
  if w.seeker then Friend.lookingFor = nil end
  local text = w.seeker and ("You're on " .. w.label .. "'s layer!") or (w.label .. " is on your layer!")
  LA.Flash(text, nil, MET_FOR, "swap")
  announce(text, true)
  LA.Log("friend", "met", w.label)
end

local function met(key, w)
  watching[key] = nil
  send(w.id, "MET", w.name)
  succeeded(w)
end

-- a move that neither side confirmed may still have worked: the two may just be out of sight of each other
local function unconfirmed(key, w)
  if watching[key] ~= w then return end
  watching[key] = nil
  if w.seeker then Friend.lookingFor = nil end
  local text = w.seeker and ("Moved, but couldn't spot " .. w.label .. " – you may be out of sight of each other")
    or ("Couldn't spot " .. w.label .. " after their move – you may be out of sight of each other")
  LA.Flash(text, nil, MET_FOR)
  announce(text)
end

local function record(unit)
  if not unit or not LA.Safe(UnitIsPlayer(unit)) or LA.Safe(UnitIsUnit(unit, "player")) then return end
  local name = LA.Safe(GetUnitName(unit, true))
  local key = LA.NameKey(name)
  if not key or name == UNKNOWNOBJECT then return end
  local e = seen[key] or {}
  seen[key] = e
  e.name, e.faction, e.zone, e.at = name, LA.Safe(UnitFactionGroup(unit)), LA.ZoneMapID(), GetTime()
  local w = watching[key]
  if w then
    if GetTime() < w.untilAt then met(key, w) else watching[key] = nil end
  end
end

local function readPlates()
  for _, plate in ipairs(C_NamePlate.GetNamePlates() or EMPTY) do record(LA.Safe(plate.namePlateUnitToken)) end
end

local function setCVar(name, value)
  local ok, done = pcall(C_CVar.SetCVar, name, value)
  return ok and done
end

local function restorePlates()
  local back = LA.db.friendPlatesBack
  if not back then return end
  for name, was in pairs(back) do
    if setCVar(name, was) then back[name] = nil end
  end
  if not next(back) then LA.db.friendPlatesBack = nil end
end

local function sweepDone(onDone)
  readPlates()
  restorePlates()
  if onDone then onDone() end
end

-- the game only shows the plates its settings ask for: turn on the ones for the faction we're after, read them a
-- moment later, then put the player's settings back
local function sweep(faction, onDone)
  if LA.CombatLocked() then return sweepDone(onDone) end
  local show = faction == myFaction() and SHOW_FRIENDS or SHOW_ENEMIES
  local back = LA.db.friendPlatesBack or {}
  for name, want in pairs(show) do
    local was = C_CVar.GetCVar(name)
    if was and was ~= want and back[name] == nil and setCVar(name, want) then back[name] = was end
  end
  LA.db.friendPlatesBack = next(back) and back or nil
  LA.After(REVEAL_WAIT, sweepDone, onDone)
end

local function freshSighting(key)
  local e = seen[key]
  return e ~= nil and GetTime() - e.at < SEEN_FOR and e.zone == LA.ZoneMapID()
end

local function nearby(faction)
  local list, now, zone = {}, GetTime(), LA.ZoneMapID()
  for _, e in pairs(seen) do
    if e.faction == faction and e.zone == zone and now - e.at < SEEN_FOR then list[#list + 1] = e end
  end
  table.sort(list, function(a, b) return a.at > b.at end)
  local names, size = {}, 0
  for _, e in ipairs(list) do
    if #names >= SEEN_MAX or size + #e.name + 1 > DATA_MAX then break end
    names[#names + 1], size = e.name, size + #e.name + 1
  end
  return names
end

local function lookFor(name, id, label, seeker, faction)
  local key = LA.NameKey(name)
  if not key then return end
  local w = { id = id, name = myFullName(), label = label, untilAt = GetTime() + LOOK_FOR, seeker = seeker }
  watching[key] = w
  if seeker then Friend.lookingFor = { label = label, untilAt = w.untilAt } end
  if freshSighting(key) then return met(key, w) end
  announce(seeker and ("Moved to a new layer – checking that you're with " .. label .. "…")
    or (label .. " was moved – checking that they're on your layer…"))
  LA.After(LOOK_FOR, unconfirmed, key, w)
  for _, at in ipairs(LOOK_SWEEPS) do
    LA.After(at, function()
      if watching[key] then sweep(faction) end
    end)
  end
  LA.Refresh()
end

-- The anchor: a friend asks to join our layer --------------------------------------------------------------------------

local function answerCross(id, seekerKey, faction, zone)
  if freshSighting(seekerKey) then return send(id, "MET", myFullName()) end
  send(id, "SEEN", myFullName(), zone, table.concat(nearby(faction), ","))
end

local function onAsk(id, version, faction, zone, seekerName)
  if not LA.Gate("friend ask", id, ASK_GAP) then return end
  local g = C_BattleNet.GetGameAccountInfoByID(id) or EMPTY
  local label = LA.Safe(g.characterName) or seekerName
  LA.Log("friend", "asked by", label, faction, zone)
  if tonumber(version) ~= VERSION then return send(id, "BUSY", "version") end
  if not LA.Setting("friendAnswer") then return send(id, "BUSY", "off") end
  if IsInInstance() then return send(id, "BUSY", "instance") end
  local here = LA.ZoneMapID()
  if not here then return send(id, "BUSY", "nozone") end
  if tonumber(zone) ~= here then return send(id, "ZONE", myFullName(), here) end
  local seekerKey = LA.NameKey(seekerName)
  if not seekerKey then return end
  if faction ~= myFaction() then
    LA.Flash("Finding " .. factionText(faction) .. " players for " .. label, nil, 4, "idle")
    return sweep(faction, function() answerCross(id, seekerKey, faction, here) end)
  end
  if freshSighting(seekerKey) then return send(id, "MET", myFullName()) end
  if IsInGroup() and not UnitIsGroupLeader("player") then return send(id, "BUSY", "group") end
  local ok, err = pcall(C_PartyInfo.InviteUnit, seekerName)
  if not ok then
    LA.Log("error", "friend invite", err)
    return send(id, "BUSY", "group")
  end
  LA.Flash("Inviting " .. label .. " to your layer", nil, 4, "idle")
  send(id, "INV", myFullName(), here)
end

-- The seeker ---------------------------------------------------------------------------------------------------------

local function stop(result, text)
  local j = job
  job = nil
  if j and j.timer then j.timer:Cancel() end
  if text then announce(text, result == "same") end
  if LA.Swap.FriendAsk() == (j and j.ask) then LA.Swap.EndFriend(result, text) elseif text then LA.Flash(text) end
end

local function startLook(j)
  lookFor(j.anchor or j.name, j.id, j.label, true, j.anchorFaction)
  send(j.id, "LOOK", myFullName(), myFaction())
end

function Friend.OnSwapResult(ask, result)
  local j = job
  if not (j and j.ask == ask) then return end
  job = nil
  if j.timer then j.timer:Cancel() end
  if result == "moved" then
    startLook(j)
  elseif result == "timeout" and j.names and #j.names > 0 then
    LA.Swap.ForgetLate()
    manual = { names = j.names, asked = {}, label = j.label, j = j, untilAt = GetTime() + MANUAL_FOR }
    announce("No one near " .. j.label .. " has a layer addon – whisper them from the list to ask for an invite")
    LA.UI.ShowNear()
  elseif result == "timeout" then
    LA.Flash("No invite came from " .. j.label)
    announce("No invite came from " .. j.label)
  elseif result == "same" then
    announce("You're already on " .. j.label .. "'s layer!", true)
  end
  LA.Refresh()
end

local function onReply(j, kind, a, b, c)
  if j.timer then j.timer:Cancel() end
  j.timer = nil
  if kind == "BUSY" then return stop("busy", (BUSY_TEXT[a] or "%s can't help right now"):format(j.label)) end
  local anchor, zone = a, tonumber(b)
  j.anchor = anchor
  if kind == "ZONE" then return stop("zone", j.label .. " is in " .. LA.ZoneName(zone) .. " – go there first") end
  if kind == "MET" then
    stop("same", "Already on " .. j.label .. "'s layer")
    return
  end
  local ask = j.ask
  if kind == "INV" then
    j.anchorFaction = myFaction()
    LA.Swap.FriendHosts(ask, { anchor }, false)
    ask.target.friend.status = j.label .. " is inviting you"
    return LA.Refresh()
  end
  if kind == "SEEN" then
    local names = {}
    for name in (c or ""):gmatch("[^,]+") do names[#names + 1] = name end
    j.names, j.anchorFaction = names, otherFaction(myFaction())
    if #names == 0 then
      return stop("none", "No " .. factionText(myFaction()) .. " players near " .. j.label .. " – try again soon")
    end
    ask.target.friend.status = nil
    LA.Swap.FriendHosts(ask, names, true)
  end
end

local function noReply(j)
  if job ~= j then return end
  stop("noreply", "No answer from " .. j.label .. " – do they have FriendLayer on?")
end

-- a join that can't start: in the box and in chat, since the box may be minimized or hidden
local function refuse(text, notice)
  LA.Flash(text, notice, 6)
  LA.Print(text .. (notice and (" – " .. notice) or ""))
end

function Friend.Join(query)
  if LA.disabled then return refuse("Turn off the other layer addon first") end
  if LA.Swap.Busy() then return refuse("Already swapping") end
  if IsInInstance() then return refuse("In an instance") end
  if IsInGroup() then return refuse("Leave your group first") end
  local f, why = find(query)
  if not f then return refuse(why) end
  local zone, faction, me = LA.ZoneMapID(), myFaction(), myFullName()
  if not (zone and faction and me) then return refuse("Not in the open world") end
  local capped = LA.Limit.CapText(zone)
  if capped then return refuse(capped, "the game won't move you in this zone for now") end
  LA.db.lastFriend = f.tag
  manual = nil
  local label = f.short .. (f.name and (" (" .. f.name .. ")") or "")
  local j = { id = f.id, tag = f.tag, label = f.short, name = f.name }
  -- the friend's own invite can arrive before their answer does, so it's expected from the start
  local keys = { [LA.NameKey(f.name)] = true }
  j.ask = LA.Swap.StartFriend({ label = f.short, status = "Asking " .. f.short .. "…" }, keys)
  if not j.ask then return end
  job = j
  LA.Log("friend", "join", label)
  if not send(f.id, "ASK", VERSION, faction, zone, me) then return stop("send", "Couldn't reach " .. f.short) end
  j.timer = LA.After(REPLY_WAIT, noReply, j)
end

-- Manual whispers after no host answered ---------------------------------------------------------------------------

local function closeManual()
  manual = nil
  LA.ClearPrefill()
  LA.UI.HideNear()
  LA.Refresh()
end

local function asked(m, name)
  if manual ~= m then return end
  m.asked[LA.NameKey(name) or name] = true
  m.waiting, m.untilAt = true, GetTime() + MANUAL_FOR
  LA.Refresh()
end

-- live realms don't let addons send chat, even on a click: there the whisper is filled in for the player to send
local function chatAllowed()
  local ok, restricted = pcall(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted)
  return ok and restricted == false
end

function Friend.Whisper(name)
  local m = manual
  if not (m and name) then return end
  if chatAllowed() then
    local sendChat = C_ChatInfo.SendChatMessage or SendChatMessage
    if pcall(sendChat, WHISPER_TEXT, "WHISPER", nil, name) then return asked(m, name) end
  end
  if not LA.PrefillChat(WHISPER_TEXT, "WHISPER", name, function(sent) if sent then asked(m, name) end end) then
    LA.Print("Finish what you're typing in chat first")
  end
  LA.Refresh()
end

-- for the "Players near Bob" list
function Friend.Near()
  local m = manual
  if not m then return nil end
  local rows = {}
  for i, name in ipairs(m.names) do
    rows[i] = { name = name, asked = m.asked[LA.NameKey(name) or name] == true }
  end
  return m.label, rows
end

Friend.WhisperText = WHISPER_TEXT

-- /fl debug near: the list with made-up players, to see it without a friend
function Friend.Preview(label, names)
  manual = { names = names, asked = {}, label = label, j = { label = label }, untilAt = GetTime() + MANUAL_FOR }
  LA.UI.ShowNear()
  LA.Refresh()
end

-- an invite we asked a stranger for by hand moved us: look for the friend
local function onTransfer()
  local m = manual
  if not (m and m.waiting and m.j.id) then return end
  manual = nil
  LA.UI.HideNear()
  startLook(m.j)
end

function Friend.View(v)
  local now = GetTime()
  if manual and now >= manual.untilAt then closeManual() end
  if manual then
    local n = 0
    for _ in pairs(manual.asked) do n = n + 1 end
    v.status, v.tone, v.border = "No one near " .. manual.label .. " invited you", "warn", "fail"
    if n > 0 then v.status = "Asked " .. n .. " – accept their invite" end
    v.notice = { text = "", tone = "warn", buttons = {
      { text = "Players near " .. manual.label .. " (" .. #manual.names .. ")", onClick = LA.UI.ShowNear,
        tip = "None of them runs a layer addon. Whisper them to ask for an invite, then accept it." },
      { text = "Done", onClick = closeManual },
    } }
    LA.WakeIn(manual.untilAt - now)
    return true
  end
  local look = Friend.lookingFor
  if look and now < look.untilAt then
    v.status, v.tone, v.border = "Looking for " .. look.label .. "…", "swap", "swap"
    LA.WakeIn(look.untilAt - now)
    return true
  end
  Friend.lookingFor = nil
  return false
end

-- Messages -------------------------------------------------------------------------------------------------------------

local function onMessage(_, prefix, text, _, id)
  if LA.Safe(prefix) ~= PREFIX then return end
  text, id = LA.Safe(text), LA.Safe(id)
  if not (text and id) then return end
  local kind, a, b, c, d = strsplit("|", text, 5)
  LA.Log("friend-heard", id, kind, a)
  if kind == "ASK" then return onAsk(id, a, b, c, d) end
  if kind == "LOOK" then
    local g = C_BattleNet.GetGameAccountInfoByID(id) or EMPTY
    return lookFor(a, id, LA.Safe(g.characterName) or LA.Bare(a or "?"), false, b)
  end
  if kind == "MET" then
    local key = LA.NameKey(a)
    local w = key and watching[key]
    if w then
      watching[key] = nil
      succeeded(w)
    end
    local j = job
    if j and j.id == id then onReply(j, kind, a) end
    return
  end
  local j = job
  if j and j.id == id then onReply(j, kind, a, b, c) end
end

local function listFriends()
  local list = Friend.Online()
  if #list == 0 then return LA.Print("no Battle.net friends online in this game") end
  for _, f in ipairs(list) do
    LA.Print(("%s – %s, %s, %s"):format(f.tag, f.name or "?", f.faction or "?", f.area or "?"))
  end
end

function Friend.Init()
  C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  restorePlates()
  LA.On("BN_CHAT_MSG_ADDON", onMessage)
  LA.On("NAME_PLATE_UNIT_ADDED", function(_, unit) record(LA.Safe(unit)) end)
  for event, unit in pairs(UNIT_EVENTS) do LA.On(event, function() record(unit) end) end
  LA.On("SHARD_TRANSFER", onTransfer)
  LA.On("PLAYER_REGEN_ENABLED", restorePlates)
  LA.ArgCommand("join", Friend.Join)
  LA.Command("join", function() LA.UI.FriendMenu() end)
  LA.Command("friends", listFriends)
  LA.Command("answer on", function() LA.SetSetting("friendAnswer", true) LA.Print("answering friends' requests") end)
  LA.Command("answer off", function() LA.SetSetting("friendAnswer", false) LA.Print("not answering friends' requests") end)
end
