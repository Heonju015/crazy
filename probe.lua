-- crazyparty probe: 이게 뜨면 실행기는 정상이다. 안 뜨면 실행기 쪽 문제다.
local lines = {}
local function add(text) lines[#lines + 1] = tostring(text) end

local function has(name, value)
    add(string.format("%-20s %s", name, value ~= nil and "yes" or "NO"))
end

local okName, executor = pcall(function() return identifyexecutor() end)
add("executor: " .. (okName and tostring(executor) or "unknown"))
add("lua: " .. tostring(_VERSION))
add("")
has("getgenv", getgenv)
has("gethui", gethui)
has("hookmetamethod", hookmetamethod)
has("getnamecallmethod", getnamecallmethod)
has("checkcaller", checkcaller)
has("firetouchinterest", firetouchinterest)
has("fireproximityprompt", fireproximityprompt)
has("setclipboard", setclipboard)
has("writefile", writefile)
has("newcclosure", newcclosure)
has("request", request)

local players = game:GetService("Players")
local me = players.LocalPlayer
add("")
add("place: " .. tostring(game.PlaceId))
add("player: " .. tostring(me and me.Name))

local gui = Instance.new("ScreenGui")
gui.Name = "cp_probe"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true

local where = "none"
if gethui then
    if pcall(function() gui.Parent = gethui() end) and gui.Parent then where = "gethui" end
end
if not gui.Parent then
    if pcall(function() gui.Parent = game:GetService("CoreGui") end) and gui.Parent then
        where = "CoreGui"
    end
end
if not gui.Parent and me then
    if pcall(function() gui.Parent = me:FindFirstChildOfClass("PlayerGui") end) and gui.Parent then
        where = "PlayerGui"
    end
end
add("gui parent: " .. where)

if not gui.Parent then
    warn("[cp probe] 화면에 붙일 곳이 없다: " .. table.concat(lines, " | "))
    return
end

local box = Instance.new("TextButton")
box.Size = UDim2.new(0, 320, 0, 330)
box.Position = UDim2.new(0, 16, 0, 80)
box.BackgroundColor3 = Color3.fromRGB(23, 26, 31)
box.BorderSizePixel = 0
box.Font = Enum.Font.Code
box.TextSize = 13
box.TextColor3 = Color3.fromRGB(215, 221, 229)
box.TextWrapped = true
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Top
box.Text = table.concat(lines, "\n") .. "\n\n(눌러서 닫기)"
box.Parent = gui
box.MouseButton1Click:Connect(function() gui:Destroy() end)

print("[cp probe] " .. table.concat(lines, " | "))
