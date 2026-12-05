local SERVER = "https://nova.zynthire.workers.dev"
local LOADER_URL = "https://raw.githubusercontent.com/Zynthire/Nova/main/loader.lua"
local TOKEN_FILE = "Nova/license.dat"

if not game:IsLoaded() then
    game.Loaded:Wait()
end
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
while not player do
    task.wait()
    player = Players.LocalPlayer
end
local uid = tostring(player.UserId)

local function clientInfo()
    local exec = ""
    pcall(function()
        if identifyexecutor then
            local name, version = identifyexecutor()
            exec = tostring(name or "") .. (version and (" " .. tostring(version)) or "")
        end
    end)
    return "&name=" .. HttpService:UrlEncode(player.Name)
        .. "&display=" .. HttpService:UrlEncode(player.DisplayName)
        .. "&exec=" .. HttpService:UrlEncode(exec)
        .. "&place=" .. tostring(game.PlaceId)
        .. "&age=" .. tostring(player.AccountAge)
end

local function get(path)
    local ok, res = pcall(function()
        return game:HttpGet(SERVER .. path, true)
    end)
    if ok and type(res) == "string" then
        return res
    end
    return "NOVA_ERR:Couldn't reach the Nova server"
end

local function enc(s)
    return HttpService:UrlEncode(tostring(s))
end

local function readToken()
    local ok, data = pcall(function()
        return isfile(TOKEN_FILE) and readfile(TOKEN_FILE)
    end)
    if ok and type(data) == "string" then
        local savedUid, token = data:match("^(%d+):(%x+)$")
        if savedUid == uid then
            return token
        end
    end
    return nil
end

local function saveToken(token)
    pcall(function()
        if not isfolder("Nova") then
            makefolder("Nova")
        end
        writefile(TOKEN_FILE, uid .. ":" .. token)
    end)
end

local function clearToken()
    pcall(function()
        if isfile(TOKEN_FILE) then
            delfile(TOKEN_FILE)
        end
    end)
end

local function run(source)
    local fn, err = loadstring(source, "=Nova")
    if not fn then
        warn("Nova failed to compile: " .. tostring(err))
        return
    end
    getgenv().NovaLoaderSource = 'loadstring(game:HttpGet("' .. LOADER_URL .. '", true))()'
    fn()
end

local function tryLoad(token)
    local res = get("/load?uid=" .. enc(uid) .. "&token=" .. enc(token) .. clientInfo())
    if res:sub(1, 9) == "NOVA_ERR:" then
        local relogin = res:sub(10, 17) == "RELOGIN:"
        if relogin then
            clearToken()
            return res:sub(18), true
        end
        return res:sub(10), false
    end
    run(res)
    return true
end

local saved = readToken()
if saved then
    local ok, relogin = tryLoad(saved)
    if ok == true then
        return
    end
    if not relogin then
        warn("Nova: " .. tostring(ok))
        return
    end
end

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local DISCORD = "discord.gg/zfabFHKHJ8"
local C = {
    Bg = Color3.fromRGB(12, 12, 14),
    Panel = Color3.fromRGB(17, 17, 20),
    Field = Color3.fromRGB(21, 21, 25),
    Line = Color3.fromRGB(34, 34, 40),
    Text = Color3.fromRGB(238, 238, 242),
    Dim = Color3.fromRGB(145, 145, 155),
    Faint = Color3.fromRGB(82, 82, 92),
    Accent = Color3.fromRGB(139, 108, 255),
    AccentAlt = Color3.fromRGB(181, 125, 255),
    Bad = Color3.fromRGB(255, 99, 120),
    Good = Color3.fromRGB(110, 224, 150),
}
local W, H = 540, 360
local QUINT = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local function tween(obj, props, info)
    local t = TweenService:Create(obj, info or QUINT, props)
    t:Play()
    return t
end
local function new(class, props, children)
    local inst = Instance.new(class)
    for k, v in pairs(props) do
        if k ~= "Parent" then
            inst[k] = v
        end
    end
    for _, c in ipairs(children or {}) do
        c.Parent = inst
    end
    inst.Parent = props.Parent
    return inst
