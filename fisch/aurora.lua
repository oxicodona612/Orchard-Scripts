--[[
  Night and Aurora keeper
  Target : Fisch (PlaceId 16732694052)
  Engine : Roblox, Luau, run in Graft
  Run    : loadstring(game:HttpGet("https://raw.githubusercontent.com/oxicodona612/Orchard-Scripts/main/fisch/aurora.lua"))()
           Running it again restarts it.
  Needs  : the main Fisch script with Auto cast on. It loads from GitHub when it is not running yet.
           Aurora Totems and Sundial Totems in your bag. It starts switched on and uses them while you fish.
  Stop   : the X on the panel, or getgenv().AuroraStop()

  How it works
  An Aurora ends when the night ends, about 12 minutes. When it is day, this uses a Sundial Totem to make it night again.
  When it is night without an Aurora, it uses an Aurora Totem. It waits for your catch, holds the next cast, uses the totem
  and gives you the rod back. It only uses totems while you fish, and never a Sundial when you have no Aurora Totem left.
]]
if not game:IsLoaded() then game.Loaded:Wait() end
local G = getgenv()
local before = G.AuroraKeeper and G.AuroraKeeper.alive and G.AuroraKeeper or nil -- a restart keeps the switch and the place
local wasOn, wasAt, wasUsed = not before or before.on, before and before.where(), before and before.used
if G.AuroraStop then pcall(G.AuroraStop) end
local MAIN = "https://raw.githubusercontent.com/oxicodona612/Orchard-Scripts/main/fisch/main.lua"
if not (G.FischAuto and G.FischAuto.alive) then
	loadstring(game:HttpGet(MAIN))()
	local t0 = os.clock()
	while not (G.FischAuto and G.FischAuto.alive and G.FischAuto.ui) and os.clock() - t0 < 40 do task.wait(0.2) end
end
local Players, RS, UIS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("UserInputService")
local RunService, GuiService = game:GetService("RunService"), game:GetService("GuiService")
local LP = Players.LocalPlayer
local function wake() setthreadidentity(2) setthreadidentity(8) end
wake()

local AURORA, SUNDIAL, READY = "Aurora Totem", "Sundial Totem", 3
local LATE = 9 * 60 -- a night older than this is not worth an Aurora Totem anymore
local D = { alive = true, on = wasOn, used = wasUsed or { [AURORA] = 0, [SUNDIAL] = 0 }, misses = 0, triedAt = 0, log = {} }
G.AuroraKeeper = D
local conns = {}
local world = RS:WaitForChild("world")
local cycle, sky = world:WaitForChild("cycle"), world:WaitForChild("weather")
local function aurora()
	local slot = sky:FindFirstChild("meteorological")
	return slot ~= nil and tostring(slot.Value):find("Aurora") ~= nil or tostring(sky.Value):find("Aurora") ~= nil
end
local Data = require(RS.client.legacyControllers.DataController).InventoryReplicator
wake()
local function totems()
	local have = { [AURORA] = 0, [SUNDIAL] = 0 }
	for _, item in Data.Data.Inventory or {} do
		if type(item) == "table" and have[item.name] then have[item.name] += item.sub and tonumber(item.sub.Stack) or 1 end
	end
	return have
end

-- Which totem fits right now, or nil and the reason. nightAge is nil when the night began before this script did.
function D.pick(isNight, hasAurora, have, nightAge)
	if isNight and hasAurora then return nil, "Aurora is up" end
	if have[AURORA] == 0 then return nil, "Out of Aurora Totems" end
	if isNight then
		if nightAge and nightAge > LATE then return nil, "The night is almost over, waiting for the day" end
		return AURORA, "Next: Aurora Totem, after this catch"
	end
	if have[SUNDIAL] == 0 then return nil, "Out of Sundial Totems, waiting for the night" end
	return SUNDIAL, "Next: Sundial Totem, after this catch"
end

---------------------------------------------------------------- panel

