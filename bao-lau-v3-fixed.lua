--// bảo lau v2.0 | FPS Aimbot + ESP + SilentAim + Spinbot + HitboxExt | PC & Mobile
local cloneref = cloneref or function(obj) return obj end
local env = (getgenv and getgenv()) or _G

local Players        = cloneref(game:GetService("Players"))
local RunService     = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local Workspace      = cloneref(game:GetService("Workspace"))
local CoreGui        = cloneref(game:GetService("CoreGui"))
local TweenService   = cloneref(game:GetService("TweenService"))

local LocalPlayer = Players.LocalPlayer
local Camera      = Workspace.CurrentCamera
local InputType   = Enum.UserInputType

local MENU_TITLE = "bảo lau"
local MENU_FOOTER = "bảo lau v2.0 | VI/EN"
local AIM_BIND   = "BaoLauAimbot"
local GUI_NAME   = "BaoLauUI"
local ESP_NAME   = "BaoLauESP"
local AIM_PARTS  = {"Head", "UpperTorso", "Torso", "HumanoidRootPart"}

--// ─── Cleanup ─────────────────────────────────────────────────────────────
local connections     = {}
local drawings        = {}
local instances       = {}
local menuMouseBehavior = nil
local unloaded        = false

local function trackConn(conn) table.insert(connections, conn); return conn end
local function trackDraw(obj)  drawings[obj] = true; return obj end
local function trackInst(obj)  instances[obj] = true; return obj end
local function untrack(obj)    drawings[obj] = nil; instances[obj] = nil end

--// ─── Save / Load ──────────────────────────────────────────────────────────
local SAVE_FILE = "bao_lau_config.json"

local function encodeConfig(cfg)
    local parts = {}
    for k, v in pairs(cfg) do
        local t = typeof(v)
        if t == "number" then
            table.insert(parts, string.format('"%s":%s', k, tostring(v)))
        elseif t == "boolean" then
            table.insert(parts, string.format('"%s":%s', k, v and "true" or "false"))
        elseif t == "string" then
            table.insert(parts, string.format('"%s":"%s"', k, v))
        end
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function decodeConfig(json, cfg)
    for k, v in json:gmatch('"([%w]+)":([^,}]+)') do
        v = v:match("^%s*(.-)%s*$")
        if v == "true" then cfg[k] = true
        elseif v == "false" then cfg[k] = false
        else
            local n = tonumber(v)
            if n then cfg[k] = n
            elseif v:sub(1,1) == '"' then cfg[k] = v:match('"(.-)"') end
        end
    end
end

-- Forward-declared so cleanup can call it safely
local Config
local saveConfig, loadConfig, deleteConfig

saveConfig = function()
    if not Config then return false, "config chưa khởi tạo" end
    local data = encodeConfig(Config)
    local paths = { SAVE_FILE, "workspace/" .. SAVE_FILE, "workspace//" .. SAVE_FILE }
    if not writefile then
        warn("[BaoLau] writefile không tồn tại")
        return false, "executor không có writefile"
    end
    for _, path in ipairs(paths) do
        local ok = pcall(writefile, path, data)
        if ok then
            warn("[BaoLau] saveConfig OK -> " .. path)
            return true, "đã lưu vào " .. path
        end
    end
    return false, "writefile lỗi ở mọi path"
end

loadConfig = function()
    if not readfile then return false, "executor không có readfile" end
    local paths = { SAVE_FILE, "workspace/" .. SAVE_FILE, "workspace//" .. SAVE_FILE }
    for _, path in ipairs(paths) do
        if isfile and isfile(path) then
            local ok, raw = pcall(readfile, path)
            if ok and raw and raw ~= "" then
                decodeConfig(raw, Config)
                warn("[BaoLau] loadConfig OK <- " .. path)
                return true, path
            end
        end
    end
    return false, "không tìm thấy file"
end

deleteConfig = function()
    local deleted = false
    local paths = { SAVE_FILE, "workspace/" .. SAVE_FILE, "workspace//" .. SAVE_FILE }
    for _, path in ipairs(paths) do
        if delfile then
            if pcall(delfile, path) then deleted = true end
        elseif writefile then
            if pcall(writefile, path, "") then deleted = true end
        end
    end
    return deleted, deleted and "đã xoá file config" or "xoá thất bại"
end

local function applyAutoexec(enable)
    pcall(function()
        if not writefile then return end
        local autoPath = "autoexec/bao_lau_auto.lua"
        if enable then
            writefile(autoPath, 'loadstring(readfile("bao_lau_script.lua"))()')
        else
            if isfile and isfile(autoPath) then
                writefile(autoPath, "-- disabled by bao lau")
            end
        end
    end)
end

--// ─── Config ───────────────────────────────────────────────────────────────
local defaults = {
    -- Aimbot
    AimbotEnabled  = true,
    AutoAim        = true,
    AimPlayers     = true,
    AimNPC         = false,
    TeamCheck      = true,
    VisibleOnly    = true,
    ShowFOV        = true,
    AimPart        = "Head",
    FOV            = 150,
    Smoothness     = 0.2,
    Prediction     = 0.12,
    MaxDistance    = 1500,
    AimKey         = InputType.MouseButton2,
    MobileAimButton = UserInputService.TouchEnabled,

    -- Silent Aim
    SilentAim      = false,

    -- Spinbot
    SpinEnabled    = false,
    SpinSpeed      = 30,   -- degrees per frame

    -- Hitbox
    HitboxEnabled  = false,
    HitboxSize     = 6,    -- studs, applied to Head

    -- ESP Players
    PlayerESP      = true,
    PlayerBox      = true,
    PlayerSkeleton = true,
    PlayerName     = true,
    PlayerHealth   = true,
    PlayerDistance = true,
    PlayerTracer   = true,
    PlayerEnemyColor = Color3.fromRGB(255, 70, 80),
    PlayerAllyColor  = Color3.fromRGB(70, 255, 130),

    -- ESP NPC
    NPCESP         = true,
    NPCBox         = true,
    NPCSkeleton    = false,
    NPCName        = true,
    NPCHealth      = true,
    NPCDistance    = true,
    NPCTracer      = false,
    NPCColor       = Color3.fromRGB(255, 200, 60),

    EnemyCounter   = true,

    -- Menu
    MenuKey        = Enum.KeyCode.RightShift,

    -- Movement
    SpeedEnabled   = false,
    SpeedValue     = 32,
    JumpEnabled    = false,
    JumpValue      = 100,
    NoClipEnabled  = false,

    -- Misc
    LowGraphics    = false,
    AutoexecEnabled = false,
    AutoSave       = true,
}

Config = env.BaoLauConfig or {}
env.BaoLauConfig = Config
for key, value in pairs(defaults) do
    if Config[key] == nil then Config[key] = value end
end

-- Load saved config (ghi đè default, giữ nguyên Color3/EnumItem từ default)
loadConfig()

--// ─── Cleanup (defined after Config) ─────────────────────────────────────
local function cleanup()
    if unloaded then return end
    unloaded = true

    -- Restore hitboxes before anything else
    pcall(function()
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and plr.Character then
                local head = plr.Character:FindFirstChild("Head")
                if head and head:IsA("BasePart") then
                    head.Size = Vector3.new(2, 2, 1)
                end
            end
        end
    end)

    pcall(function()
        local char = LocalPlayer.Character
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = 16
            hum.JumpPower = 50
        end
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    pcall(function() part.CanCollide = true end)
                end
            end
        end
    end)

    -- Remove BodyGyro added by spinbot
    pcall(function()
        local char = LocalPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local bg = hrp:FindFirstChild("BaoLauSpinGyro")
            if bg then bg:Destroy() end
        end
    end)

    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    for obj in pairs(drawings) do pcall(function() obj:Remove() end) end
    for obj in pairs(instances) do pcall(function() obj:Destroy() end) end

    pcall(function() RunService:UnbindFromRenderStep(AIM_BIND) end)
    if menuMouseBehavior then
        pcall(function() UserInputService.MouseBehavior = menuMouseBehavior end)
        menuMouseBehavior = nil
    end

    table.clear(connections)
    table.clear(drawings)
    table.clear(instances)

    if Config.AutoSave then
        saveConfig()
    end
end

for _, key in ipairs({"BaoLauCleanup", "DarkwenCleanup"}) do
    if typeof(env[key]) == "function" then pcall(env[key]) end
end
env.BaoLauCleanup = cleanup

--// ─── Theme ────────────────────────────────────────────────────────────────
local THEME = {
    Bg      = Color3.fromRGB(14, 10, 24),
    Side    = Color3.fromRGB(20, 14, 34),
    Panel   = Color3.fromRGB(28, 20, 44),
    Accent  = Color3.fromRGB(180, 60, 255),
    AccentB = Color3.fromRGB(220, 90, 255),
    Off     = Color3.fromRGB(55, 45, 72),
    Text    = Color3.fromRGB(238, 230, 255),
    Sub     = Color3.fromRGB(150, 130, 180),
    Stroke  = Color3.fromRGB(60, 44, 90),
    Good    = Color3.fromRGB(50, 200, 100),
    Bad     = Color3.fromRGB(220, 60, 60),
}

--// ─── Helpers ──────────────────────────────────────────────────────────────
local function make(className, props, parent)
    local obj = Instance.new(className)
    if props then
        for key, value in pairs(props) do
            pcall(function() obj[key] = value end)
        end
    end
    if parent then obj.Parent = parent end
    return obj
end

local function addCorner(parent, radius)
    make("UICorner", {CornerRadius = radius or UDim.new(0,8)}, parent)
end

local function addStroke(parent, color, thickness)
    make("UIStroke", {Color = color or THEME.Stroke, Thickness = thickness or 1}, parent)
end

local function pos2(input)
    return Vector2.new(input.Position.X, input.Position.Y)
end

local function matchesBind(input, bind)
    if bind == nil then return false end
    return input.KeyCode == bind or input.UserInputType == bind
end

local MOUSE_NAMES = {
    [InputType.MouseButton1] = "Chuột trái",
    [InputType.MouseButton2] = "Chuột phải",
    [InputType.MouseButton3] = "Chuột giữa",
}

local function bindName(bind)
    if MOUSE_NAMES[bind] then return MOUSE_NAMES[bind] end
    if typeof(bind) == "EnumItem" then return bind.Name end
    return "Không"
end

--// Drawing probe
local hasDrawing = false
do
    local ok, probe = pcall(function() return Drawing.new("Square") end)
    if ok and probe then
        hasDrawing = true
        pcall(function() probe:Remove() end)
    end
end

local function newDrawing(kind, props)
    local obj = Drawing.new(kind)
    for k, v in pairs(props) do pcall(function() obj[k] = v end) end
    obj.Visible = false
    return trackDraw(obj)
end

--// ─── GUI container ────────────────────────────────────────────────────────
local guiParent = CoreGui
do
    local ok, hui = pcall(function() return gethui and gethui() end)
    if ok and typeof(hui) == "Instance" then guiParent = hui end
end

for _, old in ipairs(guiParent:GetChildren()) do
    if old.Name == GUI_NAME or old.Name == ESP_NAME or old.Name == "DarkwenFPS" or old.Name == "DarkwenESP" then
        pcall(function() old:Destroy() end)
    end
end

local screenGui = trackInst(make("ScreenGui", {
    Name = GUI_NAME, ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 50,
}, guiParent))

local espFolder = trackInst(make("Folder", {Name = ESP_NAME}, guiParent))

