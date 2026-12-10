-- Rob Rush cheat pack v3 (Vector)
-- Player ESP (weapon/armor) | Aimbot | Loot ESP (fixed)

local POLICE_COLOR = {0.2, 0.5, 1, 1}
local CRIM_COLOR   = {1, 0.35, 0.35, 1}
local NAME_COLOR   = {1, 1, 1, 1}

local COLORS = {
    loot = {0.2, 1, 0.4, 1},
    safe = {1, 0.85, 0.2, 1},
    atm  = {0.3, 0.7, 1, 1},
    bag  = {1, 0.5, 0.2, 1},
}

menu.AddTab("Combat", "C")
menu.AddGroup("Combat", "Aimbot")
menu.AddCombo("Combat", "Aimbot", "aim_mode", "Mode", {"Off", "Silent", "Camera"}, 1)
menu.AddCheckbox("Combat", "Aimbot", "aim_hold", "Only while holding LMB", true)
menu.AddSliderInt("Combat", "Aimbot", "aim_fov", "FOV", 10, 500, 150, "%dpx")
menu.AddSliderFloat("Combat", "Aimbot", "aim_smooth", "Camera smoothness", 1, 20, 6, "%.1f")
menu.AddCheckbox("Combat", "Aimbot", "aim_vis", "Visible only", true)