end
local function corner(r)
    return new("UICorner", { CornerRadius = UDim.new(0, r) })
end
local function stroke(color, t)
    return new("UIStroke", { Color = color, Transparency = t or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
local function font(label, family, weight)
    pcall(function()
        label.FontFace = Font.new("rbxasset://fonts/families/" .. family .. ".json", weight)
    end)
end
local function label(props)
    local l = new("TextLabel", {
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextColor3 = props.Color or C.Text,
        TextSize = props.Size or 14,
        Text = props.Text or "",
        TextXAlignment = props.AlignX or Enum.TextXAlignment.Left,
        TextYAlignment = props.AlignY or Enum.TextYAlignment.Center,
        TextWrapped = props.Wrap or false,
        Position = props.Pos or UDim2.new(),
        Size = props.Box or UDim2.new(1, 0, 0, 18),
        Parent = props.Parent,
    })
    font(l, "GothamSSm", props.Weight or Enum.FontWeight.Regular)
    return l
end

local gui = new("ScreenGui", { Name = "NovaKey", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999 })
pcall(function()
    gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not gui.Parent then
    gui.Parent = player:WaitForChild("PlayerGui")
end

local window = new("CanvasGroup", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(W, H),
    BackgroundColor3 = C.Bg,
    GroupTransparency = 1,
    Parent = gui,
}, { corner(20), stroke(C.Line) })
local scale = new("UIScale", { Scale = 0.95, Parent = window })

local noDrag = {}

local title = new("TextLabel", {
    Position = UDim2.fromOffset(30, 26),
    Size = UDim2.fromOffset(0, 32),
    AutomaticSize = Enum.AutomaticSize.X,
    BackgroundTransparency = 1,
    Text = "NOVA",
    Font = Enum.Font.GothamBlack,
    TextSize = 28,
    TextColor3 = Color3.new(1, 1, 1),
    Parent = window,
})
font(title, "Montserrat", Enum.FontWeight.ExtraBold)
local fade = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
    ColorSequenceKeypoint.new(0.35, Color3.new(1, 1, 1)),
    ColorSequenceKeypoint.new(1, C.Accent),
})
new("UIGradient", { Color = fade, Parent = title })
new("Frame", {
    Position = UDim2.new(0, 1, 1, 5),
    Size = UDim2.new(1, -1, 0, 2),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    Parent = title,
}, { corner(1), new("UIGradient", { Color = fade }) })

local close = new("TextButton", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -18, 0, 24),
    Size = UDim2.fromOffset(32, 32),
    BackgroundColor3 = C.Field,
    BackgroundTransparency = 1,
    AutoButtonColor = false,
    Text = "×",
    TextSize = 22,
    Font = Enum.Font.GothamMedium,
    TextColor3 = C.Faint,
    Parent = window,
}, { corner(10) })
close.MouseEnter:Connect(function()
    tween(close, { TextColor3 = C.Text, BackgroundTransparency = 0 })
end)
close.MouseLeave:Connect(function()
    tween(close, { TextColor3 = C.Faint, BackgroundTransparency = 1 })
end)
table.insert(noDrag, close)

local tabBar = new("Frame", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -60, 0, 24),
    Size = UDim2.fromOffset(176, 32),
    BackgroundColor3 = C.Panel,
    Parent = window,
}, { corner(10), stroke(C.Line) })
local tabPill = new("Frame", {
    Position = UDim2.fromOffset(3, 3),
    Size = UDim2.new(0.5, -3, 1, -6),
    BackgroundColor3 = C.Field,
    Parent = tabBar,
}, { corner(8), stroke(C.Line) })
table.insert(noDrag, tabBar)

local pages = {}
local tabButtons = {}
local current
local function showPage(name)
    if current == name then
        return
    end
    current = name
    for n, page in pairs(pages) do
        local on = n == name
        page.Visible = on
        tween(tabButtons[n], { TextColor3 = on and C.Text or C.Dim })
    end
    tween(tabPill, { Position = name == "Key" and UDim2.fromOffset(3, 3) or UDim2.new(0.5, 0, 0, 3) })
