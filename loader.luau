-- ============================================================================
-- HeeYai Hub | ตัวโหลดหลัก (รันไฟล์เดียวเช็กเกมให้อัตโนมัติแล้วโหลดสคริปต์เฉพาะเกม)
-- วิธีรัน:
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/Ghosshushi/HeeYaiHub/main/loader.luau"))()
-- ============================================================================

local RAW_BASE = "https://raw.githubusercontent.com/Ghosshushi/HeeYaiHub/main/"

local GAMES = {
    {
        file = "games/NativeSoutherner.luau",
        title = "คนใต้เนทีฟ (Native Southerner)",
        gameIds = { 10775400864 },
        placeIds = { 129481103505596 },
    },
    -- เพิ่มเกมใหม่ได้ตรงนี้เลย เช่น:
    -- {
    --     file = "games/MyNextGame.luau",
    --     title = "ชื่อเกมใหม่",
    --     gameIds = { 1234567890 },
    --     placeIds = { 9876543210 },
    -- },
}

local function matchScriptPath()
    local gid = tonumber(game.GameId) or 0
    local pid = tonumber(game.PlaceId) or 0
    for _, entry in ipairs(GAMES) do
        if type(entry.placeIds) == "table" then
            for _, p in ipairs(entry.placeIds) do
                if tonumber(p) == pid then
                    return entry.file, entry.title
                end
            end
        end
        if type(entry.gameIds) == "table" then
            for _, g in ipairs(entry.gameIds) do
                if tonumber(g) == gid then
                    return entry.file, entry.title
                end
            end
        end
    end
    return "games/Universal.luau", "Universal"
end

getgenv().__HeeYaiHubLoaderBase = RAW_BASE
getgenv().__HeeYaiHubGames = GAMES

local targetFile, gameTitle = matchScriptPath()
local ok, body = pcall(game.HttpGet, game, RAW_BASE .. targetFile)
if not ok or type(body) ~= "string" or #body == 0 then
    warn("[HeeYai Hub] ดาวน์โหลดสคริปต์ไม่สำเร็จ (" .. tostring(targetFile) .. "): " .. tostring(body))
    return
end

local fn, compileErr = loadstring(body)
if not fn then
    warn("[HeeYai Hub] โค้ดมีข้อผิดพลาด (" .. tostring(gameTitle) .. "): " .. tostring(compileErr))
    return
end

fn()