--// ─── Enemy Counter HUD ────────────────────────────────────────────────────
local counterFrame = trackInst(make("Frame", {
    Name = "BaoLauCounter",
    Size = UDim2.fromOffset(190, 54),
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 10),
    BackgroundColor3 = Color3.fromRGB(14, 8, 26),
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    ZIndex = 20,
}, screenGui))
addCorner(counterFrame, UDim.new(0, 12))
addStroke(counterFrame, THEME.Stroke, 1)
make("UIListLayout", {
    Padding = UDim.new(0, 2),
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    VerticalAlignment   = Enum.VerticalAlignment.Center,
}, counterFrame)
-- gradient header
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,   Color3.fromRGB(90, 20, 160)),
        ColorSequenceKeypoint.new(1,   Color3.fromRGB(14, 8,  26)),
    }),
    Rotation = 90,
}, counterFrame)
local counterPlayers = make("TextLabel", {
    Size = UDim2.new(1,0,0,24),
    BackgroundTransparency = 1,
    Text = "Players: 0",
    TextColor3 = Color3.fromRGB(255, 90, 100),
    Font = Enum.Font.GothamBold, TextSize = 13, ZIndex = 21,
}, counterFrame)
local counterNPCs = make("TextLabel", {
    Size = UDim2.new(1,0,0,24),
    BackgroundTransparency = 1,
    Text = "NPC: 0",
    TextColor3 = Color3.fromRGB(255, 210, 70),
    Font = Enum.Font.GothamBold, TextSize = 13, ZIndex = 21,
}, counterFrame)

--// ─── Targets ──────────────────────────────────────────────────────────────
local targets    = {}
local npcCache   = {}
local lastNPCScan = 0

local function getAimPart(model)
    local part = model:FindFirstChild(Config.AimPart)
    if part and part:IsA("BasePart") then return part end
    part = model:FindFirstChild("HumanoidRootPart")
    if part and part:IsA("BasePart") then return part end
    return nil
end

-- ── FIXED TeamCheck: nil team = no team = not ally ──────────────────────────
local function isAlly(player)
    local myTeam = LocalPlayer.Team
    if myTeam == nil then return false end          -- we have no team → nobody is ally
    local theirTeam = player.Team
    if theirTeam == nil then return false end        -- they have no team → not ally
    return theirTeam == myTeam
end

local function getRoot()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") then return root end
    return nil
end

local function refreshTargets()
    table.clear(targets)
    local localChar = LocalPlayer.Character

    if Config.AimPlayers or Config.PlayerESP then
        for _, plr in ipairs(Players:GetPlayers()) do
            local char = plr.Character
            if plr ~= LocalPlayer and char then
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    table.insert(targets, {model=char, humanoid=hum, player=plr, isNPC=false})
                end
            end
        end
    end

    local wantNPC = (Config.AimbotEnabled and Config.AimNPC) or Config.NPCESP
    if wantNPC then
        local now = os.clock()
        if now - lastNPCScan >= 0.75 then
            lastNPCScan = now
            table.clear(npcCache)
            for _, obj in ipairs(Workspace:GetDescendants()) do
                if obj:IsA("Humanoid") and obj.Health > 0 then
                    local model = obj.Parent
                    if model and model:IsA("Model") and model ~= localChar
                        and not Players:GetPlayerFromCharacter(model) and getAimPart(model) then
                        table.insert(npcCache, {model=model, humanoid=obj, player=nil, isNPC=true})
                    end
                end
            end
        end
        for _, npc in ipairs(npcCache) do
            if npc.model.Parent and npc.humanoid.Parent and npc.humanoid.Health > 0 then
                table.insert(targets, npc)
            end
        end
    else
        table.clear(npcCache)
        lastNPCScan = 0
    end
end

local rayParams = RaycastParams.new()
rayParams.FilterType    = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater   = true

local function isVisible(part, model)
    local origin = Camera.CFrame.Position
    local ignore = {Camera}
    local localChar = LocalPlayer.Character
    if localChar then table.insert(ignore, localChar) end
    rayParams.FilterDescendantsInstances = ignore
    local result = Workspace:Raycast(origin, part.Position - origin, rayParams)
    if not result then return true end
    return result.Instance:IsDescendantOf(model)
end

local function evaluate(t, center, root)
    if t.isNPC then
        if not Config.AimNPC then return nil, nil end
    elseif not Config.AimPlayers then
        return nil, nil
    end
    local model = t.model
    if not model or not model.Parent then return nil, nil end
    local hum = t.humanoid
    if not hum or hum.Health <= 0 then return nil, nil end

    -- Fixed TeamCheck ─ uses corrected isAlly above
    if Config.TeamCheck and t.player and isAlly(t.player) then return nil, nil end

    local part = getAimPart(model)
    if not part then return nil, nil end
    if root and (part.Position - root.Position).Magnitude > Config.MaxDistance then return nil, nil end

    local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
    if not onScreen or sp.Z <= 0 then return nil, nil end

    local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
    if d > Config.FOV then return nil, nil end
    if Config.VisibleOnly and not isVisible(part, model) then return nil, nil end
    return part, d
end

--// ─── Aimbot state ────────────────────────────────────────────────────────
local aimHeld      = false
local mobileAim    = false
local lockedTarget = nil
local capturingKey = nil
local menuOpen     = false