local look
pcall(function() look = getmetatable(G.FischAuto.ui).look() end)
look = look or {}
local C = { back = look.base or Color3.new(0, 0, 0), card = look.raised or Color3.fromRGB(42, 42, 42), line = look.line or Color3.fromRGB(58, 58, 58),
	text = look.text or Color3.new(1, 1, 1), sub = look.sub or Color3.fromRGB(154, 154, 154), accent = look.accent or Color3.new(1, 1, 1), ink = look.ink or Color3.new(0, 0, 0) }
local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent
	return o
end
local function round(o, r) make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local gui = make("ScreenGui", { Name = "AuroraKeeper", ResetOnSpawn = false, DisplayOrder = 45 }, nil)
local box = make("Frame", { Active = true, Position = wasAt or UDim2.new(1, -334, 0.5, -80), Size = UDim2.fromOffset(310, 176), BackgroundColor3 = C.back, BorderSizePixel = 0 }, gui)
round(box, 12)
make("UIStroke", { Color = C.line, Thickness = 1.5 }, box)
local function words(y, size, color, tall)
	return make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, tall or 18), Font = Enum.Font.GothamMedium, TextSize = size, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Text = "" }, box)
end
local title = words(12, 17, C.text) title.Font, title.Text = Enum.Font.GothamBold, "Night and Aurora"
local close = make("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = C.sub, Text = "X" }, box)
local switch = make("Frame", { Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -32, 0, 36), BackgroundColor3 = C.card, BorderSizePixel = 0 }, box)
round(switch, 8)
local switchText = make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = C.text, Text = "" }, switch)
local status, left, bait = words(90, 14, C.text, 34), words(126, 13, C.sub), words(148, 13, C.sub)
gui.Parent = gethui()
function D.where() return box.Position end
local function paint()
	switch.BackgroundColor3 = D.on and C.accent or C.card
	switchText.TextColor3 = D.on and C.ink or C.text
	switchText.Text = D.on and "Keep the Aurora up: on" or "Keep the Aurora up: off"
end
function D.set(v) D.on, D.misses, D.why = v, 0, nil paint() end
paint()

function D.stop()
	if not D.alive then return end
	D.alive, D.on = false, false
	wake()
	for _, c in conns do c:Disconnect() end
	gui:Destroy()
	if G.AuroraStop == D.stop then G.AuroraStop = nil end
end
G.AuroraStop = D.stop

local function over(o, x, y)
	local p, s = o.AbsolutePosition, o.AbsoluteSize
	return x >= p.X and x <= p.X + s.X and y >= p.Y and y <= p.Y + s.Y
end
local function on(signal, fn) table.insert(conns, signal:Connect(function(...) wake() fn(...) end)) end
local drag
on(UIS.InputBegan, function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	local m = UIS:GetMouseLocation()
	local A, x, y = G.FischAuto, m.X, m.Y - GuiService:GetGuiInset().Y
	if A and A.ui and A.ui:Covers(m.X, m.Y) or not over(box, x, y) then return end
	if over(close, x, y) then return D.stop() end
	if over(switch, x, y) then return D.set(not D.on) end
	if y < box.AbsolutePosition.Y + 40 then drag = { m, box.Position } end
end)
on(UIS.InputEnded, function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 then drag = nil end end)
on(RunService.RenderStepped, function()
	if not drag then return end
	local d = UIS:GetMouseLocation() - drag[1]
	box.Position = drag[2] + UDim2.fromOffset(d.X, d.Y)
end)

---------------------------------------------------------------- totems

local nightAt
on(cycle.Changed, function() nightAt = cycle.Value == "Night" and os.clock() or nil end)

local function parts()
	local c = LP.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	local tool = c:FindFirstChildOfClass("Tool")
	local state = tool and tool:FindFirstChild("values") and tool.values:FindFirstChild("state")
	return c, hum, tool, state and tonumber(state.Value)
end
local function done(name) return name == AURORA and aurora() or name == SUNDIAL and cycle.Value == "Night" end

