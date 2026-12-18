--[[
    crazyparty.lua - a Roblox toolkit built for Delta (mobile Luau executor)

    WHAT IS AND IS NOT IN THIS FILE

    Every mechanism here is a Roblox engine or executor API: Humanoid
    properties, CFrame moves, Highlight ESP, firetouchinterest,
    fireproximityprompt, TeleportService, the __namecall metamethod. Those
    are the same on every place and are written out in full.

    Not one RemoteEvent name, module path, stat name or map coordinate from
    Crazy Party is in this file, because none of them can be verified from
    outside the running game. Anything of that kind would be a guess, and a
    guessed remote name fires nothing or fires the wrong thing. Instead:

      the DUMP tab reads them off YOUR session - it lists every remote in
      the data model and logs every remote the game itself fires, with its
      arguments - and the CONFIG block below is where those real names go.

    Features needing no game knowledge work the moment you run this.
    Features needing a remote stay switched off and say what they need.
]]

local VERSION = "0.1.0"

-- Take the previous run down first. The handle may live in either place
-- depending on how the executor scopes _G, so both are checked.
do
    local previous = nil
    pcall(function() previous = _G and _G.__CRAZYPARTY end)
    if not previous then
        pcall(function()
            local holder = getgenv and getgenv()
            previous = holder and holder.CrazyParty
        end)
    end
    if previous and previous.Unload then pcall(function() previous:Unload() end) end
end

-- ===================================================================
-- 1. ENVIRONMENT
-- Nothing is assumed about the executor. Every non-standard global is
-- probed once and recorded, and each feature checks the ones it needs.
-- ===================================================================

local Env = {}

-- An executor injects its functions into the script's own environment.
-- That environment is not always _G and is not always reachable through
-- getfenv, so looking the names up in a table is how a probe comes back
-- empty on a device that has them. Reading each one as a plain global is
-- the one form every executor serves: in Luau an unknown global is nil,
-- not an error.
local function grab(reader)
    local ok, value = pcall(reader)
    if ok then return value end
    return nil
end

local GLOBALS = {
    getgenv = grab(function() return getgenv end),
    hookmetamethod = grab(function() return hookmetamethod end),
    getrawmetatable = grab(function() return getrawmetatable end),
    setreadonly = grab(function() return setreadonly end),
    getnamecallmethod = grab(function() return getnamecallmethod end),
    checkcaller = grab(function() return checkcaller end),
    newcclosure = grab(function() return newcclosure end),
    firetouchinterest = grab(function() return firetouchinterest end),
    fireproximityprompt = grab(function() return fireproximityprompt end),
    getconnections = grab(function() return getconnections end),
    setclipboard = grab(function() return setclipboard end),
    writefile = grab(function() return writefile end),
    readfile = grab(function() return readfile end),
    isfile = grab(function() return isfile end),
    identifyexecutor = grab(function() return identifyexecutor end),
    gethui = grab(function() return gethui end),
    cloneref = grab(function() return cloneref end),
    request = grab(function() return request end),
    http_request = grab(function() return http_request end),
    queue_on_teleport = grab(function() return queue_on_teleport end),
    queueonteleport = grab(function() return queueonteleport end),
}

--- Direct read first, then the two tables an executor might hide it in.
local function probe(name)
    if GLOBALS[name] ~= nil then return GLOBALS[name] end
    local holder = GLOBALS.getgenv and grab(GLOBALS.getgenv) or nil
    if type(holder) == "table" and holder[name] ~= nil then return holder[name] end
    local ok, value = pcall(function() return _G[name] end)
    if ok and value ~= nil then return value end
    return nil
end

Env.getgenv = probe("getgenv")
Env.hookmetamethod = probe("hookmetamethod")
Env.getrawmetatable = probe("getrawmetatable")
Env.setreadonly = probe("setreadonly")
Env.getnamecallmethod = probe("getnamecallmethod")
Env.checkcaller = probe("checkcaller")
Env.newcclosure = probe("newcclosure")
Env.firetouchinterest = probe("firetouchinterest")
Env.fireproximityprompt = probe("fireproximityprompt")
Env.getconnections = probe("getconnections")
Env.setclipboard = probe("setclipboard")
Env.writefile = probe("writefile")
Env.readfile = probe("readfile")
Env.isfile = probe("isfile")
Env.queueonteleport = probe("queue_on_teleport") or probe("queueonteleport")
Env.identifyexecutor = probe("identifyexecutor")
Env.gethui = probe("gethui")
Env.cloneref = probe("cloneref")
Env.request = probe("request") or probe("http_request")

Env.name = "unknown"
if type(Env.identifyexecutor) == "function" then
    local ok, value = pcall(Env.identifyexecutor)
    if ok and type(value) == "string" then Env.name = value end
end

