-- ============================================================================
-- HeeYai Hub | สคริปต์รวมทุกเกมในไฟล์เดียว (All-in-One Multi-Game Hub)
-- วิธีใช้งาน: รันไฟล์ "HeeYai_Hub.luau" เพียงไฟล์เดียว ตัวสคริปต์จะเช็กเกมให้อัตโนมัติ!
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
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    LocalPlayer = Players:GetPropertyChangedSignal("LocalPlayer"):Wait() and Players.LocalPlayer
end

-- ============================================================================
-- 1) รายชื่อเกมที่รองรับ (เพิ่มเกมใหม่ได้ที่ตารางนี้ + เพิ่มโมดูลใน GAME_MODULES)
-- ============================================================================
local HUB_GAMES = {
    {
        key = "NativeSoutherner",
        title = "คนใต้เนทีฟ (Native Southerner)",
        gameIds = { 10775400864 },
        placeIds = { 129481103505596 },
    },
    -- ตัวอย่างการเพิ่มเกมใหม่:
    -- {
    --     key = "MyNextGame",
    --     title = "ชื่อเกมใหม่",
    --     gameIds = { 1234567890 },
    --     placeIds = { 9876543210 },
    -- },
}

-- ============================================================================
-- 2) Hub Context & Loader กลาง
-- ============================================================================
local HubCtx = {
    Version = "2.0-MultiGame",
    PlaceId = game.PlaceId,
    GameId = game.GameId,
    Games = HUB_GAMES,
}

function HubCtx.GetGameName()
    local ok, info = pcall(function()
        return MarketplaceService:GetProductInfo(game.PlaceId)
    end)
    if ok and type(info) == "table" and info.Name then
        return tostring(info.Name)
    end
    return "Place " .. tostring(game.PlaceId)
end

function HubCtx.LoadFluent()
    local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
    local SaveManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/SaveManager.lua"))()
    local InterfaceManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/InterfaceManager.lua"))()
    return Fluent, SaveManager, InterfaceManager
end

function HubCtx.RegisterCleanup(fn)
    getgenv().__HeeYaiHubCleanup = fn
    getgenv().__NS_AutoFishCleanup = fn
    if STATE and STATE.onCleanup then
        STATE.onCleanup(fn)
    end
end

local function matchGameEntry()
    local gid = tonumber(game.GameId) or 0
    local pid = tonumber(game.PlaceId) or 0
    for _, entry in ipairs(HUB_GAMES) do
        if type(entry.placeIds) == "table" then
            for _, p in ipairs(entry.placeIds) do
                if tonumber(p) == pid then return entry end
            end
        end
        if type(entry.gameIds) == "table" then
            for _, g in ipairs(entry.gameIds) do
                if tonumber(g) == gid then return entry end
            end
        end
    end
    return nil
end

local GAME_MODULES = {}

