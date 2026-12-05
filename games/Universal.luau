-- ============================================================================
-- HeeYai Hub | Universal Fallback (เปิดเมื่อเข้าเกมที่ยังไม่ได้เพิ่มสคริปต์เฉพาะ)
-- ============================================================================

if getgenv().__HeeYaiHubCleanup then
    pcall(getgenv().__HeeYaiHubCleanup)
    getgenv().__HeeYaiHubCleanup = nil
end
if getgenv().__NS_AutoFishCleanup then
    pcall(getgenv().__NS_AutoFishCleanup)
    getgenv().__NS_AutoFishCleanup = nil
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    LocalPlayer = Players:GetPropertyChangedSignal("LocalPlayer"):Wait() and Players.LocalPlayer
end

local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
local SaveManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/SaveManager.lua"))()
local InterfaceManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/InterfaceManager.lua"))()

local function getGameName()
    local ok, info = pcall(function()
        return MarketplaceService:GetProductInfo(game.PlaceId)
    end)
    if ok and type(info) == "table" and info.Name then
        return tostring(info.Name)
    end
    return "Place " .. tostring(game.PlaceId)
end

local gameName = getGameName()

local Window = Fluent:CreateWindow({
    Title = "HeeYai",
    SubTitle = "Universal | ตัวเช็กเกม",
    TabWidth = 160,
    Size = UDim2.fromOffset(580, 440),
    Acrylic = false,
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.LeftControl
})

local Tabs = {
    Home = Window:AddTab({ Title = "ข้อมูลเกม", Icon = "gamepad-2" }),
    Tools = Window:AddTab({ Title = "เครื่องมือทั่วไป", Icon = "wrench" }),
    Settings = Window:AddTab({ Title = "ตั้งค่า", Icon = "settings" })
}

local Options = Fluent.Options
local scriptAlive = true
local conns = {}
local savedWalkSpeed, savedJumpPower

local function isAlive()
    if not scriptAlive or Fluent.Unloaded then return false end
    if STATE and STATE.alive and not STATE.alive() then return false end
    return true
end

local gamesList = getgenv().__HeeYaiHubGames or {
    { title = "คนใต้เนทีฟ (Native Southerner)" }
}
local supportedLines = {}
for idx, g in ipairs(gamesList) do
    table.insert(supportedLines, string.format("%d) %s", idx, g.title or g.file or "Game"))
end

Tabs.Home:AddParagraph({
    Title = "ยังไม่พบสคริปต์เฉพาะสำหรับเกมนี้",
    Content = string.format(
        "เกมปัจจุบัน: %s\nPlaceId: %s | GameId (Universe): %s\n\nรายชื่อเกมที่รองรับตอนนี้:\n%s\n\nกดปุ่มด้านล่างเพื่อคัดลอก ID เกมนี้ไว้ส่งเพิ่มเข้าสคริปต์ได้เลย!",
        gameName, tostring(game.PlaceId), tostring(game.GameId), table.concat(supportedLines, "\n")
    )
})

Tabs.Home:AddButton({
    Title = "คัดลอก PlaceId + GameId",
    Description = "คัดลอกข้อมูลเกมนี้ไปวางส่งต่อได้ทันที",
    Callback = function()
        local infoText = string.format("Game: %s | PlaceId: %d | GameId: %d", gameName, game.PlaceId, game.GameId)
        if type(setclipboard) == "function" then
            pcall(setclipboard, infoText)
            Fluent:Notify({ Title = "HeeYai Hub", Content = "คัดลอกแล้ว: " .. infoText, Duration = 5 })
        else
            Fluent:Notify({ Title = "HeeYai Hub", Content = infoText, Duration = 6 })
        end
    end
})

Tabs.Tools:AddToggle("UniAntiAfk", {
    Title = "กันหลุด AFK อัตโนมัติ",
    Default = true
})

Tabs.Tools:AddToggle("UniWalkOn", {
    Title = "ปรับความเร็วเดิน (WalkSpeed)",
    Default = false
})

Tabs.Tools:AddSlider("UniWalkSpeed", {
    Title = "ความเร็วเดิน",
    Default = 24,
    Min = 16,
    Max = 120,
    Rounding = 0
})