end
for i, name in ipairs({ "Key", "About" }) do
    local b = new("TextButton", {
        Position = UDim2.new((i - 1) * 0.5, 0, 0, 0),
        Size = UDim2.new(0.5, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = name,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = C.Dim,
        ZIndex = 2,
        Parent = tabBar,
    })
    font(b, "GothamSSm", Enum.FontWeight.Medium)
    tabButtons[name] = b
    b.MouseButton1Click:Connect(function()
        showPage(name)
    end)
end

local function page(name)
    local p = new("Frame", {
        Position = UDim2.fromOffset(30, 84),
        Size = UDim2.new(1, -60, 1, -114),
        BackgroundTransparency = 1,
        Visible = false,
        Parent = window,
    })
    pages[name] = p
    return p
end

local keyPage = page("Key")
label({ Parent = keyPage, Text = "Activate Nova", Size = 20, Weight = Enum.FontWeight.SemiBold, Pos = UDim2.fromOffset(0, 6), Box = UDim2.new(1, 0, 0, 24) })
label({ Parent = keyPage, Text = "Paste your key below. It locks to this Roblox account the first time you use it.", Color = C.Dim, Size = 13, Pos = UDim2.fromOffset(0, 34), Box = UDim2.new(1, 0, 0, 18) })

local field = new("Frame", {
    Position = UDim2.fromOffset(0, 68),
    Size = UDim2.new(1, 0, 0, 52),
    BackgroundColor3 = C.Field,
    Parent = keyPage,
}, { corner(14) })
local fieldStroke = stroke(C.Line)
fieldStroke.Parent = field
table.insert(noDrag, field)
local canPaste = type(getclipboard) == "function"
local box = new("TextBox", {
    Position = UDim2.fromOffset(18, 0),
    Size = UDim2.new(1, canPaste and -94 or -36, 1, 0),
    BackgroundTransparency = 1,
    Text = "",
    PlaceholderText = "NOVA-XXXX-XXXX-XXXX-XXXX",
    PlaceholderColor3 = C.Faint,
    TextColor3 = C.Text,
    Font = Enum.Font.Code,
    TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left,
    ClearTextOnFocus = false,
    ClipsDescendants = true,
    Parent = field,
})
font(box, "RobotoMono", Enum.FontWeight.Medium)
box.Focused:Connect(function()
    tween(fieldStroke, { Color = C.Accent })
end)
box.FocusLost:Connect(function()
    tween(fieldStroke, { Color = C.Line })
end)
if canPaste then
    local paste = new("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.fromOffset(64, 32),
        BackgroundColor3 = C.Bg,
        AutoButtonColor = false,
        Text = "Paste",
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = C.Dim,
        Parent = field,
    }, { corner(9), stroke(C.Line) })
    paste.MouseEnter:Connect(function()
        tween(paste, { TextColor3 = C.Text })
    end)
    paste.MouseLeave:Connect(function()
        tween(paste, { TextColor3 = C.Dim })
    end)
    paste.MouseButton1Click:Connect(function()
        local ok, clip = pcall(getclipboard)
        if ok and type(clip) == "string" then
            box.Text = clip:gsub("%s", "")
        end
    end)
end

local status = label({ Parent = keyPage, Text = "", Color = C.Bad, Size = 13, Weight = Enum.FontWeight.Medium, Pos = UDim2.fromOffset(0, 126), Box = UDim2.new(1, 0, 0, 16) })
status.TextTransparency = 1
local function setStatus(text, color)
    status.Text = text or ""
    status.TextColor3 = color or C.Bad
    status.TextTransparency = 1
    if text and text ~= "" then
        tween(status, { TextTransparency = 0 })
    end
end