-- ============================================================================
-- 3) โมดูลเกม: Universal Fallback (เปิดเมื่อเข้าเกมที่ยังไม่ได้เพิ่มสคริปต์เฉพาะ)
-- ============================================================================
GAME_MODULES.Universal = function(ctx)
    local Fluent, SaveManager, InterfaceManager = ctx.LoadFluent()
    local gameName = ctx.GetGameName()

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

    local supportedLines = {}
    for idx, g in ipairs(ctx.Games) do
        table.insert(supportedLines, string.format("%d) %s", idx, g.title))
    end

    Tabs.Home:AddParagraph({
        Title = "ยังไม่พบสคริปต์เฉพาะสำหรับเกมนี้",
        Content = string.format(
            "เกมปัจจุบัน: %s\nPlaceId: %s | GameId (Universe): %s\n\nรายชื่อเกมที่รองรับตอนนี้:\n%s\n\nกดปุ่มด้านล่างเพื่อคัดลอก ID เกมนี้ไว้ส่งเพิ่มเข้าสคริปต์ได้เลย!",
            gameName, tostring(ctx.PlaceId), tostring(ctx.GameId), table.concat(supportedLines, "\n")
        )
    })

    Tabs.Home:AddButton({
        Title = "คัดลอก PlaceId + GameId",
        Description = "คัดลอกข้อมูลเกมนี้ไปวางส่งต่อได้ทันที",
        Callback = function()
            local infoText = string.format("Game: %s | PlaceId: %d | GameId: %d", gameName, ctx.PlaceId, ctx.GameId)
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

    ctx.RegisterCleanup(cleanup)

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
end

-- ============================================================================
-- 4) โมดูลเกม: คนใต้เนทีฟ (Native Southerner)
-- ============================================================================
GAME_MODULES.NativeSoutherner = function(HubCtx)
    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local CollectionService = game:GetService("CollectionService")
    local RunService = game:GetService("RunService")
    local VirtualUser = game:GetService("VirtualUser")
    
    local LocalPlayer = Players.LocalPlayer
    
    local function getRemote(name)
        local folder = ReplicatedStorage:FindFirstChild("Remotes")
        return folder and folder:FindFirstChild(name) or nil
    end
    
    -- ตัวจำลอง ReelSim (ตรงกับ ReplicatedStorage.Shared.ReelSim)
    local MOOD = {
        GAP = {1, 2.6},
        WEIGHT = {burst = 0.42, tired = 0.3, shake = 0.28},
        burst = {SPEED = 2, LOSS = 1.3, DUR = {0.45, 0.95}},
        tired = {SPEED = 0.35, ZONE = 1.45, GAIN = 1.8, DUR = {1.3, 2.3}},
        shake = {AMP = 0.05, HZ = 6.5, DUR = {0.7, 1.2}},
        heavy = {BURST_W = 2, TIRED_W = 0.6, GAIN = 0.88, BURST_SPEED = 1.2, GAP = 0.75},
    }
    
    local ReelSim = {
        STEP = 0.016666666666666666,
        ACCEL = 2.6,
        DAMPING = 0.92,
        MAX_TOGGLES = 1500,
        TOLERANCE = 0.04,
    }
    
    function ReelSim.maxSteps(p)
        return math.ceil((tonumber(p.timeout) or 60) / ReelSim.STEP)
    end
    
    function ReelSim.new(p)
        local s = {
            zoneVel = 0,
            fishPos = 0.5,
            fishTarget = 0.5,
            nextTurn = 0,
            steps = 0,
            inside = false,
            shown = 0.5,
            p = p,
            rng = Random.new(p.seed or 1),
            zonePos = 0.5 - p.zoneSize / 2,
            progress = p.startProgress,
            zs = p.zoneSize,
        }
        if p.v2 then
            s.heavy = s.rng:NextNumber() < (tonumber(p.heavyChance) or 0)
            s.mood = "calm"
            s.moodLeft = s.rng:NextNumber(MOOD.GAP[1], MOOD.GAP[2]) * 0.6
            s.moods = 0
            s.zoneK = 1
            s.t = 0
            s.tension = 0
            s.broken = false
        end
        return s
    end
    
    function ReelSim.step(s, hold)
        local p = s.p
        local STEP = ReelSim.STEP
        if p.v2 then
            local heavy = MOOD.heavy
            s.t = s.t + STEP
            s.moodLeft = s.moodLeft - STEP
            if s.moodLeft <= 0 then
                if s.mood == "calm" then
                    local burst = MOOD.WEIGHT.burst
                    local tired = MOOD.WEIGHT.tired
                    local shake = MOOD.WEIGHT.shake
                    if s.heavy then
                        burst = burst * heavy.BURST_W
                        tired = tired * heavy.TIRED_W
                    end
                    local r = s.rng:NextNumber() * (burst + tired + shake)
                    if r <= burst then
                        s.mood = "burst"
                    elseif r <= burst + tired then
                        s.mood = "tired"
                    else
                        s.mood = "shake"
                    end
                    local dur = MOOD[s.mood].DUR
                    s.moodLeft = s.rng:NextNumber(dur[1], dur[2])
                    s.moods = s.moods + 1
                    if s.mood == "burst" then
                        s.fishTarget = s.fishPos < 0.5 and s.rng:NextNumber(0.85, 0.97) or s.rng:NextNumber(0.03, 0.15)
                        s.nextTurn = s.moodLeft
                    end
                else
                    s.mood = "calm"
                    local gap = s.rng:NextNumber(MOOD.GAP[1], MOOD.GAP[2])
                    s.moodLeft = gap * (s.heavy and heavy.GAP or 1)
                end
            end
    
            local targetK = (s.mood == "tired") and MOOD.tired.ZONE or 1
            s.zoneK = s.zoneK + math.clamp(targetK - s.zoneK, -2 * STEP, 2 * STEP)
            local zs = math.min(p.zoneSize * s.zoneK, 0.6)
    
            local accel = hold and ReelSim.ACCEL or -ReelSim.ACCEL
            s.zoneVel = (s.zoneVel + accel * STEP) * ReelSim.DAMPING
            s.zonePos = s.zonePos + s.zoneVel * STEP
            if s.zonePos < 0 then
                s.zonePos = 0
                s.zoneVel = 0
            elseif s.zonePos > 1 - zs then
                s.zonePos = 1 - zs
                s.zoneVel = 0
            end
    
            local fSpeed = p.fishSpeed
            if s.mood == "burst" then
                fSpeed = fSpeed * (MOOD.burst.SPEED * (s.heavy and heavy.BURST_SPEED or 1))
            elseif s.mood == "tired" then
                fSpeed = fSpeed * MOOD.tired.SPEED
            elseif s.mood == "shake" then
                fSpeed = fSpeed * 0.5
            end
    
            if s.mood ~= "burst" then
                s.nextTurn = s.nextTurn - STEP
                if s.nextTurn <= 0 then
                    s.fishTarget = s.rng:NextNumber(0.05, 0.95)
                    local nt = p.fishTurnEvery * s.rng:NextNumber(0.6, 1.4)
                    s.nextTurn = nt * (s.mood == "tired" and 2 or 1)
                end
            end
    
            local maxMove = fSpeed * STEP
            s.fishPos = s.fishPos + math.clamp(s.fishTarget - s.fishPos, -maxMove, maxMove)
            local shown = s.fishPos
            if s.mood == "shake" then
                shown = shown + MOOD.shake.AMP * math.sin(s.t * 2 * math.pi * MOOD.shake.HZ)
            end
            s.shown = math.clamp(shown, 0, 1)
            local inside = (s.zonePos <= s.shown) and (s.shown <= s.zonePos + zs)
            local gain = p.gainPerSec * ((s.mood == "tired") and MOOD.tired.GAIN or 1) * (s.heavy and heavy.GAIN or 1)
            local loss = p.lossPerSec * ((s.mood == "burst") and MOOD.burst.LOSS or 1)
            s.progress = s.progress + (inside and gain or -loss) * STEP
            s.steps = s.steps + 1
            s.inside = inside
            s.zs = zs
            local breakAt = tonumber(p.breakAt)
            if breakAt then
                s.tension = math.min(1, s.t / breakAt)
                if s.t >= breakAt then
                    s.broken = true
                end
            end
            return inside
        else
            local accel = hold and ReelSim.ACCEL or -ReelSim.ACCEL
            s.zoneVel = (s.zoneVel + accel * STEP) * ReelSim.DAMPING
            s.zonePos = s.zonePos + s.zoneVel * STEP
            if s.zonePos < 0 then
                s.zonePos = 0
                s.zoneVel = 0
            elseif s.zonePos > 1 - p.zoneSize then
                s.zonePos = 1 - p.zoneSize
                s.zoneVel = 0
            end
            s.nextTurn = s.nextTurn - STEP
            if s.nextTurn <= 0 then
                s.fishTarget = s.rng:NextNumber(0.05, 0.95)
                s.nextTurn = p.fishTurnEvery * s.rng:NextNumber(0.6, 1.4)
            end
            local maxMove = p.fishSpeed * STEP
            s.fishPos = s.fishPos + math.clamp(s.fishTarget - s.fishPos, -maxMove, maxMove)
            local inside = (s.zonePos <= s.fishPos) and (s.fishPos <= s.zonePos + p.zoneSize)
            s.progress = s.progress + (inside and p.gainPerSec or -p.lossPerSec) * STEP
            s.steps = s.steps + 1
            s.inside = inside
            return inside
        end
    end
    
    function ReelSim.validTrace(toggles, maxSteps)
        if type(toggles) ~= "table" or #toggles > ReelSim.MAX_TOGGLES then
            return false
        end
        local prev = -1
        for i = 1, #toggles do
            local v = toggles[i]
            if type(v) ~= "number" or v ~= v or v % 1 ~= 0 or v <= prev or v > maxSteps then
                return false
            end
            prev = v
        end
        return true
    end
    
    function ReelSim.replay(p, toggles, stepLimit)
        local s = ReelSim.new(p)
        local maxS = math.min(stepLimit or math.huge, ReelSim.maxSteps(p))
        local holding = false
        local idx = 1
        while s.steps < maxS do
            while toggles[idx] ~= nil and toggles[idx] <= s.steps do
                holding = not holding
                idx = idx + 1
            end
            ReelSim.step(s, holding)
            if s.broken then
                return false, s.steps
            end
            if s.progress >= 1 - ReelSim.TOLERANCE then
                return true, s.steps
            end
            if s.progress <= -ReelSim.TOLERANCE then
                return false, s.steps
            end
        end
        return false, s.steps
    end
    
    local Fluent, SaveManager, InterfaceManager = HubCtx.LoadFluent()
    
    local Window = Fluent:CreateWindow({
        Title = "HeeYai",
        SubTitle = "คนใต้เนทีฟ",
        TabWidth = 160,
        Size = UDim2.fromOffset(610, 490),
        Acrylic = false,
        Theme = "Dark",
        MinimizeKey = Enum.KeyCode.RightControl
    })
    
    local Tabs = {
        Rich = Window:AddTab({ Title = "รวยเร็วอัตโนมัติ", Icon = "dollar-sign" }),
        Fish = Window:AddTab({ Title = "ตกปลาอัตโนมัติ", Icon = "home" }),
        Rubber = Window:AddTab({ Title = "กรีดยาง", Icon = "scissors" }),
        Crab = Window:AddTab({ Title = "ดักปู", Icon = "anchor" }),
        Orchard = Window:AddTab({ Title = "ฟาร์มผลไม้", Icon = "trees" }),
        Quests = Window:AddTab({ Title = "เควส & รายวัน", Icon = "gift" }),
        Teleport = Window:AddTab({ Title = "วาร์ป & ขาย", Icon = "map-pin" }),
        Settings = Window:AddTab({ Title = "ตั้งค่า", Icon = "settings" })
    }
    
    local Options = Fluent.Options
    
    local scriptAlive = true
    local connections = {}
    
    local function isAlive()
        if not scriptAlive or Fluent.Unloaded then
            return false
        end
        if STATE and STATE.alive and not STATE.alive() then
            return false
        end
        return true
    end
    
    local startMoney = tonumber(LocalPlayer:GetAttribute("Money")) or 0
    local state = {
        richStatus = "พร้อมทำงาน (คลิกเดียวเริ่มฟาร์ม)",
        richPhase = "-",
        richCycles = 0,
        kaitunGoalText = "-",
        kaitunBought = 0,
        nextTrapTakeTry = 0,
        nextBoatTry = 0,
        status = "พร้อมใช้งาน",
        caught = 0,
        lastFish = "-",
        rubberStatus = "พร้อมใช้งาน",
        rubberTapped = 0,
        crabStatus = "พร้อมใช้งาน",
        crabPulled = 0,
        orchardStatus = "พร้อมใช้งาน",
        orchardCut = 0,
        activeCastId = nil,
        biteData = nil,
        lostData = nil,
        cancelTravel = false,
    }
    
    local function levelCFrame(pos, lookPos)
        if lookPos then
            local flat = Vector3.new(lookPos.X - pos.X, 0, lookPos.Z - pos.Z)
            if flat.Magnitude > 0.05 then
                return CFrame.lookAt(pos, pos + flat.Unit)
            end
        end
        return CFrame.new(pos)
    end
    
    local function flattenCF(cf)
        local pos = cf.Position
        local lv = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
        if lv.Magnitude > 0.01 then
            return CFrame.lookAt(pos, pos + lv.Unit)
        end
        return CFrame.new(pos)
    end
    
    local function isImprisoned(char)
        if LocalPlayer:GetAttribute("Jailed") == true or LocalPlayer:GetAttribute("InJail") == true then
            return true, "Jailed"
        end
        local arrestState = LocalPlayer:GetAttribute("ArrestState")
        if type(arrestState) == "string" and arrestState ~= "" then
            return true, arrestState
        end
        local c = char or LocalPlayer.Character
        if c and c:GetAttribute("Cuffed") == true then
            return true, "Cuffed"
        end
        return false, nil
    end
    
    local function getNearestGuardDist(pos)
        local minDist = math.huge
        local alert = false
        for _, npc in ipairs(CollectionService:GetTagged("OrchardOwnerNpc")) do
            local np = npc:IsA("Model") and npc:GetPivot().Position or (npc:IsA("BasePart") and npc.Position)
            if np then
                local d = (np - pos).Magnitude
                if d < minDist then minDist = d end
                if npc:GetAttribute("ShotVictim") == LocalPlayer.UserId or npc:GetAttribute("HL_User") == LocalPlayer.UserId then
                    alert = true
                end
            end
        end
        return minDist, alert
    end
    
    local function dismountIfSeated(char, hum, hrp)
        if not hum or not hum.SeatPart then return end
        for _ = 1, 10 do
            if not hum.SeatPart or not hum.Parent then break end
            hum.Sit = false
            hum.Jump = true
            task.wait(0.1)
        end
        if hrp and hrp.Parent then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            -- ยกตัวพ้นคอลไลเดอร์เบาะรถ/เรือ เพื่อไม่ให้นั่งกลับซ้ำหรือหมุนชนรถ
            hrp.CFrame = flattenCF(hrp.CFrame) + Vector3.new(0, 3.5, 0)
            task.wait(0.15)
        end
    end
    
    local waterFloorPart = nil
    
    local function hideWaterFloor()
        if waterFloorPart and waterFloorPart.Parent then
            waterFloorPart.CanCollide = false
            waterFloorPart.CFrame = CFrame.new(0, -500, 0)
        end
    end
    
    local function destroyWaterFloor()
        if waterFloorPart then
            pcall(function() waterFloorPart:Destroy() end)
            waterFloorPart = nil
        end
    end
    
    -- วางพื้นล่องหนเหนือผิวน้ำ (Y=1.8, ผิวบน 2.3) เพื่อไม่ให้ SwimWet ทำงานหรือจมน้ำตายเวลาเก็บไซปู/เดินข้างกะชัง
    local function ensureWaterFloor(x, z, floorY)
        local antiOn = (not Options.AntiDrown) or (Options.AntiDrown.Value == true)
        if not antiOn then
            hideWaterFloor()
            return nil
        end
        if not waterFloorPart or not waterFloorPart.Parent then
            local old = workspace:FindFirstChild("__HeeYaiWaterFloor")
            if old then pcall(function() old:Destroy() end) end
            local p = Instance.new("Part")
            p.Name = "__HeeYaiWaterFloor"
            p.Anchored = true
            p.CanCollide = true
            p.Transparency = 1
            p.Size = Vector3.new(40, 1, 40)
            p.Material = Enum.Material.SmoothPlastic
            p.Parent = workspace
            waterFloorPart = p
        end
        waterFloorPart.CanCollide = true
        waterFloorPart.CFrame = CFrame.new(x, floorY or 1.8, z)
        return waterFloorPart
    end
    
    local function antiDrownStep(char, hum, hrp)
        if not char or not hum or not hrp or hum.Health <= 0 then return end
        if (Options.AntiDrown and not Options.AntiDrown.Value) or hum.SeatPart or isImprisoned(char) then
            hideWaterFloor()
            return
        end
        local pos = hrp.Position
        local isWet = LocalPlayer:GetAttribute("SwimWet") == true or hum:GetState() == Enum.HumanoidStateType.Swimming
        if pos.Z < 440 or isWet then
            ensureWaterFloor(pos.X, pos.Z, 1.8)
            if isWet or pos.Y < 4.4 then
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.CFrame = flattenCF(hrp.CFrame) + Vector3.new(0, math.max(0.8, 5.4 - pos.Y), 0)
            end
        else
            hideWaterFloor()
        end
    end
    
    -- เดินทางแบบตรงแนว พร้อม Raycast พื้น + noclip กันชนสิ่งกีดขวาง + ตัวตรงไม่บิดมั่ว + พื้นกันจมน้ำ
    local function directMoveTo(targetCF, activeFn, statusFn)
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not char or not hum or hum.Health <= 0 or not hrp then return false end
        if isImprisoned(char) then return false end
    
        local goalCF = flattenCF(targetCF)
        local dest = goalCF.Position
        if dest.Z < 440 and (not Options.AntiDrown or Options.AntiDrown.Value) then
            ensureWaterFloor(dest.X, dest.Z, 1.8)
            if dest.Y < 5.4 then
                dest = Vector3.new(dest.X, 5.4, dest.Z)
                goalCF = levelCFrame(dest, dest + goalCF.LookVector)
            end
        end
    
        local totalDist = (Vector3.new(dest.X, 0, dest.Z) - Vector3.new(hrp.Position.X, 0, hrp.Position.Z)).Magnitude
        if totalDist <= 10 then
            if dest.Z < 440 then ensureWaterFloor(dest.X, dest.Z, 1.8) end
            hrp.CFrame = goalCF
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            task.wait(0.35)
            return true
        end
    
        local speed = (Options.TravelSpeed and tonumber(Options.TravelSpeed.Value)) or 16
        local maxSafeSpeed = (totalDist > 90) and 15.8 or 17.5
        if hum.WalkSpeed > 0.5 and hum.WalkSpeed < 14 then
            maxSafeSpeed = math.min(maxSafeSpeed, math.max(7.2, hum.WalkSpeed - 0.3))
        end
        speed = math.min(speed, maxSafeSpeed)
        local maxTime = math.max(12, (totalDist / math.max(7, speed)) * 2.5 + 8)
        local t0 = os.clock()
        local last = t0
        local nextUi = 0
        local bestDistSoFar = totalDist
        local lastProgressAt = t0
        local lastExpectedPos = nil
    
        local exclude = { char }
        for _, folderName in ipairs({ "Vehicles", "OrchardFruit", "OrchardDropped", "RoleNPCs", "CrabTraps" }) do
            local f = workspace:FindFirstChild(folderName)
            if f then table.insert(exclude, f) end
        end
        if waterFloorPart then table.insert(exclude, waterFloorPart) end
        local map = workspace:FindFirstChild("Map")
        local veg = map and map:FindFirstChild("Vegetation")
        if veg then table.insert(exclude, veg) end
    
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = exclude
        rp.IgnoreWater = false
    
        local prevAutoRotate = hum.AutoRotate
        hum.AutoRotate = false
        local smoothY = math.max(hrp.Position.Y, hrp.Position.Z < 440 and 5.4 or 4.0)
    
        local noclipConn = RunService.Stepped:Connect(function()
            if not char.Parent then return end
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then
                    part.CanCollide = false
                end
            end
        end)
    
        local function finishMove(ok)
            pcall(function() noclipConn:Disconnect() end)
            pcall(function()
                if hum and hum.Parent and not hum.SeatPart then
                    hum.AutoRotate = true
                else
                    hum.AutoRotate = prevAutoRotate
                end
            end)
            if char.Parent then
                for _, pName in ipairs({ "HumanoidRootPart", "UpperTorso", "LowerTorso", "Torso" }) do
                    local p = char:FindFirstChild(pName)
                    if p and p:IsA("BasePart") then p.CanCollide = true end
                end
            end
            if hrp.Parent then
                if ok then
                    if dest.Z < 440 then ensureWaterFloor(dest.X, dest.Z, 1.8) end
                    hrp.CFrame = goalCF
                else
                    if hrp.Position.Z < 440 then ensureWaterFloor(hrp.Position.X, hrp.Position.Z, 1.8) end
                    hrp.CFrame = flattenCF(hrp.CFrame)
                end
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
            end
            if ok then task.wait(0.45) end
            return ok
        end
    
        while isAlive() and not state.cancelTravel do
            if activeFn and not activeFn() then return finishMove(false) end
            if not char.Parent or hum.Health <= 0 or isImprisoned(char) then return finishMove(false) end
    
            local now = os.clock()
            if now - t0 > maxTime then
                return finishMove(false)
            end
            local dt = math.min(now - last, 0.05)
            last = now
    
            local cur = hrp.Position
            if lastExpectedPos and (Vector3.new(cur.X, 0, cur.Z) - Vector3.new(lastExpectedPos.X, 0, lastExpectedPos.Z)).Magnitude > 22 then
                -- โดนเซิร์ฟเวอร์ดึงกลับไกล ให้หยุดและจัดเส้นทางใหม่จากตำแหน่งปัจจุบัน
                task.wait(0.6)
                return finishMove(false)
            end
            local flatDiff = Vector3.new(dest.X - cur.X, 0, dest.Z - cur.Z)
            local flatDist = flatDiff.Magnitude
    
            if flatDist < 2.5 then
                return finishMove(true)
            end
    
            -- ตรวจจับว่าโดนเซิร์ฟเวอร์ดึงกลับค้างหรือไม่ (ถ้า 1.25 วิ ระยะไม่ลด -> พักระดับพื้นเดิมและลดความเร็วลง)
            if flatDist < bestDistSoFar - 2.0 then
                bestDistSoFar = flatDist
                lastProgressAt = now
            elseif now - lastProgressAt > 1.25 then
                speed = math.max(14, speed - 2)
                local holdEnd = os.clock() + 0.65
                while os.clock() < holdEnd and isAlive() and not state.cancelTravel and hrp.Parent do
                    if activeFn and not activeFn() then return finishMove(false) end
                    local pNow = hrp.Position
                    if pNow.Z < 440 then ensureWaterFloor(pNow.X, pNow.Z, 1.8) end
                    local minHoldY = pNow.Z < 440 and 5.4 or 4.0
                    local holdPos = Vector3.new(pNow.X, math.max(smoothY, minHoldY), pNow.Z)
                    hrp.CFrame = levelCFrame(holdPos, holdPos + goalCF.LookVector)
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    hrp.AssemblyAngularVelocity = Vector3.zero
                    RunService.Heartbeat:Wait()
                end
                last = os.clock()
                lastProgressAt = last
                bestDistSoFar = (Vector3.new(dest.X - hrp.Position.X, 0, dest.Z - hrp.Position.Z)).Magnitude
                continue
            end
    
            if statusFn and now >= nextUi then
                statusFn(math.floor(flatDist))
                nextUi = now + 0.35
            end
    
            local step = flatDiff.Unit * math.min(flatDist, speed * dt)
            local nx, nz = cur.X + step.X, cur.Z + step.Z
            local minSeaY = (nz < 440) and 5.4 or 4.0
            if nz < 440 then
                ensureWaterFloor(nx, nz, 1.8)
            end
    
            local probeStartY = math.max(cur.Y + 3.0, math.max(dest.Y, minSeaY) + 3.0)
            local hit = workspace:Raycast(Vector3.new(nx, probeStartY, nz), Vector3.new(0, -28, 0), rp)
            local targetY
            if hit and (hit.Instance.CanCollide or hit.Instance == workspace.Terrain) then
                -- กันไต่ขึ้นหลังคา/วัตถุสูงเกินจำเป็นถ้าปลายทางอยู่ระดับพื้นล่าง
                local groundY = hit.Position.Y + 3.0
                if groundY > math.max(cur.Y, dest.Y) + 6.5 then
                    targetY = math.max(dest.Y, minSeaY)
                else
                    targetY = math.max(groundY, minSeaY)
                end
            else
                targetY = math.max(dest.Y, minSeaY)
            end
            local maxVertStep = math.max(18, speed) * dt
            smoothY = smoothY + math.clamp(targetY - smoothY, -maxVertStep, maxVertStep)
    
            local nextPos = Vector3.new(nx, smoothY, nz)
            lastExpectedPos = nextPos
            if flatDist > 3.2 then
                hrp.CFrame = levelCFrame(nextPos, Vector3.new(dest.X, smoothY, dest.Z))
            else
                hrp.CFrame = levelCFrame(nextPos, nextPos + goalCF.LookVector)
            end
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            RunService.Heartbeat:Wait()
        end
        return finishMove(false)
    end
    
    -- ตัวช่วยเดินทางอัจฉริยะ (แยกสะพานไม้ฝั่งตะวันตก X=0 และฝั่งตะวันออก Boardwalk2 X=418 เพื่อไม่ติดแพ/ไม่ตกน้ำ)
    local function isEastSideX(x)
        return (tonumber(x) or 0) >= 210
    end
    
    local function isEastPlotSide()
        local map = workspace:FindFirstChild("Map")
        local plots = map and map:FindFirstChild("Plots")
        if plots then
            for _, plot in ipairs(plots:GetChildren()) do
                local anc = plot:FindFirstChild("Anchor")
                if anc and anc:IsA("BasePart") and anc:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                    return isEastSideX(anc.Position.X)
                end
            end
        end
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        return hrp and isEastSideX(hrp.Position.X) or false
    end
    
    local function safeMoveToOnce(targetCF, activeFn, statusFn)
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not char or not hum or hum.Health <= 0 or not hrp then return false end
        if isImprisoned(char) then return false end
    
        dismountIfSeated(char, hum, hrp)
        if not char.Parent or hum.Health <= 0 then return false end
    
        local goalCF = flattenCF(targetCF)
        local cur = hrp.Position
        local dest = goalCF.Position
        local flatDist = (Vector3.new(dest.X, 0, dest.Z) - Vector3.new(cur.X, 0, cur.Z)).Magnitude
    
        local curEast = isEastSideX(cur.X)
        local destEast = isEastSideX(dest.X)
        local curBwX = curEast and 418 or 0
        local destBwX = destEast and 418 or 0
    
        local curInSea = cur.Z < 425
        local destInSea = dest.Z < 425
    
        if curInSea and not destInSea then
            -- จากทะเลขึ้นเกาะ: ออกทางสะพานไม้ฝั่งที่อยู่ -> ขึ้น BeachRamp
            if math.abs(cur.X - curBwX) > 24 then
                local okE = directMoveTo(levelCFrame(Vector3.new(curBwX, 6.0, math.clamp(cur.Z, -20, 412)), dest), activeFn, statusFn)
                if not okE then return false end
            end
            local okR = directMoveTo(levelCFrame(Vector3.new(curBwX, 9.5, 442), dest), activeFn, statusFn)
            if not okR then return false end
        elseif not curInSea and destInSea then
            -- จากเกาะลงทะเล/ตลาด/แพ: เดินบนเกาะมาเข้า BeachRamp ฝั่งเป้าหมาย -> ลงสะพานไม้ฝั่งเป้าหมาย
            local okR = directMoveTo(levelCFrame(Vector3.new(destBwX, 9.5, 442), Vector3.new(destBwX, 6.0, -20)), activeFn, statusFn)
            if not okR then return false end
            local exitZ = math.clamp(dest.Z, -24, 412)
            if math.abs(exitZ - 442) > 15 or math.abs(dest.X - destBwX) > 22 then
                local okB = directMoveTo(levelCFrame(Vector3.new(destBwX, 6.0, exitZ), dest), activeFn, statusFn)
                if not okB then return false end
            end
        elseif curInSea and destInSea then
            if curEast ~= destEast then
                -- ข้ามฝั่งทะเลตะวันออก<->ตะวันตก ผ่าน Ramp + เกาะ + Ramp อีกฝั่ง เพื่อไม่ติดรั้วแพ/เรือกลางทะเล
                if math.abs(cur.X - curBwX) > 24 then
                    local okE = directMoveTo(levelCFrame(Vector3.new(curBwX, 6.0, math.clamp(cur.Z, -20, 412)), Vector3.new(curBwX, 9.5, 442)), activeFn, statusFn)
                    if not okE then return false end
                end
                if not directMoveTo(levelCFrame(Vector3.new(curBwX, 9.5, 442), Vector3.new(destBwX, 9.5, 442)), activeFn, statusFn) then return false end
                if not directMoveTo(levelCFrame(Vector3.new(destBwX, 9.5, 442), Vector3.new(destBwX, 6.0, -20)), activeFn, statusFn) then return false end
                local exitZ = math.clamp(dest.Z, -24, 412)
                if not directMoveTo(levelCFrame(Vector3.new(destBwX, 6.0, exitZ), dest), activeFn, statusFn) then return false end
            elseif flatDist > 55 and (math.abs(cur.X - curBwX) > 24 or math.abs(dest.X - destBwX) > 24) then
                -- อยู่ทะเลฝั่งเดียวกันแต่ไกล -> วิ่งผ่านสะพานไม้แกน curBwX
                if math.abs(cur.X - curBwX) > 24 then
                    local okE = directMoveTo(levelCFrame(Vector3.new(curBwX, 6.0, math.clamp(cur.Z, -20, 412)), dest), activeFn, statusFn)
                    if not okE then return false end
                end
                local exitZ = math.clamp(dest.Z, -24, 412)
                local okB = directMoveTo(levelCFrame(Vector3.new(curBwX, 6.0, exitZ), dest), activeFn, statusFn)
                if not okB then return false end
            end
        end
    
        return directMoveTo(goalCF, activeFn, statusFn)
    end
    
    local function safeMoveTo(targetCF, activeFn, statusFn)
        for attempt = 1, 2 do
            if safeMoveToOnce(targetCF, activeFn, statusFn) then
                return true
            end
            if state.cancelTravel or (activeFn and not activeFn()) or isImprisoned(LocalPlayer.Character) then
                return false
            end
            if attempt == 1 then task.wait(0.6) end
        end
        return false
    end
    
    local function getMyRaftCFrame()
        local map = workspace:FindFirstChild("Map")
        local plots = map and map:FindFirstChild("Plots")
        if not plots then return nil, nil end
        for _, plot in ipairs(plots:GetChildren()) do
            local anc = plot:FindFirstChild("Anchor")
            if anc and anc:IsA("BasePart") and anc:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                -- หาขอบแพด้านนอก (ไม่ติดหลังคาในบ้าน) เพื่อตกปลาได้ทันที
                local sideDeck = plot:FindFirstChild("Walk_SideDeck_N", true) or plot:FindFirstChild("Walk_SideDeck_P", true)
                if sideDeck and sideDeck:IsA("BasePart") then
                    local dx = sideDeck.Position.X - anc.Position.X
                    local outDir = Vector3.new(dx >= 0 and 1 or -1, 0, 0)
                    local pos = sideDeck.Position + Vector3.new(0, 3.3, 0)
                    return CFrame.lookAt(pos, pos + outDir), outDir
                end
                return flattenCF(anc.CFrame * CFrame.new(0, 6, 0)), Vector3.new(-1, 0, 0)
            end
        end
        return nil, nil
    end
    
    local function getMyRaftRackCFrame()
        local ct = workspace:FindFirstChild("CrabTraps")
        local rackFolder = ct and ct:FindFirstChild("Racks_" .. tostring(LocalPlayer.UserId))
        if rackFolder then
            for _, m in ipairs(rackFolder:GetChildren()) do
                if m:IsA("Model") then
                    return flattenCF(m:GetPivot()) + Vector3.new(0, 3.0, 0)
                elseif m:IsA("BasePart") then
                    return flattenCF(m.CFrame) + Vector3.new(0, 3.0, 0)
                end
            end
        end
        local map = workspace:FindFirstChild("Map")
        local plots = map and map:FindFirstChild("Plots")
        if plots then
            for _, plot in ipairs(plots:GetChildren()) do
                local anc = plot:FindFirstChild("Anchor")
                if anc and anc:IsA("BasePart") and anc:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                    return flattenCF(anc.CFrame * CFrame.new(8, 3, -11))
                end
            end
        end
        return getMyRaftCFrame()
    end
    
    local function findPos(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Model") then return inst:GetPivot().Position end
        return nil
    end
    
    local function getLandmarkCFrame(key)
        local map = workspace:FindFirstChild("Map")
        local vil = map and map:FindFirstChild("Village")
        local isl = map and map:FindFirstChild("Island")
        if key == "raft" then
            local cf = getMyRaftCFrame()
            return cf
        elseif key == "market" then
            local east = isEastPlotSide()
            local rn = workspace:FindFirstChild("RoleNPCs")
            local buyerName = east and "NPC_fish_buyer#2" or "NPC_fish_buyer"
            local buyer = rn and (rn:FindFirstChild(buyerName) or rn:FindFirstChild("NPC_fish_buyer"))
            local bp = findPos(buyer)
            if bp and isEastSideX(bp.X) == east then
                return CFrame.new(bp + Vector3.new(-1.5, 2.5, 3.5))
            end
            if east then
                local p2h = map and map:FindFirstChild("Pier2Head")
                local m2 = p2h and p2h:FindFirstChild("FishMarket")
                local p2 = findPos(m2)
                return p2 and CFrame.new(p2 + Vector3.new(2, 5.5, 0)) or CFrame.new(397, 8.5, -24)
            end
            local m = vil and vil:FindFirstChild("FishMarket")
            local p = findPos(m)
            return p and CFrame.new(p + Vector3.new(0, 5, 0)) or CFrame.new(-21, 9, -25)
        elseif key == "boatShop" then
            local rn = workspace:FindFirstChild("RoleNPCs")
            local tow = rn and rn:FindFirstChild("NPC_tow_driver")
            local tp = findPos(tow)
            if tp then return CFrame.new(tp + Vector3.new(4, 2.5, 4)) end
            return CFrame.new(-309, 9, 403)
        elseif key == "rubberDesk" then
            local rj = workspace:FindFirstChild("RubberJob")
            local d = rj and rj:FindFirstChild("RubberJobDesk")
            local p = findPos(d)
            return p and CFrame.new(p + Vector3.new(0, 2.5, 4)) or CFrame.new(361.5, 12.5, 651.5)
        elseif key == "rubberGarden" then
            local g = isl and isl:FindFirstChild("Garden_Rubber")
            local p = findPos(g)
            return p and CFrame.new(p.X, 11, p.Z) or CFrame.new(226, 11, 749)
        elseif key == "durianGarden" then
            local g = isl and isl:FindFirstChild("Garden_Durian")
            local p = findPos(g)
            return p and CFrame.new(p.X, 11, p.Z) or CFrame.new(226, 11, 976)
        elseif key == "orchardBuyer" then
            local b = map and map:FindFirstChild("GardenBuyer")
            local p = findPos(b)
            return p and CFrame.new(p + Vector3.new(0, 3.5, 4)) or CFrame.new(36.6, 10.5, 547)
        elseif key == "baitShop" then
            local s = isl and isl:FindFirstChild("ShopBaitStall")
            local p = findPos(s)
            return p and CFrame.new(p + Vector3.new(0, 3.5, 4)) or CFrame.new(-45, 10.5, 537)
        elseif key == "farmShop" then
            local s = isl and isl:FindFirstChild("FarmShop")
            local p = findPos(s)
            return p and CFrame.new(p + Vector3.new(0, 3.5, 6)) or CFrame.new(130, 10.5, 607)
        elseif key == "plaza" then
            local s = isl and isl:FindFirstChild("LandingPlaza")
            local p = findPos(s)
            return p and CFrame.new(p + Vector3.new(0, 4.5, 0)) or CFrame.new(0, 11, 468)
        elseif key == "police" then
            local s = isl and isl:FindFirstChild("PoliceStation")
            local p = findPos(s)
            return p and CFrame.new(p + Vector3.new(0, 4.5, 12)) or CFrame.new(305, 11.5, 552)
        end
        return nil
    end
    
    -- Helper: เรียก Remote พร้อมจัดการ TOO_FAST / MOVE_WAIT สูงสุด 3 ครั้ง
    local function invokeWithRetry(remote, ...)
        if not remote then return false, nil end
        local args = table.pack(...)
        local ok, res
        for attempt = 1, 3 do
            ok, res = pcall(remote.InvokeServer, remote, table.unpack(args, 1, args.n))
            if ok and type(res) == "table" and not res.ok and (res.key == "TOO_FAST" or res.key == "MOVE_WAIT") and attempt < 3 then
                task.wait(1.45)
            else
                break
            end
        end
        return ok, res
    end
    
    local function ensureQuitRubberJob()
        if LocalPlayer:GetAttribute("Job") ~= "Rubber" then return true end
        local rr = getRemote("RubberJob")
        if not rr then return false end
        for attempt = 1, 5 do
            if LocalPlayer:GetAttribute("Job") ~= "Rubber" then return true end
            local ok, res = pcall(rr.InvokeServer, rr, "Quit")
            if ok and type(res) == "table" and (res.ok or res.key == "JOB_RUBBER_NOT_ON") then
                task.wait(0.3)
                return true
            end
            if ok and type(res) == "table" and (res.key == "TOO_FAST" or res.key == "MOVE_WAIT") and attempt < 5 then
                task.wait(1.35)
            else
                task.wait(0.5)
            end
        end
        return LocalPlayer:GetAttribute("Job") ~= "Rubber"
    end
    
    local function pickCrabBait(preferFoldIfNone)
        local chunks = tonumber(LocalPlayer:GetAttribute("BaitChunk")) or 0
        local smalls = tonumber(LocalPlayer:GetAttribute("BaitSmallFish")) or 0
        if chunks > 0 then return "Chunk" end
        if smalls > 0 then return "Fish" end
        return preferFoldIfNone and "Fold" or nil
    end
    
    local function ensureClearCarriedTrap(activeFn, statusFn)
        if LocalPlayer:GetAttribute("Carrying") ~= "Trap" then return true end
        local storeR = getRemote("TrapStore")
        if not storeR then return false end
        local rackCF = getMyRaftRackCFrame()
        if rackCF then
            local okM = safeMoveTo(rackCF, activeFn or isAlive, statusFn)
            if not okM then return false end
        end
        invokeWithRetry(storeR)
        task.wait(0.3)
        return LocalPlayer:GetAttribute("Carrying") ~= "Trap"
    end
    
    local function sellAllFishRemote()
        ensureQuitRubberJob()
        local remote = getRemote("FishFlow")
        if not remote then return false, "ไม่พบ Remote" end
        local okQ, qRes = invokeWithRetry(remote, "SellQuote")
        if okQ and type(qRes) == "table" and not qRes.ok and qRes.key == "JOB_NO_SIDE" then
            ensureQuitRubberJob()
            okQ, qRes = invokeWithRetry(remote, "SellQuote")
        end
        if not okQ or type(qRes) ~= "table" or not qRes.ok or type(qRes.data) ~= "table" then
            local key = okQ and type(qRes) == "table" and qRes.key or tostring(qRes)
            return false, tostring(key)
        end
        local fishIds, crabKinds = {}, {}
        local list = qRes.data.sources or qRes.data.places or {}
        for _, src in pairs(list) do
            if type(src) == "table" and type(src.items) == "table" then
                local isCrab = (src.kind == "crab")
                for _, item in ipairs(src.items) do
                    if item.refuse == nil then
                        if isCrab and item.key then
                            table.insert(crabKinds, item.key)
                        elseif item.id then
                            table.insert(fishIds, item.id)
                        elseif item.key then
                            table.insert(crabKinds, item.key)
                        end
                    end
                end
            end
        end
        if #fishIds == 0 and #crabKinds == 0 then
            return true, "ไม่มีปลา/ปูที่ขายได้"
        end
        task.wait(0.35)
        local okS, sRes = invokeWithRetry(remote, "SellAll", fishIds, crabKinds)
        if okS and type(sRes) == "table" and sRes.ok then
            return true, string.format("ขายสำเร็จ %d รายการ", #fishIds + #crabKinds)
        end
        local key = okS and type(sRes) == "table" and sRes.key or tostring(sRes)
        return false, tostring(key)
    end
    
    -- =========================================================
    -- แท็บ 1: รวยเร็วฟามอัตโนมัติ (One-Click Fast Rich + Kaitun)
    -- =========================================================
    local RAFT_LEVEL_DATA = {
        [1] = { cost = 0, traps = 2, quota = 1000 },
        [2] = { cost = 25000, traps = 3, quota = 1800 },
        [3] = { cost = 80000, traps = 4, quota = 2600 },
        [4] = { cost = 500000, traps = 5, quota = 3500 },
        [5] = { cost = 2000000, traps = 6, quota = 5000 },
        [6] = { cost = 1350000, traps = 7, quota = 6000 },
        [7] = { cost = 1800000, traps = 8, quota = 7000 },
        [8] = { cost = 2250000, traps = 8, quota = 8000 },
        [9] = { cost = 2900000, traps = 9, quota = 9000 },
        [10] = { cost = 3600000, traps = 10, quota = 10000 },
    }
    local ROD_NAMES = { "เบ็ดขวด (Lv1)", "เบ็ดไม้ไผ่ (Lv2)", "เบ็ดรอก (Lv3)", "เบ็ดรอกแดง (Lv4)", "เบ็ดรอกทอง (Lv5)" }
    local ROD_PRICES_V1 = { 0, 500, 5000, 30000, 90000 }
    local ROD_PRICES_V2 = { 0, 500, 13000, 70000, 150000 }
    local BOAT_NAMES = { [2] = "เรือหางยาวใหญ่ (Lv2)", [3] = "เรือใหญ่สุด (Lv3)" }
    local BOAT_PRICES_V1 = { [1] = 0, [2] = 150000, [3] = 1500000 }
    local BOAT_PRICES_V2 = { [1] = 0, [2] = 250000, [3] = 2900000 }
    
    local function formatBaht(n)
        local num = math.floor((tonumber(n) or 0) + 0.5)
        local s = tostring(num)
        while true do
            local nextS, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
            s = nextS
            if k == 0 then break end
        end
        return s
    end
    
    local function getOwnedRodInfo()
        local bestLevel, bestTool, bestEquipped = 0, nil, false
        local owned = {}
        local function scan(container, eq)
            if not container then return end
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Tool") then
                    local lv = tonumber(child:GetAttribute("RodLevel"))
                    if lv then
                        owned[lv] = true
                        if lv > bestLevel then
                            bestLevel = lv
                            bestTool = child
                            bestEquipped = eq
                        end
                    end
                end
            end
        end
        scan(LocalPlayer.Character, true)
        scan(LocalPlayer:FindFirstChild("Backpack"), false)
        return bestLevel, owned, bestTool, bestEquipped
    end
    
    local function hasHarvestTool(harvestType)
        local function checkContainer(container)
            if not container then return false end
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Tool") and child:GetAttribute("HarvestTool") == harvestType then
                    return true
                end
            end
            return false
        end
        return checkContainer(LocalPlayer.Character) or checkContainer(LocalPlayer:FindFirstChild("Backpack"))
    end
    
    local function getOwnedBoats()
        local owned = { [1] = true }
        local highest = 1
        local raw = tostring(LocalPlayer:GetAttribute("BoatsOwned") or "1")
        for token in string.gmatch(raw, "%d+") do
            local lv = tonumber(token)
            if lv then
                owned[lv] = true
                if lv > highest then highest = lv end
            end
        end
        local bl = tonumber(LocalPlayer:GetAttribute("BoatLevel")) or 1
        if bl > highest then highest = bl end
        owned[bl] = true
        return highest, owned
    end
    
    local function getTrapStatus()
        local owned = tonumber(LocalPlayer:GetAttribute("CrabTrapsOwned")) or 0
        local deployed = 0
        local ctFolder = workspace:FindFirstChild("CrabTraps")
        if ctFolder then
            for _, tr in ipairs(ctFolder:GetChildren()) do
                if tr:IsA("Model") and tr:GetAttribute("OwnerUserId") == LocalPlayer.UserId and tr:GetAttribute("TrapId") then
                    deployed = deployed + 1
                end
            end
        end
        local raftLv = math.clamp(tonumber(LocalPlayer:GetAttribute("RaftLevel")) or 1, 1, 10)
        local cap = (RAFT_LEVEL_DATA[raftLv] and RAFT_LEVEL_DATA[raftLv].traps) or 2
        return owned, deployed, cap
    end
    
    local function nextTrapCost(owned)
        local n = math.max(0, math.floor(tonumber(owned) or 0))
        return math.max(10, math.floor(300 * (1.5 ^ n) / 10 + 0.5) * 10)
    end
    
    local function getGearPricesNow()
        local v2 = ReplicatedStorage:GetAttribute("GearPriceV2On") == true
        return v2 and ROD_PRICES_V2 or ROD_PRICES_V1, v2 and BOAT_PRICES_V2 or BOAT_PRICES_V1
    end
    
    local function getNextKaitunGoal(stateData)
        local rodPrices, boatPrices = getGearPricesNow()
        local rodLv, ownedRods = getOwnedRodInfo()
        local trapsOwned, _, trapCap = getTrapStatus()
        local raftLv = (type(stateData) == "table" and tonumber(stateData.raftLevel)) or tonumber(LocalPlayer:GetAttribute("RaftLevel")) or 1
        local rebirths = tonumber(LocalPlayer:GetAttribute("Rebirths")) or 0
        local maxRaft = (type(stateData) == "table" and tonumber(stateData.maxOpenLevel))
            or ((ReplicatedStorage:GetAttribute("RebirthLiveOn") == true) and math.clamp(5 + rebirths, 1, 10) or 5)
        local nextRaftCost = (type(stateData) == "table" and tonumber(stateData.nextCost))
            or (RAFT_LEVEL_DATA[raftLv + 1] and RAFT_LEVEL_DATA[raftLv + 1].cost)
        local _, ownedBoats = getOwnedBoats()
        local buyBoats = Options.RichBuyBoats and Options.RichBuyBoats.Value
    
        -- 0. ถ้าไม่มีเบ็ดเลย (ไอดีใหม่เอี่ยม) ไปรับ/ซื้อเบ็ดขวด Lv1 (ฟรี) ก่อน
        if rodLv < 1 then
            return { kind = "rod", id = "rod_1", level = 1, label = "รับ " .. ROD_NAMES[1], cost = 0 }
        end
        -- 1. ซื้อเบ็ด Lv2 ก่อน (คุ้มค่าที่สุด)
        if rodLv < 2 then
            return { kind = "rod", id = "rod_2", level = 2, label = "ซื้อ " .. ROD_NAMES[2], cost = rodPrices[2] or 500 }
        end
        -- 2. ซื้อไซปูเริ่มต้นที่ยังถูก (<= 1,600) เพื่อสร้างรายได้พาสซีฟ
        if trapsOwned < trapCap then
            local tCost = nextTrapCost(trapsOwned)
            if tCost <= 1600 then
                return { kind = "trap", id = "trap", label = string.format("ซื้อไซปู (%d/%d)", trapsOwned + 1, trapCap), cost = tCost }
            end
        end
        -- 3. เบ็ด Lv3 (13,000)
        if rodLv < 3 and not ownedRods[3] then
            return { kind = "rod", id = "rod_3", level = 3, label = "ซื้อ " .. ROD_NAMES[3], cost = rodPrices[3] or 13000 }
        end
        -- 4. แพ Lv2 (25,000)
        if raftLv < 2 and raftLv < maxRaft and nextRaftCost then
            return { kind = "raft", id = "raft_2", level = 2, label = "อัปเกรดแพ Lv2", cost = nextRaftCost }
        end
        -- 5. เติมไซปูถ้าราคาไม่แรงมากเมื่อเทียบเป้าหมายใหญ่
        if trapsOwned < trapCap then
            local tCost = nextTrapCost(trapsOwned)
            if tCost <= 15000 then
                return { kind = "trap", id = "trap", label = string.format("ซื้อไซปู (%d/%d)", trapsOwned + 1, trapCap), cost = tCost }
            end
        end
        -- 6. เบ็ด Lv4 (70,000)
        if rodLv < 4 and not ownedRods[4] then
            return { kind = "rod", id = "rod_4", level = 4, label = "ซื้อ " .. ROD_NAMES[4], cost = rodPrices[4] or 70000 }
        end
        -- 7. แพ Lv3 (80,000)
        if raftLv < 3 and raftLv < maxRaft and nextRaftCost then
            return { kind = "raft", id = "raft_3", level = 3, label = "อัปเกรดแพ Lv3", cost = nextRaftCost }
        end
        -- 8. เบ็ด Lv5 (150,000)
        if rodLv < 5 and not ownedRods[5] then
            return { kind = "rod", id = "rod_5", level = 5, label = "ซื้อ " .. ROD_NAMES[5], cost = rodPrices[5] or 150000 }
        end
        -- 9. เรือ Lv2 (250,000)
        if buyBoats and not ownedBoats[2] then
            return { kind = "boat", id = "boat_2", level = 2, label = "ซื้อ " .. BOAT_NAMES[2], cost = boatPrices[2] or 250000 }
        end
        -- 10. แพ Lv4 - Lv5
        if raftLv < math.min(5, maxRaft) and nextRaftCost then
            return { kind = "raft", id = "raft_" .. (raftLv + 1), level = raftLv + 1, label = "อัปเกรดแพ Lv" .. (raftLv + 1), cost = nextRaftCost }
        end
        -- 11. เติมไซปูให้เต็มช่อง
        if trapsOwned < trapCap then
            return { kind = "trap", id = "trap", label = string.format("ซื้อไซปู (%d/%d)", trapsOwned + 1, trapCap), cost = nextTrapCost(trapsOwned) }
        end
        -- 12. เรือ Lv3 (2,900,000)
        if buyBoats and not ownedBoats[3] then
            return { kind = "boat", id = "boat_3", level = 3, label = "ซื้อ " .. BOAT_NAMES[3], cost = boatPrices[3] or 2900000 }
        end
        -- 13. แพ Lv6 - Lv10 (ถ้าปลดหลังจุติ)
        if raftLv < maxRaft and nextRaftCost then
            return { kind = "raft", id = "raft_" .. (raftLv + 1), level = raftLv + 1, label = "อัปเกรดแพ Lv" .. (raftLv + 1), cost = nextRaftCost }
        end
    
        return { kind = "maxed", id = "maxed", label = "ปลดของครบตันแล้ว! ฟาร์มเงินสะสมต่อ", cost = 0 }
    end
    
    local RichParagraph = Tabs.Rich:AddParagraph({
        Title = "แดชบอร์ด รวยเร็วฟามอัตโนมัติ (โหมดไก่ตัน)",
        Content = "กำลังเตรียมข้อมูล..."
    })
    
    local function updateRichStatus(msg, phase)
        if msg then state.richStatus = msg end
        if phase then state.richPhase = phase end
        if not isAlive() then return end
        local money = tonumber(LocalPlayer:GetAttribute("Money")) or 0
        local profit = money - startMoney
        local sign = profit >= 0 and "+" or ""
        local rodLv = getOwnedRodInfo()
        local trapsOwned, trapsDeployed, trapCap = getTrapStatus()
        local raftLv = tonumber(LocalPlayer:GetAttribute("RaftLevel")) or 1
        local boatLv = getOwnedBoats()
        local goal = getNextKaitunGoal(nil)
        local goalStr
        if goal.kind == "maxed" then
            goalStr = goal.label
        else
            goalStr = string.format("%s (฿%s / ฿%s)", goal.label, formatBaht(money), formatBaht(goal.cost))
        end
        state.kaitunGoalText = goalStr
        pcall(function()
            RichParagraph:SetDesc(string.format(
                "สถานะ: %s\nงาน: %s | รอบที่: %d\nของที่มี: เบ็ด Lv%d | แพ Lv%d | ไซปู %d/%d (วาง %d) | เรือ Lv%d\nเป้าหมายไก่ตัน: %s\nเงิน: ฿%s (%s฿%s) | ซื้ออัปเกรดแล้ว: %d ครั้ง",
                state.richStatus,
                state.richPhase,
                state.richCycles,
                rodLv, raftLv, trapsOwned, trapCap, trapsDeployed, boatLv,
                goalStr,
                formatBaht(money), sign, formatBaht(profit), state.kaitunBought
            ))
        end)
    end
    
    Tabs.Rich:AddParagraph({
        Title = "ระบบไก่ตันปลอดภัย (Zero-Arrest Kaitun One-Click)",
        Content = "1. เน้นงานถูกกฎหมาย 100% (ตกปลา, ดักปู, กรีดยาง RubberJob, เก็บผักแพ) ไม่ติดดาว/ไม่ติดคุก\n2. ขายปลา+ปูอัตโนมัติที่ตลาด (FishMarket) แล้วเอาเงินไปซื้อเบ็ด Lv2-5, ไซปู, แพ Lv2-10, เรือ เอง!\n3. หากติดคุกหรือมีดาวตำรวจ จะหยุดเดิน/หลบอัตโนมัติ (ไม่วาปชนกำแพงคุกแน่นอน)"
    })
    
    Tabs.Rich:AddToggle("AutoRich", {
        Title = "เปิด รวยเร็วฟามอัตโนมัติ (One Click)",
        Description = "ปุ่มเดียวทำตั้งแต่ไอดีเริ่มต้นจนของตัน (Kaitun Mode)",
        Default = false
    })
    
    Tabs.Rich:AddToggle("RichSafeNoCrime", {
        Title = "โหมดถูกกฎหมาย 100% (ไม่ขโมยทุเรียน/ไม่ติดดาว)",
        Description = "แนะนำเปิดไว้! ข้ามทุเรียนยักษ์และสวนมีคนเฝ้า หาเงินจากตกปลา/ไซปู/กรีดยาง/สวนแพ",
        Default = true
    })
    
    Tabs.Rich:AddToggle("RichKaitunMode", {
        Title = "โหมดไก่ตัน: ซื้อเบ็ด / อัปแพ / ซื้อไซ อัตโนมัติ",
        Description = "เมื่อเงินถึงเป้าหมาย เดินทางไปร้านค้าและอัปเกรดของให้เรื่อยๆ เอง",
        Default = true
    })
    
    Tabs.Rich:AddToggle("RichAutoDeployTrap", {
        Title = "วางไซดักปูอัตโนมัติ (ถ้ามีไซว่างในคลัง)",
        Default = true
    })
    
    Tabs.Rich:AddToggle("RichAutoGardenHarvest", {
        Title = "เก็บผักบนแพตัวเอง & ให้อาหารกระชังอัตโนมัติ",
        Default = true
    })
    
    Tabs.Rich:AddToggle("RichBuyBoats", {
        Title = "รวม: ซื้อเรือใหญ่ด้วย (Boat Lv2 / Lv3)",
        Default = true
    })
    
    Tabs.Rich:AddToggle("RichAutoBail", {
        Title = "จ่ายเงินประกันตัวอัตโนมัติ (ถ้าโดนจับ & เงินพอ)",
        Default = false
    })
    
    Tabs.Rich:AddToggle("AntiDrown", {
        Title = "กันจมน้ำอัตโนมัติ (วางพื้นล่องหนเวลาเก็บไซ/เดินขอบแพ)",
        Description = "ป้องกันตกน้ำตายตอนดึงไซปูหรือเก็บกะชังปลาบนแพ",
        Default = true
    })
    
    Tabs.Rich:AddSlider("TravelSpeed", {
        Title = "ความเร็วในการเดินทาง (studs/s)",
        Description = "แนะนำ 15-16 (เท่าความเร็วเดินจริง เดินทางไกลข้ามเกาะ/ทะเลไม่มีเซิร์ฟเวอร์ดึงกลับ)",
        Default = 16,
        Min = 12,
        Max = 18,
        Rounding = 0
    })
    
    Tabs.Rich:AddToggle("RichDoQuests", {
        Title = "รวม: รับเควส & รางวัลรายวัน",
        Default = true
    })
    
    Tabs.Rich:AddToggle("RichDoCrab", {
        Title = "รวม: ดึงไซดักปู & ขายปู",
        Default = true
    })
    
    Tabs.Rich:AddToggle("RichDoOrchard", {
        Title = "รวม: แอบตัดทุเรียน (⚠ เสี่ยงติดดาวตำรวจ/โดนจับ!)",
        Description = "หากเปิดโหมดถูกกฎหมายไว้ จะถูกข้ามอัตโนมัติเพื่อความปลอดภัย",
        Default = false
    })
    
    Tabs.Rich:AddToggle("RichDoRubber", {
        Title = "รวม: กรีดยาง (Rubber Job เกรด A)",
        Default = true
    })
    
    Tabs.Rich:AddToggle("RichDoFish", {
        Title = "รวม: ตกปลาบนแพ & ขายตลาด FishMarket",
        Default = true
    })
    
    Tabs.Rich:AddButton({
        Title = "รีเซ็ตตัวนับกำไรเริ่มต้น",
        Description = "ตั้งยอดเงินปัจจุบันเป็นจุดเริ่มต้นใหม่",
        Callback = function()
            startMoney = tonumber(LocalPlayer:GetAttribute("Money")) or 0
            updateRichStatus()
            Fluent:Notify({ Title = "HeeYai | รวยเร็ว", Content = "รีเซ็ตจุดนับกำไรแล้ว (฿" .. tostring(startMoney) .. ")", Duration = 3 })
        end
    })
    
    Tabs.Rich:AddButton({
        Title = "เช็กเป้าหมายไก่ตันถัดไป",
        Description = "ดูเป้าหมายอัปเกรดและซื้อทันทีหากเงินพอ (ไม่ต้องรอจบรอบ)",
        Callback = function()
            local g = getNextKaitunGoal(nil)
            local m = tonumber(LocalPlayer:GetAttribute("Money")) or 0
            if g.kind == "maxed" then
                Fluent:Notify({ Title = "HeeYai | ไก่ตัน", Content = "ปลดของครบตันแล้ว!", Duration = 4 })
            elseif m < (tonumber(g.cost) or 0) then
                Fluent:Notify({ Title = "HeeYai | ไก่ตัน", Content = string.format("%s (ขาดอีก ฿%s)", g.label, formatBaht(g.cost - m)), Duration = 4 })
            else
                Fluent:Notify({ Title = "HeeYai | ไก่ตัน", Content = "เงินถึงแล้ว! เปิด One Click เพื่อให้ระบบวิ่งซื้อให้อัตโนมัติ", Duration = 4 })
            end
            updateRichStatus()
        end
    })
    
    Tabs.Rich:AddButton({
        Title = "จ่ายเงินประกันตัวทันที (ถ้าติดคุกอยู่)",
        Callback = function()
            local bailR = getRemote("JailPayBail")
            if not bailR then return end
            local ok, res = invokeWithRetry(bailR)
            local msg = (ok and type(res) == "table" and res.ok) and "ประกันตัวสำเร็จ!" or ("ผลลัพธ์: " .. tostring(ok and type(res) == "table" and res.key or res))
            Fluent:Notify({ Title = "HeeYai | ประกันตัว", Content = msg, Duration = 4 })
        end
    })
    
    -- =========================================================
    -- แท็บ 2: ตกปลาอัตโนมัติ
    -- =========================================================
    local StatusParagraph = Tabs.Fish:AddParagraph({
        Title = "สถานะตกปลา",
        Content = "กำลังเริ่มต้น..."
    })
    
    local function updateStatus(newStatus)
        if newStatus then state.status = newStatus end
        if not isAlive() then return end
        local bucketCount = tonumber(LocalPlayer:GetAttribute("BucketCount")) or 0
        local bucketCap = tonumber(LocalPlayer:GetAttribute("BucketCap")) or 0
        local money = tonumber(LocalPlayer:GetAttribute("Money")) or 0
        pcall(function()
            StatusParagraph:SetDesc(string.format(
                "สถานะ: %s\nจับได้แล้ว (รอบนี้): %d ตัว | ล่าสุด: %s\nถังปลา: %d / %d | เงิน: ฿%s",
                state.status, state.caught, state.lastFish, bucketCount, bucketCap, tostring(money)
            ))
        end)
    end
    
    Tabs.Fish:AddToggle("AutoFish", {
        Title = "เปิดตกปลาอัตโนมัติ",
        Description = "เหวี่ยงเบ็ด วัดปลากินเหยื่อ และดึงมินิเกมให้อัตโนมัติ",
        Default = false
    })
    
    Tabs.Fish:AddToggle("AutoSellLoop", {
        Title = "วนลูปจัดการเมื่อถังเต็ม",
        Description = "เมื่อถังปลาเต็ม จะเดินทางไปเท/ขาย แล้วกลับมาตกที่เดิมอัตโนมัติ",
        Default = false
    })
    
    local fullBucketActionMap = {
        ["ไปขายที่ตลาด แล้วกลับมาตก"] = "market",
        ["ไปเทลงแพ แล้วกลับมาตก"] = "raft"
    }
    
    Tabs.Fish:AddDropdown("FullBucketMode", {
        Title = "วิธีจัดการเมื่อถังเต็ม",
        Values = { "ไปขายที่ตลาด แล้วกลับมาตก", "ไปเทลงแพ แล้วกลับมาตก" },
        Multi = false,
        Default = "ไปขายที่ตลาด แล้วกลับมาตก"
    })
    
    Tabs.Fish:AddToggle("AutoEquip", {
        Title = "ถือเบ็ดอัตโนมัติ",
        Default = true
    })
    
    Tabs.Fish:AddToggle("AutoBucket", {
        Title = "เก็บปลาลงถังอัตโนมัติ",
        Default = true
    })
    
    Tabs.Fish:AddToggle("AutoGreatCatch", {
        Title = "เก็บปลาตัวใหญ่ (Great Catch) อัตโนมัติ",
        Default = true
    })
    
    Tabs.Fish:AddToggle("AutoDismount", {
        Title = "ลงจากรถอัตโนมัติ",
        Default = true
    })
    
    Tabs.Fish:AddToggle("AntiAfk", {
        Title = "กันหลุด AFK",
        Default = true
    })
    
    local illegalMap = {
        ["ปล่อยปลา (ปลอดภัย)"] = "Release",
        ["เก็บไว้ (ได้ดาวตำรวจ)"] = "Keep",
        ["ถามเอง (กดเลือกมือ)"] = "Ask"
    }
    
    Tabs.Fish:AddDropdown("IllegalMode", {
        Title = "จัดการปลาผิดกฎหมาย / ปลาสงวน",
        Values = { "ปล่อยปลา (ปลอดภัย)", "เก็บไว้ (ได้ดาวตำรวจ)", "ถามเอง (กดเลือกมือ)" },
        Multi = false,
        Default = "ปล่อยปลา (ปลอดภัย)"
    })
    
    Tabs.Fish:AddSlider("CastPower", {
        Title = "ความแรงในการเหวี่ยงเบ็ด",
        Default = 1.0, Min = 0.1, Max = 1.0, Rounding = 2
    })
    
    Tabs.Fish:AddSlider("BiteDelay", {
        Title = "หน่วงเวลาก่อนวัดเบ็ด (วินาที)",
        Default = 0.15, Min = 0.05, Max = 1.0, Rounding = 2
    })
    
    Tabs.Fish:AddSlider("CastDelay", {
        Title = "หน่วงเวลาพักรอบ (วินาที)",
        Default = 0.6, Min = 0.3, Max = 3.0, Rounding = 2
    })
    
    Tabs.Fish:AddSlider("TimeFactor", {
        Title = "ตัวคูณเวลาดึงปลา (เซิร์ฟบังคับ >= 0.90)",
        Default = 0.96, Min = 0.92, Max = 1.15, Rounding = 2
    })
    
    -- =========================================================
    -- แท็บ 3: กรีดยางอัตโนมัติ
    -- =========================================================
    local RubberParagraph = Tabs.Rubber:AddParagraph({
        Title = "สถานะกรีดยาง",
        Content = "พร้อมใช้งาน"
    })
    
    local function updateRubberStatus(msg)
        if msg then state.rubberStatus = msg end
        if not isAlive() then return end
        local job = tostring(LocalPlayer:GetAttribute("Job") or "ไม่มี")
        pcall(function()
            RubberParagraph:SetDesc(string.format(
                "สถานะ: %s\nอาชีพปัจจุบัน: %s | กรีดไปแล้ว: %d ต้น",
                state.rubberStatus, job, state.rubberTapped
            ))
        end)
    end
    
    Tabs.Rubber:AddToggle("AutoRubber", {
        Title = "เปิดกรีดยางอัตโนมัติ (Rubber Job)",
        Description = "สมัครงานกรีดยาง เดินไปตามต้นยางที่พร้อมกรีด และส่งผลเกรด A อัตโนมัติ",
        Default = false
    })
    
    Tabs.Rubber:AddToggle("AutoRubberCup", {
        Title = "เก็บถ้วยน้ำยางในสวนด้วย (Rubber Can)",
        Description = "กรีดเก็บน้ำยางเข้าถัง Rubber Can เมื่อถือกระป๋องยาง",
        Default = false
    })
    
    Tabs.Rubber:AddSlider("RubberDelay", {
        Title = "หน่วงเวลาต่อต้น (วินาที)",
        Description = "เวลารอทำมินิเกมแต่ละต้น (ขั้นต่ำเซิร์ฟ 0.8s, แนะนำ 1.05s)",
        Default = 1.05, Min = 0.85, Max = 3.0, Rounding = 2
    })
    
    Tabs.Rubber:AddButton({
        Title = "ไปที่โต๊ะงาน & สมัครกะกรีดยาง",
        Description = "เดินทางไป RubberJobDesk และกดสมัครงาน",
        Callback = function()
            task.spawn(function()
                local deskCF = getLandmarkCFrame("rubberDesk")
                if deskCF then
                    Fluent:Notify({ Title = "HeeYai | กรีดยาง", Content = "กำลังเดินทางไปโต๊ะงานกรีดยาง...", Duration = 3 })
                    safeMoveTo(deskCF, isAlive, function(d) updateRubberStatus("กำลังเดินไปโต๊ะงาน (" .. d .. "m)") end)
                end
                task.wait(0.4)
                local r = getRemote("RubberJob")
                if r then
                    local ok, res = pcall(r.InvokeServer, r, "SignUp")
                    Fluent:Notify({
                        Title = "HeeYai | กรีดยาง",
                        Content = (ok and type(res) == "table" and res.ok) and "สมัครงานกรีดยางสำเร็จ!" or ("ผลลัพธ์: " .. tostring(ok and type(res) == "table" and res.key or res)),
                        Duration = 4
                    })
                    updateRubberStatus("พร้อมใช้งาน")
                end
            end)
        end
    })
    
    -- =========================================================
    -- แท็บ 4: ดักปูอัตโนมัติ
    -- =========================================================
    local CrabParagraph = Tabs.Crab:AddParagraph({
        Title = "สถานะดักปู",
        Content = "พร้อมใช้งาน"
    })
    
    local function updateCrabStatus(msg)
        if msg then state.crabStatus = msg end
        if not isAlive() then return end
        local bag = tonumber(LocalPlayer:GetAttribute("CrabBagCount")) or 0
        local cap = tonumber(LocalPlayer:GetAttribute("CrabBagCap")) or 0
        local chunk = tonumber(LocalPlayer:GetAttribute("BaitChunk")) or 0
        local small = tonumber(LocalPlayer:GetAttribute("BaitSmallFish")) or 0
        pcall(function()
            CrabParagraph:SetDesc(string.format(
                "สถานะ: %s\nดึงไซไปแล้ว: %d ครั้ง | ถุงปู: %d / %d\nเหยื่อปลาหั่น: %d | เหยื่อปลาเล็ก: %d",
                state.crabStatus, state.crabPulled, bag, cap, chunk, small
            ))
        end)
    end
    
    Tabs.Crab:AddToggle("AutoCrab", {
        Title = "เปิดดักปูอัตโนมัติ",
        Description = "เดินทางไปดึงไซปูที่พร้อมเก็บ ใส่เหยื่อใหม่ หรือเก็บเข้าถุงอัตโนมัติ",
        Default = false
    })
    
    local crabBaitMap = {
        ["เหยื่อปลาหั่น (Chunk)"] = "Chunk",
        ["เหยื่อปลาเล็ก (Fish)"] = "Fish",
        ["พับไซเก็บ (Fold)"] = "Fold"
    }
    
    Tabs.Crab:AddDropdown("CrabBaitMode", {
        Title = "หลังดึงไซเสร็จให้ทำอย่างไร",
        Values = { "เหยื่อปลาหั่น (Chunk)", "เหยื่อปลาเล็ก (Fish)", "พับไซเก็บ (Fold)" },
        Multi = false,
        Default = "เหยื่อปลาหั่น (Chunk)"
    })
    
    Tabs.Crab:AddButton({
        Title = "หยิบไซจากแพ & หย่อนไซทันที",
        Callback = function()
            task.spawn(function()
                local takeR = getRemote("TrapTake")
                local depR = getRemote("TrapDeploy")
                if LocalPlayer:GetAttribute("Carrying") ~= "Trap" and takeR then
                    pcall(takeR.InvokeServer, takeR)
                    task.wait(0.4)
                end
                if depR then
                    local wanted = crabBaitMap[Options.CrabBaitMode.Value] or "Chunk"
                    local bait = wanted
                    if wanted == "Fold" or (wanted == "Chunk" and (tonumber(LocalPlayer:GetAttribute("BaitChunk")) or 0) <= 0) then
                        bait = pickCrabBait(false)
                    end
                    if not bait then
                        Fluent:Notify({ Title = "HeeYai | ดักปู", Content = "ไม่มีเหยื่อในตัว (ซื้อปลาหั่นหรือตกปลาเล็กก่อน)", Duration = 4 })
                        return
                    end
                    local ok, res = pcall(depR.InvokeServer, depR, bait, Vector3.new(0, 0, -1))
                    Fluent:Notify({
                        Title = "HeeYai | ดักปู",
                        Content = (ok and type(res) == "table" and res.ok) and "หย่อนไซปูเรียบร้อย!" or ("ผลลัพธ์: " .. tostring(ok and type(res) == "table" and res.key or res)),
                        Duration = 4
                    })
                end
                updateCrabStatus()
            end)
        end
    })
    
    Tabs.Crab:AddButton({
        Title = "ขายปูในถุงทั้งหมด (ตลาด)",
        Callback = function()
            local r = getRemote("TrapSellBag")
            if not r then return end
            local ok, res = pcall(r.InvokeServer, r)
            Fluent:Notify({
                Title = "HeeYai | ขายปู",
                Content = (ok and type(res) == "table" and res.ok) and "ขายปูในถุงสำเร็จ!" or ("ผลลัพธ์: " .. tostring(ok and type(res) == "table" and res.key or res)),
                Duration = 4
            })
            updateCrabStatus()
        end
    })
    
    -- =========================================================
    -- แท็บ 5: ฟาร์มผลไม้ (ทุเรียน / ปาล์ม / สะตอ / มะพร้าว)
    -- =========================================================
    local OrchardParagraph = Tabs.Orchard:AddParagraph({
        Title = "สถานะฟาร์มผลไม้",
        Content = "พร้อมใช้งาน"
    })
    
    local function updateOrchardStatus(msg)
        if msg then state.orchardStatus = msg end
        if not isAlive() then return end
        local qLeft = tonumber(LocalPlayer:GetAttribute("OrchardQuotaLeft")) or 0
        local qMax = tonumber(LocalPlayer:GetAttribute("OrchardQuotaMax")) or 0
        pcall(function()
            OrchardParagraph:SetDesc(string.format(
                "สถานะ: %s\nตัด/เก็บแล้ว: %d ลูก | โควต้าสวนคงเหลือ: %d / %d",
                state.orchardStatus, state.orchardCut, qLeft, qMax
            ))
        end)
    end
    
    Tabs.Orchard:AddToggle("AutoOrchard", {
        Title = "เปิดฟาร์มผลไม้อัตโนมัติ",
        Description = "เดินทางไปตัดผลไม้บนต้นตามชนิดที่เลือก (ถืออุปกรณ์ให้อัตโนมัติ)",
        Default = false
    })
    
    Tabs.Orchard:AddToggle("AutoPickDropped", {
        Title = "เก็บผลไม้ที่ตกพื้นด้วย",
        Default = true
    })
    
    Tabs.Orchard:AddDropdown("OrchardFilter", {
        Title = "เลือกชนิดผลไม้ที่ต้องการฟาร์ม",
        Values = { "Durian", "Sator", "Palm", "Coconut" },
        Multi = true,
        Default = { "Palm", "Coconut" }
    })
    
    Tabs.Orchard:AddButton({
        Title = "ใส่ผลไม้ลงตะกร้า (PutInBasket)",
        Callback = function()
            local r = getRemote("PutInBasket")
            if not r then return end
            local ok, res = pcall(r.InvokeServer, r)
            Fluent:Notify({
                Title = "HeeYai | สวนผลไม้",
                Content = (ok and type(res) == "table" and res.ok) and "ใส่ตะกร้าแล้ว!" or ("ผลลัพธ์: " .. tostring(ok and type(res) == "table" and res.key or res)),
                Duration = 3
            })
        end
    })
    
    Tabs.Orchard:AddButton({
        Title = "ขายผลไม้ (SellFruit)",
        Callback = function()
            local r = getRemote("SellFruit")
            if not r then return end
            local ok, res = pcall(r.InvokeServer, r)
            Fluent:Notify({
                Title = "HeeYai | ขายผลไม้",
                Content = (ok and type(res) == "table" and res.ok) and "ขายผลไม้สำเร็จ!" or ("ผลลัพธ์: " .. tostring(ok and type(res) == "table" and res.key or res)),
                Duration = 4
            })
            updateOrchardStatus()
        end
    })
    
    -- =========================================================
    -- แท็บ 6: เควส & รายวัน
    -- =========================================================
    local QuestParagraph = Tabs.Quests:AddParagraph({
        Title = "สถานะเควส & รางวัลรายวัน",
        Content = "กดปุ่มด้านล่างเพื่อตรวจสอบและรับรางวัลได้ทันที"
    })
    
    local function claimAllRewards(silent)
        local qRemote = getRemote("QuestAction")
        local dRemote = getRemote("DailyAction")
        local claimedCount = 0
    
        if qRemote and ReplicatedStorage:GetAttribute("LiveOff_Quests") ~= true then
            local okQ, qRes = pcall(qRemote.InvokeServer, qRemote, "Get")
            if okQ and type(qRes) == "table" and qRes.ok and type(qRes.data) == "table" then
                task.wait(0.5)
                local data = qRes.data
                for _, q in ipairs(data.list or {}) do
                    if q.done and not q.claimed and q.id then
                        local okC, cRes = pcall(qRemote.InvokeServer, qRemote, "Claim", q.id)
                        if okC and type(cRes) == "table" and cRes.ok then
                            claimedCount = claimedCount + 1
                        end
                        task.wait(0.5)
                    end
                end
                if type(data.bonus) == "table" and data.bonus.ready and not data.bonus.claimed then
                    local okB, bRes = pcall(qRemote.InvokeServer, qRemote, "ClaimBonus")
                    if okB and type(bRes) == "table" and bRes.ok then claimedCount = claimedCount + 1 end
                    task.wait(0.5)
                end
                if type(data.week) == "table" and data.week.done and not data.week.claimed then
                    local okW, wRes = pcall(qRemote.InvokeServer, qRemote, "ClaimWeek")
                    if okW and type(wRes) == "table" and wRes.ok then claimedCount = claimedCount + 1 end
                    task.wait(0.5)
                end
            end
        end
    
        if dRemote then
            local okD, dRes = pcall(dRemote.InvokeServer, dRemote, "Get")
            if okD and type(dRes) == "table" and dRes.ok and type(dRes.data) == "table" then
                task.wait(0.5)
                local d = dRes.data
                if type(d.login) == "table" and not d.login.claimedToday then
                    local okL, lRes = pcall(dRemote.InvokeServer, dRemote, "Claim")
                    if okL and type(lRes) == "table" and lRes.ok then claimedCount = claimedCount + 1 end
                    task.wait(0.5)
                end
                if type(d.play) == "table" and d.play.ready and not d.play.done then
                    local okP, pRes = pcall(dRemote.InvokeServer, dRemote, "ClaimPlay")
                    if okP and type(pRes) == "table" and pRes.ok then claimedCount = claimedCount + 1 end
                    task.wait(0.5)
                end
                if type(d.group) == "table" and not d.group.got then
                    local okG, gRes = pcall(dRemote.InvokeServer, dRemote, "GroupClaim")
                    if okG and type(gRes) == "table" and gRes.ok then claimedCount = claimedCount + 1 end
                end
            end
        end
    
        local qOff = ReplicatedStorage:GetAttribute("LiveOff_Quests") == true
        local qReady = tonumber(LocalPlayer:GetAttribute("QuestClaimable")) or 0
        local dReady = tonumber(LocalPlayer:GetAttribute("DailyClaimable")) or 0
        pcall(function()
            QuestParagraph:SetDesc(string.format(
                "ระบบเควสเซิร์ฟเวอร์: %s | รายวันรอรับ: %d\nเควสรอรับ: %d | รับสำเร็จล่าสุด: %d รายการ",
                qOff and "ปิดชั่วคราว (LiveOff)" or "เปิด",
                dReady, qReady, claimedCount
            ))
        end)
    
        if not silent then
            Fluent:Notify({
                Title = "HeeYai | เควส & รายวัน",
                Content = claimedCount > 0 and string.format("รับรางวัลสำเร็จ %d รายการ!", claimedCount) or "ยังไม่มีรางวัลที่พร้อมรับเพิ่ม",
                Duration = 4
            })
        end
        updateStatus()
        updateRichStatus()
        return claimedCount
    end
    
    Tabs.Quests:AddToggle("AutoClaimQuests", {
        Title = "รับเควส & รางวัลรายวันอัตโนมัติ",
        Default = false
    })
    
    Tabs.Quests:AddButton({
        Title = "รับรางวัลเควส & รายวันทั้งหมดทันที",
        Callback = function()
            task.spawn(claimAllRewards, false)
        end
    })
    
    -- =========================================================
    -- แท็บ 7: วาร์ป & ขาย
    -- =========================================================
    local travelBusy = false
    local tpSpots = {
        { key = "raft", title = "ไปแพของฉัน (My Raft)", desc = "เดินอัตโนมัติไปที่ขอบแพของคุณ" },
        { key = "market", title = "ไปตลาดปลา (Fish Market)", desc = "จุดขายปลาและขายปู" },
        { key = "rubberDesk", title = "ไปจุดรับงานกรีดยาง", desc = "โต๊ะสมัครงาน RubberJobDesk" },
        { key = "rubberGarden", title = "ไปสวนยาง (Garden Rubber)", desc = "โซนต้นยางพารา" },
        { key = "durianGarden", title = "ไปสวนทุเรียน (Garden Durian)", desc = "โซนต้นทุเรียน" },
        { key = "orchardBuyer", title = "ไปจุดรับซื้อผลไม้", desc = "GardenBuyer" },
        { key = "baitShop", title = "ไปร้านเหยื่อ & ไซปู", desc = "ShopBaitStall" },
        { key = "farmShop", title = "ไปร้านอุปกรณ์สวน", desc = "FarmShop" },
        { key = "plaza", title = "ไปลานท่าเรือ (Landing Plaza)", desc = "จุดลงเกาะหลัก" },
        { key = "police", title = "ไปสถานีตำรวจ", desc = "PoliceStation" },
    }
    
    for _, spot in ipairs(tpSpots) do
        Tabs.Teleport:AddButton({
            Title = spot.title,
            Description = spot.desc,
            Callback = function()
                if travelBusy then
                    state.cancelTravel = true
                    task.wait(0.1)
                end
                task.spawn(function()
                    travelBusy = true
                    state.cancelTravel = false
                    local cf = getLandmarkCFrame(spot.key)
                    if cf then
                        Fluent:Notify({ Title = "HeeYai | เดินทาง", Content = "กำลังเดินทางไป " .. spot.title .. "...", Duration = 3 })
                        local ok = safeMoveTo(cf, function() return not state.cancelTravel end, nil)
                        if ok then
                            Fluent:Notify({ Title = "HeeYai | เดินทาง", Content = "ถึง " .. spot.title .. " แล้ว!", Duration = 3 })
                        end
                    else
                        Fluent:Notify({ Title = "HeeYai | เดินทาง", Content = "ไม่พบพิกัดเป้าหมาย", Duration = 3 })
                    end
                    travelBusy = false
                end)
            end
        })
    end
    
    Tabs.Teleport:AddButton({
        Title = "ยกเลิกการเดินทางปัจจุบัน",
        Callback = function()
            state.cancelTravel = true
            travelBusy = false
            Fluent:Notify({ Title = "HeeYai | เดินทาง", Content = "หยุดการเดินทางแล้ว", Duration = 2 })
        end
    })
    
    Tabs.Teleport:AddButton({
        Title = "เก็บปลาที่ถืออยู่ลงถัง",
        Callback = function()
            local remote = getRemote("FishBucket")
            if not remote then return end
            local ok, res = pcall(remote.InvokeServer, remote, "Put")
            Fluent:Notify({
                Title = "HeeYai | ถังปลา",
                Content = (ok and type(res) == "table" and res.ok) and "เก็บปลาลงถังเรียบร้อยแล้ว" or ("ผลลัพธ์: " .. tostring(ok and type(res) == "table" and res.key or res)),
                Duration = 3
            })
            updateStatus()
        end
    })
    
    Tabs.Teleport:AddButton({
        Title = "เทถังปลา (บนแพ)",
        Callback = function()
            local remote = getRemote("FishBucket")
            if not remote then return end
            local ok, res = pcall(remote.InvokeServer, remote, "Pour")
            Fluent:Notify({
                Title = "HeeYai | ถังปลา",
                Content = (ok and type(res) == "table" and res.ok) and "เทปลาออกจากถังแล้ว" or ("ผลลัพธ์: " .. tostring(ok and type(res) == "table" and res.key or res)),
                Duration = 3
            })
            updateStatus()
        end
    })
    
    Tabs.Teleport:AddButton({
        Title = "ขายปลาทั้งหมด (ตลาด)",
        Callback = function()
            local ok, msg = sellAllFishRemote()
            Fluent:Notify({ Title = "HeeYai | ขายปลา", Content = msg, Duration = 4 })
            updateStatus()
        end
    })
    
    Tabs.Teleport:AddButton({
        Title = "ปิดสคริปต์ (Unload)",
        Callback = function()
            if getgenv().__NS_AutoFishCleanup then
                pcall(getgenv().__NS_AutoFishCleanup)
                getgenv().__NS_AutoFishCleanup = nil
            end
        end
    })
    
    -- =========================================================
    -- ฟังก์ชันกลางใช้ร่วมกัน
    -- =========================================================
    local function solveMinigame(params)
        local maxSteps = ReelSim.maxSteps(params)
        local simPre = ReelSim.new(params)
        local fishArr = table.create(maxSteps)
        local zsArr = table.create(maxSteps)
        for s = 1, maxSteps do
            ReelSim.step(simPre, false)
            fishArr[s] = params.v2 and simPre.shown or simPre.fishPos
            zsArr[s] = simPre.zs or params.zoneSize
            if simPre.broken then break end
        end
    
        local presets = {
            { look = 10, stop = 0.19, wNow = 0.35, band = 0.004 },
            { look = 16, stop = 0.19, wNow = 0.25, band = 0.004 },
            { look = 6,  stop = 0.17, wNow = 0.45, band = 0.003 },
            { look = 22, stop = 0.20, wNow = 0.20, band = 0.004 },
            { look = 0,  stop = 0.14, wNow = 1.00, band = 0.002 },
            { look = 12, stop = 0.19, wNow = 0.35, band = 0.0005 },
        }
    
        local bestToggles, bestSteps = nil, nil
        for _, cfg in ipairs(presets) do
            local sim = ReelSim.new(params)
            local toggles, holding, won = {}, false, false
            while sim.steps < maxSteps do
                local s = sim.steps + 1
                local fNow = fishArr[s] or 0.5
                local fFut = fishArr[math.min(s + cfg.look, #fishArr)] or fNow
                local target = fNow * cfg.wNow + fFut * (1 - cfg.wNow)
                local zs = zsArr[s] or params.zoneSize
                local predCenter = (sim.zonePos + zs * 0.5) + sim.zoneVel * cfg.stop
                local desired = holding
                local diff = target - predCenter
                if diff > cfg.band then desired = true elseif diff < -cfg.band then desired = false end
                if desired ~= holding and #toggles < ReelSim.MAX_TOGGLES then
                    holding = desired
                    table.insert(toggles, sim.steps)
                end
                ReelSim.step(sim, holding)
                if sim.broken or sim.progress <= 0 then break end
                if sim.progress >= 1 then won = true; break end
            end
            if won and ReelSim.validTrace(toggles, maxSteps) and ReelSim.replay(params, toggles, sim.steps) then
                if not bestSteps or sim.steps < bestSteps then
                    bestSteps = sim.steps
                    bestToggles = toggles
                end
            end
        end
        if bestToggles then return true, bestToggles, bestSteps end
        return false, {}, 0
    end
    
    local function findRod()
        local _, _, bestTool, bestEquipped = getOwnedRodInfo()
        return bestTool, bestEquipped
    end
    
    local function clampAim(raw, look, maxDeg)
        local ref = Vector3.new(look.X, 0, look.Z)
        if ref.Magnitude < 0.001 then return raw end
        ref = ref.Unit
        local a = Vector3.new(raw.X, 0, raw.Z)
        if a.Magnitude < 0.001 then return ref end
        a = a.Unit
        local ang = math.atan2(ref:Cross(a).Y, ref:Dot(a))
        local lim = math.rad(maxDeg)
        if math.abs(ang) <= lim then return a end
        return CFrame.fromAxisAngle(Vector3.new(0, 1, 0), math.clamp(ang, -lim, lim)):VectorToWorldSpace(ref)
    end
    
    local function getAimDirection(char)
        local cam = workspace.CurrentCamera
        local raw = Vector3.new(0, 0, -1)
        if cam then
            local lv = cam.CFrame.LookVector
            local flat = Vector3.new(lv.X, 0, lv.Z)
            if flat.Magnitude >= 0.001 then raw = flat.Unit end
        end
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if raw == Vector3.new(0, 0, -1) and hrp then raw = hrp.CFrame.LookVector end
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local seat = hum and hum.SeatPart
        if hrp and ((seat and not seat:IsA("VehicleSeat")) or type(LocalPlayer:GetAttribute("Resting")) == "string") then
            return clampAim(raw, hrp.CFrame.LookVector, 60)
        end
        return raw
    end
    
    local function checkCastBlock(char, hum)
        if LocalPlayer:GetAttribute("Jailed") == true then return "ติดคุกอยู่" end
        if char:GetAttribute("Cuffed") == true then return "โดนใส่กุญแจมืออยู่" end
        if char:FindFirstChild("HeldFish") then return "มือไม่ว่าง (ถังเต็มหรือปลาใหญ่เกิน)" end
        if hum.SeatPart then return "กำลังนั่งรถ/เรืออยู่ (กรุณาลงก่อน)" end
        if hum:GetState() == Enum.HumanoidStateType.Swimming then return "กำลังว่ายน้ำอยู่" end
        return nil
    end
    
    local function buildGradeATrace(totalMs)
        local trace = {}
        local steps = 20
        local t = 0
        local baseStep = math.max(30, math.floor(totalMs / steps))
        for _ = 1, steps do
            table.insert(trace, t)
            table.insert(trace, math.random(-3, 3))
            t = t + baseStep + math.random(2, 12)
        end
        return trace
    end
    
    local function equipHarvestTool(char, hum, neededId)
        if not neededId then return true end
        local cur = char:FindFirstChildOfClass("Tool")
        if cur and cur:GetAttribute("HarvestTool") == neededId then
            return true
        end
        for _, c in ipairs(LocalPlayer.Backpack:GetChildren()) do
            if c:IsA("Tool") and c:GetAttribute("HarvestTool") == neededId then
                hum:EquipTool(c)
                task.wait(0.25)
                return true
            end
        end
        return false
    end
    
        local function updateDashboards()
            updateStatus()
            updateRichStatus()
        end
        for _, attrName in ipairs({ "Money", "RaftLevel", "CrabTrapsOwned", "BucketCount", "BoatsOwned" }) do
            table.insert(connections, LocalPlayer:GetAttributeChangedSignal(attrName):Connect(function()
                if isAlive() then updateDashboards() end
            end))
        end
    
    -- Anti-AFK
    table.insert(connections, LocalPlayer.Idled:Connect(function()
        if not isAlive() then return end
        if (Options.AntiAfk and Options.AntiAfk.Value) or (Options.AutoRich and Options.AutoRich.Value) then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
            end)
        end
    end))
    
    -- ฟัง Event ตกปลา
    local fishingEvent = getRemote("FishingEvent")
    if fishingEvent then
        table.insert(connections, fishingEvent.OnClientEvent:Connect(function(kind, data)
            if not isAlive() then return end
            data = type(data) == "table" and data or {}
            if kind == "Bite" and data.castId == state.activeCastId then
                state.biteData = data
            elseif (kind == "Lost" or kind == "Ended") and data.castId == state.activeCastId then
                state.lostData = data
            elseif kind == "Caught" and data.fish then
                local fish = data.fish
                state.caught = state.caught + 1
                local spName = fish.species or "ไม่ทราบชนิด"
                local w = tonumber(fish.weightKg)
                local mut = fish.mutation and (" [" .. tostring(fish.mutation) .. "]") or ""
                state.lastFish = string.format("%s (%.1f กก.)%s", tostring(spName), w or 0, mut)
                updateStatus()
                updateRichStatus()
    
                local illMode = illegalMap[Options.IllegalMode.Value] or "Release"
                if fish.illegal and illMode ~= "Ask" then
                    local illRemote = getRemote("IllegalChoice")
                    if illRemote then
                        task.spawn(function()
                            task.wait(0.25)
                            pcall(illRemote.InvokeServer, illRemote, fish.id, illMode)
                        end)
                    end
                elseif type(data.great) == "table" and data.great.token and (Options.AutoGreatCatch.Value or Options.AutoRich.Value) then
                    local token = data.great.token
                    local gcRemote = getRemote("GreatCatchChoice")
                    if gcRemote then
                        task.spawn(function()
                            task.wait(1.1)
                            local ok, res = pcall(gcRemote.InvokeServer, gcRemote, fish.id, "Keep", token)
                            if ok and type(res) == "table" and res.key == "TOO_FAST" then
                                task.wait(0.5)
                                pcall(gcRemote.InvokeServer, gcRemote, fish.id, "Keep", token)
                            end
                        end)
                    end
                end
            end
        end))
    end
    
    -- Helper: ตกปลา 1 ตัว (จัดการ CAST_BUSY / TOO_FAST / CAST_NO_WATER)
    local function doOneFishCatch(activeFlagFn, customAimDir, statusCb)
        local castRemote = getRemote("CastLine")
        local hookRemote = getRemote("HookFish")
        local resultRemote = getRemote("MinigameResult")
        local cancelRemote = getRemote("CancelCast")
        local chargeRemote = getRemote("FishCharge")
        local bucketRemote = getRemote("FishBucket")
    
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not char or not hum or hum.Health <= 0 or not hrp then return false, "รอตัวละครเกิด" end
    
        if (Options.AutoDismount.Value or Options.AutoRich.Value) and hum.SeatPart then
            dismountIfSeated(char, hum, hrp)
        end
    
        local held = char:FindFirstChild("HeldFish")
        if held and (Options.AutoBucket.Value or Options.AutoRich.Value) and bucketRemote then
            local bucketOk = held:GetAttribute("BucketOk") == true
            local bCount = tonumber(LocalPlayer:GetAttribute("BucketCount")) or 0
            local bCap = tonumber(LocalPlayer:GetAttribute("BucketCap")) or 0
            if bucketOk and bCap > 0 and bCount < bCap then
                pcall(bucketRemote.InvokeServer, bucketRemote, "Put")
                task.wait(0.45)
            end
        end
    
        local rod, equipped = findRod()
        if not rod then return false, "ไม่พบเบ็ดตกปลา" end
        if not equipped then
            if Options.AutoEquip.Value or Options.AutoRich.Value then
                hum:EquipTool(rod)
                task.wait(0.25)
            else
                return false, "กรุณาถือเบ็ดตกปลาก่อน"
            end
        end
    
        if (Options.AutoFish and Options.AutoFish.Value) or (Options.AutoRich and Options.AutoRich.Value) then
            ensureQuitRubberJob()
        end
        if LocalPlayer:GetAttribute("Carrying") == "Trap" and Options.AutoRich and Options.AutoRich.Value then
            ensureClearCarriedTrap(activeFlagFn)
        end
    
        local blockWhy = checkCastBlock(char, hum)
        if blockWhy then return false, blockWhy end
    
        state.activeCastId = nil
        state.biteData = nil
        state.lostData = nil
    
        local aimDir = customAimDir or getAimDirection(char)
        local power = tonumber(Options.CastPower.Value) or 1.0
        if chargeRemote then pcall(chargeRemote.FireServer, chargeRemote, true) end
        task.wait(0.15)
        local okCast, castRes = pcall(castRemote.InvokeServer, castRemote, power, aimDir)
        if chargeRemote then pcall(chargeRemote.FireServer, chargeRemote, false) end
    
        if okCast and type(castRes) == "table" and not castRes.ok and (castRes.key == "CAST_BUSY" or castRes.key == "TOO_FAST" or castRes.key == "MOVE_WAIT" or castRes.key == "CAST_NO_WATER") then
            if castRes.key == "CAST_BUSY" and cancelRemote then
                pcall(cancelRemote.InvokeServer, cancelRemote)
            end
            task.wait(1.1)
            if not isAlive() or not activeFlagFn() then return false, "ยกเลิก" end
            okCast, castRes = pcall(castRemote.InvokeServer, castRemote, power, aimDir)
        end
    
        if not okCast or type(castRes) ~= "table" or not castRes.ok or type(castRes.args) ~= "table" then
            local reason = (okCast and type(castRes) == "table" and castRes.key) or tostring(castRes)
            return false, reason
        end
    
        state.activeCastId = castRes.args.castId
        if statusCb then statusCb("เหวี่ยงแล้ว! รอปลากินเหยื่อ...") end
    
        local waitStart = os.clock()
        while isAlive() and activeFlagFn() and not state.biteData and not state.lostData do
            if os.clock() - waitStart > 45 or not char.Parent or hum.Health <= 0 then break end
            task.wait(0.05)
        end
    
        if not isAlive() or not activeFlagFn() or state.lostData or not state.biteData then
            if state.activeCastId and cancelRemote then pcall(cancelRemote.InvokeServer, cancelRemote) end
            state.activeCastId = nil
            return false, state.lostData and "ปลาหลุด" or "ยกเลิก"
        end
    
        local window = tonumber(state.biteData.window) or 1.2
        local reactDelay = math.min(tonumber(Options.BiteDelay.Value) or 0.15, math.max(0.02, window * 0.65))
        if statusCb then statusCb("ปลากินเหยื่อ! กำลังวัดเบ็ด...") end
        task.wait(reactDelay)
    
        if not isAlive() or not activeFlagFn() or state.lostData then
            if cancelRemote then pcall(cancelRemote.InvokeServer, cancelRemote) end
            state.activeCastId = nil
            return false, "ยกเลิก"
        end
    
        local castId = state.activeCastId
        local okHook, hookRes = pcall(hookRemote.InvokeServer, hookRemote, castId)
        if not okHook or type(hookRes) ~= "table" or not hookRes.ok or type(hookRes.args) ~= "table" or not hookRes.args.params then
            local key = (okHook and type(hookRes) == "table" and hookRes.key) or tostring(hookRes)
            state.activeCastId = nil
            return false, "วัดพลาด: " .. tostring(key)
        end
    
        local params = hookRes.args.params
        local solved, toggles, steps = solveMinigame(params)
        if not solved then
            toggles = {}
            steps = math.min(60, ReelSim.maxSteps(params))
        end
    
        local waitSec = math.max(0.25, (steps * ReelSim.STEP) * (tonumber(Options.TimeFactor.Value) or 0.96))
        local reelStart = os.clock()
        while isAlive() and activeFlagFn() and not state.lostData do
            local left = waitSec - (os.clock() - reelStart)
            if left <= 0 then break end
            if statusCb then statusCb(string.format("กำลังดึงปลา... %.1f วิ", left)) end
            task.wait(0.05)
        end
    
        if not isAlive() or not activeFlagFn() or state.lostData then
            if cancelRemote then pcall(cancelRemote.InvokeServer, cancelRemote) end
            state.activeCastId = nil
            return false, "ยกเลิก"
        end
    
        if statusCb then statusCb("กำลังนำปลาขึ้น...") end
        local okRes, finRes = pcall(resultRemote.InvokeServer, resultRemote, castId, solved, toggles, steps)
        state.activeCastId = nil
        task.wait(0.35)
    
        if (Options.AutoBucket.Value or Options.AutoRich.Value) and bucketRemote and LocalPlayer.Character then
            local h = LocalPlayer.Character:FindFirstChild("HeldFish")
            if h and h:GetAttribute("BucketOk") == true then
                local bCount = tonumber(LocalPlayer:GetAttribute("BucketCount")) or 0
                local bCap = tonumber(LocalPlayer:GetAttribute("BucketCap")) or 0
                if bCap > 0 and bCount < bCap then
                    pcall(bucketRemote.InvokeServer, bucketRemote, "Put")
                    task.wait(0.25)
                end
            end
        end
    
        return (okRes and type(finRes) == "table" and finRes.ok) == true, "จับปลาสำเร็จ"
    end
    
    -- =========================================================
    -- ลูปหลัก: รวยเร็วฟามอัตโนมัติ (Zero-Arrest Kaitun Fast Rich)
    -- =========================================================
    task.spawn(function()
        local rubberRemote = getRemote("RubberJob")
        local rubberEvent = getRemote("RubberJobEvent")
        local beginCrabR = getRemote("TrapBeginPull")
        local beatCrabR = getRemote("TrapPullBeat")
        local finishCrabR = getRemote("TrapFinishPull")
        local afterCrabR = getRemote("TrapAfterPull")
        local sellCrabR = getRemote("TrapSellBag")
        local startCutR = getRemote("StartCut")
        local finishCutR = getRemote("FinishCut")
        local cancelCutR = getRemote("CancelCut")
        local pickupR = getRemote("PickUpFruit")
        local sellFruitR = getRemote("SellFruit")
        local bucketR = getRemote("FishBucket")
        local getStateR = getRemote("GetState")
        local shopCatR = getRemote("ShopCatalog")
        local shopBuyR = getRemote("ShopBuy")
        local trapBuyR = getRemote("TrapBuy")
        local trapTakeR = getRemote("TrapTake")
        local trapDeployR = getRemote("TrapDeploy")
        local upgradeRaftR = getRemote("UpgradeRaft")
        local gardenR = getRemote("GardenAction")
        local feedCageR = getRemote("FeedCage")
        local bailR = getRemote("JailPayBail")
        local richTreeRestUntil = {}
        local richFruitRestUntil = {}
        local nextKaitunCooldownUntil = 0
        local nextCageFeedAt = 0
    
        local function richOn()
            return isAlive() and Options.AutoRich and Options.AutoRich.Value
        end
    
        local function fetchLiveState()
            if not getStateR then return nil end
            local okS, sRes = invokeWithRetry(getStateR)
            if okS and type(sRes) == "table" and sRes.ok and type(sRes.data) == "table" then
                return sRes.data
            end
            return nil
        end
    
        local function runKaitunUpgradeCheck(atFishMarket)
            if not richOn() or not (Options.RichKaitunMode and Options.RichKaitunMode.Value) then return end
            if os.clock() < nextKaitunCooldownUntil then return end
    
            local stateData = fetchLiveState()
            for _ = 1, 5 do
                if not richOn() then break end
                local money = tonumber(LocalPlayer:GetAttribute("Money")) or 0
                local goal = getNextKaitunGoal(stateData)
                if goal.kind == "maxed" or money < (tonumber(goal.cost) or math.huge) then
                    break
                end
    
                if goal.kind == "boat" and os.clock() < state.nextBoatTry then
                    break
                end
    
                if goal.kind == "raft" then
                    if not upgradeRaftR then break end
                    updateRichStatus("กำลังอัปเกรด " .. goal.label .. "...", "ไก่ตันอัปเกรด")
                    local okU, uRes = invokeWithRetry(upgradeRaftR)
                    if okU and type(uRes) == "table" and uRes.ok then
                        state.kaitunBought = state.kaitunBought + 1
                        stateData = fetchLiveState()
                        updateRichStatus("สำเร็จ: " .. goal.label, "ไก่ตันอัปเกรด")
                        Fluent:Notify({ Title = "HeeYai | ไก่ตัน", Content = "อัปเกรดสำเร็จ: " .. goal.label, Duration = 4 })
                        task.wait(0.45)
                    else
                        nextKaitunCooldownUntil = os.clock() + 15
                        break
                    end
                elseif goal.kind == "rod" or goal.kind == "trap" then
                    if not atFishMarket then
                        local mCF = getLandmarkCFrame("market")
                        if not mCF then break end
                        local okM = safeMoveTo(mCF, richOn, function(d)
                            updateRichStatus("เงินถึงแล้ว! เดินไปร้านซื้อ " .. goal.label .. " (" .. d .. "m)", "ไก่ตันซื้อของ")
                        end)
                        if not okM or not richOn() then break end
                        atFishMarket = true
                    end
    
                    if goal.kind == "rod" then
                        if not shopBuyR then break end
                        local targetRodId = goal.id
                        if shopCatR then
                            local okCat, catRes = invokeWithRetry(shopCatR, "rod_shop", true)
                            if okCat and type(catRes) == "table" and catRes.ok and type(catRes.data) == "table" and type(catRes.data.items) == "table" then
                                local liveItem
                                for _, it in ipairs(catRes.data.items) do
                                    if it.id == targetRodId then liveItem = it break end
                                end
                                if liveItem and liveItem.price and money < tonumber(liveItem.price) then
                                    nextKaitunCooldownUntil = os.clock() + 8
                                    break
                                end
                            end
                        end
                        updateRichStatus("กำลังซื้อ " .. goal.label .. "...", "ไก่ตันซื้อของ")
                        local okB, bRes = invokeWithRetry(shopBuyR, "rod_shop", targetRodId)
                        if okB and type(bRes) == "table" and bRes.ok then
                            state.kaitunBought = state.kaitunBought + 1
                            updateRichStatus("ซื้อสำเร็จ: " .. goal.label, "ไก่ตันซื้อของ")
                            Fluent:Notify({ Title = "HeeYai | ไก่ตัน", Content = "ซื้อเบ็ดใหม่แล้ว: " .. goal.label, Duration = 4 })
                            local bestRod, equipped = findRod()
                            local c = LocalPlayer.Character
                            local h = c and c:FindFirstChildOfClass("Humanoid")
                            if bestRod and not equipped and h then pcall(h.EquipTool, h, bestRod) end
                            task.wait(0.45)
                        else
                            nextKaitunCooldownUntil = os.clock() + 15
                            break
                        end
                    else -- trap
                        if not trapBuyR then break end
                        updateRichStatus("กำลังซื้อ " .. goal.label .. "...", "ไก่ตันซื้อของ")
                        local okT, tRes = invokeWithRetry(trapBuyR)
                        if okT and type(tRes) == "table" and tRes.ok then
                            state.kaitunBought = state.kaitunBought + 1
                            state.nextTrapTakeTry = 0
                            updateRichStatus("ซื้อไซปูเพิ่มแล้ว!", "ไก่ตันซื้อของ")
                            Fluent:Notify({ Title = "HeeYai | ไก่ตัน", Content = "ซื้อไซดักปูเพิ่มแล้ว!", Duration = 4 })
                            task.wait(0.45)
                        else
                            nextKaitunCooldownUntil = os.clock() + 20
                            break
                        end
                    end
                elseif goal.kind == "boat" then
                    if not shopBuyR then break end
                    local bCF = getLandmarkCFrame("boatShop")
                    if not bCF then break end
                    local okM = safeMoveTo(bCF, richOn, function(d)
                        updateRichStatus("เดินไปอู่เรือเพื่อ " .. goal.label .. " (" .. d .. "m)", "ไก่ตันซื้อเรือ")
                    end)
                    if not okM or not richOn() then break end
                    atFishMarket = false
                    if shopCatR then invokeWithRetry(shopCatR, "boat_shop", true) end
                    task.wait(0.35)
                    updateRichStatus("กำลังซื้อ " .. goal.label .. "...", "ไก่ตันซื้อเรือ")
                    local okB, bRes = invokeWithRetry(shopBuyR, "boat_shop", goal.id)
                    if okB and type(bRes) == "table" and bRes.ok then
                        state.kaitunBought = state.kaitunBought + 1
                        updateRichStatus("ซื้อเรือสำเร็จ: " .. goal.label, "ไก่ตันซื้อเรือ")
                        Fluent:Notify({ Title = "HeeYai | ไก่ตัน", Content = "ปลดล็อกเรือใหม่: " .. goal.label, Duration = 4 })
                        task.wait(0.5)
                    else
                        state.nextBoatTry = os.clock() + 45
                        break
                    end
                else
                    break
                end
            end
        end
    
        local function tryAutoDeployTraps()
            if not richOn() or not (Options.RichAutoDeployTrap and Options.RichAutoDeployTrap.Value) then return end
            if not trapTakeR or not trapDeployR then return end
            local trapsOwned, deployedCount = getTrapStatus()
            local carrying = LocalPlayer:GetAttribute("Carrying") == "Trap"
            if not carrying and (trapsOwned <= deployedCount or os.clock() < state.nextTrapTakeTry) then
                return
            end
    
            if not pickCrabBait(false) then
                if carrying then
                    ensureClearCarriedTrap(richOn, function(d) updateRichStatus("เก็บไซปูกลับชั้นวาง (ไม่มีเหยื่อ) " .. d .. "m", "วางไซปู") end)
                end
                return
            end
    
            local east = isEastPlotSide()
            local candidates = east and {
                Vector3.new(368, 5.4, 385), Vector3.new(350, 5.4, 385), Vector3.new(368, 5.4, 403), Vector3.new(350, 5.4, 403),
                Vector3.new(465, 5.4, 385), Vector3.new(485, 5.4, 385), Vector3.new(465, 5.4, 403), Vector3.new(485, 5.4, 403),
            } or {
                Vector3.new(65, 5.4, 385), Vector3.new(83, 5.4, 385), Vector3.new(101, 5.4, 385), Vector3.new(119, 5.4, 385),
                Vector3.new(65, 5.4, 403), Vector3.new(83, 5.4, 403), Vector3.new(101, 5.4, 403), Vector3.new(119, 5.4, 403),
            }
    
            local tries = 0
            while richOn() and tries < 3 do
                tries = tries + 1
                trapsOwned, deployedCount = getTrapStatus()
                carrying = LocalPlayer:GetAttribute("Carrying") == "Trap"
                if not carrying and trapsOwned <= deployedCount then break end
    
                local baitChoice = pickCrabBait(false)
                if not baitChoice then
                    if carrying then ensureClearCarriedTrap(richOn) end
                    break
                end
    
                if not carrying then
                    local rackCF = getMyRaftRackCFrame()
                    if rackCF then
                        local okM = safeMoveTo(rackCF, richOn, function(d)
                            updateRichStatus("เดินไปหยิบไซปูที่ชั้นวางบนแพ (" .. d .. "m)", "วางไซปู")
                        end)
                        if not okM or not richOn() then break end
                    end
                    local okTake, takeRes = invokeWithRetry(trapTakeR)
                    carrying = LocalPlayer:GetAttribute("Carrying") == "Trap"
                    if not carrying and (not okTake or type(takeRes) ~= "table" or not takeRes.ok) then
                        state.nextTrapTakeTry = os.clock() + 90
                        break
                    end
                    task.wait(0.25)
                end
    
                -- หาจุดวางในโซน NearShore ฝั่งเดียวกับแพ (นอก NO_DEPLOY_BOXES, ห่างไซอื่น >= 16 studs)
                local deployPos = nil
                local ctFolder = workspace:FindFirstChild("CrabTraps")
                for _, cand in ipairs(candidates) do
                    local tooClose = false
                    if ctFolder then
                        for _, tr in ipairs(ctFolder:GetChildren()) do
                            if tr:IsA("Model") then
                                local tp = findPos(tr)
                                if tp and (Vector3.new(tp.X, 0, tp.Z) - Vector3.new(cand.X, 0, cand.Z)).Magnitude < 16 then
                                    tooClose = true
                                    break
                                end
                            end
                        end
                    end
                    if not tooClose then deployPos = cand; break end
                end
                if not deployPos then break end
    
                local okMove = safeMoveTo(levelCFrame(deployPos, deployPos + Vector3.new(0, 0, -1)), richOn, function(d)
                    updateRichStatus("เดินไปจุดวางไซปู (" .. d .. "m)", "วางไซปู")
                end)
                if not okMove or not richOn() then break end
    
                baitChoice = pickCrabBait(false)
                if not baitChoice then break end
    
                updateRichStatus("กำลังวางไซดักปู (" .. baitChoice .. ")...", "วางไซปู")
                local okDep, depRes = invokeWithRetry(trapDeployR, baitChoice, Vector3.new(0, 0, -1))
                if not okDep or type(depRes) ~= "table" or not depRes.ok then
                    state.nextTrapTakeTry = os.clock() + 30
                    break
                end
                task.wait(0.45)
            end
            if LocalPlayer:GetAttribute("Carrying") == "Trap" and richOn() then
                ensureClearCarriedTrap(richOn)
            end
        end
    
        local function tendOwnRaftGardenAndCages()
            if not richOn() or not (Options.RichAutoGardenHarvest and Options.RichAutoGardenHarvest.Value) then return end
            local gReady = tonumber(LocalPlayer:GetAttribute("GardenReady")) or 0
            if gReady > 0 and gardenR then
                local plots = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Plots")
                local myGarden
                if plots then
                    for _, pl in ipairs(plots:GetChildren()) do
                        local raft = pl:FindFirstChild("Raft")
                        local g = raft and raft:FindFirstChild("Garden")
                        if g and g:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                            myGarden = g
                            break
                        end
                    end
                end
                if myGarden then
                    local spots = myGarden:FindFirstChild("Spots")
                    if spots then
                        for _, sp in ipairs(spots:GetChildren()) do
                            if not richOn() then break end
                            local idx = tonumber(string.match(sp.Name, "Spot_(%d+)"))
                            if idx and sp:GetAttribute("Stage") == "Stage3" then
                                local spPos = findPos(sp)
                                if spPos then
                                    safeMoveTo(levelCFrame(spPos + Vector3.new(0, 3.0, 2), spPos), richOn, function(d)
                                        updateRichStatus("เดินเก็บผักบนแพตัวเอง (" .. d .. "m)", "สวนแพ")
                                    end)
                                end
                                if richOn() then
                                    updateRichStatus("เก็บผักแปลงที่ " .. idx .. "...", "สวนแพ")
                                    invokeWithRetry(gardenR, "Harvest", idx)
                                    task.wait(0.35)
                                end
                            end
                        end
                    end
                end
            end
    
            local scoops = tonumber(LocalPlayer:GetAttribute("FeedScoops")) or 0
            if scoops > 0 and feedCageR and os.clock() >= nextCageFeedAt then
                local plotIdx = tonumber(LocalPlayer:GetAttribute("PlotIndex"))
                local st = fetchLiveState()
                if plotIdx and st and type(st.cages) == "table" then
                    for idx, cage in ipairs(st.cages) do
                        if type(cage) == "table" and (tonumber(cage.used) or 0) > 0 and (tonumber(cage.ready) or 0) < (tonumber(cage.used) or 0) then
                            invokeWithRetry(feedCageR, plotIdx, idx)
                            task.wait(0.3)
                        end
                    end
                end
                nextCageFeedAt = os.clock() + 180
            end
        end
    
        local function sellAtFishMarket()
            local bCount = tonumber(LocalPlayer:GetAttribute("BucketCount")) or 0
            local cBag = tonumber(LocalPlayer:GetAttribute("CrabBagCount")) or 0
            local hasHeld = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HeldFish") ~= nil
            if bCount <= 0 and cBag <= 0 and not hasHeld then return false end
    
            ensureQuitRubberJob()
            local mCF = getLandmarkCFrame("market")
            if not mCF then return false end
            local okM = safeMoveTo(mCF, richOn, function(d)
                updateRichStatus("เดินทางไปตลาดขายปลา (" .. d .. "m)", "ขายตลาด")
            end)
            if not okM or not richOn() then return false end
    
            updateRichStatus("กำลังขายปลา & ปูที่ตลาด...", "ขายตลาด")
            if bucketR and hasHeld then pcall(bucketR.InvokeServer, bucketR, "Put") end
            local okSell, sellMsg = sellAllFishRemote()
            if okSell then
                updateRichStatus(sellMsg, "ขายตลาด")
            end
            task.wait(0.3)
            if sellCrabR and (tonumber(LocalPlayer:GetAttribute("CrabBagCount")) or 0) > 0 then
                invokeWithRetry(sellCrabR)
            end
            task.wait(0.45)
            return true
        end
    
        local function runIslandFarming(hrp, char, hum)
            local safeOnly = Options.RichSafeNoCrime and Options.RichSafeNoCrime.Value
            local stars = tonumber(LocalPlayer:GetAttribute("WantedStars")) or 0
            if stars > 0 and safeOnly then
                updateRichStatus("มีดาวตำรวจ (" .. stars .. " ดาว) — งดขึ้นเกาะเพื่อความปลอดภัย", "หลบตำรวจ")
                return
            end
    
            -- A) ตัดทุเรียน & ขาย (ทำเฉพาะเมื่อผู้ใช้ปิด Safe Mode เท่านั้น! ค่าเริ่มต้นปลอดภัยจะข้ามเพื่อกันติดคุก 100%)
            if Options.RichDoOrchard.Value and not safeOnly and sellFruitR then
                local quota = tonumber(LocalPlayer:GetAttribute("OrchardQuotaLeft")) or 0
                local giantPos = Vector3.new(374, 7, 577)
                local pickedAny = false
                if startCutR and finishCutR and hasHarvestTool("Pole") and equipHarvestTool(char, hum, "Pole") then
                    local fruitsToCut = {}
                    local of = workspace:FindFirstChild("OrchardFruit")
                    local fNow = os.clock()
                    if of then
                        for _, f in ipairs(of:GetChildren()) do
                            if f:GetAttribute("TreeType") == "Durian" and fNow >= (richFruitRestUntil[f] or 0) then
                                local pos = f:GetAttribute("Tip") or findPos(f)
                                if pos then
                                    local gDist, gAlert = getNearestGuardDist(pos)
                                    local isGiant = (pos - giantPos).Magnitude < 30
                                    if not gAlert and gDist > 80 and (isGiant or quota > 0) then
                                        table.insert(fruitsToCut, { model = f, pos = pos, giant = isGiant })
                                    end
                                end
                            end
                        end
                    end
                    table.sort(fruitsToCut, function(a, b)
                        if a.giant ~= b.giant then return a.giant end
                        return (a.pos - hrp.Position).Magnitude < (b.pos - hrp.Position).Magnitude
                    end)
    
                    local limit = math.min(2, #fruitsToCut)
                    for i = 1, limit do
                        if not richOn() or isImprisoned(char) or (tonumber(LocalPlayer:GetAttribute("WantedStars")) or 0) > 0 then break end
                        local item = fruitsToCut[i]
                        local f = item.model
                        if f.Parent then
                            local pos = item.pos
                            local gDistNow, gAlertNow = getNearestGuardDist(pos)
                            if gAlertNow or gDistNow < 75 then break end
                            local standY = math.min(pos.Y, 10.5)
                            local destCF = levelCFrame(Vector3.new(pos.X, standY, pos.Z - 4), pos)
                            local okMove = safeMoveTo(destCF, richOn, function(d)
                                updateRichStatus(string.format("แอบไปต้น %s (%dm)", f.Name, d), "แอบตัดทุเรียน")
                            end)
                            if okMove and richOn() and not isImprisoned(char) then
                                updateRichStatus("ตัดทุเรียน " .. f.Name, "แอบตัดทุเรียน")
                                local okS, sRes = invokeWithRetry(startCutR, f.Name)
                                if okS and type(sRes) == "table" and sRes.ok and type(sRes.args) == "table" then
                                    local cTime = tonumber(sRes.args.cutTime) or 2.2
                                    task.wait(cTime + 0.15)
                                    if richOn() and not isImprisoned(char) then
                                        local okF, fRes = invokeWithRetry(finishCutR, f.Name)
                                        if okF and type(fRes) == "table" and fRes.ok then
                                            state.orchardCut = state.orchardCut + 1
                                            pickedAny = true
                                        else
                                            richFruitRestUntil[f] = os.clock() + 30
                                        end
                                    elseif cancelCutR then
                                        pcall(cancelCutR.InvokeServer, cancelCutR)
                                    end
                                else
                                    richFruitRestUntil[f] = os.clock() + 30
                                end
                            end
                        end
                    end
                end
    
                if richOn() and not isImprisoned(char) and (pickedAny or LocalPlayer:GetAttribute("Carrying") == "Fruit") then
                    local buyerCF = getLandmarkCFrame("orchardBuyer")
                    if buyerCF then
                        local okM = safeMoveTo(buyerCF, richOn, function(d)
                            updateRichStatus("เดินไปขายทุเรียน (" .. d .. "m)", "ขายผลไม้")
                        end)
                        if okM and richOn() then
                            updateRichStatus("กำลังขายผลไม้...", "ขายผลไม้")
                            invokeWithRetry(sellFruitR)
                            task.wait(0.4)
                        end
                    end
                end
            end
            if not richOn() or isImprisoned(char) then return end
    
            -- B) กรีดยางถูกกฎหมาย (Rubber Job 4 ต้น -> จ่ายค่าจ้าง ฿1,200 - ฿6,000 ไม่ติดดาว!)
            if Options.RichDoRubber.Value and rubberRemote then
                if LocalPlayer:GetAttribute("Carrying") == "Trap" then
                    ensureClearCarriedTrap(richOn, function(d) updateRichStatus("เก็บไซปูบนแพก่อนขึ้นเกาะ (" .. d .. "m)", "เตรียมตัว") end)
                    if not richOn() or isImprisoned(char) then return end
                end
                if char:FindFirstChild("HeldFish") or (LocalPlayer:GetAttribute("Carrying") ~= nil and LocalPlayer:GetAttribute("Carrying") ~= "Trap") then
                    sellAtFishMarket()
                    if not richOn() or isImprisoned(char) then return end
                end
                if LocalPlayer:GetAttribute("Job") ~= "Rubber" then
                    local dCF = getLandmarkCFrame("rubberDesk")
                    if dCF then
                        local okM = safeMoveTo(dCF, richOn, function(d)
                            updateRichStatus("เดินไปโต๊ะสมัครงานกรีดยาง (" .. d .. "m)", "กรีดยาง")
                        end)
                        if okM and richOn() and not isImprisoned(char) then
                            hum:UnequipTools()
                            task.wait(0.3)
                            updateRichStatus("กำลังสมัครงานกรีดยาง...", "กรีดยาง")
                            invokeWithRetry(rubberRemote, "SignUp")
                            task.wait(0.35)
                        end
                    end
                end
    
                if LocalPlayer:GetAttribute("Job") == "Rubber" then
                    local tappedThisRound = 0
                    local treeAttempts = 0
                    while richOn() and not isImprisoned(char) and tappedThisRound < 4 and treeAttempts < 14 do
                        treeAttempts = treeAttempts + 1
                        local targetTree, bestScore = nil, -math.huge
                        local now = os.clock()
                        for _, t in ipairs(CollectionService:GetTagged("HarvestTree")) do
                            if t:IsA("Model") and t:GetAttribute("TreeType") == "Rubber" then
                                local restAt = richTreeRestUntil[t] or 0
                                local tapBy = t:GetAttribute("JobTapBy")
                                local fCount = tonumber(t:GetAttribute("FruitCount")) or 0
                                if now >= restAt and (not tapBy or tapBy == 0 or tapBy == LocalPlayer.UserId) and fCount == 0 then
                                    local tP = t:GetPivot().Position
                                    local d = (tP - hrp.Position).Magnitude
                                    local gDist = getNearestGuardDist(tP)
                                    -- ชอบต้นที่อยู่ห่าง NPC เจ้าของสวนและใกล้ตัว
                                    local score = math.min(gDist, 120) * 2 - d
                                    if score > bestScore then bestScore = score; targetTree = t end
                                end
                            end
                        end
                        if not targetTree then break end
    
                        local cup = targetTree:FindFirstChild("RubberCup", true) or targetTree:FindFirstChildWhichIsA("BasePart", true)
                        local tPos = cup and cup.Position or targetTree:GetPivot().Position
                        local okM = safeMoveTo(levelCFrame(tPos + Vector3.new(0, 1.5, -3), tPos), richOn, function(d)
                            updateRichStatus(string.format("เดินไปต้นยาง (%d/4) %dm", tappedThisRound + 1, d), "กรีดยาง")
                        end)
                        if not okM or not richOn() or isImprisoned(char) then break end
    
                        updateRichStatus(string.format("กำลังกรีดยาง (%d/4)...", tappedThisRound + 1), "กรีดยาง")
                        local okStart, sRes = invokeWithRetry(rubberRemote, "TapStart", targetTree)
                        if okStart and type(sRes) == "table" and sRes.ok then
                            local miniOn = ReplicatedStorage:GetAttribute("RubberTapMiniLiveOn") == true
                            local delaySec = miniOn and (tonumber(Options.RubberDelay.Value) or 1.05) or 2.55
                            task.wait(delaySec)
                            if not richOn() or isImprisoned(char) then
                                if rubberEvent then pcall(rubberEvent.FireServer, rubberEvent, "TapCancel") end
                                break
                            end
                            local okF, fRes
                            if miniOn then
                                okF, fRes = invokeWithRetry(rubberRemote, "TapFinish", "A", buildGradeATrace(math.floor(delaySec * 900)))
                            else
                                okF, fRes = invokeWithRetry(rubberRemote, "TapFinish")
                            end
                            if okF and type(fRes) == "table" and fRes.ok then
                                state.rubberTapped = state.rubberTapped + 1
                                tappedThisRound = tappedThisRound + 1
                                richTreeRestUntil[targetTree] = os.clock() + 305
                                updateRichStatus("กรีดสำเร็จ! (" .. tappedThisRound .. "/4)", "กรีดยาง")
                            else
                                richTreeRestUntil[targetTree] = os.clock() + 35
                            end
                        else
                            local failKey = okStart and type(sRes) == "table" and sRes.key or ""
                            local restDur = (failKey == "JOB_RUBBER_RESTING" or failKey == "JOB_RUBBER_HAS_LUMP") and 180 or 35
                            richTreeRestUntil[targetTree] = os.clock() + restDur
                        end
                        task.wait(0.35)
                    end
                    if LocalPlayer:GetAttribute("Job") == "Rubber" and not isImprisoned(char) then
                        updateRichStatus("รับค่าจ้างและออกงานกรีดยางเพื่อกลับไปตกปลา...", "กรีดยาง")
                        ensureQuitRubberJob()
                    end
                end
            end
        end
    
        local function runSeaFarming()
            ensureQuitRubberJob()
            -- 0) วางไซปูถ้ามีไซว่างในคลัง
            tryAutoDeployTraps()
            if not richOn() then return end
    
            -- 1) ดักปูถ้ามีไซพร้อมเก็บ (เช็กก่อนว่ามีไซอยู่ไหม)
            local trapsOwned, deployedTraps = getTrapStatus()
            if Options.RichDoCrab.Value and (trapsOwned > 0 or deployedTraps > 0) and beginCrabR and finishCrabR then
                local ctFolder = workspace:FindFirstChild("CrabTraps")
                if ctFolder then
                    for _, tr in ipairs(ctFolder:GetChildren()) do
                        if not richOn() then break end
                        if tr:IsA("Model") and tr:GetAttribute("OwnerUserId") == LocalPlayer.UserId and tr:GetAttribute("TrapId") then
                            local items = tonumber(tr:GetAttribute("Items")) or 0
                            local baitDone = tr:GetAttribute("BaitDone") == true
                            if items > 0 or baitDone then
                                local trapId = tr:GetAttribute("TrapId")
                                local floatP = tr:FindFirstChild("Float", true)
                                local tPos = floatP and floatP.Position or tr:GetPivot().Position
                                local surfY = tonumber(tr:GetAttribute("SurfaceY")) or tPos.Y
                                local okM = safeMoveTo(levelCFrame(Vector3.new(tPos.X, math.max(surfY + 5.5, 6.5), tPos.Z - 4), tPos), richOn, function(d)
                                    updateRichStatus("เดินทางไปดึงไซปู (" .. d .. "m)", "ดักปู")
                                end)
                                if okM and richOn() then
                                    local okB, bRes = invokeWithRetry(beginCrabR, trapId)
                                    if okB and type(bRes) == "table" and bRes.ok and type(bRes.args) == "table" then
                                        local beats = tonumber(bRes.args.beats) or 3
                                        local gap = math.max(tonumber(bRes.args.autoGap) or 0.75, 0.50)
                                        updateRichStatus("กำลังดึงไซปู...", "ดักปู")
                                        for _ = 1, beats do
                                            if not richOn() then break end
                                            task.wait(gap)
                                            pcall(beatCrabR.InvokeServer, beatCrabR, trapId, true, workspace:GetServerTimeNow())
                                        end
                                        task.wait(0.35)
                                        local okF, fRes = invokeWithRetry(finishCrabR, trapId, beats)
                                        if okF and type(fRes) == "table" and fRes.ok then
                                            state.crabPulled = state.crabPulled + 1
                                            task.wait(0.3)
                                            local baitChoice = pickCrabBait(true)
                                            if afterCrabR then pcall(afterCrabR.InvokeServer, afterCrabR, trapId, baitChoice) end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            if not richOn() then return end
    
            -- 2) ตกปลาบนแพ & ขายที่ตลาด FishMarket (เช็กก่อนว่ามีเบ็ดไหม)
            if Options.RichDoFish.Value then
                local hasRod = findRod()
                if not hasRod then
                    updateRichStatus("ยังไม่มีเบ็ดตกปลา -> ข้ามไปฟาร์มเกาะหาเงินซื้อเบ็ด", "เช็กอุปกรณ์")
                else
                    local raftCF, raftOutDir = getMyRaftCFrame()
                    if raftCF then
                        local okM = safeMoveTo(raftCF, richOn, function(d)
                            updateRichStatus("เดินทางไปขอบแพตกปลา (" .. d .. "m)", "ตกปลา")
                        end)
                        if okM and richOn() then
                            tendOwnRaftGardenAndCages()
                            if richOn() then safeMoveTo(raftCF, richOn) end
                            local bCap = tonumber(LocalPlayer:GetAttribute("BucketCap")) or 7
                            local targetCatches = math.max(3, bCap)
                            local failCount = 0
                            for _ = 1, targetCatches do
                                if not richOn() or isImprisoned(LocalPlayer.Character) then break end
                                local bCount = tonumber(LocalPlayer:GetAttribute("BucketCount")) or 0
                                if bCap > 0 and bCount >= bCap then break end
                                if Options.RichKaitunMode and Options.RichKaitunMode.Value then
                                    local gNow = getNextKaitunGoal(nil)
                                    local mNow = tonumber(LocalPlayer:GetAttribute("Money")) or 0
                                    if gNow.kind == "rod" and gNow.level <= 3 and mNow >= (tonumber(gNow.cost) or math.huge) then
                                        break
                                    end
                                end
                                local okFish, fishMsg = doOneFishCatch(richOn, raftOutDir, function(st)
                                    updateRichStatus(st, "ตกปลา")
                                end)
                                if not okFish then
                                    failCount = failCount + 1
                                    updateRichStatus("ตกปลา: " .. tostring(fishMsg), "ตกปลา")
                                    if failCount >= 3 then break end
                                    task.wait(0.8)
                                else
                                    failCount = 0
                                end
                                task.wait(0.45)
                            end
                        end
                    end
                end
            end
    
            if richOn() and not isImprisoned(LocalPlayer.Character) then
                local visitedMarket = sellAtFishMarket()
                if richOn() and not isImprisoned(LocalPlayer.Character) then
                    runKaitunUpgradeCheck(visitedMarket)
                    if visitedMarket then tryAutoDeployTraps() end
                end
            end
        end
    
        while isAlive() do
            if not Options.AutoRich.Value then
                if state.richPhase ~= "-" then
                    state.richPhase = "-"
                    updateRichStatus("พร้อมทำงาน (คลิกเดียวเริ่มฟาร์ม)", "-")
                end
                task.wait(0.3)
                continue
            end
    
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not char or not hum or hum.Health <= 0 or not hrp then
                updateRichStatus("รอตัวละครเกิด...", "เตรียมพร้อม")
                task.wait(0.5)
                continue
            end
    
            -- 0.1) หากโดนจับ / ติดคุก / ใส่กุญแจมือ -> หยุดเดินทันที (ห้ามวาปชนกำแพงคุก!)
            local jailedNow = isImprisoned(char)
            if jailedNow then
                if Options.RichAutoBail and Options.RichAutoBail.Value and bailR then
                    local bCost = tonumber(LocalPlayer:GetAttribute("BailCost")) or 0
                    local mNow = tonumber(LocalPlayer:GetAttribute("Money")) or 0
                    if bCost > 0 and mNow >= bCost then
                        updateRichStatus("กำลังจ่ายประกันตัว (฿" .. formatBaht(bCost) .. ")...", "ติดคุก")
                        invokeWithRetry(bailR)
                        task.wait(1.0)
                        continue
                    end
                end
                local rem = math.floor(tonumber(LocalPlayer:GetAttribute("JailRemaining")) or 0)
                updateRichStatus(string.format("ติดคุกอยู่ (เหลือ %d วิ) — หยุดเดินอัตโนมัติ", rem), "ติดคุก")
                task.wait(1.0)
                continue
            end
    
            state.richCycles = state.richCycles + 1
            dismountIfSeated(char, hum, hrp)
            if not richOn() then continue end
    
            -- 0.2) ขายของที่เต็มค้างไว้ก่อนเลย (เช่น ปลาเต็มถัง 7/7 หรือกระเป๋าปูเกือบเต็ม)
            local bCountStart = tonumber(LocalPlayer:GetAttribute("BucketCount")) or 0
            local bCapStart = tonumber(LocalPlayer:GetAttribute("BucketCap")) or 7
            local cBagStart = tonumber(LocalPlayer:GetAttribute("CrabBagCount")) or 0
            if (bCapStart > 0 and bCountStart >= bCapStart) or cBagStart >= 10 or char:FindFirstChild("HeldFish") then
                sellAtFishMarket()
                if not richOn() then continue end
            end
    
            -- 0.3) เช็กซื้อ/อัปเกรดของทันทีถ้าเงินถึงเป้าหมายไก่ตันแล้ว
            if richOn() then
                runKaitunUpgradeCheck(false)
            end
            if not richOn() then continue end
    
            -- 1) รับรางวัลเควส/รายวัน
            if Options.RichDoQuests.Value then
                local dReady = tonumber(LocalPlayer:GetAttribute("DailyClaimable")) or 0
                local qOn = ReplicatedStorage:GetAttribute("LiveOff_Quests") ~= true
                local qReady = qOn and (tonumber(LocalPlayer:GetAttribute("QuestClaimable")) or 0) or 0
                if dReady > 0 or qReady > 0 or state.richCycles % 5 == 1 then
                    updateRichStatus("ตรวจรับรางวัลรายวัน/เควส...", "รับรางวัล")
                    pcall(claimAllRewards, true)
                end
            end
            if not richOn() then continue end
    
            -- เลือกลำดับตามโซนปัจจุบัน เพื่อลดเวลาเดินทางไปมา (ถ้าติดดาวให้ไปฝั่งแพก่อน)
            local starsNow = tonumber(LocalPlayer:GetAttribute("WantedStars")) or 0
            if hrp.Position.Z >= 420 and starsNow == 0 then
                runIslandFarming(hrp, char, hum)
                if richOn() then runKaitunUpgradeCheck(false) end
                if richOn() then runSeaFarming() end
            else
                runSeaFarming()
                if richOn() then runIslandFarming(hrp, char, hum) end
                if richOn() then runKaitunUpgradeCheck(false) end
            end
    
            updateRichStatus("จบรอบฟาร์ม! กำลังเริ่มรอบถัดไป...", "วนลูป")
            task.wait(0.5)
        end
    end)
    
    -- =========================================================
    -- ลูป 1: ตกปลาอัตโนมัติ (+ วนลูปขายเมื่อถังเต็ม)
    -- =========================================================
    task.spawn(function()
        local bucketRemote = getRemote("FishBucket")
        local function fishOn()
            return isAlive() and Options.AutoFish.Value and not Options.AutoRich.Value
        end
    
        while isAlive() do
            if not fishOn() then
                if state.status ~= "พร้อมใช้งาน" then updateStatus("พร้อมใช้งาน") end
                task.wait(0.25)
                continue
            end
    
            local char = LocalPlayer.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not char or not hrp then
                updateStatus("รอตัวละครเกิด...")
                task.wait(0.5)
                continue
            end
            if isImprisoned(char) then
                updateStatus("ติดคุกอยู่ — หยุดอัตโนมัติ")
                task.wait(1)
                continue
            end
    
            if Options.AutoSellLoop.Value then
                local bCount = tonumber(LocalPlayer:GetAttribute("BucketCount")) or 0
                local bCap = tonumber(LocalPlayer:GetAttribute("BucketCap")) or 0
                if bCap > 0 and bCount >= bCap then
                    local savedCF = flattenCF(hrp.CFrame)
                    local mode = fullBucketActionMap[Options.FullBucketMode.Value] or "market"
                    if mode == "raft" then
                        local raftCF = getLandmarkCFrame("raft")
                        if raftCF and safeMoveTo(raftCF, fishOn, function(d) updateStatus("เดินไปแพ (" .. d .. "m)") end) then
                            if bucketRemote then pcall(bucketRemote.InvokeServer, bucketRemote, "Pour") end
                            task.wait(0.5)
                            safeMoveTo(savedCF, fishOn, function(d) updateStatus("เดินกลับจุดตกปลา (" .. d .. "m)") end)
                        end
                    else
                        local mCF = getLandmarkCFrame("market")
                        if mCF and safeMoveTo(mCF, fishOn, function(d) updateStatus("เดินไปตลาด (" .. d .. "m)") end) then
                            sellAllFishRemote()
                            task.wait(0.5)
                            safeMoveTo(savedCF, fishOn, function(d) updateStatus("เดินกลับจุดตกปลา (" .. d .. "m)") end)
                        end
                    end
                    continue
                end
            end
    
            local ok, msg = doOneFishCatch(fishOn, nil, updateStatus)
            updateStatus(ok and "จับปลาสำเร็จ!" or tostring(msg))
            task.wait(tonumber(Options.CastDelay.Value) or 0.6)
        end
    end)
    
    -- =========================================================
    -- ลูป 2: กรีดยางอัตโนมัติ (RubberJob + RubberCups)
    -- =========================================================
    task.spawn(function()
        local rubberRemote = getRemote("RubberJob")
        local rubberEvent = getRemote("RubberJobEvent")
        local startCutR = getRemote("StartCut")
        local finishCutR = getRemote("FinishCut")
        local cancelCutR = getRemote("CancelCut")
        local treeRestUntil = {}
        local rubberRoundTaps = 0
    
        local function rubOn()
            return isAlive() and Options.AutoRubber.Value and not Options.AutoRich.Value
        end
    
        while isAlive() do
            if Options.AutoRich.Value or (not Options.AutoRubber.Value and not Options.AutoRubberCup.Value) then
                if state.rubberStatus ~= "พร้อมใช้งาน" then updateRubberStatus("พร้อมใช้งาน") end
                if rubberRoundTaps > 0 and not Options.AutoRich.Value then
                    rubberRoundTaps = 0
                    ensureQuitRubberJob()
                end
                task.wait(0.3)
                continue
            end
    
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not char or not hum or hum.Health <= 0 or not hrp then
                updateRubberStatus("รอตัวละคร...")
                task.wait(0.5)
                continue
            end
            if isImprisoned(char) then
                updateRubberStatus("ติดคุกอยู่ — หยุดอัตโนมัติ")
                task.wait(1)
                continue
            end
    
            if rubOn() and rubberRemote then
                if LocalPlayer:GetAttribute("Job") ~= "Rubber" then
                    local dCF = getLandmarkCFrame("rubberDesk")
                    if dCF and safeMoveTo(dCF, rubOn, function(d) updateRubberStatus("เดินไปโต๊ะงาน (" .. d .. "m)") end) then
                        hum:UnequipTools()
                        task.wait(0.25)
                        local okS, sRes = invokeWithRetry(rubberRemote, "SignUp")
                        if not okS or type(sRes) ~= "table" or not sRes.ok then
                            local key = okS and type(sRes) == "table" and sRes.key or tostring(sRes)
                            updateRubberStatus("สมัครงานไม่สำเร็จ: " .. tostring(key))
                            task.wait(2.0)
                            continue
                        end
                        task.wait(0.4)
                    end
                end
    
                local targetTree, bestDist = nil, math.huge
                local now = os.clock()
                for _, t in ipairs(CollectionService:GetTagged("HarvestTree")) do
                    if t:IsA("Model") and t:GetAttribute("TreeType") == "Rubber" then
                        local restAt = treeRestUntil[t] or 0
                        local tapBy = t:GetAttribute("JobTapBy")
                        local fCount = tonumber(t:GetAttribute("FruitCount")) or 0
                        if now >= restAt and (not tapBy or tapBy == 0 or tapBy == LocalPlayer.UserId) and fCount == 0 then
                            local pos = t:GetPivot().Position
                            local dist = (pos - hrp.Position).Magnitude
                            if dist < bestDist then bestDist = dist; targetTree = t end
                        end
                    end
                end
    
                if not targetTree then
                    updateRubberStatus("รอต้นยางพักฟื้น...")
                    task.wait(1.5)
                else
                    local cupPart = targetTree:FindFirstChild("RubberCup", true) or targetTree:FindFirstChildWhichIsA("BasePart", true)
                    local targetPos = cupPart and cupPart.Position or targetTree:GetPivot().Position
                    local okM = safeMoveTo(levelCFrame(targetPos + Vector3.new(0, 1.5, -3), targetPos), rubOn, function(d)
                        updateRubberStatus("เดินไปต้น " .. targetTree.Name .. " (" .. d .. "m)")
                    end)
                    if okM and rubOn() then
                        local okStart, startRes = invokeWithRetry(rubberRemote, "TapStart", targetTree)
                        if okStart and type(startRes) == "table" and startRes.ok then
                            local miniOn = ReplicatedStorage:GetAttribute("RubberTapMiniLiveOn") == true
                            local delaySec = tonumber(Options.RubberDelay.Value) or 1.05
                            if not miniOn then delaySec = math.max(delaySec, 2.55) end
                            updateRubberStatus(string.format("กำลังกรีด %s (%.1f วิ)...", targetTree.Name, delaySec))
                            task.wait(delaySec)
    
                            if not rubOn() then
                                if rubberEvent then pcall(rubberEvent.FireServer, rubberEvent, "TapCancel") end
                                continue
                            end
    
                            local okFin, finRes
                            if miniOn then
                                okFin, finRes = invokeWithRetry(rubberRemote, "TapFinish", "A", buildGradeATrace(math.floor(delaySec * 900)))
                            else
                                okFin, finRes = invokeWithRetry(rubberRemote, "TapFinish")
                            end
    
                            if okFin and type(finRes) == "table" and finRes.ok then
                                state.rubberTapped = state.rubberTapped + 1
                                rubberRoundTaps = rubberRoundTaps + 1
                                treeRestUntil[targetTree] = os.clock() + 305
                                updateRubberStatus("กรีดสำเร็จ! (" .. targetTree.Name .. ") รอบนี้ " .. rubberRoundTaps .. "/4")
                                if rubberRoundTaps >= 4 then
                                    updateRubberStatus("ครบ 4 ต้นแล้ว กำลังรับค่าจ้าง...")
                                    ensureQuitRubberJob()
                                    rubberRoundTaps = 0
                                end
                            else
                                local key = okFin and type(finRes) == "table" and finRes.key or tostring(finRes)
                                treeRestUntil[targetTree] = os.clock() + 35
                                updateRubberStatus("ผลกรีด: " .. tostring(key))
                            end
                        else
                            local key = okStart and type(startRes) == "table" and startRes.key or tostring(startRes)
                            treeRestUntil[targetTree] = os.clock() + ((key == "JOB_RUBBER_RESTING" or key == "JOB_RUBBER_HAS_LUMP") and 180 or 35)
                            updateRubberStatus("ข้ามต้น (" .. tostring(key) .. ")")
                        end
                    end
                    task.wait(0.3)
                end
            end
    
            if Options.AutoRubberCup.Value and not Options.AutoRich.Value and startCutR and finishCutR then
                local canTool = char:FindFirstChild("Rubber Can") or (LocalPlayer:FindFirstChild("Backpack") and LocalPlayer.Backpack:FindFirstChild("Rubber Can"))
                if canTool then
                    if canTool.Parent ~= char then hum:EquipTool(canTool); task.wait(0.25) end
                    local of = workspace:FindFirstChild("OrchardFruit")
                    if of then
                        for _, fruit in ipairs(of:GetChildren()) do
                            if not isAlive() or not Options.AutoRubberCup.Value or Options.AutoRich.Value then break end
                            if fruit:GetAttribute("TreeType") == "Rubber" then
                                local pos = findPos(fruit) or fruit:GetAttribute("Tip")
                                if pos then
                                    local okM = safeMoveTo(CFrame.new(pos.X, 10, pos.Z - 3), function() return isAlive() and Options.AutoRubberCup.Value and not Options.AutoRich.Value end, function(d)
                                        updateRubberStatus("เดินไปถ้วยยาง (" .. d .. "m)")
                                    end)
                                    if okM then
                                        local okS, sRes = invokeWithRetry(startCutR, fruit.Name)
                                        if okS and type(sRes) == "table" and sRes.ok and type(sRes.args) == "table" then
                                            task.wait((tonumber(sRes.args.cutTime) or 1.8) + 0.15)
                                            invokeWithRetry(finishCutR, fruit.Name)
                                            state.rubberTapped = state.rubberTapped + 1
                                            updateRubberStatus("เก็บถ้วยน้ำยางสำเร็จ!")
                                        elseif cancelCutR then
                                            pcall(cancelCutR.InvokeServer, cancelCutR)
                                        end
                                    end
                                    task.wait(0.25)
                                end
                            end
                        end
                    end
                else
                    updateRubberStatus("ไม่พบ Rubber Can ในตัว")
                    task.wait(1)
                end
            end
        end
    end)
    
    -- =========================================================
    -- ลูป 3: ดักปูอัตโนมัติ (CrabTrap)
    -- =========================================================
    task.spawn(function()
        local beginR = getRemote("TrapBeginPull")
        local beatR = getRemote("TrapPullBeat")
        local finishR = getRemote("TrapFinishPull")
        local afterR = getRemote("TrapAfterPull")
        local cancelR = getRemote("TrapCancelPull")
    
        local function crabOn()
            return isAlive() and Options.AutoCrab.Value and not Options.AutoRich.Value
        end
    
        while isAlive() do
            if not crabOn() then
                if state.crabStatus ~= "พร้อมใช้งาน" then updateCrabStatus("พร้อมใช้งาน") end
                task.wait(0.3)
                continue
            end
    
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not char or not hum or hum.Health <= 0 or not hrp then
                updateCrabStatus("รอตัวละคร...")
                task.wait(0.5)
                continue
            end
            if isImprisoned(char) then
                updateCrabStatus("ติดคุกอยู่ — หยุดอัตโนมัติ")
                task.wait(1)
                continue
            end
    
            local ctFolder = workspace:FindFirstChild("CrabTraps")
            local readyTrap = nil
            if ctFolder then
                for _, tr in ipairs(ctFolder:GetChildren()) do
                    if tr:IsA("Model") and tr:GetAttribute("OwnerUserId") == LocalPlayer.UserId and tr:GetAttribute("TrapId") then
                        local items = tonumber(tr:GetAttribute("Items")) or 0
                        local baitDone = tr:GetAttribute("BaitDone") == true
                        if items > 0 or baitDone then readyTrap = tr; break end
                    end
                end
            end
    
            if not readyTrap then
                updateCrabStatus("รอไซปูติดเหยื่อ...")
                task.wait(2.0)
                continue
            end
    
            local trapId = readyTrap:GetAttribute("TrapId")
            local floatPart = readyTrap:FindFirstChild("Float", true)
            local tPos = floatPart and floatPart.Position or readyTrap:GetPivot().Position
            local surfY = tonumber(readyTrap:GetAttribute("SurfaceY")) or tPos.Y
    
            local okM = safeMoveTo(levelCFrame(Vector3.new(tPos.X, math.max(surfY + 5.5, 6.5), tPos.Z - 4), tPos), crabOn, function(d)
                updateCrabStatus("เดินทางไปดึงไซ (" .. d .. "m)")
            end)
            if not okM or not crabOn() then continue end
    
            local okB, bRes = invokeWithRetry(beginR, trapId)
            if okB and type(bRes) == "table" and bRes.ok and type(bRes.args) == "table" then
                local beats = tonumber(bRes.args.beats) or 3
                local gap = math.max(tonumber(bRes.args.autoGap) or 0.75, 0.50)
                updateCrabStatus(string.format("กำลังดึงไซ (%d จังหวะ)...", beats))
                for _ = 1, beats do
                    if not crabOn() then
                        if cancelR then pcall(cancelR.InvokeServer, cancelR, trapId) end
                        break
                    end
                    task.wait(gap)
                    pcall(beatR.InvokeServer, beatR, trapId, true, workspace:GetServerTimeNow())
                end
    
                if crabOn() then
                    task.wait(0.35)
                    local okF, fRes = invokeWithRetry(finishR, trapId, beats)
                    if okF and type(fRes) == "table" and fRes.ok then
                        state.crabPulled = state.crabPulled + 1
                        updateCrabStatus("ดึงไซสำเร็จ! กำลังจัดการเหยื่อ...")
                        task.wait(0.3)
                        local action = crabBaitMap[Options.CrabBaitMode.Value] or "Chunk"
                        if action == "Chunk" and (tonumber(LocalPlayer:GetAttribute("BaitChunk")) or 0) <= 0 then
                            action = pickCrabBait(true)
                        elseif action == "Fish" and (tonumber(LocalPlayer:GetAttribute("BaitSmallFish")) or 0) <= 0 then
                            action = pickCrabBait(true)
                        end
                        if afterR then pcall(afterR.InvokeServer, afterR, trapId, action) end
                        updateCrabStatus("เรียบร้อย (" .. action .. ")")
                    else
                        local key = okF and type(fRes) == "table" and fRes.key or tostring(fRes)
                        updateCrabStatus("ดึงไม่สำเร็จ: " .. tostring(key))
                    end
                end
            else
                local key = okB and type(bRes) == "table" and bRes.key or tostring(bRes)
                updateCrabStatus("เริ่มดึงไม่สำเร็จ: " .. tostring(key))
            end
            task.wait(1.0)
        end
    end)
    
    -- =========================================================
    -- ลูป 4: ฟาร์มผลไม้ (OrchardFruit + OrchardDropped)
    -- =========================================================
    task.spawn(function()
        local startCutR = getRemote("StartCut")
        local finishCutR = getRemote("FinishCut")
        local cancelCutR = getRemote("CancelCut")
        local pickupR = getRemote("PickUpFruit")
        local putBasketR = getRemote("PutInBasket")
        local orchFruitRestUntil = {}
    
        local toolNeed = { Durian = "Pole", Sator = "Pole", Palm = "Chisel", Coconut = nil }
    
        local function orchOn()
            return isAlive() and Options.AutoOrchard.Value and not Options.AutoRich.Value
        end
    
        while isAlive() do
            if not orchOn() then
                if state.orchardStatus ~= "พร้อมใช้งาน" then updateOrchardStatus("พร้อมใช้งาน") end
                task.wait(0.3)
                continue
            end
    
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not char or not hum or hum.Health <= 0 or not hrp then
                updateOrchardStatus("รอตัวละคร...")
                task.wait(0.5)
                continue
            end
            if isImprisoned(char) then
                updateOrchardStatus("ติดคุกอยู่ — หยุดอัตโนมัติ")
                task.wait(1)
                continue
            end
    
            if Options.AutoPickDropped.Value and pickupR then
                local dropped = workspace:FindFirstChild("OrchardDropped")
                local dropItem = dropped and dropped:GetChildren()[1]
                if dropItem and not char:FindFirstChild("HeldFish") then
                    local pos = findPos(dropItem)
                    if pos and (pos - hrp.Position).Magnitude < 250 then
                        local okM = safeMoveTo(CFrame.new(pos + Vector3.new(0, 3, -2)), orchOn, function(d)
                            updateOrchardStatus("เดินเก็บผลไม้ (" .. d .. "m)")
                        end)
                        if okM and orchOn() then
                            invokeWithRetry(pickupR, dropItem.Name)
                            task.wait(0.25)
                            if putBasketR and LocalPlayer:GetAttribute("Carrying") == "Fruit" then
                                pcall(putBasketR.InvokeServer, putBasketR)
                            end
                        end
                    end
                end
            end
    
            local filter = Options.OrchardFilter.Value or {}
            local of = workspace:FindFirstChild("OrchardFruit")
            local targetFruit, targetType, bestDist = nil, nil, math.huge
    
            if of then
                local oNow = os.clock()
                for _, f in ipairs(of:GetChildren()) do
                    local tType = f:GetAttribute("TreeType")
                    if tType and filter[tType] == true and tType ~= "Rubber" and oNow >= (orchFruitRestUntil[f] or 0) then
                        local pos = f:GetAttribute("Tip") or findPos(f)
                        if pos then
                            local d = (pos - hrp.Position).Magnitude
                            if d < bestDist then bestDist = d; targetFruit = f; targetType = tType end
                        end
                    end
                end
            end
    
            if not targetFruit then
                updateOrchardStatus("ไม่มีผลไม้ที่ตรงเงื่อนไข...")
                task.wait(1.5)
                continue
            end
    
            if LocalPlayer:GetAttribute("Carrying") == "Fruit" and putBasketR then
                pcall(putBasketR.InvokeServer, putBasketR)
                task.wait(0.25)
            end
    
            local reqTool = toolNeed[targetType]
            if reqTool and not equipHarvestTool(char, hum, reqTool) then
                updateOrchardStatus("ขาดอุปกรณ์: " .. reqTool)
                task.wait(1.5)
                continue
            end
    
            local pos = targetFruit:GetAttribute("Tip") or findPos(targetFruit)
            local standY = math.min(pos.Y, 10.5)
            local okM = safeMoveTo(levelCFrame(Vector3.new(pos.X, standY, pos.Z - 4), pos), orchOn, function(d)
                updateOrchardStatus(string.format("เดินไป %s (%dm)", targetType, d))
            end)
            if not okM or not orchOn() then continue end
    
            local okS, sRes = invokeWithRetry(startCutR, targetFruit.Name)
            if okS and type(sRes) == "table" and sRes.ok and type(sRes.args) == "table" then
                local cTime = tonumber(sRes.args.cutTime) or 2.0
                updateOrchardStatus(string.format("กำลังตัด %s (%.1f วิ)...", targetType, cTime))
                task.wait(cTime + 0.15)
                if orchOn() then
                    local okF, fRes = invokeWithRetry(finishCutR, targetFruit.Name)
                    if okF and type(fRes) == "table" and fRes.ok then
                        state.orchardCut = state.orchardCut + 1
                        updateOrchardStatus("ตัดสำเร็จ! (" .. targetType .. ")")
                    else
                        orchFruitRestUntil[targetFruit] = os.clock() + 30
                    end
                elseif cancelCutR then
                    pcall(cancelCutR.InvokeServer, cancelCutR)
                end
            else
                local key = okS and type(sRes) == "table" and sRes.key or tostring(sRes)
                orchFruitRestUntil[targetFruit] = os.clock() + 30
                updateOrchardStatus("ตัดไม่สำเร็จ: " .. tostring(key))
                task.wait(0.5)
            end
            task.wait(0.25)
        end
    end)
    
    -- =========================================================
    -- ลูป 5: รับเควส & รางวัลรายวัน + กันจมน้ำอัตโนมัติ
    -- =========================================================
    task.spawn(function()
        while isAlive() do
            local c = LocalPlayer.Character
            local hm = c and c:FindFirstChildOfClass("Humanoid")
            local rp = c and c:FindFirstChild("HumanoidRootPart")
            if Options.AntiDrown and Options.AntiDrown.Value and (
                (Options.AutoRich and Options.AutoRich.Value)
                or (Options.AutoCrab and Options.AutoCrab.Value)
                or (Options.AutoFish and Options.AutoFish.Value)
                or travelBusy
            ) then
                antiDrownStep(c, hm, rp)
            else
                hideWaterFloor()
            end
            task.wait(0.15)
        end
    end)
    
    task.spawn(function()
        while isAlive() do
            if Options.AutoClaimQuests.Value and not Options.AutoRich.Value then
                pcall(claimAllRewards, true)
                task.wait(15)
            else
                task.wait(1)
            end
        end
    end)
    
    -- =========================================================
    -- ล้างข้อมูลเมื่อปิดหรือโหลดใหม่
    -- =========================================================
    local function cleanup()
        if not scriptAlive then return end
        scriptAlive = false
        state.cancelTravel = true
        destroyWaterFloor()
        for _, c in ipairs(connections) do
            pcall(function() c:Disconnect() end)
        end
        table.clear(connections)
        if state.activeCastId then
            local cancelRemote = getRemote("CancelCast")
            if cancelRemote then pcall(cancelRemote.InvokeServer, cancelRemote) end
            state.activeCastId = nil
        end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum.AutoRotate = true end) end
        if char then
            for _, pName in ipairs({ "HumanoidRootPart", "UpperTorso", "LowerTorso", "Torso" }) do
                local p = char:FindFirstChild(pName)
                if p and p:IsA("BasePart") then pcall(function() p.CanCollide = true end) end
            end
        end
        pcall(function()
            Fluent:Destroy()
        end)
    end
    
    HubCtx.RegisterCleanup(cleanup)
    
    SaveManager:SetLibrary(Fluent)
    InterfaceManager:SetLibrary(Fluent)
    
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({})
    
    pcall(function() InterfaceManager:SetFolder("HeeYai") end)
    pcall(function() SaveManager:SetFolder("HeeYai/NativeSoutherner") end)
    
    pcall(function() InterfaceManager:BuildInterfaceSection(Tabs.Settings) end)
    pcall(function() SaveManager:BuildConfigSection(Tabs.Settings) end)
    
    pcall(function() Window:SelectTab(1) end)
    updateRichStatus("พร้อมทำงาน (คลิกเดียวเริ่มฟาร์ม)", "-")
    updateStatus("พร้อมใช้งาน")
    updateRubberStatus("พร้อมใช้งาน")
    updateCrabStatus("พร้อมใช้งาน")
    updateOrchardStatus("พร้อมใช้งาน")
    
    pcall(function()
        Fluent:Notify({
            Title = "HeeYai Hub",
            Content = "อัปเดตแก้บัคข้ามเซิฟ (ฝั่งตะวันออก/ตะวันตก + เหยื่อ + กรีดยาง + กันจมน้ำ) แล้ว!",
            Duration = 5
        })
    end)
    
    pcall(function() SaveManager:LoadAutoloadConfig() end)
end

-- ============================================================================
-- 5) ตัวเริ่มทำงานอัตโนมัติ (รันแค่ไฟล์เดียวแล้วแยกเข้าเกมที่ตรงกับ PlaceId / GameId)
-- ============================================================================
local matched = matchGameEntry()
if matched and type(GAME_MODULES[matched.key]) == "function" then
    GAME_MODULES[matched.key](HubCtx)
else
    GAME_MODULES.Universal(HubCtx)
end