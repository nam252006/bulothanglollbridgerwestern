        task.wait(2)

-- ========== CLEANUP SCRIPT CŨ ==========
if _G.NMA_CLEANUP then
    pcall(_G.NMA_CLEANUP)
end

local _connections = {}
local function trackConn(conn)
    table.insert(_connections, conn)
    return conn
end

_G.NMA_CLEANUP = function()
    -- Disconnect tất cả connections
    for _, conn in ipairs(_connections) do
        pcall(function() conn:Disconnect() end)
    end
    _connections = {}

    -- Xóa GUI cũ
    pcall(function()
        local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
        local old = playerGui:FindFirstChild("FPS_UI")
        if old then old:Destroy() end
    end)

    -- Xóa platform cũ
    pcall(function()
        local plat = workspace:FindFirstChild("NMA_Platform")
        if plat then plat:Destroy() end
    end)

    -- Xóa Rayfield cũ
    pcall(function()
        local rf = gethui():FindFirstChild("Rayfield")
        if rf then rf:Destroy() end
    end)

    print("🧹 NMA HUB: Đã dọn script cũ")
end

-- ==========================================
        local Players = game:GetService("Players")
        local RunService = game:GetService("RunService")
        local HttpService = game:GetService("HttpService")
        local UIS = game:GetService("UserInputService")
        local ReplicatedStorage = game:GetService("ReplicatedStorage")
        local TeleportService = game:GetService("TeleportService")
        local localPlayer = Players.LocalPlayer
        local playerGui = localPlayer:WaitForChild("PlayerGui")

        -- ========== WEBHOOKS ==========
        local CORPSE_WEBHOOK = "https://discord.com/api/webhooks/1494454713826152690/KQ42Vyja-22mWvfanhdL2r17EbNCp9Iupq3BSZ8lkdXRJlTewcyp2UUEBs69-mAXE_nB"
        local STAND_WEBHOOK  = "https://discord.com/api/webhooks/1494798145098481694/Cit1-Ht9CafEOTvQARyQXDOhfmuodmDPUYOu5IINfplPjNb2ts8yXBe6741wwS3-PNzc"

        -- ========== PRIORITY ==========
        local PRIORITY = {
            "SaintsLeftArm","SaintsRibcage","SaintsRightArm","SaintsLeftLeg","SaintsRightLeg",
        }

        local GENDER    = "Masculine"
        local ALIGNMENT = "Outlaw"
        local SPAWN     = "Campsite"

        -- ========== STAND CONFIG ==========
        local ALL_STANDS      = {}
        local ALL_STAND_SKINS = {}
        local SELECTED_STANDS = {}
        local SELECTED_SKINS  = {}
        local CONFIG_FILE     = "NMAHUB_stands.json"
        local BLOCK_FILE = "NMAHUB_banned.json"
        local TARGET_NAMES = {}  -- ← thêm dòng này vào đây

        local function saveStandConfig()
            pcall(function()
                writefile(CONFIG_FILE, HttpService:JSONEncode({ stands = SELECTED_STANDS, skins = SELECTED_SKINS }))
            end)
        end

        local function saveBlockList()
    local ok, err = pcall(writefile, BLOCK_FILE, table.concat(TARGET_NAMES, ";"))
    if ok then
        print("✅ Lưu thành công vào "..BLOCK_FILE)
    else
        print("❌ Lỗi: "..tostring(err))
    end
end

local function loadBlockList()
    local ok, content = pcall(readfile, BLOCK_FILE)
    if not ok or not content or content == "" then return end
    TARGET_NAMES = {}
    for name in content:gmatch("[^;]+") do
        local trimmed = name:gsub("^%s+", ""):gsub("%s+$", "")
        if trimmed ~= "" then table.insert(TARGET_NAMES, trimmed) end
    end
end

        local function loadStandConfig()
            local ok, content = pcall(readfile, CONFIG_FILE)
            if not ok or not content or content == "" then return end
            local ok2, data = pcall(function() return HttpService:JSONDecode(content) end)
            if not ok2 or not data then return end
            if type(data.stands) == "table" then SELECTED_STANDS = data.stands end
            if type(data.skins)  == "table" then SELECTED_SKINS  = data.skins  end
        end

        local function isStandSelected(standName)
            for _, n in ipairs(SELECTED_STANDS) do if n == standName then return true end end
            return false
        end

        local function isSkinSelected(s, sk)
            for _, d in ipairs(SELECTED_SKINS) do if d.stand == s and d.skin == sk then return true end end
            return false
        end

        local function loadAllStands()
            local standsFolder = ReplicatedStorage:WaitForChild("Stands", 30)
            if not standsFolder then return end

            -- Chờ folder load đủ (đếm children ổn định trong 2s)
            local lastCount = -1
            local stableFor = 0
            while stableFor < 2 do
                local count = #standsFolder:GetChildren()
                if count == lastCount then
                    stableFor += 0.5
                else
                    stableFor = 0
                    lastCount = count
                end
                task.wait(0.5)
            end

            ALL_STANDS = {}
            ALL_STAND_SKINS = {}

            for _, f in ipairs(standsFolder:GetChildren()) do
                if f.Name ~= "SkinFolders" then
                    table.insert(ALL_STANDS, f.Name)
                end
            end
            table.sort(ALL_STANDS)

            local skinFolders = standsFolder:FindFirstChild("SkinFolders")
            if skinFolders then
                for _, sf in ipairs(skinFolders:GetChildren()) do
                    local skins = {}
                    for _, sk in ipairs(sf:GetChildren()) do
                        table.insert(skins, sk.Name)
                    end
                    if #skins > 0 then
                        table.sort(skins)
                        table.insert(ALL_STAND_SKINS, { standName = sf.Name, skins = skins })
                    end
                end
            end
        end

        -- ========== HELPER ==========
        local function makeJoinCmd()
            return 'game:GetService("TeleportService"):TeleportToPlaceInstance('..tostring(game.PlaceId)..',"'..tostring(game.JobId)..'")'
        end
        local function makeJoinLink()
            return "roblox://experiences/start?placeId="..tostring(game.PlaceId).."&gameInstanceId="..tostring(game.JobId)
        end
        local function getCurrentStand()
            local s = localPlayer:GetAttribute("EquippedStand")
            return (s and s ~= "") and s or nil
        end
        local function getCurrentSkin()
            local s = localPlayer:GetAttribute("EquippedSkin")
            return (s and s ~= "") and s or nil
        end

        -- ========== VARIABLES ==========
        local autoMurderEnabled = false
        local autoShootEnabled = false
        local GunAction = nil
task.spawn(function()
    local ok, result = pcall(function()
        return ReplicatedStorage:WaitForChild("Remotes", 30):WaitForChild("GunAction", 30)
    end)
    if ok then GunAction = result end
end)
        local murderTarget = nil
        local murderConn = nil
        local autoHuntEnabled = false
        local huntHopDelay = 3  -- giây chờ sau mỗi lần hop
        local _huntRetryTimer = nil
        local autoVoidEnabled = false
        local voidConn = nil
        local autoEnabled      = true
        local isTeleporting    = false
        local foundCorpse      = false
        local hadCorpse        = false
        local wasHoldingCorpse = false   -- FIX: theo dõi để biết corpse vừa biến mất
        local autoPickup       = true
        local characterSpawned = false
        local isFirstSpawn = true  -- true = vừa vào từ màn hình chờ
        local autoPlayEnabled  = true
        local autoRejoinEnabled= true
        local noclipEnabled    = false
        local antiAfkEnabled   = false
        local bannedUsersEnabled = false
        local autoHopEnabled   = false

        local lastWipeTime     = 0
        local WIPE_COOLDOWN    = 10
        local justWiped        = false
        local currentStandName = "Chưa có"
        local checkingStand    = false   -- FIX: chống gọi check nhiều lần cùng lúc

        local HOP_MAX_PLAYERS  = 200  -- giới hạn trên (bỏ giới hạn thực tế)
        local HOP_MIN_PLAYERS  = 10   -- server phải có ít nhất 10 người
        local bannedUsersList  = {}
        local isHopping        = false
        local hopResetTimer    = tick()
        local teleportPreHoldOffset = 1.5
        local blockHopMinPlayers = 10
        local pendingBlockHop = false
        local autoBlockEnabled = false
        local isIntentionalKill = false
        local fpsLimit = 60    
        local circleConnection, camLockConnection = nil, nil
        local infjumpConnection, noclipConnection, antiAfkConnection = nil, nil, nil
        local isTweening       = false
        local infjumpLoopRunning = false
        local CIRCLE_RADIUS    = 10
        local CIRCLE_PERIOD    = 1

        local Rayfield

        local function notify(title, content, duration)
            if Rayfield then
                pcall(function() Rayfield:Notify({ Title = title, Content = content or "", Duration = duration or 3 }) end)
            end
        end

        -- ========== SAINT SPAWN ZONES ==========
local SAINT_SPAWN_ZONES = {
    Vector3.new(-1756.38, 58.40, -2985.11),
    Vector3.new(-2898.57, 73.23, -1753.96),
    Vector3.new(-4115.34, 64.52, -4983.41),
    Vector3.new(-7779.00, 46.77, -4506.00),
    Vector3.new(-4480.00, 45.26, -2003.00),
    Vector3.new(-4184.57, 46.35, -3998.02),
    Vector3.new(-4018.00, 45.00, -2765.00),
    Vector3.new(-3801.00, 242.55, -5997.00),
    -- thêm position khác vào đây sau
}
local ZONE_SIZE = Vector3.new(20, 6, 20)
local spawnZoneParts = {}

local function createSpawnZoneParts()
    -- Dọn zone cũ nếu có
    for _, p in ipairs(spawnZoneParts) do pcall(function() p:Destroy() end) end
    spawnZoneParts = {}

    for _, center in ipairs(SAINT_SPAWN_ZONES) do
        local part = Instance.new("Part")
        part.Name        = "NMA_SaintZone"
        part.Size        = ZONE_SIZE
        part.CFrame      = CFrame.new(center)
        part.Anchored    = true
        part.CanCollide  = false
        part.Transparency = 1
        part.BrickColor  = BrickColor.new("Bright red")
        part.Parent      = workspace
        table.insert(spawnZoneParts, part)
    end
end

-- Hàm check: corpse có nằm trong vùng spawn không?
local function isRealCorpse(corpsePart)
    if not corpsePart or not corpsePart.Parent then return false end
    local pos = corpsePart.Position
    for _, zone in ipairs(spawnZoneParts) do
        local local_pos = zone.CFrame:PointToObjectSpace(pos)
        local half = zone.Size / 2
        if math.abs(local_pos.X) <= half.X
        and math.abs(local_pos.Y) <= half.Y
        and math.abs(local_pos.Z) <= half.Z then
            return true
        end
    end
    return false
