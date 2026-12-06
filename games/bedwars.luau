local URL = "https://luamoon.xyz/vpkirdltcxvblcduiorpcitcq/loader"
local rq = request or http_request or (syn and syn.request)

local function fetch()
    local lastError = "no response"
    for attempt = 1, 4 do
        local ok, body = pcall(game.HttpGet, game, URL, true)
        if ok and type(body) == "string" and #body > 0 then
            return body
        end
        lastError = "HttpGet: " .. tostring(body)

        if type(rq) == "function" then
            local sent, res = pcall(rq, { Url = URL, Method = "GET" })
            if sent and type(res) == "table" and res.StatusCode == 200 and type(res.Body) == "string" and #res.Body > 0 then
                return res.Body
            end
            lastError = lastError .. " / request: " .. (sent and ("HTTP " .. tostring(res and res.StatusCode)) or tostring(res))
        end

        task.wait(0.5 * attempt)
    end
    error("[Enhancement.gg] could not download the BedWars loader (" .. lastError .. ")", 0)
end

local source = fetch()
local chunk, compileError = loadstring(source, "Enhancement.gg/BedWarsLoader")
if not chunk then
    error("[Enhancement.gg] BedWars loader compile failed (" .. #source .. " bytes, probably incomplete): " .. tostring(compileError), 0)
end
return chunk()
