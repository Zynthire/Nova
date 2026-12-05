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
    Bg = Color3.fromRGB(12, 12, 14),
    Field = Color3.fromRGB(20, 20, 23),
    Line = Color3.fromRGB(34, 34, 40),
    Text = Color3.fromRGB(238, 238, 242),
    Dim = Color3.fromRGB(140, 140, 150),
    Faint = Color3.fromRGB(80, 80, 90),
    Accent = Color3.fromRGB(139, 108, 255),
    AccentAlt = Color3.fromRGB(181, 125, 255),
    Bad = Color3.fromRGB(255, 99, 120),
    Good = Color3.fromRGB(110, 224, 150),
}
local W, H = 320, 232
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

local gui = new("ScreenGui", { Name = "NovaKey", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999 })
pcall(function()
    gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not gui.Parent then
    gui.Parent = player:WaitForChild("PlayerGui")
end

local shadow = new("ImageLabel", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(W + 70, H + 70),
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
    Size = UDim2.fromOffset(W, H),
    BackgroundColor3 = C.Bg,
    GroupTransparency = 1,
    Parent = gui,
}, { corner(18), stroke(C.Line) })
local scale = new("UIScale", { Scale = 0.95, Parent = window })

-- loading bar: a thin accent sweep along the top edge while checking
local bar = new("Frame", {
    Size = UDim2.new(0.35, 0, 0, 2),
    Position = UDim2.new(-0.35, 0, 0, 0),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    Visible = false,
    Parent = window,
}, {
    new("UIGradient", {
        Color = ColorSequence.new(C.Accent, C.AccentAlt),
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.5, 0),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }),
})

-- drag area (top of the card) with a small grab pill
local top = new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = window })
new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 10),
    Size = UDim2.fromOffset(34, 4),
    BackgroundColor3 = C.Line,
    BorderSizePixel = 0,
    Parent = top,
}, { corner(2) })

local close = new("TextButton", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -12, 0, 12),
    Size = UDim2.fromOffset(24, 24),
    BackgroundTransparency = 1,
    AutoButtonColor = false,
    Text = "×",
    TextSize = 18,
    Font = Enum.Font.GothamMedium,
    TextColor3 = C.Faint,
    Parent = window,
})
close.MouseEnter:Connect(function()
    tween(close, { TextColor3 = C.Text })
end)
close.MouseLeave:Connect(function()
    tween(close, { TextColor3 = C.Faint })
end)

-- wordmark
local title = new("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 34),
    Size = UDim2.fromOffset(0, 26),
    AutomaticSize = Enum.AutomaticSize.X,
    BackgroundTransparency = 1,
    Text = "NOVA",
    Font = Enum.Font.GothamBlack,
    TextSize = 24,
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
    Position = UDim2.new(0, 1, 1, 4),
    Size = UDim2.new(1, -1, 0, 2),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    Parent = title,
}, { corner(1), new("UIGradient", { Color = fade }) })

local subtitle = new("TextLabel", {
    Position = UDim2.fromOffset(0, 72),
    Size = UDim2.new(1, 0, 0, 16),
    BackgroundTransparency = 1,
    Text = "Enter your key to continue",
    Font = Enum.Font.Gotham,
    TextSize = 13,
    TextColor3 = C.Dim,
    Parent = window,
})
font(subtitle, "GothamSSm", Enum.FontWeight.Regular)

-- key field (with paste button when the executor can read the clipboard)
local field = new("Frame", {
    Position = UDim2.fromOffset(20, 102),
    Size = UDim2.new(1, -40, 0, 46),
    BackgroundColor3 = C.Field,
    Parent = window,
}, { corner(12) })
local fieldStroke = stroke(C.Line)
fieldStroke.Parent = field
local canPaste = type(getclipboard) == "function"
local box = new("TextBox", {
    Position = UDim2.fromOffset(14, 0),
    Size = UDim2.new(1, canPaste and -76 or -28, 1, 0),
    BackgroundTransparency = 1,
    Text = "",
    PlaceholderText = "NOVA-XXXX-XXXX-XXXX-XXXX",
    PlaceholderColor3 = C.Faint,
    TextColor3 = C.Text,
    Font = Enum.Font.Code,
    TextSize = 14,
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
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(54, 28),
        BackgroundColor3 = C.Bg,
        AutoButtonColor = false,
        Text = "Paste",
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = C.Dim,
        Parent = field,
    }, { corner(8), stroke(C.Line) })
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

-- status line between the field and the button
local status = new("TextLabel", {
    Position = UDim2.fromOffset(0, 154),
    Size = UDim2.new(1, 0, 0, 14),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.Gotham,
    TextSize = 12,
    TextColor3 = C.Bad,
    TextTransparency = 1,
    Parent = window,
})
font(status, "GothamSSm", Enum.FontWeight.Medium)
local function setStatus(text, color)
    status.Text = text or ""
    status.TextColor3 = color or C.Bad
    status.TextTransparency = 1
    if text and text ~= "" then
        tween(status, { TextTransparency = 0 })
    end
end

local button = new("TextButton", {
    Position = UDim2.fromOffset(20, 174),
    Size = UDim2.new(1, -40, 0, 42),
    BackgroundColor3 = Color3.new(1, 1, 1),
    AutoButtonColor = false,
    Text = "",
    Parent = window,
}, { corner(12) })
local buttonGradient = new("UIGradient", { Color = ColorSequence.new(C.Accent, C.AccentAlt), Parent = button })
local buttonScale = new("UIScale", { Parent = button })
local buttonLabel = new("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "Continue",
    Font = Enum.Font.GothamBold,
    TextSize = 14,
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
    tween(buttonScale, { Scale = 0.97 }, TweenInfo.new(0.08))
end)
button.MouseButton1Up:Connect(function()
    tween(buttonScale, { Scale = 1 })
end)

-- open animation
tween(window, { GroupTransparency = 0 }, TweenInfo.new(0.3, Enum.EasingStyle.Quint))
tween(scale, { Scale = 1 }, TweenInfo.new(0.35, Enum.EasingStyle.Back))
tween(shadow, { ImageTransparency = 0.5 }, TweenInfo.new(0.35, Enum.EasingStyle.Quint))

-- dragging: hold right click anywhere on the card, or left click on the top strip
local connections = {}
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
top.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        beginDrag(input)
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

local busy, closing = false, false
local sweep = 0
connections[#connections + 1] = RunService.RenderStepped:Connect(function(dt)
    window.Position = window.Position:Lerp(target, 1 - math.exp(-dt * 22))
    shadow.Position = window.Position
    if busy then
        sweep = (sweep + dt * 0.9) % 1
        bar.Position = UDim2.new(-0.35 + sweep * 1.35, 0, 0, 0)
    end
end)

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
    for _, x in ipairs({ -7, 6, -4, 3, -1, 0 }) do
        target = base + UDim2.fromOffset(x, 0)
        task.wait(0.035)
    end
    target = base
end

local function setBusy(on, label)
    busy = on
    bar.Visible = on
    sweep = 0
    buttonLabel.Text = label
    tween(buttonLabel, { TextTransparency = on and 0.35 or 0 })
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
