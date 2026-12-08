--[[
    DA HOOD // OPERATOR
    silent aim / aimlock / kill aura / hitbox / ESP / gun mods
    movement / farm / server tools / target list / whitelist
    auto block / damage numbers / anti kick / anti fling
    toggle key: RIGHT SHIFT
]]

if getgenv().DHOP_LOADED then
    pcall(function() if getgenv().DHOP_Unload then getgenv().DHOP_Unload() end end)
end
getgenv().DHOP_LOADED = true

local cloneref = cloneref or function(o) return o end
local Players         = cloneref(game:GetService("Players"))
local RunService      = cloneref(game:GetService("RunService"))
local UIS             = cloneref(game:GetService("UserInputService"))
local VIM             = cloneref(game:GetService("VirtualInputManager"))
local Lighting        = cloneref(game:GetService("Lighting"))
local StarterGui      = cloneref(game:GetService("StarterGui"))
local CoreGui         = cloneref(game:GetService("CoreGui"))
local HttpService     = cloneref(game:GetService("HttpService"))
local TeleportService = cloneref(game:GetService("TeleportService"))
local lp = Players.LocalPlayer

local Cfg = {
    -- combat
    silentAim = false, silentAimFov = 250, aimPart = "Head", wallCheck = false, prediction = 0,
    aimlock = false, aimFov = 250, smooth = 40,
    killAura = false, killAuraRange = 14, killAuraTp = true, autoPunch = false,
    hitbox = false, hitboxSize = 6,
    godmode = false, antiFling = true, antiVoid = true, antiRagdoll = true, autoBlock = false,
    -- visuals
    esp = false, espBox = true, espName = true, espHealth = true, espDist = true,
    espTracer = true, espSkel = true, espTool = true,
    fullbright = false, nofog = false, damageNumbers = true,
    -- movement
    speed = false, speedValue = 30, jump = false, jumpValue = 80,
    infJump = false, fly = false, flySpeed = 60, noclip = false, clickTp = false, invisible = false,
    -- gun
    noRecoil = false, noSpread = false, infAmmo = false, autoReload = false, rapidFire = false,
    -- misc
    autoPickup = false, antiAfk = true, antiKick = true, priority = "Nearest",
    -- tp / gear
    weaponFilter = "Any", autoArmor = false, autoGun = false, safeOnSpawn = false,
}

local Running = true
local Conns = {}
local function bind(sig, fn)
    local c = sig:Connect(fn)
    table.insert(Conns, c)
    return c
end

local function notify(text)
    pcall(function()
        StarterGui:SetCore("SendNotification", { Title = "DHOP", Text = text, Duration = 4 })
    end)
end

local function getChar() return lp.Character end
local function getHum()
    local c = lp.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function getRoot()
    local c = lp.Character
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart
end
local function alive(plr)
    local c = plr.Character
    if not c then return false end
    local h = c:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end
local function rootOf(plr)
    local c = plr.Character
    return c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
end
local function partOf(plr, name)
    local c = plr.Character
    if not c then return nil end
    return c:FindFirstChild(name) or c:FindFirstChild("HumanoidRootPart")
end

local rp = RaycastParams.new()
pcall(function() rp.FilterType = Enum.RaycastFilterType.Exclude end)
if rp.FilterType ~= Enum.RaycastFilterType.Exclude then
    pcall(function() rp.FilterType = Enum.RaycastFilterType.Blacklist end)
end

local function visible(part)
    if not part then return false end
    local cam = workspace.CurrentCamera
    if not cam then return false end
    pcall(function() rp.FilterDescendantsInstances = { lp.Character } end)
    local hit = workspace:Raycast(cam.CFrame.Position, part.Position - cam.CFrame.Position, rp)
    return hit == nil or hit.Instance:IsDescendantOf(part.Parent)
end

-- ===== WHITELIST =====
local Whitelist = { enabled = false, ids = {}, friends = {}, loading = false }

local function isWhitelisted(plr)
    if not Whitelist.enabled or not plr then return false end
    if plr == lp then return true end
    return Whitelist.ids[plr.UserId] == true or Whitelist.friends[plr.UserId] == true
end

local function toggleWhitelist(plr)
    if not plr then return end
    if Whitelist.ids[plr.UserId] then
        Whitelist.ids[plr.UserId] = nil
    else
        Whitelist.ids[plr.UserId] = true
    end
end

local function loadFriends()
    if Whitelist.loading then return end
    Whitelist.loading = true
    task.spawn(function()
        local ok = pcall(function()
            local pages = Players:GetFriendsAsync(lp.UserId)
            while true do
                for _, item in ipairs(pages:GetCurrentPage()) do
                    Whitelist.friends[item.Id] = true
                end
                if pages.IsFinished then break end
                pages:AdvanceToNextPageAsync()
            end
        end)
        Whitelist.loading = false
        notify(ok and "friends whitelisted" or "friend fetch failed")
    end)
end

local mouse = lp:GetMouse()

-- ===== TARGET SELECTION =====
local function pickTarget(fov, partName)
    local cam = workspace.CurrentCamera
    if not cam then return nil end
    local mp = UIS:GetMouseLocation()
    local best, bestD = nil, fov
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp and alive(p) and not isWhitelisted(p) then
            local part = partOf(p, partName)
            if part then
                local sp, on = cam:WorldToViewportPoint(part.Position)
                if on then
                    local d = (Vector2.new(sp.X, sp.Y + 36) - mp).Magnitude
                    if d < bestD then
                        if not Cfg.wallCheck or visible(part) then
                            best, bestD = p, d
                        end
                    end
                end
            end
        end
    end
    return best
end

local function pickNearest(range)
    local root = getRoot()
    if not root then return nil end
    local best, bestScore = nil, math.huge
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= lp and alive(plr) and not isWhitelisted(plr) then
            local r = rootOf(plr)
            if r then
                local d = (r.Position - root.Position).Magnitude
                if d <= range then
                    local score = d
                    if Cfg.priority == "Lowest HP" then
                        local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
                        score = hum and hum.Health or 1e9
                    elseif Cfg.priority == "Threat" then
                        local char = plr.Character
                        local tool = char and char:FindFirstChildOfClass("Tool")
                        local hum = char and char:FindFirstChildOfClass("Humanoid")
                        if tool then score -= 1000 end
                        if hum then
                            local st = hum:GetState()
                            if st == Enum.HumanoidStateType.Physics or st == Enum.HumanoidStateType.Ragdoll then
                                score += 500
                            end
                        end
                    end
                    if score < bestScore then best, bestScore = plr, score end
                end
            end
        end
    end
    return best
end

-- ===== METATABLE HOOKS =====
local nc = newcclosure or function(f) return f end
local mt, oldIndex, oldNamecall
if getrawmetatable and setreadonly and hookmetamethod then
    mt = getrawmetatable(game)
    oldIndex = mt.__index
    oldNamecall = mt.__namecall
    setreadonly(mt, false)
    mt.__index = nc(function(self, key)
        if Cfg.silentAim and self == mouse and (key == "Hit" or key == "Target") then
            local t = pickTarget(Cfg.silentAimFov, Cfg.aimPart)
            if t then
                local part = partOf(t, Cfg.aimPart)
                if part then
                    local pos = part.Position + part.AssemblyLinearVelocity * (Cfg.prediction / 1000)
                    if key == "Hit" then return CFrame.new(pos) end
                    if key == "Target" then return part end
                end
            end
        end
        return oldIndex(self, key)
    end)
    mt.__namecall = nc(function(self, ...)
        local method = getnamecallmethod and getnamecallmethod() or nil
        if method == "Kick" and self == lp and Cfg.antiKick then
            return nil
        end
        return oldNamecall(self, ...)
    end)
    setreadonly(mt, true)