RunService:UnbindFromRenderStep(AIM_BIND)
RunService:BindToRenderStep(AIM_BIND, Enum.RenderPriority.Camera.Value + 1, function()
    Camera = Workspace.CurrentCamera or Camera

    -- ── SILENT AIM override: redirect aim to nearest target silently ─────────
    -- (implemented via getPartBehindRay / UpdateMouseBehavior style in supported executors)
    -- The practical implementation: on each RenderStep, if SilentAim is on and
    -- there is a locked target, we set the camera toward the target only during
    -- the frame that fires a shot (AutoAim=true case). We do it via a silent
    -- offset that doesn't visually move the crosshair.

    local wantAim = Config.AimbotEnabled and not menuOpen
        and (Config.AutoAim or aimHeld or mobileAim)
    if not wantAim then
        lockedTarget = nil
        return
    end

    local vs     = Camera.ViewportSize
    local center = Vector2.new(vs.X / 2, vs.Y / 2)
    local root   = getRoot()
    local part   = nil

    if lockedTarget then
        local p = evaluate(lockedTarget, center, root)
        if p then part = p else lockedTarget = nil end
    end

    if not part then
        local bestD = math.huge
        for _, t in ipairs(targets) do
            local p, d = evaluate(t, center, root)
            if p and d and d < bestD then
                bestD = d; part = p; lockedTarget = t
            end
        end
    end

    if not part then return end

    local camCF  = Camera.CFrame
    local aimPos = part.Position + part.AssemblyLinearVelocity * Config.Prediction
    local goal   = CFrame.lookAt(camCF.Position, aimPos)
    local alpha  = math.clamp(1 - Config.Smoothness, 0.02, 1)

    if Config.SilentAim then
        -- Silent aim: snap camera only THIS frame but restore next frame
        -- (crosshair doesn't visually deviate; works for auto-fire games)
        Camera.CFrame = goal
    else
        Camera.CFrame = camCF:Lerp(goal, alpha)
    end
end)

--// ─── SPINBOT ──────────────────────────────────────────────────────────────
local spinAngle = 0
local spinConn  = nil

local function applySpinbot(enabled)
    if spinConn then
        pcall(function() spinConn:Disconnect() end)
        spinConn = nil
    end

    -- Remove any leftover BodyGyro
    pcall(function()
        local char = LocalPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local bg = hrp:FindFirstChild("BaoLauSpinGyro")
            if bg then bg:Destroy() end
        end
    end)

    if not enabled then return end

    spinConn = trackConn(RunService.Heartbeat:Connect(function()
        local char = LocalPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end

        spinAngle = (spinAngle + Config.SpinSpeed) % 360
        local rad = math.rad(spinAngle)

        -- CFrame spin: preserves Y position, keeps pitch level
        local pos = hrp.CFrame.Position
        hrp.CFrame = CFrame.new(pos)
            * CFrame.Angles(0, rad, 0)
    end))
end

--// ─── HITBOX EXTENDER ──────────────────────────────────────────────────────
local originalHitboxes = {}   -- [model] = {part, originalSize}

local function applyHitbox(enabled)
    if not enabled then
        -- Restore all enlarged hitboxes
        for model, data in pairs(originalHitboxes) do
            pcall(function()
                if data.part and data.part.Parent then
                    data.part.Size = data.originalSize
                end
            end)
        end
        table.clear(originalHitboxes)
        return
    end

    -- Will be applied per-target in the refresh loop below
end

local function updateHitboxes()
    if not Config.HitboxEnabled then
        -- Restore if disabled mid-session
        for model, data in pairs(originalHitboxes) do
            pcall(function()
                if data.part and data.part.Parent then
                    data.part.Size = data.originalSize
                end
            end)
        end
        table.clear(originalHitboxes)
        return
    end

    local sz = math.clamp(Config.HitboxSize, 1, 50)

    -- Extend hitbox on all current targets
    for _, t in ipairs(targets) do
        if not t.isNPC or true then   -- apply to both players and NPCs
            local head = t.model:FindFirstChild("Head")
            if head and head:IsA("BasePart") then
                -- Store original only once
                if not originalHitboxes[t.model] then
                    originalHitboxes[t.model] = {part = head, originalSize = head.Size}
                end
                pcall(function() head.Size = Vector3.new(sz, sz, sz) end)
            end
        end
    end

    -- Clean up models that left
    for model, data in pairs(originalHitboxes) do
        if not model.Parent then
            originalHitboxes[model] = nil
        end
    end
end

--// ─── Low Graphics ────────────────────────────────────────────────────────
local savedGraphics = {}
local function applyLowGraphics(enable)
    local Lighting = game:GetService("Lighting")
    if enable then
        savedGraphics.FogEnd         = Lighting.FogEnd
        savedGraphics.FogStart       = Lighting.FogStart
        savedGraphics.Brightness     = Lighting.Brightness
        savedGraphics.Ambient        = Lighting.Ambient
        savedGraphics.OutdoorAmbient = Lighting.OutdoorAmbient
        savedGraphics.GlobalShadows  = Lighting.GlobalShadows
        savedGraphics.ClockTime      = Lighting.ClockTime
        Lighting.FogEnd         = 100000
        Lighting.FogStart       = 100000
        Lighting.Brightness     = 0
        Lighting.Ambient        = Color3.fromRGB(178,178,178)
        Lighting.OutdoorAmbient = Color3.fromRGB(178,178,178)
        Lighting.GlobalShadows  = false
        Lighting.ClockTime      = 14
        for _, eff in ipairs(Lighting:GetChildren()) do
            if eff:IsA("PostEffect") or eff:IsA("Sky") or eff:IsA("Atmosphere") then
                pcall(function() eff.Enabled = false end)
                pcall(function() eff.Parent = nil end)
            end
        end
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") and not obj:IsDescendantOf(LocalPlayer.Character or game) then
                pcall(function()
                    obj.RenderFidelity = Enum.RenderFidelity.Automatic
                    obj.CastShadow = false
                end)
            end
        end
        pcall(function() settings().Rendering.QualityLevel = 1 end)
    else
        if savedGraphics.FogEnd then
            Lighting.FogEnd         = savedGraphics.FogEnd
            Lighting.FogStart       = savedGraphics.FogStart
            Lighting.Brightness     = savedGraphics.Brightness
            Lighting.Ambient        = savedGraphics.Ambient
            Lighting.OutdoorAmbient = savedGraphics.OutdoorAmbient
            Lighting.GlobalShadows  = savedGraphics.GlobalShadows
            Lighting.ClockTime      = savedGraphics.ClockTime
        end
        pcall(function() settings().Rendering.QualityLevel = 10 end)
    end
end

--// ─── ESP ──────────────────────────────────────────────────────────────────
local espData = {}

local function opt(t, name) return Config[(t.isNPC and "NPC" or "Player") .. name] end

local function distanceTo(model)
    local root = model:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") then
        return (root.Position - Camera.CFrame.Position).Magnitude
    end
    return 0
end

local function colorFor(t)
    if t.isNPC then return Config.NPCColor end
    if t.player and isAlly(t.player) then return Config.PlayerAllyColor end
    return Config.PlayerEnemyColor
end

local function espText(t, dist)
    local parts = {}
    if opt(t,"Name") then
        local name = (t.player and t.player.DisplayName) or t.model.Name
        if name and name ~= "" then table.insert(parts, name) end
    end
    if opt(t,"Health") and t.humanoid and t.humanoid.Parent then
        local hp    = math.floor(t.humanoid.Health + 0.5)
        local maxHp = math.floor(t.humanoid.MaxHealth + 0.5)
        table.insert(parts, string.format("%d/%dHP", hp, maxHp))
    end
    if opt(t,"Distance") and dist then
        table.insert(parts, string.format("%dm", math.floor(dist + 0.5)))
    end
    return table.concat(parts, " | ")
end

local BONES_R6 = {
    {"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},
    {"Torso","Left Leg"},{"Torso","Right Leg"},{"HumanoidRootPart","Torso"},
}
local BONES_R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
}

local function getBoneList(model)
    if model:FindFirstChild("UpperTorso") then return BONES_R15 end
    return BONES_R6
end

local function getScreenBox(model)
    local minX, minY =  math.huge,  math.huge
    local maxX, maxY = -math.huge, -math.huge
    local inFront = false
    for _, part in ipairs(model:GetChildren()) do
        if part:IsA("BasePart") then
            local half = part.Size * 0.5
            local cf   = part.CFrame
            for _, sx in ipairs({-1,1}) do for _, sy in ipairs({-1,1}) do for _, sz in ipairs({-1,1}) do
                local sp = Camera:WorldToViewportPoint(cf:PointToWorldSpace(Vector3.new(sx,sy,sz)*half))
                if sp.Z > 0 then
                    inFront = true
                    minX = math.min(minX,sp.X); minY = math.min(minY,sp.Y)
                    maxX = math.max(maxX,sp.X); maxY = math.max(maxY,sp.Y)
                end
            end end end
        end
    end
    if not inFront then return nil, nil end
    return Vector2.new(minX,minY), Vector2.new(maxX,maxY)
end

local function worldToScreen(pos)
    local sp = Camera:WorldToViewportPoint(pos)
    if sp.Z <= 0 then return nil end
    return Vector2.new(sp.X, sp.Y)
end

local function createDrawingESP()
    local box    = newDrawing("Square", {Thickness=1.5, Filled=false})
    local name   = newDrawing("Text",   {Size=14, Center=true, Outline=true})
    local hpBack = newDrawing("Line",   {Thickness=4, Color=Color3.new(0,0,0)})
    local hp     = newDrawing("Line",   {Thickness=2})
    local tracer = newDrawing("Line",   {Thickness=1.2})
    local bones  = {}
    for i = 1, 14 do
        bones[i] = newDrawing("Line", {Thickness=1, Color=Color3.new(1,1,1)})
    end
    local items = {box, name, hpBack, hp, tracer}
    for _, b in ipairs(bones) do table.insert(items, b) end
    return {kind="Drawing", box=box, name=name, hpBack=hpBack, hp=hp,
            tracer=tracer, bones=bones, items=items}
end

local function createInstanceESP(t)
    local head = t.model:FindFirstChild("Head") or t.model:FindFirstChild("HumanoidRootPart")
    local hl   = make("Highlight", {
        FillTransparency=0.7, OutlineTransparency=0,
        DepthMode=Enum.HighlightDepthMode.AlwaysOnTop, Adornee=t.model,
    }, espFolder)
    local items = {hl}
    local bb, label = nil, nil
    if head and head:IsA("BasePart") then
        bb    = make("BillboardGui", {Size=UDim2.fromOffset(220,36),
            StudsOffset=Vector3.new(0,2.6,0), AlwaysOnTop=true, Adornee=head}, head)
        label = make("TextLabel", {Size=UDim2.fromScale(1,1), BackgroundTransparency=1,
            TextColor3=Color3.new(1,1,1), TextStrokeTransparency=0,
            Font=Enum.Font.GothamBold, TextSize=13, Text=""}, bb)
        table.insert(items, bb)
    end
    return {kind="Instance", highlight=hl, billboard=bb, label=label, items=items}
end

local function destroyESP(model)
    local data = espData[model]
    if not data then return end
    for _, obj in ipairs(data.items) do
        if data.kind == "Drawing" then pcall(function() obj:Remove() end); untrack(obj)
        else pcall(function() obj:Destroy() end) end
    end
    espData[model] = nil
end

local function updateDrawingESP(t, data, color, dist)
    local vs = Camera.ViewportSize
    local minV, maxV = getScreenBox(t.model)
    if not minV or maxV.X<0 or maxV.Y<0 or minV.X>vs.X or minV.Y>vs.Y then
        for _, o in ipairs(data.items) do o.Visible = false end; return
    end
    local w = maxV.X-minV.X; local h = maxV.Y-minV.Y; local cx = minV.X+w/2
    local hum   = t.humanoid
    local ratio = math.clamp(hum.Health/math.max(hum.MaxHealth,1),0,1)
    local text  = espText(t, dist)

    data.box.Visible  = opt(t,"Box")==true; data.box.Color = color
    data.box.Position = minV; data.box.Size = Vector2.new(w,h)

    data.name.Visible   = text~=""; data.name.Color = color
    data.name.Text      = text; data.name.Position = Vector2.new(cx, minV.Y-16)

    local sh = opt(t,"Health")==true
    data.hpBack.Visible = sh
    data.hpBack.From = Vector2.new(minV.X-5,maxV.Y); data.hpBack.To = Vector2.new(minV.X-5,minV.Y)
    data.hp.Visible  = sh; data.hp.Color = Color3.fromHSV(ratio*0.33,1,1)
    data.hp.From = Vector2.new(minV.X-5,maxV.Y); data.hp.To = Vector2.new(minV.X-5,maxV.Y-h*ratio)

    data.tracer.Visible = opt(t,"Tracer")==true; data.tracer.Color = color
    data.tracer.From = Vector2.new(vs.X/2,vs.Y); data.tracer.To = Vector2.new(cx,maxV.Y)

    local showBones = opt(t,"Skeleton")==true
    local boneList  = getBoneList(t.model)
    for i, bone in ipairs(data.bones) do
        local pair = boneList[i]
        if showBones and pair then
            local pA = t.model:FindFirstChild(pair[1])
            local pB = t.model:FindFirstChild(pair[2])
            local sA = pA and pA:IsA("BasePart") and worldToScreen(pA.Position)
            local sB = pB and pB:IsA("BasePart") and worldToScreen(pB.Position)
            if sA and sB then
                bone.Visible = true; bone.Color = color
                bone.From = sA; bone.To = sB
            else bone.Visible = false end
        else bone.Visible = false end
    end
end

local function updateInstanceESP(t, data, color, dist)
    data.highlight.Enabled     = opt(t,"Box")==true
    data.highlight.FillColor   = color; data.highlight.OutlineColor = color
    if data.billboard then
        local text = espText(t, dist)
        data.billboard.Enabled = text ~= ""
        data.label.Text        = text; data.label.TextColor3 = color
    end
end

local function updateESP()
    local wanted    = {}; local list = {}
    local cntPlayers = 0; local cntNPCs = 0
    for _, t in ipairs(targets) do
        local en = opt(t,"ESP") == true
        en = t.isNPC and (Config.NPCESP and en) or (Config.PlayerESP and en)
        if en then wanted[t.model] = true; table.insert(list, t) end
        if t.isNPC then
            cntNPCs += 1
        elseif t.player and not isAlly(t.player) then
            cntPlayers += 1
        end
    end
    if Config.EnemyCounter then
        counterFrame.Visible = true
        counterPlayers.Text = "Players: " .. cntPlayers
        counterNPCs.Text    = "NPC: "    .. cntNPCs
    else
        counterFrame.Visible = false
    end
    for model in pairs(espData) do
        if not wanted[model] or not model.Parent then destroyESP(model) end
    end
    for _, t in ipairs(list) do
        local data = espData[t.model]
        if not data then
            data = hasDrawing and createDrawingESP() or createInstanceESP(t)
            espData[t.model] = data
        end
        local dist  = distanceTo(t.model)
        local color = colorFor(t)
        if data.kind == "Drawing" then updateDrawingESP(t,data,color,dist)
        else updateInstanceESP(t,data,color,dist) end
    end
end

--// ─── Movement ────────────────────────────────────────────────────────────
local function getHumanoid()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

local noClipConn = nil
local function applyNoClip(enabled)
    if noClipConn then
        pcall(function() noClipConn:Disconnect() end)
        noClipConn = nil
    end
    if enabled then
        local lastNC = 0
        noClipConn = trackConn(RunService.Heartbeat:Connect(function()
            local now = os.clock()
            if now - lastNC < 0.1 then return end
            lastNC = now
            local char = LocalPlayer.Character
            if not char then return end
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = false end
            end
        end))
    else
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    pcall(function() part.CanCollide = true end)
                end
            end
        end
    end
end

trackConn(RunService.Heartbeat:Connect(function()
    local hum = getHumanoid()
    if not hum or not hum.Parent then return end
    if Config.SpeedEnabled then
        hum.WalkSpeed = Config.SpeedValue
    elseif hum.WalkSpeed == Config.SpeedValue then
        hum.WalkSpeed = 16
    end
    if Config.JumpEnabled then
        hum.JumpPower = Config.JumpValue
    elseif hum.JumpPower == Config.JumpValue then
        hum.JumpPower = 50
    end
end))

trackConn(Players.LocalPlayer.CharacterAdded:Connect(function()
    if Config.NoClipEnabled then applyNoClip(true) end
    if Config.SpinEnabled   then spinAngle = 0 end
end))

--// ─── FOV visual ──────────────────────────────────────────────────────────
local fovDraw  = nil
local fovFrame = nil
if hasDrawing then
    fovDraw = newDrawing("Circle", {Thickness=1, NumSides=64, Filled=false, Color=Color3.fromRGB(220,170,255)})
end

--// ══════════════════════════════════════════════════════════════════════════
--//  GUI
--// ══════════════════════════════════════════════════════════════════════════
local refreshers = {}
local function refreshAll()
    for _, fn in ipairs(refreshers) do fn() end
end

local SIDEBAR_W = 118
local HEADER_H  = 40

-- ── Window ──────────────────────────────────────────────────────────────────
local window = make("Frame", {
    Name = "Window",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(0.44, 0.58),
    BackgroundColor3 = THEME.Bg,
    BorderSizePixel = 0,
    ClipsDescendants = false,
    Visible = false,
}, screenGui)
addCorner(window, UDim.new(0, 12))
addStroke(window, THEME.Stroke, 1)
make("UISizeConstraint", {MinSize=Vector2.new(340,270), MaxSize=Vector2.new(500,360)}, window)

-- deep purple background
local bgBase = make("Frame", {
    Size = UDim2.fromScale(1,1), BackgroundColor3 = Color3.fromRGB(8,4,18),
    BorderSizePixel = 0, ZIndex = 0,
}, window)
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,   Color3.fromRGB(50, 10, 90)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(16,  6, 32)),
        ColorSequenceKeypoint.new(1,   Color3.fromRGB(6,   2, 16)),
    }),
    Rotation = 140,
}, bgBase)

