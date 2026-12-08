--// UI สไตล์ Linoria ภาษาไทย (ทำตามรูป)
--// ฟังก์ชันที่ใช้งานได้: Crosshair, Color Correction, Bloom, Gun/Hand Chams, Visualize LocalPlayer
--// (ทั้งหมดเป็นเอฟเฟกต์บนจอของตัวเองเท่านั้น)

local repo = "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/"

--// แก้ปัญหา "กดอะไรไม่ได้" บนมือถือ:
--// Linoria ดั้งเดิมรับแค่ MouseButton1 แต่การแตะจอเป็น Touch จึงกดไม่ติด
--// เลยแพตช์ซอร์สให้นับ Touch เป็นการคลิกด้วย (ก่อน loadstring)
local UIS = game:GetService("UserInputService")
local env = (getgenv and getgenv()) or _G
-- เก็บนิ้วแต่ละนิ้วแยกกัน (เดิมใช้ตัวแปรเดียว นิ้วนึงยกแล้วอีกนิ้วถูกนับว่ายกด้วย ทำให้สไลเดอร์/ลากค้าง)
local activeTouches = {}
env.__DragonIsTouching = function()
    for input in pairs(activeTouches) do
        if input.UserInputState == Enum.UserInputState.End
            or input.UserInputState == Enum.UserInputState.Cancel then
            activeTouches[input] = nil
        else
            return true
        end
    end
    return false
end
UIS.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then activeTouches[i] = true end
end)
UIS.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then activeTouches[i] = nil end
end)

local function loadLinoria()
    local src = game:HttpGet(repo .. "Library.lua")
    local patched = src
    -- X.UserInputType == MouseButton1  ->  (… หรือ Touch)
    patched = patched:gsub("([%w_%.]+)%.UserInputType == Enum%.UserInputType%.MouseButton1", function(v)
        return "(" .. v .. ".UserInputType == Enum.UserInputType.MouseButton1 or "
            .. v .. ".UserInputType == Enum.UserInputType.Touch)"
    end)
    -- สไลเดอร์/ลากที่ใช้ IsMouseButtonPressed
    patched = patched:gsub("([%w_]+):IsMouseButtonPressed%(Enum%.UserInputType%.MouseButton1%)", function(v)
        return "(" .. v .. ":IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or getgenv().__DragonIsTouching())"
    end)
    -- ปิดระบบลากหน้าต่างของ Linoria เอง (มันชนกับระบบลากของเราจนหน้าต่างกระโดดไปมา)
    local removed
    patched, removed = patched:gsub("function Library:MakeDraggable%(Instance, Cutoff%)",
        "function Library:MakeDraggable(Instance, Cutoff) if true then return end")
    env.__DragonNativeDragRemoved = removed > 0
    local fn = loadstring(patched)
    if not fn then fn = loadstring(src) end   -- ถ้าแพตช์พัง ใช้ของเดิม
    return fn()
end

local Library = loadLinoria()

local Toggles = getgenv().Toggles or Library.Toggles
local Options = getgenv().Options or Library.Options

local Players          = game:GetService("Players")
local Lighting         = game:GetService("Lighting")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera

-- ฟอนต์ที่แสดงภาษาไทยได้
Library.Font = Enum.Font.SourceSans

