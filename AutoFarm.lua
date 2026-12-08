--[[
    DA HOOD // AUTO FARMER  (one-button)
    auto farm everything: bank heist, vault blow + safes, cash/drops,
    bounties, gun + ammo. server hops when the map runs dry.
    standalone + auto-execute friendly: starts farming by itself.
]]

if getgenv().DHFARM_LOADED then
    pcall(function() if getgenv().DHFARM_Unload then getgenv().DHFARM_Unload() end end)
end
getgenv().DHFARM_LOADED = true

local cloneref = cloneref or function(o) return o end
local Players         = cloneref(game:GetService("Players"))
local RunService      = cloneref(game:GetService("RunService"))
local UIS             = cloneref(game:GetService("UserInputService"))
local VIM             = cloneref(game:GetService("VirtualInputManager"))
local StarterGui      = cloneref(game:GetService("StarterGui"))
local CoreGui         = cloneref(game:GetService("CoreGui"))
local HttpService     = cloneref(game:GetService("HttpService"))
local TeleportService = cloneref(game:GetService("TeleportService"))
local lp = Players.LocalPlayer
math.randomseed(os.time() + lp.UserId)

local Cfg = {
    running = true,
    autoBounty = true,
    autoBank = true,
    autoVault = true,
    autoCash = true,
    autoGuns = true,
    buyAmmo = true,
    weapon = "Any",
    huntTime = 10,
    ammoEvery = 20,
    -- hop when the server is dry
    hopEnabled = true,
    idleHop = 40,
    maxSession = 300,
    visitedTTL = 900,
    -- whitelisted farmers (names or UserIds). only one stays per server.
    -- example: farmers = { "MyAltAccount", "123456789" },
    farmers = {},
    -- optional: name/id of the account that always keeps the server
    mainFarmer = "",
}

local State = {
    status = "starting", earnings = 0, kills = 0, cashStart = nil, alive = true,
    lastProgress = os.clock(), sessionStart = os.clock(), hops = 0, joinTime = os.clock(),
}

local function notify(text)
    pcall(function()
        StarterGui:SetCore("SendNotification", { Title = "DH FARM", Text = text, Duration = 3 })
    end)
end

-- ===== PERSISTENCE / FARMER COORDINATION =====
local VISITED_FILE = "dhfarm_visited.txt"
local FARMERS_FILE = "dhfarm_farmers.txt"

local function readFileSafe(path)
    if not (isfile and readfile) then return nil end
    local ok, exists = pcall(isfile, path)
    if not ok or not exists then return nil end
    local ok2, content = pcall(readfile, path)
    if ok2 and type(content) == "string" then return content end
    return nil
end

local function writeFileSafe(path, content)
    if not writefile then return false end
    return (pcall(writefile, path, content))
end

-- recently visited servers, so hops never land on the same place
local Visited = {}

local function loadVisited()
    local content = readFileSafe(VISITED_FILE)
    if content then
        for line in content:gmatch("[^\r\n]+") do
            local id, ts = line:match("^(.-)|(%d+)$")
            if id and ts and os.time() - tonumber(ts) < Cfg.visitedTTL then
                Visited[id] = tonumber(ts)
            end
        end
    end
    local mem = getgenv().DHFARM_VISITED
    if type(mem) == "table" then
        for id, ts in pairs(mem) do
            if os.time() - (tonumber(ts) or 0) < Cfg.visitedTTL then Visited[id] = ts end
        end
    end
end

local function saveVisited()
    if game.JobId ~= "" then Visited[game.JobId] = os.time() end
    for id, ts in pairs(Visited) do
        if os.time() - ts > Cfg.visitedTTL then Visited[id] = nil end
    end
    local lines = {}
    for id, ts in pairs(Visited) do table.insert(lines, id .. "|" .. ts) end
    if not writeFileSafe(VISITED_FILE, table.concat(lines, "\n")) then
        getgenv().DHFARM_VISITED = Visited
    end