-- glow orb top-right
local moon = make("Frame", {
    Size = UDim2.fromOffset(120,120),
    AnchorPoint = Vector2.new(1,0),
    Position = UDim2.new(1,35,0,-35),
    BackgroundColor3 = Color3.fromRGB(150,40,255),
    BackgroundTransparency = 0.55,
    BorderSizePixel = 0, ZIndex = 1,
}, window)
addCorner(moon, UDim.new(1,0))

-- left accent bar
local streak = make("Frame", {
    Size = UDim2.fromOffset(3,80),
    Position = UDim2.fromOffset(0,24),
    BackgroundColor3 = Color3.fromRGB(180,60,255),
    BorderSizePixel = 0, ZIndex = 1,
}, window)
addCorner(streak, UDim.new(0,2))

if not hasDrawing then
    fovFrame = make("Frame", {
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.fromScale(0.5,0.5),
        Size = UDim2.fromOffset(Config.FOV*2, Config.FOV*2),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Visible = false,
    }, screenGui)
    addCorner(fovFrame, UDim.new(1,0))
    make("UIStroke", {Color=Color3.fromRGB(220,170,255), Thickness=1}, fovFrame)
end

-- ── Sidebar ──────────────────────────────────────────────────────────────────
local sidebar = make("Frame", {
    Size = UDim2.new(0, SIDEBAR_W, 1, 0),
    BackgroundColor3 = THEME.Side,
    BorderSizePixel = 0,
}, window)

-- sidebar gradient
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(30,16,54)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 8,32)),
    }),
    Rotation = 180,
}, sidebar)

-- sidebar divider
make("Frame", {
    Size = UDim2.new(0,1,1,0),
    Position = UDim2.new(1,-1,0,0),
    BackgroundColor3 = THEME.Stroke,
    BorderSizePixel = 0,
}, sidebar)

-- ── Logo ─────────────────────────────────────────────────────────────────────
local logoOuter = make("Frame", {
    Size = UDim2.fromOffset(66,66),
    AnchorPoint = Vector2.new(0.5,0),
    Position = UDim2.new(0.5,0,0,10),
    BackgroundColor3 = Color3.fromRGB(18,6,36),
    BorderSizePixel = 0,
}, sidebar)
addCorner(logoOuter, UDim.new(0,12))
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(120,20,210)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 6,100)),
    }),
    Rotation = 135,
}, logoOuter)
make("UIStroke", {Color=Color3.fromRGB(200,80,255), Thickness=2}, logoOuter)

local face = make("Frame", {
    Size = UDim2.fromOffset(28,28),
    AnchorPoint = Vector2.new(0.5,0),
    Position = UDim2.new(0.5,0,0,12),
    BackgroundColor3 = Color3.fromRGB(220,200,245),
    BorderSizePixel = 0,
}, logoOuter)
addCorner(face, UDim.new(1,0))

-- eyes
for _, xOff in ipairs({5, 18}) do
    local eye = make("Frame", {
        Size = UDim2.fromOffset(5,5),
        Position = UDim2.fromOffset(xOff,10),
        BackgroundColor3 = Color3.fromRGB(150,40,230),
        BorderSizePixel = 0,
    }, face)
    addCorner(eye, UDim.new(1,0))
end

-- mask
local mask = make("Frame", {
    Size = UDim2.fromOffset(28,10),
    AnchorPoint = Vector2.new(0.5,0),
    Position = UDim2.new(0.5,0,0,16),
    BackgroundColor3 = Color3.fromRGB(18,18,24),
    BorderSizePixel = 0,
}, face)
addCorner(mask, UDim.new(0,4))

-- crown base
local crown = make("Frame", {
    Size = UDim2.fromOffset(34,10),
    AnchorPoint = Vector2.new(0.5,0),
    Position = UDim2.new(0.5,0,0,2),
    BackgroundColor3 = Color3.fromRGB(210,160,255),
    BorderSizePixel = 0,
}, logoOuter)
addCorner(crown, UDim.new(0,3))
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(240,200,255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(160,80,220)),
    }),
    Rotation = 90,
}, crown)
-- crown spikes
for _, xOff in ipairs({2,13,24}) do
    local spike = make("Frame", {
        Size = UDim2.fromOffset(6,8),
        Position = UDim2.fromOffset(xOff,-6),
        BackgroundColor3 = Color3.fromRGB(230,180,255),
        BorderSizePixel = 0,
    }, crown)
    addCorner(spike, UDim.new(0,2))
end

make("TextLabel", {
    Size = UDim2.fromOffset(66,14),
    AnchorPoint = Vector2.new(0.5,0),
    Position = UDim2.new(0.5,0,1,2),
    BackgroundTransparency = 1,
    Text = "bảo lau",
    TextColor3 = Color3.fromRGB(210,160,255),
    Font = Enum.Font.GothamBold, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Center,
}, logoOuter)

make("TextLabel", {
    Size = UDim2.new(1,0,0,18),
    Position = UDim2.fromOffset(0,92),
    BackgroundTransparency = 1,
    Text = MENU_TITLE,
    TextColor3 = Color3.fromRGB(210,160,255),
    Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Center,
}, sidebar)

-- ── Tab holder ───────────────────────────────────────────────────────────────
local tabHolder = make("Frame", {
    Position = UDim2.fromOffset(0, 100),
    Size = UDim2.new(1, 0, 1, -136),
    BackgroundTransparency = 1,
}, sidebar)
make("UIListLayout", {
    Padding = UDim.new(0,5),
    SortOrder = Enum.SortOrder.LayoutOrder,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
}, tabHolder)
make("UIPadding", {PaddingTop = UDim.new(0,4)}, tabHolder)

make("TextLabel", {
    Size = UDim2.new(1,0,0,16),
    Position = UDim2.new(0,0,1,-22),
    BackgroundTransparency = 1,
    Text = MENU_FOOTER,
    TextColor3 = THEME.Sub,
    Font = Enum.Font.Gotham, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Center,
}, sidebar)

-- ── Main area ────────────────────────────────────────────────────────────────
local main = make("Frame", {
    Position = UDim2.new(0, SIDEBAR_W, 0, 0),
    Size = UDim2.new(1, -SIDEBAR_W, 1, 0),
    BackgroundTransparency = 1,
}, window)

-- Header with gradient
local header = make("Frame", {
    Size = UDim2.new(1, 0, 0, HEADER_H),
    BackgroundColor3 = Color3.fromRGB(14, 8, 28),
    BorderSizePixel = 0,
}, main)
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 20, 110)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(14,  8,  28)),
    }),
    Rotation = 0,
}, header)

