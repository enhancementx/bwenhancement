if not game:IsLoaded() then
    game.Loaded:Wait()
end

local SUPPORTED_GAME_ID = 2619619496
local REPOSITORY = "https://raw.githubusercontent.com/enhancementx/bwenhancement/main/"
local DIRECTORY = "Enhancement.gg"
local MANIFEST_URL = REPOSITORY .. "manifest.json"
local VERSION_URL = REPOSITORY .. "version.txt"
local MAIN_PATH = DIRECTORY .. "/main.lua"
local VERSION_PATH = DIRECTORY .. "/version.txt"
local MAX_CONCURRENT_DOWNLOADS = 10
local DOWNLOAD_RETRIES = 2
local AUTH_URL = "https://keyauth.weikauth.workers.dev/auth"
local AUTH_GAME = "bedwars"
local AUTH_RETRIES = 3

local HttpService = game:GetService("HttpService")
local analyticsService = game:GetService("RbxAnalyticsService")
local localPlayer = game:GetService("Players").LocalPlayer
local globalEnv = (getgenv and getgenv()) or _G

-- License table passed by script.lua / the teleport queue: { Key = "...", Autoload = true }
local License = ...
if type(License) ~= "table" then
    License = {}
end
local isAutoload = License.Autoload == true

-- Runs every function on its own thread and waits until all finish.
-- Uses task.wait() instead of coroutine.yield() for mobile compatibility.
local function runAll(tasks)
    local remaining = #tasks
    if remaining == 0 then return end

    for _, fn in ipairs(tasks) do
        task.spawn(function()
            fn()
            remaining -= 1
        end)
    end

    while remaining > 0 do
        task.wait()
    end
end

if game.GameId ~= SUPPORTED_GAME_ID then
    warn("[Enhancement.gg] unsupported experience (GameId " .. tostring(game.GameId) .. ")")
    return
end

if type(isfile) ~= "function" or type(isfolder) ~= "function"
    or type(makefolder) ~= "function" or type(readfile) ~= "function"
    or type(writefile) ~= "function" or type(loadstring) ~= "function"
then
    error("[Enhancement.gg] executor is missing a required file or loadstring API", 0)
end

-- Key check. Runs before anything is downloaded.
local httpRequest = request or http_request or (syn and syn.request)

local function trimKey(value)
    if type(value) ~= "string" then
        return nil
    end
    local trimmed = value:match("^%s*(.-)%s*$")
    return trimmed ~= "" and trimmed or nil
end

local function getHwid()
    if type(gethwid) == "function" then
        local ok, id = pcall(gethwid)
        if ok and id ~= nil and tostring(id) ~= "" then
            return tostring(id)
        end
    end

    local ok, id = pcall(function()
        return analyticsService:GetClientId()
    end)
    if ok and id ~= nil and tostring(id) ~= "" then
        return tostring(id)
    end

    return nil
end

-- Kicks on a bad key. During teleport autoload it only warns and aborts.
local function denyAccess(reason)
    if isAutoload then
        warn("[Enhancement.gg] " .. reason)
        return
    end
    localPlayer:Kick("[Enhancement.gg] " .. reason)
    task.wait(9e9)
end

-- Returns "ok", "denied" or "offline" (+ message). Offline never kicks.
local function checkKey(key)
    if type(httpRequest) ~= "function" then
        return "offline", "executor has no request function"
    end

    local hwid = getHwid()
    if not hwid then
        return "offline", "could not obtain a hardware/client id"
    end

    local encoded, body = pcall(HttpService.JSONEncode, HttpService, {
        key = key,
        hwid = hwid,
        game = AUTH_GAME,
    })
    if not encoded or type(body) ~= "string" then
        return "offline", "could not encode the authentication request"
    end

    for attempt = 1, AUTH_RETRIES do
        local sent, response = pcall(httpRequest, {
            Url = AUTH_URL,
            Method = "POST",
            Headers = { ["Content-Type"] = "application/json" },
            Body = body,
        })

        if sent and type(response) == "table" and type(response.Body) == "string" then
            if response.StatusCode == 429 then
                return "offline", "too many attempts, wait a moment"
            end

            local decoded, data = pcall(HttpService.JSONDecode, HttpService, response.Body)
            if decoded and type(data) == "table" then
                if data.success then
                    return "ok"
                end
                return "denied", tostring(data.message or "unknown reason")
            end
        end

        if attempt < AUTH_RETRIES then
            task.wait(0.5)
        end
    end

    return "offline", "auth server unreachable"