end

-- Tạo zone ngay khi script chạy
createSpawnZoneParts()

        -- ========== NOCLIP ==========
        local function enableNoclip()
            if noclipConnection then return end
            noclipConnection = RunService.Stepped:Connect(function()
                local char = localPlayer.Character
                if not char then return end
                for _, v in ipairs(char:GetDescendants()) do
                    if v:IsA("BasePart") then v.CanCollide = false end
                end
            end)
        end

        local function disableNoclip()
            if noclipConnection then noclipConnection:Disconnect() noclipConnection = nil end
            local char = localPlayer.Character
            if char then
                for _, v in ipairs(char:GetDescendants()) do
                    if v:IsA("BasePart") then v.CanCollide = true end
                end
            end
        end

local _virtualUser = game:GetService("VirtualUser")
local _idledConn = nil

local function startAntiAfk()
    if not _idledConn then
        _idledConn = localPlayer.Idled:Connect(function()
            if not antiAfkEnabled then return end
            _virtualUser:CaptureController()
            _virtualUser:ClickButton2(Vector2.new())
            notify("🕹️ Anti AFK", "Đã ngăn kick!", 2)
        end)
    end
    if not antiAfkConnection then
        local t = tick()
        antiAfkConnection = RunService.Heartbeat:Connect(function()
            if not antiAfkEnabled then return end
            if tick() - t >= 120 then
                t = tick()
                pcall(function()
                    local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
                    if hum then hum.Jump = true end
                end)
            end
        end)
    end
end

local function stopAntiAfk()
    if _idledConn then _idledConn:Disconnect() _idledConn = nil end
    if antiAfkConnection then antiAfkConnection:Disconnect() antiAfkConnection = nil end