local button = new("TextButton", {
    Position = UDim2.fromOffset(0, 148),
    Size = UDim2.new(1, 0, 0, 50),
    BackgroundColor3 = Color3.new(1, 1, 1),
    AutoButtonColor = false,
    Text = "",
    Parent = keyPage,
}, { corner(14) })
table.insert(noDrag, button)
local buttonGradient = new("UIGradient", { Color = ColorSequence.new(C.Accent, C.AccentAlt), Parent = button })
local buttonScale = new("UIScale", { Parent = button })
local buttonLabel = new("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "Continue",
    Font = Enum.Font.GothamBold,
    TextSize = 15,
    TextColor3 = Color3.new(1, 1, 1),
    Parent = button,
})
font(buttonLabel, "GothamSSm", Enum.FontWeight.SemiBold)
button.MouseEnter:Connect(function()
    tween(buttonGradient, { Offset = Vector2.new(0.2, 0) })
end)
button.MouseLeave:Connect(function()
    tween(buttonGradient, { Offset = Vector2.new(0, 0) })
    tween(buttonScale, { Scale = 1 })
end)
button.MouseButton1Down:Connect(function()
    tween(buttonScale, { Scale = 0.98 }, TweenInfo.new(0.08))
end)
button.MouseButton1Up:Connect(function()
    tween(buttonScale, { Scale = 1 })
end)