end

-- whitelisted farmers: only one should farm a server at a time
local Farmers = {}
local function farmerKey(s) return tostring(s):lower() end

local function loadFarmers()
    for _, f in ipairs(Cfg.farmers) do Farmers[farmerKey(f)] = true end
    local content = readFileSafe(FARMERS_FILE)
    if content then
        for line in content:gmatch("[^\r\n]+") do
            if line ~= "" then Farmers[farmerKey(line)] = true end
        end
    end
end

local function saveFarmers()
    local names = {}
    for k in pairs(Farmers) do table.insert(names, k) end
    table.sort(names)
    if not writeFileSafe(FARMERS_FILE, table.concat(names, "\n")) then
        getgenv().DHFARM_FARMERS = Farmers
    end
end

local function addFarmer(name)
    if not name or name == "" then return false end
    Farmers[farmerKey(name)] = true
    saveFarmers()
    notify("farmer whitelisted: " .. tostring(name))
    return true
end

local function isFarmer(plr)
    if not plr or plr == lp then return false end
    return Farmers[farmerKey(plr.Name)] == true or Farmers[farmerKey(tostring(plr.UserId))] == true
end

local function matchesFarmer(plr, key)
    if not plr or not key or key == "" then return false end
    local k = farmerKey(key)
    return farmerKey(plr.Name) == k or farmerKey(tostring(plr.UserId)) == k
end

-- returns the farmer we should back off for, or nil if we keep the server
local function yieldToFarmer()
    local main = Cfg.mainFarmer or ""
    if main ~= "" and matchesFarmer(lp, main) then return nil end
    for _, plr in ipairs(Players:GetPlayers()) do
        if isFarmer(plr) then
            if main ~= "" and matchesFarmer(plr, main) then return plr end
            if plr.UserId < lp.UserId then return plr end
        end
    end
    return nil
end

loadVisited()
loadFarmers()
getgenv().DHFARM_AddFarmer = addFarmer
getgenv().DHFARM_Farmers = Farmers
getgenv().DHFARM_Visited = Visited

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
local function isAlive(plr)
    local c = plr.Character
    if not c then return false end
    local h = c:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end
local function rootOf(plr)
    local c = plr.Character
    return c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
end
local function setStatus(s)
    State.status = s
    if getgenv().DHFARM_Status then
        pcall(function() getgenv().DHFARM_Status(s) end)
    end
end

