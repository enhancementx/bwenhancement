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

local function fileMatchesManifest(relativePath: string, expectedSize: number?): boolean
    local content = readText(DIRECTORY .. "/" .. relativePath)
    if not content then
        return false
    end
    return expectedSize == nil or #content == expectedSize
end

ensureFolder(DIRECTORY)

local remoteVersion = httpGet(VERSION_URL):gsub("%s+$", "")
local localVersion = readText(DIRECTORY .. "/version.txt")
local mainExists = isfile(MAIN_PATH)
local forceUpdate = localVersion ~= remoteVersion or not mainExists

local manifest = HttpService:JSONDecode(httpGet(MANIFEST_URL))
if type(manifest) ~= "table" or type(manifest.files) ~= "table" then
    error("[Enhancement.gg] manifest.json is invalid", 0)
end

local sizes = type(manifest.sizes) == "table" and manifest.sizes or {}
local downloaded = 0
local repaired = 0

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
    local validLocal = fileMatchesManifest(relativePath, expectedSize)
    if forceUpdate or not validLocal then
        local content = httpGet(REPOSITORY .. relativePath)
        if type(expectedSize) == "number" and #content ~= expectedSize then
            error("[Enhancement.gg] size mismatch downloading " .. relativePath .. ": expected " .. expectedSize .. ", got " .. #content, 0)
        end

        ensureParent(relativePath)
        local outputPath = DIRECTORY .. "/" .. relativePath
        local writeOk, writeError = pcall(writefile, outputPath, content)
        if not writeOk then
            error("[Enhancement.gg] could not write " .. relativePath .. ": " .. tostring(writeError), 0)
        end
        if not fileMatchesManifest(relativePath, expectedSize) then
            error("[Enhancement.gg] local verification failed after writing " .. relativePath, 0)
        end

        downloaded += 1
        if validLocal then
            repaired += 1
        end
    end
end

if forceUpdate then
    writefile(DIRECTORY .. "/version.txt", remoteVersion)
end

if downloaded > 0 then
    warn("[Enhancement.gg] downloaded " .. downloaded .. " files; repaired " .. repaired .. " existing files; version " .. remoteVersion)
else
    warn("[Enhancement.gg] local files match version " .. remoteVersion)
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
