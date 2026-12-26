-- Fisch, Ethereal Abyss helper (Luau, Roblox executor)
-- A second person stands in one room. This plays the buttons and the clock for both.
-- Stop it with the button on the panel or getgenv().EtherealStop()

local G = getgenv()
if G.EtherealStop then pcall(G.EtherealStop) end

local Players, RS = game:GetService("Players"), game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local function id() setthreadidentity(2) setthreadidentity(8) end
id()

local TEST = G.EtherealTest -- { root, friend = function, done = function }, only for the local practice copy
local function find(...)
	local at = workspace
	for _, n in { ... } do at = at and at:FindFirstChild(n) end
	return at
end
local P = TEST and TEST.root or find("world", "map", "Atlantis", "Puzzles", "EtherealPuzzle")
if not (P and P:FindFirstChild("RightRoom") and P:FindFirstChild("LeftRoom")) then
	pcall(function() game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Ethereal Abyss", Text = "Go to Atlantis first, then run it again", Duration = 8 }) end)
	return
end
local L, R = P:WaitForChild("LeftRoom"), P:WaitForChild("RightRoom")
local symbols = R:WaitForChild("Code Clock"):WaitForChild("Symbols")
local hands = R:WaitForChild("Pointers")

local CENTER = Vector3.new(-3800.3, -677, 1919.1)
local STAND = {
	LeftRoom = Vector3.new(-3802, -672, 1750),
	RightRoom = Vector3.new(-3811.5, -674, 1922), -- next to the confirm button, all hands in reach
}
local LIMIT = 88 -- seconds after the doors shut, the gas comes at 90

local running, conns, log, t0 = true, {}, {}, os.clock()
local home, started, startAt, gas, confirmed, holdAt = nil, false, nil, false, 0, nil
local seen, pressed = {}, {}

local function note(s)
	table.insert(log, string.format("%.2f %s", os.clock() - t0, s))
	if #log > 600 then table.remove(log, 1) end
end
local function save()
	id()
	pcall(writefile, TEST and "fisch_ethereal_test.txt" or "fisch_ethereal_log.txt", table.concat(log, "\n"))
end
local function on(signal, f) table.insert(conns, signal:Connect(f)) end

-- Panel
local old = (gethui and gethui() or LP.PlayerGui):FindFirstChild("EtherealHelper")
if old then old:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "EtherealHelper", false, 60
local box = Instance.new("Frame")
box.AnchorPoint, box.Position, box.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 130), UDim2.fromOffset(430, 66)
box.BackgroundColor3, box.BackgroundTransparency, box.BorderSizePixel = Color3.fromRGB(22, 18, 40), 0.08, 0
box.Parent = gui
Instance.new("UICorner", box).CornerRadius = UDim.new(0, 12)
local line = Instance.new("UIStroke", box)
line.Color, line.Thickness = Color3.fromRGB(176, 120, 255), 2
local function text(words, size, pos, dims, color)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency, t.Font, t.TextSize, t.TextColor3 = 1, Enum.Font.GothamBold, size, color
	t.TextXAlignment, t.TextWrapped, t.Text, t.Position, t.Size, t.Parent = Enum.TextXAlignment.Left, true, words, pos, dims, box
	return t
end
text("Ethereal Abyss", 13, UDim2.fromOffset(16, 8), UDim2.fromOffset(300, 16), Color3.fromRGB(196, 160, 255))
local status = text("", 15, UDim2.fromOffset(16, 26), UDim2.fromOffset(320, 34), Color3.new(1, 1, 1))
local stopButton = Instance.new("TextButton")
stopButton.AnchorPoint, stopButton.Position, stopButton.Size = Vector2.new(1, 0.5), UDim2.new(1, -12, 0.5, 0), UDim2.fromOffset(70, 34)
stopButton.BackgroundColor3, stopButton.TextColor3 = Color3.fromRGB(70, 48, 120), Color3.new(1, 1, 1)
stopButton.Font, stopButton.TextSize, stopButton.Text, stopButton.Parent = Enum.Font.GothamBold, 15, "Stop", box
Instance.new("UICorner", stopButton).CornerRadius = UDim.new(0, 8)
gui.Parent = gethui and gethui() or LP.PlayerGui