end

        -- ========== WEBHOOK ==========
        local function sendStandWebhook(standName, skinName, action)
            local skinText = skinName and (" | Skin: "..skinName) or ""
            pcall(function()
                request({
                    Url = STAND_WEBHOOK, Method = "POST",
                    Headers = { ["Content-Type"] = "application/json" },
                    Body = HttpService:JSONEncode({
                        username = "NMA HUB",
                        embeds = {{
                            title = action == "FOUND" and "✅ STAND FOUND!" or "⚠️ STAND WIPE",
                            color = action == "FOUND" and 65280 or 16776960,
                            fields = {
                                { name = "👤 Player",   value = localPlayer.Name,       inline = true  },
                                { name = "🎴 Stand",    value = standName..skinText,    inline = true  },
                                { name = "🕐 Time",     value = os.date("%H:%M:%S"),    inline = true  },
                                { name = "🌍 Place ID", value = tostring(game.PlaceId), inline = true  },
                                { name = "🔑 Job ID",   value = tostring(game.JobId),   inline = true  },
                                { name = "💻 Execute",  value = makeJoinCmd(),          inline = false },
                                { name = "🔗 Join Link",value = makeJoinLink(),         inline = false },
                            },
                            footer = { text = "NMA HUB" }
                        }}
                    })
                })
            end)
        end

        local webhookSent = {}
        local function sendCorpseWebhook(playerName, partName)
            local key = playerName..partName
            if webhookSent[key] then return end
            webhookSent[key] = true
            pcall(function()
                request({
                    Url = CORPSE_WEBHOOK, Method = "POST",
                    Headers = { ["Content-Type"] = "application/json" },
                    Body = HttpService:JSONEncode({
                        username = "NMA HUB",
                        embeds = {{
                            title = partName == "SaintsLeftArm" and "🦾 LEFT ARM FOUND!" or "⚠️ Saint Corpse!",
                            color = partName == "SaintsLeftArm" and 16776960 or 16711680,
                            fields = {
                                { name = "👤 Holder",   value = playerName,             inline = true  },
                                { name = "🦴 Part",     value = partName,               inline = true  },
                                { name = "🕐 Time",     value = os.date("%H:%M:%S"),    inline = true  },
                                { name = "🌍 Place ID", value = tostring(game.PlaceId), inline = true  },
                                { name = "🔑 Job ID",   value = tostring(game.JobId),   inline = true  },
                                { name = "💻 Execute",  value = makeJoinCmd(),          inline = false },
                                { name = "🔗 Join Link",value = makeJoinLink(),         inline = false },
                            },
                            footer = { text = "NMA HUB" }
                        }}
                    })
                })
            end)
        end

        -- ========== WIPE ==========
        local function wipeSlot()
            local t = tick()
            if t - lastWipeTime < WIPE_COOLDOWN then return end
            lastWipeTime = t
            justWiped = true
            pcall(function() ReplicatedStorage.Remotes.ManualWipeEvent:FireServer() end)
        end

        -- ========== CHECK STAND SAU KHI MẤT CORPSE (FIX CHÍNH) ==========
        -- Được gọi DUY NHẤT khi corpse vừa biến mất khỏi tay nhân vật
        local function checkStandAfterCorpse()
            if checkingStand then return end
            checkingStand = true

            -- Nếu không có stand/skin nào được chọn thì rejoin luôn
            if #SELECTED_STANDS == 0 and #SELECTED_SKINS == 0 then
                checkingStand = false
                notify("🔄 Rejoin", "Không có stand/skin cần giữ", 3)
                task.wait(1)
                pcall(function() TeleportService:Teleport(game.PlaceId) end)
                return
            end

            notify("🔍 Đang chờ stand...", "Corpse vừa biến mất", 3)

            -- Chờ server assign stand (tối đa 15 giây)
            local TIMEOUT = 15
            local elapsed = 0
            local stand, skin

            while elapsed < TIMEOUT do
                stand = getCurrentStand()
                skin  = getCurrentSkin()
                if stand and stand ~= "" then break end
                task.wait(0.5)
                elapsed = elapsed + 0.5
            end

            if not stand or stand == "" then
                -- Không nhận được stand → rejoin
                checkingStand = false
                notify("🔄 Không nhận Stand", "Rejoin...", 3)
                task.wait(1)
                pcall(function() TeleportService:Teleport(game.PlaceId) end)
                return
            end

            currentStandName = stand
            local standMatch = #SELECTED_STANDS > 0 and isStandSelected(stand)
            local skinMatch  = #SELECTED_SKINS > 0 and (skin ~= nil) and isSkinSelected(stand, skin)

        -- Keep nếu EITHER stand OR skin khớp
            local keep = standMatch or skinMatch

            if keep then
                -- Stand/skin đúng → webhook + queue rejoin cùng server + kick
                sendStandWebhook(stand, skin, "FOUND")
                notify("✅ STAND FOUND!", stand..(skin and (" | "..skin) or ""), 5)
                pcall(function()
                    if queue_on_teleport then
                        queue_on_teleport(
                            'game:GetService("TeleportService"):TeleportToPlaceInstance('
                            ..tostring(game.PlaceId)..',"'..tostring(game.JobId)..'")'
                        )
                    end
                end)
                task.wait(1)
                checkingStand = false
                localPlayer:Kick("✅ FOUND: "..stand..(skin and (" | "..skin) or ""))
            else
                -- Sai stand/skin → wipe
                sendStandWebhook(stand, skin, "WIPE")
                notify("⚠️ Sai Stand: "..stand, "Đang wipe...", 3)
                checkingStand = false
                wipeSlot()
            end
        end

        -- ========== SERVERHOP ==========
        -- ========== SERVERHOP ==========
    local currentJobId = game.JobId

    local function checkTargetInCurrentServer()
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= localPlayer then
                for _, name in ipairs(TARGET_NAMES) do
                    if player.Name:lower() == name:lower() then return true end
                end
            end
        end
        return false
    end

    local function hopToServer(reason)
    if isHopping then return end
    isHopping = true
    hopResetTimer = tick()
    notify("🔄 Server Hop", reason or "Đang tìm server...", 3)
    task.spawn(function()
        local BASE_URL = "https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Desc&limit=100"
        
        local function tryHop()
            local ok, result = pcall(function()
                local raw = game:HttpGet(BASE_URL)
                local data = HttpService:JSONDecode(raw)
                if not data or not data.data then return false end

                -- Ưu tiên: đủ người + không full
                local preferred = {}
                -- Chấp nhận: ít người hơn min nhưng vẫn có chỗ
                local fallback = {}

                for _, s in ipairs(data.data) do
                    if s.id ~= game.JobId and s.playing < s.maxPlayers then
                        if s.playing >= HOP_MIN_PLAYERS then
                            table.insert(preferred, s)
                        else
                            table.insert(fallback, s)
                        end
                    end
                end

                local pool = #preferred > 0 and preferred or fallback
                if #pool == 0 then
                    warn("hopToServer: không tìm thấy server nào có chỗ")
                    return false
                end

                local server = pool[math.random(1, #pool)]
                notify("✅ Server found!", "Players: "..server.playing.."/"..server.maxPlayers, 3)
                TeleportService:TeleportToPlaceInstance(game.PlaceId, server.id)
                return true
            end)
            return ok and result == true
        end

        local hopStart = tick()
        local attempt = 0
        while true do
            attempt += 1
            if tryHop() then break end
            -- Timeout 60s thay vì 30s, nghỉ lâu hơn giữa các lần thử
            if tick() - hopStart > 60 then
    warn("hopToServer: timeout 60s sau "..attempt.." lần thử")
    notify("⚠️ Hop Timeout", "Không tìm thấy server – Đang rejoin...", 3)
    task.wait(2)
    pcall(function() TeleportService:Teleport(game.PlaceId) end)
    break
end
            task.wait(2)  -- nghỉ 2s giữa các lần thử thay vì 0.1s
        end
        isHopping = false
    end)
end
    local function checkAndBlockHop()
        if pendingBlockHop then return end
        if #TARGET_NAMES == 0 then return end
        if not autoBlockEnabled then return end

        local blockedFound = nil
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= localPlayer then
                for _, name in ipairs(TARGET_NAMES) do
                    if player.Name:lower() == name:lower() then
                        blockedFound = player
                        break
                    end
                end
            end
            if blockedFound then break end
        end

        if not blockedFound then return end

        pendingBlockHop = true
        notify("⚠️ Blocked Account!", blockedFound.Name.." đang trong server – chờ 3s...", 3)

        task.spawn(function()
            task.wait(3)
            local stillHere = false
            for _, player in ipairs(Players:GetPlayers()) do
                if player.Name:lower() == blockedFound.Name:lower() then
                    stillHere = true
                    break
                end
            end

            if not stillHere then
                notify("✅ Blocked Account đã out", "Không cần hop", 3)
                pendingBlockHop = false
                return
            end

            notify("🔄 Hopping", "Blocked Account vẫn còn trong server", 3)
            pendingBlockHop = false

            task.spawn(function()
                local BASE_URL = "https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Desc&limit=100"
                local function listServers()
                    local raw = game:HttpGet(BASE_URL)
                    return HttpService:JSONDecode(raw)
                end
                while true do
                    local ok, result = pcall(function()
                        local data = listServers()
                        local validServers = {}
                        for _, s in ipairs(data.data) do
                            if s.playing >= blockHopMinPlayers and s.playing < s.maxPlayers and s.id ~= game.JobId then
                                table.insert(validServers, s)
                            end
                        end
                        if #validServers == 0 then return false end
                        local server = validServers[math.random(1, #validServers)]
                        notify("✅ Server found!", "Players: "..server.playing.."/"..server.maxPlayers, 3)
                        TeleportService:TeleportToPlaceInstance(game.PlaceId, server.id)
                        return true
                    end)
                    if ok and result then break end
                    task.wait(0.1)
                end
            end)
        end)
    end

    local function shouldHop()
    if not autoHopEnabled then return false end
    local n = #Players:GetPlayers()
    if n < HOP_MIN_PLAYERS then return true, "Server ít người ("..n.."/"..HOP_MIN_PLAYERS.." min)" end
    if #TARGET_NAMES > 0 and checkTargetInCurrentServer() then
        return true, "Có blocked account trong server"
    end
    return false
end

local function isCorpseHeldByOthers()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character then
            for _, name in ipairs(PRIORITY) do
                if player.Character:FindFirstChild(name) then
                    return true
                end
            end
        end
    end
    return false
end

        -- ========== AUTO PLAY (FIX: retry loop) ==========
        -- FIX: dùng vòng lặp retry thay vì fire 1 lần, tránh fire quá sớm
        local function tryClickPlay()
        if not autoPlayEnabled then return end
        task.spawn(function()
            for _ = 1, 60 do   -- tăng lên 60 lần = 30 giây
                local menu = playerGui:FindFirstChild("MainMenu")
                if menu then
                    local btnContainer = menu:FindFirstChild("ButtonContainer")
                    local btn = btnContainer and btnContainer:FindFirstChild("PlayButton")
                    if btn then
                        local ok, conns = pcall(getconnections, btn.MouseButton1Click)
                        if ok and conns and #conns > 0 then
                            for _, conn in ipairs(conns) do
                                pcall(function() conn:Fire() end)
                            end
                            notify("▶️ Auto Play", "Đã bấm Play!", 2)
                            return
                        end
                    end
                end
                task.wait(0.5)
            end
            notify("⚠️ Auto Play", "Không tìm thấy nút Play sau 30s", 3)
        end)
    end

        local function doAutoPlay()
            if not autoPlayEnabled then return end
            task.spawn(function()
                -- Chờ UI sẵn sàng (tối đa 10s)
                local ui
                for _ = 1, 20 do
                    ui = playerGui:FindFirstChild("CharacterCreationUI")
                    if ui then break end
                    task.wait(0.5)
                end
                if not ui then return end

                -- Chờ thêm để đảm bảo buttons đã được bind
                task.wait(1)

                local c = ui:FindFirstChild("MainContainer")
                if not c then return end

                local function fireBtn(obj)
                    if not obj then return end
                    local conns = getconnections(obj.MouseButton1Click)
                    for _, conn in ipairs(conns) do conn:Fire() end
                end

                fireBtn(c.Step1_Gender and c.Step1_Gender[GENDER])  task.wait(0.5)
                fireBtn(c.ContinueButton)                            task.wait(0.5)
                fireBtn(c.Step2_Alignment and c.Step2_Alignment[ALIGNMENT]) task.wait(0.5)
                fireBtn(c.ContinueButton)                            task.wait(0.5)
                local spawnBtn = c.Step3_Spawn and c.Step3_Spawn.SpawnList and c.Step3_Spawn.SpawnList[SPAWN]
                fireBtn(spawnBtn)                                    task.wait(0.5)
                fireBtn(c.ContinueButton)                            task.wait(1.5)

                -- Bấm Play sau character creation
                tryClickPlay()
                task.wait(2)
                justWiped = false
                isFirstSpawn = true  -- đánh dấu nhân vật này vừa spawn từ màn hình chờ
            end)
        end

        -- FIX: Dùng polling để bắt cả trường hợp GUI đã tồn tại trước khi script chạy
        task.spawn(function()
            -- Bắt MainMenu nếu đã có sẵn
            if playerGui:FindFirstChild("MainMenu") then
                task.wait(1)  -- đợi 1s để game bind events
                tryClickPlay()
            end
            -- Bắt CharacterCreationUI nếu đã có sẵn
            if playerGui:FindFirstChild("CharacterCreationUI") then
                doAutoPlay()
            end
        end)

        playerGui.ChildAdded:Connect(function(child)
            if child.Name == "MainMenu" then
                task.wait(1)  -- FIX: đợi 1s trước khi click
                tryClickPlay()
            end
            if child.Name == "CharacterCreationUI" then
                doAutoPlay()
            end
        end)

        local function stopInfjump()
            if infjumpConnection then infjumpConnection:Disconnect() infjumpConnection = nil end
        end

        local function stopInfjumpLoop()
            infjumpLoopRunning = false
            stopInfjump()
        end

        local function checkCorpseAttached()
            local char = localPlayer.Character
            if not char then return false end
            for _, name in ipairs(PRIORITY) do
                if char:FindFirstChild(name) then return true, name end
            end
            return false
        end

        local function startInfjump(duration, onDone)
            local t = tick()
            infjumpConnection = RunService.Heartbeat:Connect(function()
                local char = localPlayer.Character
                if not char then return end
                local hrp = char:FindFirstChild("HumanoidRootPart")
                local hum = char:FindFirstChild("Humanoid")
                if not hrp or not hum then return end
                hum.Jump = true
                hrp.AssemblyLinearVelocity = Vector3.new(0, 100, 0)
                if tick() - t >= duration then stopInfjump() if onDone then onDone() end end
            end)
        end

        local function startInfjumpLoop()
            if infjumpLoopRunning then return end
            infjumpLoopRunning = true
            local function loop()
                if not infjumpLoopRunning then return end
                if not checkCorpseAttached() then infjumpLoopRunning = false return end
                startInfjump(30, function() task.wait(2) loop() end)
            end
            loop()
        end

        -- ========== CAMERA ==========
        local function unlockCamera()
            if camLockConnection then camLockConnection:Disconnect() camLockConnection = nil end
            workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
        end

        local function lockCameraTo(target)
            unlockCamera()
            workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
            camLockConnection = RunService.Heartbeat:Connect(function()
                if not target or not target.Parent then unlockCamera() return end
                local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
                if not hrp then unlockCamera() return end
                workspace.CurrentCamera.CFrame = CFrame.lookAt(hrp.Position + Vector3.new(0,3,0), target.Position)
            end)
        end

        -- ========== CORE ==========
        local function findTarget()
    for _, name in ipairs(PRIORITY) do
        for _, child in ipairs(workspace:GetChildren()) do
            if child.Name == name and isRealCorpse(child) then
                return child
            end
        end
    end
    return nil
end

        -- ========== AUTO VOID ==========
        local function startAutoVoid()
            if voidConn then voidConn:Disconnect() end
            voidConn = RunService.Heartbeat:Connect(function()
                if not autoVoidEnabled then return end
                local target = findTarget()
                if target then
                    autoVoidEnabled = false
                    notify("⛔ Auto Void", "Corpse đã spawn – dừng void", 2)
                    task.spawn(function()
                        if voidConn then voidConn:Disconnect() voidConn = nil end
                    end)
                    return
                end
                local char = localPlayer.Character
                if not char then return end

                -- Xóa ForceField nếu có
                local ff = char:FindFirstChildOfClass("ForceField")
                if ff then ff:Destroy() end

                -- Kill nhân vật trực tiếp
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum then
                    hum.Health = 0
                end
            end)
        end

        local function stopAutoVoid()
            autoVoidEnabled = false
            if voidConn then voidConn:Disconnect() voidConn = nil end
        end

        local function stopCircle()
            if circleConnection then circleConnection:Disconnect() circleConnection = nil end
            isTweening = false
        end

        local function startCircleAround(target)
            if isTweening or not target or not target.Parent then return end
            isTweening = true
            local t = tick()
            circleConnection = RunService.Heartbeat:Connect(function()
                if checkCorpseAttached() then stopCircle() return end
                if not target or not target.Parent then stopCircle() return end
                local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
                if not hrp then stopCircle() return end
                local angle = ((tick() - t) / CIRCLE_PERIOD) * (2 * math.pi)
                local tp = target.Position
                hrp.CFrame = CFrame.lookAt(
                    Vector3.new(tp.X + CIRCLE_RADIUS * math.cos(angle), tp.Y + 3, tp.Z + CIRCLE_RADIUS * math.sin(angle)),
                    Vector3.new(tp.X, tp.Y + 3, tp.Z)
                )
            end)
        end

        -- ========== PLATFORM ==========
local activePlatform = nil
local platformConn   = nil

local function destroyPlatform()
    if platformConn then platformConn:Disconnect() platformConn = nil end
    if activePlatform then activePlatform:Destroy() activePlatform = nil end
    pcall(function()
        local bp = workspace:FindFirstChild("Baseplate")
        if bp then bp.CanCollide = true end
    end)
end

local function createFollowPlatform()
    destroyPlatform()
    pcall(function()
        local bp = workspace:FindFirstChild("Baseplate")
        if bp then bp.CanCollide = false end
    end)
    task.wait(2)
    local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local plat = Instance.new("Part")
    plat.Name        = "NMA_Platform"
    plat.Size        = Vector3.new(14, 1, 14)
    plat.Anchored    = true
    plat.CanCollide  = true
    plat.Transparency = 0.6
    plat.BrickColor  = BrickColor.new("Bright blue")
    plat.CFrame      = CFrame.new(hrp.Position.X, hrp.Position.Y - 3, hrp.Position.Z)
    plat.Parent      = workspace
    activePlatform   = plat
    local lockedY = hrp.Position.Y - 3
    platformConn = RunService.Heartbeat:Connect(function()
        local ch  = localPlayer.Character
        local rhp = ch and ch:FindFirstChild("HumanoidRootPart")
        if not rhp or not foundCorpse then
            destroyPlatform()
            return
        end
        plat.CFrame = CFrame.new(rhp.Position.X, lockedY, rhp.Position.Z)
    end)
end

-- ========== HOLD E ==========
local PPS = game:GetService("ProximityPromptService")
local holdConn2 = nil

local function triggerPrompt()
    for _, name in ipairs(PRIORITY) do
        for _, child in ipairs(workspace:GetChildren()) do
            if child.Name == name and isRealCorpse(child) then
                local prompt = child:FindFirstChild("PickupPrompt")
                if prompt and prompt:IsA("ProximityPrompt") then
                    pcall(function() fireproximityprompt(prompt) end)
                    pcall(function() PPS:TriggerPrompt(prompt) end)
                end
            end
        end
    end
end

local function stopHoldE()
    if holdConn2 then holdConn2:Disconnect() holdConn2 = nil end
end

local function startHoldE()
    if holdConn2 then holdConn2:Disconnect() end
    task.spawn(function()
        task.wait(1)
        triggerPrompt()
        local lastTrigger = 0
        holdConn2 = RunService.Heartbeat:Connect(function()
            if tick() - lastTrigger >= 0.5 then
                lastTrigger = tick()
                triggerPrompt()
            end
        end)
    end)
end

-- ========== DESTROY FAKE PROMPTS + EXTEND RANGE ==========
local function fixPrompts(target)
    if not target or not target.Parent then return end
    local prompt = target:FindFirstChild("PickupPrompt")
    if prompt and prompt:IsA("ProximityPrompt") then
        prompt.MaxActivationDistance = 9999
        prompt.RequiresLineOfSight   = false
    end
  end
-- ========== STOP ALL EFFECTS ==========
local function stopAllEffects()
    stopCircle()
    stopInfjumpLoop()
    unlockCamera()
    disableNoclip()
    destroyPlatform()
    stopHoldE()
end

-- ========== MODE 1: NOCLIP + INFJUMP + TWEENCIRCLE ==========
local function runMode1(target)
    notify("🎲 Mode 1", "Noclip + InfJump + TweenCircle", 2)
    enableNoclip()
    startInfjumpLoop()
    startCircleAround(target)
end

-- ========== MODE 2: NOCLIP 2S + PLATFORM + TWEENCIRCLE ==========
local function runMode2(target)
    notify("🎲 Mode 2", "Noclip 2s + Platform + TweenCircle", 2)
    enableNoclip()
    startCircleAround(target)
    task.spawn(function()
        task.wait(2)
        disableNoclip()
        createFollowPlatform()
    end)
end

-- ========== RESET + TELEPORT + TWEEN (LUỒNG CHÍNH) ==========
local corpseTarget = nil  -- lưu target hiện tại để dùng sau khi spawn

local function resetAndTeleport(target)
    if not target or not target.Parent then return end
    corpseTarget = target

    -- Fix prompt ngay
    fixPrompts(target)

    -- Reset về gần corpse ngay lập tức
    local char = localPlayer.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    -- Teleport thẳng cạnh corpse thật ngay lập tức
local offset = Vector3.new(2, 2, 0)
hrp.CFrame = CFrame.new(target.Position + offset)

    -- Lock camera + bắt đầu xoay tròn ngay
    lockCameraTo(target)
    startCircleAround(target)

    -- Hold E ngay lập tức (4 giây cứng)
    startHoldE()
    notify("🖱️ Đang giữ E...", "3 giây", 2)

    -- Sau (4 - offset) giây thì áp sát lần cuối
    local preHoldTime = math.max(4 - teleportPreHoldOffset, 0.5)
    task.wait(preHoldTime)

    hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
    if hrp and target and target.Parent then
        hrp.CFrame = CFrame.new(target.Position + Vector3.new(1, 2, 0))
    end

    -- Thả E sau 4 giây tổng
    task.wait(teleportPreHoldOffset + 0.5)
    stopHoldE()

    -- Chờ tối đa 3s để corpse attach
    local waited = 0
    while not foundCorpse and waited < 3 do
        task.wait(0.1)
        waited += 0.1
    end

    if foundCorpse then
        -- Unlock camera ngay khi corpse dính người
        unlockCamera()
        stopCircle()

        -- Random mode
        local mode = math.random(1, 2)
        if mode == 1 then
            runMode1(target)
        else
            runMode2(target)
        end
    else
        -- Không nhặt được → dừng hết
        stopAllEffects()
    end

    isTeleporting = false
end

-- ========== DO TELEPORT ==========
local function doTeleport()
    local ok, err = pcall(function()
        if checkCorpseAttached() then
            isTeleporting = false
            return
        end

        local target = findTarget()
        if not target then isTeleporting = false return end

        local char = localPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then
            local newChar = localPlayer.CharacterAdded:Wait()
            hrp = newChar:WaitForChild("HumanoidRootPart", 10)
            if not hrp then isTeleporting = false return end
            task.wait(0.5)
            isFirstSpawn = true
        end
        if isFirstSpawn then isFirstSpawn = false end

        resetAndTeleport(target)
    end)

    if not ok then warn("doTeleport: "..tostring(err)) end
    isTeleporting = false
end

        -- ========== CHARACTER ADDED ==========
local function onCharacterAdded(character)
    characterSpawned = true
    stopAllEffects()
    wasHoldingCorpse = false
    foundCorpse      = false

    local hrp = character:WaitForChild("HumanoidRootPart", 10)
    if not hrp then return end

    local hum = character:WaitForChild("Humanoid", 5)
    if hum then
        hum.Died:Connect(function()
            if isIntentionalKill then isIntentionalKill = false return end
            if foundCorpse and autoRejoinEnabled then
                task.wait(1)
                pcall(function() TeleportService:Teleport(game.PlaceId) end)
            end
        end)
    end

    task.wait(2)

    local target = findTarget()
    if target then
        -- Có saint trong zone → dừng hunt, teleport ngay không cần reset
        corpseTarget = target
        notify("⚡ Saint trong zone!", target.Name, 3)
        if autoHuntEnabled then
            autoHuntEnabled = false
            notify("🛑 Hunt Hop dừng", "Đã tìm thấy server có Saint!", 3)
        end
        if not isTeleporting then
            isTeleporting = true
            task.spawn(function() resetAndTeleport(target) end)
        end
    elseif checkCorpseAttached() then
        startInfjumpLoop()
    elseif autoHuntEnabled then
        -- Không có saint → hop tiếp
        notify("🔄 Hunt Hop", "Không có Saint, hop tiếp...", 2)
        task.spawn(function()
            task.wait(huntHopDelay)
            if autoHuntEnabled and not foundCorpse then
                hopToServer("Auto Hunt: tìm server có Saint")
            end
        end)
    end
end

        -- ========== RAYFIELD ==========
        -- dòng cũ
        Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

        -- thêm RMod ngay bên dưới
        local RMod = (function()
    -- Chờ Rayfield GUI tồn tại (tối đa 30s)
    local rayfieldGui = nil
    for i = 1, 60 do
        rayfieldGui = gethui():FindFirstChild("Rayfield")
        if rayfieldGui then break end
        task.wait(0.5)
    end
    if not rayfieldGui then
        warn("RMod: Rayfield GUI không tìm thấy sau 30s")
        return {}
    end

    local Rayfield = rayfieldGui:WaitForChild("Main", 10)
    if not Rayfield then
        warn("RMod: Rayfield.Main không tìm thấy")
        return {}
    end

    local TabList = Rayfield:WaitForChild("TabList", 10)
    local Elements = Rayfield:WaitForChild("Elements", 10)

    if not TabList or not Elements then
        warn("RMod: TabList hoặc Elements không tìm thấy")
        return {}
    end

local TemplateElements = Elements:WaitForChild("Template")

local RMod = {}
local insert = table.insert
local Instance_new = Instance.new

function RMod:Defaultify(Default, Table)
    for i, v in next, Default do
        if type(v) == "table" and type(Table[i]) == "table" then
            self:Defaultify(v, Table[i])
        else
            Table[i] = Table[i] == nil and v or Table[i]
        end
    end
    return Table
end

function RMod:NoRegex(Str)
    for _, Char in next, ("$%^&*()[]-+?."):split("") do
        Str = Str:gsub("%" .. Char, "%%" .. (Char == "%" and "%" or "") .. Char)
    end
    return Str
end

function RMod:GetTabsByName(Name, SearchOptions) --! Returns a table like: {Instance = Tab, Rename = function, Delete = function, Hide = function, Show = function}
    --[[
    * SearchOptions (table):
    ^ case_insensitive: If true, It will ignore capital letters, everything will be searched for in lowercase
    ^ latin_only: If true, It will ONLY look for letters and numbers, for example, Hello World, Will be converted into HelloWorld, HelloīWorld will be converted into HelloWorld
    ^ visible_only: If true, Will not include hidden tabs (tabs hidden with Tab:Hide()),
    ^ search_regex: If true, will search for tab names WITH REGEX, For example:
    ^ RMod:GetTabsByName("Hello%s*World", {search_regex=true}) will get the tabs: HelloWorld, Hello World, Hello  World, Hello   World and so on, if false then it will search for raw names.
    ^ find_only: If false or nil, Will require the tab's name to be EXACTLY the same as Name, Otherwise only a chunk of it.
    ]]
    SearchOptions = SearchOptions or {}

    local Tabs = {}
    local ModdedTabs = {}

    Name = SearchOptions.case_insensitive and Name:lower() or Name

    for _, Tab in next, TabList:GetChildren() do
        if Tab:IsA("Frame") and Tab.Name ~= "Rayfield Settings" and Tab.Name ~= "Template" then
            if SearchOptions.visible_only and not Tab.Visible then continue end

            local TabName = Tab.Name
            local Pattern = SearchOptions.search_regex and Name or RMod:NoRegex(Name)

            TabName = SearchOptions.latin_only and TabName:gsub("[^0-9A-Za-z]", "") or TabName
            TabName = SearchOptions.case_insensitive and TabName:lower() or TabName

            local Match = TabName:match(Pattern)
            if Match then
                if (Match == TabName and not SearchOptions.find_only) or (TabName:find(Match) and SearchOptions.find_only) then
                    insert(Tabs, Tab)
                end
            end
        end
    end

    for _, Tab in next, Tabs do
        insert(ModdedTabs, {
            Instance = Tab,
            Content = Elements:FindFirstChild(Tab.Name),
            Rename = function(_, NewName)
                Elements:FindFirstChild(Tab.Name).Name = NewName
                Tab.Name = NewName
                local Title = Tab:FindFirstChild("Title")
                if Title then Title.Text = NewName end
            end,
            Delete = function() Tab:Destroy() end,
            Hide = function() Tab.Visible = false end,
            Show = function() Tab.Visible = true end,
            IsVisible = function() return Tab.Visible end
        })
    end

    return ModdedTabs
end

function RMod:GetButtons(SearchOptions) --! Returns a list of the buttons the script found, as well as what tab they're in.
    --[[
    * SearchOptions (table):
    ^ title: The title of the button (REQUIRED)
    ]]

    SearchOptions = SearchOptions or {}
    assert(SearchOptions.title, "A title must be given to RMod:GetButton!")

    local Found = {}

    for _, Tab in next, Elements:GetChildren() do
        if Tab == TemplateElements then continue end
        for _, Element in next, Tab:GetChildren() do
            if Element.Title.Text == SearchOptions.title then
                insert(Found, Element)
            end
        end
    end

    return Found
end

function RMod:GetColors()
    local CLR = Rayfield.BackgroundColor3
    local R, G, B = CLR.R * 255, CLR.G * 255, CLR.B * 255

    return {
        Stroke = Color3.fromRGB(R + 40, G + 30, B + 25),
        Element = Color3.fromRGB(R + 15, G + 15, B + 15)
    }
end

function RMod:CreateParabutton(Desc, ParentTab, Icons)
    --[[
    * ParentTab: Instance | nil, This is to what tab this parabutton is parented to, For example: RMod:CreateParabutton("This is a paragraph with icons!", RMod:GetTabsByName("Tab Example")[1].Content)
    ]]
    Icons = Icons or {}

    local Colors = RMod:GetColors()

    local Element = Instance_new("Frame")
    Element.Size = UDim2.new(1, -10, 0, 35)
    Element.AutomaticSize = Enum.AutomaticSize.Y
    Element.BackgroundColor3 = Colors.Element
    Element.ZIndex = 3

    local Stroke = Instance_new("UIStroke", Element)
    Stroke.Color = Colors.Stroke
    Stroke.Enabled = true

    local Content = Instance_new("TextLabel", Element)
    Content.Name = "Title"
    Content.Size = UDim2.new(1, -30, 0, 0)
    Content.Font = Enum.Font.GothamMedium
    Content.BackgroundTransparency = 1
    Content.TextXAlignment = Enum.TextXAlignment.Left
    Content.TextYAlignment = Enum.TextYAlignment.Top
    Content.Text = Desc or "No content provided."
    Content.TextColor3 = Color3.fromRGB(240, 240, 240)
    Content.AutomaticSize = Enum.AutomaticSize.Y
    Content.TextSize = 14
    Content.RichText = true
    Content.TextWrapped = true
    Content.ZIndex = 3

    local Padding = Instance_new("UIPadding", Element)
    Padding.PaddingLeft = UDim.new(0, 12)
    Padding.PaddingTop = UDim.new(0, 6)

    local Corner = Instance_new("UICorner", Element)
    Corner.CornerRadius = UDim.new(0, 9)

    local IconsFrame = Instance_new("ScrollingFrame", Element)
    IconsFrame.Size = UDim2.new(0, 20, 1, 4)
    IconsFrame.Position = UDim2.new(1, -6, 0, -4)
    IconsFrame.AnchorPoint = Vector2.new(1, 0)
    IconsFrame.BackgroundTransparency = 1
    IconsFrame.ScrollBarThickness = 0
    IconsFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
    IconsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    IconsFrame.Name = "Icons"
    IconsFrame.ZIndex = 4

    local Layout = Instance_new("UIListLayout", IconsFrame)
    Layout.FillDirection = Enum.FillDirection.Vertical
    Layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    Layout.Padding = UDim.new(0, 3)

    for _, Icon in next, Icons do
        -- Icon: {Icon = icon, OnClick => function() end}
        local Icon1 = Instance_new("ImageButton", IconsFrame)
        Icon1.Name = "Icon"
        Icon1.BackgroundTransparency = 1
        Icon1.Image = Icon.Icon
        Icon1.Size = UDim2.fromOffset(20, 20)
        Icon1.MouseButton1Click:Connect(
            function()
                (Icon.OnClick or function()
                    print("No function attached to icon, printing this.")
                end)(Element)
            end
        )
        Icon1.ZIndex = 3

        local Corner1 = Instance_new("UICorner", Icon1)
        Corner1.Parent = Icon.Corner and Icon1 or nil
        Corner1.CornerRadius = UDim.new(0, 4)

        local Stroke1 = Instance_new("UIStroke")
        Stroke1.Parent = Icon.Border and Icon1 or nil
        Stroke1.Color = Color3.fromRGB(56, 56, 56)
        Stroke1.Thickness = 1
    end

    Element.Name = "ParaButton"
    Element.Parent = ParentTab and Elements:FindFirstChild(ParentTab)
    return Element
end

function RMod:CreateContent(TabName, Content)
    local a = {
	    ["Title"] = Instance_new("TextLabel"),
	    ["UIStroke"] = Instance_new("UIStroke"),
	    ["UICorner"] = Instance_new("UICorner"),
	    ["UIPadding"] = Instance_new("UIPadding")
    }

    a["Title"]["Position"] = UDim2.new(0, 15, 0, 0)
    a["Title"]["Size"] = UDim2.new(1, -10, 0, 40)
    a["Title"]["AutomaticSize"] = Enum.AutomaticSize.Y
    a["Title"]["BackgroundColor3"] = Color3.fromRGB(60, 45, 35)
    a["Title"]["BorderSizePixel"] = 0
    a["Title"]["FontFace"] = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
    a["Title"]["RichText"] = true
    a["Title"]["Text"] = Content or "Title"
    a["Title"]["TextColor3"] = Color3.fromRGB(255, 245, 230)
    a["Title"]["TextSize"] = 14
    a["Title"]["TextWrapped"] = true
    a["Title"]["TextXAlignment"] = Enum.TextXAlignment.Left
    a["Title"]["TextYAlignment"] = Enum.TextYAlignment.Top
    a["Title"]["Name"] = "Title"
    a["Title"]["Parent"] = Elements:FindFirstChild(TabName)

    a["UIStroke"]["ApplyStrokeMode"] = Enum.ApplyStrokeMode.Border
    a["UIStroke"]["Color"] = RMod:GetColors().Stroke
    a["UIStroke"]["Name"] = "UIStroke"
    a["UIStroke"]["Parent"] = a["Title"]

    a["UICorner"]["CornerRadius"] = UDim.new(0, 9)
    a["UICorner"]["Name"] = "UICorner"
    a["UICorner"]["Parent"] = a["Title"]

    a["UIPadding"]["Name"] = "UIPadding"
    a["UIPadding"]["Parent"] = a["Title"]
    a["UIPadding"]["PaddingLeft"] = UDim.new(0, 15)
    a["UIPadding"]["PaddingRight"] = UDim.new(0, 15)
    a["UIPadding"]["PaddingTop"] = UDim.new(0, 2)

    return a["Title"]
end

function RMod:CreateFrame(TabName, Title)
    local a = {
	    ["Frame"] = Instance_new("Frame"),
	    ["UICorner"] = Instance_new("UICorner"),
	    ["Title"] = Instance_new("TextLabel"),
	    ["UIStroke"] = Instance_new("UIStroke")
    }

    a["Frame"]["Size"] = UDim2.new(1, -10, 0, 200)
    a["Frame"]["AutomaticSize"] = Enum.AutomaticSize.Y
    a["Frame"]["BackgroundColor3"] = Color3.fromRGB(60, 45, 35)
    a["Frame"]["BorderColor3"] = Color3.fromRGB(27, 42, 53)
    a["Frame"]["BorderSizePixel"] = 0
    a["Frame"]["Name"] = "Frame"
    a["Frame"]["Parent"] = Elements:FindFirstChild(TabName)

    a["UICorner"]["CornerRadius"] = UDim.new(0, 9)
    a["UICorner"]["Name"] = "UICorner"
    a["UICorner"]["Parent"] = a["Frame"]

    a["Title"]["Position"] = UDim2.new(0, 15, 0, 15)
    a["Title"]["Size"] = UDim2.new(1, -30, 0, 15)
    a["Title"]["BackgroundColor3"] = Color3.fromRGB(255, 255, 255)
    a["Title"]["BackgroundTransparency"] = 1
    a["Title"]["BorderColor3"] = Color3.fromRGB(27, 42, 53)
    a["Title"]["BorderSizePixel"] = 0
    a["Title"]["FontFace"] = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
    a["Title"]["RichText"] = true
    a["Title"]["Text"] = Title or ""
    a["Title"]["TextColor3"] = Color3.fromRGB(255, 245, 230)
    a["Title"]["TextSize"] = 14
    a["Title"]["TextWrapped"] = true
    a["Title"]["AutomaticSize"] = Enum.AutomaticSize.Y
    a["Title"]["TextXAlignment"] = Enum.TextXAlignment.Left
    a["Title"]["Name"] = "Title"
    a["Title"]["Parent"] = a["Frame"]

    a["UIStroke"]["Color"] = Color3.fromRGB(85, 60, 45)
    a["UIStroke"]["Name"] = "UIStroke"
    a["UIStroke"]["Parent"] = a["Frame"]

    return a["Frame"]
end

function RMod:CreateSpace(Tab)
    local Frame = Instance_new("Frame", Elements:FindFirstChild(Tab))
    Frame.Size = UDim2.fromOffset(0, 30)
    Frame.Name = "Space"

    return Frame
end

return RMod
        end)()

        -- sau đó dùng bình thường

        local Window = Rayfield:CreateWindow({
            Name = "NMA HUB", LoadingTitle = "NMA HUB", LoadingSubtitle = "by script",
            Theme = "Default", DisableRayfieldPrompts = true,
            ConfigurationSaving = { Enabled = true, FolderName = "NMAHUB", FileName = "Config" },
        })

        local MainTab   = Window:CreateTab("Main",   4483362458)
        local ServerTab = Window:CreateTab("Server", 4483362458)
        local StandTab  = Window:CreateTab("Stand",  4483362458)
        local StatusTab = Window:CreateTab("Status", 4483362458)

        -- ========== AUTO MURDER ==========
local function stopAutoMurder()
    autoMurderEnabled = false
    murderTarget = nil
    if murderConn then murderConn:Disconnect() murderConn = nil end
    unlockCamera()
end

local function startAutoMurder(targetPlayer)
    if murderConn then murderConn:Disconnect() murderConn = nil end
    murderTarget = targetPlayer
    murderConn = RunService.Heartbeat:Connect(function()
        if not autoMurderEnabled then return end
        if not murderTarget or not murderTarget.Character then return end
        local targetHRP = murderTarget.Character:FindFirstChild("HumanoidRootPart")
        local myChar = localPlayer.Character
        local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not targetHRP or not myHRP then return end
        myHRP.CFrame = CFrame.new(targetHRP.Position + Vector3.new(2, 0, 0))
        workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
        workspace.CurrentCamera.CFrame = CFrame.lookAt(
            myHRP.Position + Vector3.new(0, 2, 0),
            targetHRP.Position
        )
    end)
end

        -- ===== MAIN TAB =====
        MainTab:CreateToggle({ Name = "Auto Play", CurrentValue = true, Flag = "AutoPlay",
            Callback = function(v) autoPlayEnabled = v end })
        MainTab:CreateToggle({ Name = "Auto Teleport", CurrentValue = true, Flag = "AutoTP",
            Callback = function(v) autoEnabled = v if not v then stopCircle() stopInfjumpLoop() unlockCamera() end end })
        MainTab:CreateToggle({ Name = "Auto Pickup (Hold E)", CurrentValue = true, Flag = "AutoPickup",
            Callback = function(v) autoPickup = v end })
        MainTab:CreateToggle({ Name = "Auto Rejoin khi cầm Corpse mà chết", CurrentValue = true, Flag = "AutoRejoin",
            Callback = function(v) autoRejoinEnabled = v end })
        MainTab:CreateToggle({ Name = "Noclip (sau khi nhặt Corpse)", CurrentValue = false, Flag = "Noclip",
            Callback = function(v) noclipEnabled = v if not v then disableNoclip() end end })
        MainTab:CreateToggle({ Name = "Anti AFK", CurrentValue = false, Flag = "AntiAfk",
            Callback = function(v) antiAfkEnabled = v if v then startAntiAfk() else stopAntiAfk() end end })
        MainTab:CreateToggle({ Name = "🔍 Auto Hunt Hop (tự hop tìm server có Saint)", CurrentValue = false, Flag = "AutoHunt",
    Callback = function(v)
        autoHuntEnabled = v
        if v then
            notify("🔍 Auto Hunt", "Bắt đầu tìm server có Saint...", 3)
            -- Check server hiện tại trước
            local target = findTarget()
            if target then
                autoHuntEnabled = false
                notify("✅ Saint đã có sẵn!", target.Name, 3)
                if not isTeleporting then
                    isTeleporting = true
                    task.spawn(function() resetAndTeleport(target) end)
                end
            else
                hopToServer("Auto Hunt: tìm server có Saint")
            end
        else
            notify("🛑 Auto Hunt", "Đã dừng", 2)
        end
    end })

MainTab:CreateSlider({ Name = "Hunt Hop Delay (giây chờ sau mỗi hop)", Range = {1, 10}, Increment = 1,
    CurrentValue = 3, Flag = "HuntHopDelay",
    Callback = function(v)
        huntHopDelay = v
    end })
        MainTab:CreateToggle({ Name = "Auto Set FPS", CurrentValue = true, Flag = "AutoFPS",
            Callback = function(v)
                if v then
                    pcall(function() setfpscap(fpsLimit) end)
                else
                    pcall(function() setfpscap(30) end)
                end
            end })
          MainTab:CreateToggle({ Name = "Auto Void (reset cho đến khi có Corpse)", CurrentValue = false, Flag = "AutoVoid",
    Callback = function(v)
        autoVoidEnabled = v
        if v then
            startAutoVoid()
            notify("🕳️ Auto Void", "Đang void liên tục...", 2)
        else
            stopAutoVoid()
        end
    end })
          MainTab:CreateSlider({ 
    Name = "Teleport trước khi hết Hold E (giây)", 
    Range = {0.5, 3.0}, 
    Increment = 0.1,
    CurrentValue = 1.5, 
    Flag = "TeleportOffset",
    Callback = function(v)
        teleportPreHoldOffset = v
        notify("⏱️ Teleport offset", "Sẽ teleport trước "..v.."s", 2)
    end 
})
        MainTab:CreateToggle({ Name = "🔫 Auto Murder (follow + lock người cầm Corpse)", CurrentValue = false, Flag = "AutoMurder",
    Callback = function(v)
        autoMurderEnabled = v
        if not v then
            stopAutoMurder()
            notify("🛑 Auto Murder", "Đã dừng", 2)
        else
            notify("🔫 Auto Murder", "Đang chờ phát hiện người cầm Corpse...", 3)
        end
    end })
        MainTab:CreateToggle({ Name = "🔫 Auto Shoot (bắn người cầm Corpse)", CurrentValue = false, Flag = "AutoShoot",
    Callback = function(v)
        autoShootEnabled = v
        notify(v and "🔫 Auto Shoot ON" or "🛑 Auto Shoot OFF", "", 2)
    end })
        MainTab:CreateSlider({ Name = "FPS Limit", Range = {10, 60}, Increment = 5,
            CurrentValue = 10, Flag = "FPSLimit",
            Callback = function(v)
                fpsLimit = v
                pcall(function() setfpscap(v) end)
            end })
        MainTab:CreateButton({ Name = "Teleport Ngay", Callback = function()
            if not isTeleporting then isTeleporting = true coroutine.wrap(doTeleport)() end end })
        MainTab:CreateButton({ Name = "Dừng Infjump", Callback = function()
            stopInfjumpLoop() notify("Infjump OFF", "", 2) end })
        MainTab:CreateSection("🧪 Test Modes")

MainTab:CreateButton({ Name = "🧪 Test: NOCLIP2S + PLAT + TWEEN", Callback = function()
    local target = findTarget()
    if not target then notify("❌", "Không tìm thấy corpse thật!", 3) return end
    stopAllEffects()
    lockCameraTo(target)
    runMode2(target)
    notify("🧪 Mode 2", "Noclip2s + Platform + TweenCircle", 3)
end })

MainTab:CreateButton({ Name = "🧪 Test: NOCLIP + INFJUMP + TWEEN", Callback = function()
    local target = findTarget()
    if not target then notify("❌", "Không tìm thấy corpse thật!", 3) return end
    stopAllEffects()
    lockCameraTo(target)
    runMode1(target)
    notify("🧪 Mode 1", "Noclip + InfJump + TweenCircle", 3)
end })

MainTab:CreateButton({ Name = "🧪 Test: RESET + TELEPORT + TWEEN", Callback = function()
    local target = findTarget()
    if not target then notify("❌", "Không tìm thấy corpse thật!", 3) return end
    stopAllEffects()
    if not isTeleporting then
        isTeleporting = true
        task.spawn(function() resetAndTeleport(target) end)
    end
end })

        local corpseLabel = MainTab:CreateLabel("⏳ Chưa nhặt được Corpse")
        local foundLabel  = MainTab:CreateLabel("🎯 Target: Đang chờ...")
        local holderLabel = MainTab:CreateLabel("👤 Holder: Không có")

        -- ===== SERVER TAB =====
        ServerTab:CreateToggle({ Name = "Auto Server Hop", CurrentValue = false, Flag = "AutoHop",
            Callback = function(v) autoHopEnabled = v end })
        ServerTab:CreateSlider({ Name = "Min Players (mặc định: 10)", Range = {1, 25}, Increment = 1,
            CurrentValue = 10, Flag = "MinPlayers", Callback = function(v) HOP_MIN_PLAYERS = v end })
        ServerTab:CreateButton({ Name = "Hop Server Ngay", Callback = function()
            coroutine.wrap(function() hopToServer("Manual hop") end)() end })
        ServerTab:CreateSlider({ Name = "Min Players khi Block Hop", Range = {1, 25}, Increment = 1,
        CurrentValue = 10, Flag = "BlockHopMinPlayers",
        Callback = function(v) blockHopMinPlayers = v end })
        
        ServerTab:CreateToggle({ Name = "AutoBlock Hop", CurrentValue = false, Flag = "AutoBlockHop",
        Callback = function(v)
        autoBlockEnabled = v
        if v then
            pendingBlockHop = false  -- reset để chạy lại ngay
            checkAndBlockHop()      -- chạy ngay khi bật
        end
    end })
        ServerTab:CreateSection("AutoBlock Account (hop khi thấy tên trong list)")
        ServerTab:CreateInput({ Name = "AutoBlock Account (vd: AAA;BBB;CCC)",
        PlaceholderText = "username cách nhau bằng ;", RemoveTextAfterFocusLost = false,
        Callback = function(text)
    print("Input nhận được: '"..tostring(text).."'")
    TARGET_NAMES = {}
    for name in text:gmatch("[^;]+") do
        local trimmed = name:gsub("^%s+", ""):gsub("%s+$", "")
        if trimmed ~= "" then table.insert(TARGET_NAMES, trimmed) end
    end
    saveBlockList()
    notify("✅ Saved "..#TARGET_NAMES.." accounts", "", 2)

    -- Tự tắt rồi bật lại AutoBlock Hop
    autoBlockEnabled = false
    pendingBlockHop = false
    task.wait(0.1)
    autoBlockEnabled = true

    -- Check ngay sau khi nhập
    local foundInServer = nil
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer then
            for _, name in ipairs(TARGET_NAMES) do
                if player.Name:lower() == name:lower() then
                    foundInServer = player.Name
                    break
                end
            end
        end
        if foundInServer then break end
    end

    if foundInServer then
        notify("⚠️ PHÁT HIỆN!", foundInServer.." đang trong server này! Đang hop...", 5)
        pendingBlockHop = false
        task.spawn(function()
            local BASE_URL = "https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Desc&limit=100"
            while true do
                local ok, result = pcall(function()
                    local raw = game:HttpGet(BASE_URL)
                    local data = HttpService:JSONDecode(raw)
                    local validServers = {}
                    for _, s in ipairs(data.data) do
                        if s.playing >= blockHopMinPlayers and s.playing < s.maxPlayers and s.id ~= game.JobId then
                            table.insert(validServers, s)
                        end
                    end
                    if #validServers == 0 then return false end
                    local server = validServers[math.random(1, #validServers)]
                    notify("✅ Server found!", "Players: "..server.playing.."/"..server.maxPlayers, 3)
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, server.id)
                    return true
                end)
                if ok and result then break end
                task.wait(0.1)
            end
        end)
    else
        notify("✅ Không có ai", "Không tìm thấy trong server hiện tại", 3)
    end
end })   -- ← thêm }) vào đây
        ServerTab:CreateButton({ Name = "Xem AutoBlock List", Callback = function()
        notify("📋 AutoBlock", #TARGET_NAMES > 0 and table.concat(TARGET_NAMES, ", ") or "Trống", 5) end })

        -- ===== STAND TAB =====
        local standDisplayLabel = StandTab:CreateLabel("🎴 Stand: Đang kiểm tra...")
        task.spawn(function()
            while true do
                local s = getCurrentStand() local sk = getCurrentSkin()
                local txt = "🎴 Stand: "..(s or "Chưa có")
                if sk then txt = txt.." | Skin: "..sk end
                standDisplayLabel:Set(txt)
                task.wait(1)
            end
        end)

        local selStandLabel = StandTab:CreateLabel("✅ Stand đã chọn: "..#SELECTED_STANDS)
        local selSkinLabel  = StandTab:CreateLabel("✅ Skin đã chọn: "..#SELECTED_SKINS)
        local loadingLabel  = StandTab:CreateLabel("⏳ Đang load danh sách Stand...")

        StandTab:CreateButton({ Name = "Test Check Stand", Callback = function()
            checkingStand = false checkStandAfterCorpse() end })
        StandTab:CreateButton({ Name = "Manual Wipe", Callback = function()
            wipeSlot() notify("Wipe!", "Đã gửi ManualWipeEvent", 2) end })
        StandTab:CreateButton({ Name = "🗑️ Reset tất cả Stand/Skin", Callback = function()
            SELECTED_STANDS = {} SELECTED_SKINS = {} saveStandConfig()
            selStandLabel:Set("✅ Stand đã chọn: 0")
            selSkinLabel:Set("✅ Skin đã chọn: 0")
            notify("🗑️ Đã xóa tất cả", "", 2)
        end })

        -- Load stands sau khi Rayfield đã sẵn sàng, rồi tạo toggles
        task.spawn(function()
            loadAllStands()
            loadStandConfig()
            loadBlockList()
            saveBlockList()  -- tạo file ngay nếu chưa có

            -- Tự động check server ngay khi load xong danh sách
            if #TARGET_NAMES > 0 then
                notify("📋 Đã load "..#TARGET_NAMES.." blocked accounts", "Đang kiểm tra server...", 3)
                local foundInServer = nil
                for _, player in ipairs(Players:GetPlayers()) do
                    if player ~= localPlayer then
                        for _, name in ipairs(TARGET_NAMES) do
                            if player.Name:lower() == name:lower() then
                                foundInServer = player.Name
                                break
                            end
                        end
                    end
                    if foundInServer then break end
                end
                if foundInServer then
                    notify("⚠️ PHÁT HIỆN!", foundInServer.." đang trong server này! Đang hop...", 5)
                    pendingBlockHop = false
                    task.spawn(function()
                        local BASE_URL = "https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Desc&limit=100"
                        while true do
                            local ok, result = pcall(function()
                                local raw = game:HttpGet(BASE_URL)
                                local data = HttpService:JSONDecode(raw)
                                local validServers = {}
                                for _, s in ipairs(data.data) do
                                    if s.playing >= blockHopMinPlayers and s.playing < s.maxPlayers and s.id ~= game.JobId then
                                        table.insert(validServers, s)
                                    end
                                end
                                if #validServers == 0 then return false end
                                local server = validServers[math.random(1, #validServers)]
                                notify("✅ Server found!", "Players: "..server.playing.."/"..server.maxPlayers, 3)
                                TeleportService:TeleportToPlaceInstance(game.PlaceId, server.id)
                                return true
                            end)
                            if ok and result then break end
                            task.wait(0.1)
                        end
                    end)
                else
                    notify("✅ Server sạch", "Không có blocked account", 3)
                end
            end

            loadingLabel:Set("✅ Đã load "..#ALL_STANDS.." stand, "..#ALL_STAND_SKINS.." stand có skin")
            selStandLabel:Set("✅ Stand đã chọn: "..#SELECTED_STANDS)
            selSkinLabel:Set("✅ Skin đã chọn: "..#SELECTED_SKINS)

            StandTab:CreateSection("Chọn Stand cần giữ")
            for _, standName in ipairs(ALL_STANDS) do
                StandTab:CreateToggle({
                    Name = standName,
                    CurrentValue = isStandSelected(standName),
                    Flag = "Stand_"..standName,
                    Callback = function(value)
                        if value then
                            if not isStandSelected(standName) then
                                table.insert(SELECTED_STANDS, standName)
                            end
                        else
                            for i, s in ipairs(SELECTED_STANDS) do
                                if s == standName then table.remove(SELECTED_STANDS, i) break end
                            end
                        end
                        selStandLabel:Set("✅ Stand đã chọn: "..#SELECTED_STANDS)
                        saveStandConfig()
                    end,
                })
            end

            StandTab:CreateSection("Chọn Skin cần giữ")
            for _, sd in ipairs(ALL_STAND_SKINS) do
                StandTab:CreateSection(sd.standName.." Skins")
                for _, skinName in ipairs(sd.skins) do
                    StandTab:CreateToggle({
                        Name = skinName,
                        CurrentValue = isSkinSelected(sd.standName, skinName),
                        Flag = "Skin_"..sd.standName.."_"..skinName,
                        Callback = function(value)
                            if value then
                                if not isSkinSelected(sd.standName, skinName) then
                                    table.insert(SELECTED_SKINS, { stand = sd.standName, skin = skinName })
                                end
                            else
                                for i, d in ipairs(SELECTED_SKINS) do
                                    if d.stand == sd.standName and d.skin == skinName then
                                        table.remove(SELECTED_SKINS, i) break
                                    end
                                end
                            end
                            selSkinLabel:Set("✅ Skin đã chọn: "..#SELECTED_SKINS)
                            saveStandConfig()
                        end,
                    })
                end
            end
        end)

        -- ===== STATUS TAB =====
        local labelData = {}
        for _, name in ipairs(PRIORITY) do
            labelData[name] = StatusTab:CreateLabel("🔍 "..name..": Chưa tìm thấy")
        end

        -- ========== ENTITIES ==========
        local function checkEntities()
            local entities = workspace:FindFirstChild("Entities")
            if not entities then return end
            for _, entity in ipairs(entities:GetChildren()) do
                for _, name in ipairs(PRIORITY) do
                    local part = entity:FindFirstChild(name, true)
                    if part then
                        holderLabel:Set("👤 Holder: "..entity.Name.." có "..name)
                        sendCorpseWebhook(entity.Name, name)
                        -- AUTO MURDER
                        if autoMurderEnabled then
                            local targetPlayer = Players:FindFirstChild(entity.Name)
                            if targetPlayer and targetPlayer ~= localPlayer then
                                if murderTarget ~= targetPlayer then
                                    notify("🎯 Murder Target", entity.Name.." đang cầm "..name, 3)
                                    startAutoMurder(targetPlayer)
                                end
                            end
                        end
                    end
                end
            end
            -- Nếu không ai cầm nữa thì reset
            if autoMurderEnabled and murderTarget then
                local stillHolding = false
                for _, entity in ipairs(entities:GetChildren()) do
                    for _, name in ipairs(PRIORITY) do
                        if entity:FindFirstChild(name, true) and entity.Name == murderTarget.Name then
                            stillHolding = true
                        end
                    end
                end
                if not stillHolding then
                    murderTarget = nil
                    if murderConn then murderConn:Disconnect() murderConn = nil end
                    unlockCamera()
                    notify("⚠️ Murder Target", "Mục tiêu không còn cầm Corpse", 2)
                end
            end
        end

        -- ========== HEARTBEAT ==========
        local hopTimer = tick()
        local promptTimer = tick()

        RunService.Heartbeat:Connect(function()
          -- Unlock camera ngay nếu corpse đã dính vào người nào đó (mình hoặc người khác)
if camLockConnection then
    local corpseGone = true
    for _, name in ipairs(PRIORITY) do
        for _, child in ipairs(workspace:GetChildren()) do
            if child.Name == name and isRealCorpse(child) then
                corpseGone = false break
            end
        end
        -- check character người chơi khác
        if corpseGone then
            for _, player in ipairs(Players:GetPlayers()) do
                local char = player.Character
                if char and char:FindFirstChild(name) then
                    corpseGone = true  -- ai đó đã nhặt
                    break
                end
            end
        end
    end
    if foundCorpse or corpseGone then
        unlockCamera()
    end
end
            -- Status tab (chỉ update khi thay đổi)
            for _, name in ipairs(PRIORITY) do
                local found, isReal = false, false
                for _, child in ipairs(workspace:GetChildren()) do
                    if child.Name == name then
                        found = true
                        if isRealCorpse(child) then isReal = true end
                        break
                    end
                end
                local newText
                if isReal    then newText = "✅ "..name..": THẬT"
                elseif found then newText = "⚠️ "..name..": Giả"
                else              newText = "❌ "..name..": Không có" end

                if labelData[name.."_last"] ~= newText then
                    labelData[name.."_last"] = newText
                    pcall(function() labelData[name]:Set(newText) end)
                end
            end

            -- Corpse check
            local attached, corpse = checkCorpseAttached()

            if attached and not foundCorpse then
                -- Vừa nhặt được corpse
                foundCorpse      = true
                hadCorpse        = true
                wasHoldingCorpse = true
                stopCircle() unlockCamera()
                corpseLabel:Set("✅ FOUND: "..corpse)
                notify("✅ FOUND CORPSE!", corpse, 5)
                sendCorpseWebhook(localPlayer.Name, corpse)
                local char = localPlayer.Character
                local hrp  = char and char:FindFirstChild("HumanoidRootPart")
                local hum  = char and char:FindFirstChild("Humanoid")
                if hrp and hum then hum.Jump = true hrp.AssemblyLinearVelocity = Vector3.new(0,100,0) end
if noclipEnabled then enableNoclip() end
startInfjumpLoop()

-- ========== AUTO SHOOT ==========
if autoShootEnabled then
    task.spawn(function()
        task.wait(1)
        local char = localPlayer.Character
        if not char then return end
        if not GunAction then
            notify("❌ Auto Shoot", "GunAction chưa sẵn sàng", 2)
            return
        end
        
        local targetPlayer = nil
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= localPlayer and player.Character then
                for _, name in ipairs(PRIORITY) do
                    if player.Character:FindFirstChild(name) then
                        targetPlayer = player
                        break
                    end
                end
            end
            if targetPlayer then break end
        end
        if not targetPlayer then
            notify("❌ Auto Shoot", "Không tìm thấy người cầm Corpse", 2)
            return
        end
        local gun = localPlayer.Backpack:FindFirstChild("Taurus .357")
                 or localPlayer.Character:FindFirstChild("Taurus .357")
        if not gun then
            notify("❌ Auto Shoot", "Không tìm thấy súng!", 2)
            return
        end
        if gun.Parent == localPlayer.Backpack then
            localPlayer.Character.Humanoid:EquipTool(gun)
            task.wait(0.5)
        end
        notify("🔫 Auto Shoot", "Bắn: "..targetPlayer.Name, 3)
        for round = 1, 3 do
            if not foundCorpse then break end
            for i = 1, 6 do
                if not foundCorpse then break end
                local r = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
                local targetHrp = targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
                if not r or not targetHrp then break end
                local targetPos = targetHrp.Position
                r.CFrame = CFrame.lookAt(r.Position, Vector3.new(targetPos.X, r.Position.Y, targetPos.Z))
                local aimPos = r.Position + (r.CFrame.LookVector * 50)
                if GunAction then GunAction:FireServer("Fire", aimPos, false) end
                print("🔫 ["..round.."] Bắn "..i.."/6 → "..targetPlayer.Name)
                task.wait(0.35)
            end
            if not foundCorpse then break end
            task.wait(0.5)
            if GunAction then GunAction:FireServer("Reload") end
            task.wait(2)
        end
        notify("✅ Auto Shoot xong", targetPlayer.Name, 3)
    end)
end
-- ========== END AUTO SHOOT ==========

elseif not attached and foundCorpse then

    foundCorpse = false
    stopInfjumpLoop() disableNoclip() destroyPlatform()
    corpseLabel:Set("🔍 Corpse biến mất – đang check stand...")

    if wasHoldingCorpse and not checkingStand then
        wasHoldingCorpse = false
        task.spawn(checkStandAfterCorpse)
    end

            elseif not attached and not foundCorpse then
                corpseLabel:Set("⏳ Chưa nhặt được Corpse")
            end

            checkEntities()

            -- Block hop check mỗi 3s thôi, không phải mỗi frame
            if tick() - hopTimer >= 3 then
                checkAndBlockHop()
            end

            if tick() - promptTimer >= 1 then
                promptTimer = tick()
                for _, name in ipairs(PRIORITY) do
                    for _, child in ipairs(workspace:GetChildren()) do
                        if child.Name == name then
                            local prompt = child:FindFirstChild("PickupPrompt")
                            if prompt then
                                if isRealCorpse(child) then
    if prompt.MaxActivationDistance ~= 9999 then
        prompt.MaxActivationDistance = 9999
    end
end
                            end
                        end
                    end
                end
            end

            -- Server hop mỗi 5s
            if autoHopEnabled and tick() - hopTimer >= 1 and not foundCorpse and not isCorpseHeldByOthers() then
    hopTimer = tick()
    if isHopping and tick() - hopResetTimer > 15 then
        isHopping = false
    end
    if not isHopping then
        local n = #Players:GetPlayers()
        if n < HOP_MIN_PLAYERS then
            coroutine.wrap(function() hopToServer("Server ít người ("..n.."/"..HOP_MIN_PLAYERS..")") end)()
        end
    end
end

            -- Auto Hunt: nếu bật mà server hiện tại có saint → dừng hunt ngay
            if autoHuntEnabled and not foundCorpse and not isTeleporting then
                local target = findTarget()
                if target then
                    autoHuntEnabled = false
                    notify("✅ Saint tìm thấy!", target.Name, 3)
                    foundLabel:Set("🎯 Hunt found: "..target.Name)
                    isTeleporting = true
                    coroutine.wrap(doTeleport)()
                else
                    -- Retry nếu hop thất bại (server full, teleport lỗi, v.v.)
                    if not isHopping then
                        if not _huntRetryTimer then _huntRetryTimer = tick() end
                        if tick() - _huntRetryTimer >= huntHopDelay then
                            _huntRetryTimer = nil
                            notify("🔄 Hunt Retry", "Không có Saint, thử server khác...", 2)
                            coroutine.wrap(function() hopToServer("Auto Hunt retry") end)()
                        end
                    else
                        _huntRetryTimer = nil  -- reset timer khi đang hop
                    end
                end
            else
                _huntRetryTimer = nil  -- reset khi tắt hunt
            end

            -- Auto teleport
            if autoEnabled and not isTeleporting and not foundCorpse and characterSpawned and not isTweening and not infjumpLoopRunning then
                local target = findTarget()
                if target then
                    foundLabel:Set("🎯 Target: "..target.Name)
                    isTeleporting = true
                    coroutine.wrap(doTeleport)()
                else
                    foundLabel:Set("🎯 Target: Đang chờ Saint THẬT...")
                end
            end
        end)

Rayfield:LoadConfiguration()
-- KHÔNG reset về false nữa, để LoadConfiguration giữ giá trị đã lưu

-- Chạy hop check ngay sau khi load (không cần đợi 5s)
task.spawn(function()
    task.wait(1) -- đợi 1s cho mọi thứ ổn định
    if autoHopEnabled and not isHopping and not foundCorpse then
        local hop, reason = shouldHop()
        if hop then
            coroutine.wrap(function() hopToServer(reason) end)()
        end
    end
    if autoBlockEnabled then
        pendingBlockHop = false
        checkAndBlockHop()
    end
end)

        -- Hide UI ngay sau khi load xong
        task.wait(0.5)
        pcall(function()
            local rf = gethui():FindFirstChild("Rayfield")
            if rf then rf.Enabled = false end
        end)

        -- Shift phải → hiện/ẩn UI  ← THÊM VÀO ĐÂY
        UIS.InputBegan:Connect(function(input, gameProcessed)
            if input.KeyCode == Enum.KeyCode.RightShift then
                pcall(function()
                    local rf = gethui():FindFirstChild("Rayfield")
                    if rf then rf.Enabled = not rf.Enabled end
                end)
            end
        end)

        -- Xóa Terrain nếu có
        pcall(function()
            if workspace.Terrain then workspace.Terrain:Clear() end
        end)

        -- Xóa hiệu ứng Lighting nếu có
        pcall(function()
            for _, child in ipairs(game:GetService("Lighting"):GetChildren()) do
                if child:IsA("Sky") or child:IsA("Atmosphere") or child:IsA("PostEffect") then
                    child:Destroy()
                end
            end
        end)

        -- Xóa Cloud, Tree, ObjectCache nếu có
        pcall(function()
            for _, v in ipairs(workspace:GetDescendants()) do
                local name = v.Name:lower()
                if name:find("tree") or name:find("objectcache") or name:find("cloud") then
                    pcall(function() v:Destroy() end)
                end
            end
        end)

local Lighting = game:GetService("Lighting")

-- Tự động xóa Fog mỗi 1 giây
task.spawn(function()
    while true do
        Lighting.FogEnd   = 100000
        Lighting.FogStart = 100000
        local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
        if atmo then atmo:Destroy() end
        task.wait(1)
    end
end)

-- Tăng Brightness
Lighting.Brightness = 5
Lighting.Ambient = Color3.fromRGB(180, 180, 180)
Lighting.OutdoorAmbient = Color3.fromRGB(200, 200, 200)
Lighting.ExposureCompensation = 1

for _, v in ipairs(Lighting:GetChildren()) do
    if v:IsA("BloomEffect") or v:IsA("ColorCorrectionEffect")
    or v:IsA("SunRaysEffect") or v:IsA("BlurEffect") then
        v:Destroy()
    end
end

        print("✅ NMA HUB loaded!")

-- ========== DETECT LỖI NHÂN VẬT (COLOR 127,127,127) ==========
local bugColorCheckTimer = tick()

task.spawn(function()
    while true do
        task.wait(2)
        local char = localPlayer.Character
        if not char then continue end
        
        -- Tìm nhân vật mình trong Entities
        local entities = workspace:FindFirstChild("Entities")
        if not entities then continue end
        
        local myEntity = entities:FindFirstChild(localPlayer.Name)
        if not myEntity then continue end
        
        -- Check màu của bất kỳ BasePart nào trong entity
        local isBugColor = false
        for _, part in ipairs(myEntity:GetDescendants()) do
            if part:IsA("BasePart") then
                local c = part.Color
                if math.abs(c.R*255 - 127) <= 2
                and math.abs(c.G*255 - 127) <= 2
                and math.abs(c.B*255 - 127) <= 2 then
                    isBugColor = true
                    break
                end
            end
        end
        
        if isBugColor then
            notify("⚠️ Nhân Vật Lỗi!", "Màu 127,127,127 – Đang rejoin...", 3)
            task.wait(2)
            pcall(function() TeleportService:Teleport(game.PlaceId) end)
        end
    end
end)

-- ========== AUTO REJOIN KHI DISCONNECT ==========
game:GetService("Players").LocalPlayer.OnTeleport:Connect(function(state)
    if state == Enum.TeleportState.Failed then
        task.wait(3)
        pcall(function() TeleportService:Teleport(game.PlaceId) end)
    end
end)

-- Bắt lỗi disconnect / kicked
local connection_lost = false
game:GetService("RunService").Heartbeat:Connect(function()
    if not game:IsLoaded() and not connection_lost then
        connection_lost = true
        task.wait(3)
        pcall(function() TeleportService:Teleport(game.PlaceId) end)
    end
end)

-- Bắt sự kiện network disconnect (executor method)
task.spawn(function()
    while true do
        task.wait(5)
        -- Kiểm tra nếu ping quá cao hoặc mất kết nối
        local stats = game:GetService("Stats")
        local networkStats = stats:FindFirstChild("Network")
        if networkStats then
            local serverHeartbeat = networkStats:FindFirstChild("ServerHeartbeatTime")
            -- Nếu server heartbeat bất thường → rejoin
        end
    end
end)

        -- ========== FPS UI ==========
        local fpsGui = Instance.new("ScreenGui", playerGui)
        fpsGui.Name = "FPS_UI"
        fpsGui.ResetOnSpawn = false

        local frame = Instance.new("Frame", fpsGui)
        frame.Size = UDim2.new(0, 80, 0, 28)
        frame.Position = UDim2.new(1, -90, 0, 10)
        frame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
        frame.BackgroundTransparency = 0.3
        frame.BorderSizePixel = 0

        local corner = Instance.new("UICorner", frame)
        corner.CornerRadius = UDim.new(0, 6)

        local stroke = Instance.new("UIStroke", frame)
        stroke.Color = Color3.fromRGB(80, 80, 80)
        stroke.Thickness = 1
        stroke.Transparency = 0.5

        local fpsLabel = Instance.new("TextLabel", frame)
        fpsLabel.Size = UDim2.new(1, 0, 1, 0)
        fpsLabel.BackgroundTransparency = 1
        fpsLabel.TextColor3 = Color3.fromRGB(0, 255, 120)
        fpsLabel.TextScaled = true
        fpsLabel.Font = Enum.Font.GothamBold
        fpsLabel.Text = "FPS: --"

        pcall(function() setfpscap(30) end)

        local lastTime = tick()
        local frameCount = 0
        local fpsConnection = RunService.Heartbeat:Connect(function()
            frameCount += 1
            local now = tick()
            if now - lastTime >= 1 then
                local fps = frameCount
                fpsLabel.Text = "FPS: "..fps
                fpsLabel.TextColor3 = fps >= 50 and Color3.fromRGB(0, 255, 120)
                    or fps >= 30 and Color3.fromRGB(255, 200, 0)
                    or Color3.fromRGB(255, 60, 60)
                frameCount = 0
                lastTime = now
            end
        end)