local function instPos(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Model") then
        local okp, pivot = pcall(function() return inst:GetPivot() end)
        if okp then return pivot.Position end
    end
    return nil
end

local function promptPos(prompt)
    local p = prompt.Parent
    if not p then return nil end
    return instPos(p)
end

local function tpTo(inst)
    local root = getRoot()
    if not root or not inst then return false end
    local pos = instPos(inst)
    if not pos then return false end
    root.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
    root.AssemblyLinearVelocity = Vector3.zero
    return true
end

local function tpToPos(pos)
    local root = getRoot()
    if not root or not pos then return false end
    root.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
    root.AssemblyLinearVelocity = Vector3.zero
    return true
end

local function touch(part)
    local root = getRoot()
    if not root or not part or not firetouchinterest then return end
    pcall(function()
        firetouchinterest(root, part, 0)
        firetouchinterest(root, part, 1)
    end)
end

local function firePrompt(prompt)
    if not prompt or not fireproximityprompt then return end
    pcall(fireproximityprompt, prompt)
end

local function fireClick(det)
    if det and fireclickdetector then pcall(fireclickdetector, det) end
end

local function isPlayerPart(inst)
    local model = inst:FindFirstAncestorOfClass("Model")
    return model ~= nil and Players:GetPlayerFromCharacter(model) ~= nil
end

local function hasKeyword(name, keys)
    local n = name:lower()
    for _, k in ipairs(keys) do
        if n:find(k, 1, true) then return true end
    end
    return false
end

-- keyword banks
local BankKeys = { "bank" }
local GunKeys = { "gun", "weapon", "armory", "armoury", "ammo" }
local ActionKeys = {
    "cash", "money", "vault", "safe", "register", "atm", "drawer",
    "rob", "loot", "deposit", "till", "crate", "bag",
}
local DropKeys = { "cash", "money", "drop", "loot", "bag" }
local ExplosiveKeys = { "c4", "bomb", "explosive", "dynamite", "tnt", "grenade", "satchel" }

local function isSafeName(n)
    local l = n:lower()
    return l:find("safe", 1, true) ~= nil and l:find("zone", 1, true) == nil
end

local function isDoorName(n)
    local l = n:lower()
    if l:find("vaultdoor", 1, true) or l:find("vault door", 1, true) then return true end
    return l:find("vault", 1, true) ~= nil and l:find("safe", 1, true) == nil
end

-- ===== CACHE =====
local Cache = {
    banks = {}, guns = {}, actions = {}, prompts = {},
    safes = {}, doors = {}, built = 0,
}

local function rebuildCache()
    Cache.banks = {}
    Cache.guns = {}
    Cache.actions = {}
    Cache.prompts = {}
    Cache.safes = {}
    Cache.doors = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local p = promptPos(d)
            if p then table.insert(Cache.prompts, { prompt = d, pos = p }) end
        elseif d:IsA("ClickDetector") then
            local p = promptPos(d)
            if p then table.insert(Cache.prompts, { click = d, pos = p }) end
        elseif (d:IsA("BasePart") or d:IsA("Model")) and not isPlayerPart(d) then
            if not d:FindFirstAncestorOfClass("Tool") then
                local n = d.Name
                if hasKeyword(n, BankKeys) then
                    local p = instPos(d)
                    if p then table.insert(Cache.banks, { inst = d, pos = p }) end
                elseif hasKeyword(n, GunKeys) then
                    local p = instPos(d)
                    if p then table.insert(Cache.guns, { inst = d, pos = p }) end
                end
                if hasKeyword(n, ActionKeys) then
                    local p = instPos(d)
                    if p then table.insert(Cache.actions, { inst = d, pos = p, name = n }) end
                end
                if isSafeName(n) then
                    local p = instPos(d)
                    if p then table.insert(Cache.safes, { inst = d, pos = p }) end
                end
                if isDoorName(n) then
                    local p = instPos(d)
                    if p then table.insert(Cache.doors, { inst = d, pos = p }) end
                end
            end
        end
    end
    Cache.built = os.clock()
end

local function ensureCache(maxAge)
    if os.clock() - Cache.built > (maxAge or 3) then
        rebuildCache()
    end
end

local function nearestFrom(list)
    local root = getRoot()
    if not root then return nil end
    local best, bestD = nil, math.huge
    for _, entry in ipairs(list) do
        if entry.pos then
            local d = (entry.pos - root.Position).Magnitude
            if d < bestD then best, bestD = entry, d end
        end
    end
    return best
end

-- ===== BOUNTY =====
local function readNumber(container, names)
    if not container then return nil end
    for _, n in ipairs(names) do
        local v = container:FindFirstChild(n)
        if v and v:IsA("ValueBase") and typeof(v.Value) == "number" and v.Value > 0 then
            return v.Value
        end
        local attr = container:GetAttribute(n)
        if typeof(attr) == "number" and attr > 0 then return attr end
    end
    return nil
end

local function bountyAmount(plr)
    if not plr or plr == lp then return nil end
    local names = { "Bounty", "bounty", "BountyValue" }

    local v = readNumber(plr, names)
    if v then return v end

    local ls = plr:FindFirstChild("leaderstats")
    v = readNumber(ls, names)
    if v then return v end

    local char = plr.Character
    if not char then return nil end
    v = readNumber(char, names)
    if v then return v end

    local head = char:FindFirstChild("Head")
    local scanRoot = head or char
    for _, d in ipairs(scanRoot:GetDescendants()) do
        if d:IsA("BillboardGui") then
            for _, t in ipairs(d:GetDescendants()) do
                if t:IsA("TextLabel") then
                    local txt = t.Text:lower()
                    if txt:find("bounty") then return 1 end
                end
            end
        end
    end
    return nil
end

local function findBounty()
    local best, bestD = nil, math.huge
    local root = getRoot()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= lp and isAlive(plr) and bountyAmount(plr) then
            local r = rootOf(plr)
            if r and root then
                local d = (r.Position - root.Position).Magnitude
                if d < bestD then best, bestD = plr, d end
            end
        end
    end
    return best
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

local function hunt(target, seconds)
    local t0 = os.clock()
    while State.alive and Cfg.running and isAlive(target) and os.clock() - t0 < (seconds or Cfg.huntTime) do
        local root, tr = getRoot(), rootOf(target)
        if root and tr then
            if (tr.Position - root.Position).Magnitude > 6 then
                local dir = root.Position - tr.Position
                if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, 1) end
                root.CFrame = CFrame.lookAt(tr.Position + dir.Unit * 3, tr.Position)
                root.AssemblyLinearVelocity = Vector3.zero
            end
            swing()
        end
        task.wait(0.09)
    end
    if not isAlive(target) then
        State.kills += 1
        notify("bounty down")
    end
