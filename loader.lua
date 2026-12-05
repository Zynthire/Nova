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
    local res = get("/load?uid=" .. enc(uid) .. "&token=" .. enc(token))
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
local ACCENT = Color3.fromRGB(139, 108, 255)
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

local gui = new("ScreenGui", { Name = "NovaKey", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999 })
pcall(function()
    gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not gui.Parent then
    gui.Parent = player:WaitForChild("PlayerGui")
end

local window = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(340, 196),
    BackgroundColor3 = Color3.fromRGB(16, 16, 17),
    Parent = gui,
}, { corner(14), stroke(Color3.fromRGB(38, 38, 41)) })

local title = new("TextLabel", {
    Position = UDim2.fromOffset(22, 18),
    Size = UDim2.fromOffset(0, 24),
    AutomaticSize = Enum.AutomaticSize.X,
    BackgroundTransparency = 1,
    Text = "NOVA",
    Font = Enum.Font.GothamBold,
    TextSize = 22,
    TextColor3 = Color3.new(1, 1, 1),
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = window,
})
pcall(function()
    title.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
end)
local fade = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
    ColorSequenceKeypoint.new(0.35, Color3.new(1, 1, 1)),
    ColorSequenceKeypoint.new(1, ACCENT),
})
new("UIGradient", { Color = fade, Parent = title })
new("Frame", {
    Position = UDim2.new(0, 1, 1, 4),
    Size = UDim2.new(1, -1, 0, 2),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    Parent = title,
}, { corner(1), new("UIGradient", { Color = fade }) })

new("TextLabel", {
    Position = UDim2.fromOffset(22, 52),
    Size = UDim2.new(1, -44, 0, 16),
    BackgroundTransparency = 1,
    Text = "Enter your key to activate Nova on this account.",
    Font = Enum.Font.Gotham,
    TextSize = 12,
    TextColor3 = Color3.fromRGB(160, 160, 164),
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = window,
})

local boxStroke = stroke(Color3.fromRGB(38, 38, 41))
local box = new("TextBox", {
    Position = UDim2.fromOffset(22, 80),
    Size = UDim2.new(1, -44, 0, 36),
    BackgroundColor3 = Color3.fromRGB(27, 27, 29),
    Text = "",
    PlaceholderText = "NOVA-XXXX-XXXX-XXXX-XXXX",
    PlaceholderColor3 = Color3.fromRGB(106, 106, 110),
    TextColor3 = Color3.fromRGB(235, 235, 237),
    Font = Enum.Font.Code,
    TextSize = 14,
    ClearTextOnFocus = false,
    Parent = window,
}, { corner(9), boxStroke })
box.Focused:Connect(function()
    boxStroke.Color = ACCENT
end)
box.FocusLost:Connect(function()
    boxStroke.Color = Color3.fromRGB(38, 38, 41)
end)

local status = new("TextLabel", {
    Position = UDim2.fromOffset(22, 122),
    Size = UDim2.new(1, -44, 0, 16),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.Gotham,
    TextSize = 12,
    TextColor3 = Color3.fromRGB(255, 96, 118),
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = window,
})

local button = new("TextButton", {
    Position = UDim2.fromOffset(22, 144),
    Size = UDim2.new(1, -44, 0, 34),
    BackgroundColor3 = ACCENT,
    AutoButtonColor = false,
    Text = "Activate",
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextColor3 = Color3.new(1, 1, 1),
    Parent = window,
}, { corner(9) })
button.MouseEnter:Connect(function()
    TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = ACCENT:Lerp(Color3.new(1, 1, 1), 0.12) }):Play()
end)
button.MouseLeave:Connect(function()
    TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = ACCENT }):Play()
end)

local busy = false
local function submit()
    if busy then
        return
    end
    local key = box.Text:gsub("%s", ""):upper()
    if key == "" then
        status.Text = "Enter your key"
        return
    end
    busy = true
    button.Text = "Checking..."
    status.Text = ""
    local res = get("/redeem?key=" .. enc(key) .. "&uid=" .. enc(uid) .. "&name=" .. enc(player.Name))
    if res:sub(1, 8) == "NOVA_OK:" then
        local token = res:sub(9)
        saveToken(token)
        button.Text = "Loading Nova..."
        local ok, err = tryLoad(token)
        if ok == true then
            gui:Destroy()
            return
        end
        status.Text = tostring(err)
    else
        status.Text = res:sub(1, 9) == "NOVA_ERR:" and res:sub(10) or "Something went wrong"
    end
    button.Text = "Activate"
    busy = false
end
button.MouseButton1Click:Connect(submit)
box.FocusLost:Connect(function(enter)
    if enter then
        submit()
    end
end)