local function discordRow(parent, y)
    local row = new("Frame", {
        Position = UDim2.fromOffset(0, y),
        Size = UDim2.new(1, 0, 0, 20),
        BackgroundTransparency = 1,
        Parent = parent,
    })
    label({ Parent = row, Text = "Need a key?", Color = C.Faint, Size = 13, Box = UDim2.new(0, 84, 1, 0) })
    local link = new("TextButton", {
        Position = UDim2.fromOffset(84, 0),
        Size = UDim2.new(1, -84, 1, 0),
        BackgroundTransparency = 1,
        Text = DISCORD,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = C.Accent,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    font(link, "GothamSSm", Enum.FontWeight.SemiBold)
    link.MouseEnter:Connect(function()
        tween(link, { TextColor3 = C.AccentAlt })
    end)
    link.MouseLeave:Connect(function()
        tween(link, { TextColor3 = C.Accent })
    end)
    link.MouseButton1Click:Connect(function()
        local ok = pcall(function()
            setclipboard("https://" .. DISCORD)
        end)
        link.Text = ok and "Copied invite" or DISCORD
        task.delay(1.5, function()
            link.Text = DISCORD
        end)
    end)
    table.insert(noDrag, link)
end
discordRow(keyPage, 214)

local aboutPage = page("About")
label({ Parent = aboutPage, Text = "What is Nova", Size = 20, Weight = Enum.FontWeight.SemiBold, Pos = UDim2.fromOffset(0, 6), Box = UDim2.new(1, 0, 0, 24) })
label({
    Parent = aboutPage,
    Text = "A Bedwars script made to stay low key while still giving you an edge. Open the menu with Right Shift, turn on what you want, and your settings save on their own.",
    Color = C.Dim,
    Size = 13,
    Wrap = true,
    AlignY = Enum.TextYAlignment.Top,
    Pos = UDim2.fromOffset(0, 34),
    Box = UDim2.new(1, 0, 0, 36),
})
local grid = new("Frame", {
    Position = UDim2.fromOffset(0, 82),
    Size = UDim2.new(1, 0, 0, 124),
    BackgroundTransparency = 1,
    Parent = aboutPage,
}, {
    new("UIGridLayout", {
        CellSize = UDim2.new(0.5, -5, 0, 57),
        CellPadding = UDim2.fromOffset(10, 10),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }),
})
local features = {
    { "Combat", "Kill Aura, Reach, Hitboxes, Aim Assist" },
    { "Render", "ESP, Nametags, Generator ESP, Skins" },
    { "Utility", "Staff Detector, Auto Queue, Chest Steal" },
    { "World", "Custom sky, lighting and FPS boosts" },
}
for i, f in ipairs(features) do
    local card = new("Frame", {
        LayoutOrder = i,
        BackgroundColor3 = C.Panel,
        Parent = grid,
    }, { corner(12), stroke(C.Line) })
    new("Frame", {
        Position = UDim2.fromOffset(14, 14),
        Size = UDim2.fromOffset(6, 6),
        BackgroundColor3 = C.Accent,
        Parent = card,
    }, { corner(3) })
    label({ Parent = card, Text = f[1], Size = 14, Weight = Enum.FontWeight.SemiBold, Pos = UDim2.fromOffset(28, 8), Box = UDim2.new(1, -36, 0, 18) })
    label({ Parent = card, Text = f[2], Color = C.Dim, Size = 12, Pos = UDim2.fromOffset(14, 30), Box = UDim2.new(1, -24, 0, 16) })
end
discordRow(aboutPage, 214)

showPage("Key")

tween(window, { GroupTransparency = 0 }, TweenInfo.new(0.3, Enum.EasingStyle.Quint))
tween(scale, { Scale = 1 }, TweenInfo.new(0.35, Enum.EasingStyle.Back))

local function over(obj, pos)
    local p, s = obj.AbsolutePosition, obj.AbsoluteSize
    return obj.Visible ~= false and pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
end
local function blocked(pos)
    for _, obj in ipairs(noDrag) do
        if obj.Parent and over(obj, pos) then
            local p = obj.Parent
            while p and p ~= window do
                if p:IsA("GuiObject") and not p.Visible then
                    break
                end
                p = p.Parent
            end
            if p == window then
                return true
            end
        end
    end
    return false
end

local connections = {}
local dragging, dragStart, startPos
local target = window.Position
window.InputBegan:Connect(function(input)
    local t = input.UserInputType
    local pos = Vector2.new(input.Position.X, input.Position.Y)
    if t == Enum.UserInputType.MouseButton2
        or ((t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) and not blocked(pos)) then
        dragging = t
        dragStart = input.Position
        startPos = target
    end
end)
connections[#connections + 1] = UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        target = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)
connections[#connections + 1] = UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == dragging then
        dragging = nil
    end
end)
connections[#connections + 1] = RunService.RenderStepped:Connect(function(dt)
    window.Position = window.Position:Lerp(target, 1 - math.exp(-dt * 22))
end)

local busy, closing = false, false
local function closeUi()
    if closing then
        return
    end
    closing = true
    tween(window, { GroupTransparency = 1 }, TweenInfo.new(0.2, Enum.EasingStyle.Quint))
    tween(scale, { Scale = 0.96 }, TweenInfo.new(0.2, Enum.EasingStyle.Quint))
    task.delay(0.22, function()
        for _, c in ipairs(connections) do
            c:Disconnect()
        end
        gui:Destroy()
    end)
end
close.MouseButton1Click:Connect(closeUi)

local function shake()
    local base = target
    for _, x in ipairs({ -8, 7, -5, 3, -1, 0 }) do
        target = base + UDim2.fromOffset(x, 0)
        task.wait(0.035)
    end
    target = base
end

local function setBusy(on, text)
    busy = on
    buttonLabel.Text = text
    if on then
        task.spawn(function()
            local i = 0
            while busy do
                i = i % 3 + 1
                buttonLabel.Text = text .. string.rep(".", i)
                task.wait(0.3)
            end
        end)
    end
end

local function submit()
    if busy or closing then
        return
    end
    local key = box.Text:gsub("%s", ""):upper()
    if key == "" then
        setStatus("Enter your key first")
        task.spawn(shake)
        return
    end
    setStatus("")
    setBusy(true, "Checking")
    local res = get("/redeem?key=" .. enc(key) .. "&uid=" .. enc(uid) .. clientInfo())
    if res:sub(1, 8) == "NOVA_OK:" then
        local token = res:sub(9)
        saveToken(token)
        setBusy(false, "Welcome")
        buttonGradient.Color = ColorSequence.new(C.Good, C.Good)
        setStatus("Key accepted", C.Good)
        task.wait(0.55)
        closeUi()
        local ok, err = tryLoad(token)
        if ok ~= true then
            warn("Nova: " .. tostring(err))
        end
        return
    end
    setBusy(false, "Continue")
    setStatus(res:sub(1, 9) == "NOVA_ERR:" and res:sub(10) or "Something went wrong, try again")
    task.spawn(shake)
end
button.MouseButton1Click:Connect(submit)
box.FocusLost:Connect(function(enter)
    if enter then
        submit()
    end
end)