end

-- ===== GEAR =====
local lastAmmo = 0

local function equipWeapon()
    local char, bp = getChar(), lp:FindFirstChild("Backpack")
    if not char or not bp then return false end
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") then
            local n = t.Name:lower()
            if Cfg.weapon == "Any" or n:find(Cfg.weapon:lower(), 1, true) then
                pcall(function() t.Parent = char end)
                return true
            end
        end
    end
    return false
end

local function useGunShop()
    ensureCache(3)
    local spot = nearestFrom(Cache.guns)
    if not spot then return false end
    tpTo(spot.inst)
    task.wait(0.15)
    local root = getRoot()
    if not root then return false end
    for _, entry in ipairs(Cache.prompts) do
        if (entry.pos - root.Position).Magnitude < 45 then
            if entry.prompt then firePrompt(entry.prompt) end
            if entry.click then fireClick(entry.click) end
        end
    end
    for _, action in ipairs(Cache.actions) do
        if (action.pos - root.Position).Magnitude < 45 then
            touch(action.inst)
        end
    end
    task.wait(0.15)
    equipWeapon()
    return true
end

local function getToolByName(keys)
    local char = getChar()
    if char then
        for _, t in ipairs(char:GetChildren()) do
            if t:IsA("Tool") and hasKeyword(t.Name, keys) then return t end
        end
    end
    local bp = lp:FindFirstChild("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and hasKeyword(t.Name, keys) then return t end
        end
    end
    return nil
end

local function equipTool(t)
    local char = getChar()
    if t and char and t.Parent ~= char then
        pcall(function() t.Parent = char end)
    end
end

local function gunTool()
    local char = getChar()
    if not char then return nil end
    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") and not hasKeyword(t.Name, ExplosiveKeys) then return t end
    end
    local bp = lp:FindFirstChild("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and not hasKeyword(t.Name, ExplosiveKeys) then
                pcall(function() t.Parent = char end)
                return t
            end
        end
    end
    return nil
end

local function firePromptsNear(radius)
    local root = getRoot()
    if not root then return end
    for _, entry in ipairs(Cache.prompts) do
        if (entry.pos - root.Position).Magnitude < radius then
            if entry.prompt then firePrompt(entry.prompt) end
            if entry.click then fireClick(entry.click) end
        end
    end
end

local function touchActionsNear(radius)
    local root = getRoot()
    if not root then return end
    for _, action in ipairs(Cache.actions) do
        if (action.pos - root.Position).Magnitude < radius then
            touch(action.inst)
        end
    end
end

local function nearestEntry(list, maxDist)
    local root = getRoot()
    if not root then return nil end
    local best, bestD = nil, maxDist or math.huge
    for _, e in ipairs(list) do
        if e.pos then
            local d = (e.pos - root.Position).Magnitude
            if d < bestD then best, bestD = e, d end
        end
    end
    return best
end

local function blowVaultDoor(door)
    local root = getRoot()
    if not root or not door then return false end
    tpTo(door.inst)
    task.wait(0.2)
    firePromptsNear(45)
    local bomb = getToolByName(ExplosiveKeys)
    if not bomb then
        setStatus("no bomb - prompts only")
        return false
    end
    equipTool(bomb)
    task.wait(0.25)
    root = getRoot()
    if root then
        root.CFrame = CFrame.lookAt(root.Position, door.pos)
        local cam = workspace.CurrentCamera
        if cam then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, door.pos) end
    end
    pcall(function() bomb:Activate() end)
    if mouse1click then pcall(mouse1click) end
    task.wait(0.5)
    return true
end

local function shootSafes(seconds)
    local t0 = os.clock()
    while State.alive and Cfg.running and os.clock() - t0 < (seconds or 6) do
        ensureCache(1)
        local target = nearestEntry(Cache.safes, 150)
        if target then
            local root = getRoot()
            if root then
                if (target.pos - root.Position).Magnitude > 20 then
                    tpToPos(target.pos)
                    task.wait(0.08)
                end
                root = getRoot()
                if root then
                    root.CFrame = CFrame.lookAt(root.Position, target.pos)
                    local cam = workspace.CurrentCamera
                    if cam then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, target.pos) end
                    local g = gunTool()
                    if g then pcall(function() g:Activate() end) end
                    if mouse1click then pcall(mouse1click) end
                end
            end
        end
        task.wait(0.12)
    end
