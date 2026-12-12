local COLORS = {
    Police    = {0.2, 0.5, 1, 1},
    Criminal  = {1, 0.35, 0.35, 1},
    Civilian  = {0.6, 0.6, 0.6, 1},
    Tags      = {0.4, 0.8, 1, 1}
}

menu.AddTab("Visuals", "V")
menu.AddGroup("Visuals", "Player ESP")
menu.AddCheckbox("Visuals", "Player ESP", "esp_on", "Enable player ESP", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_box_on", "Draw ESP Style", true)
menu.AddCombo("Visuals", "Player ESP", "esp_style", "Style", {"Box", "Skeleton", "Chams"}, 0)
menu.AddCheckbox("Visuals", "Player ESP", "esp_name", "Names", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_team", "Team labels", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_dist", "Distance", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_hp", "Health bar", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_weapon", "Held weapon", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_armor", "Armor indicator", true)
menu.AddCheckbox("Visuals", "Player ESP", "esp_car", "In Vehicle", true)
menu.AddSliderFloat("Visuals", "Player ESP", "esp_maxdist", "Max distance", 50, 2000, 1000, "%.0f")

-- COMBAT GROUP (Hitbox Expander)
menu.AddGroup("Visuals", "Combat")
menu.AddCheckbox("Visuals", "Combat", "hitbox_on", "Hitbox Expander", false)
menu.AddSliderFloat("Visuals", "Combat", "hitbox_size", "Hitbox Size", 5, 40, 10, "%.0f")

-- Colors Group
menu.AddGroup("Visuals", "ESP Colors")
menu.AddColorpicker("Visuals", "ESP Colors", "col_police", "Police Color", {0.2, 0.5, 1, 1})
menu.AddColorpicker("Visuals", "ESP Colors", "col_crim", "Criminal Color", {1, 0.35, 0.35, 1})
menu.AddColorpicker("Visuals", "ESP Colors", "col_civ", "Civilian Color", {0.6, 0.6, 0.6, 1})
menu.AddColorpicker("Visuals", "ESP Colors", "col_name", "Name Color", {1, 1, 1, 1})
menu.AddColorpicker("Visuals", "ESP Colors", "col_tags", "Tag Color", {0.4, 0.8, 1, 1})

local originalSizes = {}

local function getTeam(p)
    local char = p.Character
    if not char then return nil, nil end
    local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
    if (torso and torso:FindFirstChild("RRPoliceText")) or char:FindFirstChild("RRUniform") then
        return "Police", menu.GetColor("col_police")
    end
    local head = char:FindFirstChild("Head")
    if head then
        local tag = head:FindFirstChild("RRNameTag")
        if tag then
            local lbl = tag:FindFirstChildOfClass("TextLabel")
            if lbl then
                local c3 = lbl.TextColor3
                if c3.R > 0.8 and c3.G < 0.5 and c3.B < 0.5 then return "Criminal", menu.GetColor("col_crim") end
                if c3.B > 0.8 and c3.R < 0.5 then return "Police", menu.GetColor("col_police") end
                if c3.R > 0.8 and c3.G > 0.8 and c3.B > 0.8 then return "Civilian", menu.GetColor("col_civ") end
            end
        end
    end
    return "Civilian", menu.GetColor("col_civ")
end

local function getArmor(p, team)
    if team == "Police" then return true end
    local char = p.Character
    if not char then return false end
    for _, acc in ipairs(char:GetChildren()) do
        if acc:IsA("Accessory") then
            local n = acc.Name:lower()
            if n:find("vest") or n:find("armor") or n:find("plate") then
                return true
            end
        end
    end
    return false
end

local function isInCar(p)
    local hum = p.Humanoid
    return hum and hum.Sit
end

local function cleanWeaponName(model)
    for _, c in ipairs(model:GetChildren()) do
        local base = c.Name:match("^([A-Za-z]+)_") or c.Name
        if base and base ~= "Mod" and base ~= "Cb45" and base ~= "Dp9" then
            return base
        end
    end
    return "Weapon"
end

local function getWeapon(p)
    local cam = game.Workspace:FindFirstChild("Camera")
    if not cam then return nil end
    local wv = cam:FindFirstChild("RRWeaponVisuals")
    if not wv then return nil end
    local model = wv:FindFirstChild(p.Name)
    if not model or #model:GetChildren() == 0 then return nil end
    return cleanWeaponName(model)
end

local function drawSkeleton(p, color, dist)
    local bones = p:GetBonesScreen()
    if not bones then return end

    local function drawBone(b1, b2)
        local p1, p2 = bones[b1], bones[b2]
        if p1 and p2 then
            draw.Line(p1[1], p1[2], p2[1], p2[2], color, 1)
        end
    end

    local head = bones["Head"]
    if head then
        local radius = math.max(1, 250 / math.max(1, dist))
        draw.Circle(head[1], head[2], radius, color, 12, 1)
    end

    drawBone("UpperTorso", "LowerTorso")
    drawBone("Head", "UpperTorso")
    drawBone("LeftUpperArm", "UpperTorso")
    drawBone("RightUpperArm", "UpperTorso")
    drawBone("LeftUpperArm", "LeftLowerArm")
    drawBone("LeftLowerArm", "LeftHand")
    drawBone("RightUpperArm", "RightLowerArm")
    drawBone("RightLowerArm", "RightHand")
    drawBone("LowerTorso", "LeftUpperLeg")
    drawBone("LowerTorso", "RightUpperLeg")
    drawBone("LeftUpperLeg", "LeftLowerLeg")
    drawBone("LeftLowerLeg", "LeftFoot")
    drawBone("RightUpperLeg", "RightLowerLeg")
    drawBone("RightLowerLeg", "RightFoot")
end

OnFrame = function()
    -- 1. Handle Hitbox Expander (Skips Downed Players)
    local hitboxEnabled = menu.Get("hitbox_on")
    local hitboxSize = menu.Get("hitbox_size")
    
    for _, p in ipairs(entity.GetPlayers()) do
        -- Check if player is downed using the API's StateName
        local isDowned = (p.StateName == "Physics" or p.StateName == "GettingUp" or (p.Humanoid and p.Humanoid.PlatformStand))
        
        if not p.IsLocal and p.IsAlive and p.Character and not isDowned then
            for _, part in ipairs(p.Character:GetChildren()) do
                if part.Name:find("Hitbox") or part.Name:find("RRHit") then
                    if not originalSizes[part.Address] then
                        originalSizes[part.Address] = part.Size
                    end
                    
                    if hitboxEnabled then
                        part.Size = Vector3.New(hitboxSize, hitboxSize, hitboxSize)
                    else
                        if originalSizes[part.Address] then
                            part.Size = originalSizes[part.Address]
                        end
                    end
                end
            end
        end
    end

    -- 2. Handle Player ESP
    if not menu.Get("esp_on") then return end
    local maxDist = menu.Get("esp_maxdist")
    local espStyle = menu.Get("esp_style")
    local showBox = menu.Get("esp_box_on")
    
    local tagCol = menu.GetColor("col_tags")
    local nameCol = menu.GetColor("col_name")

    for _, p in ipairs(entity.GetPlayers()) do
        if not p.IsLocal and p.IsAlive and p:DistanceTo() <= maxDist then
            local b = p:GetBounds()
            if b.valid then
                local team, col = getTeam(p)
                if not col then col = {1, 1, 1, 1} end
                
                local dist = p:DistanceTo()

                -- Draw ESP Style
                if showBox then
                    if espStyle == 0 then
                        draw.CornerBox(b.x, b.y, b.w, b.h, col)
                    elseif espStyle == 1 then
                        drawSkeleton(p, col, dist)
                    elseif espStyle == 2 then
                        draw.ChamsPlayer(p, {col[1], col[2], col[3], 0.5})
                    end
                end
                
                -- Draw Hitbox visual Box (Scales with slider)
                local isDowned = (p.StateName == "Physics" or p.StateName == "GettingUp" or (p.Humanoid and p.Humanoid.PlatformStand))
                if hitboxEnabled and not isDowned then
                    local padding = hitboxSize * 1.5
                    draw.CornerBox(b.x - padding, b.y - padding, b.w + (padding * 2), b.h + (padding * 2), {1, 0, 0, 0.8})
                end

                if menu.Get("esp_hp") then
                    draw.HealthBar(b.x - 6, b.y, b.h, p.Health, p.MaxHealth)
                end

                local y = b.y - 4

                local w = menu.Get("esp_weapon") and getWeapon(p) or nil
                if w then
                    local twW, thW = draw.GetTextSize(w, 12)
                    draw.Text(b.x + b.w/2 - twW/2, y - thW - 2, w, {1, 1, 0.4, 1}, 12)
                    y = y - thW - 4
                end

                if menu.Get("esp_team") and team then
                    local tw2, th2 = draw.GetTextSize(team, 12)
                    draw.Text(b.x + b.w/2 - tw2/2, y - th2 - 2, team, col, 12)
                    y = y - th2 - 4
                end

                if menu.Get("esp_name") then
                    local nameText = p.Name
                    local tags = {}
                    
                    if menu.Get("esp_armor") and getArmor(p, team) then table.insert(tags, "[V]") end
                    if menu.Get("esp_car") and isInCar(p) then table.insert(tags, "[Car]") end

                    if #tags > 0 then
                        local space = "  "
                        local tagText = space .. table.concat(tags, " ")
                        local fullText = nameText .. tagText
                        local twFull, thFull = draw.GetTextSize(fullText, 13)
                        local startX = b.x + b.w/2 - twFull/2
                        
                        draw.Text(startX, y - thFull - 2, nameText, nameCol, 13)
                        
                        local twName = draw.GetTextSize(nameText, 13)
                        local twSpace = draw.GetTextSize(space, 13)
                        draw.Text(startX + twName + twSpace, y - thFull - 2, table.concat(tags, " "), tagCol, 13)
                    else
                        local tw1, th1 = draw.GetTextSize(nameText, 13)
                        draw.Text(b.x + b.w/2 - tw1/2, y - th1 - 2, nameText, nameCol, 13)
                    end
                end

                if menu.Get("esp_dist") then
                    local dtext = math.floor(dist) .. "m"
                    local twD, thD = draw.GetTextSize(dtext, 12)
                    draw.Text(b.x + b.w/2 - twD/2, b.y + b.h + 2, dtext, col, 12)
                end
            end
        end
    end
end

notify.Success("Rob Rush Script Loaded", "by Cliffy")