local function say(s)
	if status.Text ~= s then status.Text = s note("SAY " .. s) end
end

local function body()
	local c = LP.Character
	local root, hum = c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
	if root and hum and hum.Health > 0 then return c, root, hum end
end
local function go(p)
	local c, root = body()
	if not c then return end
	c:PivotTo(CFrame.new(p))
	root.AssemblyLinearVelocity = Vector3.zero
end
local function near(p, reach)
	local _, root = body()
	return root and (root.Position - p).Magnitude <= reach
end

local function stop(why)
	if not running then return end
	running = false
	note("STOP " .. tostring(why))
	for _, c in conns do c:Disconnect() end
	save()
	task.delay(why and 8 or 0, function() id() gui:Destroy() end)
end
G.EtherealStop = function() stop() end
stopButton.Activated:Connect(function() id() stop() end)

local function leave(why)
	if home then go(home) end
	say(why)
	stop(why)
end

-- Who is in which room
local function inside(room, p)
	local a = room.Area
	local q, h = a.CFrame:PointToObjectSpace(p), a.Size / 2
	return math.abs(q.X) <= h.X and math.abs(q.Y) <= h.Y + 4 and math.abs(q.Z) <= h.Z
end
local function friendRoom()
	if TEST then return TEST.friend() end
	for _, q in Players:GetPlayers() do
		local r = q ~= LP and q.Character and q.Character:FindFirstChild("HumanoidRootPart")
		if r then
			if inside(L, r.Position) then return "LeftRoom" end
			if inside(R, r.Position) then return "RightRoom" end
		end
	end
end

-- Clock symbols
local idle = {}
for _, s in symbols:GetChildren() do idle[s.Name] = { s.Color, s.Material } end
local function isLit(s)
	local was = idle[s.Name]
	if s.Material ~= was[2] then return true end
	local c = s.Color
	return math.abs(c.R - was[1].R) + math.abs(c.G - was[1].G) + math.abs(c.B - was[1].B) > 0.2
end
local function wanted()
	local now, all = {}, {}
	for _, s in symbols:GetChildren() do
		if isLit(s) then table.insert(now, s) end
		if seen[s.Name] then table.insert(all, s) end
	end
	-- A symbol that only flashed counts too. More than three means a flash of all of them.
	return #now >= 3 and now or #all == 3 and all or now
end
local function angle(p)
	local d = p - CENTER
	return math.deg(math.atan2(d.Z, d.X))
end
local function onSymbol(hand, s)
	local d = (angle(hand.Position) - angle(s.Position) + 180) % 360 - 180
	return math.abs(d) <= 14
end

-- Watch the puzzle
local doorAt = { [L] = L.Door.Position, [R] = R.Door.Position }
for _, room in { L, R } do
	on(room.Door:GetPropertyChangedSignal("CFrame"), function()
		if (room.Door.Position - doorAt[room]).Magnitude > 3 and not started then
			started, startAt = true, os.clock()
			note("DOORS shut")
		end
	end)
	local smoke = room.Smoke
	on(smoke.Gas.Played, function() gas = true note("GAS sound " .. room.Name) end)
	on(smoke.ParticleEmitter:GetPropertyChangedSignal("Enabled"), function()
		if smoke.ParticleEmitter.Enabled then gas = true note("GAS smoke " .. room.Name) end
	end)
end
for _, s in symbols:GetChildren() do
	on(s.Changed, function(k)
		note("SYMBOL " .. s.Name .. " " .. k .. " " .. tostring(s.Color) .. " " .. s.Material.Name)
		if (k == "Color" or k == "Material" or k == "BrickColor") and isLit(s) then seen[s.Name] = true end
	end)