--------------------------------------------------
-- หน้าต่างหลัก
--------------------------------------------------
local Window = Library:CreateWindow({
    Title = "DRAGON HUB",
    Center = true,
    AutoShow = true,
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

--------------------------------------------------
-- ขยายขนาด UI (ปรับตัวเลขได้ที่ UI_SCALE: 1 = ขนาดเดิม, 1.25 = ใหญ่ขึ้น)
--------------------------------------------------
local UI_SCALE = 1.7   -- ใหญ่สุดเท่าที่จอรับได้ (ปรับเพิ่ม/ลดได้ที่แท็บ การตั้งค่า)
local uiScale = 1
local scaleObj
do
    local holder = Window.Holder
    if holder then
        local vpY = workspace.CurrentCamera.ViewportSize.Y
        -- กันไม่ให้สูงเกินจอ (หน้าต่างเดิมสูงประมาณ 600)
        uiScale = math.clamp(math.min(UI_SCALE, (vpY - 40) / 600), 0.6, 2)
        local s = Instance.new("UIScale")
        s.Name = "DRAGON_Scale"
        s.Scale = uiScale
        s.Parent = holder
        scaleObj = s
        -- ให้ขยาย/ย่อจากกึ่งกลางจอ (ไม่งั้นหน้าต่างจะเลื่อนไปมุมขวาล่าง)
        holder.AnchorPoint = Vector2.new(0.5, 0.5)
        holder.Position = UDim2.fromScale(0.5, 0.5)
    end
end

local defaultScale = uiScale

--------------------------------------------------
-- ลากย้ายหน้าต่าง (เมาส์ + นิ้ว) : ลากที่แถบชื่อ "DRAGON HUB" ด้านบน
--  - วางปุ่มโปร่งใสทับแถบชื่อ แล้วรับการแตะที่ปุ่มนี้โดยตรง (ไม่คำนวณพิกัดเอง)
--    จึงไม่พลาดเพราะพิกัดคลาดเคลื่อนจากแถบด้านบนของ Roblox หรือการขยาย UI
--  - ใช้ระบบลากของเราเพียงระบบเดียว (ระบบของ Linoria ถูกปิดไว้ตอนโหลดไลบรารี)
--  - ตามนิ้วที่แตะเริ่มลากเท่านั้น นิ้วอื่น (เช่น จอยเดิน) ไม่รบกวน
--  - กันหน้าต่างหลุดขอบจอ แถบชื่อจะอยู่ในจอเสมอ
--------------------------------------------------
do
    local holder = Window.Holder
    if holder then
        if not env.__DragonNativeDragRemoved then
            pcall(function()
                Library:Notify("ปิดระบบลากเดิมของ Linoria ไม่สำเร็จ อาจกระตุกตอนลาก", 6)
            end)
        end

        local TITLE_H = 24   -- ความสูงแถบชื่อ (ก่อนขยาย) แถบแท็บเริ่มที่ประมาณ 25
        local dragging, startInput, startPos, startMouse, lastPos
        local dragConns = {}

        local function isTouch(i)
            return i.UserInputType == Enum.UserInputType.Touch
        end

        local function isPress(i)
            return i.UserInputType == Enum.UserInputType.MouseButton1 or isTouch(i)
        end

        local function xy(i)
            return Vector2.new(i.Position.X, i.Position.Y)
        end

        local function clampOnScreen()
            local vp = workspace.CurrentCamera.ViewportSize
            local pos, size = holder.AbsolutePosition, holder.AbsoluteSize
            local gripExtra = 64 * (scaleObj and scaleObj.Scale or 1)   -- เผื่อที่ให้ปุ่มลากด้านขวา
            local dx, dy = 0, 0
            if pos.X < 0 then
                dx = -pos.X
            elseif pos.X + size.X + gripExtra > vp.X then
                dx = vp.X - (pos.X + size.X + gripExtra)
            end
            if pos.Y < 0 then
                dy = -pos.Y
            elseif pos.Y + 60 > vp.Y then
                dy = vp.Y - (pos.Y + 60)   -- เหลือแถบชื่อให้จับได้เสมอ
            end
            if dx ~= 0 or dy ~= 0 then
                holder.Position = UDim2.new(
                    holder.Position.X.Scale, holder.Position.X.Offset + dx,
                    holder.Position.Y.Scale, holder.Position.Y.Offset + dy)
            end
        end

        local function beginDrag(i)
            if not isPress(i) then return end
            if Toggles.LockUI and Toggles.LockUI.Value then return end
            -- ถ้ายังมีนิ้วเดิมลากอยู่จริง ไม่เริ่มซ้อน / ถ้าค้างจากรอบก่อน (ไม่ได้รับสัญญาณนิ้วยก) ให้เริ่มใหม่
            if dragging and startInput ~= i
                and startInput.UserInputState ~= Enum.UserInputState.End
                and startInput.UserInputState ~= Enum.UserInputState.Cancel then
                return
            end
            dragging, startInput = true, i
            startPos = holder.Position
            startMouse = xy(i)
            lastPos = startMouse
        end

        local function onMove(i)
            if not dragging then return end
            if Toggles.LockUI and Toggles.LockUI.Value then dragging = false return end
            local p = xy(i)
            local mine
            if isTouch(startInput) then
                -- ไม่พึ่งแค่การเทียบ object เดียวกัน (บางตัวรันส่ง object ใหม่มา) ใช้ตำแหน่งใกล้นิ้วเดิมช่วยด้วย
                mine = (i == startInput) or (isTouch(i) and (p - lastPos).Magnitude < 150)
            else
                mine = (i.UserInputType == Enum.UserInputType.MouseMovement)
            end
            if not mine then return end
            lastPos = p
            local d = p - startMouse
            holder.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y)
            clampOnScreen()
        end

        local function onEnd(i)
            if not dragging then return end
            if i == startInput then dragging = false return end
            if isTouch(startInput) then
                if isTouch(i) and (xy(i) - lastPos).Magnitude < 150 then dragging = false end
            elseif i.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = false
            end
        end

        local function makeHandle(name, size, position)
            local b = Instance.new("TextButton")
            b.Name = name
            b.Size = size
            b.Position = position
            b.BackgroundTransparency = 1
            b.Text = ""
            b.AutoButtonColor = false
            b.Active = true
            b.Selectable = false
            b.ZIndex = 999
            b.Parent = holder
            table.insert(dragConns, b.InputBegan:Connect(beginDrag))
            table.insert(dragConns, b.InputChanged:Connect(onMove))
            table.insert(dragConns, b.InputEnded:Connect(onEnd))
            return b
        end

        -- 1) แถบชื่อด้านบน (โปร่งใส)
        local handle = makeHandle("DRAGON_DragHandle", UDim2.new(1, 0, 0, TITLE_H), UDim2.new(0, 0, 0, 0))

        -- 2) ปุ่ม "ลาก" ข้างหน้าต่างด้านขวา : จับง่าย ไม่ชนกับปุ่มอื่นในเมนู
        local grip = makeHandle("DRAGON_Grip", UDim2.fromOffset(56, 40), UDim2.new(1, 6, 0, 0))
        grip.BackgroundTransparency = 0
        grip.BackgroundColor3 = Library.MainColor or Color3.fromRGB(28, 28, 28)
        grip.Text = "ลาก"
        grip.TextColor3 = Color3.fromRGB(255, 255, 255)
        grip.TextSize = 20
        grip.Font = Enum.Font.SourceSansBold
        local stroke = Instance.new("UIStroke")
        stroke.Color = Library.AccentColor or Color3.fromRGB(0, 85, 255)
        stroke.Thickness = 1.5
        stroke.Parent = grip

        -- ฟังสัญญาณรวมจาก UserInputService ด้วย (กันกรณีนิ้วเลื่อนออกนอกปุ่ม)
        table.insert(dragConns, UserInputService.InputChanged:Connect(onMove))
        table.insert(dragConns, UserInputService.InputEnded:Connect(onEnd))

        -- ซ่อนปุ่มลากตอนล็อก UI
        local function refreshGrip()
            grip.Visible = not (Toggles.LockUI and Toggles.LockUI.Value)
        end
        task.defer(function()
            if Toggles.LockUI then
                Toggles.LockUI:OnChanged(refreshGrip)
                refreshGrip()
            end
        end)

        Library:OnUnload(function()
            for _, c in ipairs(dragConns) do c:Disconnect() end
            handle:Destroy()
            grip:Destroy()
        end)
    end