--- Which capabilities are present, as a readable report.
function Env.report()
    local wanted = {
        "getgenv", "hookmetamethod", "getrawmetatable", "setreadonly",
        "getnamecallmethod", "checkcaller", "firetouchinterest",
        "fireproximityprompt", "getconnections", "setclipboard",
        "writefile", "queueonteleport", "gethui",
    }
    local lines = { "executor: " .. tostring(Env.name) }
    for _, key in ipairs(wanted) do
        lines[#lines + 1] = string.format("  %-20s %s", key, Env[key] and "yes" or "NO")
    end
    return lines
end

--- True when every named capability exists.
function Env.has(...)
    local names = { ... }
    for _, key in ipairs(names) do
        if not Env[key] then return false, key end
    end
    return true
end

-- Roblox globals that the engine always provides. Shimmed only so this
-- file can be parsed and unit-tested outside Roblox; in the game the real
-- ones are used.
local typeof = typeof or type
local task = task or {
    wait = wait,
    spawn = spawn,
    delay = delay,
    defer = spawn,
}
local unpack = table.unpack or unpack

-- ===================================================================
-- 2. CONFIG
-- Provenance on every value that depends on the place:
--   [kind | source | place/build | verified]
-- A value without all four is a hypothesis and is stored as UNSET.
-- UNSET is nil, never "" and never 0, so it can never be mistaken for a
-- real setting.
-- ===================================================================

local Config = {}

Config.data = {
    -- ---- things that need nothing from the game ----
    walkSpeed = 16,          -- Roblox default
    jumpPower = 50,          -- Roblox default
    flySpeed = 60,
    noclip = false,
    infiniteJump = false,
    antiAfk = true,

    espEnabled = false,
    espTeamCheck = false,
    espMaxDistance = 0,      -- 0 = no limit

    -- ---- things that need a name from YOUR session ----

    -- [Instance name or glob of a collectible part | UNSET until you read one
    --  off the DUMP tab's tree | n/a | not verified]
    collectPattern = nil,
    collectRadius = 300,
    collectPeriod = 0.4,

    -- [ProximityPrompt owner name or glob | UNSET until seen in the tree
    --  | n/a | not verified]
    promptPattern = nil,
    promptPeriod = 0.6,

    -- [full remote path, e.g. ReplicatedStorage.Events.Claim | UNSET until
    --  the DUMP tab logs the game firing one | n/a | not verified]
    farmRemote = nil,
    -- [argument list captured alongside that call | UNSET | n/a | not verified]
    farmArgs = nil,
    farmPeriod = 1.0,
    farmIsFunction = false,  -- true for a RemoteFunction (InvokeServer)

    -- ---- mob auto-attack ----
    -- Two ways a place can take damage, and which one yours uses is a
    -- property of the place, not something readable from here.
    --   "tool"   swing the held Tool and let its handle touch the target,
    --            which is how most simple weapon RPGs do damage
    --   "remote" the client tells the server it hit something
    --   "touch"  a named hitbox touching the target does it
    mobMode = "tool",
    -- Optional glob. nil means whichever Tool is already held, or the
    -- first one in the backpack.
    mobToolName = nil,
    -- Activate() reaches the server a moment after the touch does, so a
    -- weapon that only damages while its swing flag is up can be missed
    -- by a touch fired in the same instant. The touch is repeated across
    -- a short window after the swing instead of once alongside it.
    mobSwingDelayMs = 120,
    mobTouchRepeat = 3,
    -- Where the server checks that you are really next to the thing you
    -- hit, standing off defeats the hit. This closes the gap for the
    -- swing itself.
    mobCloseIn = false,
    mobCloseInOffset = 4,
    mobRadius = 25,
    mobMaxTargets = 5,
    mobPeriod = 0.25,
    mobAliveOnly = true,
    mobFaceTarget = false,
    mobNameFilter = nil,     -- optional glob, nil means any mob

    -- ---- reach ----
    -- The selection radius above is how far away a mob may be and still
    -- be chosen. Whether a swing at that distance registers is the
    -- server's call, not this script's. Growing the weapon hitbox makes
    -- a touch-mode hit land from further out; nothing on this side
    -- extends a range check the server does for itself.
    -- 0 leaves the weapon exactly as it is, which is the default and
    -- the only state in which this script never touches its size.
    mobHitboxExpand = 0,

    -- ---- staying out of reach ----
    -- Positioning, not invulnerability: health is decided on the server.
    -- A mob that attacks at range or in an area still reaches you.
    mobKeepAway = false,
    mobHoverHeight = 18,
    mobStandoff = 12,
    -- [hit remote path | UNSET until the DUMP tab logs the game's own hit
    --  call | n/a | not verified]
    mobRemote = nil,
    -- [argument template holding one $TARGET token | UNSET until the same
    --  dump shows the shape | n/a | not verified]
    mobArgs = nil,
    mobIsFunction = false,
    -- [weapon hitbox part name or glob | UNSET until you find it in the
    --  tree under your character | n/a | not verified]
    mobHitbox = nil,

    -- [named positions you saved yourself | UNSET until you press SAVE HERE
    --  | n/a | confirmed when saved]
    waypoints = {},
}

Config.UNSET = "UNSET"

--- Everything the given feature still needs. Empty means it can run.
function Config.missing(feature)
    local data = Config.data
    local gaps = {}
    if feature == "collect" then
        if not data.collectPattern then gaps[#gaps + 1] = "collectPattern" end
        if not Env.firetouchinterest then gaps[#gaps + 1] = "executor: firetouchinterest" end
    elseif feature == "prompts" then
        if not data.promptPattern then gaps[#gaps + 1] = "promptPattern" end
        if not Env.fireproximityprompt then gaps[#gaps + 1] = "executor: fireproximityprompt" end
    elseif feature == "farm" then
        if not data.farmRemote then gaps[#gaps + 1] = "farmRemote" end
    elseif feature == "mobs" then
        if data.mobMode == "tool" then
            if not Env.firetouchinterest then gaps[#gaps + 1] = "executor: firetouchinterest" end
        elseif data.mobMode == "touch" then
            if not data.mobHitbox then gaps[#gaps + 1] = "mobHitbox" end
            if not Env.firetouchinterest then gaps[#gaps + 1] = "executor: firetouchinterest" end
        else
            if not data.mobRemote then gaps[#gaps + 1] = "mobRemote" end
            if not data.mobArgs then gaps[#gaps + 1] = "mobArgs" end
        end
    elseif feature == "dumpLive" then
        if not Env.hookmetamethod then gaps[#gaps + 1] = "executor: hookmetamethod" end
        if not Env.getnamecallmethod then gaps[#gaps + 1] = "executor: getnamecallmethod" end
    elseif feature == "esp" then
        -- Highlight is engine-side; nothing to miss.
    elseif feature == "fly" or feature == "noclip" or feature == "speed" then
        -- Humanoid and physics are engine-side; nothing to miss.
    else
        gaps[#gaps + 1] = "unknown feature " .. tostring(feature)
    end
    return gaps
end

function Config.ready(feature)
    return #Config.missing(feature) == 0
end

--- One line per feature, for the CONFIG tab.
function Config.report()
    local features = { "speed", "fly", "noclip", "esp", "collect", "prompts", "mobs", "farm", "dumpLive" }
    local lines = {}
    for _, feature in ipairs(features) do
        local gaps = Config.missing(feature)
        if #gaps == 0 then
            lines[#lines + 1] = string.format("%-9s ready", feature)
        else
            lines[#lines + 1] = string.format("%-9s needs %s", feature, table.concat(gaps, ", "))
        end
    end
    return lines
end

-- ===================================================================
-- 3. UTIL
-- Pure helpers. No Roblox calls, so they are checkable on their own.
-- ===================================================================

local Util = {}

function Util.split(text, separator)
    local out = {}
    local pattern = "([^" .. separator .. "]+)"
    for piece in string.gmatch(tostring(text), pattern) do
        out[#out + 1] = piece
    end
    return out
end

function Util.find(list, value)
    for index, item in ipairs(list) do
        if item == value then return index end
    end
    return nil
end

--- A glob with * turned into a Lua pattern anchored at both ends.
--- Everything else is escaped, so a name with a dash or a dot is literal.
function Util.globToPattern(glob)
    local escaped = string.gsub(tostring(glob), "[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0")
    escaped = string.gsub(escaped, "%*", ".-")
    return "^" .. escaped .. "$"
end

--- Case-insensitive glob match. An empty or nil glob matches nothing,
--- which is what keeps an uncalibrated feature from touching everything.
function Util.matches(name, glob)
    if glob == nil or glob == "" then return false end
    local ok, result = pcall(function()
        return string.match(string.lower(tostring(name)), Util.globToPattern(string.lower(glob))) ~= nil
    end)
    return ok and result or false
end

function Util.truncate(text, limit)
    text = tostring(text)
    if #text <= limit then return text end
    return string.sub(text, 1, math.max(1, limit - 3)) .. "..."
end

--- A short readable form of one call argument.
function Util.describe(value)
    local kind = typeof(value)
    if kind == "string" then
        return string.format("%q", Util.truncate(value, 40))
    elseif kind == "number" or kind == "boolean" or kind == "nil" then
        return tostring(value)
    elseif kind == "Instance" then
        local ok, full = pcall(function() return value:GetFullName() end)
        return "<" .. (ok and full or "Instance") .. ">"
    elseif kind == "Vector3" or kind == "CFrame" or kind == "Color3" then
        return kind .. "(" .. Util.truncate(tostring(value), 40) .. ")"
    elseif kind == "table" then
        local count = 0
        for _ in pairs(value) do count = count + 1 end
        return "{" .. count .. " entries}"
    end
    return "<" .. tostring(kind) .. ">"
end

function Util.describeArgs(args, count)
    local parts = {}
    for index = 1, count do
        parts[#parts + 1] = Util.describe(args[index])
    end
    return table.concat(parts, ", ")
end

function Util.fullName(instance)
    local ok, full = pcall(function() return instance:GetFullName() end)
    if ok then return full end
    local ok2, name = pcall(function() return instance.Name end)
    return ok2 and name or "?"
end

function Util.try(fn, ...)
    local results = { pcall(fn, ...) }
    if results[1] then
        return true, unpack(results, 2, #results)
    end
    return false, results[2]
end

-- ===================================================================
-- 4. SERVICES AND CHARACTER
-- ===================================================================

local Services = {}

local function service(name)
    local ok, value = pcall(function() return game:GetService(name) end)
    if ok then return value end
    return nil
end

Services.Players = service("Players")
Services.ReplicatedStorage = service("ReplicatedStorage")
Services.Workspace = service("Workspace")
Services.RunService = service("RunService")
Services.UserInputService = service("UserInputService")
Services.TeleportService = service("TeleportService")
Services.StarterGui = service("StarterGui")
Services.HttpService = service("HttpService")
Services.Lighting = service("Lighting")

local LocalPlayer = Services.Players and Services.Players.LocalPlayer or nil

local Char = {}

--- Character, humanoid and root part, or nils. Never errors, never yields.
function Char.get()
    if not LocalPlayer then return nil, nil, nil end
    local character = LocalPlayer.Character
    if not character then return nil, nil, nil end
    local ok, humanoid = pcall(function() return character:FindFirstChildOfClass("Humanoid") end)
    local ok2, root = pcall(function() return character:FindFirstChild("HumanoidRootPart") end)
    return character, ok and humanoid or nil, ok2 and root or nil
end

function Char.alive()
    local _, humanoid = Char.get()
    return humanoid ~= nil and humanoid.Health > 0
end

-- ===================================================================
-- 5. LOG
-- A ring buffer the UI reads. Bounded, so a loop that logs every frame
-- cannot grow without end.
-- ===================================================================

local Log = {}
Log.lines = {}
Log.cap = 220

function Log.add(text)
    local stamp = ""
    local ok, clock = pcall(os.date, "%H:%M:%S")
    if ok then stamp = clock .. "  " end
    Log.lines[#Log.lines + 1] = stamp .. tostring(text)
    while #Log.lines > Log.cap do
        table.remove(Log.lines, 1)
    end
end

function Log.tail(count)
    local out = {}
    local from = math.max(1, #Log.lines - (count or 30) + 1)
    for index = from, #Log.lines do
        out[#out + 1] = Log.lines[index]
    end
    return out
end

function Log.clear()
    Log.lines = {}
end

function Log.text(count)
    return table.concat(Log.tail(count), "\n")
end

-- ===================================================================
-- 6. DISCOVERY
-- The part that replaces guesswork. It reads the names out of the
-- session you are in: what remotes exist, and which ones the game
-- actually fires while you play.
-- ===================================================================

local Discover = {}
Discover.live = false
Discover.hooked = false
Discover.calls = {}       -- ordered, unique
Discover.callIndex = {}   -- key -> entry
Discover.callCap = 120
Discover.nodeCap = 6000

local REMOTE_CLASSES = {
    RemoteEvent = true,
    RemoteFunction = true,
    UnreliableRemoteEvent = true,
    BindableEvent = true,
    BindableFunction = true,
}

function Discover.roots()
    local roots = {}
    if Services.ReplicatedStorage then roots[#roots + 1] = Services.ReplicatedStorage end
    if Services.Workspace then roots[#roots + 1] = Services.Workspace end
    if LocalPlayer then roots[#roots + 1] = LocalPlayer end
    local ok, storage = pcall(function() return game:GetService("ReplicatedFirst") end)
    if ok and storage then roots[#roots + 1] = storage end
    return roots
end

--- Every remote-ish object reachable from the roots, by full path.
function Discover.remotes()
    local found = {}
    local seen = {}
    local scanned = 0
    for _, root in ipairs(Discover.roots()) do
        local ok, descendants = pcall(function() return root:GetDescendants() end)
        if ok and descendants then
            for _, item in ipairs(descendants) do
                scanned = scanned + 1
                if scanned > Discover.nodeCap then break end
                local okClass, class = pcall(function() return item.ClassName end)
                if okClass and REMOTE_CLASSES[class] then
                    local path = Util.fullName(item)
                    if not seen[path] then
                        seen[path] = true
                        found[#found + 1] = { path = path, class = class }
                    end
                end
            end
        end
    end
    table.sort(found, function(a, b) return a.path < b.path end)
    return found, scanned
end

--- Class and name of what is directly under an instance, one level deep
--- per step, bounded so a deep map cannot stall the UI.
function Discover.tree(root, maxDepth, maxNodes)
    maxDepth = maxDepth or 2
    maxNodes = maxNodes or 300
    local lines = {}
    local function walk(node, depth, prefix)
        if depth > maxDepth or #lines >= maxNodes then return end
        local ok, children = pcall(function() return node:GetChildren() end)
        if not ok or not children then return end
        for _, child in ipairs(children) do
            if #lines >= maxNodes then return end
            local okClass, class = pcall(function() return child.ClassName end)
            local okName, name = pcall(function() return child.Name end)
            lines[#lines + 1] = string.format("%s%s  [%s]", prefix,
                okName and name or "?", okClass and class or "?")
            walk(child, depth + 1, prefix .. "  ")
        end
    end
    walk(root, 1, "")
    return lines
end

--- Record one observed call. Never errors, never yields: it runs inside
--- the namecall hook, on the game's own thread.
function Discover.record(remote, method, ...)
    local path = Util.fullName(remote)
    local key = path .. "|" .. tostring(method)
    local entry = Discover.callIndex[key]
    if entry then
        entry.count = entry.count + 1
        return entry
    end
    if #Discover.calls >= Discover.callCap then return nil end
    local args = { ... }
    local argCount = select("#", ...)
    entry = {
        path = path,
        method = tostring(method),
        count = 1,
        args = Util.describeArgs(args, argCount),
        argCount = argCount,
        -- the values themselves, so a captured call can be matched
        -- against the mob it was aimed at and turned into a template
        values = args,
    }
    Discover.callIndex[key] = entry
    Discover.calls[#Discover.calls + 1] = entry
    Log.add(string.format("remote %s:%s(%s)", path, entry.method, Util.truncate(entry.args, 90)))
    return entry
end

local originalNamecall

--- Start logging the remotes the game fires.
--- The hook is installed once. `live` is the real switch: turning it off
--- stops the logging whether or not the executor can lift the hook.
function Discover.startLive()
    if Discover.live then return true, "already on" end
    local ok, missing = Env.has("hookmetamethod", "getnamecallmethod")
    if not ok then return false, "executor lacks " .. tostring(missing) end
    Discover.live = true
    if Discover.hooked then return true, "resumed" end

    local wrap = Env.newcclosure or function(fn) return fn end
    local okHook, result = pcall(function()
        return Env.hookmetamethod(game, "__namecall", wrap(function(self, ...)
            if Discover.live then
                local mine = false
                if Env.checkcaller then
                    local okCaller, value = pcall(Env.checkcaller)
                    mine = okCaller and value or false
                end
                if not mine then
                    local okMethod, method = pcall(Env.getnamecallmethod)
                    if okMethod and (method == "FireServer" or method == "InvokeServer") then
                        pcall(Discover.record, self, method, ...)
                    end
                end
            end
            return originalNamecall(self, ...)
        end))
    end)
    if not okHook then
        Discover.live = false
        return false, "hook refused: " .. tostring(result)
    end
    originalNamecall = result
    Discover.hooked = true
    Log.add("live remote log on")
    return true, "on"
end

function Discover.stopLive()
    Discover.live = false
    Log.add("live remote log off")
    return true
end

function Discover.clear()
    Discover.calls = {}
    Discover.callIndex = {}
end

--- Everything found, as text ready to read, copy or save.
function Discover.export()
    local out = { "-- crazyparty dump v" .. VERSION }
    for _, line in ipairs(Env.report()) do out[#out + 1] = "-- " .. line end

    out[#out + 1] = ""
    out[#out + 1] = "-- remotes present in the data model"
    local remotes, scanned = Discover.remotes()
    out[#out + 1] = string.format("-- %d found, %d instances scanned", #remotes, scanned)
    for _, item in ipairs(remotes) do
        out[#out + 1] = string.format("%s  [%s]", item.path, item.class)
    end

    out[#out + 1] = ""
    out[#out + 1] = "-- remotes the game fired while the log was on"
    if #Discover.calls == 0 then
        out[#out + 1] = "-- none seen yet"
    end
    for _, entry in ipairs(Discover.calls) do
        out[#out + 1] = string.format("%s:%s(%s)  x%d",
            entry.path, entry.method, entry.args, entry.count)
    end
    return table.concat(out, "\n")
end

function Discover.copy()
    if not Env.setclipboard then return false, "executor lacks setclipboard" end
    local ok = pcall(Env.setclipboard, Discover.export())
    return ok, ok and "copied" or "clipboard refused"
end

function Discover.save(path)
    if not Env.writefile then return false, "executor lacks writefile" end
    path = path or "crazyparty_dump.txt"
    local ok, err = pcall(Env.writefile, path, Discover.export())
    return ok, ok and ("saved to " .. path) or tostring(err)
end

-- ===================================================================
-- 7. MOVEMENT
-- Humanoid properties and physics only. Works on any place; a game that
-- resets WalkSpeed server-side will pull it back, which the re-apply
-- loop fights and sometimes loses. That is a property of the game, not
-- a bug here.
-- ===================================================================

local Move = {}
Move.connections = {}
Move.flyVertical = 0
Move.flying = false
Move.noclipping = false
Move.infiniteJump = false
Move.flyParts = {}

function Move.applySpeed()
    local _, humanoid = Char.get()
    if humanoid then
        pcall(function() humanoid.WalkSpeed = Config.data.walkSpeed end)
        pcall(function() humanoid.JumpPower = Config.data.jumpPower end)
        pcall(function() humanoid.UseJumpPower = true end)
    end
end

function Move.setWalkSpeed(value)
    Config.data.walkSpeed = tonumber(value) or Config.data.walkSpeed
    Move.applySpeed()
    Log.add("walkspeed " .. tostring(Config.data.walkSpeed))
end

function Move.setJumpPower(value)
    Config.data.jumpPower = tonumber(value) or Config.data.jumpPower
    Move.applySpeed()
    Log.add("jumppower " .. tostring(Config.data.jumpPower))
end

function Move.setNoclip(on)
    Move.noclipping = on and true or false
    Config.data.noclip = Move.noclipping
    Log.add("noclip " .. tostring(Move.noclipping))
end

function Move.noclipStep()
    if not Move.noclipping then return end
    local character = Char.get()
    if not character then return end
    local ok, parts = pcall(function() return character:GetDescendants() end)
    if not ok or not parts then return end
    for _, part in ipairs(parts) do
        local okClass, isPart = pcall(function() return part:IsA("BasePart") end)
        if okClass and isPart then
            pcall(function() part.CanCollide = false end)
        end
    end
end

function Move.setInfiniteJump(on)
    Move.infiniteJump = on and true or false
    Config.data.infiniteJump = Move.infiniteJump
    Log.add("infinite jump " .. tostring(Move.infiniteJump))
end

function Move.onJumpRequest()
    if not Move.infiniteJump then return end
    local _, humanoid = Char.get()
    if humanoid then
        pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end)
    end
end

function Move.setFly(on)
    on = on and true or false
    if on == Move.flying then return end
    Move.flying = on
    if on then
        local _, humanoid, root = Char.get()
        if not root then
            Move.flying = false
            Log.add("fly needs a character")
            return
        end
        local okVel, velocity = pcall(function()
            local body = Instance.new("BodyVelocity")
            body.Name = "cpFlyVelocity"
            body.MaxForce = Vector3.new(1e5, 1e5, 1e5)
            body.Velocity = Vector3.new(0, 0, 0)
            body.Parent = root
            return body
        end)
        local okGyro, gyro = pcall(function()
            local body = Instance.new("BodyGyro")
            body.Name = "cpFlyGyro"
            body.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
            body.P = 9000
            body.CFrame = root.CFrame
            body.Parent = root
            return body
        end)
        Move.flyParts = { velocity = okVel and velocity or nil, gyro = okGyro and gyro or nil }
        if humanoid then
            pcall(function() humanoid.PlatformStand = true end)
        end
        Log.add("fly on")
    else
        for _, body in pairs(Move.flyParts) do
            pcall(function() body:Destroy() end)
        end
        Move.flyParts = {}
        local _, humanoid = Char.get()
        if humanoid then
            pcall(function() humanoid.PlatformStand = false end)
        end
        Log.add("fly off")
    end
end

--- One frame of flight. Direction comes from the humanoid's own move
--- vector, so the mobile thumbstick drives it with no extra input path.
function Move.flyStep()
    if not Move.flying then return end
    local _, humanoid, root = Char.get()
    local velocity = Move.flyParts.velocity
    local gyro = Move.flyParts.gyro
    if not (humanoid and root and velocity) then return end
    local camera = nil
    pcall(function() camera = workspace.CurrentCamera end)
    local direction = humanoid.MoveDirection
    local speed = Config.data.flySpeed
    local horizontal = direction * speed
    local vertical = Vector3.new(0, Move.flyVertical * speed, 0)
    pcall(function() velocity.Velocity = horizontal + vertical end)
    if gyro and camera then
        pcall(function() gyro.CFrame = camera.CFrame end)
    end
end

function Move.rootCFrame()
    local _, _, root = Char.get()
    if not root then return nil end
    return root.CFrame
end

function Move.teleportTo(cframe)
    local _, _, root = Char.get()
    if not root or not cframe then return false, "no character" end
    local ok = pcall(function() root.CFrame = cframe end)
    return ok, ok and "moved" or "refused"
end

function Move.saveWaypoint(name)
    local cframe = Move.rootCFrame()
    if not cframe then return false, "no character" end
    name = (name and name ~= "" and name) or ("point " .. tostring(#Config.data.waypoints + 1))
    local components = { pcall(function() return cframe:GetComponents() end) }
    if not components[1] then return false, "no position" end
    Config.data.waypoints[#Config.data.waypoints + 1] = {
        name = name,
        components = { unpack(components, 2, #components) },
    }
    Log.add("saved waypoint " .. name)
    return true, name
end

function Move.gotoWaypoint(index)
    local point = Config.data.waypoints[index]
    if not point then return false, "no such waypoint" end
    local ok, cframe = pcall(function() return CFrame.new(unpack(point.components)) end)
    if not ok then return false, "bad waypoint" end
    return Move.teleportTo(cframe)
end

function Move.deleteWaypoint(index)
    if not Config.data.waypoints[index] then return false end
    table.remove(Config.data.waypoints, index)
    return true
end

-- ===================================================================
-- 8. WORLD
-- Touching parts, firing prompts, drawing ESP. The mechanisms are
-- engine-side; the names they act on are yours and start UNSET, so
-- nothing here touches anything until you say what to look for.
-- ===================================================================

local World = {}
World.collecting = false
World.prompting = false
World.espOn = false
World.highlights = {}
World.touchCapPerPass = 40

function World.collectOnce()
    if #Config.missing("collect") > 0 then return 0 end
    local _, _, root = Char.get()
    if not root then return 0 end
    local ok, items = pcall(function() return Services.Workspace:GetDescendants() end)
    if not ok or not items then return 0 end
    local radius = Config.data.collectRadius
    local touched = 0
    for _, item in ipairs(items) do
        if touched >= World.touchCapPerPass then break end
        local okPart, isPart = pcall(function() return item:IsA("BasePart") end)
        if okPart and isPart and Util.matches(item.Name, Config.data.collectPattern) then
            local okDist, distance = pcall(function()
                return (item.Position - root.Position).Magnitude
            end)
            if okDist and (radius <= 0 or distance <= radius) then
                local fired = pcall(function()
                    Env.firetouchinterest(root, item, 0)
                    Env.firetouchinterest(root, item, 1)
                end)
                if fired then touched = touched + 1 end
            end
        end
    end
    return touched
end

function World.setCollect(on)
    World.collecting = on and true or false
    Log.add("collect " .. tostring(World.collecting))
end

function World.promptsOnce()
    if #Config.missing("prompts") > 0 then return 0 end
    local ok, items = pcall(function() return Services.Workspace:GetDescendants() end)
    if not ok or not items then return 0 end
    local fired = 0
    for _, item in ipairs(items) do
        if fired >= World.touchCapPerPass then break end
        local okClass, isPrompt = pcall(function() return item:IsA("ProximityPrompt") end)
        if okClass and isPrompt then
            local ownerName = ""
            pcall(function() ownerName = item.Parent and item.Parent.Name or "" end)
            if Util.matches(ownerName, Config.data.promptPattern)
                or Util.matches(item.Name, Config.data.promptPattern) then
                if pcall(Env.fireproximityprompt, item) then fired = fired + 1 end
            end
        end
    end
    return fired
end

function World.setPrompts(on)
    World.prompting = on and true or false
    Log.add("prompts " .. tostring(World.prompting))
end

local function clearHighlight(player)
    local entry = World.highlights[player]
    if entry then
        pcall(function() entry:Destroy() end)
        World.highlights[player] = nil
    end
end

function World.clearEsp()
    for player in pairs(World.highlights) do
        clearHighlight(player)
    end
    World.highlights = {}
end

function World.setEsp(on)
    World.espOn = on and true or false
    Config.data.espEnabled = World.espOn
    if not World.espOn then World.clearEsp() end
    Log.add("esp " .. tostring(World.espOn))
end

--- True when this player should be outlined right now.
--- Pure given its inputs, so the rule is checkable on its own.
function World.shouldHighlight(player, localPlayer, distance)
    if player == localPlayer then return false end
    if Config.data.espTeamCheck and localPlayer then
        if player.Team ~= nil and player.Team == localPlayer.Team then return false end
    end
    local limit = Config.data.espMaxDistance
    if limit and limit > 0 and distance and distance > limit then return false end
    return true
end

function World.espStep()
    if not World.espOn then return end
    if not Services.Players then return end
    local _, _, root = Char.get()
    local okPlayers, players = pcall(function() return Services.Players:GetPlayers() end)
    if not okPlayers or not players then return end
    for _, player in ipairs(players) do
        local character = player.Character
        local distance = nil
        if root and character then
            local okRoot, other = pcall(function() return character:FindFirstChild("HumanoidRootPart") end)
            if okRoot and other then
                local okDist, value = pcall(function()
                    return (other.Position - root.Position).Magnitude
                end)
                if okDist then distance = value end
            end
        end
        if character and World.shouldHighlight(player, LocalPlayer, distance) then
            local entry = World.highlights[player]
            if not entry or not entry.Parent then
                local okNew, highlight = pcall(function()
                    local item = Instance.new("Highlight")
                    item.Name = "cpEsp"
                    item.FillTransparency = 0.6
                    item.OutlineTransparency = 0
                    item.Adornee = character
                    item.Parent = character
                    return item
                end)
                if okNew then World.highlights[player] = highlight end
            else
                pcall(function() entry.Adornee = character end)
            end
        else
            clearHighlight(player)
        end
    end
end

-- ===================================================================
-- 9. REMOTES
-- Fires a remote you captured yourself. The path and the arguments come
-- out of the DUMP tab; nothing is filled in here.
-- ===================================================================

local Remotes = {}
Remotes.firing = false
Remotes.lastFire = 0

--- Walk a dotted path from the data model root. Returns nil rather than
--- erroring on anything missing, so a stale path disables the feature
--- instead of breaking the loop.
function Remotes.resolve(path)
    if type(path) ~= "string" or path == "" then return nil end
    local parts = Util.split(path, ".")
    local node = game
    for index, piece in ipairs(parts) do
        if index == 1 then
            local ok, service = pcall(function() return game:GetService(piece) end)
            if ok and service then
                node = service
            else
                local okChild, child = pcall(function() return game:FindFirstChild(piece) end)
                if not okChild or not child then return nil end
                node = child
            end
        else
            local ok, child = pcall(function() return node:FindFirstChild(piece) end)
            if not ok or not child then return nil end
            node = child
        end
    end
    return node
end

--- Turn a typed line into a list of arguments.
--- Numbers, true/false and nil are converted; everything else stays a
--- string. Quotes around a value keep it a string.
function Remotes.parseArgs(text)
    local out = {}
    if text == nil or text == "" then return out end
    for _, piece in ipairs(Util.split(text, ",")) do
        local trimmed = string.match(piece, "^%s*(.-)%s*$")
        local quoted = string.match(trimmed, '^"(.*)"$') or string.match(trimmed, "^'(.*)'$")
        if quoted ~= nil then
            out[#out + 1] = quoted
        elseif trimmed == "true" then
            out[#out + 1] = true
        elseif trimmed == "false" then
            out[#out + 1] = false
        elseif trimmed == "nil" then
            out[#out + 1] = nil
        elseif tonumber(trimmed) ~= nil then
            out[#out + 1] = tonumber(trimmed)
        else
            out[#out + 1] = trimmed
        end
    end
    return out
end

function Remotes.fireOnce()
    local path = Config.data.farmRemote
    local remote = Remotes.resolve(path)
    if not remote then return false, "path not found: " .. tostring(path) end
    local args = Config.data.farmArgs or {}
    local ok, err
    if Config.data.farmIsFunction then
        ok, err = pcall(function() return remote:InvokeServer(unpack(args)) end)
    else
        ok, err = pcall(function() return remote:FireServer(unpack(args)) end)
    end
    if not ok then return false, tostring(err) end
    return true, "fired"
end

function Remotes.setFiring(on)
    Remotes.firing = on and true or false
    Log.add("remote loop " .. tostring(Remotes.firing))
end

-- ===================================================================
-- 10. SERVER
-- ===================================================================

local Server = {}
Server.antiAfkConnection = nil

function Server.setAntiAfk(on)
    Config.data.antiAfk = on and true or false
    Log.add("anti-afk " .. tostring(Config.data.antiAfk))
end

function Server.rejoin()
    if not (Services.TeleportService and LocalPlayer) then return false, "no teleport service" end
    local ok = pcall(function()
        Services.TeleportService:Teleport(game.PlaceId, LocalPlayer)
    end)
    return ok, ok and "rejoining" or "refused"
end

--- Choose a server from Roblox's public list: not the one we are in, and
--- with room to spare. Pure, so the choice is checkable without a device.
function Server.pickFromList(payload, currentJobId)
    if type(payload) ~= "table" or type(payload.data) ~= "table" then
        return nil, "no server list"
    end
    local best = nil
    for _, entry in ipairs(payload.data) do
        local id = entry.id
        local playing = tonumber(entry.playing) or 0
        local capacity = tonumber(entry.maxPlayers) or 0
        if type(id) == "string" and id ~= currentJobId and capacity > 0 and playing < capacity then
            if best == nil or playing > best.playing then
                best = { id = id, playing = playing, maxPlayers = capacity }
            end
        end
    end
    if not best then return nil, "no server with room" end
    return best
end

function Server.hop()
    if not Env.request then return false, "executor lacks request" end
    if not (Services.HttpService and Services.TeleportService and LocalPlayer) then
        return false, "services missing"
    end
    local placeId = game.PlaceId
    local url = string.format(
        "https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Asc&limit=100",
        tostring(placeId))
    local okReq, response = pcall(Env.request, { Url = url, Method = "GET" })
    if not okReq or type(response) ~= "table" or not response.Body then
        return false, "server list request failed"
    end
    local okJson, payload = pcall(function()
        return Services.HttpService:JSONDecode(response.Body)
    end)
    if not okJson then return false, "server list did not parse" end
    local pick, why = Server.pickFromList(payload, game.JobId)
    if not pick then return false, why end
    local okHop = pcall(function()
        Services.TeleportService:TeleportToPlaceInstance(placeId, pick.id, LocalPlayer)
    end)
    return okHop, okHop and ("hopping to " .. pick.id) or "teleport refused"
end

--- Keep the script running across a teleport, where the executor allows it.
function Server.queueAcrossTeleport(source)
    if not Env.queueonteleport then return false, "executor lacks queue_on_teleport" end
    local ok = pcall(Env.queueonteleport, source)
    return ok, ok and "queued" or "refused"
end

-- ===================================================================
-- 11. MOBS
-- Auto-attack against the non-player characters in the place.
--
-- What it will not do, by construction rather than by setting: every
-- model that belongs to a Player is removed from the candidate list
-- before anything else is considered, using the engine's own
-- Players:GetPlayerFromCharacter, with the player list as a second
-- check. There is no option that turns that off and no code path that
-- reaches a Player's character. So this holds whether or not the place
-- allows hitting people.
--
-- How damage is actually dealt is a property of the place: either the
-- client reports a hit over a remote, or a weapon hitbox touches the
-- target. Both mechanisms are written out; the remote path, its
-- argument shape and the hitbox name are UNSET until the DUMP tab
-- shows you the real ones.
-- ===================================================================

local Mobs = {}
Mobs.running = false
Mobs.cache = {}
Mobs.cacheAt = -1
Mobs.cachePeriod = 2.0
-- A Roblox map runs past 4000 instances easily, and a scan that stops
-- early finds no mobs while looking exactly like a map with no mobs.
Mobs.nodeCap = 20000
Mobs.lastScan = { scanned = 0, humanoids = 0, players = 0, noRoot = 0, mobs = 0, capped = false }
Mobs.lastSwing = 0
Mobs.swings = 0
Mobs.lastCount = 0
Mobs.hitboxOriginal = nil

--- Every character that belongs to somebody, as a set keyed by model.
function Mobs.playerCharacters()
    local set = {}
    if not Services.Players then return set end
    local ok, players = pcall(function() return Services.Players:GetPlayers() end)
    if not ok or not players then return set end
    for _, player in ipairs(players) do
        local character = nil
        pcall(function() character = player.Character end)
        if character then set[character] = true end
    end
    return set
end

--- True when this model is somebody's character. Pure given the set, and
--- it asks the engine as well when it can, because a character that has
--- just respawned can be ahead of the player list.
function Mobs.isPlayerCharacter(model, playerSet)
    if model == nil then return true end
    if playerSet and playerSet[model] then return true end
    if Services.Players then
        local ok, player = pcall(function()
            return Services.Players:GetPlayerFromCharacter(model)
        end)
        if ok and player ~= nil then return true end
    end
    return false
end

--- The part of a model to aim at and touch. The usual names first, then
--- whatever the model actually has: a custom rig names its parts what it
--- likes, and a mob with no match used to be dropped without a word.
function Mobs.rootOf(model)
    local names = { "HumanoidRootPart", "Torso", "UpperTorso", "Head" }
    for _, name in ipairs(names) do
        local found = nil
        pcall(function() found = model:FindFirstChild(name) end)
        if found then
            local okPart, isPart = pcall(function() return found:IsA("BasePart") end)
            if okPart and isPart then return found end
        end
    end
    local primary = nil
    pcall(function() primary = model.PrimaryPart end)
    if primary then return primary end
    local ok, children = pcall(function() return model:GetDescendants() end)
    if ok and children then
        for _, child in ipairs(children) do
            local okPart, isPart = pcall(function() return child:IsA("BasePart") end)
            if okPart and isPart then return child end
        end
    end
    return nil
end

--- Models in the workspace with a Humanoid that nobody is playing.
--- Rebuilt on its own slow timer, because walking the whole workspace
--- every attack period is not something a phone should be asked to do.
function Mobs.gather(force)
    local clock = 0
    local okClock, value = pcall(os.clock)
    if okClock then clock = value end
    if not force and Mobs.cacheAt >= 0 and (clock - Mobs.cacheAt) < Mobs.cachePeriod then
        return Mobs.cache
    end
    Mobs.cacheAt = clock

    local out = {}
    if not Services.Workspace then
        Mobs.cache = out
        return out
    end
    local playerSet = Mobs.playerCharacters()
    local myCharacter = Char.get()

    local ok, items = pcall(function() return Services.Workspace:GetDescendants() end)
    if not ok or not items then
        Mobs.cache = out
        return out
    end

    local stats = { scanned = 0, humanoids = 0, players = 0, noRoot = 0, mobs = 0, capped = false }
    for _, item in ipairs(items) do
        stats.scanned = stats.scanned + 1
        if stats.scanned > Mobs.nodeCap then
            stats.capped = true
            break
        end
        local okClass, isHumanoid = pcall(function() return item:IsA("Humanoid") end)
        if okClass and isHumanoid then
            stats.humanoids = stats.humanoids + 1
            local model = nil
            pcall(function() model = item.Parent end)
            if model == nil then
                -- nothing to aim at
            elseif model == myCharacter or Mobs.isPlayerCharacter(model, playerSet) then
                stats.players = stats.players + 1
            else
                local root = Mobs.rootOf(model)
                local name = "?"
                pcall(function() name = model.Name end)
                if not root then
                    stats.noRoot = stats.noRoot + 1
                end
                stats.mobs = stats.mobs + 1
                out[#out + 1] = { model = model, humanoid = item, root = root, name = name }
            end
        end
    end
    Mobs.lastScan = stats
    Mobs.cache = out
    return out
end

--- Walk the whole attack once and say what happened at each step. This
--- is the answer to "it does not work": every stage that can quietly
--- produce nothing reports its own number.
function Mobs.diagnose()
    local lines = {}
    local function add(text) lines[#lines + 1] = text end

    local gaps = Config.missing("mobs")
    add("방식: " .. tostring(Config.data.mobMode))
    add(#gaps == 0 and "설정: 준비됨" or ("설정 부족: " .. table.concat(gaps, ", ")))

    local character, humanoid, root = Char.get()
    add("내 캐릭터: " .. (character and "있음" or "없음")
        .. " / 루트: " .. (root and "있음" or "없음"))
    if not root then
        add("캐릭터가 없으면 아무것도 못 한다. 리스폰하고 다시 눌러라.")
        return lines
    end

    local entries = Mobs.gather(true)
    local stats = Mobs.lastScan
    add(string.format("워크스페이스 인스턴스 %d개 검사%s",
        stats.scanned, stats.capped and " (상한에서 잘림!)" or ""))
    add(string.format("Humanoid %d개 발견 → 플레이어 %d 제외 → 몹 %d",
        stats.humanoids, stats.players, stats.mobs))
    if stats.noRoot > 0 then
        add(string.format("그중 %d마리는 닿을 부품이 없다", stats.noRoot))
    end
    if stats.humanoids == 0 then
        add("Humanoid 가 하나도 없다. 이 게임의 몹은 Humanoid 를 안 쓰는 구조다.")
        add("덤프 탭 → 트리 로 몹이 뭘로 되어 있는지 보고 알려줘라.")
        return lines
    end
    if #entries == 0 then
        add("몹으로 분류된 게 없다.")
        return lines
    end

    local origin = nil
    pcall(function() origin = root.Position end)
    local targets = Mobs.selectTargets(entries, Config.data, origin)
    add(string.format("사거리 %d 안: %d마리", Config.data.mobRadius, #targets))
    if #targets == 0 then
        local nearest = nil
        for _, entry in ipairs(entries) do
            if entry.root then
                local okDist, value = pcall(function()
                    return (entry.root.Position - origin).Magnitude
                end)
                if okDist and (nearest == nil or value < nearest) then nearest = value end
            end
        end
        if nearest then
            add(string.format("제일 가까운 몹이 %.0f 떨어져 있다. 사거리를 그 위로 올려라.", nearest))
        else
            add("거리를 잴 수 있는 몹이 없다.")
        end
        return lines
    end

    add("가장 가까운 대상: " .. tostring(targets[1].name)
        .. string.format(" (%.0f)", targets[1].distance))

    if Config.data.mobMode == "tool" then
        local tool, why = Mobs.equipTool()
        if not tool then
            add("무기를 못 찾았다: " .. tostring(why))
            add("가방에 Tool 이 없다면 이 게임은 Tool 방식이 아니다. 방식을 바꿔봐라.")
            return lines
        end
        add("무기: " .. tostring(tool.Name))
        local handle = Mobs.toolHandle(tool)
        add("때릴 부품: " .. (handle and tostring(handle.Name) or "없음"))
    end

    local ok, why = Mobs.swing(targets[1])
    add("한 대 휘두른 결과: " .. (ok and "나감" or ("실패 - " .. tostring(why))))
    if ok then
        add("나갔는데 체력이 안 줄면 순서대로 시도해라:")
        add("1) 「내 공격 배우기」 - 원격 방식이면 이것 하나로 끝난다")
        add("2) 「휘두름 간격」을 200~300 으로 올리기 - 서버 판정이 늦는 경우")
        add("3) 「붙어서 때리기」 - 서버가 거리를 검사하는 경우 (너를 움직인다)")
        if Config.data.mobKeepAway and Config.data.mobCloseIn then
            add("   (떨어져 있기와 붙어서 때리기가 둘 다 켜져 있다. 붙기가 이긴다)")
        end
        add("4) 「히트박스 크기」 올리기 - 닿는 범위는 넓어지지만 무기가 커 보인다")
    end
    return lines
end

--- Which of those to hit this pass: alive, named right, in range,
--- nearest first, capped. Pure, so the rule is checkable on its own.
function Mobs.selectTargets(entries, data, origin)
    local chosen = {}
    for _, entry in ipairs(entries) do
        local keep = true
        if data.mobAliveOnly then
            local health = nil
            pcall(function() health = entry.humanoid.Health end)
            if health ~= nil and health <= 0 then keep = false end
        end
        if keep and data.mobNameFilter and data.mobNameFilter ~= "" then
            keep = Util.matches(entry.name, data.mobNameFilter)
        end
        local distance = nil
        if keep and origin and entry.root then
            local okDist, value = pcall(function()
                return (entry.root.Position - origin).Magnitude
            end)
            if okDist then
                distance = value
                if data.mobRadius > 0 and value > data.mobRadius then keep = false end
            else
                keep = false
            end
        elseif keep and origin then
            keep = false
        end
        if keep then
            chosen[#chosen + 1] = {
                model = entry.model,
                humanoid = entry.humanoid,
                root = entry.root,
                name = entry.name,
                distance = distance or 0,
            }
        end
    end
    table.sort(chosen, function(a, b) return a.distance < b.distance end)
    local limit = math.max(1, data.mobMaxTargets or 1)
    while #chosen > limit do
        table.remove(chosen)
    end
    return chosen
end

--- Replace the $TARGET tokens in a captured argument list.
--- Anything that is not a token is passed through untouched, so a call
--- that also takes a weapon id or a damage number keeps it.
function Mobs.buildArgs(template, target)
    local out = {}
    for index, value in ipairs(template or {}) do
        if value == "$TARGET_CHAR" then
            out[index] = target.model
        elseif value == "$TARGET_HUM" then
            out[index] = target.humanoid
        elseif value == "$TARGET_ROOT" then
            out[index] = target.root
        elseif value == "$TARGET_NAME" then
            out[index] = target.name
        else
            out[index] = value
        end
    end
    return out
end

Mobs.TOKENS = { "$TARGET_CHAR", "$TARGET_HUM", "$TARGET_ROOT", "$TARGET_NAME" }

--- True when the template has at least one token, which is what makes
--- it a per-target call rather than the same call over and over.
function Mobs.templateHasToken(template)
    for _, value in ipairs(template or {}) do
        for _, token in ipairs(Mobs.TOKENS) do
            if value == token then return true end
        end
    end
    return false
end

function Mobs.swingRemote(target)
    local remote = Remotes.resolve(Config.data.mobRemote)
    if not remote then return false, "path not found: " .. tostring(Config.data.mobRemote) end
    local args = Mobs.buildArgs(Config.data.mobArgs, target)
    local ok, err
    if Config.data.mobIsFunction then
        ok, err = pcall(function() return remote:InvokeServer(unpack(args, 1, #args)) end)
    else
        ok, err = pcall(function() return remote:FireServer(unpack(args, 1, #args)) end)
    end
    if not ok then return false, tostring(err) end
    return true
end

--- The weapon part the touch mode fires through, or nil.
function Mobs.findHitbox()
    local character = Char.get()
    if not character then return nil end
    local ok, parts = pcall(function() return character:GetDescendants() end)
    if not ok or not parts then return nil end
    for _, part in ipairs(parts) do
        local okPart, isPart = pcall(function() return part:IsA("BasePart") end)
        if okPart and isPart and Util.matches(part.Name, Config.data.mobHitbox) then
            return part
        end
    end
    return nil
end

--- The part that does the hitting right now: the held tool's handle in
--- tool mode, the named part otherwise.
function Mobs.currentHitbox()
    if Config.data.mobMode == "tool" then
        local tool = Mobs.heldTool()
        if not tool then return nil end
        return Mobs.toolHandle(tool)
    end
    return Mobs.findHitbox()
end

--- Grow the weapon part so a touch reaches further, remembering what it
--- was. Reaching further is how you hit what is around you without
--- being moved to it, so this applies in tool mode too, and follows the
--- weapon when you change it.
function Mobs.expandHitbox()
    local size = Config.data.mobHitboxExpand
    if not size or size <= 0 then
        Mobs.restoreHitbox()
        return false, "off"
    end
    local hitbox = Mobs.currentHitbox()
    local saved = Mobs.hitboxOriginal
    if saved and saved.part == hitbox then return true, "already expanded" end
    if saved then Mobs.restoreHitbox() end
    if not hitbox then
        return false, "hitbox not found: " .. tostring(
            Config.data.mobMode == "tool" and "held tool" or Config.data.mobHitbox)
    end
    local okRead, original, wasCollide = pcall(function()
        return hitbox.Size, hitbox.CanCollide
    end)
    if not okRead then return false, "could not read the hitbox" end
    Mobs.hitboxOriginal = { part = hitbox, size = original, canCollide = wasCollide }
    local okWrite = pcall(function()
        hitbox.Size = Vector3.new(size, size, size)
        hitbox.CanCollide = false
    end)
    if not okWrite then
        Mobs.hitboxOriginal = nil
        return false, "the hitbox would not resize"
    end
    Log.add("hitbox grown to " .. tostring(size))
    return true
end

--- Put it back. Safe to call when nothing was changed.
function Mobs.restoreHitbox()
    local saved = Mobs.hitboxOriginal
    Mobs.hitboxOriginal = nil
    if not saved or not saved.part then return false end
    pcall(function()
        saved.part.Size = saved.size
        saved.part.CanCollide = saved.canCollide
    end)
    Log.add("hitbox restored")
    return true
end

--- Where to sit relative to a mob: [standoff] studs away on the side we
--- are already on, [height] studs up. Pure, so the geometry is
--- checkable without a game.
function Mobs.perchPosition(targetPos, currentPos, height, standoff)
    local dx = currentPos.X - targetPos.X
    local dz = currentPos.Z - targetPos.Z
    local flat = math.sqrt(dx * dx + dz * dz)
    if flat < 0.001 then
        dx, dz, flat = 1, 0, 1
    end
    local scale = (standoff or 0) / flat
    return Vector3.new(
        targetPos.X + dx * scale,
        targetPos.Y + (height or 0),
        targetPos.Z + dz * scale
    )
end

--- Hold the character off the ground and away from the nearest mob.
--- This is where you stand, nothing more: it does not stop damage that
--- reaches across the gap.
function Mobs.keepAway(target)
    if not Config.data.mobKeepAway or not target or not target.root then return false end
    local _, _, root = Char.get()
    if not root then return false end
    local ok = pcall(function()
        local wanted = Mobs.perchPosition(
            target.root.Position, root.Position,
            Config.data.mobHoverHeight, Config.data.mobStandoff)
        root.CFrame = CFrame.new(wanted.X, wanted.Y, wanted.Z)
    end)
    return ok
end

-- ---- tool mode -----------------------------------------------------
-- Tool, Handle, Humanoid:EquipTool and Tool:Activate are engine
-- conventions, not anything specific to one place: a Tool's main part is
-- named Handle, and Activate is what a click does. So this path needs no
-- name out of your game to work, and falls back to the Tool's first part
-- when it has no Handle.

--- The Tool being held, or nil.
function Mobs.heldTool()
    local character = Char.get()
    if not character then return nil end
    local ok, children = pcall(function() return character:GetChildren() end)
    if not ok or not children then return nil end
    for _, child in ipairs(children) do
        local okClass, isTool = pcall(function() return child:IsA("Tool") end)
        if okClass and isTool then
            if not Config.data.mobToolName or Util.matches(child.Name, Config.data.mobToolName) then
                return child
            end
        end
    end
    return nil
end

--- Hold a Tool: the one already out, else one from the backpack.
function Mobs.equipTool()
    local held = Mobs.heldTool()
    if held then return held end
    if not LocalPlayer then return nil, "no player" end
    local _, humanoid = Char.get()
    if not humanoid then return nil, "no character" end
    local backpack = nil
    pcall(function() backpack = LocalPlayer:FindFirstChildOfClass("Backpack") end)
    if not backpack then return nil, "no backpack" end
    local ok, children = pcall(function() return backpack:GetChildren() end)
    if not ok or not children then return nil, "backpack unreadable" end
    for _, child in ipairs(children) do
        local okClass, isTool = pcall(function() return child:IsA("Tool") end)
        if okClass and isTool then
            if not Config.data.mobToolName or Util.matches(child.Name, Config.data.mobToolName) then
                local okEquip = pcall(function() humanoid:EquipTool(child) end)
                if okEquip then return Mobs.heldTool() or child end
            end
        end
    end
    return nil, "no tool found"
end

--- The part a Tool hits with: Handle by convention, else its first part.
function Mobs.toolHandle(tool)
    if not tool then return nil end
    local handle = nil
    pcall(function() handle = tool:FindFirstChild("Handle") end)
    if handle then return handle end
    local ok, parts = pcall(function() return tool:GetDescendants() end)
    if ok and parts then
        for _, part in ipairs(parts) do
            local okPart, isPart = pcall(function() return part:IsA("BasePart") end)
            if okPart and isPart then return part end
        end
    end
    return nil
end

--- Press a part against another and let go.
function Mobs.touchPair(a, b)
    if not (a and b) then return false end
    return pcall(function()
        Env.firetouchinterest(a, b, 0)
        Env.firetouchinterest(a, b, 1)
    end)
end

--- Stand next to the target for the swing. Only for a place where the
--- server checks the distance itself: it moves you, so it is off by
--- default and, when on, runs once per pass against the nearest mob -
--- never once per target, which dragged you between every mob in range.
function Mobs.closeIn(target)
    if not Config.data.mobCloseIn or not target or not target.root then return false end
    local _, _, root = Char.get()
    if not root then return false end
    return pcall(function()
        local spot = Mobs.perchPosition(
            target.root.Position, root.Position, 0, Config.data.mobCloseInOffset)
        root.CFrame = CFrame.new(spot.X, spot.Y, spot.Z)
    end)
end

--- Swing the held tool and put its handle against the target.
---
--- The touch goes out immediately and then again across the next few
--- frames. Activate() and the touch take separate trips to the server,
--- so a weapon that only damages while its swing flag is up will miss a
--- touch that lands first; repeating covers that window without
--- blocking the run loop.
function Mobs.swingTool(target)
    if not Env.firetouchinterest then return false, "executor lacks firetouchinterest" end
    local tool, why = Mobs.equipTool()
    if not tool then return false, why or "no tool" end
    local handle = Mobs.toolHandle(tool)
    if not handle then return false, "tool has no part to hit with" end
    if not target.root then return false, "target has no part to touch" end

    -- Size is applied here, not only at start, so it follows a weapon
    -- change and comes back when you set it to 0.
    pcall(Mobs.expandHitbox)
    pcall(function() tool:Activate() end)
    local fired = Mobs.touchPair(handle, target.root)

    local repeats = math.max(0, Config.data.mobTouchRepeat or 0)
    local gap = math.max(0, Config.data.mobSwingDelayMs or 0) / 1000
    if repeats > 0 and gap > 0 and task and task.delay then
        for index = 1, repeats do
            pcall(function()
                task.delay(gap * index, function()
                    -- the mob may be dead or gone by now
                    local alive = false
                    pcall(function() alive = target.root.Parent ~= nil end)
                    if alive then Mobs.touchPair(handle, target.root) end
                end)
            end)
        end
    end

    if fired then return true end
    return false, "touch refused"
end

function Mobs.swingTouch(target)
    if not Env.firetouchinterest then return false, "executor lacks firetouchinterest" end
    local hitbox = Mobs.findHitbox()
    if not hitbox then return false, "hitbox not found: " .. tostring(Config.data.mobHitbox) end
    if not target.root then return false, "target has no part to touch" end
    local fired = pcall(function()
        Env.firetouchinterest(hitbox, target.root, 0)
        Env.firetouchinterest(hitbox, target.root, 1)
    end)
    if fired then return true end
    return false, "touch refused"
end

function Mobs.swing(target)
    local mode = Config.data.mobMode
    if mode == "tool" then
        return Mobs.swingTool(target)
    elseif mode == "touch" then
        return Mobs.swingTouch(target)
    end
    return Mobs.swingRemote(target)
end

function Mobs.faceTarget(target)
    if not Config.data.mobFaceTarget or not target.root then return end
    local _, _, root = Char.get()
    if not root then return end
    pcall(function()
        root.CFrame = CFrame.new(root.Position, target.root.Position)
    end)
end

--- One pass. Returns how many targets were swung at.
function Mobs.tick()
    if #Config.missing("mobs") > 0 then return 0 end
    local _, _, root = Char.get()
    if not root then return 0 end
    local origin = nil
    pcall(function() origin = root.Position end)
    if not origin then return 0 end

    local targets = Mobs.selectTargets(Mobs.gather(), Config.data, origin)
    Mobs.lastCount = #targets
    if #targets == 0 then return 0 end

    -- Once per pass, against the nearest mob only. Moving per target
    -- walked the character around every mob in range, which is not what
    -- "hit what is near me" means. Closing in and keeping away pull in
    -- opposite directions, so the swing wins.
    if Config.data.mobCloseIn then
        Mobs.closeIn(targets[1])
    else
        Mobs.keepAway(targets[1])
    end
    Mobs.faceTarget(targets[1])
    local hit = 0
    for _, target in ipairs(targets) do
        local ok, why = Mobs.swing(target)
        if ok then
            hit = hit + 1
        else
            Mobs.setRunning(false)
            Log.add("mob attack stopped: " .. tostring(why))
            return hit
        end
    end
    Mobs.swings = Mobs.swings + hit
    return hit
end

-- ---- learning the game's own attack ---------------------------------
-- Everything above needs a remote path and an argument shape, and
-- reading those off the dump by hand is six steps. This does it in one:
-- watch what the game fires while you hit a mob yourself, then work out
-- which argument was the mob and write the template.

Mobs.learning = false
Mobs.learnUntil = 0
Mobs.learnSnapshot = nil

--- Which $TARGET token, if any, this value stands for.
function Mobs.matchToken(value, entries)
    if value == nil then return nil end
    for _, entry in ipairs(entries or {}) do
        if value == entry.humanoid then return "$TARGET_HUM" end
        if value == entry.model then return "$TARGET_CHAR" end
        if entry.root ~= nil and value == entry.root then return "$TARGET_ROOT" end
        if type(value) == "string" and value == entry.name then return "$TARGET_NAME" end
    end
    return nil
end

--- Turn one captured call into a template. Returns the template and how
--- many arguments were recognised as the target.
function Mobs.templateFrom(entry, entries)
    local template = {}
    local matched = 0
    for index = 1, (entry.argCount or 0) do
        local value = entry.values and entry.values[index]
        local token = Mobs.matchToken(value, entries)
        if token then
            template[index] = token
            matched = matched + 1
        else
            local kind = typeof(value)
            if kind == "number" or kind == "string" or kind == "boolean" then
                template[index] = value
            else
                -- something this script cannot reproduce; keep the slot
                -- so the shape stays right and say so afterwards
                template[index] = tostring(value)
            end
        end
    end
    return template, matched
end

--- Pick the call most likely to be the attack: one that names a mob.
function Mobs.pickLearned(calls, entries)
    local fallback = nil
    for _, entry in ipairs(calls) do
        local _, matched = Mobs.templateFrom(entry, entries)
        if matched > 0 then return entry, matched end
        fallback = fallback or entry
    end
    return fallback, 0
end

function Mobs.learnStart(seconds)
    local ok, missing = Env.has("hookmetamethod", "getnamecallmethod")
    if not ok then
        return false, "이 실행기로는 못 배운다 (" .. tostring(missing) .. " 없음)"
    end
    if Mobs.learning then return false, "이미 보고 있다" end
    Discover.clear()
    local started, why = Discover.startLive()
    if not started then return false, tostring(why) end
    Mobs.learning = true
    Mobs.learnSnapshot = Mobs.gather(true)
    local window = seconds or 10
    if task and task.delay then
        task.delay(window, function() pcall(Mobs.learnFinish) end)
    end
    return true, string.format("보고 있다. 지금 몹을 직접 한 대 때려라 (%d초)", window)
end

function Mobs.learnFinish()
    if not Mobs.learning then return false, "보고 있지 않았다" end
    Mobs.learning = false
    Discover.stopLive()

    local entries = Mobs.gather(true)
    for _, entry in ipairs(Mobs.learnSnapshot or {}) do
        entries[#entries + 1] = entry
    end
    Mobs.learnSnapshot = nil

    if #Discover.calls == 0 then
        Log.add("아무 원격도 안 찍혔다. 정말 때렸나? 아니면 이 게임은 원격을 안 쓴다.")
        return false, "기록된 호출 없음"
    end

    local entry, matched = Mobs.pickLearned(Discover.calls, entries)
    if not entry then return false, "쓸 만한 호출 없음" end

    local template = Mobs.templateFrom(entry, entries)
    Config.data.mobRemote = entry.path
    Config.data.mobArgs = template
    Config.data.mobIsFunction = (entry.method == "InvokeServer")
    Config.data.mobMode = "remote"

    local shown = {}
    for index = 1, #template do shown[index] = tostring(template[index]) end
    Log.add("배웠다: " .. entry.path .. ":" .. entry.method)
    Log.add("인자: " .. table.concat(shown, ", "))
    if matched == 0 then
        Log.add("경고: 어느 인자가 몹인지 못 찾았다. 인자 칸을 직접 고쳐야 할 수도 있다.")
        Log.add("찍힌 호출 전체는 덤프 탭 「기록 보기」에 있다.")
    end
    Log.add("방식을 원격으로 바꿨다. 「한 번 공격」으로 확인해라.")
    return true, "배웠다: " .. entry.path
end

function Mobs.setRunning(on)
    Mobs.running = on and true or false
    if Mobs.running then
        Mobs.cacheAt = -1
        if Config.data.mobHitboxExpand > 0 then
            local ok, why = Mobs.expandHitbox()
            if not ok and why ~= "off" then Log.add("hitbox: " .. tostring(why)) end
        end
    else
        Mobs.restoreHitbox()
    end
    Log.add("mob attack " .. tostring(Mobs.running))
end

-- ===================================================================
-- 12. UI
-- Built for a phone: one draggable window, big targets, five tabs, and
-- a bubble to get it out of the way. No external library is fetched -
-- a menu loaded from someone else's URL can change under you between
-- one run and the next.
-- ===================================================================

local UI = {}
UI.gui = nil
UI.tabs = {}
UI.pages = {}
UI.current = 1
UI.connections = {}
UI.refreshers = {}

local COLORS = {
    bg = Color3.fromRGB(14, 16, 19),
    panel = Color3.fromRGB(23, 26, 31),
    edge = Color3.fromRGB(38, 43, 51),
    ink = Color3.fromRGB(215, 221, 229),
    dim = Color3.fromRGB(125, 135, 149),
    go = Color3.fromRGB(73, 193, 122),
    no = Color3.fromRGB(217, 89, 107),
    acc = Color3.fromRGB(90, 169, 230),
}

local function hook(signal, fn)
    local ok, connection = pcall(function() return signal:Connect(fn) end)
    if ok and connection then
        UI.connections[#UI.connections + 1] = connection
        return connection
    end
    return nil
end

local function make(class, props, parent)
    local ok, item = pcall(Instance.new, class)
    if not ok then return nil end
    for key, value in pairs(props or {}) do
        pcall(function() item[key] = value end)
    end
    if parent then pcall(function() item.Parent = parent end) end
    return item
end

local function corner(item, radius)
    make("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, item)
end

local function label(parent, text, size, color, height)
    local item = make("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -12, 0, height or 22),
        Font = Enum.Font.Code,
        TextSize = size or 14,
        TextColor3 = color or COLORS.ink,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
        Text = text or "",
    }, parent)
    return item
end

local function button(parent, text, onClick, width)
    local item = make("TextButton", {
        BackgroundColor3 = COLORS.panel,
        BorderSizePixel = 0,
        Size = UDim2.new(0, width or 110, 0, 38),
        Font = Enum.Font.GothamMedium,
        TextSize = 14,
        TextColor3 = COLORS.ink,
        AutoButtonColor = true,
        Text = text or "",
    }, parent)
    corner(item, 8)
    if item then hook(item.MouseButton1Click, onClick) end
    return item
end

local function row(parent, height)
    local item = make("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -12, 0, height or 42),
    }, parent)
    local layout = make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6),
        VerticalAlignment = Enum.VerticalAlignment.Center,
    }, item)
    if layout then layout.SortOrder = Enum.SortOrder.LayoutOrder end
    return item
end

local function toggle(parent, text, get, set)
    local holder = row(parent, 42)
    local item
    local function paint()
        if not item then return end
        local on = get() and true or false
        pcall(function()
            item.Text = (on and "[켜짐] " or "[꺼짐] ") .. text
            item.TextColor3 = on and COLORS.go or COLORS.dim
        end)
    end
    item = button(holder, text, function()
        set(not get())
        paint()
    end, 300)
    paint()
    UI.refreshers[#UI.refreshers + 1] = paint
    return holder
end

local function stepper(parent, text, get, set, step)
    local holder = row(parent, 42)
    local view
    local function paint()
        if view then pcall(function() view.Text = text .. "  " .. tostring(get()) end) end
    end
    button(holder, "-", function() set(get() - step); paint() end, 48)
    button(holder, "+", function() set(get() + step); paint() end, 48)
    view = label(holder, "", 14, COLORS.ink, 38)
    if view then pcall(function() view.Size = UDim2.new(0, 200, 0, 38) end) end
    paint()
    UI.refreshers[#UI.refreshers + 1] = paint
    return holder
end

local function textField(parent, placeholder, get, set)
    local holder = row(parent, 42)
    local box = make("TextBox", {
        BackgroundColor3 = Color3.fromRGB(11, 13, 16),
        BorderSizePixel = 0,
        Size = UDim2.new(0, 300, 0, 38),
        Font = Enum.Font.Code,
        TextSize = 14,
        TextColor3 = COLORS.ink,
        PlaceholderText = placeholder or "",
        ClearTextOnFocus = false,
        Text = tostring(get() or ""),
    }, holder)
    corner(box, 6)
    if box then
        hook(box.FocusLost, function()
            set(box.Text)
        end)
    end
    return holder
end

local function page(parent)
    local scroll = make("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 1, 0),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 4,
        Visible = false,
    }, parent)
    local layout = make("UIListLayout", {
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, scroll)
    make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 6) }, scroll)
    if layout then end
    return scroll
end

function UI.selectTab(index)
    UI.current = index
    for position, view in ipairs(UI.pages) do
        pcall(function() view.Visible = (position == index) end)
    end
    for position, tab in ipairs(UI.tabs) do
        pcall(function()
            tab.TextColor3 = (position == index) and COLORS.acc or COLORS.dim
        end)
    end
    UI.refresh()
end

function UI.refresh()
    for _, fn in ipairs(UI.refreshers) do
        pcall(fn)
    end
end

local function parentGui(gui)
    if Env.gethui then
        local ok = pcall(function() gui.Parent = Env.gethui() end)
        if ok and gui.Parent then return true end
    end
    local ok2 = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if ok2 and gui.Parent then return true end
    -- FindFirstChildOfClass, not WaitForChild: this runs on the caller's
    -- thread during startup and a yield here hangs the whole boot.
    local ok3 = pcall(function()
        local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if playerGui then gui.Parent = playerGui end
    end)
    return ok3 and gui.Parent ~= nil
end

function UI.build()
    local gui = make("ScreenGui", {
        Name = "cp_" .. tostring(math.random(100000, 999999)),
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
    })
    if not gui then return nil end
    UI.gui = gui
    parentGui(gui)

    local window = make("Frame", {
        Name = "window",
        BackgroundColor3 = COLORS.bg,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 16, 0, 90),
        Size = UDim2.new(0, 330, 0, 430),
        Active = true,
    }, gui)
    corner(window, 12)
    make("UIStroke", { Color = COLORS.edge, Thickness = 1 }, window)
    UI.window = window

    -- header, and the drag that moves the window
    local header = make("Frame", {
        BackgroundColor3 = COLORS.panel,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 44),
        Active = true,
    }, window)
    corner(header, 12)
    local title = label(header, "crazyparty " .. VERSION, 14, COLORS.ink, 44)
    if title then
        pcall(function()
            title.Position = UDim2.new(0, 12, 0, 0)
            title.Size = UDim2.new(1, -120, 1, 0)
            title.TextYAlignment = Enum.TextYAlignment.Center
        end)
    end
    button(header, "_", function() UI.setMinimised(true) end, 44)
    local hideButton = header and header:FindFirstChildOfClass("TextButton")
    if hideButton then
        pcall(function() hideButton.Position = UDim2.new(1, -96, 0, 3) end)
    end
    local closeButton = button(header, "X", function() UI.root:Unload() end, 44)
    if closeButton then
        pcall(function() closeButton.Position = UDim2.new(1, -48, 0, 3) end)
    end

    local dragging, dragStart, startPos = false, nil, nil
    hook(header.InputBegan, function(input)
        local kind = input.UserInputType
        if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = window.Position
        end
    end)
    hook(header.InputEnded, function(input)
        local kind = input.UserInputType
        if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
    if Services.UserInputService then
        hook(Services.UserInputService.InputChanged, function(input)
            if not dragging or not dragStart or not startPos then return end
            local kind = input.UserInputType
            if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseMovement then
                return
            end
            local delta = input.Position - dragStart
            pcall(function()
                window.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + delta.X,
                    startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end)
        end)
    end

    -- tab strip
    -- Scrolls sideways: six tabs do not fit a phone's width.
    local strip = make("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 0, 0, 46),
        Size = UDim2.new(1, 0, 0, 36),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X,
        ScrollBarThickness = 2,
    }, window)
    local stripLayout = make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 2),
    }, strip)
    if stripLayout then end

    local body = make("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 84),
        Size = UDim2.new(1, 0, 1, -90),
    }, window)

    local names = { "상태", "이동", "월드", "몹", "덤프", "원격" }
    for index, name in ipairs(names) do
        local tab = button(strip, name, function() UI.selectTab(index) end, 62)
        if tab then
            pcall(function() tab.Size = UDim2.new(0, 62, 0, 32) end)
            UI.tabs[index] = tab
        end
        UI.pages[index] = page(body)
    end

    UI.buildStatus(UI.pages[1])
    UI.buildMove(UI.pages[2])
    UI.buildWorld(UI.pages[3])
    UI.buildMobs(UI.pages[4])
    UI.buildDump(UI.pages[5])
    UI.buildRemote(UI.pages[6])

    UI.selectTab(1)
    return gui
end

function UI.setMinimised(on)
    if UI.window then pcall(function() UI.window.Visible = not on end) end
    if on and not UI.bubble and UI.gui then
        UI.bubble = button(UI.gui, "cp", function()
            UI.setMinimised(false)
        end, 56)
        if UI.bubble then
            pcall(function()
                UI.bubble.Position = UDim2.new(0, 12, 0, 120)
                UI.bubble.Size = UDim2.new(0, 56, 0, 56)
                UI.bubble.BackgroundColor3 = COLORS.panel
            end)
        end
    elseif not on and UI.bubble then
        pcall(function() UI.bubble:Destroy() end)
        UI.bubble = nil
    end
end

function UI.buildStatus(parent)
    label(parent, "실행기 / 기능 준비 상태", 14, COLORS.acc, 24)
    local view = label(parent, "", 12, COLORS.dim, 320)
    local function paint()
        if not view then return end
        local lines = {}
        for _, line in ipairs(Env.report()) do lines[#lines + 1] = line end
        lines[#lines + 1] = ""
        for _, line in ipairs(Config.report()) do lines[#lines + 1] = line end
        pcall(function() view.Text = table.concat(lines, "\n") end)
    end
    paint()
    UI.refreshers[#UI.refreshers + 1] = paint
    toggle(parent, "자리비움 방지", function() return Config.data.antiAfk end, Server.setAntiAfk)
    local tools = row(parent, 46)
    button(tools, "서버 재접속", function() UI.note(select(2, Server.rejoin())) end, 140)
    button(tools, "서버 이동", function() UI.note(select(2, Server.hop())) end, 140)
end

function UI.buildMove(parent)
    stepper(parent, "이동 속도", function() return Config.data.walkSpeed end,
        Move.setWalkSpeed, 2)
    stepper(parent, "점프 힘", function() return Config.data.jumpPower end,
        Move.setJumpPower, 5)
    stepper(parent, "비행 속도", function() return Config.data.flySpeed end,
        function(value) Config.data.flySpeed = math.max(1, value) end, 10)
    toggle(parent, "노클립", function() return Move.noclipping end, Move.setNoclip)
    toggle(parent, "무한 점프", function() return Move.infiniteJump end, Move.setInfiniteJump)
    toggle(parent, "비행", function() return Move.flying end, Move.setFly)
    local air = row(parent, 46)
    button(air, "상승", function() Move.flyVertical = 1 end, 90)
    button(air, "정지", function() Move.flyVertical = 0 end, 90)
    button(air, "하강", function() Move.flyVertical = -1 end, 90)

    label(parent, "위치 저장", 14, COLORS.acc, 24)
    local list = label(parent, "", 12, COLORS.dim, 120)
    local function paint()
        if not list then return end
        local lines = {}
        for index, point in ipairs(Config.data.waypoints) do
            lines[#lines + 1] = index .. ". " .. point.name
        end
        if #lines == 0 then lines[1] = "저장된 위치가 없다" end
        pcall(function() list.Text = table.concat(lines, "\n") end)
    end
    paint()
    UI.refreshers[#UI.refreshers + 1] = paint

    local nameHolder = textField(parent, "위치 이름", function() return "" end,
        function(value) UI.waypointName = value end)
    if nameHolder then end
    local tools = row(parent, 46)
    button(tools, "여기 저장", function()
        local ok, why = Move.saveWaypoint(UI.waypointName)
        UI.note(ok and ("저장: " .. tostring(why)) or tostring(why))
        paint()
    end, 100)
    button(tools, "1번 이동", function()
        UI.note(select(2, Move.gotoWaypoint(1)))
    end, 100)
    button(tools, "마지막 삭제", function()
        Move.deleteWaypoint(#Config.data.waypoints)
        paint()
    end, 100)
end

function UI.buildWorld(parent)
    label(parent, "줍기: 부품 이름 (예: *Coin*)", 14, COLORS.acc, 24)
    textField(parent, "덤프 탭에서 확인한 이름", function() return Config.data.collectPattern end,
        function(value)
            Config.data.collectPattern = (value ~= "" and value) or nil
            UI.note("줍기 대상: " .. tostring(Config.data.collectPattern))
        end)
    toggle(parent, "자동 줍기", function() return World.collecting end, World.setCollect)

    label(parent, "상호작용: 대상 이름", 14, COLORS.acc, 24)
    textField(parent, "ProximityPrompt 가 달린 이름", function() return Config.data.promptPattern end,
        function(value)
            Config.data.promptPattern = (value ~= "" and value) or nil
            UI.note("상호작용 대상: " .. tostring(Config.data.promptPattern))
        end)
    toggle(parent, "자동 상호작용", function() return World.prompting end, World.setPrompts)

    label(parent, "ESP", 14, COLORS.acc, 24)
    toggle(parent, "플레이어 외곽선", function() return World.espOn end, World.setEsp)
    toggle(parent, "같은 팀 제외", function() return Config.data.espTeamCheck end,
        function(value) Config.data.espTeamCheck = value end)
    stepper(parent, "표시 거리 (0=무제한)", function() return Config.data.espMaxDistance end,
        function(value) Config.data.espMaxDistance = math.max(0, value) end, 50)
end

function UI.buildMobs(parent)
    label(parent, "몹 자동 공격 (플레이어는 대상에서 제외된다)", 13, COLORS.acc, 40)

    local MODES = { "tool", "touch", "remote" }
    local MODE_LABEL = { tool = "도구 휘두르기", touch = "히트박스 터치", remote = "원격 호출" }
    local modeButton
    local function paintMode()
        if modeButton then
            pcall(function()
                modeButton.Text = "방식: " .. (MODE_LABEL[Config.data.mobMode] or "?")
            end)
        end
    end
    local modeRow = row(parent, 46)
    modeButton = button(modeRow, "", function()
        local index = Util.find(MODES, Config.data.mobMode) or 1
        Config.data.mobMode = MODES[(index % #MODES) + 1]
        paintMode()
        UI.note("방식 " .. Config.data.mobMode)
    end, 300)
    paintMode()
    UI.refreshers[#UI.refreshers + 1] = paintMode

    textField(parent, "무기 이름 (비우면 들고 있는 것)", function() return Config.data.mobToolName end,
        function(value)
            Config.data.mobToolName = (value ~= "" and value) or nil
            UI.note("무기: " .. tostring(Config.data.mobToolName or "아무거나"))
        end)

    stepper(parent, "사거리", function() return Config.data.mobRadius end,
        function(value) Config.data.mobRadius = math.max(0, value) end, 5)
    stepper(parent, "동시 대상", function() return Config.data.mobMaxTargets end,
        function(value) Config.data.mobMaxTargets = math.max(1, value) end, 1)
    stepper(parent, "주기 (0.05초)", function()
        return math.floor(Config.data.mobPeriod * 20 + 0.5)
    end, function(value)
        Config.data.mobPeriod = math.max(1, value) / 20
    end, 1)

    textField(parent, "몹 이름 (비우면 전부)", function() return Config.data.mobNameFilter end,
        function(value)
            Config.data.mobNameFilter = (value ~= "" and value) or nil
            UI.note("몹 이름: " .. tostring(Config.data.mobNameFilter))
        end)

    label(parent, "원격 방식", 13, COLORS.acc, 24)
    textField(parent, "ReplicatedStorage.Events.이름", function() return Config.data.mobRemote end,
        function(value)
            Config.data.mobRemote = (value ~= "" and value) or nil
            UI.note(Remotes.resolve(Config.data.mobRemote) and "경로 확인됨" or "경로를 찾지 못했다")
        end)
    label(parent, "인자: 대상 자리에 $TARGET_HUM / $TARGET_CHAR / $TARGET_ROOT / $TARGET_NAME",
        11, COLORS.dim, 40)
    textField(parent, "예: $TARGET_HUM, 10", function()
        local args = Config.data.mobArgs
        if not args then return "" end
        local parts = {}
        for _, value in ipairs(args) do parts[#parts + 1] = tostring(value) end
        return table.concat(parts, ",")
    end, function(value)
        if value == "" then
            Config.data.mobArgs = nil
            UI.note("인자 비움")
            return
        end
        local parsed = Remotes.parseArgs(value)
        Config.data.mobArgs = parsed
        if Mobs.templateHasToken(parsed) then
            UI.note("인자 " .. tostring(#parsed) .. "개, 대상 토큰 있음")
        else
            UI.note("경고: $TARGET 토큰이 없다. 매번 같은 호출이 나간다")
        end
    end)
    toggle(parent, "RemoteFunction 으로 호출", function() return Config.data.mobIsFunction end,
        function(value) Config.data.mobIsFunction = value end)

    label(parent, "터치 방식", 13, COLORS.acc, 24)
    textField(parent, "무기 히트박스 부품 이름", function() return Config.data.mobHitbox end,
        function(value)
            Config.data.mobHitbox = (value ~= "" and value) or nil
            UI.note("히트박스: " .. tostring(Config.data.mobHitbox))
        end)
    label(parent, "0 이면 무기에 손대지 않는다 (기본값)", 11, COLORS.dim, 24)
    stepper(parent, "히트박스 크기 (0=건드리지 않음)", function()
        return Config.data.mobHitboxExpand
    end, function(value)
        Config.data.mobHitboxExpand = math.max(0, value)
        if Mobs.running then
            Mobs.restoreHitbox()
            Mobs.expandHitbox()
        end
    end, 5)

    stepper(parent, "휘두름 간격 (ms)", function() return Config.data.mobSwingDelayMs end,
        function(value) Config.data.mobSwingDelayMs = math.max(0, value) end, 20)
    stepper(parent, "터치 반복", function() return Config.data.mobTouchRepeat end,
        function(value) Config.data.mobTouchRepeat = math.max(0, value) end, 1)
    toggle(parent, "붙어서 때리기 (몹 옆으로 이동한다)", function() return Config.data.mobCloseIn end,
        function(value)
            Config.data.mobCloseIn = value
            if value then UI.note("붙어서 때리기 켬 - 떨어져 있기는 무시된다") end
        end)
    stepper(parent, "붙는 거리", function() return Config.data.mobCloseInOffset end,
        function(value) Config.data.mobCloseInOffset = math.max(1, value) end, 1)

    label(parent, "거리 유지 (무적이 아니다. 체력은 서버가 정한다)", 12, COLORS.acc, 38)
    toggle(parent, "몹에게서 떨어져 있기", function() return Config.data.mobKeepAway end,
        function(value) Config.data.mobKeepAway = value end)
    stepper(parent, "높이", function() return Config.data.mobHoverHeight end,
        function(value) Config.data.mobHoverHeight = math.max(0, value) end, 2)
    stepper(parent, "간격", function() return Config.data.mobStandoff end,
        function(value) Config.data.mobStandoff = math.max(0, value) end, 2)

    toggle(parent, "대상 쪽으로 돌기", function() return Config.data.mobFaceTarget end,
        function(value) Config.data.mobFaceTarget = value end)
    toggle(parent, "살아있는 몹만", function() return Config.data.mobAliveOnly end,
        function(value) Config.data.mobAliveOnly = value end)

    label(parent, "데미지가 안 들어가면 이걸 눌러라", 12, COLORS.acc, 24)
    button(parent, "내 공격 배우기 (10초)", function()
        local ok, why = Mobs.learnStart(10)
        UI.note(tostring(why))
    end, 300)

    local tools = row(parent, 46)
    button(tools, "진단", function()
        for _, line in ipairs(Mobs.diagnose()) do UI.note(line) end
    end, 140)
    button(tools, "한 번 공격", function()
        UI.note("타격 " .. tostring(Mobs.tick()))
    end, 140)
    toggle(parent, "자동 공격", function() return Mobs.running end, Mobs.setRunning)

    local view = label(parent, "", 11, COLORS.dim, 110)
    local function paint()
        if not view then return end
        local gaps = Config.missing("mobs")
        local state = (#gaps == 0) and "준비됨" or ("필요: " .. table.concat(gaps, ", "))
        local scan = Mobs.lastScan
        pcall(function()
            view.Text = string.format(
                "%s\n검사 %d%s / Humanoid %d / 플레이어 %d / 몹 %d\n최근 대상 %d / 누적 타격 %d",
                state, scan.scanned, scan.capped and "(잘림)" or "",
                scan.humanoids, scan.players, scan.mobs,
                Mobs.lastCount, Mobs.swings)
        end)
    end
    paint()
    UI.refreshers[#UI.refreshers + 1] = paint
end

function UI.buildDump(parent)
    label(parent, "이 세션에서 이름을 읽어온다", 14, COLORS.acc, 24)
    local view = label(parent, "준비됨", 11, COLORS.dim, 300)

    local function show(text)
        pcall(function() view.Text = Util.truncate(text, 6000) end)
    end

    local tools = row(parent, 46)
    button(tools, "원격 목록", function()
        local remotes, scanned = Discover.remotes()
        local lines = { string.format("%d개 발견 / %d개 검사", #remotes, scanned) }
        for _, item in ipairs(remotes) do
            lines[#lines + 1] = item.path .. "  [" .. item.class .. "]"
        end
        show(table.concat(lines, "\n"))
    end, 100)
    button(tools, "트리", function()
        local lines = Discover.tree(Services.Workspace, 2, 200)
        show(table.concat(lines, "\n"))
    end, 100)
    button(tools, "지우기", function()
        Discover.clear()
        show("비움")
    end, 100)

    toggle(parent, "실시간 원격 기록", function() return Discover.live end, function(value)
        local why
        if value then
            _, why = Discover.startLive()
        else
            _, why = Discover.stopLive()
        end
        UI.note(tostring(why))
    end)

    local out = row(parent, 46)
    button(out, "기록 보기", function()
        local lines = {}
        for _, entry in ipairs(Discover.calls) do
            lines[#lines + 1] = string.format("%s:%s(%s) x%d",
                entry.path, entry.method, entry.args, entry.count)
        end
        if #lines == 0 then lines[1] = "아직 기록된 호출이 없다. 기록을 켜고 게임을 조금 해라." end
        show(table.concat(lines, "\n"))
    end, 100)
    button(out, "복사", function() UI.note(select(2, Discover.copy())) end, 100)
    button(out, "파일 저장", function() UI.note(select(2, Discover.save())) end, 100)
end

function UI.buildRemote(parent)
    label(parent, "덤프에서 찾은 원격을 반복 호출", 14, COLORS.acc, 24)
    textField(parent, "ReplicatedStorage.Events.이름", function() return Config.data.farmRemote end,
        function(value)
            Config.data.farmRemote = (value ~= "" and value) or nil
            local found = Remotes.resolve(Config.data.farmRemote)
            UI.note(found and "경로 확인됨" or "경로를 찾지 못했다")
        end)
    textField(parent, "인자 (쉼표로 구분)", function()
        local args = Config.data.farmArgs
        if not args then return "" end
        local parts = {}
        for _, value in ipairs(args) do parts[#parts + 1] = tostring(value) end
        return table.concat(parts, ",")
    end, function(value)
        Config.data.farmArgs = Remotes.parseArgs(value)
        UI.note("인자 " .. tostring(#Config.data.farmArgs) .. "개")
    end)
    toggle(parent, "RemoteFunction 으로 호출", function() return Config.data.farmIsFunction end,
        function(value) Config.data.farmIsFunction = value end)
    stepper(parent, "호출 주기 (0.1초)", function()
        return math.floor(Config.data.farmPeriod * 10 + 0.5)
    end, function(value)
        Config.data.farmPeriod = math.max(1, value) / 10
    end, 1)
    local tools = row(parent, 46)
    button(tools, "한 번 호출", function() UI.note(select(2, Remotes.fireOnce())) end, 140)
    toggle(parent, "반복 호출", function() return Remotes.firing end, Remotes.setFiring)

    label(parent, "로그", 14, COLORS.acc, 24)
    local view = label(parent, "", 11, COLORS.dim, 200)
    local function paint()
        if view then pcall(function() view.Text = Log.text(14) end) end
    end
    paint()
    UI.refreshers[#UI.refreshers + 1] = paint
end

function UI.note(text)
    Log.add(tostring(text))
    UI.refresh()
end

function UI.destroy()
    for _, connection in ipairs(UI.connections) do
        pcall(function() connection:Disconnect() end)
    end
    UI.connections = {}
    UI.refreshers = {}
    UI.tabs = {}
    UI.pages = {}
    if UI.bubble then pcall(function() UI.bubble:Destroy() end) end
    UI.bubble = nil
    if UI.gui then pcall(function() UI.gui:Destroy() end) end
    UI.gui = nil
end

-- ===================================================================
-- 13. RUNTIME
-- One heartbeat connection drives everything, each job on its own
-- period. Every connection made is kept, and Unload takes them all
-- back down - including the ones made before a failure.
-- ===================================================================

local CrazyParty = {}
CrazyParty.Version = VERSION
CrazyParty.Env = Env
CrazyParty.Config = Config
CrazyParty.Util = Util
CrazyParty.Services = Services
CrazyParty.Char = Char
CrazyParty.Log = Log
CrazyParty.Discover = Discover
CrazyParty.Move = Move
CrazyParty.World = World
CrazyParty.Mobs = Mobs
CrazyParty.Remotes = Remotes
CrazyParty.Server = Server
CrazyParty.UI = UI
CrazyParty.connections = {}
CrazyParty.running = false

UI.root = CrazyParty

local function own(connection)
    if connection then
        CrazyParty.connections[#CrazyParty.connections + 1] = connection
    end
    return connection
end

local function connect(signal, fn)
    if not signal then return nil end
    local ok, connection = pcall(function() return signal:Connect(fn) end)
    if ok then return own(connection) end
    return nil
end

local timers = { collect = 0, prompts = 0, esp = 0, farm = 0, mobs = 0, ui = 0 }

local function now()
    local ok, value = pcall(os.clock)
    return ok and value or 0
end

function CrazyParty.step()
    Move.noclipStep()
    Move.flyStep()

    local clock = now()

    if World.collecting and clock - timers.collect >= Config.data.collectPeriod then
        timers.collect = clock
        pcall(World.collectOnce)
    end

    if World.prompting and clock - timers.prompts >= Config.data.promptPeriod then
        timers.prompts = clock
        pcall(World.promptsOnce)
    end

    if World.espOn and clock - timers.esp >= 0.5 then
        timers.esp = clock
        pcall(World.espStep)
    end

    if Mobs.running and clock - timers.mobs >= Config.data.mobPeriod then
        timers.mobs = clock
        pcall(Mobs.tick)
    end

    if Remotes.firing and clock - timers.farm >= Config.data.farmPeriod then
        timers.farm = clock
        local ok, why = Remotes.fireOnce()
        if not ok then
            Remotes.setFiring(false)
            Log.add("remote loop stopped: " .. tostring(why))
        end
    end

    if clock - timers.ui >= 0.5 then
        timers.ui = clock
        pcall(UI.refresh)
    end
end

function CrazyParty:Start()
    if self.running then return self end
    self.running = true

    UI.build()

    if Services.RunService then
        connect(Services.RunService.Heartbeat, function()
            if not CrazyParty.running then return end
            local ok, err = pcall(CrazyParty.step)
            if not ok then
                Log.add("step error: " .. tostring(err))
            end
        end)
    end

    if Services.UserInputService then
        connect(Services.UserInputService.JumpRequest, Move.onJumpRequest)
    end

    if LocalPlayer then
        connect(LocalPlayer.CharacterAdded, function()
            task.spawn(function()
                task.wait(1)
                -- the old weapon went with the old character; drop the
                -- note of its size so nothing stale is restored onto a
                -- new one
                Mobs.restoreHitbox()
                Move.applySpeed()
                if Move.flying then
                    Move.setFly(false)
                    Move.setFly(true)
                end
            end)
        end)

        local virtualUser = service("VirtualUser")
        connect(LocalPlayer.Idled, function()
            if not Config.data.antiAfk or not virtualUser then return end
            pcall(function()
                virtualUser:CaptureController()
                virtualUser:ClickButton2(Vector3.new())
            end)
            Log.add("anti-afk nudge")
        end)
    end

    Move.applySpeed()
    Log.add("crazyparty " .. VERSION .. " up on " .. tostring(Env.name))
    for _, line in ipairs(Env.report()) do Log.add(line) end
    return self
end

function CrazyParty:Unload()
    self.running = false
    Discover.stopLive()
    World.setCollect(false)
    World.setPrompts(false)
    Mobs.setRunning(false)
    World.setEsp(false)
    Remotes.setFiring(false)
    Move.setFly(false)
    Move.setNoclip(false)
    Move.setInfiniteJump(false)

    for _, connection in ipairs(self.connections) do
        pcall(function() connection:Disconnect() end)
    end
    self.connections = {}

    for _, connection in ipairs(Move.connections) do
        pcall(function() connection:Disconnect() end)
    end
    Move.connections = {}

    UI.destroy()

    if _G then
        _G.__CRAZYPARTY_LOADED = false
        _G.__CRAZYPARTY = nil
    end
    Log.add("unloaded")
    return true
end

pcall(function()
    _G.__CRAZYPARTY_LOADED = true
    _G.__CRAZYPARTY = CrazyParty
end)
if Env.getgenv then
    local ok, holder = pcall(Env.getgenv)
    if ok and holder then holder.CrazyParty = CrazyParty end
end

--- A boot that dies silently looks exactly like a boot that did nothing.
--- This puts the reason on screen, with no dependency on the menu that
--- just failed to build.
function CrazyParty.showFatal(message)
    pcall(function() warn("[crazyparty] " .. tostring(message)) end)
    pcall(function()
        local gui = Instance.new("ScreenGui")
        gui.Name = "cp_error"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        local parented = false
        if Env.gethui then
            parented = pcall(function() gui.Parent = Env.gethui() end)
        end
        if not parented or not gui.Parent then
            pcall(function() gui.Parent = game:GetService("CoreGui") end)
        end
        if not gui.Parent and LocalPlayer then
            pcall(function()
                gui.Parent = LocalPlayer:FindFirstChildOfClass("PlayerGui")
            end)
        end
        if not gui.Parent then return end

        local box = Instance.new("TextButton")
        box.Size = UDim2.new(0, 330, 0, 190)
        box.Position = UDim2.new(0, 16, 0, 90)
        box.BackgroundColor3 = Color3.fromRGB(23, 26, 31)
        box.BorderSizePixel = 0
        box.Font = Enum.Font.Code
        box.TextSize = 13
        box.TextColor3 = Color3.fromRGB(217, 89, 107)
        box.TextWrapped = true
        box.TextXAlignment = Enum.TextXAlignment.Left
        box.TextYAlignment = Enum.TextYAlignment.Top
        box.Text = "crazyparty " .. VERSION .. " 시작 실패\n\n" .. tostring(message)
            .. "\n\n(눌러서 닫기)"
        box.Parent = gui
        box.MouseButton1Click:Connect(function()
            pcall(function() gui:Destroy() end)
        end)
    end)
end

-- Running under the real engine starts it. Under a test harness the
-- caller starts it, so the harness can inspect the pieces first.
local testing = false
pcall(function() testing = _G and _G.__CRAZYPARTY_TESTING end)
if not testing then
    local ok, err = pcall(function() CrazyParty:Start() end)
    if not ok then
        CrazyParty.showFatal(err)
    elseif not (CrazyParty.UI and CrazyParty.UI.gui and CrazyParty.UI.gui.Parent) then
        CrazyParty.showFatal(
            "메뉴를 화면에 붙이지 못했다. gethui / CoreGui / PlayerGui 전부 거부당했다.")
    end
end

return CrazyParty