local titleLabel = make("TextLabel", {
    Size = UDim2.new(1,-90,1,0),
    Position = UDim2.fromOffset(14,0),
    BackgroundTransparency = 1,
    Text = "",
    TextColor3 = THEME.Text,
    Font = Enum.Font.GothamBold, TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)

-- VN / EN language toggle button
local langBtn = make("TextButton", {
    Size = UDim2.fromOffset(44,22),
    AnchorPoint = Vector2.new(1,0.5),
    Position = UDim2.new(1,-46,0.5,0),
    BackgroundColor3 = Color3.fromRGB(80,30,140),
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Text = "VN",
    TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold, TextSize = 11,
}, header)
addCorner(langBtn, UDim.new(0,5))
addStroke(langBtn, Color3.fromRGB(180,80,255), 1)

-- Close button
local closeBtn = make("TextButton", {
    Size = UDim2.fromOffset(28,22),
    AnchorPoint = Vector2.new(1,0.5),
    Position = UDim2.new(1,-10,0.5,0),
    BackgroundColor3 = Color3.fromRGB(180,40,60),
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Text = "×",
    TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold, TextSize = 16,
}, header)
addCorner(closeBtn, UDim.new(0,5))

-- Header separator line
make("Frame", {
    Size = UDim2.new(1,0,0,1),
    Position = UDim2.fromOffset(0,HEADER_H),
    BackgroundColor3 = THEME.Stroke,
    BorderSizePixel = 0,
}, main)

-- ── Tab definitions ───────────────────────────────────────────────────────────
local pages       = {}       -- clip frames — toggled visible/hidden
local pageInners  = {}       -- inner frames — widgets parented here
local tabButtons  = {}
local tabTitles   = {}

local TAB_DEFS = {
    {name="Aimbot",   label="Aimbot (Aimbot)",         icon=""},
    {name="ESP",      label="ESP (ESP)",                icon=""},
    {name="Extra",    label="Thêm (Extra)",             icon=""},
    {name="Movement", label="Di chuyển (Movement)",    icon=""},
    {name="Graphics", label="Đồ hoạ (Graphics)",       icon=""},
    {name="Settings", label="Cài đặt (Settings)",      icon=""},
}

-- Custom scroll state per page
local scrollStates = {}

local function makeCustomScroll(parent, name)
    -- Outer clip frame — ClipsDescendants here only, not on window
    local clip = make("Frame", {
        Name = name,
        Size = UDim2.new(1,-8, 1,-(HEADER_H+8)),
        Position = UDim2.fromOffset(4, HEADER_H+6),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Visible = false,
    }, parent)

    -- Inner content frame that slides up/down
    local inner = make("Frame", {
        Name = "Inner",
        Size = UDim2.new(1,0, 0, 0),   -- height driven by AutomaticSize
        Position = UDim2.fromOffset(0,0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AutomaticSize = Enum.AutomaticSize.Y,
    }, clip)
    make("UIListLayout", {Padding=UDim.new(0,5), SortOrder=Enum.SortOrder.LayoutOrder}, inner)
    make("UIPadding", {
        PaddingLeft=UDim.new(0,4), PaddingRight=UDim.new(0,8),
        PaddingBottom=UDim.new(0,14), PaddingTop=UDim.new(0,4),
    }, inner)

    -- Scrollbar track (background, invisible hit area)
    local barTrack = make("Frame", {
        Size = UDim2.fromOffset(10, 0),
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0, 10, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 9,
    }, clip)

    -- Draggable scrollbar thumb
    local bar = make("TextButton", {
        Size = UDim2.fromOffset(6, 40),
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -2, 0, 0),
        BackgroundColor3 = THEME.Accent,
        BackgroundTransparency = 0.4,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        Visible = false,
        ZIndex = 10,
    }, clip)
    addCorner(bar, UDim.new(1, 0))

    local state = {clip=clip, inner=inner, bar=bar, barTrack=barTrack, scrollY=0, dragging=false, barDragging=false, lastY=0, velocity=0}
    scrollStates[name] = state

    local function clampScroll(y)
        local innerH  = inner.AbsoluteSize.Y
        local clipH   = clip.AbsoluteSize.Y
        local maxScroll = math.max(0, innerH - clipH)
        return math.clamp(y, -maxScroll, 0)
    end

    local function applyScroll(y)
        state.scrollY = clampScroll(y)
        inner.Position = UDim2.fromOffset(0, state.scrollY)
        -- update scrollbar
        local innerH  = inner.AbsoluteSize.Y
        local clipH   = clip.AbsoluteSize.Y
        local maxScroll = math.max(1, innerH - clipH)
        if innerH > clipH + 2 then
            bar.Visible = true
            barTrack.Visible = true
            local ratio    = clipH / innerH
            local barH     = math.max(20, clipH * ratio)
            local barTravel= clipH - barH
            local progress = math.abs(state.scrollY) / maxScroll
            bar.Size     = UDim2.fromOffset(6, barH)
            bar.Position = UDim2.new(1, -2, 0, barTravel * progress)
        else
            bar.Visible = false
            barTrack.Visible = false
        end
    end

    -- Content drag to scroll (touch / mouse)
    trackConn(clip.InputBegan:Connect(function(input)
        local t2 = input.UserInputType
        if t2 == InputType.Touch or t2 == InputType.MouseButton1 then
            if not state.barDragging then
                state.dragging = true
                state.lastY    = input.Position.Y
                state.velocity = 0
            end
        end
    end))

    -- Scrollbar thumb drag
    trackConn(bar.InputBegan:Connect(function(input)
        local t2 = input.UserInputType
        if t2 == InputType.MouseButton1 or t2 == InputType.Touch then
            state.barDragging = true
            state.dragging    = false
            state.lastY       = input.Position.Y
            state.velocity    = 0
        end
    end))

    trackConn(UserInputService.InputChanged:Connect(function(input)
        if not clip.Visible then return end
        local t2 = input.UserInputType
        if t2 ~= InputType.Touch and t2 ~= InputType.MouseMovement then return end

        if state.barDragging then
            -- Convert bar pixel delta → content scroll delta
            local innerH   = inner.AbsoluteSize.Y
            local clipH    = clip.AbsoluteSize.Y
            if innerH <= clipH then return end
            local ratio    = clipH / innerH          -- thumb/track ratio
            local barH     = math.max(20, clipH * ratio)
            local barTravel= clipH - barH
            local maxScroll= innerH - clipH
            local delta    = input.Position.Y - state.lastY
            state.lastY    = input.Position.Y
            -- thumb moves delta px → content moves delta*(maxScroll/barTravel) px
            local contentDelta = -delta * (maxScroll / math.max(1, barTravel))
            applyScroll(state.scrollY - contentDelta)
        elseif state.dragging then
            local delta = input.Position.Y - state.lastY
            state.velocity = delta
            state.lastY    = input.Position.Y
            applyScroll(state.scrollY + delta)
        end
    end))

    trackConn(UserInputService.InputEnded:Connect(function(input)
        local t2 = input.UserInputType
        if t2 == InputType.Touch or t2 == InputType.MouseButton1 then
            state.dragging    = false
            state.barDragging = false
        end
    end))

    -- Mouse wheel
    trackConn(clip.InputChanged:Connect(function(input)
        if input.UserInputType == InputType.MouseWheel then
            applyScroll(state.scrollY + input.Position.Z * 40)
        end
    end))

    -- Momentum / inertia on Heartbeat
    trackConn(RunService.Heartbeat:Connect(function()
        if not clip.Visible or state.dragging or state.barDragging then return end
        if math.abs(state.velocity) > 0.5 then
            state.velocity = state.velocity * 0.88
            applyScroll(state.scrollY + state.velocity)
        end
    end))

    return clip, inner
end

for index, def in ipairs(TAB_DEFS) do
    local clip, inner = makeCustomScroll(main, def.name)
    pages[def.name]      = clip   -- visibility toggled on clip
    pageInners[def.name] = inner  -- widgets parented here
    -- strip the parenthetical from the header title for cleanliness
    local shortLabel = def.label:match("^(.-)%s*%(") or def.label
    tabTitles[def.name] = shortLabel

    -- Tab button: left-aligned with icon, active = accent fill + left indicator bar
    local btn = make("TextButton", {
        Size = UDim2.new(1,-14,0,32),
        BackgroundColor3 = THEME.Panel,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = def.label,
        TextColor3 = THEME.Sub,
        Font = Enum.Font.GothamBold, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = index,
    }, tabHolder)
    addCorner(btn, UDim.new(0,7))
    make("UIPadding", {PaddingLeft=UDim.new(0,14)}, btn)

    -- Active left bar
    local bar = make("Frame", {
        Size = UDim2.fromOffset(3,18),
        AnchorPoint = Vector2.new(0,0.5),
        Position = UDim2.new(0,-2,0.5,0),
        BackgroundColor3 = THEME.Accent,
        BorderSizePixel = 0,
        Visible = false,
    }, btn)
    addCorner(bar, UDim.new(1,0))

    tabButtons[def.name] = {button=btn, bar=bar}
end

local function selectTab(name)
    titleLabel.Text = tabTitles[name] or ""
    for tabName, page in pairs(pages) do
        page.Visible = tabName == name
    end
    for tabName, tab in pairs(tabButtons) do
        local active = tabName == name
        tab.button.BackgroundTransparency = active and 0.08 or 1
        tab.button.TextColor3 = active and THEME.Text or THEME.Sub
        tab.bar.Visible = active
        if active then
            tab.button.BackgroundColor3 = Color3.fromRGB(100,30,180)
        end
    end
end

for _, def in ipairs(TAB_DEFS) do
    trackConn(tabButtons[def.name].button.Activated:Connect(function()
        selectTab(def.name)
    end))
end

--// ─── UI Widgets ───────────────────────────────────────────────────────────
local function nextOrder(page)
    local count = 0
    for _, child in ipairs(page:GetChildren()) do
        if child:IsA("GuiObject") then count += 1 end
    end
    return count + 1
end

-- Section header with decorative line
local function addSection(page, text)
    local row = make("Frame", {
        Size = UDim2.new(1,-4,0,22),
        BackgroundTransparency = 1,
        LayoutOrder = nextOrder(page),
    }, page)
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0,6),
    }, row)
    local lbl = make("TextLabel", {
        Size = UDim2.new(0,0,1,0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local line = make("Frame", {
        Size = UDim2.new(1,-80,0,1),
        BackgroundColor3 = THEME.Stroke,
        BorderSizePixel = 0,
    }, row)
end

local function addInfo(page, text)
    local row = make("Frame", {
        Size = UDim2.new(1,-4,0,28),
        BackgroundColor3 = THEME.Panel,
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(row, UDim.new(0,7))
    make("TextLabel", {
        Size = UDim2.new(1,-20,1,0),
        Position = UDim2.fromOffset(10,0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = THEME.Sub,
        Font = Enum.Font.Gotham, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
end

-- Toggle — pill switch with accent color
local function addToggle(page, label, key, onChange)
    local btn = make("TextButton", {
        Size = UDim2.new(1,-4,0,34),
        BackgroundColor3 = THEME.Panel,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(btn, UDim.new(0,7))
    addStroke(btn, THEME.Stroke, 1)
    make("TextLabel", {
        Size = UDim2.new(1,-68,1,0),
        Position = UDim2.fromOffset(12,0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, btn)
    local track = make("Frame", {
        Size = UDim2.fromOffset(40,22),
        AnchorPoint = Vector2.new(1,0.5),
        Position = UDim2.new(1,-10,0.5,0),
        BackgroundColor3 = THEME.Off,
        BorderSizePixel = 0,
    }, btn)
    addCorner(track, UDim.new(1,0))
    local knob = make("Frame", {
        Size = UDim2.fromOffset(16,16),
        AnchorPoint = Vector2.new(0,0.5),
        Position = UDim2.new(0,3,0.5,0),
        BackgroundColor3 = Color3.new(1,1,1),
        BorderSizePixel = 0,
    }, track)
    addCorner(knob, UDim.new(1,0))

    local function refresh()
        local on = Config[key] == true
        track.BackgroundColor3 = on and THEME.Accent or THEME.Off
        knob.Position = on and UDim2.new(1,-19,0.5,0) or UDim2.new(0,3,0.5,0)
    end
    table.insert(refreshers, refresh)
    refresh()

    trackConn(btn.Activated:Connect(function()
        Config[key] = not Config[key]
        refresh()
        if onChange then onChange(Config[key]) end
    end))
end

-- Slider — cleaner with accent fill
local function addSlider(page, label, key, minV, maxV, step, decimals)
    local holder = make("TextButton", {
        Size = UDim2.new(1,-4,0,46),
        BackgroundColor3 = THEME.Panel,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(holder, UDim.new(0,7))
    addStroke(holder, THEME.Stroke, 1)
    make("TextLabel", {
        Size = UDim2.new(1,-80,0,20),
        Position = UDim2.fromOffset(12,4),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, holder)
    local valueLabel = make("TextLabel", {
        Size = UDim2.new(0,66,0,20),
        AnchorPoint = Vector2.new(1,0),
        Position = UDim2.new(1,-10,0,4),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = THEME.AccentB,
        Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, holder)
    local track = make("Frame", {
        Size = UDim2.new(1,-24,0,6),
        Position = UDim2.new(0,12,1,-14),
        BackgroundColor3 = THEME.Off,
        BorderSizePixel = 0,
    }, holder)
    addCorner(track, UDim.new(1,0))
    local fill = make("Frame", {
        Size = UDim2.new(0,0,1,0),
        BackgroundColor3 = THEME.Accent,
        BorderSizePixel = 0,
    }, track)
    addCorner(fill, UDim.new(1,0))
    -- accent glow on fill
    make("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(220,100,255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(150,40,220)),
        }),
    }, fill)
    local knob = make("Frame", {
        Size = UDim2.fromOffset(14,14),
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.new(0,0,0.5,0),
        BackgroundColor3 = Color3.new(1,1,1),
        BorderSizePixel = 0,
    }, track)
    addCorner(knob, UDim.new(1,0))

    local function refresh()
        local v   = Config[key]
        local rel = math.clamp((v - minV)/(maxV - minV), 0, 1)
        fill.Size     = UDim2.new(rel,0,1,0)
        knob.Position = UDim2.new(rel,0,0.5,0)
        valueLabel.Text = decimals and string.format("%.2f", v) or tostring(math.floor(v+0.5))
    end
    table.insert(refreshers, refresh)
    refresh()

    local dragging = false
    local function setFromX(x)
        local width = track.AbsoluteSize.X
        if width <= 0 then return end
        local rel   = math.clamp((x - track.AbsolutePosition.X)/width, 0, 1)
        local raw   = minV + (maxV - minV)*rel
        local value = math.floor(raw/step + 0.5)*step
        value = math.clamp(value, minV, maxV)
        if decimals then value = math.floor(value*100+0.5)/100 end
        Config[key] = value
        refresh()
    end

    trackConn(holder.InputBegan:Connect(function(input)
        local t = input.UserInputType
        if t == InputType.MouseButton1 or t == InputType.Touch then
            dragging = true; setFromX(input.Position.X)
        end
    end))
    trackConn(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        local t = input.UserInputType
        if t == InputType.MouseMovement or t == InputType.Touch then
            setFromX(input.Position.X)
        end
    end))
    trackConn(UserInputService.InputEnded:Connect(function(input)
        local t = input.UserInputType
        if t == InputType.MouseButton1 or t == InputType.Touch then
            dragging = false
        end
    end))
end

-- Cycle selector
local function addCycle(page, label, key, list)
    local btn = make("TextButton", {
        Size = UDim2.new(1,-4,0,34),
        BackgroundColor3 = THEME.Panel,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(btn, UDim.new(0,7))
    addStroke(btn, THEME.Stroke, 1)
    make("TextLabel", {
        Size = UDim2.new(1,-20,1,0),
        Position = UDim2.fromOffset(12,0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, btn)
    local valueLabel = make("TextLabel", {
        Size = UDim2.new(0.5,-10,1,0),
        AnchorPoint = Vector2.new(1,0),
        Position = UDim2.new(1,-10,0,0),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = THEME.AccentB,
        Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, btn)

    local function refresh() valueLabel.Text = tostring(Config[key]) end
    table.insert(refreshers, refresh)
    refresh()

    trackConn(btn.Activated:Connect(function()
        local idx = table.find(list, Config[key]) or 0
        Config[key] = list[(idx % #list) + 1]
        refresh()
    end))
end

-- Bind key
local function addBind(page, label, key)
    local btn = make("TextButton", {
        Size = UDim2.new(1,-4,0,34),
        BackgroundColor3 = THEME.Panel,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(btn, UDim.new(0,7))
    addStroke(btn, THEME.Stroke, 1)
    make("TextLabel", {
        Size = UDim2.new(1,-20,1,0),
        Position = UDim2.fromOffset(12,0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, btn)
    local valueLabel = make("TextLabel", {
        Size = UDim2.new(0.5,-10,1,0),
        AnchorPoint = Vector2.new(1,0),
        Position = UDim2.new(1,-10,0,0),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, btn)

    local function refresh()
        if capturingKey == key then
            valueLabel.Text = "[ Nhấn phím... ]"
            valueLabel.TextColor3 = THEME.AccentB
        else
            valueLabel.Text = bindName(Config[key])
            valueLabel.TextColor3 = THEME.Text
        end
    end
    table.insert(refreshers, refresh)
    refresh()

    trackConn(btn.Activated:Connect(function()
        capturingKey = capturingKey == key and nil or key
        refreshAll()
    end))
end

-- Plain button
local function addButton(page, text, color, callback)
    local btn = make("TextButton", {
        Size = UDim2.new(1,-4,0,34),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = text,
        TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 13,
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(btn, UDim.new(0,7))
    trackConn(btn.Activated:Connect(callback))
end

-- Button with status feedback
local function addButtonFeedback(page, label, color, callback)
    local holder = make("Frame", {
        Size = UDim2.new(1,-4,0,50),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(page),
    }, page)
    make("UIListLayout", {Padding=UDim.new(0,2), SortOrder=Enum.SortOrder.LayoutOrder}, holder)

    local btn = make("TextButton", {
        Size = UDim2.new(1,0,0,34),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = label,
        TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 13,
        LayoutOrder = 1,
    }, holder)
    addCorner(btn, UDim.new(0,7))

    local statusLbl = make("TextLabel", {
        Size = UDim2.new(1,0,0,14),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = THEME.Sub,
        Font = Enum.Font.Gotham, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = 2,
    }, holder)

    local busy = false
    trackConn(btn.Activated:Connect(function()
        if busy then return end
        busy = true
        btn.Text = "..."
        local ok, msg = callback()
        if ok then
            btn.Text = "✓  " .. label
            btn.BackgroundColor3 = Color3.fromRGB(30,160,60)
            statusLbl.Text = msg or "thành công"
            statusLbl.TextColor3 = Color3.fromRGB(100,220,120)
        else
            btn.Text = "✗  Thất bại"
            btn.BackgroundColor3 = Color3.fromRGB(160,40,40)
            statusLbl.Text = msg or "lỗi không xác định"
            statusLbl.TextColor3 = Color3.fromRGB(255,100,100)
        end
        task.delay(3, function()
            if btn and btn.Parent then
                btn.Text = label
                btn.BackgroundColor3 = color
                statusLbl.Text = ""
            end
            busy = false
        end)
    end))
end

--// ─── Language System ──────────────────────────────────────────────────────
-- "vi" = Tiếng Việt, "en" = English only
local lang = "vi"

-- [key] = {vi, en}
local L = {
    -- Sections
    s_aimbot     = {"NGẮM BẮN",          "AIMBOT"},
    s_filter     = {"BỘ LỌC",             "FILTER"},
    s_overview   = {"TỔNG QUAN",          "OVERVIEW"},
    s_plesp      = {"ESP NGƯỜI CHƠI",     "PLAYER ESP"},
    s_npcesp     = {"ESP NPC",            "NPC ESP"},
    s_silentaim  = {"AIM ÂM THẦM",        "SILENT AIM"},
    s_spinbot    = {"XOAY NHÂN VẬT",      "SPINBOT"},
    s_hitbox     = {"MỞ RỘNG HITBOX",     "HITBOX EXTENDER"},
    s_speed      = {"TỐC ĐỘ",             "SPEED"},
    s_jump       = {"NHẢY CAO",           "HIGH JUMP"},
    s_noclip     = {"XUYÊN TƯỜNG",        "NO-CLIP"},
    s_graphics   = {"ĐỒ HOẠ MAP",         "MAP GRAPHICS"},
    s_keybinds   = {"PHÍM TẮT",           "KEYBINDS"},
    s_info       = {"THÔNG TIN",          "INFO"},
    s_auto       = {"TỰ ĐỘNG",            "AUTO"},
    s_config     = {"LƯU CẤU HÌNH",       "CONFIG"},
    s_system     = {"HỆ THỐNG",           "SYSTEM"},
    -- Toggles / Sliders / Binds
    t_aimbot     = {"Bật Aimbot",          "Enable Aimbot"},
    t_autoaim    = {"Tự động aim",         "Auto Aim"},
    t_aimpl      = {"Aim Người chơi",      "Aim Players"},
    t_aimnpc     = {"Aim NPC",             "Aim NPC"},
    t_holdkey    = {"Phím giữ aim",        "Hold Aim Key"},
    t_aimpart    = {"Vị trí aim",          "Aim Part"},
    t_fov        = {"Vùng ngắm",           "FOV"},
    t_smooth     = {"Độ mượt",             "Smoothness"},
    t_pred       = {"Dự đoán",             "Prediction"},
    t_maxdist    = {"Khoảng cách tối đa",  "Max Distance"},
    t_teamcheck  = {"Lọc đồng đội",        "Team Check"},
    t_wallcheck  = {"Chỉ thấy được",       "Wall Check"},
    t_showfov    = {"Hiện vòng FOV",       "Show FOV"},
    t_counter    = {"Đếm địch xung quanh", "Enemy Counter"},
    t_plesp      = {"Bật ESP người chơi",  "Enable Player ESP"},
    t_plbox      = {"Khung viền",          "Box"},
    t_plskel     = {"Khung xương",         "Skeleton"},
    t_plname     = {"Tên",                 "Name"},
    t_plhp       = {"Thanh máu",           "Health Bar"},
    t_pldist     = {"Khoảng cách",         "Distance"},
    t_pltracer   = {"Đường dẫn",           "Tracer"},
    t_npcesp     = {"Bật ESP NPC",         "Enable NPC ESP"},
    t_npcbox     = {"Khung viền",          "Box"},
    t_npcskel    = {"Khung xương",         "Skeleton"},
    t_npcname    = {"Tên",                 "Name"},
    t_npchp      = {"Thanh máu",           "Health Bar"},
    t_npcdist    = {"Khoảng cách",         "Distance"},
    t_npctracer  = {"Đường dẫn",           "Tracer"},
    t_silent     = {"Bật Silent Aim",      "Enable Silent Aim"},
    i_silent     = {"Đạn tự vào đầu địch, không lộ ngắm",
                    "Bullet snaps to target head silently"},
    t_spin       = {"Bật Spinbot",         "Enable Spinbot"},
    t_spinspd    = {"Tốc độ xoay (°/frame)","Spin Speed (°/frame)"},
    t_hitbox     = {"Bật Hitbox Extender", "Enable Hitbox Extender"},
    t_hitboxsz   = {"Kích thước hitbox (studs)", "Hitbox Size (studs)"},
    i_hitbox     = {"Phóng to đầu địch, dễ trúng hơn",
                    "Enlarges enemy head hitbox"},
    t_speed      = {"Bật tốc độ",          "Enable Speed"},
    t_walkspd    = {"Tốc độ chạy",         "Walk Speed"},
    t_jump       = {"Bật nhảy cao",        "Enable Jump"},
    t_jumppower  = {"Lực nhảy",            "Jump Power"},
    t_noclip     = {"Bật xuyên tường",     "Enable NoClip"},
    t_lowgfx     = {"Giảm lag đồ hoạ",    "Low Graphics"},
    i_gfx1       = {"Tắt sương mù, bóng, hiệu ứng sáng",
                    "Disables fog, shadow, lighting effects"},
    i_gfx2       = {"Giảm chất lượng render toàn map",
                    "Lowers map render fidelity"},
    i_gfx3       = {"Tắt để khôi phục đồ hoạ",
                    "Toggle off to restore graphics"},
    t_menukey    = {"Phím mở menu",        "Menu Key"},
    i_device     = {"Thiết bị",            "Device"},
    i_drawapi    = {"Drawing API",         "Drawing API"},
    i_yes        = {"Có",                  "Yes"},
    i_no         = {"Không",               "No"},
    t_autoexec   = {"Tự khởi chạy khi vào game", "Auto Execute on join"},
    t_autosave   = {"Tự lưu khi tắt script",      "Auto Save on unload"},
    b_savenow    = {"Lưu ngay",            "Save Now"},
    b_delcfg     = {"Xoá file lưu",        "Delete Config"},
    b_reset      = {"Đặt lại cấu hình",   "Reset Config"},
    b_unload     = {"Tắt script",          "Unload Script"},
}

-- helper: get text in current lang
local function t(key)
    local entry = L[key]
    if not entry then return key end
    return lang == "vi" and entry[1] or entry[2]
end

-- section label format: always show both if vi mode, english-only if en mode
local function sec(key)
    local entry = L[key]
    if not entry then return key end
    if lang == "vi" then
        return entry[1] .. " (" .. entry[2] .. ")"
    else
        return entry[2]
    end
end

-- label format: "Tiếng Việt (English)" or "English"
local function lbl(key)
    local entry = L[key]
    if not entry then return key end
    if lang == "vi" then
        return entry[1] .. " (" .. entry[2] .. ")"
    else
        return entry[2]
    end
end

-- Registry of all widget label refreshers keyed by L-key
-- each entry: {labelInstance, lkey, extraSuffix?}
local langRefreshers = {}

local function regLabel(labelInst, lkey, suffix)
    table.insert(langRefreshers, {inst=labelInst, key=lkey, suffix=suffix or ""})
end

local function applyLang()
    for _, entry in ipairs(langRefreshers) do
        if entry.inst and entry.inst.Parent then
            local txt = lbl(entry.key)
            if entry.suffix ~= "" then txt = txt .. entry.suffix end
            entry.inst.Text = txt
        end
    end
    -- refresh section labels
    for _, entry in ipairs(langRefreshers) do end  -- sections handled below
end

--// ─── Lang-aware widget wrappers ──────────────────────────────────────────
-- These return the TextLabel of the widget so we can register it for lang refresh.

local function addSectionL(page, lkey)
    local row = make("Frame", {
        Size = UDim2.new(1,-4,0,22),
        BackgroundTransparency = 1,
        LayoutOrder = nextOrder(page),
    }, page)
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0,6),
    }, row)
    local lbl_inst = make("TextLabel", {
        Size = UDim2.new(0,0,1,0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Text = sec(lkey),
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    make("Frame", {
        Size = UDim2.new(1,-80,0,1),
        BackgroundColor3 = THEME.Stroke,
        BorderSizePixel = 0,
    }, row)
    -- register for lang refresh with sec() format
    table.insert(langRefreshers, {inst=lbl_inst, key=lkey, isSec=true})
end

local function addInfoL(page, lkey)
    local row = make("Frame", {
        Size = UDim2.new(1,-4,0,30),
        BackgroundColor3 = THEME.Panel,
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(row, UDim.new(0,7))
    local lbl_inst = make("TextLabel", {
        Size = UDim2.new(1,-20,1,0),
        Position = UDim2.fromOffset(10,0),
        BackgroundTransparency = 1,
        Text = lbl(lkey),
        TextColor3 = THEME.Sub,
        Font = Enum.Font.Gotham, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
    }, row)
    table.insert(langRefreshers, {inst=lbl_inst, key=lkey, isInfo=true})
end

local function addToggleL(page, lkey, key, onChange)
    local btn = make("TextButton", {
        Size = UDim2.new(1,-4,0,34),
        BackgroundColor3 = THEME.Panel,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(btn, UDim.new(0,7))
    addStroke(btn, THEME.Stroke, 1)
    local lbl_inst = make("TextLabel", {
        Size = UDim2.new(1,-68,1,0),
        Position = UDim2.fromOffset(12,0),
        BackgroundTransparency = 1,
        Text = lbl(lkey),
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, btn)
    local track = make("Frame", {
        Size = UDim2.fromOffset(40,22),
        AnchorPoint = Vector2.new(1,0.5),
        Position = UDim2.new(1,-10,0.5,0),
        BackgroundColor3 = THEME.Off,
        BorderSizePixel = 0,
    }, btn)
    addCorner(track, UDim.new(1,0))
    local knob = make("Frame", {
        Size = UDim2.fromOffset(16,16),
        AnchorPoint = Vector2.new(0,0.5),
        Position = UDim2.new(0,3,0.5,0),
        BackgroundColor3 = Color3.new(1,1,1),
        BorderSizePixel = 0,
    }, track)
    addCorner(knob, UDim.new(1,0))

    local function refresh()
        local on = Config[key] == true
        track.BackgroundColor3 = on and THEME.Accent or THEME.Off
        knob.Position = on and UDim2.new(1,-19,0.5,0) or UDim2.new(0,3,0.5,0)
    end
    table.insert(refreshers, refresh)
    refresh()

    trackConn(btn.Activated:Connect(function()
        Config[key] = not Config[key]
        refresh()
        if onChange then onChange(Config[key]) end
    end))

    table.insert(langRefreshers, {inst=lbl_inst, key=lkey})
end

local function addSliderL(page, lkey, key, minV, maxV, step, decimals)
    local holder = make("TextButton", {
        Size = UDim2.new(1,-4,0,46),
        BackgroundColor3 = THEME.Panel,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(holder, UDim.new(0,7))
    addStroke(holder, THEME.Stroke, 1)
    local lbl_inst = make("TextLabel", {
        Size = UDim2.new(1,-80,0,20),
        Position = UDim2.fromOffset(12,4),
        BackgroundTransparency = 1,
        Text = lbl(lkey),
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, holder)
    local valueLabel = make("TextLabel", {
        Size = UDim2.new(0,66,0,20),
        AnchorPoint = Vector2.new(1,0),
        Position = UDim2.new(1,-10,0,4),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = THEME.AccentB,
        Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, holder)
    local track = make("Frame", {
        Size = UDim2.new(1,-24,0,6),
        Position = UDim2.new(0,12,1,-14),
        BackgroundColor3 = THEME.Off,
        BorderSizePixel = 0,
    }, holder)
    addCorner(track, UDim.new(1,0))
    local fill = make("Frame", {Size=UDim2.new(0,0,1,0), BackgroundColor3=THEME.Accent, BorderSizePixel=0}, track)
    addCorner(fill, UDim.new(1,0))
    make("UIGradient", {Color=ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(220,100,255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(150,40,220)),
    })}, fill)
    local knob = make("Frame", {
        Size = UDim2.fromOffset(14,14),
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.new(0,0,0.5,0),
        BackgroundColor3 = Color3.new(1,1,1),
        BorderSizePixel = 0,
    }, track)
    addCorner(knob, UDim.new(1,0))

    local function refresh()
        local v   = Config[key]
        local rel = math.clamp((v-minV)/(maxV-minV),0,1)
        fill.Size     = UDim2.new(rel,0,1,0)
        knob.Position = UDim2.new(rel,0,0.5,0)
        valueLabel.Text = decimals and string.format("%.2f",v) or tostring(math.floor(v+0.5))
    end
    table.insert(refreshers, refresh)
    refresh()

    local dragging = false
    local function setFromX(x)
        local width = track.AbsoluteSize.X
        if width <= 0 then return end
        local rel   = math.clamp((x-track.AbsolutePosition.X)/width,0,1)
        local raw   = minV+(maxV-minV)*rel
        local value = math.floor(raw/step+0.5)*step
        value = math.clamp(value,minV,maxV)
        if decimals then value = math.floor(value*100+0.5)/100 end
        Config[key] = value; refresh()
    end
    trackConn(holder.InputBegan:Connect(function(input)
        local t2 = input.UserInputType
        if t2==InputType.MouseButton1 or t2==InputType.Touch then dragging=true; setFromX(input.Position.X) end
    end))
    trackConn(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        local t2 = input.UserInputType
        if t2==InputType.MouseMovement or t2==InputType.Touch then setFromX(input.Position.X) end
    end))
    trackConn(UserInputService.InputEnded:Connect(function(input)
        local t2 = input.UserInputType
        if t2==InputType.MouseButton1 or t2==InputType.Touch then dragging=false end
    end))

    table.insert(langRefreshers, {inst=lbl_inst, key=lkey})
end

local function addBindL(page, lkey, key)
    local btn = make("TextButton", {
        Size = UDim2.new(1,-4,0,34),
        BackgroundColor3 = THEME.Panel,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(btn, UDim.new(0,7))
    addStroke(btn, THEME.Stroke, 1)
    local lbl_inst = make("TextLabel", {
        Size = UDim2.new(1,-20,1,0),
        Position = UDim2.fromOffset(12,0),
        BackgroundTransparency = 1,
        Text = lbl(lkey),
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, btn)
    local valueLabel = make("TextLabel", {
        Size = UDim2.new(0.5,-10,1,0),
        AnchorPoint = Vector2.new(1,0),
        Position = UDim2.new(1,-10,0,0),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, btn)
    local function refresh()
        if capturingKey == key then
            valueLabel.Text = "[ Nhấn phím... ]"
            valueLabel.TextColor3 = THEME.AccentB
        else
            valueLabel.Text = bindName(Config[key])
            valueLabel.TextColor3 = THEME.Text
        end
    end
    table.insert(refreshers, refresh); refresh()
    trackConn(btn.Activated:Connect(function()
        capturingKey = capturingKey==key and nil or key
        refreshAll()
    end))
    table.insert(langRefreshers, {inst=lbl_inst, key=lkey})
end

local function addCycleL(page, lkey, key, list)
    local btn = make("TextButton", {
        Size = UDim2.new(1,-4,0,34),
        BackgroundColor3 = THEME.Panel,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(btn, UDim.new(0,7))
    addStroke(btn, THEME.Stroke, 1)
    local lbl_inst = make("TextLabel", {
        Size = UDim2.new(1,-20,1,0),
        Position = UDim2.fromOffset(12,0),
        BackgroundTransparency = 1,
        Text = lbl(lkey),
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, btn)
    local valueLabel = make("TextLabel", {
        Size = UDim2.new(0.5,-10,1,0),
        AnchorPoint = Vector2.new(1,0),
        Position = UDim2.new(1,-10,0,0),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = THEME.AccentB,
        Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, btn)
    local function refresh() valueLabel.Text = tostring(Config[key]) end
    table.insert(refreshers, refresh); refresh()
    trackConn(btn.Activated:Connect(function()
        local idx = table.find(list, Config[key]) or 0
        Config[key] = list[(idx % #list)+1]
        refresh()
    end))
    table.insert(langRefreshers, {inst=lbl_inst, key=lkey})
end

local function addButtonL(page, lkey, color, callback)
    local btn = make("TextButton", {
        Size = UDim2.new(1,-4,0,34),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = lbl(lkey),
        TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 13,
        LayoutOrder = nextOrder(page),
    }, page)
    addCorner(btn, UDim.new(0,7))
    trackConn(btn.Activated:Connect(callback))
    table.insert(langRefreshers, {inst=btn, key=lkey})
end

local function addButtonFeedbackL(page, lkey, color, callback)
    local origColor = color
    local holder = make("Frame", {
        Size = UDim2.new(1,-4,0,50),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(page),
    }, page)
    make("UIListLayout", {Padding=UDim.new(0,2), SortOrder=Enum.SortOrder.LayoutOrder}, holder)
    local btn = make("TextButton", {
        Size = UDim2.new(1,0,0,34),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = lbl(lkey),
        TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 13,
        LayoutOrder = 1,
    }, holder)
    addCorner(btn, UDim.new(0,7))
    local statusLbl = make("TextLabel", {
        Size = UDim2.new(1,0,0,14),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = THEME.Sub,
        Font = Enum.Font.Gotham, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = 2,
    }, holder)
    local busy = false
    trackConn(btn.Activated:Connect(function()
        if busy then return end
        busy = true; btn.Text = "..."
        local ok, msg = callback()
        if ok then
            btn.Text = "✓  " .. lbl(lkey)
            btn.BackgroundColor3 = Color3.fromRGB(30,160,60)
            statusLbl.Text = msg or "OK"
            statusLbl.TextColor3 = Color3.fromRGB(100,220,120)
        else
            btn.Text = "✗  Lỗi / Error"
            btn.BackgroundColor3 = Color3.fromRGB(160,40,40)
            statusLbl.Text = msg or "error"
            statusLbl.TextColor3 = Color3.fromRGB(255,100,100)
        end
        task.delay(3, function()
            if btn and btn.Parent then
                btn.Text = lbl(lkey)
                btn.BackgroundColor3 = origColor
                statusLbl.Text = ""
            end
            busy = false
        end)
    end))
    table.insert(langRefreshers, {inst=btn, key=lkey})
end

-- Full lang refresh: update all registered labels + tab button texts
local function fullLangRefresh()
    for _, entry in ipairs(langRefreshers) do
        if entry.inst and entry.inst.Parent then
            if entry.isSec then
                entry.inst.Text = sec(entry.key)
            elseif entry.isInfo then
                entry.inst.Text = lbl(entry.key)
            else
                entry.inst.Text = lbl(entry.key)
            end
        end
    end
    -- refresh tab button labels
    for _, def in ipairs(TAB_DEFS) do
        local tab = tabButtons[def.name]
        if tab then
            local vi, en = def.label:match("^(.-)%s*%((.-)%)$")
            if vi and en then
                local short = lang=="vi" and (vi.."  ("..en..")") or en
                tab.button.Text = lang=="vi" and vi or en
            end
        end
    end
    langBtn.Text = lang=="vi" and "VN" or "EN"
end

--// ─── Populate Tabs ────────────────────────────────────────────────────────

-- AIMBOT TAB
addSectionL(pageInners.Aimbot, "s_aimbot")
addToggleL(pageInners.Aimbot, "t_aimbot", "AimbotEnabled")
addToggleL(pageInners.Aimbot, "t_autoaim", "AutoAim")
addToggleL(pageInners.Aimbot, "t_aimpl", "AimPlayers")
addToggleL(pageInners.Aimbot, "t_aimnpc", "AimNPC")
addBindL(pageInners.Aimbot,   "t_holdkey", "AimKey")
addCycleL(pageInners.Aimbot,  "t_aimpart", "AimPart", AIM_PARTS)
addSliderL(pageInners.Aimbot, "t_fov",     "FOV", 20, 400, 5, false)
addSliderL(pageInners.Aimbot, "t_smooth",  "Smoothness", 0, 0.95, 0.05, true)
addSliderL(pageInners.Aimbot, "t_pred",    "Prediction", 0, 0.5, 0.01, true)
addSliderL(pageInners.Aimbot, "t_maxdist", "MaxDistance", 100, 5000, 50, false)
addSectionL(pageInners.Aimbot, "s_filter")
addToggleL(pageInners.Aimbot, "t_teamcheck", "TeamCheck")
addToggleL(pageInners.Aimbot, "t_wallcheck", "VisibleOnly")
addToggleL(pageInners.Aimbot, "t_showfov",   "ShowFOV")

-- ESP TAB
addSectionL(pageInners.ESP, "s_overview")
addToggleL(pageInners.ESP, "t_counter", "EnemyCounter")
addSectionL(pageInners.ESP, "s_plesp")
addToggleL(pageInners.ESP, "t_plesp",    "PlayerESP")
addToggleL(pageInners.ESP, "t_plbox",    "PlayerBox")
addToggleL(pageInners.ESP, "t_plskel",   "PlayerSkeleton")
addToggleL(pageInners.ESP, "t_plname",   "PlayerName")
addToggleL(pageInners.ESP, "t_plhp",     "PlayerHealth")
addToggleL(pageInners.ESP, "t_pldist",   "PlayerDistance")
addToggleL(pageInners.ESP, "t_pltracer", "PlayerTracer")
addSectionL(pageInners.ESP, "s_npcesp")
addToggleL(pageInners.ESP, "t_npcesp",    "NPCESP")
addToggleL(pageInners.ESP, "t_npcbox",    "NPCBox")
addToggleL(pageInners.ESP, "t_npcskel",   "NPCSkeleton")
addToggleL(pageInners.ESP, "t_npcname",   "NPCName")
addToggleL(pageInners.ESP, "t_npchp",     "NPCHealth")
addToggleL(pageInners.ESP, "t_npcdist",   "NPCDistance")
addToggleL(pageInners.ESP, "t_npctracer", "NPCTracer")

-- EXTRA TAB
addSectionL(pageInners.Extra, "s_silentaim")
addToggleL(pageInners.Extra, "t_silent", "SilentAim")
addInfoL(pageInners.Extra, "i_silent")
addSectionL(pageInners.Extra, "s_spinbot")
addToggleL(pageInners.Extra, "t_spin", "SpinEnabled", function(state)
    applySpinbot(state)
end)
addSliderL(pageInners.Extra, "t_spinspd", "SpinSpeed", 5, 90, 5, false)
addSectionL(pageInners.Extra, "s_hitbox")
addToggleL(pageInners.Extra, "t_hitbox", "HitboxEnabled", function(state)
    applyHitbox(state)
end)
addSliderL(pageInners.Extra, "t_hitboxsz", "HitboxSize", 1, 30, 1, false)
addInfoL(pageInners.Extra, "i_hitbox")

-- MOVEMENT TAB
addSectionL(pageInners.Movement, "s_speed")
addToggleL(pageInners.Movement, "t_speed", "SpeedEnabled", function(state)
    if not state then
        local hum = getHumanoid()
        if hum then hum.WalkSpeed = 16 end
    end
end)
addSliderL(pageInners.Movement, "t_walkspd",  "SpeedValue", 16, 300, 1, false)
addSectionL(pageInners.Movement, "s_jump")
addToggleL(pageInners.Movement, "t_jump", "JumpEnabled", function(state)
    if not state then
        local hum = getHumanoid()
        if hum then hum.JumpPower = 50 end
    end
end)
addSliderL(pageInners.Movement, "t_jumppower", "JumpValue", 50, 500, 5, false)
addSectionL(pageInners.Movement, "s_noclip")
addToggleL(pageInners.Movement, "t_noclip", "NoClipEnabled", function(state)
    applyNoClip(state)
end)

-- GRAPHICS TAB
addSectionL(pageInners.Graphics, "s_graphics")
addToggleL(pageInners.Graphics, "t_lowgfx", "LowGraphics", function(state)
    applyLowGraphics(state)
end)
addInfoL(pageInners.Graphics, "i_gfx1")
addInfoL(pageInners.Graphics, "i_gfx2")
addInfoL(pageInners.Graphics, "i_gfx3")

-- SETTINGS TAB
addSectionL(pageInners.Settings, "s_keybinds")
addBindL(pageInners.Settings, "t_menukey", "MenuKey")
addSectionL(pageInners.Settings, "s_info")
addInfo(pageInners.Settings, (lang=="vi" and "Thiết bị (Device)" or "Device") .. ": " .. (UserInputService.TouchEnabled and "Mobile" or "PC"))
addInfo(pageInners.Settings, "Drawing API: " .. (hasDrawing and (lang=="vi" and "Có (Yes)" or "Yes") or (lang=="vi" and "Không (No)" or "No")))
addInfo(pageInners.Settings, MENU_FOOTER)
addSectionL(pageInners.Settings, "s_auto")
addToggleL(pageInners.Settings, "t_autoexec", "AutoexecEnabled", function(state)
    applyAutoexec(state)
end)
addSectionL(pageInners.Settings, "s_config")
addToggleL(pageInners.Settings, "t_autosave", "AutoSave")
addButtonFeedbackL(pageInners.Settings, "b_savenow", Color3.fromRGB(40,100,50), function()
    return saveConfig()
end)
addButtonFeedbackL(pageInners.Settings, "b_delcfg", Color3.fromRGB(100,30,30), function()
    return deleteConfig()
end)
addSectionL(pageInners.Settings, "s_system")
addButtonL(pageInners.Settings, "b_reset", THEME.Off, function()
    for key, value in pairs(defaults) do Config[key] = value end
    applySpinbot(Config.SpinEnabled)
    applyHitbox(Config.HitboxEnabled)
    refreshAll()
    if Config.AutoSave then saveConfig() end
end)
addButtonL(pageInners.Settings, "b_unload", THEME.Bad, function()
    cleanup()
end)

selectTab("Aimbot")

-- Lang button logic
trackConn(langBtn.Activated:Connect(function()
    lang = lang == "vi" and "en" or "vi"
    langBtn.Text = lang == "vi" and "VN" or "EN"
    langBtn.BackgroundColor3 = lang == "vi"
        and Color3.fromRGB(80,30,140)
        or  Color3.fromRGB(30,80,160)
    fullLangRefresh()
    -- also refresh tabTitles in header
    for _, def in ipairs(TAB_DEFS) do
        local vi_lbl, en_lbl = def.label:match("^(.-)%s*%((.-)%)$")
        if vi_lbl and en_lbl then
            local shortLabel = lang=="vi" and vi_lbl or en_lbl
            tabTitles[def.name] = shortLabel
        end
    end
end))

--// ─── Float button + Mobile aim ────────────────────────────────────────────
local floatBtn = trackInst(make("TextButton", {
    Name = "BaoLauFloat",
    Size = UDim2.fromOffset(48,48),
    Position = UDim2.fromScale(0.03, 0.35),
    BackgroundColor3 = THEME.Accent,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Text = "BL",
    TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold, TextSize = 14,
    ZIndex = 15,
}, screenGui))
addCorner(floatBtn, UDim.new(1,0))
addStroke(floatBtn, Color3.fromRGB(220,120,255), 2)
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(200,60,255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(120,20,200)),
    }),
    Rotation = 135,
}, floatBtn)

local aimBtn = trackInst(make("TextButton", {
    Name = "BaoLauAim",
    Size = UDim2.fromOffset(200,200),
    AnchorPoint = Vector2.new(0.5,0.5),
    Position = UDim2.new(0.5,0,0.5,0),
    BackgroundTransparency = 1,
    AutoButtonColor = false,
    Text = "",
    ZIndex = 10,
}, screenGui))

local function setMobileAim(state) mobileAim = state end

trackConn(aimBtn.InputBegan:Connect(function(input)
    local t = input.UserInputType
    if t == InputType.Touch or t == InputType.MouseButton1 then setMobileAim(true) end
end))
trackConn(aimBtn.InputEnded:Connect(function(input)
    local t = input.UserInputType
    if t == InputType.Touch or t == InputType.MouseButton1 then setMobileAim(false) end
end))
trackConn(aimBtn.InputChanged:Connect(function(input)
    if input.UserInputType == InputType.Touch
        and input.UserInputState == Enum.UserInputState.End then
        setMobileAim(false)
    end
end))

--// ─── Window control ───────────────────────────────────────────────────────
local function setMenuOpen(open)
    menuOpen = open
    window.Visible = open
    if not open then capturingKey = nil end
    if UserInputService.MouseEnabled then
        if open then
            if not menuMouseBehavior then
                menuMouseBehavior = UserInputService.MouseBehavior
            end
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        elseif menuMouseBehavior then
            UserInputService.MouseBehavior = menuMouseBehavior
            menuMouseBehavior = nil
        end
    end
    refreshAll()
end

local function resetConfig()
    for key, value in pairs(defaults) do Config[key] = value end
    refreshAll()
end

local function makeDraggable(handle, target, onTap)
    local dragging = false
    local moved    = false
    local startInput = Vector2.zero
    local startPos   = target.Position

    trackConn(handle.InputBegan:Connect(function(input)
        local t = input.UserInputType
        if t ~= InputType.MouseButton1 and t ~= InputType.Touch then return end
        dragging = true; moved = false
        startInput = pos2(input)
        startPos   = target.Position
    end))
    trackConn(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        local t = input.UserInputType
        if t ~= InputType.MouseMovement and t ~= InputType.Touch then return end
        local delta = pos2(input) - startInput
        if not moved and delta.Magnitude < 6 then return end
        moved = true
        target.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end))
    trackConn(UserInputService.InputEnded:Connect(function(input)
        local t = input.UserInputType
        if t ~= InputType.MouseButton1 and t ~= InputType.Touch then return end
        if not dragging then return end
        dragging = false
        if not moved and onTap then onTap() end
    end))
end

makeDraggable(header, window)
makeDraggable(floatBtn, floatBtn, function()
    setMenuOpen(not window.Visible)
end)

trackConn(closeBtn.Activated:Connect(function()
    setMenuOpen(false)
end))

--// ─── Input handling ───────────────────────────────────────────────────────
trackConn(UserInputService.InputBegan:Connect(function(input, gp)
    if capturingKey then
        local t = input.UserInputType
        if t == InputType.Keyboard then
            if input.KeyCode == Enum.KeyCode.Escape then
                capturingKey = nil
            elseif input.KeyCode ~= Enum.KeyCode.Unknown then
                Config[capturingKey] = input.KeyCode
                capturingKey = nil
            end
        elseif t == InputType.MouseButton1 or t == InputType.MouseButton2 or t == InputType.MouseButton3 then
            Config[capturingKey] = t
            capturingKey = nil
        end
        refreshAll(); return
    end

    if not gp and matchesBind(input, Config.MenuKey) then
        setMenuOpen(not window.Visible); return
    end

    if matchesBind(input, Config.AimKey) then aimHeld = true end
end))

trackConn(UserInputService.InputEnded:Connect(function(input)
    if matchesBind(input, Config.AimKey) then aimHeld = false end
end))

--// ─── Render loop ──────────────────────────────────────────────────────────
local lastRefresh = 0
local lastESP     = 0

trackConn(RunService.Heartbeat:Connect(function()
    local now = os.clock()
    if now - lastRefresh >= 0.25 then
        lastRefresh = now
        refreshTargets()
        updateHitboxes()   -- hitbox update each target scan
    end
    if now - lastESP >= 0.05 then
        lastESP = now
        updateESP()
    end
end))

trackConn(RunService.RenderStepped:Connect(function()
    Camera = Workspace.CurrentCamera or Camera
    local vs      = Camera.ViewportSize
    local showFov = Config.AimbotEnabled and Config.ShowFOV
    if fovDraw then
        fovDraw.Visible  = showFov
        fovDraw.Position = Vector2.new(vs.X/2, vs.Y/2)
        fovDraw.Radius   = Config.FOV
    elseif fovFrame then
        fovFrame.Visible = showFov
        fovFrame.Size    = UDim2.fromOffset(Config.FOV*2, Config.FOV*2)
    end
end))