end

local Tabs = {
    Legit    = Window:AddTab("หน้าหลัก"),
    Visuals  = Window:AddTab("ภาพ"),
    Rage     = Window:AddTab("ความโกรธ"),
    Misc     = Window:AddTab("เบ็ดเตล็ด"),
    Settings = Window:AddTab("การตั้งค่า"),
}

--------------------------------------------------
-- แท็บ หน้าหลัก : ฟาร์ม
--------------------------------------------------
local FarmBox = Tabs.Legit:AddLeftGroupbox("ฟาร์ม")

FarmBox:AddToggle("FlyLoot", {
    Text = "บินเก็บของอัตโนมัติ",
    Default = false,
    Tooltip = "บินไปเก็บไอเทมที่อยู่ใกล้ที่สุดเรื่อย ๆ จนหมดแมพ (ใช้ตอนเป็นผู้รอดชีวิต)",
})

-- เลือกความเร็วจากรายการ (ไม่ใช้แถบเลื่อน) ตัวเลข = studs ต่อวินาที
FarmBox:AddDropdown("FlyLootSpeed", {
    Text = "ความเร็วบิน",
    Values = { "ช้า — 30", "ปกติ — 60", "เร็ว — 100", "เร็วมาก — 150", "สุดๆ — 250" },
    Default = 3,
    Multi = false,
    Tooltip = "ถ้าบินเร็วแล้วโดนดึงกลับ/เก็บไม่ติด ให้ลดความเร็วลง",
})