-- Holds the next cast, lets the catch end, uses one totem and hands you the same rod again.
local function use(A, name)
	local hold, rod = {}, nil
	D.using = name
	A.putAway = hold
	local ok, e = pcall(function()
		local t0, calm = os.clock(), 0
		while D.alive and D.on and not done(name) and os.clock() - t0 < 60 and calm < 3 do
			task.wait(0.05)
			wake()
			local _, _, tool, state = parts()
			local busy = A.reel or A.charging or A.travelling or A.selling or A.chestRun or LP.PlayerGui:FindFirstChild("reel") or LP.PlayerGui:FindFirstChild("shakeui")
			calm = state == READY and not busy and calm + 1 or 0
			rod = tool
		end
		local c, hum = parts()
		local totem = LP.Backpack:FindFirstChild(name)
		if calm < 3 or not c or not totem or not D.alive or not D.on or done(name) then return end
		hum:EquipTool(totem)
		task.wait(0.4)
		wake()
		-- The Sundial takes about 16 seconds to turn the day, so a totem that left the bag counts as used.
		local had = totems()[name]
		if totem.Parent == c then totem:Activate() end
		D.triedAt, D.last = os.clock(), name
		while not done(name) and totems()[name] == had and os.clock() - D.triedAt < 6 do task.wait(0.1) end
		wake()
		local worked = done(name) or totems()[name] < had
		if worked then
			D.used[name] += 1
			D.misses = 0
		else
			D.misses += 1
			-- The Sundial shares a one minute break with everyone in the server, so a miss waits a while.
			if D.misses >= 4 then
				D.set(false)
				D.why = name .. " did not work 4 times, so it stopped"
			end
		end
		table.insert(D.log, ("%s %s after %.1f s"):format(name, worked and "worked" or "did nothing", os.clock() - D.triedAt))
		-- Your own tool change wins.
		if totem.Parent == c or not c:FindFirstChildOfClass("Tool") then
			hum:UnequipTools()
			if rod and rod.Parent == LP.Backpack and not hold.key then hum:EquipTool(rod) end
		end
	end)
	wake()
	if A.putAway == hold then A.putAway = nil end
	D.using = nil
	if not ok then D.err = e end
end

local seen, fishedAt = nil, 0
local function step()
	local A, now = G.FischAuto, os.clock()
	local have = totems()
	wake()
	left.Text = ("%d Aurora, %d Sundial, about %d minutes"):format(have[AURORA], have[SUNDIAL], have[AURORA] * 12)
	local st = workspace.PlayerStats[LP.Name].T[LP.Name].Stats
	local mine = st.bait.Value ~= "None" and st.bait:FindFirstChild("bait_" .. st.bait.Value)
	bait.Text = mine and ("%s, %d left"):format(st.bait.Value, mine.Value) or "No bait equipped"
	if not A or not A.alive then status.Text = "Start the main script first" return end
	if A.history ~= seen or #A.history ~= D.count then seen, D.count, fishedAt = A.history, #A.history, now end
	local _, _, tool, state = parts()
	if state and state > READY then fishedAt = now end
	local name, why = D.pick(cycle.Value == "Night", aurora(), have, nightAt and now - nightAt)
	wake()
	if D.using then status.Text = "Using a " .. D.using .. " after this catch" return end
	if not D.on then status.Text = D.why or "Off. " .. (name and "It would use a " .. name or why) return end
	if not name then status.Text = why return end
	if not A.cfg.cast or not state or now - fishedAt > 60 then status.Text = "Waiting until you fish with Auto cast" return end
	if D.last == SUNDIAL and name == SUNDIAL and D.misses == 0 and now - D.triedAt < 40 then status.Text = "The Sundial is turning the day" return end
	if now - D.triedAt < (D.misses > 0 and 25 or 4) or A.putAway or world.totemInUse.Value ~= 0 then status.Text = why return end
	task.spawn(use, A, name)
end
task.spawn(function()
	while D.alive do
		-- Another script can take this thread's rights away for a moment. The loop survives that and tries again.
		pcall(wake)
		local ok, e = pcall(step)
		if ok then
			D.steps = (D.steps or 0) + 1
		else
			D.err, D.errors = e, (D.errors or 0) + 1
			pcall(function()
				wake()
				status.Text = "Trying again: " .. tostring(e)
			end)
		end
		task.wait(0.25)
	end
end)