end

local function ensureGear()
    local char = getChar()
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if not tool and Cfg.autoGuns then
        setStatus("buying gun")
        useGunShop()
        return
    end
    if Cfg.buyAmmo and tool and os.clock() - lastAmmo > Cfg.ammoEvery then
        lastAmmo = os.clock()
        setStatus("buying ammo")
        useGunShop()
    end
end

-- ===== CASH / BANK =====
local function collectDrops()
    ensureCache(3)
    local root = getRoot()
    if not root then return end
    for _, action in ipairs(Cache.actions) do
        if action.pos and hasKeyword(action.name, DropKeys) then
            if (action.pos - root.Position).Magnitude < 250 then
                touch(action.inst)
            end
        end
    end
end

local lastVaultBlow = 0

local function bankStep()
    ensureCache(2)
    local spot = nearestFrom(Cache.banks)
    if not spot then return false end
    local root = getRoot()
    if not root then return false end
    if (spot.pos - root.Position).Magnitude > 15 then
        tpTo(spot.inst)
        task.wait(0.12)
        root = getRoot()
        if not root then return false end
    end

    firePromptsNear(60)
    touchActionsNear(60)

    if Cfg.autoVault then
        local door = nearestEntry(Cache.doors, 90)
        if door then
            if os.clock() - lastVaultBlow > 8 then
                lastVaultBlow = os.clock()
                setStatus("blowing vault door")
                blowVaultDoor(door)
                task.wait(1.2)
            end
            setStatus("shooting safes")
            shootSafes(5)
        else
            shootSafes(2)
        end
    end

    return true
end

local function actionStep()
    ensureCache(3)
    local spot = nearestFrom(Cache.actions)
    if not spot then return false end
    local root = getRoot()
    if not root then return false end
    if (spot.pos - root.Position).Magnitude > 12 then
        tpTo(spot.inst)
        task.wait(0.1)
        root = getRoot()
        if not root then return false end
    end
    touch(spot.inst)
    for _, entry in ipairs(Cache.prompts) do
        if (entry.pos - root.Position).Magnitude < 30 then
            if entry.prompt then firePrompt(entry.prompt) end
            if entry.click then fireClick(entry.click) end
        end
    end
    return true