end

local scriptKey = trimKey(License.Key)
    or trimKey(globalEnv.script_key)
    or trimKey(globalEnv.EnhancementKey)
    or trimKey(globalEnv.EnhancementV4Key)
    or trimKey(_G.script_key)
    or trimKey(_G.EnhancementKey)
    or trimKey(shared.script_key)
    or trimKey(shared.EnhancementKey)
    or trimKey(shared.EnhancementV4Key)

if not scriptKey then
    denyAccess("No key provided.")
    return
end

-- The check runs on its own thread while the files download. main.lua only starts once it passes.
local keyStatus = nil
local keyWaiter = nil

task.spawn(function()
    local callOk, status, message = pcall(checkKey, scriptKey)
    if not callOk then
        local authError = status
        status = "offline"
        message = "authentication task failed: " .. tostring(authError)
    end

    keyStatus = status

    if keyWaiter then
        task.spawn(keyWaiter)
    end

    if status == "denied" then
        denyAccess("Invalid key: " .. tostring(message))
    elseif status ~= "ok" then
        warn("[Enhancement.gg] Key check failed: " .. tostring(message))
    end
end)

local downloadRequest = request or http_request or (syn and syn.request)

local function httpGet(url)
    local lastError = "no response"

    if type(downloadRequest) == "function" then
        local requested, response = pcall(downloadRequest, { Url = url, Method = "GET" })
        if requested and type(response) == "table" and response.StatusCode == 200
            and type(response.Body) == "string" and #response.Body > 0 then
            return response.Body
        end
        lastError = requested and ("HTTP " .. tostring(response and response.StatusCode)) or tostring(response)
    end

    local success, result = pcall(game.HttpGet, game, url, true)
    if success and type(result) == "string" and #result > 0 then
        return result
    end

    error("download failed: " .. url .. " (request: " .. lastError .. "; HttpGet: " .. tostring(result) .. ")", 0)
end

local function ensureFolder(path)
    if not isfolder(path) then
        local success, err = pcall(makefolder, path)
        if not success and not isfolder(path) then
            error("could not create folder " .. path .. ": " .. tostring(err), 0)
        end
    end
end

local function ensureParent(relativePath)
    local parent = relativePath:match("^(.*)/[^/]+$")
    if not parent then
        return
    end

    local current = DIRECTORY
    for segment in parent:gmatch("[^/]+") do
        current ..= "/" .. segment
        ensureFolder(current)
    end
end

local function readText(path)
    if not isfile(path) then
        return nil
    end
    local success, value = pcall(readfile, path)
    return success and type(value) == "string" and value or nil
end

-- Adler-32 verifies immutable cache files on every launch. This is much
-- cheaper than network downloads and catches same-size partial/corrupt files.
local function checksum(data)
    local a, b = 1, 0
    local length = #data
    local index = 1

    while index <= length do
        local stop = math.min(index + 5551, length)
        for position = index, stop do
            a += string.byte(data, position)
            b += a
        end
        a %= 65521
        b %= 65521
        index = stop + 1
    end

    return string.format("%04x%04x", b, a)
end

ensureFolder(DIRECTORY)

local versionOk, remoteVersion, manifestOk, manifestText
runAll({
    function()
        versionOk, remoteVersion = pcall(httpGet, VERSION_URL .. "?t=" .. tostring(os.time()))
    end,
    function()
        manifestOk, manifestText = pcall(httpGet, MANIFEST_URL .. "?t=" .. tostring(os.time()))
    end,
})

if not versionOk then
    error("[Enhancement.gg] could not read version.txt: " .. tostring(remoteVersion), 0)
end
remoteVersion = remoteVersion:gsub("%s+$", "")

if not manifestOk then
    error("[Enhancement.gg] could not download manifest.json: " .. tostring(manifestText), 0)