Tabs.Tools:AddToggle("UniJumpOn", {
    Title = "ปรับความสูงกระโดด (JumpPower)",
    Default = false
})

Tabs.Tools:AddSlider("UniJumpPower", {
    Title = "พลังกระโดด",
    Default = 65,
    Min = 50,
    Max = 200,
    Rounding = 0
})

Tabs.Tools:AddToggle("UniInfJump", {
    Title = "กระโดดกลางอากาศ (Infinite Jump)",
    Default = false
})

Tabs.Tools:AddToggle("UniNoclip", {
    Title = "เดินทะลุสิ่งกีดขวาง (Noclip)",
    Default = false
})

Tabs.Tools:AddButton({
    Title = "รีจอยเซิร์ฟเวอร์เดิม (Rejoin)",
    Callback = function()
        pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, game.JobId, LocalPlayer)
    end
})

Tabs.Tools:AddButton({
    Title = "ปิดสคริปต์ (Unload)",
    Callback = function()
        if getgenv().__HeeYaiHubCleanup then pcall(getgenv().__HeeYaiHubCleanup) end
    end
})

table.insert(conns, LocalPlayer.Idled:Connect(function()
    if not isAlive() or not (Options.UniAntiAfk and Options.UniAntiAfk.Value) then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end))

table.insert(conns, UserInputService.JumpRequest:Connect(function()
    if not isAlive() or not (Options.UniInfJump and Options.UniInfJump.Value) then return end
    local c = LocalPlayer.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    if h and h.Health > 0 then
        h:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end))

table.insert(conns, RunService.Stepped:Connect(function()
    if not isAlive() then return end
    local c = LocalPlayer.Character
    if not c then return end
    local h = c:FindFirstChildOfClass("Humanoid")
    if h and h.Health > 0 then
        if Options.UniWalkOn and Options.UniWalkOn.Value then
            if not savedWalkSpeed then savedWalkSpeed = h.WalkSpeed end
            h.WalkSpeed = tonumber(Options.UniWalkSpeed.Value) or 24
        elseif savedWalkSpeed then
            h.WalkSpeed = savedWalkSpeed
            savedWalkSpeed = nil
        end
        if Options.UniJumpOn and Options.UniJumpOn.Value then
            if h.UseJumpPower then
                if not savedJumpPower then savedJumpPower = h.JumpPower end
                h.JumpPower = tonumber(Options.UniJumpPower.Value) or 65
            end
        elseif savedJumpPower and h.UseJumpPower then
            h.JumpPower = savedJumpPower
            savedJumpPower = nil
        end
    end
    if Options.UniNoclip and Options.UniNoclip.Value then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
        end
    end
end))

local function cleanup()
    if not scriptAlive then return end
    scriptAlive = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    table.clear(conns)
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        if savedWalkSpeed then pcall(function() hum.WalkSpeed = savedWalkSpeed end) end
        if savedJumpPower and hum.UseJumpPower then pcall(function() hum.JumpPower = savedJumpPower end) end
    end
    if char then
        for _, pName in ipairs({ "HumanoidRootPart", "UpperTorso", "LowerTorso", "Torso" }) do
            local p = char:FindFirstChild(pName)
            if p and p:IsA("BasePart") then pcall(function() p.CanCollide = true end) end
        end
    end
    pcall(function() Fluent:Destroy() end)
end

getgenv().__HeeYaiHubCleanup = cleanup
getgenv().__NS_AutoFishCleanup = cleanup
if STATE and STATE.onCleanup then
    STATE.onCleanup(cleanup)
end

SaveManager:SetLibrary(Fluent)
InterfaceManager:SetLibrary(Fluent)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({})
InterfaceManager:SetFolder("HeeYai")
SaveManager:SetFolder("HeeYai/Universal")
InterfaceManager:BuildInterfaceSection(Tabs.Settings)
SaveManager:BuildConfigSection(Tabs.Settings)

Window:SelectTab(1)
Fluent:Notify({ Title = "HeeYai Hub | Universal", Content = "โหลดโหมดทั่วไปสำหรับ " .. gameName, Duration = 4 })
