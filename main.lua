local GAME_ID = 2619619496
local DIRECTORY = "Enhancement.gg"
local SOURCE_PATH = DIRECTORY .. "/games/bedwars.luau"
local INIT_URL = "https://raw.githubusercontent.com/enhancementx/bwenhancement/main/init.lua"

if game.GameId ~= GAME_ID then
    warn("[Enhancement.gg] unsupported experience (GameId " .. tostring(game.GameId) .. ")")
    return
end

if type(shared.EnhancementKey) ~= "string" or shared.EnhancementKey == "" then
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
    local teleportKey = shared.EnhancementKey or shared.EnhancementV4Key
    if type(teleportKey) == "string" and teleportKey ~= "" then
        shared.EnhancementKey = teleportKey
        shared.EnhancementV4Key = teleportKey
        if queueOnTeleport and not shared.EnhancementTeleportQueued then
            shared.EnhancementTeleportQueued = true
            -- Reset the guard after teleport so a later match can queue again.
            -- Pass the key through both the environment and init's License table.
            local queuedSource = table.concat({
                "if not game:IsLoaded() then game.Loaded:Wait() end\n",
                "shared.EnhancementTeleportQueued = nil\n",
                "local k = ", string.format("%q", teleportKey), "\n",
                "local e = (getgenv and getgenv()) or _G\n",
                "e.script_key = k; e.EnhancementKey = k; e.EnhancementV4Key = k\n",
                "_G.script_key = k; _G.EnhancementKey = k; shared.script_key = k; shared.EnhancementKey = k; shared.EnhancementV4Key = k\n",
                "task.wait(1)\n",
                "local url = ", string.format("%q", INIT_URL), " .. '?t=' .. tostring(os.time())\n",
                "local source\n",
                "local rq = request or http_request or (syn and syn.request)\n",
                "if type(rq) == 'function' then local ok, res = pcall(rq, { Url = url, Method = 'GET' }); if ok and type(res) == 'table' and res.StatusCode == 200 and type(res.Body) == 'string' and #res.Body > 1000 then source = res.Body end end\n",
                "if not source then local ok, body = pcall(game.HttpGet, game, url, true); if ok and type(body) == 'string' and #body > 1000 then source = body end end\n",
                "if not source then warn('[Enhancement.gg] teleport init download failed (empty or incomplete response)'); return end\n",
                "local chunk, err = loadstring(source, 'Enhancement.gg/teleport-init')\n",
                "if not chunk then warn('[Enhancement.gg] teleport init compile failed: ' .. tostring(err)); return end\n",
                "chunk({ Key = k, Autoload = true })\n",
            })
            local success, queueError = pcall(queueOnTeleport, queuedSource)
            if not success then
                warn("[Enhancement.gg] teleport bootstrap could not be queued: " .. tostring(queueError))
                shared.EnhancementTeleportQueued = nil
            end
        end
    else
        warn("[Enhancement.gg] key is unavailable; teleport autoload was not queued")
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