end

local function aimlockStep()
    if not Cfg.aimlock then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local t = pickTarget(Cfg.aimFov, Cfg.aimPart)
    if not t then return end
    local part = partOf(t, Cfg.aimPart)
    if not part then return end
    local goal = CFrame.lookAt(cam.CFrame.Position, part.Position)
    local alpha = 1 - math.clamp(Cfg.smooth / 100, 0, 1)
    cam.CFrame = cam.CFrame:Lerp(goal, alpha)
end

local function swing()
    local char = getChar()
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if tool then
        pcall(function() tool:Activate() end)
        return
    end
    if mouse1click then pcall(mouse1click) end
end

-- ===== AUTO BLOCK =====
local blockHeld = false
local function setBlockState(on)
    if blockHeld == on then return end
    blockHeld = on
    pcall(function() VIM:SendKeyEvent(on, Enum.KeyCode.F, false, game) end)
end

local function autoBlockStep()
    if not Cfg.autoBlock then
        if blockHeld then setBlockState(false) end
        return
    end
    local root = getRoot()
    if not root then return end
    local threat = false
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= lp and alive(plr) and not isWhitelisted(plr) then
            local char = plr.Character
            local r = char and char:FindFirstChild("HumanoidRootPart")
            if r then
                local toMe = root.Position - r.Position
                local dist = toMe.Magnitude
                if dist < 10 and dist > 0.5 then
                    local facing = r.CFrame.LookVector:Dot(toMe.Unit)
                    local tool = char:FindFirstChildOfClass("Tool")
                    if facing > 0.35 and tool then
                        threat = true
                        break
                    end
                end
            end
        end
    end
    setBlockState(threat)
end

-- ===== DAMAGE NUMBERS =====
local function showDamage(char, amount)
    local head = char and char:FindFirstChild("Head")
    if not head then return end
    local bb = Instance.new("BillboardGui")
    bb.Adornee = head
    bb.Size = UDim2.fromOffset(80, 30)
    bb.AlwaysOnTop = true
    bb.StudsOffset = Vector3.new(math.random(-2, 2), 3, 0)
    bb.Parent = head
    local txt = Instance.new("TextLabel", bb)
    txt.Size = UDim2.fromScale(1, 1)
    txt.BackgroundTransparency = 1
    txt.Text = "-" .. tostring(math.floor(amount))
    txt.TextColor3 = Color3.fromRGB(255, 70, 70)
    txt.TextStrokeTransparency = 0
    txt.TextSize = 18
    txt.Font = Enum.Font.GothamBold
    task.spawn(function()
        local t0 = os.clock()
        while bb.Parent and os.clock() - t0 < 0.7 do
            bb.StudsOffset += Vector3.new(0, 0.08, 0)
            txt.TextTransparency = math.min(txt.TextTransparency + 0.03, 1)
            txt.TextStrokeTransparency = math.min(txt.TextStrokeTransparency + 0.03, 1)
            task.wait(0.03)
        end
        bb:Destroy()
    end)
end

local damageTrack = {}
local function hookCharForDamage(plr)
    local char = plr.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or damageTrack[plr] == hum then return end
    damageTrack[plr] = hum
    local last = hum.Health
    hum.HealthChanged:Connect(function(hp)
        if not Cfg.damageNumbers then last = hp; return end
        local dmg = last - hp
        last = hp
        if dmg > 0.5 and hp > 0 then showDamage(char, dmg) end
    end)
end

for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= lp then hookCharForDamage(plr) end
end
bind(Players.PlayerAdded, function(plr)
    plr.CharacterAdded:Connect(function()
        task.wait(1)
        hookCharForDamage(plr)
    end)
end)

-- ===== KILL AURA =====
local function killauraStep()
    if not Cfg.killAura then return end
    local root = getRoot()
    if not root then return end
    local target = pickNearest(Cfg.killAuraRange + 4)
    if not target then return end
    local tr = rootOf(target)
    if not tr then return end
    if Cfg.killAuraTp and (tr.Position - root.Position).Magnitude > 5 then
        local dir = root.Position - tr.Position
        if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, 1) end
        root.CFrame = CFrame.lookAt(tr.Position + dir.Unit * 3, tr.Position)
    end
    if (tr.Position - root.Position).Magnitude <= Cfg.killAuraRange + 4 then
        swing()
    end
end

-- ===== HITBOX =====
local hitboxCache = {}
local function hitboxStep()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= lp and plr.Character then
            local root = plr.Character:FindFirstChild("HumanoidRootPart")
            if root then
                if Cfg.hitbox then
                    if not hitboxCache[plr] then hitboxCache[plr] = root.Size end
                    root.Size = Vector3.new(Cfg.hitboxSize, Cfg.hitboxSize, Cfg.hitboxSize)
                elseif hitboxCache[plr] then
                    root.Size = hitboxCache[plr]
                    hitboxCache[plr] = nil
                end
            end
        end
    end
end

-- ===== MOVEMENT =====
local flyBV, flyBG
local function flyStep()
    local root = getRoot()
    if not root then return end
    if not Cfg.fly then
        if flyBV then flyBV:Destroy(); flyBV = nil end
        if flyBG then flyBG:Destroy(); flyBG = nil end
        return
    end
    if not flyBV then
        flyBV = Instance.new("BodyVelocity")
        flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        flyBV.Parent = root
        flyBG = Instance.new("BodyGyro")
        flyBG.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
        flyBG.P = 1000
        flyBG.Parent = root
    end
    local cam = workspace.CurrentCamera
    local move = Vector3.zero
    if UIS:IsKeyDown(Enum.KeyCode.W) then move += cam.CFrame.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.S) then move -= cam.CFrame.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.A) then move -= cam.CFrame.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.D) then move += cam.CFrame.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.new(0, 1, 0) end
    if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.new(0, 1, 0) end
    flyBV.Velocity = move.Magnitude > 0 and move.Unit * Cfg.flySpeed or Vector3.zero
    flyBG.CFrame = cam.CFrame
end

local function moveStep()
    local char, hum, root = getChar(), getHum(), getRoot()
    if hum then
        if Cfg.speed then hum.WalkSpeed = Cfg.speedValue end
        if Cfg.jump then hum.JumpPower = Cfg.jumpValue end
        if Cfg.godmode then hum.Health = hum.MaxHealth end
        if Cfg.antiRagdoll then hum.PlatformStand = false end
    end
    if Cfg.noclip and char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
        end
    end
    if Cfg.antiVoid and root and root.Position.Y < -40 then
        root.CFrame = CFrame.new(root.Position.X, 120, root.Position.Z)
    end
    if Cfg.antiFling and root and not Cfg.fly then
        local v = root.AssemblyLinearVelocity
        if v.Magnitude > 120 then root.AssemblyLinearVelocity = v.Unit * 40 end
    end
    if Cfg.invisible and char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.Transparency = 1 end
        end
    end
end

-- ===== GUN =====
local lastReload, lastClick = 0, 0
local function gunStep()
    if Cfg.infAmmo then
        local char = getChar()
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool then
            for _, v in ipairs(tool:GetDescendants()) do
                if v:IsA("IntValue") then
                    local n = v.Name:lower()
                    if n:find("ammo") or n:find("clip") then v.Value = 999 end
                end
            end
        end
    end
    if Cfg.autoReload and os.clock() - lastReload > 1 then
        lastReload = os.clock()
        pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.R, false, game) end)
        task.delay(0.05, function()
            pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.R, false, game) end)
        end)
    end
    if Cfg.rapidFire and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
        if os.clock() - lastClick > 0.045 then
            lastClick = os.clock()
            if mouse1click then pcall(mouse1click) end
        end
    end
