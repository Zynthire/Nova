-- Nova loader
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

-- extra info shown on the admin page next to the key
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
    -- auto-inject re-runs this loader in the next server instead of saving Nova to disk
    getgenv().NovaLoaderSource = 'loadstring(game:HttpGet("' .. LOADER_URL .. '", true))()'
    fn()
end

-- returns true when Nova was loaded, or an error message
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

-- already activated: load straight away, no prompt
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

-- ---------- key prompt (first run only) ----------
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local C = {
    Bg = Color3.fromRGB(14, 14, 16),
    Card = Color3.fromRGB(22, 22, 25),
    Line = Color3.fromRGB(40, 40, 46),
    Text = Color3.fromRGB(236, 236, 240),
    Dim = Color3.fromRGB(150, 150, 158),
    Faint = Color3.fromRGB(96, 96, 104),
    Accent = Color3.fromRGB(139, 108, 255),
    AccentAlt = Color3.fromRGB(176, 120, 255),
    Bad = Color3.fromRGB(255, 96, 118),
    Good = Color3.fromRGB(110, 224, 150),
}
local EASE = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local function tween(obj, props, info)
    local t = TweenService:Create(obj, info or EASE, props)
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
local function setFont(label, weight)
    pcall(function()
        label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", weight or Enum.FontWeight.Regular)
    end)
end

local gui = new("ScreenGui", { Name = "NovaKey", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
pcall(function()
    gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not gui.Parent then
    gui.Parent = player:WaitForChild("PlayerGui")
end

-- soft shadow under the card
local shadow = new("ImageLabel", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(372 + 60, 236 + 60),
    BackgroundTransparency = 1,
    Image = "rbxassetid://6014261993",
    ImageColor3 = Color3.new(0, 0, 0),
    ImageTransparency = 1,
    ScaleType = Enum.ScaleType.Slice,
    SliceCenter = Rect.new(49, 49, 450, 450),
    Parent = gui,
})

local window = new("CanvasGroup", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(372, 236),
    BackgroundColor3 = C.Bg,
    GroupTransparency = 1,
    Parent = gui,
}, { corner(16), stroke(C.Line) })
local scale = new("UIScale", { Scale = 0.94, Parent = window })

-- faint accent glow along the top edge
new("Frame", {
    Size = UDim2.new(1, 0, 0, 90),
    BackgroundColor3 = C.Accent,
    BorderSizePixel = 0,
    Parent = window,
}, {
    new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.86),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }),
})

-- header (also a drag handle for left click)
local header = new("Frame", {
    Size = UDim2.new(1, 0, 0, 58),
    BackgroundTransparency = 1,
    Parent = window,
})
local title = new("TextLabel", {
    Position = UDim2.fromOffset(24, 20),
    Size = UDim2.fromOffset(0, 24),
    AutomaticSize = Enum.AutomaticSize.X,
    BackgroundTransparency = 1,
    Text = "NOVA",
    Font = Enum.Font.GothamBold,
    TextSize = 22,
    TextColor3 = Color3.new(1, 1, 1),
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = header,
})
pcall(function()
    title.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
end)
local fade = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
    ColorSequenceKeypoint.new(0.35, Color3.new(1, 1, 1)),
    ColorSequenceKeypoint.new(1, C.Accent),
})
new("UIGradient", { Color = fade, Parent = title })
new("Frame", {
    Position = UDim2.new(0, 1, 1, 4),
    Size = UDim2.new(1, -1, 0, 2),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    Parent = title,
}, { corner(1), new("UIGradient", { Color = fade }) })

local badge = new("TextLabel", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 0, 0, 33),
    Size = UDim2.fromOffset(0, 20),
    AutomaticSize = Enum.AutomaticSize.X,
    BackgroundColor3 = C.Card,
    Text = "  ACTIVATION  ",
    Font = Enum.Font.GothamBold,
    TextSize = 10,
    TextColor3 = C.Dim,
    Parent = header,
}, { corner(10), stroke(C.Line) })
title:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
    badge.Position = UDim2.new(0, 24 + title.AbsoluteSize.X + 12, 0, 33)
end)
badge.Position = UDim2.new(0, 24 + title.AbsoluteSize.X + 12, 0, 33)

local close = new("TextButton", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -14, 0, 14),
    Size = UDim2.fromOffset(28, 28),
    BackgroundColor3 = C.Card,
    BackgroundTransparency = 1,
    AutoButtonColor = false,
    Text = "×",
    Font = Enum.Font.GothamMedium,
    TextSize = 20,
    TextColor3 = C.Faint,
    Parent = header,
}, { corner(8) })
close.MouseEnter:Connect(function()
    tween(close, { BackgroundTransparency = 0, TextColor3 = C.Text })
end)
close.MouseLeave:Connect(function()
    tween(close, { BackgroundTransparency = 1, TextColor3 = C.Faint })
end)

local subtitle = new("TextLabel", {
    Position = UDim2.fromOffset(24, 66),
    Size = UDim2.new(1, -48, 0, 16),
    BackgroundTransparency = 1,
    Text = "Enter your key to activate Nova on this account.",
    Font = Enum.Font.Gotham,
    TextSize = 13,
    TextColor3 = C.Dim,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = window,
})
setFont(subtitle)