end
on(P.DescendantAdded, function(d)
	local words = d:IsA("BasePart") and " at " .. tostring(d.Position) .. " " .. tostring(d.Color) or ""
	note("NEW " .. d.ClassName .. " " .. d.Parent.Name .. "/" .. d.Name .. words)
end)
on(P.DescendantRemoving, function(d) if d.Parent then note("GONE " .. d.Parent.Name .. "/" .. d.Name) end end)

-- Left room: every button that is there
local function buttons()
	local list = {}
	for _, d in L.Cache:GetDescendants() do
		if (d:IsA("ClickDetector") or d:IsA("ProximityPrompt") and d.Enabled) and (pressed[d] or 0) < os.clock() then
			local part = d:FindFirstAncestorWhichIsA("BasePart")
			local model = d:FindFirstAncestorWhichIsA("Model")
			local p = part and part.Position or model and model:GetPivot().Position
			if p then table.insert(list, { d, p }) end
		end
	end
	return list
end
local function press(b)
	local d, p = b[1], b[2]
	-- Stand off the wall, floor or ceiling the button sits on.
	local best, far = nil, math.huge
	for _, s in L.Locations:GetChildren() do
		local m = (s.Position - p).Magnitude
		if m < far then best, far = s, m end
	end
	local spot = p + (best and far < 8 and best.CFrame.UpVector or Vector3.yAxis) * 3.5
	go(spot)
	local w = os.clock()
	while running and os.clock() - w < 0.3 do go(spot) task.wait() id() end
	if not (running and d.Parent) then return end
	if d:IsA("ClickDetector") then fireclickdetector(d) else fireproximityprompt(d) end
	pressed[d] = os.clock() + 1.5
	note("PRESS " .. d:GetFullName():sub(-60))
	w = os.clock()
	while running and d.Parent and os.clock() - w < 0.25 do go(spot) task.wait() id() end
end

-- Right room: move each hand to its own symbol, then confirm
local function setClock(list)
	local names = {}
	for _, s in list do table.insert(names, s.Name) end
	say("Clock: " .. table.concat(names, ", "))
	go(STAND.RightRoom)
	task.wait(0.35) id()
	local stuck, begin = 0, os.clock()
	while running and not gas and os.clock() - begin < 25 do
		if not near(STAND.RightRoom, 3) then go(STAND.RightRoom) end
		local taken, free = {}, {}
		for _, h in hands:GetChildren() do
			local hit
			for _, s in list do if not taken[s] and onSymbol(h, s) then hit = s break end end
			if hit then taken[hit] = true else table.insert(free, h) end
		end
		if #free == 0 then break end
		local was, moved = {}, false
		for _, h in free do
			was[h] = h.CFrame
			fireclickdetector(h:FindFirstChildOfClass("ClickDetector"))
		end
		-- Wait until the hands moved and rest again.
		local w, last, rest = os.clock(), {}, os.clock()
		while running and os.clock() - w < 1.4 do
			task.wait() id()
			for _, h in free do
				if h.CFrame ~= (last[h] or was[h]) then last[h], moved, rest = h.CFrame, true, os.clock() end
			end
			if moved and os.clock() - rest > 0.15 then break end
		end
		stuck = moved and 0 or stuck + 1
		if stuck >= 2 then
			say("Click the 3 hands yourself: " .. table.concat(names, ", "))
			note("HANDS do not move")
		end
	end
	for _, h in hands:GetChildren() do
		local ok
		for _, s in list do ok = ok or onSymbol(h, s) end
		if not ok then return false end
	end
	if not running or gas then return false end
	local button = R.ClockButton.Button
	go(button.Position + Vector3.new(3, 3, 2))
	task.wait(0.25) id()
	fireproximityprompt(button:FindFirstChildOfClass("ProximityPrompt"))
	confirmed += 1
	note("CONFIRM " .. confirmed)
	return true