end

-- ===== LIGHTING =====
local lightingBackup
local function applyVisuals()
    if Cfg.fullbright then
        if not lightingBackup then
            lightingBackup = {
                Brightness = Lighting.Brightness,
                ClockTime = Lighting.ClockTime,
                Ambient = Lighting.Ambient,
                OutdoorAmbient = Lighting.OutdoorAmbient,
                GlobalShadows = Lighting.GlobalShadows,
            }
        end
        Lighting.Brightness = 3
        Lighting.ClockTime = 12
        Lighting.Ambient = Color3.fromRGB(255, 255, 255)
        Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
        Lighting.GlobalShadows = false
    elseif lightingBackup then
        for k, v in pairs(lightingBackup) do Lighting[k] = v end
        lightingBackup = nil
    end
    if Cfg.nofog then
        Lighting.FogEnd = 1e6
        Lighting.FogStart = 0
    end
end

-- ===== FARM =====
local lastPickup = 0
local function pickupStep()
    if not Cfg.autoPickup then return end
    if os.clock() - lastPickup < 0.6 then return end
    lastPickup = os.clock()
    local root = getRoot()
    if not root or not firetouchinterest then return end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local n = obj.Name:lower()
            if n:find("cash") or n:find("money") or n:find("drop") then
                if (obj.Position - root.Position).Magnitude < 250 then
                    pcall(function()
                        firetouchinterest(root, obj, 0)
                        firetouchinterest(root, obj, 1)
                    end)
                end
            end
        end
    end
end

-- ===== SERVER TOOLS =====
local function bringAll()
    local root = getRoot()
    if not root then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= lp then
            local r = rootOf(plr)
            if r then
                pcall(function()
                    r.CFrame = root.CFrame + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
                end)
            end
        end
    end
end

local killAllActive = false
local function killAll()
    if killAllActive then return end
    killAllActive = true
    task.spawn(function()
        local t0 = os.clock()
        while os.clock() - t0 < 6 and Running do
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= lp and alive(plr) then
                    local root, tr = getRoot(), rootOf(plr)
                    if root and tr then
                        root.CFrame = CFrame.lookAt(tr.Position + Vector3.new(0, 0, 2.5), tr.Position)
                        swing()
                    end
                end
                task.wait(0.05)
            end
        end
        killAllActive = false
    end)
end

local function httpGet(url)
    local fn = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
    if not fn then return nil end
    local ok, res = pcall(fn, { Url = url, Method = "GET" })
    return ok and res and res.Body or nil
end