end

-- ===== SAFETY =====
local function safetyStep()
    local hum, root = getHum(), getRoot()
    if hum then
        hum.PlatformStand = false
        if hum.Health <= 0 then State.status = "dead" end
    end
    if root then
        if root.Position.Y < -40 then
            root.CFrame = CFrame.new(root.Position.X, 120, root.Position.Z)
        end
        local v = root.AssemblyLinearVelocity
        if v.Magnitude > 150 then root.AssemblyLinearVelocity = v.Unit * 40 end
    end
end

local function getCash()
    local ls = lp:FindFirstChild("leaderstats")
    if not ls then return nil end
    local c = ls:FindFirstChild("Cash") or ls:FindFirstChild("Money")
    if c then return c.Value end
    return nil
end

local function refreshEarnings()
    local cash = getCash()
    if cash == nil then return end
    if State.cashStart == nil then State.cashStart = cash end
    local delta = cash - State.cashStart
    if delta > State.earnings then State.earnings = delta end
    if getgenv().DHFARM_Stats then
        pcall(function() getgenv().DHFARM_Stats(State.earnings, State.kills) end)
    end
end

-- ===== UI =====
local Accent = Color3.fromRGB(255, 45, 85)
local PanelC = Color3.fromRGB(20, 20, 26)
local TextC  = Color3.fromRGB(235, 235, 245)
local SubC   = Color3.fromRGB(145, 145, 160)

local Conns = {}
local function bind(sig, fn)
    local c = sig:Connect(fn)
    table.insert(Conns, c)
    return c
end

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
    Name = "DHFARM_UI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local okp = pcall(function() gui.Parent = guiParent end)
if not okp then gui.Parent = lp:WaitForChild("PlayerGui") end

local main = newInst("Frame", {
    Size = UDim2.fromOffset(232, 262),
    Position = UDim2.fromOffset(20, 90),
    BackgroundColor3 = Color3.fromRGB(12, 12, 16),
    BorderSizePixel = 0,
}, gui)
corner(main, 8)
newInst("UIStroke", { Color = Color3.fromRGB(45, 45, 58), Thickness = 1 }, main)