menu.AddTab("Visuals", "V")
menu.AddGroup("Visuals", "Player ESP")
menu.AddCheckbox("Visuals", "Player ESP", "esp_on", "Enable player ESP", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_name", "Names", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_team", "Team labels", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_hp", "Health bar", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_weapon", "Held weapon", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_armor", "Armor indicator", true)
menu.AddSliderFloat("Visuals", "Player ESP", "esp_dist", "Max distance", 50, 2000, 1000, "%.0f")

menu.AddGroup("Visuals", "Loot ESP")
menu.AddCheckbox("Visuals", "Loot ESP", "loot_on", "Enable loot ESP", true)
menu.AddCheckbox("Visuals", "Loot ESP", "loot_bags", "Death bags / dropped items", true)
menu.AddSliderFloat("Visuals", "Loot ESP", "loot_dist", "Max distance", 50, 2000, 600, "%.0f")

local function getTeam(p)
    local char = p.Character
    if not char then return nil, nil end
    local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
    if (torso and torso:FindFirstChild("RRPoliceText")) or char:FindFirstChild("RRUniform") then
        return "Police", POLICE_COLOR
    end
    return "Criminal", CRIM_COLOR
end

-- armor check: vest/bag accessories of players character
local function getArmor(p)
    local char = p.Character
    if not char then return false end
    for _, acc in ipairs(char:GetChildren()) do
        if acc.ClassName == "Accessory" then
            local n = acc.Name
            if n:find("Vest") or n:find("Armor") or n:find("Plate") then
                return true
            end
        end
    end
    return false
end

local function aimTarget()
    local mode = menu.Get("aim_mode")
    if mode == 0 then return nil end
    if menu.Get("aim_hold") and not input.IsKeyDown(0x01) then return nil end
    -- don't aim while in a vehicle (fixes wheel raycast issue)
    local char = game.LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum and hum.Sit then return nil end

    local sw, sh = draw.GetScreenSize()
    local cx, cy = sw / 2, sh / 2
    local fov = menu.Get("aim_fov")
    local best, bestDist

    for _, p in ipairs(entity.GetPlayers()) do
        if not p.IsLocal and p.IsAlive and p.HeadPosition then
            if not menu.Get("aim_vis") or raycast.IsPlayerVisible(p.Character) then
                local sx, sy, on = p:GetBoneScreen("Head")
                if on then
                    local d = math.sqrt((sx - cx)^2 + (sy - cy)^2)
                    if d <= fov and (not bestDist or d < bestDist) then
                        best, bestDist = p, d
                    end
                end
            end
        end
    end
    return best
end

local staticLoot = {}
local dynLoot = {}

local LABEL_MAP = {
    ["RRDrill"] = "Safe", ["RRVaultDrill"] = "Vault",
    ["RRHack"] = "Computer", ["RRSummon"] = "Parking",
    ["RRSummonHeli"] = "Helipad", ["RRVanPrompt"] = "Van",
    ["RRGatePrompt"] = "Gate", ["RRAlarmDisable"] = "Alarm",
}
local function classify(name)
    if name == "RRDrill" or name == "RRVaultDrill" then return "safe"
    elseif name == "RRHack" then return "atm"
    else return "loot" end
end

local function collectFrom(folder, out)
    for _, att in ipairs(folder:GetDescendantsOfClass("Attachment")) do
        if att.Name == "RRLootPromptAt" then
            local prompt = att:FindFirstChildOfClass("ProximityPrompt")
            if prompt then
                local pos = att.Position
                table.insert(out, {
                    x = pos.X, y = pos.Y, z = pos.Z,
                    label = LABEL_MAP[prompt.Name] or "Loot",
                    color = COLORS[classify(prompt.Name)],
                })
            end
        end
    end
end

-- static scan once
thread.Create(function()
    sleep(5)
    local ws = game.Workspace
    local lootMap = ws:FindFirstChild("LootyMap")
    if lootMap then
        collectFrom(lootMap, staticLoot)
    else
        collectFrom(ws, staticLoot)
    end
    notify.Success("Loot ESP", #staticLoot .. " static loot points found")
end, 6000)

-- dynamic scan: death bags + dropped items, every 3s
thread.Create(function()
    while true do
        sleep(3)
        if menu.Get("loot_on") and menu.Get("loot_bags") then
            local ws = game.Workspace
            local new = {}
            local bags = ws:FindFirstChild("RRDeathBags")
            if bags then collectFrom(bags, new) end
            for _, part in ipairs(ws:GetChildren()) do
                if part.Name == "RRDroppedItem" then
                    local att = part:FindFirstChild("RRLootPromptAt")
                    if att then
                        local pos = att.Position
                        table.insert(new, {x = pos.X, y = pos.Y, z = pos.Z,
                            label = "Dropped", color = COLORS.bag})
                    end
                end
            end
            dynLoot = new
        else
            dynLoot = {}
        end
    end
end, 3000)

OnFrame = function()
    local mode = menu.Get("aim_mode")
    local target = aimTarget()

    if mode == 1 and target and target.HeadPosition then
        -- silent
        local origin = camera.GetPosition()
        local dir = target.HeadPosition - origin
        if dir.Magnitude > 0 then
            raycast.SetSilentTarget(origin, dir.Unit)
        end
    else
        if mode == 1 then raycast.ClearSilentTarget() end
        -- camera aimbot (normal mode)
        if mode == 2 and target and target.HeadPosition then
            camera.LookAt(target.Character, menu.Get("aim_smooth"))
        end
    end

    -- player ESP
    if menu.Get("esp_on") then
        local maxDist = menu.Get("esp_dist")
        for _, p in ipairs(entity.GetPlayers()) do
            if not p.IsLocal and p.IsAlive and p:DistanceTo() <= maxDist then
                local b = p:GetBounds()
                if b.valid then
                    local team, col = getTeam(p)
                    if not col then col = {1, 1, 1, 1} end
                    draw.CornerBox(b.x, b.y, b.w, b.h, col)
                    if menu.Get("esp_hp") then
                        draw.HealthBar(b.x - 6, b.y, b.h, p.Health, p.MaxHealth)
                    end
                    local y = b.y - 4
          
                    local extra
                    if menu.Get("esp_weapon") and p.ToolName and p.ToolName ~= "" then
                        extra = p.ToolName
                        if menu.Get("esp_armor") and getArmor(p) then
                            extra = extra .. " | Vest"
                        end
                    elseif menu.Get("esp_armor") and getArmor(p) then
                        extra = "Vest"
                    end
                    if extra then
                        local twE, thE = draw.GetTextSize(extra, 12)
                        draw.Text(b.x + b.w/2 - twE/2, y - thE - 2, extra, {1, 1, 0.4, 1}, 12)
                        y = y - thE - 4
                    end
                    if menu.Get("esp_team") and team then
                        local tw2, th2 = draw.GetTextSize(team, 12)
                        draw.Text(b.x + b.w/2 - tw2/2, y - th2 - 2, team, col, 12)
                        y = y - th2 - 4
                    end
                    if menu.Get("esp_name") then
                        local tw1, th1 = draw.GetTextSize(p.Name, 13)
                        draw.Text(b.x + b.w/2 - tw1/2, y - th1 - 2, p.Name, NAME_COLOR, 13)
                    end
                end
            end
        end
    end

    -- loot ESP
    if menu.Get("loot_on") then
        local maxDist = menu.Get("loot_dist")
        local camPos = camera.GetPosition()
        for _, l in ipairs(staticLoot) do
            local dx, dy, dz = l.x - camPos.X, l.y - camPos.Y, l.z - camPos.Z
            if dx*dx + dy*dy + dz*dz <= maxDist * maxDist then
                local sx, sy, ok = draw.WorldToScreen(l.x, l.y, l.z)
                if ok then draw.Text(sx, sy, l.label, l.color, 12) end
            end
        end
        for _, l in ipairs(dynLoot) do
            local dx, dy, dz = l.x - camPos.X, l.y - camPos.Y, l.z - camPos.Z
            if dx*dx + dy*dy + dz*dz <= maxDist * maxDist then
                local sx, sy, ok = draw.WorldToScreen(l.x, l.y, l.z)
                if ok then draw.Text(sx, sy, l.label, l.color, 12) end
            end
        end
    end
end

notify.Success("Rob Rush pack v3 loaded", "ESP / aimbot / loot")