end

local function finished()
	if TEST then return TEST.done() end
	local st = workspace.PlayerStats:FindFirstChild(LP.Name)
	st = st and st.T:FindFirstChild(LP.Name)
	return st and st.Cache:FindFirstChild("Door.EtherealAbyssDoor") ~= nil
end

-- The door is open: Goddess of War is Ares, the orange helmet, place 3
local function answer()
	say("Door open. Setting the clock")
	local spot = Vector3.new(-3813, -566, 1836)
	local w = os.clock()
	while running and os.clock() - w < 1.5 do if not near(spot, 8) then go(spot) end task.wait(0.1) id() end
	local Net = require(RS.packages.Net) id()
	local ask, done = Net:RemoteFunction("KrakenPuzzleService/ConfirmButton"), Net:RemoteFunction("KrakenPuzzleService/Finished")
	local a = table.pack(ask:InvokeServer("2", 3)) id()
	task.wait(0.5) id()
	local b = table.pack(done:InvokeServer("2")) id()
	note("ANSWER " .. tostring(a[1]) .. " finished " .. tostring(b[1]))
	return b[1] == true or a[1] == true
end

task.spawn(function()
	id()
	local ok, e = pcall(function()
		if finished() then
			say(TEST and "Done" or answer() and "Done. Clock 2 is set" or "Puzzle is done, set the clock to the Orange Helmet")
			return stop("done")
		end
		local saveAt, lostAt = 0, nil
		while running do
			task.wait(0.05) id()
			if os.clock() > saveAt then saveAt = os.clock() + 2 save() end
			local c, root, hum = body()
			if not c then stop("you died") break end
			if finished() then
				note("PUZZLE done")
				if TEST then say("Done") else say(answer() and "Done. Clock 2 is set" or "Puzzle is done, set the clock to the Orange Helmet") end
				stop("done")
				break
			end
			if gas then leave("Gas. Moved you out") break end
			if startAt and os.clock() - startAt > LIMIT then leave("Out of time. Moved you out") break end
			if startAt and hum.Health < 50 then leave("Low health. Moved you out") break end

			if not L.Area:IsDescendantOf(workspace) then say("You left Atlantis. Run it again there") stop("left") break end
			local room = friendRoom()
			if not started and (root.Position - L.Area.Position).Magnitude > 700 then
				say("Come back to Ethereal Abyss first")
			elseif not room and not started then
				say("Waiting for a second person in a room")
				lostAt = nil
			elseif not started and (LP.PlayerGui:FindFirstChild("reel") or LP.PlayerGui:FindFirstChild("shakeui")) then
				say("Finish your catch first")
			else
				if room then lostAt = nil else lostAt = lostAt or os.clock() end
				if lostAt and os.clock() - lostAt > 4 then leave("The other person left. Moved you out") break end
				if not home then home = root.Position hum:UnequipTools() note("FRIEND in " .. tostring(room)) end
				local mine = room == "LeftRoom" and "RightRoom" or room and "LeftRoom" or "RightRoom"
				local list = started and buttons() or {}
				local lit = started and wanted() or {}
				-- After a confirm the old symbols stay lit for a moment.
				if holdAt and (#lit == 0 or os.clock() > holdAt or #list > 0) then holdAt = nil table.clear(seen) lit = wanted() end
				if #list > 0 then
					say("Round " .. confirmed + 1 .. ": buttons")
					press(list[1])
				elseif #lit >= 3 and not holdAt then
					if setClock(lit) then holdAt = os.clock() + 3 end
				else
					say(started and "Round " .. confirmed + 1 .. ": waiting for the puzzle" or "In place. Waiting for the doors")
					if not near(STAND[mine], 6) then go(STAND[mine]) end
				end
			end
		end
	end)
	if not ok then note("ERROR " .. tostring(e)) leave("Helper stopped, an error came up") end
end)