local bar = newInst("Frame", {
    Size = UDim2.new(1, 0, 0, 30),
    BackgroundColor3 = PanelC,
    BorderSizePixel = 0,
}, main)
corner(bar, 8)
newInst("TextLabel", {
    Size = UDim2.new(1, -60, 1, 0),
    Position = UDim2.fromOffset(10, 0),
    BackgroundTransparency = 1,
    Text = "AUTO FARM // DH",
    TextColor3 = TextC,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, bar)

local closeBtn = newInst("TextButton", {
    Size = UDim2.fromOffset(20, 20),
    Position = UDim2.new(1, -26, 0, 5),
    BackgroundColor3 = Accent,
    BackgroundTransparency = 0.2,
    Text = "x",
    TextColor3 = TextC,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
}, bar)
corner(closeBtn, 4)
closeBtn.MouseButton1Click:Connect(function() gui.Enabled = false end)

local statusLabel = newInst("TextLabel", {
    Size = UDim2.new(1, -16, 0, 18),
    Position = UDim2.fromOffset(8, 34),
    BackgroundTransparency = 1,
    Text = "status: starting",
    TextColor3 = SubC,
    TextSize = 11,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
}, main)

local statsLabel = newInst("TextLabel", {
    Size = UDim2.new(1, -16, 0, 18),
    Position = UDim2.fromOffset(8, 52),
    BackgroundTransparency = 1,
    Text = "earned: 0 | kills: 0",
    TextColor3 = Color3.fromRGB(120, 220, 120),
    TextSize = 11,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, main)

getgenv().DHFARM_Status = function(s) statusLabel.Text = "status: " .. s end
getgenv().DHFARM_Stats = function(earn, kills)
    statsLabel.Text = string.format("earned: %d | kills: %d", math.floor(earn), kills)
end

local infoLabel = newInst("TextLabel", {
    Size = UDim2.new(1, -16, 0, 16),
    Position = UDim2.fromOffset(8, 74),
    BackgroundTransparency = 1,
    Text = "loot: scanning...",
    TextColor3 = SubC,
    TextSize = 10,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
}, main)

local runBtn
local function updateRunBtn()
    runBtn.Text = Cfg.running and "AUTO FARM: ON" or "AUTO FARM: OFF"
    runBtn.BackgroundColor3 = Cfg.running and Color3.fromRGB(55, 170, 95) or Color3.fromRGB(70, 70, 82)
    runBtn.TextColor3 = Cfg.running and Color3.new(1, 1, 1) or SubC
end

runBtn = newInst("TextButton", {
    Size = UDim2.new(1, -16, 0, 120),
    Position = UDim2.fromOffset(8, 100),
    BackgroundColor3 = Color3.fromRGB(55, 170, 95),
    Text = "AUTO FARM: ON",
    TextColor3 = Color3.new(1, 1, 1),
    TextSize = 22,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
}, main)
corner(runBtn, 10)
runBtn.MouseButton1Click:Connect(function()
    Cfg.running = not Cfg.running
    updateRunBtn()
    setStatus(Cfg.running and "farming" or "paused")
end)

newInst("TextLabel", {
    Size = UDim2.new(1, -16, 0, 16),
    Position = UDim2.fromOffset(8, 228),
    BackgroundTransparency = 1,
    Text = "vault + safes • bounties • auto hop when dry",
    TextColor3 = SubC,
    TextSize = 9,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Center,
}, main)

-- drag
local dragging, dragStart, startPos
bar.InputBegan:Connect(function(input)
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

-- ===== ANTI KICK =====
local nc = newcclosure or function(f) return f end
local mt, oldNamecall
pcall(function()
    mt = getrawmetatable(game)
    oldNamecall = mt.__namecall
    setreadonly(mt, false)
    mt.__namecall = nc(function(self, ...)
        local method = getnamecallmethod and getnamecallmethod() or nil
        if method == "Kick" and self == lp then return nil end
        return oldNamecall(self, ...)
    end)
    setreadonly(mt, true)
end)

-- ===== ANTI AFK =====
bind(lp.Idled, function()
    pcall(function()
        VIM:CaptureController()
        VIM:ClickButton2(Vector2.zero)
    end)
end)

-- ===== SERVER HOP =====
local lastHop = 0

local function fetchServers()
    local url = string.format(
        "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100",
        game.PlaceId
    )
    local body
    if http_request then
        local ok, res = pcall(http_request, { Url = url, Method = "GET" })
        if ok and type(res) == "table" and res.Body then body = res.Body end
    end
    if not body and game.HttpGet then
        local ok, res = pcall(function() return game:HttpGet(url) end)
        if ok and type(res) == "string" then body = res end
    end
    if not body then
        local ok, res = pcall(function() return HttpService:GetAsync(url) end)
        if ok then body = res end
    end
    if not body then return nil end
    local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not ok or type(data) ~= "table" or not data.data then return nil end
    return data.data
end

local function hopServer(reason)
    if not Cfg.hopEnabled or not Cfg.running then return false end
    if os.clock() - lastHop < 10 then return false end
    lastHop = os.clock()
    State.hops += 1
    setStatus("server hop: " .. (reason or "dry"))
    saveVisited()

    local fresh, pool = {}, {}
    local servers = fetchServers()
    if servers then
        for _, s in ipairs(servers) do
            if s.id and s.id ~= game.JobId then
                local playing = tonumber(s.playing) or 0
                local maxp = tonumber(s.maxPlayers) or 100
                if playing < maxp then
                    table.insert(pool, s.id)
                    if not Visited[s.id] then table.insert(fresh, s.id) end
                end
            end
        end
    end

    local target = fresh
    if #target == 0 then target = pool end
    if #target > 0 then
        local id = target[math.random(#target)]
        local ok = pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, id, lp)
        end)
        if ok then return true end
    end

    pcall(function() TeleportService:Teleport(game.PlaceId, lp) end)
    return true
end

local lootKeys = {
    "cash", "money", "drop", "loot", "register", "atm",
    "drawer", "rob", "till", "crate", "bag",
}

local function lootAvailable()
    local root = getRoot()
    if not root then return false end
    for _, e in ipairs(Cache.safes) do
        if e.pos and (e.pos - root.Position).Magnitude < 300 then return true end
    end
    for _, e in ipairs(Cache.doors) do
        if e.pos and (e.pos - root.Position).Magnitude < 300 then return true end
    end
    for _, a in ipairs(Cache.actions) do
        if a.pos and (a.pos - root.Position).Magnitude < 300 and hasKeyword(a.name, lootKeys) then
            return true
        end
    end
    return false
end

-- ===== MAIN LOOP =====
task.spawn(function()
    task.wait(2)
    State.lastProgress = os.clock()
    State.sessionStart = os.clock()
    local wasAlive = false
    while State.alive do
        local aliveNow = isAlive(lp)
        if aliveNow and not wasAlive then
            State.lastProgress = os.clock()
            State.joinTime = os.clock()
        end
        wasAlive = aliveNow

        if Cfg.running and aliveNow then
            safetyStep()

            -- only one whitelisted farmer per server; the other one leaves
            local rival = nil
            if os.clock() - State.joinTime > 6 then
                rival = yieldToFarmer()
            end

            if rival then
                setStatus("farmer " .. rival.Name .. " already here, hopping")
                saveVisited()
                hopServer("farmer sharing")
                task.wait(1)
            else

            local acted = false

            if Cfg.autoBounty then
                local char = getChar()
                local tool = char and char:FindFirstChildOfClass("Tool")
                if tool then
                    local b = findBounty()
                    if b then
                        State.lastProgress = os.clock()
                        setStatus("hunting bounty: " .. b.Name)
                        hunt(b)
                        acted = true
                    end
                end
            end

            if not acted then
                if Cfg.autoGuns then ensureGear() end
                if Cfg.autoCash then collectDrops() end

                if Cfg.autoBank then
                    setStatus("bank")
                    local okBank = bankStep()
                    if not okBank and Cfg.autoCash then
                        setStatus("actions")
                        actionStep()
                    end
                elseif Cfg.autoCash then
                    setStatus("actions")
                    actionStep()
                end
            end

            ensureCache(3)
            local loot = lootAvailable()
            if loot then State.lastProgress = os.clock() end
            local idle = os.clock() - State.lastProgress
            local session = os.clock() - State.sessionStart
            infoLabel.Text = string.format(
                "loot: %s | hop in %ds | hops %d",
                loot and "yes" or "none",
                math.max(0, math.ceil(math.min(Cfg.idleHop - idle, Cfg.maxSession - session))),
                State.hops
            )

            if Cfg.hopEnabled and (idle > Cfg.idleHop or session > Cfg.maxSession) then
                hopServer(idle > Cfg.idleHop and "empty server" or "session cycle")
            end

            refreshEarnings()
            end
        else
            setStatus(Cfg.running and "waiting respawn" or "paused")
        end
        task.wait(0.35)
    end
end)

-- ===== UNLOAD =====
local function unload()
    State.alive = false
    Cfg.running = false
    getgenv().DHFARM_LOADED = false
    for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
    table.clear(Conns)
    if mt then
        pcall(function()
            setreadonly(mt, false)
            mt.__namecall = oldNamecall
            setreadonly(mt, true)
        end)
    end
    pcall(function() gui:Destroy() end)
    getgenv().DHFARM_Status = nil
    getgenv().DHFARM_Stats = nil
    notify("farmer unloaded")
end
getgenv().DHFARM_Unload = unload

updateRunBtn()
notify("auto farmer loaded")

