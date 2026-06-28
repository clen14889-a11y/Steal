-- MM2 Mobile PERMANENT Item Stealer (No Visual, Android/iOS)
-- Предметы НАВСЕГДА в инвентаре. Совместим с Arceus X, Delta, Hydrogen, CodeX

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")

-- ===== НАСТРОЙКИ =====
local RANGE = 80
local AUTO_STEAL = true
local DELAY = 0.5

-- ===== ХРАНИЛИЩЕ УКРАДЕННЫХ ПРЕДМЕТОВ (навсегда) =====
local stolenItems = {} -- тут храним ссылки на предметы
local permFolder = nil

-- Создаём вечную папку для предметов
local function createPermStorage()
    if not permFolder or not permFolder.Parent then
        permFolder = Instance.new("Folder")
        permFolder.Name = "PermanentItems_" .. LP.UserId
        permFolder.Parent = game.CoreGui -- не удаляется никогда
    end
end

-- ===== ПОИСК РЕМОТОВ =====
local remotes = RS:FindFirstChild("Remotes", true)
local stealEvent = nil
local giveEvent = nil

if remotes then
    for _, v in pairs(remotes:GetDescendants()) do
        if v:IsA("RemoteEvent") then
            local n = v.Name:lower()
            if n:find("trade") or n:find("giveitem") or n:find("transfer") then
                stealEvent = v
            end
            if n:find("additem") or n:find("itemown") or n:find("saveitem") then
                giveEvent = v
            end
        end
    end
end

-- ===== ФУНКЦИЯ: ПОЛУЧИТЬ ПРЕДМЕТЫ ЦЕЛИ =====
local function getTargetItems(plr)
    local items = {}
    local char = plr.Character
    if not char then return items end
    
    -- Из рук
    for _, v in pairs(char:GetChildren()) do
        if v:IsA("Tool") and v:FindFirstChild("Handle") then
            table.insert(items, {item = v, location = "hand"})
        end
    end
    
    -- Из бэкпака
    local bp = plr:FindFirstChild("Backpack")
    if bp then
        for _, v in pairs(bp:GetChildren()) do
            if v:IsA("Tool") and v:FindFirstChild("Handle") then
                table.insert(items, {item = v, location = "backpack"})
            end
        end
    end
    
    return items
end

-- ===== ФУНКЦИЯ: НАВСЕГДА СОХРАНИТЬ ПРЕДМЕТ =====
local function savePermanently(tool)
    createPermStorage()
    
    -- Проверяем, нет ли уже такого
    for _, existing in pairs(permFolder:GetChildren()) do
        if existing.Name == tool.Name then
            return existing -- уже сохранён
        end
    end
    
    -- Клонируем и сохраняем в CoreGui (никогда не удаляется)
    local clone = tool:Clone()
    clone.Parent = permFolder
    clone.Name = tool.Name
    
    table.insert(stolenItems, clone)
    print("[PermSave] +" .. tool.Name .. " (навсегда)")
    
    return clone
end

-- ===== ФУНКЦИЯ: ВЫДАТЬ СЕБЕ ПРЕДМЕТ СЕЙЧАС =====
local function equipItem(tool)
    local myChar = LP.Character
    if not myChar then return end
    
    -- Копия для использования
    local clone = tool:Clone()
    clone.Parent = LP.Backpack
    
    -- Форсим экипировку
    task.wait(0.1)
    local humanoid = myChar:FindFirstChild("Humanoid")
    if humanoid then
        humanoid:EquipTool(clone)
    end
    
    return clone
end

-- ===== ФУНКЦИЯ: ВОССТАНОВИТЬ ВСЕ ПРЕДМЕТЫ ПОСЛЕ СМЕРТИ/РЕСЕТА =====
local function restoreAllItems()
    createPermStorage()
    
    for _, saved in pairs(permFolder:GetChildren()) do
        if saved:IsA("Tool") then
            local clone = saved:Clone()
            clone.Parent = LP.Backpack
        end
    end
    
    print("[Restore] Все предметы возвращены в инвентарь")
end

-- ===== ФУНКЦИЯ: УКРАСТЬ ПРЕДМЕТ =====
local function stealItem(targetPlayer, itemData)
    local tool = itemData.item
    local itemName = tool.Name
    
    -- 1. Сохраняем НАВСЕГДА
    savePermanently(tool)
    
    -- 2. Выдаём себе сейчас
    local myTool = tool:Clone()
    myTool.Parent = LP.Backpack
    
    -- 3. Пытаемся экипировать
    local char = LP.Character
    if char then
        local hum = char:FindFirstChild("Humanoid")
        if hum then
            task.spawn(function()
                task.wait(0.1)
                hum:EquipTool(myTool)
            end)
        end
    end
    
    -- 4. Пробуем через ремот (если есть)
    if stealEvent then
        pcall(function() stealEvent:FireServer(tool, targetPlayer) end)
        pcall(function() stealEvent:FireServer(tool.Name, targetPlayer) end)
    end
    if giveEvent then
        pcall(function() giveEvent:FireServer(tool.Name, LP) end)
        pcall(function() giveEvent:FireServer(tool) end)
    end
    
    -- 5. Удаляем оригинал у цели
    pcall(function()
        if tool.Parent then
            tool:Destroy()
        end
    end)
    
    print("[Steal] +" .. itemName .. " от " .. targetPlayer.Name .. " | Сохранён навсегда")