end

local decodeOk, manifest = pcall(HttpService.JSONDecode, HttpService, manifestText)
if not decodeOk or type(manifest) ~= "table" or type(manifest.files) ~= "table" then
    error("[Enhancement.gg] manifest.json is invalid", 0)
end

local sizes = type(manifest.sizes) == "table" and manifest.sizes or {}
local checksums = type(manifest.checksums) == "table" and manifest.checksums or {}
local localVersion = (readText(VERSION_PATH) or ""):gsub("%s+$", "")
local versionChanged = localVersion ~= remoteVersion
local pending = {}
local pendingPaths = {}
local checked = 0

-- These are mutable user settings, not release assets. They are seeded from
-- GitHub only when absent; repository version bumps must never replace them.
local function isUserDataPath(path)
    return path == "dropdown/gui.json"
        or path == "dropdown/gui.json.bak"
        or path == "dropdown/profile.txt"
        or path:match("^dropdown/profiles/[^/]+%.json$") ~= nil
        or path:match("^dropdown/profiles/[^/]+%.json%.bak$") ~= nil
end

for index, relativePath in ipairs(manifest.files) do
    if type(relativePath) ~= "string"
        or relativePath == ""
        or relativePath:sub(1, 1) == "/"
        or relativePath:find("..", 1, true)
        or relativePath:find("\\", 1, true)
    then
        error("[Enhancement.gg] rejected invalid manifest path at index " .. index, 0)
    end

    local expectedSize = sizes[relativePath]
    local expectedChecksum = checksums[relativePath]
    local outputPath = DIRECTORY .. "/" .. relativePath
    local localData = readText(outputPath)
    local userData = isUserDataPath(relativePath)
    local validLocal = localData ~= nil and (not userData or #localData > 0)

    -- Existing profiles/GUI settings are user-owned. Do not size/hash-validate
    -- them against repository defaults, even after a version change.
    if validLocal and not userData and type(expectedSize) == "number" then
        validLocal = #localData == expectedSize
    end

    if validLocal and not userData then
        if type(expectedChecksum) == "string" then
            validLocal = checksum(localData) == expectedChecksum
        elseif versionChanged then
            validLocal = false
        end
    end

    if not validLocal then
        pending[#pending + 1] = {
            path = relativePath,
            output = outputPath,
            size = expectedSize,
            checksum = expectedChecksum,
        }
        pendingPaths[relativePath] = true
    end
    checked += 1
end

-- Seed the standard config files once on a clean install. build_manifest.ps1
-- excludes these paths so custom profiles never become release-managed files.
local USER_DATA_SEEDS = {
    "dropdown/gui.json",
    "dropdown/gui.json.bak",
    "dropdown/profile.txt",
    "dropdown/profiles/default.json",
    "dropdown/profiles/default.json.bak",
}
for _, relativePath in ipairs(USER_DATA_SEEDS) do
    local outputPath = DIRECTORY .. "/" .. relativePath
    local existing = readText(outputPath)
    if (existing == nil or #existing == 0) and not pendingPaths[relativePath] then
        pending[#pending + 1] = {
            path = relativePath,
            output = outputPath,
            size = nil,
            checksum = nil,
            userData = true,
        }
        pendingPaths[relativePath] = true
        checked += 1
    end
end

local downloaded = 0
local failures = {}
local nextIndex = 0
local completed = 0

-- Create all required directories before starting workers. This avoids
-- concurrent makefolder races when several assets share a directory.
for _, item in ipairs(pending) do
    ensureParent(item.path)
end

local function downloadOne(item)
    local lastError = "unknown error"
    local url = REPOSITORY .. item.path

    for attempt = 1, DOWNLOAD_RETRIES do
        local fetchOk, contentOrError = pcall(httpGet, url)
        if fetchOk then
            local content = contentOrError
            local sizeOk = type(item.size) ~= "number" or #content == item.size
            local hashOk = type(item.checksum) ~= "string" or checksum(content) == item.checksum

            if sizeOk and hashOk then
                local writeOk, writeError = pcall(writefile, item.output, content)
                if writeOk then
                    local verifyData = readText(item.output)
                    local verifySize = verifyData ~= nil and (type(item.size) ~= "number" or #verifyData == item.size)
                    local verifyHash = verifyData ~= nil and (type(item.checksum) ~= "string" or checksum(verifyData) == item.checksum)
                    if verifySize and verifyHash then
                        return true
                    end
                    lastError = "local verification failed after writing"
                else
                    lastError = "write failed: " .. tostring(writeError)
                end
            else
                lastError = "manifest mismatch (size=" .. tostring(#content) .. ")"
            end
        else
            lastError = tostring(contentOrError)
        end

    end

    return false, lastError
end

if #pending > 0 then
    warn("[Enhancement.gg] updating " .. #pending .. " of " .. checked .. " files using " .. MAX_CONCURRENT_DOWNLOADS .. " parallel downloads")

    local workerCount = math.min(MAX_CONCURRENT_DOWNLOADS, #pending)
    local workers = {}
    for _ = 1, workerCount do
        workers[#workers + 1] = function()
            while true do
                nextIndex += 1
                local index = nextIndex
                local item = pending[index]
                if not item then
                    break
                end

                local ok, err = downloadOne(item)
                if ok then
                    downloaded += 1
                else
                    failures[#failures + 1] = item.path .. ": " .. tostring(err)
                end

                completed += 1
                if completed % 20 == 0 or completed == #pending then
                    warn("[Enhancement.gg] download progress: " .. completed .. "/" .. #pending)
                end
            end
        end
    end

    runAll(workers)
end

if #failures > 0 then
    local details = table.concat(failures, "\n", 1, math.min(#failures, 8))
    error("[Enhancement.gg] " .. #failures .. " file(s) failed to download; main.lua was not started.\n" .. details, 0)
end

if versionChanged then
    local versionWriteOk, versionWriteError = pcall(writefile, VERSION_PATH, remoteVersion)
    if not versionWriteOk then
        warn("[Enhancement.gg] files are cached, but version.txt could not be saved: " .. tostring(versionWriteError))
    end
end

if downloaded > 0 then
    warn("[Enhancement.gg] downloaded " .. downloaded .. " changed/missing files; version " .. remoteVersion)
else
    warn("[Enhancement.gg] cache is current; no asset downloads needed (version " .. remoteVersion .. ")")
end

-- Wait for key check to finish; task.wait() is safe on mobile unlike coroutine.yield().
if keyStatus == nil then
    repeat task.wait() until keyStatus ~= nil
end
if keyStatus ~= "ok" then
    return
end

-- Keep the authenticated key aliases available to the downstream game loader.
-- Some loader builds still read getgenv().script_key rather than License.Key.
globalEnv.script_key = scriptKey
globalEnv.EnhancementKey = scriptKey
globalEnv.EnhancementV4Key = scriptKey
_G.script_key = scriptKey
_G.EnhancementKey = scriptKey
shared.script_key = scriptKey
shared.EnhancementKey = scriptKey
shared.EnhancementV4Key = scriptKey

-- main.lua reads this for the teleport autoload queue.

local source = readText(MAIN_PATH)
if not source then
    error("[Enhancement.gg] main.lua is missing after the update", 0)
end

-- Redirect the teleport queue's init URL to our worker so mobile gets the patched version.
source = source:gsub(
    'local INIT_URL = "https://raw%.githubusercontent%.com/enhancementx/bwenhancement/main/init%.lua"',
    'local INIT_URL = "https://keyauth.weikauth.workers.dev/bwinit"'
)

local chunk, compileError = loadstring(source, "Enhancement.gg/main.lua")
if not chunk then
    error("[Enhancement.gg] main.lua compile failed: " .. tostring(compileError), 0)
end

warn("[Enhancement.gg] starting BedWars entrypoint...")
local function traceError(err)
    if debug and type(debug.traceback) == "function" then
        return debug.traceback(tostring(err), 2)
    end
    return tostring(err)
end

local runOk, runResult = xpcall(chunk, traceError)
if not runOk then
    warn("[Enhancement.gg] startup failed:\n" .. tostring(runResult))
    error("[Enhancement.gg] startup failed; see the error above", 0)
end

return runResult