-- คอลัมน์ขวาของหน้าหลัก : หัวข้อ ESP (ตัวหนังสือสีขาว)
local MainESP = Tabs.Legit:AddRightGroupbox("ESP")
pcall(function()
    for _, d in ipairs(MainESP.BoxOuter:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text == "ESP" then
            d.TextColor3 = Color3.fromRGB(255, 255, 255)
        end
    end
end)

MainESP:AddToggle("RoleESP", {
    Text = "มอง",
    Default = false,
    Tooltip = "มองบทบาทผู้เล่นทะลุกำแพง: นักฆ่า=แดง ผู้รอดชีวิต=น้ำเงิน คนล้ม=เหลือง",
})

MainESP:AddToggle("NameRoleESP", {
    Text = "มองชื่อผู้เล่น",
    Default = false,
    Tooltip = "แสดงชื่อเหนือหัวทะลุกำแพง: ผู้รอดชีวิต=น้ำเงิน นักฆ่า=แดง",
})

--------------------------------------------------
-- ซ้ายบน : [อีเอสพีศัตรู | การตั้งค่าอีเอสพี]  (หน้าตา UI เท่านั้น)
--------------------------------------------------
local EspBox      = Tabs.Visuals:AddLeftTabbox()
local EnemyESP    = EspBox:AddTab("อีเอสพีศัตรู")
local ESPSettings = EspBox:AddTab("การตั้งค่าอีเอสพี")

EnemyESP:AddToggle("Nametags", { Text = "ป้ายชื่อ", Default = true })
    :AddColorPicker("NametagsColor", { Default = Color3.fromRGB(255, 255, 255), Title = "ป้ายชื่อ" })

EnemyESP:AddToggle("DisplayDistance", { Text = "แสดงระยะทาง", Default = true })

EnemyESP:AddToggle("Boxes", { Text = "กล่อง", Default = true })
    :AddColorPicker("BoxesColor", { Default = Color3.fromRGB(255, 255, 255), Title = "กล่อง" })
    :AddColorPicker("BoxesOutline", { Default = Color3.fromRGB(255, 255, 255), Title = "ขอบกล่อง" })

EnemyESP:AddToggle("Healthbars", { Text = "แถบสุขภาพ", Default = true })
    :AddColorPicker("HealthbarsColor", { Default = Color3.fromRGB(140, 170, 255), Title = "แถบสุขภาพ" })

EnemyESP:AddToggle("OffscreenArrows", { Text = "ลูกศรนอกจอ", Default = true })
    :AddColorPicker("OffscreenArrowsColor", { Default = Color3.fromRGB(255, 0, 255), Title = "ลูกศรนอกจอ" })

--------------------------------------------------
-- ซ้ายล่าง : [ท้องถิ่น | ศัตรู]
--------------------------------------------------
local ChamsBox = Tabs.Visuals:AddLeftTabbox()
local LocalTab = ChamsBox:AddTab("ท้องถิ่น")
local EnemyTab = ChamsBox:AddTab("ศัตรู")

LocalTab:AddToggle("GunChams", { Text = "กัน ชัมส์", Default = true })
    :AddColorPicker("GunChamsColor", { Default = Color3.fromRGB(110, 40, 255), Title = "กัน ชัมส์" })
LocalTab:AddSlider("GunChamsTransparency", {
    Text = "ความโปร่งใสของ Gun Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("HandChams", { Text = "จามมือ", Default = true })
    :AddColorPicker("HandChamsColor", { Default = Color3.fromRGB(80, 30, 255), Title = "จามมือ" })
LocalTab:AddSlider("HandChamsTransparency", {
    Text = "ความโปร่งใสของ Hand Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("VisualizeLocalPlayer", { Text = "เห็นภาพ LocalPlayer", Default = true })
    :AddColorPicker("VisualizeLocalPlayerColor", { Default = Color3.fromRGB(80, 30, 255), Title = "LocalPlayer" })
LocalTab:AddSlider("LocalPlayerTransparency", {
    Text = "ความโปร่งใสของ LocalPlayer", Default = 78, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("UseCustomCharacterModel", { Text = "ใช้โมเดลตัวละครแบบกำหนดเอง", Default = false })
LocalTab:AddDropdown("SelectedCharacterModel", {
    Text = "โมเดลตัวละครที่เลือก",
    Values = { "เสื้อคลุม (กำหนดเอง)" },
    Default = 1,
    Multi = false,
})
LocalTab:AddSlider("CharacterModelTransparency", {
    Text = "ความโปร่งใสของโมเดลตัวละคร", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

--------------------------------------------------
-- ขวาบน : ครอสแฮร์
--------------------------------------------------
local Crosshair = Tabs.Visuals:AddRightGroupbox("ครอสแฮร์")

Crosshair:AddToggle("EnableCrosshair", { Text = "เปิดใช้งาน Crosshair", Default = true })
    :AddColorPicker("CrosshairColor", { Default = Color3.fromRGB(140, 0, 255), Title = "Crosshair" })
Crosshair:AddToggle("AttachToMouse", { Text = "แนบไปกับเมาส์", Default = true })
Crosshair:AddToggle("ShowCrosshairDot", { Text = "แสดงจุดเล็ง", Default = false })
Crosshair:AddSlider("CrosshairSize", {
    Text = "ขนาดเป้าเล็ง", Default = 7, Min = 0, Max = 100, Rounding = 0, Suffix = "px",
})
Crosshair:AddSlider("CrosshairSpacing", {
    Text = "ระยะห่างของ Crosshair", Default = 2, Min = 0, Max = 20, Rounding = 0, Suffix = "px",
})

--------------------------------------------------
-- ขวาล่าง : [เรนเดอร์ | โลก]
--------------------------------------------------
local WorldBox  = Tabs.Visuals:AddRightTabbox()
local RenderTab = WorldBox:AddTab("เรนเดอร์")
local WorldTab  = WorldBox:AddTab("โลก")

RenderTab:AddToggle("ColorCorrection", { Text = "การแก้ไขสี", Default = true })
    :AddColorPicker("ColorCorrectionColor", { Default = Color3.fromRGB(170, 150, 220), Title = "การแก้ไขสี" })
RenderTab:AddSlider("Brightness", {
    Text = "ความสว่าง", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Contrast", {
    Text = "ตัดกัน", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Saturation", {
    Text = "ความอิ่มตัว", Default = 65, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

RenderTab:AddToggle("Bloom", { Text = "บลูม", Default = false })
RenderTab:AddSlider("BloomIntensity", { Text = "ความเข้ม", Default = 12, Min = 0, Max = 40, Rounding = 0 })
RenderTab:AddSlider("BloomSize",      { Text = "ขนาด",     Default = 24, Min = 0, Max = 56, Rounding = 0 })
RenderTab:AddSlider("BloomThreshold", { Text = "เกณฑ์",    Default = 8,  Min = 0, Max = 40, Rounding = 0 })

--------------------------------------------------
-- แท็บ การตั้งค่า : ล็อก UI + ปรับขนาด UI
--------------------------------------------------
local UIGroup = Tabs.Settings:AddLeftGroupbox("ตั้งค่า UI")

-- แผ่นโปร่งใสคลุมแถบชื่อ เพื่อกันการลากย้ายของ Linoria ตอนล็อก
local lockOverlay = Instance.new("TextButton")
lockOverlay.Name = "DRAGON_LockOverlay"
lockOverlay.Size = UDim2.new(1, 0, 0, 26)
lockOverlay.BackgroundTransparency = 1
lockOverlay.Text = ""
lockOverlay.AutoButtonColor = false
lockOverlay.Active = true
lockOverlay.ZIndex = 1000
lockOverlay.Visible = false
if Window.Holder then lockOverlay.Parent = Window.Holder end

UIGroup:AddToggle("LockUI", { Text = "ล็อก UI (กันเผลอลากย้าย)", Default = false })
Toggles.LockUI:OnChanged(function()
    lockOverlay.Visible = Toggles.LockUI.Value
end)

UIGroup:AddSlider("UISize", {
    Text = "ขนาด UI", Default = uiScale, Min = 0.5, Max = 2, Rounding = 2, Suffix = "x",
})
Options.UISize:OnChanged(function()
    uiScale = Options.UISize.Value
    if scaleObj then scaleObj.Scale = uiScale end
end)

UIGroup:AddButton({
    Text = "รีเซ็ตขนาด / ตำแหน่ง",
    Func = function()
        Options.UISize:SetValue(defaultScale)
        if Window.Holder then Window.Holder.Position = UDim2.fromScale(0.5, 0.5) end
    end,
})

--==================================================
-- ฟังก์ชันการทำงาน
--==================================================
local connections, cleanups = {}, {}
local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end

--------------------------------------------------
-- Crosshair (ใช้ Drawing API)
--------------------------------------------------
local lines = {}
for i = 1, 4 do
    local l = Drawing.new("Line")
    l.Thickness = 1.5
    l.Visible = false
    lines[i] = l
end
local dot = Drawing.new("Circle")
dot.Radius = 2
dot.Filled = true
dot.NumSides = 16
dot.Visible = false

connect(RunService.RenderStepped, function()
    if not Toggles.EnableCrosshair.Value then
        for _, l in ipairs(lines) do l.Visible = false end
        dot.Visible = false
        return
    end

    local center = Toggles.AttachToMouse.Value
        and UserInputService:GetMouseLocation()
        or (Camera.ViewportSize / 2)

    local size  = Options.CrosshairSize.Value
    local gap   = Options.CrosshairSpacing.Value
    local color = Options.CrosshairColor.Value

    local dirs = { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) }
    for i, d in ipairs(dirs) do
        local l = lines[i]
        l.From = center + d * gap
        l.To   = center + d * (gap + size)
        l.Color = color
        l.Visible = size > 0
    end

    dot.Position = center
    dot.Color = color
    dot.Visible = Toggles.ShowCrosshairDot.Value
end)

table.insert(cleanups, function()
    for _, l in ipairs(lines) do l:Remove() end
    dot:Remove()
end)

--------------------------------------------------
-- Color Correction + Bloom (Lighting)
--------------------------------------------------
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "UI_ColorCorrection"
cc.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Name = "UI_Bloom"
bloom.Parent = Lighting

local function updateRender()
    cc.Enabled = Toggles.ColorCorrection.Value
    cc.Brightness = Options.Brightness.Value / 100
    cc.Contrast   = Options.Contrast.Value / 100
    cc.Saturation = Options.Saturation.Value / 100
    cc.TintColor  = Options.ColorCorrectionColor.Value

    bloom.Enabled   = Toggles.Bloom.Value
    bloom.Intensity = Options.BloomIntensity.Value / 10
    bloom.Size      = Options.BloomSize.Value
    bloom.Threshold = Options.BloomThreshold.Value / 10
end

for _, id in ipairs({ "ColorCorrection", "Bloom" }) do
    Toggles[id]:OnChanged(updateRender)
end
for _, id in ipairs({ "Brightness", "Contrast", "Saturation", "ColorCorrectionColor",
                      "BloomIntensity", "BloomSize", "BloomThreshold" }) do
    Options[id]:OnChanged(updateRender)
end
updateRender()

table.insert(cleanups, function()
    cc:Destroy()
    bloom:Destroy()
end)

--------------------------------------------------
-- Gun Chams / Hand Chams (viewmodel ของตัวเองบน Camera)
--------------------------------------------------
local original = setmetatable({}, { __mode = "k" })

local function isHandPart(part)
    local m = part:FindFirstAncestorWhichIsA("Model")
    while m do
        if m.Name:lower():find("arm") or m.Name:lower():find("hand") then return true end
        m = m:FindFirstAncestorWhichIsA("Model")
    end
    return false
end

local function paint(part, enabled, color, transparency)
    if enabled then
        if not original[part] then
            original[part] = { part.Material, part.Color, part.Transparency }
        end
        part.Material = Enum.Material.ForceField
        part.Color = color
        part.Transparency = transparency
    elseif original[part] then
        local o = original[part]
        part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        original[part] = nil
    end
end

local chamAcc = 0
connect(RunService.RenderStepped, function(dt)
    chamAcc += dt
    if chamAcc < 0.25 then return end   -- เดิมไล่ทุกชิ้นส่วนบนกล้องทุกเฟรม ทำให้เกมหน่วง
    chamAcc = 0
    for _, obj in ipairs(Camera:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name ~= "HumanoidRootPart" then
            if isHandPart(obj) then
                paint(obj, Toggles.HandChams.Value,
                    Options.HandChamsColor.Value, Options.HandChamsTransparency.Value / 100)
            else
                paint(obj, Toggles.GunChams.Value,
                    Options.GunChamsColor.Value, Options.GunChamsTransparency.Value / 100)
            end
        end
    end
end)

table.insert(cleanups, function()
    for part, o in pairs(original) do
        if part and part.Parent then
            part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        end
    end
end)

--------------------------------------------------
-- Visualize LocalPlayer (Highlight บนตัวละครตัวเอง)
--------------------------------------------------
local hl = Instance.new("Highlight")
hl.Name = "UI_LocalHighlight"
hl.DepthMode = Enum.HighlightDepthMode.Occluded
hl.OutlineTransparency = 1

connect(RunService.RenderStepped, function()
    local char = LocalPlayer.Character
    if Toggles.VisualizeLocalPlayer.Value and char then
        hl.Adornee = char
        hl.Parent = char
        hl.FillColor = Options.VisualizeLocalPlayerColor.Value
        hl.FillTransparency = Options.LocalPlayerTransparency.Value / 100
        hl.Enabled = true
    else
        hl.Enabled = false
    end
end)
table.insert(cleanups, function() hl:Destroy() end)

--------------------------------------------------
-- บินเก็บของ (แท็บ หน้าหลัก)
--  - ของในเกมคือโมเดลที่มีแท็ก "Loot" และมีพาร์ท "Border" เกมนับว่าเก็บเมื่อตัวละครแตะ Border
--    (เกมนี้ฝั่งฆาตกรจะไม่มีของให้เก็บ จึงทำงานเฉพาะตอนเป็นผู้รอดชีวิต)
--  - บินตรงไปหา Border ของที่ใกล้ที่สุดด้วยความเร็วที่เลือก ทะลุกำแพงได้ (ปิดการชนชั่วคราว)
--    พอเก็บแล้วไปชิ้นถัดไปทันที ถ้าถึงแล้วเก็บไม่ติดเกิน 1.2 วิ จะข้ามชิ้นนั้น 8 วิ
--  - ไม่บินตอนล้ม / ติดกับดัก / โดนอุ้ม และคืนค่าการชนให้เองเมื่อปิดปุ่มหรือไม่มีของเหลือ
--  - ถ้าใช้กับเกมอื่นที่ของไม่ได้ใช้แท็ก "Loot" ต้องแก้ GetTagged("Loot") และชื่อพาร์ท "Border"
--------------------------------------------------
do
    local CollectionService = game:GetService("CollectionService")

    local target                -- Border ของที่กำลังบินไปหา
    local arrivedAt             -- เวลาที่ไปถึงเป้าหมาย (รอให้เกมนับว่าเก็บแล้ว)
    local skip = {}             -- [Border] = เวลาที่ลองใหม่ได้
    local savedCollide = {}     -- [BasePart] = ค่า CanCollide เดิม
    local noclipOn = false

    local function flySpeed()
        local v = Options.FlyLootSpeed and Options.FlyLootSpeed.Value
        return tonumber(tostring(v):match("%d+")) or 100
    end

    local function lootValid(border)
        if not border or not border.Parent then return false end
        local loot = border.Parent
        return loot:IsDescendantOf(workspace) and not loot:GetAttribute("CollectedLocally")
    end

    local function pickTarget(root)
        local best, bestDist
        for _, loot in ipairs(CollectionService:GetTagged("Loot")) do
            if loot:IsA("Model") and loot:IsDescendantOf(workspace)
                and not loot:GetAttribute("CollectedLocally") then
                local border = loot:FindFirstChild("Border")
                if border and border:IsA("BasePart") and (skip[border] or 0) <= os.clock() then
                    local d = (border.Position - root.Position).Magnitude
                    if not bestDist or d < bestDist then
                        best, bestDist = border, d
                    end
                end
            end
        end
        return best
    end

    local function setNoclip(char, on)
        if on then
            if not char then return end
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    if savedCollide[part] == nil then savedCollide[part] = part.CanCollide end
                    part.CanCollide = false
                end
            end
            noclipOn = true
        elseif noclipOn then
            for part, was in pairs(savedCollide) do
                if part and part.Parent then part.CanCollide = was end
                savedCollide[part] = nil
            end
            noclipOn = false
        end
    end

    connect(RunService.Heartbeat, function(dt)
        dt = math.min(dt, 0.1)   -- กันกระโดดไกลตอนเฟรมสะดุด

        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum  = char and char:FindFirstChildOfClass("Humanoid")

        local active = Toggles.FlyLoot.Value
            and root and hum and hum.Health > 0
            and LocalPlayer:GetAttribute("TeamID") ~= "Killer"
            and not LocalPlayer:GetAttribute("Downed")
            and not LocalPlayer:GetAttribute("IsTrapped")
            and not LocalPlayer:GetAttribute("HeldByPlayer")

        if not active then
            target, arrivedAt = nil, nil
            setNoclip(char, false)
            return
        end

        if target and not lootValid(target) then
            target, arrivedAt = nil, nil
        end
        if not target then
            target = pickTarget(root)
            arrivedAt = nil
            if not target then
                setNoclip(char, false)   -- ไม่มีของเหลือ: คืนการชนกันตกพื้น
                return
            end
        end

        setNoclip(char, true)

        local pos = target.Position
        local delta = pos - root.Position
        local dist = delta.Magnitude
        local step = flySpeed() * dt
        local keepRot = root.CFrame - root.CFrame.Position

        if dist <= math.max(step, 1.5) then
            -- ถึงแล้ว: วางทับ Border เพื่อให้เกมนับว่าแตะ
            root.CFrame = CFrame.new(pos) * keepRot
            root.AssemblyLinearVelocity = Vector3.zero
            if not arrivedAt then
                arrivedAt = os.clock()
                if firetouchinterest then
                    pcall(function()
                        firetouchinterest(root, target, 0)
                        firetouchinterest(root, target, 1)
                    end)
                end
            elseif os.clock() - arrivedAt > 1.2 then
                skip[target] = os.clock() + 8   -- เก็บไม่ติด ข้ามไปก่อน
                target, arrivedAt = nil, nil
            end
        else
            root.CFrame = CFrame.new(root.Position + delta.Unit * step) * keepRot
            root.AssemblyLinearVelocity = Vector3.zero   -- ไม่ให้แรงโน้มถ่วงดึงลง
            arrivedAt = nil
        end
    end)

    table.insert(cleanups, function()
        setNoclip(LocalPlayer.Character, false)
    end)
end

--------------------------------------------------
-- มอง (ESP บทบาทผู้เล่น) : ไฮไลท์ทะลุกำแพงตามบทบาท
--  - บทบาทอ่านจาก Attribute "TeamID" ของผู้เล่น (Killer / Survivor) และ "Downed" ของคนล้ม
--  - นักฆ่า = แดง / ผู้รอดชีวิต = น้ำเงิน / คนล้ม = เหลือง
--  - คนที่ไม่ได้อยู่ในรอบ (ล็อบบี้) และคนที่หนีออกจากแมพแล้ว จะไม่มีไฮไลท์
--  - ไฮไลท์วางในที่ซ่อนของตัวรันสคริปต์ ปิดปุ่มแล้วลบหมดทันที
--------------------------------------------------
do
    local ROLE_COLORS = {
        Killer   = Color3.fromRGB(255, 40, 40),
        Survivor = Color3.fromRGB(40, 110, 255),
        Downed   = Color3.fromRGB(255, 215, 40),
    }
    local folder
    local highlights = {}   -- [Player] = Highlight
    local acc = 0

    local function getFolder()
        if folder and folder.Parent then return folder end
        local f = Instance.new("Folder")
        f.Name = "DragonRoleESP"
        local ok = pcall(function()
            f.Parent = (gethui and gethui()) or game:GetService("CoreGui")
        end)
        if not ok or not f.Parent then
            f.Parent = LocalPlayer:WaitForChild("PlayerGui")
        end
        folder = f
        return f
    end

    local function clear(p)
        local h = highlights[p]
        highlights[p] = nil
        if h then pcall(function() h:Destroy() end) end
    end

    local function clearAll()
        for p in pairs(highlights) do
            clear(p)
        end
        if folder then
            pcall(function() folder:Destroy() end)
            folder = nil
        end
    end

    local function roleOf(p)
        local team = p:GetAttribute("TeamID") or (p.Team and p.Team.Name)
        if team == "Killer" then return "Killer" end
        if team == "Survivor" then
            if p:GetAttribute("Escaped") then return nil end
            if p:GetAttribute("Downed") then return "Downed" end
            return "Survivor"
        end
        return nil
    end

    connect(RunService.Heartbeat, function(dt)
        acc += dt
        if acc < 0.2 then return end
        acc = 0

        if not Toggles.RoleESP.Value then
            if next(highlights) or folder then clearAll() end
            return
        end

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                local char = p.Character
                local role = char and char.Parent and roleOf(p)
                if role then
                    local h = highlights[p]
                    if not h or not h.Parent then
                        h = Instance.new("Highlight")
                        h.Name = "RoleESP"
                        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        h.FillTransparency = 0.5
                        h.OutlineTransparency = 0
                        h.Parent = getFolder()
                        highlights[p] = h
                    end
                    if h.Adornee ~= char then h.Adornee = char end   -- ตัวละครใหม่ (รีสปอน)
                    local c = ROLE_COLORS[role]
                    h.FillColor = c
                    h.OutlineColor = c
                else
                    clear(p)
                end
            end
        end

        for p in pairs(highlights) do
            if not p.Parent then clear(p) end   -- คนที่ออกจากเกมไปแล้ว
        end
    end)

    table.insert(cleanups, clearAll)
end

--------------------------------------------------
-- มองชื่อผู้เล่น : ชื่อเหนือหัวทะลุกำแพง สีตามบทบาท
--  - ผู้รอดชีวิต = น้ำเงิน / นักฆ่า = แดง (อ่านจาก Attribute "TeamID" ของผู้เล่น)
--  - คนที่ไม่ได้อยู่ในรอบ (ล็อบบี้) และคนที่หนีออกจากแมพแล้ว จะไม่มีป้ายชื่อ
--  - ป้ายวางในที่ซ่อนของตัวรันสคริปต์ ปิดปุ่มแล้วลบหมดทันที
--------------------------------------------------
do
    local NAME_COLORS = {
        Killer   = Color3.fromRGB(255, 40, 40),
        Survivor = Color3.fromRGB(40, 110, 255),
    }
    local folder
    local guis = {}   -- [Player] = { gui, label }
    local acc = 0

    local function getFolder()
        if folder and folder.Parent then return folder end
        local f = Instance.new("Folder")
        f.Name = "DragonNameESP"
        local ok = pcall(function()
            f.Parent = (gethui and gethui()) or game:GetService("CoreGui")
        end)
        if not ok or not f.Parent then
            f.Parent = LocalPlayer:WaitForChild("PlayerGui")
        end
        folder = f
        return f
    end

    local function makeGui()
        local gui = Instance.new("BillboardGui")
        gui.Name = "RoleName"
        gui.AlwaysOnTop = true
        gui.Size = UDim2.fromOffset(180, 28)
        gui.StudsOffset = Vector3.new(0, 3, 0)
        gui.MaxDistance = 2000
        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.BackgroundTransparency = 1
        label.Size = UDim2.fromScale(1, 1)
        label.Font = Enum.Font.SourceSansBold
        label.TextSize = 18
        label.TextStrokeTransparency = 0
        label.Parent = gui
        gui.Parent = getFolder()
        return { gui = gui, label = label }
    end

    local function clear(p)
        local d = guis[p]
        guis[p] = nil
        if d and d.gui then pcall(function() d.gui:Destroy() end) end
    end

    local function clearAll()
        for p in pairs(guis) do
            clear(p)
        end
        if folder then
            pcall(function() folder:Destroy() end)
            folder = nil
        end
    end

    local function roleOf(p)
        local team = p:GetAttribute("TeamID") or (p.Team and p.Team.Name)
        if team == "Killer" then return "Killer" end
        if team == "Survivor" and not p:GetAttribute("Escaped") then return "Survivor" end
        return nil
    end

    connect(RunService.Heartbeat, function(dt)
        acc += dt
        if acc < 0.2 then return end
        acc = 0

        if not Toggles.NameRoleESP.Value then
            if next(guis) or folder then clearAll() end
            return
        end

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                local char = p.Character
                local adornee = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
                local role = adornee and roleOf(p)
                if role then
                    local d = guis[p]
                    if not d or not d.gui.Parent then
                        d = makeGui()
                        guis[p] = d
                    end
                    if d.gui.Adornee ~= adornee then d.gui.Adornee = adornee end   -- ตัวละครใหม่ (รีสปอน)
                    d.label.Text = p.DisplayName
                    d.label.TextColor3 = NAME_COLORS[role]
                else
                    clear(p)
                end
            end
        end

        for p in pairs(guis) do
            if not p.Parent then clear(p) end   -- คนที่ออกจากเกมไปแล้ว
        end
    end)

    table.insert(cleanups, clearAll)
end

--------------------------------------------------
-- แตะ 3 นิ้ว 2 ครั้ง เพื่อเปิด/ปิดเมนู (มือถือ)
--   ใช้ท่าเดียวกันทั้งเปิดและปิด
--------------------------------------------------
local REQUIRED_FINGERS = 3
local REQUIRED_TAPS    = 2
local TAP_GAP          = 1.5   -- แตะครั้งที่ 2 ต้องตามมาภายในกี่วินาที

local touches, armed = {}, true
local tapCount, lastTap = 0, 0

local function count()
    local n = 0
    for input in pairs(touches) do
        if input.UserInputState == Enum.UserInputState.End
            or input.UserInputState == Enum.UserInputState.Cancel then
            touches[input] = nil
        else
            n += 1
        end
    end
    return n
end

connect(UserInputService.InputBegan, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    touches[input] = true

    if armed and count() >= REQUIRED_FINGERS then
        armed = false
        local now = os.clock()
        if now - lastTap > TAP_GAP then tapCount = 0 end
        lastTap = now
        tapCount += 1

        if tapCount >= REQUIRED_TAPS then
            tapCount = 0
            Library:Toggle()
        end
    end
end)

connect(UserInputService.InputEnded, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    touches[input] = nil
    if count() < REQUIRED_FINGERS then armed = true end   -- ต้องยกนิ้วก่อนถึงนับครั้งต่อไป
end)

--------------------------------------------------
-- เก็บกวาดตอนปิดสคริปต์
--------------------------------------------------
Library:OnUnload(function()
    for _, c in ipairs(connections) do c:Disconnect() end
    for _, f in ipairs(cleanups) do pcall(f) end
end)