end

-- ===== БЛИЖАЙШИЕ ЦЕЛИ =====
local function getNearbyTargets()
    local targets = {}
    local myChar = LP.Character
    if not myChar or not myChar:FindFirstChild("HumanoidRootPart") then return targets end
    local myPos = myChar.HumanoidRootPart.Position
    
    for _, plr in pairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
            local dist = (plr.Character.HumanoidRootPart.Position - myPos).Magnitude
            if dist <= RANGE then
                local items = getTargetItems(plr)
                if #items > 0 then
                    table.insert(targets, {player = plr, distance = dist, items = items})
                end
            end
        end
    end
    
    table.sort(targets, function(a, b) return a.distance < b.distance end)
    return targets
end

-- ===== АВТО-КРАЖА =====
local function autoStealAll()
    local targets = getNearbyTargets()
    for _, t in pairs(targets) do
        for _, itemData in pairs(t.items) do
            stealItem(t.player, itemData)
            task.wait(0.1)
        end
    end
end

-- ===== СЛЕДИМ ЗА СМЕРТЬЮ/РЕСЕТОМ - ВОССТАНАВЛИВАЕМ ВЕЩИ =====
LP.CharacterAdded:Connect(function(char)
    task.wait(0.5)
    restoreAllItems()
    print("[System] Персонаж возрождён, вещи восстановлены")
end)

-- Также проверяем каждые 5 секунд
task.spawn(function()
    while task.wait(5) do
        pcall(function()
            if LP.Character and LP.Backpack then
                local savedCount = 0
                if permFolder then
                    savedCount = #permFolder:GetChildren()
                end
                if savedCount > 0 and #LP.Backpack:GetChildren() == 0 then
                    restoreAllItems()
                end
            end
        end)
    end
end)

-- ===== ОСНОВНОЙ ЦИКЛ =====
local function mainLoop()
    while AUTO_STEAL and task.wait(DELAY) do
        pcall(autoStealAll)
    end
end

-- ===== КОМАНДЫ (для телефона) =====
LP.Chatted:Connect(function(msg)
    local args = msg:split(" ")
    
    if args[1] == "/steal" then
        autoStealAll()
        
    elseif args[1] == "/items" then
        -- Показать все украденные предметы
        createPermStorage()
        local count = #permFolder:GetChildren()
        print("[PermItems] Сохранено навсегда: " .. count)
        for _, item in pairs(permFolder:GetChildren()) do
            print("  - " .. item.Name)
        end
        
    elseif args[1] == "/giveall" then
        -- Выдать все сохранённые предметы сейчас
        restoreAllItems()
        print("[PermItems] Все предметы в инвентаре")
        
    elseif args[1] == "/clearperm" then
        -- Очистить вечное хранилище (осторожно!)
        if permFolder then
            permFolder:Destroy()
            permFolder = nil
            stolenItems = {}
            print("[PermItems] Хранилище очищено")
        end
        
    elseif args[1] == "/srange" and tonumber(args[2]) then
        RANGE = tonumber(args[2])
        print("[Config] Дальность: " .. RANGE)
        
    elseif args[1] == "/son" then
        AUTO_STEAL = true
        task.spawn(mainLoop)
        print("[Config] Авто-кража ВКЛ")
        
    elseif args[1] == "/soff" then
        AUTO_STEAL = false
        print("[Config] Авто-кража ВЫКЛ")
    end
end)

-- ===== МОБИЛЬНАЯ КНОПКА =====
pcall(function()
    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "PermStealerUI"
    ScreenGui.Parent = game.CoreGui
    
    -- Кнопка STEAL
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 70, 0, 70)
    btn.Position = UDim2.new(0.85, 0, 0.65, 0)
    btn.BackgroundColor3 = Color3.fromRGB(200, 0, 0)
    btn.BackgroundTransparency = 0.3
    btn.Text = "КРАСТЬ"
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.TextScaled = true
    btn.Font = Enum.Font.SourceSansBold
    btn.Parent = ScreenGui
    btn.Draggable = true
    btn.Active = true
    btn.MouseButton1Click:Connect(autoStealAll)
    
    -- Кнопка GIVE ALL
    local btn2 = Instance.new("TextButton")
    btn2.Size = UDim2.new(0, 70, 0, 70)
    btn2.Position = UDim2.new(0.85, 0, 0.78, 0)
    btn2.BackgroundColor3 = Color3.fromRGB(0, 150, 0)
    btn2.BackgroundTransparency = 0.3
    btn2.Text = "ВЫДАТЬ"
    btn2.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn2.TextScaled = true
    btn2.Font = Enum.Font.SourceSansBold
    btn2.Parent = ScreenGui
    btn2.Draggable = true
    btn2.Active = true
    btn2.MouseButton1Click:Connect(restoreAllItems)
end)

-- ===== ЗАПУСК =====
createPermStorage()
print("========================================")
print(" MM2 PERMANENT ITEM STEALER (Mobile)")
print(" Вещи сохраняются НАВСЕГДА")
print(" Команды:")
print(" /steal - украсть у всех")
print(" /items - список сохранённых")
print(" /giveall - выдать всё сейчас")
print(" /clearperm - очистить хранилище")
print(" /son /soff - авто-режим")
print("========================================")

task.spawn(mainLoop)