-- key field
local field = new("Frame", {
    Position = UDim2.fromOffset(24, 94),
    Size = UDim2.new(1, -48, 0, 44),
    BackgroundColor3 = C.Card,
    Parent = window,
}, { corner(10) })
local fieldStroke = stroke(C.Line)
fieldStroke.Parent = field
local box = new("TextBox", {
    Position = UDim2.fromOffset(14, 0),
    Size = UDim2.new(1, -28, 1, 0),
    BackgroundTransparency = 1,
    Text = "",
    PlaceholderText = "NOVA-XXXX-XXXX-XXXX-XXXX",
    PlaceholderColor3 = C.Faint,
    TextColor3 = C.Text,
    Font = Enum.Font.Code,
    TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left,
    ClearTextOnFocus = false,
    Parent = field,
})
box.Focused:Connect(function()
    tween(fieldStroke, { Color = C.Accent })
end)
box.FocusLost:Connect(function()
    tween(fieldStroke, { Color = C.Line })
end)

local status = new("TextLabel", {
    Position = UDim2.fromOffset(24, 144),
    Size = UDim2.new(1, -48, 0, 16),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.Gotham,
    TextSize = 12,
    TextColor3 = C.Bad,
    TextTransparency = 1,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = window,
})
setFont(status, Enum.FontWeight.Medium)
local function setStatus(text, color)
    status.Text = text or ""
    status.TextColor3 = color or C.Bad
    status.TextTransparency = 1
    if text and text ~= "" then
        tween(status, { TextTransparency = 0 })
    end
end

-- activate button
local button = new("TextButton", {
    Position = UDim2.fromOffset(24, 166),
    Size = UDim2.new(1, -48, 0, 42),
    BackgroundColor3 = Color3.new(1, 1, 1),
    AutoButtonColor = false,
    Text = "",
    Parent = window,
}, { corner(10) })
local buttonGradient = new("UIGradient", {
    Color = ColorSequence.new(C.Accent, C.AccentAlt),
    Parent = button,
})
local buttonScale = new("UIScale", { Parent = button })
local buttonLabel = new("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "Activate",
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextColor3 = Color3.new(1, 1, 1),
    Parent = button,
})
button.MouseEnter:Connect(function()
    tween(buttonGradient, { Offset = Vector2.new(0.15, 0) })
end)
button.MouseLeave:Connect(function()
    tween(buttonGradient, { Offset = Vector2.new(0, 0) })
    tween(buttonScale, { Scale = 1 })
end)
button.MouseButton1Down:Connect(function()
    tween(buttonScale, { Scale = 0.97 }, TweenInfo.new(0.08))
end)
button.MouseButton1Up:Connect(function()
    tween(buttonScale, { Scale = 1 })
end)

-- footer
local footer = new("TextLabel", {
    Position = UDim2.new(0, 24, 1, -22),
    Size = UDim2.new(1, -48, 0, 14),
    BackgroundTransparency = 1,
    Text = "@" .. player.Name,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextColor3 = C.Faint,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = window,
})
setFont(footer)
local hint = footer:Clone()
hint.Text = "Right click + drag to move"
hint.TextXAlignment = Enum.TextXAlignment.Right
hint.Parent = window

-- open animation
tween(window, { GroupTransparency = 0 }, TweenInfo.new(0.28, Enum.EasingStyle.Quint))
tween(scale, { Scale = 1 }, TweenInfo.new(0.32, Enum.EasingStyle.Back))
tween(shadow, { ImageTransparency = 0.55 }, TweenInfo.new(0.32, Enum.EasingStyle.Quint))

-- dragging: hold right click anywhere on the window, or left click on the top bar
local dragging, dragStart, startPos
local target = window.Position
local function beginDrag(input)
    dragging = input.UserInputType
    dragStart = input.Position
    startPos = target
end
window.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        beginDrag(input)
    end
end)
header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        beginDrag(input)
    end
end)
local connections = {}
connections[#connections + 1] = UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        target = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
connections[#connections + 1] = UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == dragging then
        dragging = nil
    end
end)
connections[#connections + 1] = RunService.RenderStepped:Connect(function(dt)
    local a = 1 - math.exp(-dt * 22) -- smooth follow
    window.Position = window.Position:Lerp(target, a)
    shadow.Position = window.Position
end)

local closing = false
local function closeUi()
    if closing then
        return
    end
    closing = true
    tween(window, { GroupTransparency = 1 }, TweenInfo.new(0.2, Enum.EasingStyle.Quint))
    tween(scale, { Scale = 0.96 }, TweenInfo.new(0.2, Enum.EasingStyle.Quint))
    tween(shadow, { ImageTransparency = 1 }, TweenInfo.new(0.2, Enum.EasingStyle.Quint))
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
    for _, x in ipairs({ -8, 7, -5, 4, -2, 0 }) do
        target = base + UDim2.fromOffset(x, 0)
        task.wait(0.035)
    end
    target = base
end

local busy = false
local function dots(text)
    local i = 0
    task.spawn(function()
        while busy do
            i = i % 3 + 1
            buttonLabel.Text = text .. string.rep(".", i)
            task.wait(0.3)
        end
    end)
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
    busy = true
    setStatus("")
    dots("Checking")
    local res = get("/redeem?key=" .. enc(key) .. "&uid=" .. enc(uid) .. clientInfo())
    if res:sub(1, 8) == "NOVA_OK:" then
        local token = res:sub(9)
        saveToken(token)
        busy = false
        buttonLabel.Text = "Activated"
        buttonGradient.Color = ColorSequence.new(C.Good, C.Good) -- ColorSequence can't be tweened
        setStatus("Key accepted - loading Nova", C.Good)
        task.wait(0.5)
        closeUi()
        local ok, err = tryLoad(token)
        if ok ~= true then
            warn("Nova: " .. tostring(err))
        end
        return
    end
    busy = false
    task.wait()
    buttonLabel.Text = "Activate"
    setStatus(res:sub(1, 9) == "NOVA_ERR:" and res:sub(10) or "Something went wrong, try again")
    task.spawn(shake)
end
button.MouseButton1Click:Connect(submit)
box.FocusLost:Connect(function(enter)
    if enter then
        submit()
    end
end)