local function serverHop()
    local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?limit=100"
    local body = httpGet(url)
    if not body then notify("http unavailable"); return end
    local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not ok or not data or not data.data then notify("hop failed"); return end
    local list = {}
    for _, s in ipairs(data.data) do
        if s.playing < s.maxPlayers and s.id ~= game.JobId then
            table.insert(list, s.id)
        end
    end
    if #list == 0 then notify("no servers"); return end
    TeleportService:TeleportToPlaceInstance(game.PlaceId, list[math.random(#list)], lp)
end

-- ===== TELEPORT / GEAR =====
local LocationPresets = {
    { name = "Bank", keys = { "bank" } },
    { name = "Gun Shop", keys = { "gun shop", "gunshop", "gun store", "gunstore", "armory", "armoury" } },
    { name = "Armor", keys = { "armor", "armour", "vest", "kevlar" } },
    { name = "Safe Zone", keys = { "safe zone", "safezone", "safe" } },
    { name = "Uphill", keys = { "uphill" } },
    { name = "Downhill", keys = { "downhill" } },
    { name = "School", keys = { "school" } },
    { name = "Gas Station", keys = { "gas station", "gasstation", "gas" } },
    { name = "Park", keys = { "park" } },
}

local SafeSpot = nil

local function instPos(inst)
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Model") then
        local okp2, pivot = pcall(function() return inst:GetPivot() end)
        if okp2 then return pivot.Position end
    end
    if inst:IsA("Attachment") then return inst.WorldPosition end
    return nil
end

local function tpTo(inst)
    local root = getRoot()
    if not root then return false end
    local pos = instPos(inst)
    if not pos then return false end
    root.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
    root.AssemblyLinearVelocity = Vector3.zero
    return true
end

local function tpToCF(cf)
    local root = getRoot()
    if not root then return end
    root.CFrame = cf
    root.AssemblyLinearVelocity = Vector3.zero
end

local function isPlayerCharacterPart(inst)
    local model = inst:FindFirstAncestorOfClass("Model")
    return model ~= nil and Players:GetPlayerFromCharacter(model) ~= nil
end

local function findNamed(keywords, source)
    local found = {}
    for _, d in ipairs((source or workspace):GetDescendants()) do
        if (d:IsA("BasePart") or d:IsA("Model")) and not isPlayerCharacterPart(d) then
            if not d:FindFirstAncestorOfClass("Tool") then
                local n = d.Name:lower()
                for _, kw in ipairs(keywords) do
                    if n:find(kw, 1, true) then
                        table.insert(found, d)
                        break
                    end
                end
            end
        end
    end
    return found
end

local function nearestNamed(keywords, source)
    local root = getRoot()
    if not root then return nil end
    local best, bestD = nil, math.huge
    for _, d in ipairs(findNamed(keywords, source)) do
        local p = instPos(d)
        if p then
            local dist = (p - root.Position).Magnitude
            if dist < bestD then best, bestD = d, dist end
        end
    end
    return best
end

local function interactWith(inst)
    if not inst then return end
    local list = inst:GetDescendants()
    table.insert(list, 1, inst)
    local root = getRoot()
    for _, d in ipairs(list) do
        if d:IsA("BasePart") and firetouchinterest and root then
            pcall(function()
                firetouchinterest(root, d, 0)
                firetouchinterest(root, d, 1)
            end)
        end
        if d:IsA("ProximityPrompt") and fireproximityprompt then
            pcall(fireproximityprompt, d)
        end
        if d:IsA("ClickDetector") and fireclickdetector then
            pcall(fireclickdetector, d)
        end
    end
end

local grabbed = {}
local function grab(keywords)
    local hit = nearestNamed(keywords)
    if not hit then return false end
    if grabbed[hit] and os.clock() - grabbed[hit] < 8 then return false end
    grabbed[hit] = os.clock()
    tpTo(hit)
    task.wait(0.12)
    interactWith(hit)
    return true
end

local function gunKeywords()
    if Cfg.weaponFilter ~= "Any" then return { Cfg.weaponFilter:lower() } end
    return { "gun", "weapon", "ak47", "ak-47", "glock", "shotgun", "uzi", "sniper", "revolver", "m4", "smg", "pistol" }
end

local armorKeys = { "armor", "armour", "vest", "kevlar" }

local function gearUp()
    local armorOk = grab(armorKeys)
    task.wait(0.2)
    local gunOk = grab(gunKeywords())
    notify("gear: " .. (armorOk and "armor" or "-") .. " / " .. (gunOk and Cfg.weaponFilter or "-"))
end

local lastGear = 0
local function autoGearStep()
    if not (Cfg.autoArmor or Cfg.autoGun) then return end
    if os.clock() - lastGear < 1.5 then return end
    lastGear = os.clock()
    if Cfg.autoArmor then grab(armorKeys) end
    if Cfg.autoGun then grab(gunKeywords()) end
end

local function saveSafeSpot()
    local root = getRoot()
    if not root then return end
    SafeSpot = root.CFrame
    notify("safe spot saved")
end

local function goSafeSpot()
    if SafeSpot then
        tpToCF(SafeSpot)
        notify("safe spot")
        return
    end
    local sp = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
    if sp then
        tpTo(sp)
        notify("spawn")
    else
        notify("no safe spot saved")
    end
end

bind(lp.CharacterAdded, function()
    task.wait(2)
    if Cfg.safeOnSpawn and SafeSpot then tpToCF(SafeSpot) end
end)

-- ===== TARGET SYSTEM =====
local Target = {
    locked = nil, autoKill = false, autoStomp = false,
    orbit = false, spectate = false, orbitAngle = 0,
}

local function moveToTarget(plr, offset)
    local myRoot, tr = getRoot(), rootOf(plr)
    if not myRoot or not tr then return false end
    myRoot.CFrame = CFrame.lookAt(tr.Position + (offset or Vector3.new(0, 0, 3)), tr.Position)
    return true
end

local function killStep(plr)
    if not plr or not alive(plr) then return end
    local myRoot, tr = getRoot(), rootOf(plr)
    if not myRoot or not tr then return end
    if (tr.Position - myRoot.Position).Magnitude > 6 then moveToTarget(plr) end
    swing()
end

local killing = false
local function killPlayer(plr, duration)
    if killing or not alive(plr) then return end
    killing = true
    task.spawn(function()
        local t0 = os.clock()
        while Running and alive(plr) and os.clock() - t0 < (duration or 10) do
            killStep(plr)
            task.wait(0.05)
        end
        killing = false
    end)
end

local stomping = false
local function stompPlayer(plr, duration)
    if stomping or not alive(plr) then return end
    stomping = true
    task.spawn(function()
        local t0 = os.clock()
        while Running and alive(plr) and os.clock() - t0 < (duration or 8) do
            local myRoot, tr = getRoot(), rootOf(plr)
            if myRoot and tr then
                myRoot.CFrame = CFrame.new(tr.Position + Vector3.new(0, 11, 0))
                myRoot.AssemblyLinearVelocity = Vector3.new(0, -400, 0)
            end
            task.wait(0.08)
        end
        stomping = false
    end)
end

local function bringPlayer(plr)
    local myRoot, tr = getRoot(), rootOf(plr)
    if not myRoot or not tr then return end
    pcall(function() tr.CFrame = myRoot.CFrame * CFrame.new(0, 0, -3.5) end)
end

local function freezePlayer(plr, secs)
    local r = rootOf(plr)
    if not r then return end
    pcall(function() r.Anchored = true end)
    task.delay(secs or 3, function()
        if r and r.Parent then pcall(function() r.Anchored = false end) end
    end)
end

local function flingPlayer(plr)
    local r = rootOf(plr)
    if not r then return end
    pcall(function()
        r.AssemblyLinearVelocity = Vector3.new(math.random(-600, 600), 900, math.random(-600, 600))
        r.AssemblyAngularVelocity = Vector3.new(math.random(-120, 120), math.random(-120, 120), math.random(-120, 120))
    end)
end

local function targetStep(dt)
    local t = Target.locked
    if Target.spectate then
        local cam = workspace.CurrentCamera
        local hum = t and t.Character and t.Character:FindFirstChildOfClass("Humanoid")
        if cam and hum and cam.CameraSubject ~= hum then cam.CameraSubject = hum end
    end
    if not (t and alive(t)) or isWhitelisted(t) then return end
    if Target.orbit then
        local myRoot, tr = getRoot(), rootOf(t)
        if myRoot and tr then
            Target.orbitAngle += (dt or 0.016) * 2.2
            myRoot.CFrame = CFrame.lookAt(
                tr.Position + Vector3.new(math.cos(Target.orbitAngle) * 4, 0, math.sin(Target.orbitAngle) * 4),
                tr.Position
            )
            swing()
        end
        return
    end
    if Target.autoStomp then
        local myRoot, tr = getRoot(), rootOf(t)
        if myRoot and tr then
            myRoot.CFrame = CFrame.new(tr.Position + Vector3.new(0, 10, 0))
            myRoot.AssemblyLinearVelocity = Vector3.new(0, -350, 0)
        end
    elseif Target.autoKill then
        killStep(t)
    end
end

-- ===== ESP =====
local hasDrawing = Drawing ~= nil
local espData = {}

local function mkDraw(class)
    if not hasDrawing then return nil end
    local ok, obj = pcall(function() return Drawing.new(class) end)
    return ok and obj or nil
end

local function hideEsp(d)
    local keys = { "box", "hpBg", "hp", "name", "dist", "tool", "tracer" }
    for _, k in ipairs(keys) do
        if d[k] then d[k].Visible = false end
    end
    for _, l in ipairs(d.bones) do l.Visible = false end
end

local function createEspFor()
    if not hasDrawing then return nil end
    local d = {
        box = mkDraw("Square"),
        hpBg = mkDraw("Square"),
        hp = mkDraw("Square"),
        name = mkDraw("Text"),
        dist = mkDraw("Text"),
        tool = mkDraw("Text"),
        tracer = mkDraw("Line"),
        bones = {},
    }
    for i = 1, 6 do d.bones[i] = mkDraw("Line") end
    d.box.Thickness = 1
    d.hpBg.Filled = true
    d.hp.Filled = true
    d.name.Center = true
    d.name.Size = 13
    d.name.Outline = true
    d.dist.Center = true
    d.dist.Size = 12
    d.dist.Outline = true
    d.tool.Center = true
    d.tool.Size = 12
    d.tool.Outline = true
    d.tracer.Thickness = 1
    return d
end

local bonePairsR6 = {
    { "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
    { "Torso", "Left Leg" }, { "Torso", "Right Leg" }, { "Head", "Torso" },
}
local bonePairsR15 = {
    { "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
    { "UpperTorso", "LeftUpperArm" }, { "UpperTorso", "RightUpperArm" },
    { "LowerTorso", "LeftUpperLeg" }, { "LowerTorso", "RightUpperLeg" },
}

local function espStep()
    if not hasDrawing then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local vp = cam.ViewportSize
    local seen = {}

    if Cfg.esp then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= lp and alive(plr) then
                local char = plr.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                local head = char and char:FindFirstChild("Head")
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if root and head and hum then
                    seen[plr] = true
                    local d = espData[plr]
                    if not d then
                        d = createEspFor()
                        espData[plr] = d
                    end
                    if d then
                        local sTop, on1 = cam:WorldToViewportPoint(head.Position + Vector3.new(0, 0.6, 0))
                        local sBot, on2 = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 2.8, 0))
                        if on1 and on2 then
                            local h = math.abs(sBot.Y - sTop.Y)
                            local w = h * 0.55
                            local x = sBot.X - w / 2
                            local y = math.min(sTop.Y, sBot.Y)
                            local col = visible(root) and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(255, 70, 70)
                            if Whitelist.ids[plr.UserId] then
                                col = Color3.fromRGB(255, 200, 90)
                            end

                            d.box.Visible = Cfg.espBox
                            d.box.Size = Vector2.new(w, h)
                            d.box.Position = Vector2.new(x, y)
                            d.box.Color = col

                            local frac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
                            d.hpBg.Visible = Cfg.espHealth
                            d.hpBg.Size = Vector2.new(3, h)
                            d.hpBg.Position = Vector2.new(x - 6, y)
                            d.hpBg.Color = Color3.fromRGB(25, 25, 25)
                            d.hp.Visible = Cfg.espHealth
                            d.hp.Size = Vector2.new(3, h * frac)
                            d.hp.Position = Vector2.new(x - 6, y + h * (1 - frac))
                            d.hp.Color = Color3.fromRGB(60, 220, 90)

                            d.name.Visible = Cfg.espName
                            d.name.Text = plr.DisplayName ~= plr.Name and (plr.DisplayName .. " @" .. plr.Name) or plr.Name
                            d.name.Position = Vector2.new(x + w / 2, y - 17)
                            d.name.Color = Color3.fromRGB(240, 240, 250)

                            d.dist.Visible = Cfg.espDist
                            d.dist.Text = string.format("%d studs", math.floor((root.Position - cam.CFrame.Position).Magnitude))
                            d.dist.Position = Vector2.new(x + w / 2, y + h + 2)
                            d.dist.Color = Color3.fromRGB(200, 200, 210)

                            local tool = char:FindFirstChildOfClass("Tool")
                            d.tool.Visible = Cfg.espTool and tool ~= nil
                            if tool then
                                d.tool.Text = tool.Name
                                d.tool.Position = Vector2.new(x + w / 2, y + h + 16)
                                d.tool.Color = Color3.fromRGB(255, 200, 90)
                            end

                            d.tracer.Visible = Cfg.espTracer
                            d.tracer.From = Vector2.new(vp.X / 2, vp.Y)
                            d.tracer.To = Vector2.new(x + w / 2, y + h)
                            d.tracer.Color = col

                            local pairsList = char:FindFirstChild("Torso") and bonePairsR6 or bonePairsR15
                            for i, pair in ipairs(pairsList) do
                                local line = d.bones[i]
                                local a, b = char:FindFirstChild(pair[1]), char:FindFirstChild(pair[2])
                                if Cfg.espSkel and a and b then
                                    local pa, onA = cam:WorldToViewportPoint(a.Position)
                                    local pb, onB = cam:WorldToViewportPoint(b.Position)
                                    line.Visible = onA and onB
                                    line.From = Vector2.new(pa.X, pa.Y)
                                    line.To = Vector2.new(pb.X, pb.Y)
                                    line.Color = col
                                else
                                    line.Visible = false
                                end
                            end
                        else
                            hideEsp(d)
                        end
                    end
                end
            end
        end
    end

    for plr, d in pairs(espData) do
        if not Cfg.esp or not seen[plr] then hideEsp(d) end
    end
end

local fovCircle
if hasDrawing then fovCircle = mkDraw("Circle") end

local function fovStep()
    if not fovCircle then return end
    local show = Cfg.silentAim or Cfg.aimlock
    fovCircle.Visible = show
    if show then
        fovCircle.Position = UIS:GetMouseLocation()
        fovCircle.Radius = Cfg.aimlock and Cfg.aimFov or Cfg.silentAimFov
        fovCircle.Thickness = 1
        fovCircle.Color = Color3.fromRGB(255, 45, 85)
        fovCircle.Filled = false
    end
end

-- ===== GUI CORE =====
local Accent = Color3.fromRGB(255, 45, 85)
local Panel  = Color3.fromRGB(20, 20, 26)
local TextC  = Color3.fromRGB(235, 235, 245)
local SubC   = Color3.fromRGB(140, 140, 155)

local function newInst(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end

local function corner(o, r)
    newInst("UICorner", { CornerRadius = UDim.new(0, r or 5) }, o)
end

local guiParent
if gethui then
    local okh, h = pcall(gethui)
    if okh and h then guiParent = h end
end
if not guiParent then
    local okc = pcall(function() CoreGui:GetChildren() end)
    guiParent = okc and CoreGui or lp:WaitForChild("PlayerGui")
end

local gui = newInst("ScreenGui", {
    Name = "DHOP_UI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local okp = pcall(function() gui.Parent = guiParent end)
if not okp then gui.Parent = lp:WaitForChild("PlayerGui") end

local main = newInst("Frame", {
    Size = UDim2.fromOffset(560, 410),
    Position = UDim2.new(0.5, -280, 0.5, -205),
    BackgroundColor3 = Color3.fromRGB(12, 12, 16),
    BorderSizePixel = 0,
}, gui)
corner(main, 8)
newInst("UIStroke", { Color = Color3.fromRGB(45, 45, 58), Thickness = 1 }, main)

local titleBar = newInst("Frame", {
    Size = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = Panel,
    BorderSizePixel = 0,
}, main)
corner(titleBar, 8)

newInst("TextLabel", {
    Size = UDim2.new(1, -80, 1, 0),
    Position = UDim2.fromOffset(12, 0),
    BackgroundTransparency = 1,
    Text = "DA HOOD // OPERATOR",
    TextColor3 = TextC,
    TextSize = 14,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, titleBar)

local closeBtn = newInst("TextButton", {
    Size = UDim2.fromOffset(24, 24),
    Position = UDim2.new(1, -32, 0, 5),
    BackgroundColor3 = Accent,
    BackgroundTransparency = 0.2,
    Text = "x",
    TextColor3 = TextC,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
}, titleBar)
corner(closeBtn, 5)
closeBtn.MouseButton1Click:Connect(function() gui.Enabled = false end)

local sidebar = newInst("Frame", {
    Size = UDim2.new(0, 120, 1, -42),
    Position = UDim2.fromOffset(8, 42),
    BackgroundColor3 = Color3.fromRGB(16, 16, 21),
    BorderSizePixel = 0,
}, main)
corner(sidebar, 6)
newInst("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, sidebar)
newInst("UIPadding", {
    PaddingTop = UDim.new(0, 6),
    PaddingLeft = UDim.new(0, 6),
    PaddingRight = UDim.new(0, 6),
}, sidebar)

local content = newInst("Frame", {
    Size = UDim2.new(1, -136, 1, -50),
    Position = UDim2.fromOffset(136, 42),
    BackgroundTransparency = 1,
}, main)

local Pages, TabButtons = {}, {}
local firstTab = true

local function makeTab(name)
    local btn = newInst("TextButton", {
        Size = UDim2.new(1, 0, 0, 27),
        BackgroundColor3 = Panel,
        BackgroundTransparency = 0.5,
        Text = name,
        TextColor3 = SubC,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        AutoButtonColor = false,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, sidebar)
    corner(btn, 5)

    local page = newInst("ScrollingFrame", {
        Size = UDim2.new(1, -4, 1, -4),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Accent,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, content)
    newInst("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, page)

    Pages[name] = page
    TabButtons[name] = btn

    btn.MouseButton1Click:Connect(function()
        for n, p in pairs(Pages) do p.Visible = (n == name) end
        for n, b in pairs(TabButtons) do
            b.BackgroundTransparency = (n == name) and 0.15 or 0.5
            b.TextColor3 = (n == name) and TextC or SubC
        end
    end)

    if firstTab then
        firstTab = false
        page.Visible = true
        btn.BackgroundTransparency = 0.15
        btn.TextColor3 = TextC
    end
    return page
end

local function addToggle(page, name, default, cb)
    local row = newInst("TextButton", {
        Size = UDim2.new(1, 0, 0, 27),
        BackgroundColor3 = Panel,
        BackgroundTransparency = 0.35,
        AutoButtonColor = false,
        Text = "",
    }, page)
    corner(row, 5)
    newInst("TextLabel", {
        Size = UDim2.new(1, -50, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = TextC,
        TextSize = 12,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local sw = newInst("Frame", {
        Size = UDim2.fromOffset(30, 15),
        Position = UDim2.new(1, -40, 0.5, -7.5),
        BackgroundColor3 = default and Accent or Color3.fromRGB(60, 60, 70),
    }, row)
    corner(sw, 8)
    local knob = newInst("Frame", {
        Size = UDim2.fromOffset(11, 11),
        Position = default and UDim2.new(1, -13, 0, 2) or UDim2.fromOffset(2, 2),
        BackgroundColor3 = Color3.new(1, 1, 1),
    }, sw)
    corner(knob, 6)
    local state = default
    local function render()
        sw.BackgroundColor3 = state and Accent or Color3.fromRGB(60, 60, 70)
        knob.Position = state and UDim2.new(1, -13, 0, 2) or UDim2.fromOffset(2, 2)
    end
    local function set(v)
        state = v
        render()
        if cb then task.spawn(cb, v) end
    end
    row.MouseButton1Click:Connect(function() set(not state) end)
    render()
    if cb then task.spawn(cb, state) end
    return set
end

local function addSlider(page, name, min, max, default, cb)
    local row = newInst("Frame", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Panel,
        BackgroundTransparency = 0.35,
    }, page)
    corner(row, 5)
    newInst("TextLabel", {
        Size = UDim2.new(1, -70, 0, 18),
        Position = UDim2.fromOffset(10, 2),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = TextC,
        TextSize = 12,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local valLabel = newInst("TextLabel", {
        Size = UDim2.fromOffset(60, 18),
        Position = UDim2.new(1, -70, 0, 2),
        BackgroundTransparency = 1,
        Text = tostring(default),
        TextColor3 = Accent,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)
    local track = newInst("Frame", {
        Size = UDim2.new(1, -20, 0, 4),
        Position = UDim2.new(0, 10, 0, 26),
        BackgroundColor3 = Color3.fromRGB(45, 45, 58),
        BorderSizePixel = 0,
    }, row)
    corner(track, 2)
    local fill = newInst("Frame", {
        Size = UDim2.fromScale((default - min) / (max - min), 1),
        BackgroundColor3 = Accent,
        BorderSizePixel = 0,
    }, track)
    corner(fill, 2)

    local drag = false
    local function setFromX(x)
        local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        local val = math.floor(min + (max - min) * rel + 0.5)
        valLabel.Text = tostring(val)
        fill.Size = UDim2.fromScale(rel, 1)
        if cb then cb(val) end
    end
    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            drag = true
            setFromX(input.Position.X)
        end
    end)
    row.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            drag = true
            setFromX(input.Position.X)
        end
    end)
    bind(UIS.InputChanged, function(input)
        if drag and input.UserInputType == Enum.UserInputType.MouseMovement then
            setFromX(input.Position.X)
        end
    end)
    bind(UIS.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
    end)
    if cb then task.spawn(cb, default) end
end

local function addCycle(page, name, options, defaultIdx, cb)
    local idx = defaultIdx
    local row = newInst("TextButton", {
        Size = UDim2.new(1, 0, 0, 27),
        BackgroundColor3 = Panel,
        BackgroundTransparency = 0.35,
        AutoButtonColor = false,
        Text = "",
    }, page)
    corner(row, 5)
    newInst("TextLabel", {
        Size = UDim2.new(0.5, 0, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = TextC,
        TextSize = 12,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local valLabel = newInst("TextLabel", {
        Size = UDim2.new(0.5, -14, 1, 0),
        Position = UDim2.new(0.5, 0, 0, 0),
        BackgroundTransparency = 1,
        Text = options[idx],
        TextColor3 = Accent,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)
    row.MouseButton1Click:Connect(function()
        idx = idx % #options + 1
        valLabel.Text = options[idx]
        if cb then task.spawn(cb, options[idx]) end
    end)
    if cb then task.spawn(cb, options[idx]) end
end

local function addButton(page, name, cb)
    local btn = newInst("TextButton", {
        Size = UDim2.new(1, 0, 0, 27),
        BackgroundColor3 = Accent,
        BackgroundTransparency = 0.3,
        Text = name,
        TextColor3 = TextC,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
    }, page)
    corner(btn, 5)
    btn.MouseButton1Click:Connect(function() task.spawn(cb) end)
end

local function addLabel(page, text)
    newInst("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = SubC,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, page)
end

-- ===== TABS =====
local combat = makeTab("Combat")
addToggle(combat, "Silent Aim", false, function(v) Cfg.silentAim = v end)
addSlider(combat, "Silent Aim FOV", 20, 1000, 250, function(v) Cfg.silentAimFov = v end)
addSlider(combat, "Prediction", 0, 500, 0, function(v) Cfg.prediction = v end)
addCycle(combat, "Aim Part", { "Head", "Torso", "UpperTorso", "HumanoidRootPart" }, 1, function(v) Cfg.aimPart = v end)
addToggle(combat, "Wall Check", false, function(v) Cfg.wallCheck = v end)
addToggle(combat, "Aimlock", false, function(v) Cfg.aimlock = v end)
addSlider(combat, "Aim Smoothness", 0, 95, 40, function(v) Cfg.smooth = v end)
addToggle(combat, "Kill Aura", false, function(v) Cfg.killAura = v end)
addSlider(combat, "Kill Aura Range", 3, 40, 14, function(v) Cfg.killAuraRange = v end)
addToggle(combat, "Kill Aura Teleport", true, function(v) Cfg.killAuraTp = v end)
addToggle(combat, "Auto Punch", false, function(v) Cfg.autoPunch = v end)
addToggle(combat, "Hitbox Expander", false, function(v) Cfg.hitbox = v end)
addSlider(combat, "Hitbox Size", 2, 30, 6, function(v) Cfg.hitboxSize = v end)
addToggle(combat, "God Mode", false, function(v) Cfg.godmode = v end)
addToggle(combat, "Anti Fling", true, function(v) Cfg.antiFling = v end)
addToggle(combat, "Anti Ragdoll", true, function(v) Cfg.antiRagdoll = v end)
addToggle(combat, "Anti Void", true, function(v) Cfg.antiVoid = v end)

local visuals = makeTab("Visuals")
addToggle(visuals, "ESP", false, function(v) Cfg.esp = v end)
addToggle(visuals, "Boxes", true, function(v) Cfg.espBox = v end)
addToggle(visuals, "Names", true, function(v) Cfg.espName = v end)
addToggle(visuals, "Health Bars", true, function(v) Cfg.espHealth = v end)
addToggle(visuals, "Distance", true, function(v) Cfg.espDist = v end)
addToggle(visuals, "Tracers", true, function(v) Cfg.espTracer = v end)
addToggle(visuals, "Skeleton", true, function(v) Cfg.espSkel = v end)
addToggle(visuals, "Tool ESP", true, function(v) Cfg.espTool = v end)
addToggle(visuals, "Fullbright", false, function(v) Cfg.fullbright = v; applyVisuals() end)
addToggle(visuals, "No Fog", false, function(v) Cfg.nofog = v; applyVisuals() end)
addToggle(visuals, "Damage Numbers", true, function(v) Cfg.damageNumbers = v end)

local movement = makeTab("Movement")
addToggle(movement, "Speed Hack", false, function(v) Cfg.speed = v end)
addSlider(movement, "Speed", 16, 200, 30, function(v) Cfg.speedValue = v end)
addToggle(movement, "Jump Power", false, function(v) Cfg.jump = v end)
addSlider(movement, "Jump", 50, 500, 80, function(v) Cfg.jumpValue = v end)
addToggle(movement, "Infinite Jump", false, function(v) Cfg.infJump = v end)
addToggle(movement, "Fly", false, function(v) Cfg.fly = v end)
addSlider(movement, "Fly Speed", 10, 300, 60, function(v) Cfg.flySpeed = v end)
addToggle(movement, "Noclip", false, function(v) Cfg.noclip = v end)
addToggle(movement, "Click TP (T)", false, function(v) Cfg.clickTp = v end)
addToggle(movement, "Invisible", false, function(v) Cfg.invisible = v end)

local gun = makeTab("Gun")
addToggle(gun, "No Recoil", false, function(v)
    Cfg.noRecoil = v
    local hum = getHum()
    if hum then hum.CameraOffset = Vector3.zero end
end)
addToggle(gun, "No Spread", false, function(v) Cfg.noSpread = v end)
addToggle(gun, "Infinite Ammo", false, function(v) Cfg.infAmmo = v end)
addToggle(gun, "Auto Reload", false, function(v) Cfg.autoReload = v end)
addToggle(gun, "Rapid Fire", false, function(v) Cfg.rapidFire = v end)

local farm = makeTab("Farm")
addToggle(farm, "Auto Pickup Cash", false, function(v) Cfg.autoPickup = v end)
addButton(farm, "Collect Nearby Drops", function()
    local old = Cfg.autoPickup
    Cfg.autoPickup = true
    lastPickup = 0
    pickupStep()
    Cfg.autoPickup = old
    notify("drops collected")
end)

local server = makeTab("Server")
addButton(server, "Rejoin", function()
    TeleportService:Teleport(game.PlaceId, lp)
end)
addButton(server, "Server Hop", function() serverHop() end)
addButton(server, "Bring All", function() bringAll(); notify("brought all") end)
addButton(server, "Kill All", function() killAll(); notify("kill all engaged") end)
addToggle(server, "Anti AFK", true, function(v) Cfg.antiAfk = v end)
addToggle(server, "Anti Kick", true, function(v) Cfg.antiKick = v end)

local adv = makeTab("Advanced")
addToggle(adv, "Auto Block", false, function(v) Cfg.autoBlock = v end)
addToggle(adv, "Respect Whitelist", false, function(v) Whitelist.enabled = v end)
addCycle(adv, "Target Priority", { "Nearest", "Lowest HP", "Threat" }, 1, function(v) Cfg.priority = v end)
addButton(adv, "Whitelist Roblox Friends", function() loadFriends() end)
addButton(adv, "Whitelist / Unwhitelist Locked Target", function()
    if Target.locked then
        toggleWhitelist(Target.locked)
        notify(Target.locked.Name .. " toggled")
    end
end)
addButton(adv, "Clear Whitelist", function()
    Whitelist.ids = {}
    notify("whitelist cleared")
end)

local tpPage = makeTab("TP")
for _, preset in ipairs(LocationPresets) do
    addButton(tpPage, "TP: " .. preset.name, function()
        local hit = nearestNamed(preset.keys)
        if hit then
            tpTo(hit)
            notify("tp " .. preset.name)
        else
            notify("not found: " .. preset.name)
        end
    end)
end
addButton(tpPage, "Save Current Spot", saveSafeSpot)
addButton(tpPage, "Go Saved Spot", goSafeSpot)
addButton(tpPage, "Gear Up (Armor + Weapon)", gearUp)
addToggle(tpPage, "Auto Armor", false, function(v) Cfg.autoArmor = v end)
addToggle(tpPage, "Auto Weapon", false, function(v) Cfg.autoGun = v end)
addCycle(tpPage, "Weapon", { "Any", "AK47", "Glock", "Shotgun", "Uzi", "M4A1", "Sniper", "Revolver", "Knife" }, 1, function(v) Cfg.weaponFilter = v end)
addToggle(tpPage, "Safe Spot On Spawn", false, function(v) Cfg.safeOnSpawn = v end)

local locList = newInst("Frame", {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
}, tpPage)
newInst("UIListLayout", { Padding = UDim.new(0, 3) }, locList)

local function scanLocations()
    for _, c in ipairs(locList:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    local allKeys = {}
    for _, p in ipairs(LocationPresets) do
        for _, k in ipairs(p.keys) do table.insert(allKeys, k) end
    end
    local root = getRoot()
    if not root then return end
    local byName = {}
    for _, inst in ipairs(findNamed(allKeys)) do
        local p = instPos(inst)
        if p then
            local d = (p - root.Position).Magnitude
            local key = inst.Name
            if not byName[key] or d < byName[key].dist then
                byName[key] = { inst = inst, dist = d }
            end
        end
    end
    local list = {}
    for name, info in pairs(byName) do
        table.insert(list, { name = name, inst = info.inst, dist = info.dist })
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    local count = 0
    for i = 1, math.min(#list, 25) do
        local item = list[i]
        count += 1
        local row = newInst("TextButton", {
            Size = UDim2.new(1, 0, 0, 22),
            BackgroundColor3 = Panel,
            BackgroundTransparency = 0.35,
            Text = string.format("  %s   [%d]", item.name, math.floor(item.dist)),
            TextColor3 = TextC,
            TextSize = 11,
            Font = Enum.Font.Gotham,
            AutoButtonColor = false,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, locList)
        corner(row, 4)
        row.MouseButton1Click:Connect(function() tpTo(item.inst) end)
    end
    notify(count .. " locations found")
end

addButton(tpPage, "Scan Map", scanLocations)

local config = makeTab("Config")
addLabel(config, "Right Shift toggles this UI.")
addLabel(config, "Right click a target row to whitelist.")
addButton(config, "Unload Script", function()
    if getgenv().DHOP_Unload then getgenv().DHOP_Unload() end
end)

-- ===== TARGET LIST UI =====
local listPanel = newInst("Frame", {
    Size = UDim2.fromOffset(224, 410),
    Position = UDim2.fromOffset(568, 0),
    BackgroundColor3 = Color3.fromRGB(12, 12, 16),
    BorderSizePixel = 0,
}, main)
corner(listPanel, 8)
newInst("UIStroke", { Color = Color3.fromRGB(45, 45, 58), Thickness = 1 }, listPanel)

newInst("TextLabel", {
    Size = UDim2.new(1, 0, 0, 24),
    BackgroundTransparency = 1,
    Text = "TARGETS",
    TextColor3 = Accent,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Center,
}, listPanel)

local targetLabel = newInst("TextLabel", {
    Size = UDim2.new(1, -12, 0, 20),
    Position = UDim2.fromOffset(6, 28),
    BackgroundTransparency = 1,
    Text = "target: none",
    TextColor3 = SubC,
    TextSize = 11,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
}, listPanel)

local ctrl = newInst("Frame", {
    Size = UDim2.new(1, -12, 0, 120),
    Position = UDim2.fromOffset(6, 50),
    BackgroundTransparency = 1,
}, listPanel)
newInst("UIListLayout", { Padding = UDim.new(0, 3) }, ctrl)
addToggle(ctrl, "Auto Kill", false, function(v) Target.autoKill = v end)
addToggle(ctrl, "Auto Stomp", false, function(v) Target.autoStomp = v end)
addToggle(ctrl, "Orbit Target", false, function(v) Target.orbit = v end)
addToggle(ctrl, "Spectate", false, function(v)
    Target.spectate = v
    if not v then
        local hum = getHum()
        if hum then workspace.CurrentCamera.CameraSubject = hum end
    end
end)

local listScroll = newInst("ScrollingFrame", {
    Size = UDim2.new(1, -8, 1, -182),
    Position = UDim2.fromOffset(4, 176),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = Accent,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, listPanel)
newInst("UIListLayout", { Padding = UDim.new(0, 4) }, listScroll)

local playerRows = {}

local function updateTargetHeader()
    if Target.locked and Target.locked.Parent then
        local hum = Target.locked.Character and Target.locked.Character:FindFirstChildOfClass("Humanoid")
        targetLabel.Text = "target: " .. Target.locked.Name .. (hum and (" [" .. math.floor(hum.Health) .. "]") or "")
    else
        targetLabel.Text = "target: none"
    end
end

local function mkAction(parent, text, col, fn)
    local b = newInst("TextButton", {
        Size = UDim2.fromOffset(30, 15),
        BackgroundColor3 = col,
        BackgroundTransparency = 0.25,
        Text = text,
        TextColor3 = Color3.new(1, 1, 1),
        TextSize = 9,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
    }, parent)
    corner(b, 3)
    b.MouseButton1Click:Connect(fn)
    return b
end

local function createRow(plr)
    local row = newInst("TextButton", {
        Size = UDim2.new(1, -4, 0, 44),
        BackgroundColor3 = Color3.fromRGB(22, 22, 30),
        BackgroundTransparency = 0.15,
        AutoButtonColor = false,
        Text = "",
    }, listScroll)
    corner(row, 5)
    row.MouseButton1Click:Connect(function()
        Target.locked = plr
        updateTargetHeader()
    end)
    row.MouseButton2Click:Connect(function()
        toggleWhitelist(plr)
    end)

    local nameLabel = newInst("TextLabel", {
        Size = UDim2.new(1, -8, 0, 14),
        Position = UDim2.fromOffset(5, 2),
        BackgroundTransparency = 1,
        Text = plr.Name,
        TextColor3 = TextC,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local infoLabel = newInst("TextLabel", {
        Size = UDim2.new(1, -8, 0, 12),
        Position = UDim2.fromOffset(5, 14),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = SubC,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local btnBox = newInst("Frame", {
        Size = UDim2.new(1, -8, 0, 15),
        Position = UDim2.fromOffset(4, 26),
        BackgroundTransparency = 1,
    }, row)
    newInst("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 2),
    }, btnBox)

    mkAction(btnBox, "K", Accent, function() task.spawn(killPlayer, plr) end)
    mkAction(btnBox, "S", Color3.fromRGB(200, 120, 40), function() task.spawn(stompPlayer, plr) end)
    mkAction(btnBox, "B", Color3.fromRGB(40, 120, 200), function() bringPlayer(plr) end)
    mkAction(btnBox, "G", Color3.fromRGB(40, 170, 90), function() moveToTarget(plr) end)
    mkAction(btnBox, "Z", Color3.fromRGB(90, 90, 110), function() freezePlayer(plr) end)
    mkAction(btnBox, "X", Color3.fromRGB(170, 40, 90), function() flingPlayer(plr) end)

    return { row = row, name = nameLabel, info = infoLabel }
end

local function updateRow(plr, r)
    local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
    local root, myRoot = rootOf(plr), getRoot()
    local hp = hum and math.floor(hum.Health) or 0
    local d = (root and myRoot) and math.floor((root.Position - myRoot.Position).Magnitude) or 0
    r.info.Text = string.format("hp %d  |  %d studs", hp, d)
    if Whitelist.ids[plr.UserId] or (Whitelist.enabled and Whitelist.friends[plr.UserId]) then
        r.name.TextColor3 = Color3.fromRGB(255, 200, 90)
    elseif hum and hum.Health > 0 then
        r.name.TextColor3 = Color3.fromRGB(230, 230, 240)
    else
        r.name.TextColor3 = Color3.fromRGB(255, 80, 80)
    end
    local locked = (Target.locked == plr)
    r.row.BackgroundColor3 = locked and Color3.fromRGB(80, 20, 35) or Color3.fromRGB(22, 22, 30)
    r.row.BackgroundTransparency = locked and 0 or 0.15
end

local function refreshRows()
    local present = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= lp then present[plr] = true end
    end
    for plr, r in pairs(playerRows) do
        if not present[plr] then
            r.row:Destroy()
            playerRows[plr] = nil
        end
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= lp then
            local r = playerRows[plr]
            if not r then
                r = createRow(plr)
                playerRows[plr] = r
            end
            updateRow(plr, r)
        end
    end
    updateTargetHeader()
end

local lastList = 0
bind(RunService.Heartbeat, function()
    if os.clock() - lastList > 0.5 then
        lastList = os.clock()
        pcall(refreshRows)
    end
end)
bind(Players.PlayerRemoving, function(plr)
    if Target.locked == plr then Target.locked = nil end
end)
refreshRows()

-- ===== DRAG =====
local dragging, dragStart, startPos
titleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
    end
end)
bind(UIS.InputChanged, function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end
end)
bind(UIS.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
end)

-- ===== KEYBINDS =====
bind(UIS.InputBegan, function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        gui.Enabled = not gui.Enabled
    elseif input.KeyCode == Enum.KeyCode.T and Cfg.clickTp then
        local h = mouse.Hit
        local root = getRoot()
        if h and root then
            root.CFrame = CFrame.new(h.Position + Vector3.new(0, 3, 0))
        end
    end
end)

bind(UIS.JumpRequest, function()
    if Cfg.infJump then
        local hum = getHum()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

bind(lp.Idled, function()
    if Cfg.antiAfk then
        pcall(function()
            VIM:CaptureController()
            VIM:ClickButton2(Vector2.zero)
        end)
    end
end)

-- ===== LOOPS =====
bind(RunService.Heartbeat, function(dt)
    if not Running then return end
    moveStep()
    flyStep()
    hitboxStep()
    killauraStep()
    autoBlockStep()
    if Cfg.autoPunch then swing() end
    gunStep()
    pickupStep()
    targetStep(dt)
    autoGearStep()
end)

bind(RunService.RenderStepped, function()
    if not Running then return end
    aimlockStep()
    fovStep()
    espStep()
end)

-- ===== UNLOAD =====
local function unload()
    Running = false
    getgenv().DHOP_LOADED = false

    for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
    table.clear(Conns)

    if hasDrawing then
        for _, d in pairs(espData) do
            hideEsp(d)
            for _, k in ipairs({ "box", "hpBg", "hp", "name", "dist", "tool", "tracer" }) do
                if d[k] then pcall(function() d[k]:Remove() end) end
            end
            for _, l in ipairs(d.bones) do pcall(function() l:Remove() end) end
        end
        table.clear(espData)
        if fovCircle then pcall(function() fovCircle:Remove() end) end
    end

    if mt then
        pcall(function()
            setreadonly(mt, false)
            mt.__index = oldIndex
            mt.__namecall = oldNamecall
            setreadonly(mt, true)
        end)
    end

    if lightingBackup then
        for k, v in pairs(lightingBackup) do pcall(function() Lighting[k] = v end) end
    end

    for plr, size in pairs(hitboxCache) do
        local c = plr.Character
        local r = c and c:FindFirstChild("HumanoidRootPart")
        if r then pcall(function() r.Size = size end) end
    end

    if flyBV then pcall(function() flyBV:Destroy() end) end
    if flyBG then pcall(function() flyBG:Destroy() end) end

    pcall(function() gui:Destroy() end)
    notify("unloaded")
end
getgenv().DHOP_Unload = unload

notify("operator loaded // right shift")
