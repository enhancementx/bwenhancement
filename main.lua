-- Enhancement.gg BedWars entrypoint
-- Maintained by enhancementx

local GAME_ID = 2619619496
local DIRECTORY = "Enhancement.gg"
local INIT_URL = "https://raw.githubusercontent.com/enhancementx/bwenhancement/main/init.lua"

if game.GameId ~= GAME_ID then
    warn("[Enhancement.gg] only BedWars is supported")
    return
end

-- Shut down an existing Vape-compatible runtime before starting a new copy.
if shared.vape then
    pcall(function()
        shared.vape:Uninject()
    end)
    shared.vape = nil
end

-- Re-run the GitHub bootstrap after a teleport so the current repository
-- version is checked again when the next place finishes loading.
local queueOnTeleport = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
if queueOnTeleport and not shared.EnhancementTeleportQueued then
    shared.EnhancementTeleportQueued = true
    local queuedSource = 'if not game:IsLoaded() then game.Loaded:Wait() end; loadstring(game:HttpGet("'
        .. INIT_URL
        .. '", true))()'
    local success, queueError = pcall(queueOnTeleport, queuedSource)
    if not success then
        warn("[Enhancement.gg] teleport bootstrap could not be queued: " .. tostring(queueError))
    end
end

local sourcePath = DIRECTORY .. "/games/bedwars.luau"
if not isfile(sourcePath) then
    error("[Enhancement.gg] BedWars source is missing: " .. sourcePath, 0)
end

local source = readfile(sourcePath)
local chunk, compileError = loadstring(source, "Enhancement.gg/BedWars")
if not chunk then
    error("[Enhancement.gg] BedWars source compile failed: " .. tostring(compileError), 0)
end

return chunk()
