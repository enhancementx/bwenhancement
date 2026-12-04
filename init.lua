--!nocheck
-- Enhancement.gg bootstrap
-- Maintained by enhancementx

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local REPOSITORY = "https://raw.githubusercontent.com/enhancementx/bwenhancement/main/"
local DIRECTORY = "Enhancement.gg"
local MANIFEST_URL = REPOSITORY .. "manifest.json"
local VERSION_URL = REPOSITORY .. "version.txt"
local MAIN_PATH = DIRECTORY .. "/main.lua"

local HttpService = game:GetService("HttpService")

local function httpGet(url: string): string
    local success, result = pcall(game.HttpGet, game, url, true)
    if not success or type(result) ~= "string" or #result == 0 then
        error("[Enhancement.gg] download failed: " .. url .. " (" .. tostring(result) .. ")", 0)
    end
    return result
end

local function ensureFolder(path: string)
    if not isfolder(path) then
        makefolder(path)
    end
end

local function ensureParent(relativePath: string)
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

local function readText(path: string): string?
    if not isfile(path) then
        return nil
    end

    local success, value = pcall(readfile, path)
    return success and type(value) == "string" and value or nil
end

ensureFolder(DIRECTORY)

local remoteVersion = httpGet(VERSION_URL):gsub("%s+$", "")
local localVersion = readText(DIRECTORY .. "/version.txt")
local mainExists = isfile(MAIN_PATH)
local needsUpdate = localVersion ~= remoteVersion or not mainExists

local manifest = HttpService:JSONDecode(httpGet(MANIFEST_URL))
if type(manifest) ~= "table" or type(manifest.files) ~= "table" then
    error("[Enhancement.gg] manifest.json is invalid", 0)
end

if needsUpdate then
    warn("[Enhancement.gg] updating to version " .. remoteVersion)

    for index, relativePath in ipairs(manifest.files) do
        if type(relativePath) ~= "string"
            or relativePath:sub(1, 1) == "/"
            or relativePath:find("..", 1, true)
        then
            error("[Enhancement.gg] rejected invalid manifest path at index " .. index, 0)
        end

        local content = httpGet(REPOSITORY .. relativePath)
        ensureParent(relativePath)
        writefile(DIRECTORY .. "/" .. relativePath, content)
    end

    writefile(DIRECTORY .. "/version.txt", remoteVersion)
    warn("[Enhancement.gg] update complete")
end

local source = readText(MAIN_PATH)
if not source then
    error("[Enhancement.gg] main.lua is missing after the update", 0)
end

local chunk, compileError = loadstring(source, "Enhancement.gg/main.lua")
if not chunk then
    error("[Enhancement.gg] main.lua compile failed: " .. tostring(compileError), 0)
end

return chunk()
