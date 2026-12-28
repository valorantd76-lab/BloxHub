--[[
  BloxHub — Blox Fruits
  Tabs: Farm | Frutas | Sea | CDK | Guitarra | Extras | Creditos | Config
  Abrir/fechar: botao BH na tela ou RightControl
  Zero dependências externas (UI própria, sem loadstring de terceiros).
  Tudo marcado com -- VERIFY depende do build atual do jogo.
]]

-- executar de novo substitui a copia anterior (loops, conexoes e janela)
local env = (getgenv and getgenv()) or _G
if type(env.BloxHubStop) == "function" then pcall(env.BloxHubStop) end
local RUN = { on = true, conns = {} }
local function bind(sig, fn) local c = sig:Connect(fn); RUN.conns[#RUN.conns + 1] = c; return c end

if not game:IsLoaded() then game.Loaded:Wait() end

local Players  = game:GetService("Players")
local RS       = game:GetService("ReplicatedStorage")
local TS       = game:GetService("TweenService")
local RunS     = game:GetService("RunService")
local UIS      = game:GetService("UserInputService")
local VIM      = game:GetService("VirtualInputManager")
local VU       = game:GetService("VirtualUser")

local plr   = Players.LocalPlayer
local Remotes = RS:WaitForChild("Remotes", 20)
local CommF = Remotes and Remotes:WaitForChild("CommF_", 20)
if not CommF then warn("[BloxHub] CommF_ nao encontrado: nao e Blox Fruits ou o jogo mudou"); return end

------------------------------------------------------------------ STATE
local S = {
    Farm = false, Fruit = false, Store = true,
    SeaBeast = false, Leviathan = false,
    Weapon = "Melee",           -- Melee | Sword | Blox Fruit | Gun
    Speed = 300, Height = 10,
    Skills = { Z = true, X = true, C = false, V = false },
    SkillCD = 1.2,
    CDK = false, Guitar = false, Sail = false,
    Chests = false, Boss = false, Elite = false, Bones = false,
    Stats = false, StatChoice = "Melee", Haki = false, ESP = false,
    BossName = "", Island = nil,
    FastAttack = false, FARange = 60, FADelay = 0.1,
    Raid = false, RaidName = "Flame",
    AwakenFruit = false, AwakenSkill = false, RaidAwaken = true,
    FruitFA = false, FruitDelay = 0.12,
    Mastery = false, MasteryType = "Blox Fruit", MasteryTarget = 0,
    MSkills = { Z = true, X = true, C = true, V = true, F = false },
}
local statusText = "idle"
local setStatus = function(t) statusText = t end

local SEA = ({
    [2753915549] = 1, [85211729168715] = 1,
    [4442272183] = 2, [79091703265657] = 2,
    [7449423635] = 3, [100117331123089] = 3,
})[game.PlaceId]
if not SEA then
    local map = workspace:FindFirstChild("Map")
    SEA = map and ((map:FindFirstChild("Turtle") and 3) or (map:FindFirstChild("Dressrosa") and 2)) or 1
end

local function allOff()
    for _, k in ipairs({ "Farm", "Fruit", "SeaBeast", "Leviathan", "CDK", "Guitar", "Sail", "Chests", "Boss", "Elite",
        "Bones", "Stats", "Haki", "ESP", "FastAttack", "FruitFA", "Raid", "Mastery", "AwakenFruit", "AwakenSkill" }) do
        S[k] = false
    end
end

------------------------------------------------------------------ HELPERS
local function root()  local c = plr.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function hum()   local c = plr.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function alive(m)
    local h = m and m.Parent and m:FindFirstChildOfClass("Humanoid")
    return h and h.Health > 0
end
local function farming() return S.Farm or S.Mastery end
local function anyOn() return S.Farm or S.Mastery or S.Fruit or S.SeaBeast or S.Leviathan or S.CDK or S.Guitar or S.Sail
    or S.Chests or S.Boss or S.Elite or S.Bones or S.Raid end

bind(plr.Idled, function()
    VU:CaptureController(); VU:ClickButton2(Vector2.new())
end)

-- noclip so enquanto o script esta movendo/lutando; depois devolve a colisao
local busyUntil, noclipped = 0, {}
local function busy() busyUntil = os.clock() + 0.35 end
local function restoreClip()
    for part in pairs(noclipped) do pcall(function() part.CanCollide = true end) end
    noclipped = {}
end
bind(RunS.Stepped, function()
    if os.clock() > busyUntil then
        if next(noclipped) then restoreClip() end
        return
    end
    local c = plr.Character; if not c then return end
    for _, p in ipairs(c:GetChildren()) do
        if p:IsA("BasePart") and p.CanCollide then noclipped[p] = true; p.CanCollide = false end
    end
    local r = root(); if r then r.AssemblyLinearVelocity = Vector3.zero end
end)

-- alvos que nao tomam dano / nao somem ficam ignorados por um tempo
local ignored = setmetatable({}, { __mode = "k" })
local function skip(o, secs) ignored[o] = os.clock() + secs end
local function skipped(o) return ignored[o] ~= nil and os.clock() < ignored[o] end

-- tween com cancelamento: ok() retorna false => aborta
local function moveTo(cf, ok)
    local r = root(); if not r then return false end
    local d = (r.Position - cf.Position).Magnitude
    busy()
    if d < 6 then r.CFrame = cf; return true end
    local t = TS:Create(r, TweenInfo.new(d / S.Speed, Enum.EasingStyle.Linear), { CFrame = cf })
    local done = false
    t.Completed:Connect(function() done = true end)
    t:Play()
    while not done do
        task.wait(0.1)
        busy()
        if not RUN.on or not ok() or root() ~= r then t:Cancel(); return false end
    end
    return true
end

local function activeWeapon() return S.Mastery and S.MasteryType or S.Weapon end

local function equip()
    local c = plr.Character; if not c then return end
    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == activeWeapon() then return t end
    end
    for _, t in ipairs(plr.Backpack:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == activeWeapon() then
            local h = hum(); if h then h:EquipTool(t) end
            return t
        end
    end
end

local function key(k)
    VIM:SendKeyEvent(true, Enum.KeyCode[k], false, game)
    task.wait(0.05)
    VIM:SendKeyEvent(false, Enum.KeyCode[k], false, game)
end

local RegAttack, RegHit -- preenchidos na secao FAST ATTACK
local lastSkill, lastClick = 0, 0
local function swing()
    if S.FastAttack and RegAttack and RegHit and activeWeapon() ~= "Blox Fruit" and activeWeapon() ~= "Gun" then return end
    if S.FruitFA and activeWeapon() == "Blox Fruit" then return end
    if os.clock() - lastClick < 0.2 then return end
    lastClick = os.clock()
    VU:ClickButton1(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
end
local function attack(useSkills)
    equip()
    swing()
    if useSkills and os.clock() - lastSkill > S.SkillCD then
        lastSkill = os.clock()
        for k, on in pairs(S.Mastery and S.MSkills or S.Skills) do if on then key(k) end end
    end
end

-- true quando o alvo passa 15s sem perder vida
local function stuckCheck(m)
    local last, since = math.huge, os.clock()
    return function()
        local h = m:FindFirstChildOfClass("Humanoid")
        if not h then return false end
        if h.Health < last then last, since = h.Health, os.clock() end
        if os.clock() - since > 15 then skip(m, 30); return true end
        return false
    end
end

-- gruda acima do alvo olhando pra ele
local function pin(part, extra)
    local r = root(); if not r or not part then return end
    local p = part.Position + Vector3.new(0, S.Height + (extra or 0), 0)
    busy()
    r.CFrame = CFrame.new(p, part.Position)
end

------------------------------------------------------------------ FARM (data-driven)
-- carregados em segundo plano: se faltarem, a interface abre mesmo assim
local Quests, Guide
task.spawn(function()
    local q = RS:WaitForChild("Quests", 20)
    if q then pcall(function() Quests = require(q) end) end
    local g = RS:WaitForChild("GuideModule", 10)
    if g then pcall(function() Guide = require(g) end) end
end)

-- NPC que da a quest daquele nivel (GuideModule.Data.NPCList[part].Levels)
local function questPoint(req)
    local list = Guide and Guide.Data and Guide.Data.NPCList
    if type(list) ~= "table" then return end
    for part, info in pairs(list) do
        if type(info) == "table" and type(info.Levels) == "table" then
            for _, lv in pairs(info.Levels) do
                if lv == req then
                    local ok, cf = pcall(function()
                        if part.Parent.Name == "Marine Leader" then return nil end
                        return part.CFrame
                    end)
                    if ok and cf then return cf end
                end
            end
        end
    end
end

local function levelRange()
    if SEA == 1 then return 0, 699 elseif SEA == 2 then return 700, 1499 else return 1500, 99999 end
end

local function bestQuest()
    if not Quests then return end
    local lvl = plr.Data.Level.Value
    local lo, hi = levelRange()
    local best
    for qname, list in pairs(Quests) do
        if type(list) == "table" then
            for idx, q in pairs(list) do
                if type(q) == "table" and q.LevelReq and q.Task
                   and q.LevelReq <= lvl and q.LevelReq >= lo and q.LevelReq <= hi then
                    local grind = false
                    for _, n in pairs(q.Task) do if type(n) == "number" and n > 1 then grind = true end end
                    if grind and (not best or q.LevelReq > best.req) then
                        best = { name = qname, idx = idx, req = q.LevelReq, task = q.Task }
                    end
                end
            end
        end
    end
    return best
end

local function questVisible()
    local ok, v = pcall(function() return plr.PlayerGui.Main.Quest.Visible end)
    return ok and v
end

local currentQuest
local nextQuestTry = 0
local function findMob(task)
    local r = root(); if not r then return end
    local best, bd = nil, math.huge
    for _, m in ipairs(workspace.Enemies:GetChildren()) do
        local hrp = m:FindFirstChild("HumanoidRootPart")
        if hrp and alive(m) and not skipped(m) then
            for mobName in pairs(task) do
                if m.Name == mobName or m.Name:find(mobName, 1, true) then
                    local d = (hrp.Position - r.Position).Magnitude
                    if d < bd then best, bd = m, d end
                end
            end
        end
    end
    return best
end

local spawnIdx = 0
local function goToSpawn(task_)
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local folder = origin and origin:FindFirstChild("EnemySpawns")
    if not folder then return false end
    local spots = {}
    for _, p in ipairs(folder:GetChildren()) do
        for mobName in pairs(task_) do
            if p.Name:find(mobName, 1, true) then spots[#spots + 1] = p; break end
        end
    end
    if #spots == 0 then return false end
    spawnIdx = spawnIdx % #spots + 1
    setStatus("indo pro spawn " .. spawnIdx .. "/" .. #spots)
    local there = moveTo(spots[spawnIdx].CFrame + Vector3.new(0, S.Height + 15, 0), farming)
    -- espera ate 3s no ar pelo respawn
    local t0 = os.clock()
    while there and farming() and os.clock() - t0 < 3 and not findMob(task_) do busy(); task.wait(0.2) end
    return there
end

local function masteryDone()
    if not (S.Mastery and S.MasteryTarget > 0) then return false end
    local c = plr.Character
    local t = c and c:FindFirstChildOfClass("Tool")
    local lv = t and t:FindFirstChild("Level") -- VERIFY: valor de maestria na Tool
    return lv and lv.Value >= S.MasteryTarget
end

local function farmStep()
    if masteryDone() then S.Mastery = false; setStatus("maestria: meta atingida"); return end
    local q = bestQuest()
    if not q then setStatus("farm: sem quest valida (Quests module?)"); task.wait(1); return end
    local id = q.name .. ":" .. q.idx
    if currentQuest ~= id or not questVisible() then
        local point = questPoint(q.req)
        if point and os.clock() >= nextQuestTry then
            local r = root(); if not r then return end
            if (r.Position - point.Position).Magnitude > 8 then
                setStatus("farm: indo ao NPC da quest")
                if not moveTo(point * CFrame.new(0, 4, 2), farming) then return end
                task.wait(0.3)
            end
            if questVisible() and currentQuest ~= id then
                pcall(function() CommF:InvokeServer("AbandonQuest") end)
                task.wait(0.5)
            end
            pcall(function() CommF:InvokeServer("StartQuest", q.name, q.idx) end)
            currentQuest = id
            task.wait(0.7)
            -- recusou? farma sem quest e so tenta de novo em 30s
            if not questVisible() then nextQuestTry = os.clock() + 30 end
        end
    end
    local mob = findMob(q.task)
    if not mob then
        if not goToSpawn(q.task) then setStatus("farm: aguardando respawn"); task.wait(0.5) end
        return
    end
    setStatus("farm: " .. mob.Name .. " (lv " .. q.req .. "+)")
    local hrp = mob.HumanoidRootPart
    if not moveTo(hrp.CFrame + Vector3.new(0, S.Height, 0), function() return farming() and alive(mob) end) then return end
    local stuck = stuckCheck(mob)
    while farming() and alive(mob) and root() and hrp.Parent and not stuck() do
        pin(hrp)
        attack(S.Mastery)
        task.wait(0.1)
    end
end

------------------------------------------------------------------ FRUTAS
local function droppedFruits()
    local out = {}
    for _, o in ipairs(workspace:GetChildren()) do
        if (o:IsA("Tool") or o:IsA("Model")) and o.Name:find("Fruit") and o:FindFirstChild("Handle") and not skipped(o) then
            out[#out + 1] = o
        end
    end
    return out
end

local function fruitStep()
    local list = droppedFruits()
    if #list == 0 then return false end
    local r = root(); if not r then return false end
    table.sort(list, function(a, b)
        return (a.Handle.Position - r.Position).Magnitude < (b.Handle.Position - r.Position).Magnitude
    end)
    local f = list[1]
    setStatus("fruta: " .. f.Name)
    moveTo(f.Handle.CFrame, function() return S.Fruit and f.Parent == workspace end)
    if f.Parent == workspace and f:FindFirstChild("Handle") and firetouchinterest and root() then
        pcall(function()
            firetouchinterest(root(), f.Handle, 0); task.wait(0.1); firetouchinterest(root(), f.Handle, 1)
        end)
    end
    task.wait(0.6)
    if f.Parent == workspace then skip(f, 30) end -- nao pegou: nao fica preso nela
    if S.Store then
        for _, t in ipairs(plr.Backpack:GetChildren()) do
            if t:IsA("Tool") and t.Name:find("Fruit") then
                -- VERIFY: nome interno da fruta (ex: "Rumble-Rumble") fica em atributo/valor da Tool
                local internal = t:GetAttribute("OriginalName") or t.Name
                pcall(function() CommF:InvokeServer("StoreFruit", internal, t) end)
            end
        end
    end
    return true
end

------------------------------------------------------------------ SEA
local function seaTarget(wantLeviathan)
    local r = root(); if not r then return end
    local best, bd = nil, math.huge
    local folders = { workspace:FindFirstChild("SeaBeasts"), workspace:FindFirstChild("SeaEvents") }
    for _, f in ipairs(folders) do
        if f then
            for _, m in ipairs(f:GetChildren()) do
                local isLev = m.Name:lower():find("leviathan") ~= nil
                local isBeast = m.Name:lower():find("seabeast") ~= nil
                if (wantLeviathan and isLev) or (not wantLeviathan and isBeast) then
                    local part = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
                    if part and not skipped(m) and (alive(m) or not m:FindFirstChildOfClass("Humanoid")) then
                        local d = (part.Position - r.Position).Magnitude
                        if d < bd then best, bd = { model = m, part = part }, d end
                    end
                end
            end
        end
    end
    return best
end

local function seaStep(wantLeviathan)
    local flag = wantLeviathan and "Leviathan" or "SeaBeast"
    local t = seaTarget(wantLeviathan)
    if not t then return false end
    setStatus(flag .. ": " .. t.model.Name)
    local stillOn = function() return S[flag] and t.model.Parent end
    if not moveTo(CFrame.new(t.part.Position + Vector3.new(0, S.Height + 35, 0)), stillOn) then return true end
    local stuck = stuckCheck(t.model)
    while stillOn() and root() and not stuck() and (alive(t.model) or not t.model:FindFirstChildOfClass("Humanoid")) do
        pin(t.part, 35)
        attack(true)
        task.wait(0.1)
    end
    return true
end

------------------------------------------------------------------ EXTRAS: utilitarios
local function equipType(tt)
    local c = plr.Character; if not c then return end
    for _, t in ipairs(c:GetChildren()) do if t:IsA("Tool") and t.ToolTip == tt then return t end end
    for _, t in ipairs(plr.Backpack:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == tt then local h = hum(); if h then h:EquipTool(t) end; return t end
    end
end

-- true = ainda trocando (chame de novo no proximo tick)
local function swapSword(name)
    local c = plr.Character; if not c then return false end
    if c:FindFirstChild(name) then return false end
    local t = plr.Backpack:FindFirstChild(name)
    if t then local h = hum(); if h then h:EquipTool(t) end; task.wait(0.2); return true end
    return false
end

local function equipByName(name)
    local c = plr.Character; if not c then return end
    local t = c:FindFirstChild(name) or plr.Backpack:FindFirstChild(name)
    if t and t.Parent ~= c then local h = hum(); if h then h:EquipTool(t) end end
    return t
end

local function clickDialogue()
    pcall(function()
        local dc = RS:FindFirstChild("DialogueController")
        if dc and require(dc).Active then
            VU:Button1Down(Vector2.new(0, 0)); VU:Button1Down(Vector2.new(0, 0))
        end
    end)
end

local function click(cd)
    if cd and fireclickdetector then pcall(fireclickdetector, cd) end
end

local function prompt(pp)
    if pp and fireproximityprompt then pcall(fireproximityprompt, pp) end
end

local function bossByName(name)
    for _, m in ipairs(workspace.Enemies:GetChildren()) do
        if m.Name == name and alive(m) and not skipped(m) and m:FindFirstChild("HumanoidRootPart") then return m end
    end
end

local function nearestEnemyBy(pred)
    local r = root(); if not r then return end
    local best, bd = nil, math.huge
    for _, m in ipairs(workspace.Enemies:GetChildren()) do
        local hrp = m:FindFirstChild("HumanoidRootPart")
        if hrp and alive(m) and not skipped(m) and (not pred or pred(m)) then
            local d = (hrp.Position - r.Position).Magnitude
            if d < bd then best, bd = m, d end
        end
    end
    return best
end

local function spawnPart(namePart)
    local f = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("EnemySpawns")
    local r = root(); if not f or not r then return end
    local best, bd = nil, math.huge
    for _, p in ipairs(f:GetChildren()) do
        if p.Name:find(namePart, 1, true) then
            local d = (p.Position - r.Position).Magnitude
            if d < bd then best, bd = p, d end
        end
    end
    return best
end

local function location(name)
    local w = workspace:FindFirstChild("_WorldOrigin")
    local l = w and w:FindFirstChild("Locations")
    return l and l:FindFirstChild(name)
end

-- luta ate morrer (ou flag desligar). tt = tipo de arma
local function fight(m, flag, tt)
    local hrp = m:FindFirstChild("HumanoidRootPart"); if not hrp then return end
    if not moveTo(hrp.CFrame + Vector3.new(0, S.Height, 0), function() return S[flag] and alive(m) end) then return end
    local stuck = stuckCheck(m)
    while S[flag] and alive(m) and root() and hum() and hum().Health > 0 and hrp.Parent and not stuck() do
        if tt then equipType(tt) end
        pin(hrp, 0)
        swing()
        task.wait(0.1)
    end
end

local function goTo(cf, flag, dist)
    local r = root(); if not r then return false end
    if (r.Position - cf.Position).Magnitude <= (dist or 8) then return true end
    moveTo(cf, function() return S[flag] end)
    return false
end

------------------------------------------------------------------ SOUL GUITAR (puzzle da Haunted Castle, Sea 3)
local BlankTablets = { "Segment6", "Segment2", "Segment8", "Segment9", "Segment5" }
local TrophyMap = { Segment1 = "Trophy1", Segment3 = "Trophy2", Segment4 = "Trophy3", Segment7 = "Trophy4", Segment10 = "Trophy5" }
local PipeColors = { Part1 = "Really black", Part2 = "Really black", Part3 = "Dusty Rose", Part4 = "Storm blue",
    Part5 = "Really black", Part6 = "Parsley green", Part7 = "Really black", Part8 = "Dusty Rose",
    Part9 = "Really black", Part10 = "Storm blue" }

local function guitarStep()
    if SEA ~= 3 then setStatus("guitarra: so no Sea 3"); task.wait(1); return end
    local ok, p = pcall(function() return CommF:InvokeServer("GuitarPuzzleProgress", "Check") end)
    local castle = workspace.Map:FindFirstChild("Haunted Castle")
    clickDialogue()
    if ok and type(p) == "table" then
        if p.Swamp then
            if p.Gravestones then
                if p.Ghost then
                    if p.Trophies then
                        if not p.Pipes and castle then
                            setStatus("guitarra: pipes")
                            for part, color in pairs(PipeColors) do
                                local n = castle["Lab Puzzle"].ColorFloor.Model:FindFirstChild(part)
                                local t0 = os.clock()
                                while S.Guitar and n and n.BrickColor.Name ~= color and os.clock() - t0 < 5 do
                                    click(n:FindFirstChild("ClickDetector")); task.wait()
                                end
                            end
                        else
                            setStatus("guitarra: puzzle completo - compre a guitarra")
                        end
                    else
                        setStatus("guitarra: tablets/trofeus")
                        if not goTo(CFrame.new(-9530.0127, 6.1049, 6054.8335), "Guitar", 50) then return end
                        if not castle then return end
                        local tab = castle.Tablet
                        for _, seg in ipairs(BlankTablets) do
                            local s = tab:FindFirstChild(seg)
                            local t0 = os.clock()
                            while S.Guitar and s and s.Line.Position.X ~= -9707.86328125 and os.clock() - t0 < 5 do
                                click(s:FindFirstChild("ClickDetector")); task.wait()
                            end
                        end
                        for seg, tr in pairs(TrophyMap) do
                            local s = tab:FindFirstChild(seg)
                            local handle = castle.Trophies.Quest:FindFirstChild(tr)
                            handle = handle and handle:FindFirstChild("Handle")
                            if s and handle then
                                local x = tostring(handle.CFrame):split(", ")[4]
                                local want = (x == "1" or x == "-1") and "90" or "180"
                                local t0 = os.clock()
                                while S.Guitar and not tostring(s.Line.Rotation.Z):find(want) and os.clock() - t0 < 8 do
                                    click(s:FindFirstChild("ClickDetector")); task.wait()
                                end
                            end
                        end
                    end
                else
                    setStatus("guitarra: fantasma")
                    if not goTo(CFrame.new(-9755.659, 271.066, 6290.615), "Guitar", 50) then return end
                    pcall(function() CommF:InvokeServer("GuitarPuzzleProgress", "Ghost") end)
                    task.wait(3)
                end
            else
                setStatus("guitarra: placards")
                if not goTo(CFrame.new(-8761.477, 142.105, 6086.079), "Guitar", 50) then return end
                if castle then
                    for _, pair in ipairs({ { "Placard1", "Right" }, { "Placard2", "Right" }, { "Placard3", "Left" },
                        { "Placard4", "Right" }, { "Placard5", "Left" }, { "Placard6", "Left" }, { "Placard7", "Left" } }) do
                        local pl = castle:FindFirstChild(pair[1])
                        local side = pl and pl:FindFirstChild(pair[2])
                        click(side and side:FindFirstChild("ClickDetector"))
                    end
                end
                task.wait(0.5)
            end
        else
            setStatus("guitarra: zumbis do swamp")
            if not goTo(CFrame.new(-10171.76, 158.63, 6008.07), "Guitar", 100) then return end
            local z = nearestEnemyBy(function(m) return m.Name == "Living Zombie" end)
            if z then fight(z, "Guitar", "Sword") else task.wait(0.5) end
        end
    else
        -- puzzle nao iniciado: precisa de lua cheia + noite
        local night = game.Lighting.ClockTime > 16 or game.Lighting.ClockTime < 5
        local full = false
        pcall(function() full = game.Lighting.Sky.MoonTextureId == "http://www.roblox.com/asset/?id=9709149431" end)
        if full and night then
            setStatus("guitarra: iniciando gravestone event")
            if not goTo(CFrame.new(-8654.314, 140.95, 6167.528), "Guitar", 50) then return end
            pcall(function() CommF:InvokeServer("gravestoneEvent", 2) end)
            pcall(function() CommF:InvokeServer("gravestoneEvent", 2, true) end)
            task.wait(1)
        else
            setStatus("guitarra: aguardando lua cheia (noite)")
            task.wait(2)
        end
    end
end

------------------------------------------------------------------ CDK (arvore de decisao reconstruida)
local function cdkProgress()
    local ok, p = pcall(function() return CommF:InvokeServer("CDKQuest", "Progress", "Good") end)
    if ok and type(p) == "table" then return p.Good, p.Evil end
end

local lastTrial = {}
local function startTrial(side)
    if os.clock() - (lastTrial[side] or -99) < 10 then return end
    lastTrial[side] = os.clock()
    pcall(function() CommF:InvokeServer("CDKQuest", "StartTrial", side) end)
end

local dealerIdx = 1
local function goodBoat()
    local dealers = {}
    local npcs = workspace:FindFirstChild("NPCs")
    if npcs then for _, n in ipairs(npcs:GetChildren()) do if n.Name == "Boat Dealer" then dealers[#dealers + 1] = n end end end
    if #dealers == 0 then setStatus("cdk good 3: Boat Dealer nao achado (va ate uma ilha com dealer)"); task.wait(1); return end
    dealerIdx = dealerIdx % #dealers + 1
    local d = dealers[dealerIdx]
    local hrp = d:FindFirstChild("HumanoidRootPart") or d.PrimaryPart
    if not hrp then return end
    setStatus("cdk good 3: dealer " .. dealerIdx .. "/" .. #dealers)
    if not goTo(hrp.CFrame, "CDK", 8) then dealerIdx = (dealerIdx - 2) % #dealers + 1; return end
    local ok, res = pcall(function() return CommF:InvokeServer("CDKQuest", "BoatQuest", d, "Check") end)
    pcall(function() CommF:InvokeServer("CDKQuest", "BoatQuest", d) end)
    task.wait(3)
end

local function cdkStep()
    local good, evil = cdkProgress()
    if not good then setStatus("cdk: sem progresso (precisa ter Tushita/Yama liberados)"); task.wait(1); return end
    clickDialogue()
    local cursed = workspace.Map:FindFirstChild("Turtle") and workspace.Map.Turtle:FindFirstChild("Cursed")

    -- pedestais
    local ped = (good == 4 and evil == 3) and "Pedestal2" or ((good == 3 and evil == 4) and "Pedestal1" or nil)
    if ped and cursed and cursed:FindFirstChild(ped) then
        setStatus("cdk: espada no " .. ped)
        if goTo(cursed[ped].CFrame, "CDK", 10) then prompt(cursed[ped]:FindFirstChildOfClass("ProximityPrompt")); task.wait(1) end
        return
    end

    -- final
    if good == 4 and evil == 4 and cursed then
        local boss = bossByName("Cursed Skeleton Boss")
        if boss then setStatus("cdk: Cursed Skeleton Boss"); fight(boss, "CDK", "Sword"); return end
        startTrial("Evil")
        local ped3 = cursed:FindFirstChild("Pedestal3")
        local gem = cursed:FindFirstChild("PlacedGem")
        if gem and gem.Transparency ~= 0 and ped3 then
            setStatus("cdk: colocando gem no Pedestal3")
            if goTo(ped3.CFrame, "CDK", 10) then prompt(ped3:FindFirstChildOfClass("ProximityPrompt")); task.wait(2) end
        else
            setStatus("cdk: gem colocada, esperando boss")
            if cursed:FindFirstChild("BossSpawn") then goTo(cursed.BossSpawn.CFrame, "CDK", 10) end
            task.wait(1)
        end
        return
    end

    -- Good trial (Tushita)
    if good ~= 4 and good ~= -2 then
        if swapSword("Tushita") then return end
        startTrial("Good")
        if good == -3 then
            goodBoat()
        elseif good == -4 then
            setStatus("cdk good 4: raid no Castle")
            local loc = location("Castle on the Sea")
            local m = nearestEnemyBy(function(m) return loc and (m.HumanoidRootPart.Position - loc.Position).Magnitude < 800 end)
            if m then fight(m, "CDK", "Sword") elseif loc then goTo(loc.CFrame + Vector3.new(0, 60, 0), "CDK", 30); task.wait(0.5) end
        elseif good == -5 then
            setStatus("cdk good 5: Heavenly Dimension")
            local heaven = location("Heavenly Dimension")
            local r = root()
            local qb = bossByName("Cake Queen")
            if qb then fight(qb, "CDK", "Sword")
            elseif heaven and r and (heaven.Position - r.Position).Magnitude < 1000 then
                local m = nearestEnemyBy(); if m then fight(m, "CDK", "Sword") else task.wait(0.5) end
            else task.wait(1) end
        else
            task.wait(1)
        end
        return
    end

    -- Evil trial (Yama)
    if evil ~= 3 and evil ~= 4 and swapSword("Yama") then return end
    startTrial("Evil")
    if evil == -3 then
        local b = bossByName("Marine Commodore")
        if b then setStatus("cdk evil 3: Marine Commodore"); fight(b, "CDK", "Sword")
        else
            local sp = spawnPart("Marine Commodore")
            setStatus("cdk evil 3: aguardando Commodore")
            if sp then goTo(sp.CFrame + Vector3.new(0, 60, 0), "CDK", 30) end
            task.wait(0.5)
        end
    elseif evil == -4 then
        setStatus("cdk evil 4: inimigos com Haze")
        local m = nearestEnemyBy(function(m)
            for _, d in ipairs(m:GetDescendants()) do if d.Name:lower():find("haze") then return true end end
        end) or nearestEnemyBy()
        if m then fight(m, "CDK", "Sword") else task.wait(0.5) end
    elseif evil == -5 then
        if os.clock() - (lastTrial.bones or -99) > 10 then
            lastTrial.bones = os.clock()
            pcall(function() CommF:InvokeServer("Bones", "Buy", 1, 1) end)
        end
        local hell = location("Hell Dimension")
        local r = root()
        if hell and r and (hell.Position - r.Position).Magnitude > 1000 then
            local sr = bossByName("Soul Reaper")
            if sr then
                setStatus("cdk evil 5: Soul Reaper")
                goTo(sr.HumanoidRootPart.CFrame * CFrame.new(0, 0, 3), "CDK", 4)
            elseif not equipByName("Hallow Essence") then
                setStatus("cdk evil 5: farmando Bones (Hallow Essence)")
                local m = nearestEnemyBy(function(m)
                    return m.Name:find("Reborn Skeleton") or m.Name:find("Living Zombie")
                        or m.Name:find("Demonic Soul") or m.Name:find("Posessed Mummy")
                end)
                if m then fight(m, "CDK", "Sword")
                else
                    local sp = spawnPart("Reborn Skeleton") or spawnPart("Living Zombie")
                    if sp then goTo(sp.CFrame + Vector3.new(0, 60, 0), "CDK", 30) end
                    task.wait(0.5)
                end
            else
                setStatus("cdk evil 5: levando Hallow Essence ao Summoner")
                local det = workspace.Map:FindFirstChild("Haunted Castle") and workspace.Map["Haunted Castle"].Summoner.Detection
                if det and goTo(det.CFrame, "CDK", 8) then equipByName("Hallow Essence"); task.wait(1) end
            end
        else
            setStatus("cdk evil 5: dentro da Hell Dimension")
            local m = nearestEnemyBy(); if m then fight(m, "CDK", "Sword") else task.wait(0.5) end
        end
    else
        task.wait(1)
    end
end

------------------------------------------------------------------ BARCO (auto sail)
local function myBoat()
    local boats = workspace:FindFirstChild("Boats")
    if not boats then return end
    for _, b in ipairs(boats:GetChildren()) do
        local o = b:FindFirstChild("Owner")
        if o and (o.Value == plr or o.Value == plr.Name) then return b end -- VERIFY: valor do Owner
    end
end

local patrolAngle, patrolSince = 0, 0
local function sailStep()
    local boat = myBoat()
    if not boat then
        setStatus("sail: comprando barco")
        pcall(function() CommF:InvokeServer("BuyBoat", "PirateBrigade") end)
        task.wait(2); return
    end
    local seat = boat:FindFirstChildWhichIsA("VehicleSeat", true)
    if not seat then task.wait(1); return end
    local h = hum()
    if h and h.SeatPart ~= seat then
        setStatus("sail: sentando no barco")
        moveTo(seat.CFrame + Vector3.new(0, 2, 0), function() return S.Sail end)
        task.wait(0.5); return
    end
    -- destino: evento mais proximo; senao patrulha em arco
    local ev = seaTarget(true) or seaTarget(false)
    local dir
    if ev then
        dir = (ev.part.Position - seat.Position) * Vector3.new(1, 0, 1)
        setStatus("sail: indo ate " .. ev.model.Name)
        if dir.Magnitude < 250 then seat.Throttle = 0; seat.Steer = 0; task.wait(0.3); return end
    else
        if os.clock() - patrolSince > 25 then patrolSince = os.clock(); patrolAngle = patrolAngle + math.rad(35) end
        dir = Vector3.new(math.cos(patrolAngle), 0, math.sin(patrolAngle))
        setStatus("sail: patrulhando")
    end
    if dir.Magnitude < 1 then return end
    local look = seat.CFrame.LookVector * Vector3.new(1, 0, 1)
    local cross = look:Cross(dir.Unit).Y
    seat.Throttle = 1
    seat.Steer = math.clamp(-cross * 4, -1, 1)
    task.wait(0.1)
end

------------------------------------------------------------------ EXTRAS 2: boss, elite, bones, baus, stats, haki, esp, utilidades
local function chestList()
    local out = {}
    for _, o in ipairs(game:GetService("CollectionService"):GetTagged("_ChestTagged")) do
        if o:IsA("BasePart") and o:IsDescendantOf(workspace) and not o:GetAttribute("IsDisabled") and not skipped(o) then
            out[#out + 1] = o
        end
    end
    return out
end

local function chestStep()
    local list = chestList(); local r = root()
    if #list == 0 or not r then return false end
    table.sort(list, function(a, b) return (a.Position - r.Position).Magnitude < (b.Position - r.Position).Magnitude end)
    local c = list[1]
    setStatus("bau: " .. c.Name)
    moveTo(c.CFrame, function() return S.Chests end)
    task.wait(0.4)
    skip(c, 60) -- evita loop se o bau nao some
    return true
end

local function bossStep()
    local name = S.BossName
    if name == "" then setStatus("boss: digite o nome na aba Extras"); task.wait(1); return end
    local b = bossByName(name)
    if b then setStatus("boss: " .. name); fight(b, "Boss", S.Weapon); return end
    local sp = spawnPart(name)
    if sp then setStatus("boss: indo ao spawn de " .. name); goTo(sp.CFrame + Vector3.new(0, 60, 0), "Boss", 30)
    else setStatus("boss: " .. name .. " nao spawnou"); task.wait(1) end
end

local EliteNames = { "Deandre", "Diablo", "Urban" }
local function eliteStep()
    local r = nearestEnemyBy(function(m) return table.find(EliteNames, m.Name) ~= nil end)
    if r then setStatus("elite: " .. r.Name); fight(r, "Elite", S.Weapon); return end
    setStatus("elite: pedindo quest")
    pcall(function() CommF:InvokeServer("EliteHunter") end)
    task.wait(2)
end

local BoneMobs = { "Reborn Skeleton", "Living Zombie", "Demonic Soul", "Posessed Mummy" }
local function bonesStep()
    if SEA ~= 3 then setStatus("bones: so no Sea 3"); task.wait(1); return end
    local m = nearestEnemyBy(function(m)
        for _, n in ipairs(BoneMobs) do if m.Name:find(n, 1, true) then return true end end
    end)
    if m then setStatus("bones: " .. m.Name); fight(m, "Bones", S.Weapon); return end
    for _, n in ipairs(BoneMobs) do
        local sp = spawnPart(n)
        if sp then goTo(sp.CFrame + Vector3.new(0, 60, 0), "Bones", 30); break end
    end
    task.wait(0.5)
end

------------------------------------------------------------------ FAST ATTACK (RegisterAttack / RegisterHit)
local Net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
RegAttack = Net and Net:FindFirstChild("RE/RegisterAttack")
RegHit    = Net and Net:FindFirstChild("RE/RegisterHit")

-- VERIFY: token de validacao do RegisterHit. Formato usado por scripts publicos;
-- se o jogo trocar o esquema, ajuste so esta funcao.
local function hitToken()
    local uid = tostring(plr.UserId)
    local co  = tostring(coroutine.running())
    return string.sub(uid, 2, 4) .. string.sub(co, 11, 15)
end

local function hasMeleeOrSword()
    local c = plr.Character; if not c then return false end
    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") and (t.ToolTip == "Melee" or t.ToolTip == "Sword") then return true end
    end
    return false
end

local function fastAttackTargets()
    local r = root(); if not r then return end
    local hits, first = {}, nil
    for _, m in ipairs(workspace.Enemies:GetChildren()) do
        local hrp = m:FindFirstChild("HumanoidRootPart")
        if hrp and alive(m) and (hrp.Position - r.Position).Magnitude <= S.FARange and #hits < 8 then
            local part = m:FindFirstChild("Head") or hrp
            hits[#hits + 1] = { m, part }
            first = first or part
        end
    end
    return hits, first
end

task.spawn(function()
    while RUN.on do
        task.wait(S.FADelay)
        if S.FastAttack and (activeWeapon() == "Melee" or activeWeapon() == "Sword") and RegAttack and RegHit and root() and hum() and hum().Health > 0 then
            pcall(function()
                if not hasMeleeOrSword() then return end -- quem equipa e o modulo ativo
                local hits, first = fastAttackTargets()
                if hits and #hits > 0 then
                    RegAttack:FireServer(0)
                    RegHit:FireServer(first, hits, hitToken())
                end
            end)
        end
    end
end)

------------------------------------------------------------------ RAID (Sea 2 e Sea 3)
local RaidList = { "Flame", "Ice", "Quake", "Light", "Dark", "Spider", "Rumble", "Magma", "Buddha", "Sand", "Phoenix", "Dough" }

local function hasChip()
    local c = plr.Character
    return (c and c:FindFirstChild("Special Microchip")) or plr.Backpack:FindFirstChild("Special Microchip")
end

local function inRaid()
    local ok, v = pcall(function() return plr.PlayerGui.Main.TopHUDList.RaidTimer.Visible end)
    return ok and v
end

local function lastRaidIsland()
    local w = workspace:FindFirstChild("_WorldOrigin")
    local l = w and w:FindFirstChild("Locations")
    if not l then return end
    local best, bn = nil, 0
    for _, o in ipairs(l:GetChildren()) do
        local n = tonumber(o.Name:match("^Island (%d+)$"))
        if n and n > bn then best, bn = o, n end
    end
    return best
end

local function raidButton()
    local map = workspace:FindFirstChild("Map"); if not map then return end
    local root_ = (SEA == 2 and map:FindFirstChild("CircleIsland")) or (SEA == 3 and map:FindFirstChild("Boat Castle"))
    local sum = root_ and root_:FindFirstChild("RaidSummon2")
    local b = sum and sum:FindFirstChild("Button")
    return b and b:FindFirstChild("Main")
end

local RaidSpot = { [2] = CFrame.new(-5553, 232, -5930), [3] = CFrame.new(-5500, 314, -2855) }
local nextChipTry = 0
local wasInRaid, pendingAwaken = false, false

local function awakenNow()
    local chk, res
    pcall(function() chk = CommF:InvokeServer("Awakener", "Check") end)
    pcall(function() res = CommF:InvokeServer("Awakener", "Awaken") end)
    setStatus("raid: awaken check=" .. tostring(chk) .. " awaken=" .. tostring(res))
end

local function raidStep()
    if SEA == 1 then setStatus("raid: so no Sea 2 ou 3"); task.wait(1); return end
    local nowIn = inRaid()
    if wasInRaid and not nowIn and S.RaidAwaken then pendingAwaken = true end
    wasInRaid = nowIn and true or false
    if pendingAwaken and not nowIn then
        -- raid acabou: espera o servidor entregar a recompensa e desperta (3 tentativas)
        pendingAwaken = false
        task.wait(4)
        for _ = 1, 3 do
            if not S.Raid then return end
            awakenNow(); task.wait(2)
        end
        return
    end
    if nowIn then
        local m = nearestEnemyBy(function(m) return (m.HumanoidRootPart.Position - root().Position).Magnitude < 1500 end)
        if m then setStatus("raid: " .. m.Name); fight(m, "Raid", S.Weapon)
        else
            local isl = lastRaidIsland()
            if isl then setStatus("raid: indo " .. isl.Name); goTo(isl.CFrame + Vector3.new(0, 60, 0), "Raid", 40) end
            task.wait(0.3)
        end
        return
    end
    if not hasChip() then
        if plr.Data.Level.Value < 1100 then setStatus("raid: precisa nivel 1100"); task.wait(2); return end
        if os.clock() < nextChipTry then setStatus("raid: sem fragmentos? aguardando"); task.wait(1); return end
        setStatus("raid: comprando chip " .. S.RaidName)
        local ok, res = pcall(function() return CommF:InvokeServer("RaidsNpc", "Select", S.RaidName) end)
        if not ok or res ~= 1 then nextChipTry = os.clock() + 60 end
        task.wait(1); return
    end
    local btn = raidButton()
    if not btn then
        setStatus("raid: indo ao altar")
        goTo(RaidSpot[SEA], "Raid", 30); return
    end
    setStatus("raid: iniciando")
    if goTo(btn.CFrame * CFrame.new(0, 3, 0), "Raid", 12) then
        click(btn:FindFirstChild("ClickDetector"))
        task.wait(2)
    end
end

------------------------------------------------------------------ FAST ATTACK DE FRUTA (LeftClickRemote)
local function heldFruit()
    local c = plr.Character; if not c then return end
    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == "Blox Fruit" then return t end
    end
end

task.spawn(function()
    while RUN.on do
        task.wait(math.max(S.FruitDelay, 0.12)) -- a referencia usa 0.12s como minimo
        if S.FruitFA and root() and hum() and hum().Health > 0 then
            pcall(function()
                local tool = heldFruit()
                local remote = tool and tool:FindFirstChild("LeftClickRemote")
                if not remote then return end
                local r = root()
                local best, bd = nil, math.huge
                for _, m in ipairs(workspace.Enemies:GetChildren()) do
                    local hrp = m:FindFirstChild("HumanoidRootPart")
                    if hrp and alive(m) then
                        local d = (hrp.Position - r.Position).Magnitude
                        if d <= S.FARange and d < bd then best, bd = hrp, d end
                    end
                end
                if best then
                    local dir = best.Position - r.Position
                    if dir.Magnitude > 0 then remote:FireServer(dir.Unit, 1) end
                end
            end)
        end
    end
end)

local lastAwakenTry, lastAwakenSkill = 0, 0
-- loops independentes (stats / haki / esp)
task.spawn(function()
    while RUN.on do
        task.wait(2)
        pcall(function()
            if S.Stats then
                local pts = plr.Data.Points.Value
                if pts > 0 then CommF:InvokeServer("AddPoint", S.StatChoice, pts) end
            end
            if S.Haki and plr.Character and not plr.Character:FindFirstChild("HasBuso") then
                CommF:InvokeServer("Buso")
            end
            -- awakening: despertar a fruta no NPC (Check + Awaken), a cada ~30s
            if S.AwakenFruit and os.clock() - (lastAwakenTry or 0) >= 30 then
                lastAwakenTry = os.clock()
                local chk = CommF:InvokeServer("Awakener", "Check")
                local res = CommF:InvokeServer("Awakener", "Awaken")
                setStatus("awaken fruta: check=" .. tostring(chk) .. " awaken=" .. tostring(res))
            end
            -- ativar a skill despertada (Tool "Awakening"), a cada ~15s
            if S.AwakenSkill and os.clock() - (lastAwakenSkill or 0) >= 15 then
                lastAwakenSkill = os.clock()
                local c = plr.Character
                local t = plr.Backpack:FindFirstChild("Awakening") or (c and c:FindFirstChild("Awakening"))
                local rf = t and t:FindFirstChild("RemoteFunction") -- VERIFY: efeito de ligar/desligar
                if rf then rf:InvokeServer(true) end
            end
        end)
    end
end)

local espObjs = {}
local function espSync(want)
    for o, h in pairs(espObjs) do
        if not want[o] or not h.Parent then pcall(function() h:Destroy() end); espObjs[o] = nil end
    end
    for o, color in pairs(want) do
        if not espObjs[o] then
            local h = Instance.new("Highlight"); h.FillColor = color; h.FillTransparency = 0.6; h.Parent = o
            espObjs[o] = h
        end
    end
end
task.spawn(function()
    while RUN.on do
        task.wait(1.5)
        pcall(function()
            local want = {}
            if S.ESP then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= plr and p.Character then want[p.Character] = Color3.fromRGB(255, 70, 70) end
                end
                for _, f in ipairs(droppedFruits()) do want[f] = Color3.fromRGB(80, 255, 120) end
            end
            espSync(want)
        end)
    end
end)

local function islandNames()
    local out = {}
    local w = workspace:FindFirstChild("_WorldOrigin")
    local l = w and w:FindFirstChild("Locations")
    if l then for _, o in ipairs(l:GetChildren()) do out[#out + 1] = o.Name end end
    table.sort(out)
    return out
end

local function tpIsland()
    local loc = S.Island and location(S.Island)
    if not loc then setStatus("ilha: escolha uma"); return end
    setStatus("tp: " .. S.Island)
    moveTo(CFrame.new(loc.Position + Vector3.new(0, 80, 0)), function() return true end)
end

local function serverHop()
    setStatus("server hop...")
    local ok, data = pcall(function()
        return game:GetService("HttpService"):JSONDecode(
            game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
    end)
    if ok and data and data.data then
        for _, s in ipairs(data.data) do
            if s.playing and s.playing < s.maxPlayers - 1 and s.id ~= game.JobId then
                game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, s.id, plr)
                return
            end
        end
    end
    setStatus("server hop: nenhum servidor achado")
end

------------------------------------------------------------------ LOOP PRINCIPAL (fruta > leviathan > sea beast > cdk > guitarra > sail > elite > boss > bones > baus > farm)
task.spawn(function()
    while RUN.on do
        task.wait(0.1)
        if anyOn() and root() and hum() and hum().Health > 0 then
            local ok, err = pcall(function()
                if S.Fruit and fruitStep() then return end
                if S.Raid then raidStep(); return end
                if S.Leviathan and seaStep(true) then return end
                if S.SeaBeast and seaStep(false) then return end
                if S.CDK then cdkStep(); task.wait(0.5); return end
                if S.Guitar then guitarStep(); task.wait(0.5); return end
                if S.Sail then sailStep(); return end
                if S.Elite then eliteStep(); return end
                if S.Boss then bossStep(); return end
                if S.Bones then bonesStep(); return end
                if S.Chests and chestStep() then return end
                if farming() then farmStep() else setStatus("aguardando alvo") end
            end)
            if not ok then warn("[BloxHub]", err); task.wait(1) end
        elseif not anyOn() then
            setStatus("idle")
        end
    end
end)

------------------------------------------------------------------ CDK / GUITARRA (chamadas diretas)
local function call(label, ...)
    local args = { ... }
    local ok, res = pcall(function() return CommF:InvokeServer(table.unpack(args)) end)
    local msg = label .. ": " .. (ok and tostring(res) or ("erro " .. tostring(res)))
    setStatus(msg); print("[BloxHub]", msg)
end

------------------------------------------------------------------ UI
local parent = (gethui and gethui()) or game:GetService("CoreGui")
for _, g in ipairs(parent:GetChildren()) do if g.Name == "BloxHub" then g:Destroy() end end -- janelas antigas
local gui = Instance.new("ScreenGui"); gui.Name = "BloxHub"; gui.ResetOnSpawn = false
gui.Parent = parent
env.BloxHubStop = function()
    RUN.on = false
    allOff()
    for _, c in ipairs(RUN.conns) do pcall(function() c:Disconnect() end) end
    restoreClip()
    pcall(function() espSync({}) end)
    gui:Destroy()
    env.BloxHubStop = nil
end

local BG, PANEL, ACC, TXT = Color3.fromRGB(20, 22, 28), Color3.fromRGB(30, 33, 42), Color3.fromRGB(88, 130, 255), Color3.fromRGB(230, 232, 240)

local function mk(class, props, par)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = par
    return o
end
local function round(o, r) mk("UICorner", { CornerRadius = UDim.new(0, r or 6) }, o) end

local win = mk("Frame", { Size = UDim2.fromOffset(520, 340), Position = UDim2.fromScale(0.5, 0.5) - UDim2.fromOffset(260, 170),
    BackgroundColor3 = BG, BorderSizePixel = 0 }, gui); round(win, 8)
win.AnchorPoint = Vector2.new(0.5, 0.5); win.Position = UDim2.fromScale(0.5, 0.5)
-- encolhe em tela pequena (celular)
local scale = mk("UIScale", {}, win)
local function fit()
    local cam = workspace.CurrentCamera
    local v = cam and cam.ViewportSize
    if v and v.X > 0 then scale.Scale = math.clamp(math.min(v.X * 0.7 / 520, v.Y * 0.75 / 340), 0.5, 1) end
end
fit()
if workspace.CurrentCamera then bind(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), fit) end

local uiOk, uiErr = pcall(function()
local bar = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = PANEL, BorderSizePixel = 0,
    Text = "  BloxHub  -  Sea " .. SEA, TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left }, win); round(bar, 8)

-- botoes de fechar/minimizar + botao flutuante (celular nao tem RightControl)
local function flip() win.Visible = not win.Visible end
local function corner(text, x, color, fn)
    local b = mk("TextButton", { Size = UDim2.fromOffset(28, 22), Position = UDim2.new(1, x, 0, 4), BackgroundColor3 = color,
        Text = text, TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 14 }, bar); round(b, 4)
    b.MouseButton1Click:Connect(fn)
end
corner("X", -32, Color3.fromRGB(170, 50, 60), function() env.BloxHubStop() end)
corner("-", -64, BG, flip)
local float = mk("TextButton", { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0, 8, 0.35, 0), BackgroundColor3 = ACC,
    Text = "BH", TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 16 }, gui); round(float, 22)
float.MouseButton1Click:Connect(flip)

-- drag
do
    local dragging, start, orig
    bar.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, start, orig = true, i.Position, win.Position
        end
    end)
    bind(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - start
            win.Position = UDim2.new(orig.X.Scale, orig.X.Offset + d.X, orig.Y.Scale, orig.Y.Offset + d.Y)
        end
    end)
    bind(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
end

local tabsFrame = mk("Frame", { Size = UDim2.new(0, 110, 1, -58), Position = UDim2.fromOffset(6, 36), BackgroundTransparency = 1 }, win)
mk("UIListLayout", { Padding = UDim.new(0, 4) }, tabsFrame)

local status = mk("TextLabel", { Size = UDim2.new(1, -12, 0, 20), Position = UDim2.new(0, 6, 1, -22), BackgroundTransparency = 1,
    Text = "idle", TextColor3 = Color3.fromRGB(150, 155, 170), Font = Enum.Font.Gotham, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, win)
local refreshers = {}
task.spawn(function()
    while RUN.on and gui.Parent do
        status.Text = "status: " .. statusText
        for _, f in ipairs(refreshers) do f() end -- toggles sempre mostram o estado real
        task.wait(0.25)
    end
end)

local pages, tabButtons = {}, {}
local function showTab(name)
    for n, p in pairs(pages) do p.Visible = (n == name) end
    for n, b in pairs(tabButtons) do b.BackgroundColor3 = (n == name) and ACC or PANEL end
end

local function newTab(name)
    local b = mk("TextButton", { Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = PANEL, Text = name, TextColor3 = TXT,
        Font = Enum.Font.GothamMedium, TextSize = 13, AutoButtonColor = false }, tabsFrame); round(b)
    local p = mk("ScrollingFrame", { Size = UDim2.new(1, -132, 1, -64), Position = UDim2.fromOffset(122, 36),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, Visible = false,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, win)
    mk("UIListLayout", { Padding = UDim.new(0, 5) }, p)
    pages[name], tabButtons[name] = p, b
    b.MouseButton1Click:Connect(function() showTab(name) end)
    return p
end

local function toggle(page, text, get, set)
    local b = mk("TextButton", { Size = UDim2.new(1, -6, 0, 30), BackgroundColor3 = PANEL, TextColor3 = TXT,
        Font = Enum.Font.Gotham, TextSize = 13, AutoButtonColor = false, TextXAlignment = Enum.TextXAlignment.Left }, page); round(b)
    local shown
    local function refresh()
        local v = get() and true or false
        if v == shown then return end
        shown = v
        b.Text = "  " .. text .. "   [" .. (v and "ON" or "OFF") .. "]"
        b.BackgroundColor3 = v and Color3.fromRGB(45, 80, 150) or PANEL
    end
    refreshers[#refreshers + 1] = refresh
    b.MouseButton1Click:Connect(function() set(not get()); refresh() end)
    refresh()
end

local function button(page, text, fn)
    local b = mk("TextButton", { Size = UDim2.new(1, -6, 0, 30), BackgroundColor3 = PANEL, Text = "  " .. text, TextColor3 = TXT,
        Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, page); round(b)
    b.MouseButton1Click:Connect(function() task.spawn(fn) end)
end

local function input(page, text, get, set)
    local f = mk("Frame", { Size = UDim2.new(1, -6, 0, 30), BackgroundColor3 = PANEL }, page); round(f)
    mk("TextLabel", { Size = UDim2.new(0.6, 0, 1, 0), BackgroundTransparency = 1, Text = "  " .. text, TextColor3 = TXT,
        Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, f)
    local tb = mk("TextBox", { Size = UDim2.new(0.4, -8, 1, -8), Position = UDim2.new(0.6, 0, 0, 4), BackgroundColor3 = BG,
        Text = tostring(get()), TextColor3 = TXT, Font = Enum.Font.Gotham, TextSize = 13, ClearTextOnFocus = false }, f); round(tb, 4)
    tb.FocusLost:Connect(function() set(tb.Text); tb.Text = tostring(get()) end)
end

local function cycle(page, text, options, get, set)
    local b = mk("TextButton", { Size = UDim2.new(1, -6, 0, 30), BackgroundColor3 = PANEL, TextColor3 = TXT,
        Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, page); round(b)
    local function refresh() b.Text = "  " .. text .. ": " .. get() end
    b.MouseButton1Click:Connect(function()
        local idx = table.find(options, get()) or 0
        set(options[idx % #options + 1]); refresh()
    end)
    refresh()
end

-- Farm
local pf = newTab("Farm")
toggle(pf, "Auto Farm Level (quest)", function() return S.Farm end, function(v) S.Farm = v; currentQuest = nil end)
cycle(pf, "Arma", { "Melee", "Sword", "Blox Fruit", "Gun" }, function() return S.Weapon end, function(v) S.Weapon = v end)
toggle(pf, "Farm de Maestria (usa a arma abaixo)", function() return S.Mastery end, function(v) S.Mastery = v; currentQuest = nil end)
cycle(pf, "Maestria de", { "Blox Fruit", "Sword", "Gun" }, function() return S.MasteryType end, function(v) S.MasteryType = v end)
input(pf, "Parar na maestria (0 = nunca)", function() return S.MasteryTarget end, function(v) S.MasteryTarget = math.clamp(tonumber(v) or 0, 0, 600) end)
toggle(pf, "Maestria: skill Z", function() return S.MSkills.Z end, function(v) S.MSkills.Z = v end)
toggle(pf, "Maestria: skill X", function() return S.MSkills.X end, function(v) S.MSkills.X = v end)
toggle(pf, "Maestria: skill C", function() return S.MSkills.C end, function(v) S.MSkills.C = v end)
toggle(pf, "Maestria: skill V", function() return S.MSkills.V end, function(v) S.MSkills.V = v end)
toggle(pf, "Maestria: skill F", function() return S.MSkills.F end, function(v) S.MSkills.F = v end)
toggle(pf, "Fast Attack de Fruta (fruta na mao)", function() return S.FruitFA end, function(v) S.FruitFA = v end)
toggle(pf, "Fast Attack (Melee/Sword)", function() return S.FastAttack end, function(v) S.FastAttack = v end)
input(pf, "Alcance do fast attack", function() return S.FARange end, function(v) S.FARange = math.clamp(tonumber(v) or S.FARange, 10, 200) end)
input(pf, "Delay do fast attack (s)", function() return S.FADelay end, function(v) S.FADelay = math.clamp(tonumber(v) or S.FADelay, 0.08, 0.5) end)

-- Frutas
local pr = newTab("Frutas")
toggle(pr, "TP pra frutas no chao", function() return S.Fruit end, function(v) S.Fruit = v end)
toggle(pr, "Guardar fruta no inventario", function() return S.Store end, function(v) S.Store = v end)
button(pr, "Listar frutas no mapa", function()
    local n = {}
    for _, f in ipairs(droppedFruits()) do n[#n + 1] = f.Name end
    setStatus(#n > 0 and table.concat(n, ", ") or "nenhuma fruta no chao")
end)

-- Sea
local ps = newTab("Sea")
toggle(ps, "Auto Sea Beast", function() return S.SeaBeast end, function(v) S.SeaBeast = v end)
toggle(ps, "Auto Leviathan", function() return S.Leviathan end, function(v) S.Leviathan = v end)
toggle(ps, "Auto Sail (compra barco, dirige, procura evento)", function() return S.Sail end, function(v)
    S.Sail = v
    if not v then local b = myBoat(); local s = b and b:FindFirstChildWhichIsA("VehicleSeat", true); if s then s.Throttle = 0; s.Steer = 0 end end
end)
toggle(ps, "Skill Z", function() return S.Skills.Z end, function(v) S.Skills.Z = v end)
toggle(ps, "Skill X", function() return S.Skills.X end, function(v) S.Skills.X = v end)
toggle(ps, "Skill C", function() return S.Skills.C end, function(v) S.Skills.C = v end)
toggle(ps, "Skill V", function() return S.Skills.V end, function(v) S.Skills.V = v end)
button(ps, "Comprar barco (Pirate Brigade)", function() call("BuyBoat", "BuyBoat", "PirateBrigade") end)

-- CDK
local pc = newTab("CDK")
toggle(pc, "Auto CDK (Good + Evil + final)", function() return S.CDK end, function(v) S.CDK = v end)
button(pc, "Progresso Tushita", function() call("Tushita", "TushitaProgress") end)
button(pc, "Progresso CDK (Good)", function() call("CDK Good", "CDKQuest", "Progress", "Good") end)
button(pc, "Progresso CDK (Evil)", function() call("CDK Evil", "CDKQuest", "Progress", "Evil") end)
button(pc, "Iniciar trial Good", function() call("Trial Good", "CDKQuest", "StartTrial", "Good") end)
button(pc, "Iniciar trial Evil", function() call("Trial Evil", "CDKQuest", "StartTrial", "Evil") end)

-- Guitarra
local pg = newTab("Guitarra")
toggle(pg, "Auto Soul Guitar (puzzle, Sea 3)", function() return S.Guitar end, function(v) S.Guitar = v end)
button(pg, "Checar progresso", function() call("Guitar", "GuitarPuzzleProgress", "Check") end)
button(pg, "Gravestone event", function() call("Gravestone", "gravestoneEvent", 2, true) end)
button(pg, "Comprar Soul Guitar", function() call("soulGuitarBuy", "soulGuitarBuy", true) end)

-- Extras
local px = newTab("Extras")
toggle(px, "Auto Boss (nome abaixo)", function() return S.Boss end, function(v) S.Boss = v end)
input(px, "Nome do boss", function() return S.BossName end, function(v) S.BossName = v end)
toggle(px, "Auto Raid (Sea 2/3, lvl 1100+)", function() return S.Raid end, function(v) S.Raid = v end)
toggle(px, "Raid: despertar fruta ao terminar", function() return S.RaidAwaken end, function(v) S.RaidAwaken = v end)
cycle(px, "Raid", RaidList, function() return S.RaidName end, function(v) S.RaidName = v end)
toggle(px, "Auto Elite Hunter", function() return S.Elite end, function(v) S.Elite = v end)
toggle(px, "Auto Bones (Sea 3)", function() return S.Bones end, function(v) S.Bones = v end)
toggle(px, "Auto Baus", function() return S.Chests end, function(v) S.Chests = v end)
toggle(px, "Auto Stats", function() return S.Stats end, function(v) S.Stats = v end)
cycle(px, "Stat", { "Melee", "Defense", "Sword", "Gun", "Demon Fruit" }, function() return S.StatChoice end, function(v) S.StatChoice = v end)
toggle(px, "Auto Awaken Fruta (NPC Awakener)", function() return S.AwakenFruit end, function(v) S.AwakenFruit = v; lastAwakenTry = 0 end)
toggle(px, "Auto Awakening (ativar skills)", function() return S.AwakenSkill end, function(v) S.AwakenSkill = v end)
toggle(px, "Auto Haki (Buso)", function() return S.Haki end, function(v) S.Haki = v end)
toggle(px, "ESP (players + frutas)", function() return S.ESP end, function(v) S.ESP = v end)
button(px, "Fruta aleatoria (Cousin)", function() call("Cousin", "Cousin", "Buy") end)
button(px, "Server hop", serverHop)
local islands = islandNames()
if #islands > 0 then
    S.Island = islands[1]
    cycle(px, "Ilha", islands, function() return S.Island end, function(v) S.Island = v end)
    button(px, "Teleportar pra ilha", tpIsland)
end
button(px, "Viajar Sea 1 (Main)", function() call("TravelMain", "TravelMain") end)
button(px, "Viajar Sea 2 (Dressrosa)", function() call("TravelDressrosa", "TravelDressrosa") end)
button(px, "Viajar Sea 3 (Zou)", function() call("TravelZou", "TravelZou") end)

-- Creditos
local pcr = newTab("Creditos")
mk("TextLabel", { Size = UDim2.new(1, -6, 0, 40), BackgroundTransparency = 1, Text = "CREDITOS",
    TextColor3 = Color3.fromRGB(150, 155, 170), Font = Enum.Font.GothamBold, TextSize = 16 }, pcr)
local credit = mk("TextLabel", { Size = UDim2.new(1, -6, 0, 130), BackgroundColor3 = PANEL, Text = "By\nRnPrime7x",
    TextColor3 = ACC, Font = Enum.Font.GothamBlack, TextSize = 40, TextWrapped = true }, pcr)
round(credit, 8)

-- Config
local pcfg = newTab("Config")
input(pcfg, "Velocidade do tween", function() return S.Speed end, function(v) S.Speed = math.clamp(tonumber(v) or S.Speed, 50, 600) end)
input(pcfg, "Altura sobre o alvo", function() return S.Height end, function(v) S.Height = math.clamp(tonumber(v) or S.Height, 3, 40) end)
button(pcfg, "Desligar tudo", function() allOff(); setStatus("tudo desligado") end)
button(pcfg, "Fechar hub", function() env.BloxHubStop() end)

showTab("Farm")
bind(UIS.InputBegan, function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.RightControl then win.Visible = not win.Visible end
end)
end)

if not uiOk then
    warn("[BloxHub] erro na UI:", uiErr)
    mk("TextLabel", { Size = UDim2.new(1, -20, 1, -20), Position = UDim2.fromOffset(10, 10), BackgroundTransparency = 1,
        Text = "ERRO NA UI (me mande este texto):\n\n" .. tostring(uiErr), TextColor3 = Color3.fromRGB(255, 90, 90),
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        Font = Enum.Font.Code, TextSize = 14 }, win)
end
