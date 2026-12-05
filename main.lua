local GAME_ID = 2619619496
local DIRECTORY = "Enhancement.gg"
local SOURCE_PATH = DIRECTORY .. "/games/bedwars.luau"
local INIT_URL = "https://raw.githubusercontent.com/enhancementx/bwenhancement/main/init.lua"

if game.GameId ~= GAME_ID then
    warn("[Enhancement.gg] unsupported experience (GameId " .. tostring(game.GameId) .. ")")
    return
end

-- Resolve key from all locations script.lua may have stored it.
shared.EnhancementKey = (type(shared.EnhancementKey) == "string" and shared.EnhancementKey ~= "" and shared.EnhancementKey)
    or (type(shared.EnhancementV4Key) == "string" and shared.EnhancementV4Key ~= "" and shared.EnhancementV4Key)
    or nil

if not shared.EnhancementKey then
    warn("[Enhancement.gg] key check required; run init.lua")
    return
end

if shared.EnhancementCoreStarting then
    warn("[Enhancement.gg] another startup is already running")
    return
end
shared.EnhancementCoreStarting = true

local function finishStartup()
    shared.EnhancementCoreStarting = nil
end

local function traceError(err)
    if debug and type(debug.traceback) == "function" then
        return debug.traceback(tostring(err), 2)
    end
    return tostring(err)
end

local function run()

    if shared.vape then
        pcall(function()
            shared.vape:Uninject()
        end)
        shared.vape = nil
    end
  
    local queueOnTeleport = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
    if queueOnTeleport and not shared.EnhancementTeleportQueued then
        shared.EnhancementTeleportQueued = true
        -- Snapshot key now so the queued string always has a valid non-empty key.
        local keySnapshot = shared.EnhancementKey
        if type(keySnapshot) ~= "string" or keySnapshot == "" then
            warn("[Enhancement.gg] teleport queue skipped: key is missing at queue time")
            shared.EnhancementTeleportQueued = nil
        else
            local queuedSource = table.concat({
                "if not game:IsLoaded() then game.Loaded:Wait() end\n",
                "shared.EnhancementKey = ", string.format("%q", keySnapshot), "\n",
                "shared.EnhancementV4Key = ", string.format("%q", keySnapshot), "\n",
                "local source = game:HttpGet(", string.format("%q", INIT_URL), ", true)\n",
                "loadstring(source)({ Key = ", string.format("%q", keySnapshot), ", Autoload = true })\n",
            })
            local success, queueError = pcall(queueOnTeleport, queuedSource)
            if not success then
                warn("[Enhancement.gg] teleport bootstrap could not be queued: " .. tostring(queueError))
                shared.EnhancementTeleportQueued = nil
            end
        end
    end

    if type(readfile) ~= "function" then
        error("executor does not expose readfile", 0)
    end
    local readOk, source = pcall(readfile, SOURCE_PATH)
    if not readOk or type(source) ~= "string" or #source == 0 then
        error("BedWars source could not be read from " .. SOURCE_PATH .. ": " .. tostring(source), 0)
    end

    local chunk, compileError = loadstring(source, "Enhancement.gg/BedWars")
    if not chunk then
        error("BedWars source compile failed: " .. tostring(compileError), 0)
    end

    warn("[Enhancement.gg] BedWars source compiled; starting UI and modules...")
    return chunk()
end

local ok, result = xpcall(run, traceError)
finishStartup()
if not ok then
    warn("[Enhancement.gg] entrypoint failed:\n" .. tostring(result))
    error("[Enhancement.gg] entrypoint failed; see the error above", 0)
end
return result
