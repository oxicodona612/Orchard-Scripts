--[[
  Fisch bestiary
  Target : Fisch (PlaceId 16732694052)
  Engine : Roblox, Luau, run in Graft
  Run    : the main Fisch script loads this by itself. On its own:
           loadstring(game:HttpGet("https://raw.githubusercontent.com/oxicodona612/Orchard-Scripts/main/fisch/bestiary.lua"))()
  Needs  : the main Fisch script. It loads from GitHub when it is not running yet.
  Open   : take out the Bestiary item. This screen opens in place of the game's own.
           "Rods and companions" shows the game's own screen for those two lists.
  Stop   : getgenv().FischBestiary.unload()

  Areas  : every area with its fish. Caught fish are in colour, missing fish are dark shapes.
  Easiest: missing fish by the time they take with your rods, and the locked areas that give the most.
  Travel : teleports to every island, cave and spot. Guarded areas take you to their entrance.
]]

local G = getgenv()
if G.FischBestiary and G.FischBestiary.unload then pcall(G.FischBestiary.unload) end

local MAIN = "https://raw.githubusercontent.com/oxicodona612/Orchard-Scripts/main/fisch/main.lua"
if not (G.FischAuto and G.FischAuto.alive) then
	loadstring(game:HttpGet(MAIN))()
	local t0 = os.clock()
	while not (G.FischAuto and G.FischAuto.ease and G.FischAuto.ui) and os.clock() - t0 < 30 do task.wait(0.2) end
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local player = Players.LocalPlayer

-- Graft drops a thread's access to the menu after a yield. Going down first makes the request count.
local function wake()
	if setthreadidentity then
		setthreadidentity(2)
		setthreadidentity(8)
	end
end
wake()

local Library = RS.shared.modules.library
local Fish, Places = require(Library.fish), require(Library.locations)
local Rarities = require(Library.rarities).Rarities
local Bestiary = require(RS.shared.modules.Bestiary)
local Data = require(RS.client.legacyControllers.DataController)
local Season = require(RS.shared.modules.LocalSeason)
local Assets = require(RS.shared.utils.assets)
local Viewport = require(RS.client.modules.ViewportModule)
local Backpack = require(RS.client.modules.ui.Backpack)

local B = { alive = true, open = false, page = "Areas", area = "All", fish = nil, conns = {}, targets = {}, log = {} }
G.FischBestiary = B
local function main() return G.FischAuto end
local function log(...)
	local t = table.pack(...)
	for i = 1, t.n do t[i] = tostring(t[i]) end
	table.insert(B.log, string.format("%.1f %s", os.clock(), table.concat(t, " ")))
	if #B.log > 60 then table.remove(B.log, 1) end
end
local function on(signal, fn)
	local c = signal:Connect(function(...)
		wake()
		local ok, e = pcall(fn, ...)
		if not ok then log("error", e) end
	end)
	table.insert(B.conns, c)
	return c
end

---------------------------------------------------------------- how you reach each area

-- Areas with no direct teleport, and the closest place that has one. level 1 = short trip, 2 = needs gear, 3 = long quest.
-- sea = open water you arrive at by boat. land = a small box the search for dry ground stays in.
local V = {}
V.ATLANTIS = { cave = "Atlantis", place = "Atlantis" }
V.TIDE = { sea = Vector3.new(3224, 126, 925), place = "the sea above Tidefall" }
V.DEEP = { sea = Vector3.new(1259, 126, -7150), place = "the edge of The Deep" }
V.VEIL = { land = { name = "Veil Research Platform", x = -1950, z = -329, w = 220, d = 149, top = 187 }, place = "the Veil Research Platform" }
V.NORTH = { spot = "Reinforced Crab Cages", place = "Boreal Pines" }
V.GROVE = { spot = "Toxic Grove entrance", place = "the Toxic Grove entrance" }
V.VERTIGO = { cave = "Vertigo", place = "Vertigo" }
V.TRAIN = { point = Vector3.new(426.7, 133.5, 381.8), place = "the Moosewood train" }
local WAYS = {
	["Toxic Grove"] = { V.GROVE, 2, "Gas Mask" },
	["Living Garden"] = { V.GROVE, 2, "Gas Mask, then cross the toxic river" },
	["Nectar Den"] = { V.GROVE, 3, "Gas Mask, through the Living Garden" },
	["The Depths"] = { V.VERTIGO, 3, "The Depths Key and a full Vertigo bestiary" },
	["Crystal Cove"] = { V.VERTIGO, 3, "Through The Depths" },
	["Mineshaft"] = { { point = Vector3.new(-865, 74, -981), place = "the Chasm entrance" }, 3, "Merlin's Veil" },
	["Tidefall"] = { V.TIDE, 2, "Abyssal Tonic and pressure gear, dive down" },
	["Coral Bastion"] = { V.TIDE, 2, "Through Tidefall" },
	["Collapsed Ruins"] = { V.TIDE, 2, "Through Tidefall" },
	["Sunken Reliquary"] = { V.TIDE, 2, "Through Tidefall" },
	["Crowned Ruins"] = { V.TIDE, 3, "Through the Collapsed Ruins" },
	["Skycrest"] = { V.TIDE, 1, "Floats above Tidefall, swim up to it" },
	["Scoria Reach"] = { { sea = Vector3.new(-4685, 126, -1519), place = "the sea beside Scoria Reach" }, 2, "Scoria Armor" },
	["Drylands"] = { { sea = Vector3.new(-6304, 126, -515), place = "the sea beside the Drylands" }, 2, "Built for heat, watch your health" },
	["Kraken Lair"] = { V.ATLANTIS, 3, "Finish Atlantis" },
	["Poseidon Temple"] = { V.ATLANTIS, 3, "Poseidon's Trial" },
	["Sunken Depths"] = { V.ATLANTIS, 3, "The Sunken Trial" },
	["Ethereal Abyss"] = { V.ATLANTIS, 3, "The Ethereal Trial" },
	["Zeus's Sanctuary"] = { V.ATLANTIS, 3, "Zeus's Trial" },
	["Volcanic Vents"] = { V.VEIL, 2, "Submarine" },
	["Challenger's Deep"] = { V.VEIL, 2, "Submarine, below the Volcanic Vents" },
	["Abyssal Zenith"] = { V.VEIL, 3, "Submarine, third layer" },
	["Calm Zone"] = { V.VEIL, 3, "Submarine, fourth layer" },
	["Veil of the Forsaken"] = { V.VEIL, 3, "Puzzles in the Calm Zone" },
	["Obsidian Trench"] = { V.VEIL, 3, "The last layer of the Veil" },
	["Outer Deep"] = { V.DEEP, 2, "Dive into The Deep" },
	["Lower Deep"] = { V.DEEP, 2, "Below the Outer Deep" },
	["Gloomy Crevice"] = { V.DEEP, 3, "Below the Lower Deep" },
	["Overgrowth Caves"] = { V.NORTH, 2, "Warm gear, second camp of the climb" },
	["Frigid Cavern"] = { V.NORTH, 2, "Warm gear, third area of the climb" },
	["Cryogenic Canal"] = { V.NORTH, 3, "Warm gear, fourth area of the climb" },
	["Glacial Grotto"] = { V.NORTH, 3, "Warm gear, the summit" },
	["Frozen Furnace"] = { V.NORTH, 3, "Behind the Packed Ice Dr. Isbert drilled" },
	["Zero Pocket"] = { V.NORTH, 3, "Inside the Frozen Furnace" },
	["Atlantean Storm"] = { { region = "Grand Reef", place = "Grand Reef" }, 1, "The whirlpool ring around the reef" },
	["Blue Moon - First Sea"] = { { region = "Snowcap", place = "Snowcap" }, 2, "Opens during a Blue Moon" },
	["Roslit Volcano"] = { { region = "Roslit", place = "Roslit" }, 2, "Magma Rod or an Invincible rod" },
	["Above the Clouds"] = { { up = true, point = Vector3.new(617, 324.5, -2045), place = "the glider start" }, 1, "On foot: Hang Glider from the Mysterious Songstress" },
	["Fischmas 3"] = { V.TRAIN, 1, "Take the train to the North Pole" },
}
for _, name in { "Bellona's Frenzy of War", "Apollo's Song of Light", "Poseidon's Storm of Floods", "Zeus's Thunder of Chaos", "Hades' Underworld of Indefinite", "Olympian Fissure" } do
	WAYS[name] = { V.ATLANTIS, 3, "Dive through the middle of Atlantis" }
end
local LEVEL = { "Short trip", "Needs gear", "Long quest" }

local function findRegion(name)
	for _, r in main().regions do
		if r.name == name then return r end
	end
end
-- Straight onto the cloud. You hang still in the air until the cloud has loaded, and go back if it never does.
function B.sky()
	local A, name = main(), "Above the Clouds"
	local char = player.Character
	local hum, root = char and char:FindFirstChildOfClass("Humanoid"), char and char.PrimaryPart
	local zone = workspace.zones.player:FindFirstChild(name)
	if not hum or hum.Health <= 0 or not root or A.travelling then return false end
	for _, busy in { "reel", "stab", "harpoonMinigame" } do
		if player.PlayerGui:FindFirstChild(busy) then
			A.ui:Notify("Finish your catch first", 4)
			return false
		end
	end
	if not zone then
		A.ui:Notify("The game has no " .. name .. " here", 4)
		return false
	end
	if A.cfg.cast then A.controls.cast:Set(false) end
	A.travelling = true
	hum:UnequipTools()
	if hum.SeatPart then
		hum.Sit = false
		task.wait(0.5)
	end
	wake()
	local home, landed = root.CFrame, false
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char, workspace.zones }
	params.RespectCanCollide = true
	local function stand(from, depth)
		local hit = workspace:Raycast(from, Vector3.new(0, -depth, 0), params)
		if not hit or hit.Normal.Y < 0.85 or hit.Material == Enum.Material.Water or not (hit.Instance == workspace.Terrain or hit.Instance.Anchored) then return nil end
		local p = hit.Position + Vector3.new(0, 3.4, 0)
		if workspace:Raycast(p, Vector3.new(0, 6, 0), params) then return nil end
		for _, o in { Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0), Vector3.new(0, 0, 3), Vector3.new(0, 0, -3) } do
			if not workspace:Raycast(p + o, Vector3.new(0, -5, 0), params) then return nil end
		end
		return p
	end
	local function look()
		local best
		for i = -9, 9 do
			for j = -9, 9 do
				local p = stand(zone.Position + Vector3.new(i * 8, zone.Size.Y / 2 + 20, j * 8), zone.Size.Y + 60)
				if p and (not best or (p - zone.Position).Magnitude < (best - zone.Position).Magnitude) then best = p end
			end
		end
		return best
	end
	local function hang(at)
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
		char:PivotTo(at)
	end
	local ok, e = pcall(function()
		hang(CFrame.new(zone.Position) * home.Rotation)
		local t0, seen = os.clock(), nil
		while os.clock() - t0 < 15 and hum.Health > 0 and not landed do
			task.wait(0.5)
			wake()
			local p = look()
			-- The same answer twice means the cloud has settled.
			if not (p and seen and (p - seen).Magnitude < 1) then
				seen = p
				continue
			end
			char:PivotTo(CFrame.new(p) * home.Rotation)
			task.wait(0.3)
			wake()
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = false
			local t1 = os.clock()
			landed = true
			while os.clock() - t1 < 1.5 and landed do
				task.wait()
				landed = root.Position.Y > p.Y - 8
			end
			wake()
			if not landed then
				seen = nil
				hang(CFrame.new(zone.Position) * home.Rotation)
			end
		end
	end)
	wake()
	if not ok then log("sky trip error", e) end
	if not landed and hum.Health > 0 then
		hang(home)
		task.wait(1.5)
		wake()
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = false
	A.travelling = false
	A.ui:Notify(landed and "Arrived at " .. name or "The cloud did not load, so you are back", 4)
	return landed
end

-- Runs one entry of the table above.
local function goVia(v)
	local A = main()
	if v.up then return B.sky() end
	if v.cave then return A.cave(v.cave) end
	if v.region then return A.travel(findRegion(v.region)) end
	if v.land then return A.travel(v.land) end
	if v.point then return A.toPoint(v.point, v.place) end
	if v.sea then
		return A.toWater({ Position = v.sea, Size = Vector3.new(10, 6, 10), CFrame = CFrame.new(v.sea) }, v.place)
	end
	for _, s in A.spots do
		if s[1] == v.spot then return A.toPoint(s[3], s[1]) end
	end
end
-- { fn, direct, place, need, level }. direct means you land inside the area.
local function wayTo(name)
	local A = main()
	local w = WAYS[name]
	if w then return { fn = function() return goVia(w[1]) end, direct = w[1].up == true, place = w[1].place, need = w[3], level = w[2] } end
	local r = findRegion(name)
	if r then return { fn = function() return A.travel(r) end, direct = true, place = name } end
	for _, c in A.caves do
		if c[1] == name then return { fn = function() return A.cave(name) end, direct = true, place = name } end
	end
	for _, s in A.spots do
		if s[1] == name or s[2] == name then return { fn = function() return A.toPoint(s[3], s[1]) end, direct = true, place = s[1] } end
	end
	return nil
end

---------------------------------------------------------------- data

local areas, byName = {}, {}
local world = { got = 0, all = 0 }
do
	local now = os.time() * 1000
	local here = require(RS.client.legacyControllers.WorldController):GetCurrentWorldIndex()
	local function stamp(t) return typeof(t) == "DateTime" and t.UnixTimestampMillis or tonumber(t) or 0 end
	for name, p in Places do
		if type(p) ~= "table" or name == "None" or name == "Limited" then continue end
		if p.Worlds and not table.find(p.Worlds, here) and name ~= "All" then continue end
		local fish = Bestiary:GetCountedFishInBestiary(name)
		if #fish == 0 then continue end
		local h, s, v = p.Color:ToHSV()
		local a = {
			name = name, title = name == "All" and "All fish" or p.Name or name, fish = fish, all = #fish, got = 0,
			color = Color3.fromHSV(h, math.min(s, 0.62), math.max(v, 0.9)), banner = p.Banner, parent = p.ParentLocation, order = p.CustomOrder,
			hint = p.Hint, group = "First Sea",
		}
		if name == "All" then
			a.color, a.hint = Color3.fromRGB(126, 214, 223), "Every fish that counts for your bestiary."
			a.banner = Places.Moosewood.Banner
		elseif p.Limited then
			local live = p.StartTime and p.EndTime and stamp(p.StartTime) <= now and stamp(p.EndTime) > now
			a.group = live and "On now" or "Past events and specials"
			a.past = not live
		end
		areas[#areas + 1], byName[name] = a, a
	end
end

local function been(name)
	if name == "Ocean" or name == "All" then return true end
	local stats = workspace:FindFirstChild("PlayerStats") and workspace.PlayerStats:FindFirstChild(player.Name)
	local found = stats and stats:FindFirstChild("tracker_locationsdiscovered", true)
	return found ~= nil and found:FindFirstChild(name .. "Discovered") ~= nil
end

local records = {}
local function caught(name)
	local r = records[name]
	return r ~= nil and not r.GivenBy
end
local function areaOf(name)
	local f = Fish[name]
	return f and (byName[f.From] or byName[f.FromLimited])
end

-- What a missing fish costs you: seconds of fishing, or the other way to get it.
local info = {}
local function infoOf(name)
	local i = info[name]
	if i then return i end
	i = { name = name }
	local e = main().ease.fish[name]
	local a = areaOf(name)
	local f = Fish[name]
	local ease = main().ease
	if e and e.time and e.water and e.water:find("Roaming$") then
		-- These lists hold fish that swim around, so no cast odds apply.
		i.time, i.water, i.harpoon = 120, e.water, true
	elseif e and e.time and not (e.water and ease.passing(e.water)) then
		i.time, i.water = e.time, e.water
	elseif e and e.time then
		i.why, i.water = "Hunt or event", e.water
	elseif a and a.past then
		i.why, i.rank = "Event is over", 9
	elseif e and e.why then
		i.why = e.why
	elseif tostring(f.Hint):lower():find("cage") then
		i.why = "Crab cage"
	elseif a and a.group == "On now" then
		i.why = "Event"
	else
		i.why = "Special"
	end
	i.shut = a ~= nil and not a.past and not a.open and not (a.way and a.way.direct)
	i.rank = i.time and (i.shut and 0.5 or 0) or i.rank or ({ ["Crab cage"] = 1, Event = 2, ["Locked water"] = 3, ["Hunt or event"] = 4 })[i.why] or 5
	info[name] = i
	return i
end
local function clock(t)
	if t < 60 then return "Under 1 min" end
	if t < 5400 then return string.format("~%d min", math.round(t / 60)) end
	if t < 36000 then return string.format("~%.1f h", t / 3600) end
	return "Very rare"
end
local function effort(name)
	local i = infoOf(name)
	return i.harpoon and "Harpoon" or i.time and clock(i.time) or i.why
end
local function commas(n) return (tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
local function kilos(v)
	if v >= 10 then return commas(v) end
	return (string.format(v < 1 and "%.2f" or "%.1f", v):gsub("0+$", ""):gsub("%.$", ""))
end
local function rarityOrder(name)
	local r = Rarities[Fish[name].Rarity]
	return r and r.Order or 0
end

local function count()
	records = Data.BestiaryReplicator:TryIndex({ "Bestiary" }) or {}
	for _, a in areas do
		local n = 0
		for _, name in a.fish do
			if caught(name) then n += 1 end
		end
		a.got = n
		a.way = a.way or wayTo(a.name)
		a.open = been(a.name)
	end
	world.got, world.all = byName.All.got, byName.All.all
end

---------------------------------------------------------------- look

local C = {
	base = Color3.fromRGB(8, 13, 19), side = Color3.fromRGB(11, 18, 26), card = Color3.fromRGB(17, 26, 36), raised = Color3.fromRGB(31, 45, 58),
	line = Color3.fromRGB(40, 57, 72), text = Color3.fromRGB(236, 242, 245), sub = Color3.fromRGB(154, 174, 188), dim = Color3.fromRGB(112, 131, 146),
	ink = Color3.fromRGB(7, 12, 17), warn = Color3.fromRGB(244, 190, 98), white = Color3.new(1, 1, 1), black = Color3.new(),
}
local SANS, SERIF = "rbxasset://fonts/families/BuilderSans.json", "rbxasset://fonts/families/Merriweather.json"
local FONT = {
	regular = Font.new(SANS, Enum.FontWeight.Regular), medium = Font.new(SANS, Enum.FontWeight.Medium), bold = Font.new(SANS, Enum.FontWeight.Bold),
	title = Font.new(SERIF, Enum.FontWeight.Bold),
}
local W, H, SIDE, DETAIL = 1560, 900, 300, 356

local function make(class, props, children)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" then o[k] = v end
	end
	for _, c in children or {} do c.Parent = o end
	o.Parent = parent
	return o
end
local function corner(r) return make("UICorner", { CornerRadius = UDim.new(0, r) }) end
local function box(x, y, w, h, props, children)
	props.Position, props.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	if not props.BackgroundColor3 then props.BackgroundTransparency = 1 end
	return make("Frame", props, children)
end
local function label(x, y, w, h, props)
	props.Position, props.Size, props.BackgroundTransparency = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), 1
	props.FontFace, props.TextColor3, props.TextSize = props.FontFace or FONT.regular, props.TextColor3 or C.text, props.TextSize or 16
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextTruncate = Enum.TextTruncate.AtEnd
	props.Text = props.Text or ""
	return make("TextLabel", props)
end
local function fade(points, rotation, color)
	local keys = {}
	for i, p in points do keys[i] = NumberSequenceKeypoint.new(p[1], p[2]) end
	return make("UIGradient", { Transparency = NumberSequence.new(keys), Rotation = rotation or 0, Color = color or ColorSequence.new(C.white) })
end
local function tween(o, t, goal) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal):Play() end

-- Everything that wears the colour of the area you look at.
local accents, accent = {}, byName.All.color
local function tint(o, prop, change)
	table.insert(accents, { o, prop, change })
	o[prop] = change and change(accent) or accent
	return o
end
local function setAccent(c)
	if c == accent then return end
	accent = c
	for _, a in accents do tween(a[1], 0.45, { [a[2]] = a[3] and a[3](c) or c }) end
end

-- Rarities with a colour sweep get the sweep, the others one colour.
local function paint(text, rarity)
	local r = Rarities[rarity]
	local g = text:FindFirstChildOfClass("UIGradient")
	if r and r.ColorGradient then
		if not g then g = make("UIGradient", { Parent = text }) end
		g.Color = typeof(r.ColorGradient) == "ColorSequence" and r.ColorGradient or ColorSequence.new(C.white)
		g.Enabled = true
		text.TextColor3 = C.white
	else
		if g then g.Enabled = false end
		text.TextColor3 = r and r.Color:Lerp(C.white, 0.18) or C.sub
	end
end
local function rarityColor(rarity)
	local r = Rarities[rarity]
	if not r then return C.sub end
	if r.ColorGradient and typeof(r.ColorGradient) == "ColorSequence" then return r.ColorGradient.Keypoints[2].Value end
	return r.Color
end

local function sound(path)
	pcall(function()
		local s = RS.resources.sounds.sfx
		for _, k in path do s = s[k] end
		SoundService:PlayLocalSound(s)
	end)
end

---------------------------------------------------------------- window

local okHost, host = pcall(function() return gethui() end)
if not okHost or not host then host = game:GetService("CoreGui") end
-- One below the main menu, so Home still opens that on top.
local gui = make("ScreenGui", { Name = "FischBestiary" .. math.random(1e6, 9e6), ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = host })
local shade = make("Frame", { Active = true, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.black, BackgroundTransparency = 0.45, Parent = gui })
local window = make("Frame", { Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundColor3 = C.base, Parent = gui }, { corner(16) })
tint(make("UIStroke", { Thickness = 1.5, Transparency = 0.55, Parent = window }), "Color")
local scale = make("UIScale", { Parent = window })
make("TextButton", { Modal = true, Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1), Parent = window })
B.gui, B.window = gui, window

local function fit()
	local v = gui.AbsoluteSize
	if v.X < 50 or v.Y < 50 then return 1 end
	return math.min((v.X - 40) / W, (v.Y - 40) / H, 1.3)
end
on(gui:GetPropertyChangedSignal("AbsoluteSize"), function() scale.Scale = fit() end)

-- Input runs on its own hit test, because button events get lost at times under Orchard.
local function target(obj, press, hover)
	local t = { obj = obj, press = press, hover = hover }
	table.insert(B.targets, t)
	return t
end
local function hit(x, y)
	y -= GuiService:GetGuiInset().Y
	for i = #B.targets, 1, -1 do
		local t = B.targets[i]
		local o = t.obj
		if not o.Visible then continue end
		local p, s = o.AbsolutePosition, o.AbsoluteSize
		if x < p.X or x > p.X + s.X or y < p.Y or y > p.Y + s.Y then continue end
		local up, ok = o.Parent, true
		while up and up ~= window and ok do
			if up:IsA("GuiObject") then
				ok = up.Visible
				if ok and up:IsA("ScrollingFrame") then
					local a, b = up.AbsolutePosition, up.AbsoluteSize
					ok = x >= a.X and x <= a.X + b.X and y >= a.Y and y <= a.Y + b.Y
				end
			end
			up = up.Parent
		end
		if ok and up then return t end
	end
end
local function inWindow(x, y)
	y -= GuiService:GetGuiInset().Y
	local p, s = window.AbsolutePosition, window.AbsoluteSize
	return x >= p.X and x <= p.X + s.X and y >= p.Y and y <= p.Y + s.Y
end

-- While this screen is open, no click reaches the main menu's buttons behind it.
local patched
local function patch()
	local A = main()
	local ui = A and A.ui
	if not ui or patched == ui then return end
	patched = ui
	local class = getmetatable(ui)
	ui.Covers = function(self, x, y) return class.Covers(self, x, y) or B.alive and B.open end
	ui._hit = function(self, x, y)
		if B.alive and B.open and not class.Covers(self, x, y) then return nil end
		return class._hit(self, x, y)
	end
end
local function overMenu(x, y)
	local ui = main() and main().ui
	return ui ~= nil and getmetatable(ui).Covers(ui, x, y)
end

local function button(parent, x, y, w, h, words, primary, press)
	local f = box(x, y, w, h, { BackgroundColor3 = C.raised, Parent = parent }, { corner(8) })
	if primary then tint(f, "BackgroundColor3") end
	local t = label(8, 0, w - 16, h, { Text = words, FontFace = FONT.bold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = primary and C.ink or C.text, Parent = f })
	local glow = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, BackgroundTransparency = 1, Parent = f }, { corner(8) })
	local b = { frame = f, label = t, on = true }
	function b.Set(text, enabled)
		t.Text, b.on = text, enabled ~= false
		f.BackgroundTransparency = b.on and 0 or 0.75
		t.TextTransparency = b.on and 0 or 0.45
		if primary then t.TextColor3 = b.on and C.ink or C.text end
	end
	target(f, function() if b.on then press() end end, function(over) tween(glow, 0.15, { BackgroundTransparency = over and b.on and 0.82 or 1 }) end)
	return b
end

---------------------------------------------------------------- arrows

-- One switch per place. The arrow leads to the way in first, then on to the area itself.
local Guide = { on = {}, switches = {}, max = 6, routes = {}, next = 0,
	colors = { Color3.fromRGB(255, 214, 90), Color3.fromRGB(110, 226, 255), Color3.fromRGB(255, 130, 190), Color3.fromRGB(140, 240, 130), Color3.fromRGB(255, 160, 90), Color3.fromRGB(190, 160, 255) },
	-- Caves with a door the game marks on the map.
	doors = { ["Ancient Archives"] = "Outside Ancient Archives", ["Cultist Lair"] = "Cultist Lair - Entrance", ["Trident"] = "Trident Entrance" },
	other = { ["Fischmas 3"] = "North Pole" } }
B.guide = Guide
function Guide.zones(name)
	local list, big = {}, nil
	for _, z in workspace.zones.player:GetChildren() do
		if z.Name == name and z:IsA("BasePart") then
			table.insert(list, z)
			if not big or z.Size.Magnitude > big.Size.Magnitude then big = z end
		end
	end
	if not big then return nil end
	-- Islands get a point near sea level, their middle sits deep in the rock.
	local p, half = big.Position, big.Size.Y / 2
	local y = p.Y - half < 140 and p.Y + half > 140 and 140 or p.Y
	return { zones = list, pos = Vector3.new(p.X, y, p.Z), name = name }
end
function Guide.inside(place, at)
	for _, z in place.zones or {} do
		local r, s = z.CFrame:PointToObjectSpace(at), z.Size / 2
		if math.abs(r.X) <= s.X and math.abs(r.Y) <= s.Y and math.abs(r.Z) <= s.Z then return true end
	end
	return false
end
-- { door, area, need, title }. No door means the arrow goes straight to the area.
function Guide.route(name)
	local known = Guide.routes[name]
	if known ~= nil then return known or nil end
	local A = main()
	local w = WAYS[name]
	local r = { key = name, title = byName[name] and byName[name].title or name, area = Guide.zones(Guide.other[name] or name) }
	if w then
		local v = w[1]
		local pos = v.sea or v.point or v.land and Vector3.new(v.land.x, 140, v.land.z)
		if v.cave or v.region then
			r.door = Guide.zones(v.cave or v.region)
		elseif v.spot then
			for _, s in A.spots do
				if s[1] == v.spot then pos = s[3] end
			end
		end
		r.door = r.door or pos and { pos = pos }
		if r.door then r.door.name = v.place:gsub("^the ", ""):gsub("^%l", string.upper) end
		r.need = w[3]
	elseif Guide.doors[name] then
		r.door = Guide.zones(Guide.doors[name])
		if r.door then r.door.name = "Entrance" end
	end
	if not r.area and not r.door then
		for _, s in A.spots do
			if s[1] == name or s[2] == name then r.area = { pos = s[3], name = s[1] } end
		end
	end
	if r.area and r.door then
		-- Areas deep below their door load only once you are taken there, so the arrow stays on the door.
		local gap = r.area.pos - r.door.pos
		r.apart = gap.Y < -2000 or gap.Y < -1300 and Vector2.new(gap.X, gap.Z).Magnitude > 500
	end
	r = (r.area or r.door) and r or false
	Guide.routes[name] = r
	return r or nil
end
-- Where the arrow points now: place, words, done.
function Guide.aim(r, at)
	local function gap(p) return (p.pos - at).Magnitude end
	local function flat(p) return Vector2.new(p.pos.X - at.X, p.pos.Z - at.Z).Magnitude end
	local function far(p)
		local up = p.pos.Y - at.Y
		local level = math.abs(up) > 60 and flat(p) < math.abs(up) * 3 and string.format(", %d %s you", math.abs(up), up > 0 and "above" or "below") or ""
		return string.format("%d studs%s", flat(p), level)
	end
	local door, area = r.door, r.area
	if area and (Guide.inside(area, at) or not area.zones and gap(area) < 25) then return area, "", true end
	if door then
		local there = Guide.inside(door, at) or flat(door) < 60 and math.abs(door.pos.Y - at.Y) < 90
		if there then
			r.passed = true
		elseif area and gap(door) > gap(area) * 1.5 + (area.pos - door.pos).Magnitude + 200 then
			r.passed = false
		end
		-- Past the door already: near the area and on its level.
		local close = area and gap(area) < math.min(gap(door), 1500) and math.abs(area.pos.Y - at.Y) < 200
		if not area or r.apart and not close then
			if there then return door, string.format("%s\nYou are at the %s\n%s", r.title, door.name, r.need or ""), false end
			return door, string.format("%s\nfor %s, %s", door.name, r.title, far(door)), false
		end
		if not (r.passed or close) then return door, string.format("%s\nfor %s, %s", door.name, r.title, far(door)), false end
	end
	return area, string.format("%s\n%s%s", r.title, far(area), r.need and "\n" .. r.need or ""), false
end
function Guide.count() local n = 0 for _ in Guide.on do n += 1 end return n end
function Guide.draw()
	for _, s in Guide.switches do s.Draw() end
	if Guide.clear then
		local n = Guide.count()
		Guide.clear.frame.Visible = n > 0
		Guide.clear.Set(n == 1 and "Turn off 1 arrow" or string.format("Turn off %d arrows", n))
	end
end
function Guide.set(name, want)
	local run = Guide.on[name]
	if want and not run then
		local r = Guide.route(name)
		if not r then return end
		r.passed = false
		local A = main()
		-- The markers belong to the main script, a reload of it makes new ones.
		A.bestiaryMarks = A.bestiaryMarks or {}
		local used, oldest = {}, nil
		for key, o in Guide.on do
			used[o.slot] = true
			if not oldest or o.at < Guide.on[oldest].at then oldest = key end
		end
		if Guide.count() >= Guide.max then
			used[Guide.on[oldest].slot] = nil
			Guide.set(oldest, false)
		end
		local slot = 1
		while used[slot] do slot += 1 end
		A.bestiaryMarks[slot] = A.bestiaryMarks[slot] or A.marker(Guide.colors[slot])
		Guide.on[name] = { slot = slot, route = r, at = os.clock(), mark = A.bestiaryMarks[slot], owner = A }
		Guide.on[name].mark.Ping(false)
		Guide.next = 0
	elseif not want and run then
		Guide.on[name] = nil
		pcall(run.mark.Hide)
	end
	Guide.draw()
end
function Guide.step()
	local now = os.clock()
	if now < Guide.next then return end
	Guide.next = now + 0.15
	local A, root = main(), player.Character and player.Character.PrimaryPart
	if not A or not A.alive or not root then return end
	for name, o in table.clone(Guide.on) do
		if o.owner ~= A then
			Guide.on[name] = nil
			Guide.set(name, true)
			o = Guide.on[name]
		end
		local place, words, done = Guide.aim(o.route, root.Position)
		if done then
			Guide.set(name, false)
			A.ui:Notify("You reached " .. o.route.title, 4)
		else
			o.words, o.place = words, place
			o.mark.Show(place.pos, words, nil, (place.pos - root.Position).Magnitude)
		end
	end
end
-- The switch itself. get returns the name of the place it stands for.
function Guide.switch(parent, x, y, w, h, get)
	local f = box(x, y, w, h, { BackgroundColor3 = C.base, BackgroundTransparency = 0.25, Parent = parent }, { corner(8) })
	local line = make("UIStroke", { Color = C.line, Parent = f })
	local words = label(10, 0, w - 50, h, { Text = "Arrow", FontFace = FONT.bold, TextSize = h > 30 and 16 or 14, Parent = f })
	local track = box(w - 42, h / 2 - 8, 32, 16, { BackgroundColor3 = C.line, Parent = f }, { corner(8) })
	local knob = box(2, 2, 12, 12, { BackgroundColor3 = C.sub, Parent = track }, { corner(6) })
	local s = { frame = f, words = words }
	function s.Draw()
		local name = get()
		local route = name and Guide.route(name)
		f.Visible = route ~= nil and s.hidden ~= true
		local on = name and Guide.on[name]
		track.BackgroundColor3 = on and Guide.colors[on.slot] or C.line
		knob.BackgroundColor3 = on and C.ink or C.sub
		knob.Position = UDim2.fromOffset(on and 18 or 2, 2)
		words.TextColor3 = on and C.white or C.sub
	end
	target(f, function()
		local name = get()
		if name then Guide.set(name, not Guide.on[name]) end
	end, function(over) line.Color = over and C.white or C.line end)
	f.Visible = false
	table.insert(Guide.switches, s)
	return s
end

---------------------------------------------------------------- backdrop art

-- The banner of the area fills the top of the window and melts into it.
local art = {}
for i = 1, 2 do
	art[i] = make("ImageLabel", { Position = UDim2.fromOffset(SIDE - 20, 0), Size = UDim2.fromOffset(W - SIDE + 20, 430), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, ImageTransparency = 1, Parent = window },
		{ corner(16), fade({ { 0, 0.12 }, { 0.45, 0.45 }, { 1, 1 } }, 90) })
end
local veil = box(SIDE - 20, 0, W - SIDE + 20, 430, { BackgroundColor3 = C.base, Parent = window }, { corner(16), fade({ { 0, 0.1 }, { 0.55, 0.65 }, { 1, 0.9 } }, 0) })
local artNow, artOn = "", 1
local function setArt(image)
	if image == artNow then return end
	artNow = image
	tween(art[artOn], 0.5, { ImageTransparency = 1 })
	artOn = 3 - artOn
	art[artOn].Image = image or ""
	tween(art[artOn], 0.6, { ImageTransparency = 0 })
end

---------------------------------------------------------------- sidebar

local side = box(0, 0, SIDE, H, { BackgroundColor3 = C.side, Parent = window }, { corner(16) })
box(SIDE - 16, 0, 16, H, { BackgroundColor3 = C.side, Parent = side })

-- A ring out of two half circles, each cut by a turning gradient.
local ring = box(22, 22, 84, 84, { Parent = side })
local halves, leftHalf = {}, nil
make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(72, 72), BackgroundTransparency = 1, Parent = ring },
	{ make("UICorner", { CornerRadius = UDim.new(1, 0) }), make("UIStroke", { Thickness = 7, Color = C.raised }) })
for i = 0, 1 do
	local clip = box(i * 42, 0, 42, 84, { ClipsDescendants = true, Parent = ring })
	local circle = box(6 - i * 42, 6, 72, 72, { Parent = clip }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	local stroke = tint(make("UIStroke", { Thickness = 7, Parent = circle }), "Color")
	if i == 0 then leftHalf = circle end
	halves[i] = make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1) }), Parent = stroke })
end
local ringText = label(0, 0, 84, 84, { FontFace = FONT.bold, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Center, Parent = ring })
local function setRing(p)
	leftHalf.Visible = p > 0.5
	tween(halves[1], 0.8, { Rotation = math.clamp(p * 2, 0, 1) * 180 })
	tween(halves[0], 0.8, { Rotation = 180 + math.clamp(p * 2 - 1, 0, 1) * 180 })
	ringText.Text = string.format("%.1f%%", p * 100)
end
label(122, 26, 170, 30, { Text = "Bestiary", FontFace = FONT.title, TextSize = 25, Parent = side })
local sideCount = label(122, 58, 170, 20, { TextSize = 16, Parent = side })
local sideLeft = label(122, 78, 170, 20, { TextSize = 15, TextColor3 = C.sub, Parent = side })

local searchBack = box(16, 124, SIDE - 32, 38, { BackgroundColor3 = C.card, Parent = side }, { corner(8), make("UIStroke", { Color = C.line }) })
local search = make("TextBox", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1, Text = "", PlaceholderText = "Search any fish", PlaceholderColor3 = C.dim, TextColor3 = C.text,
	TextSize = 16, FontFace = FONT.regular, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ClipsDescendants = true, Parent = searchBack })
target(searchBack, function() search:CaptureFocus() end)

local function scroller(x, y, w, h, parent)
	return make("ScrollingFrame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ScrollBarThickness = 5, ScrollBarImageColor3 = C.raised, ScrollBarImageTransparency = 0.1,
		CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png", BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png", Parent = parent })
end
local sideList = scroller(16, 176, SIDE - 22, H - 192, side)

---------------------------------------------------------------- pages

local content = box(SIDE, 0, W - SIDE, H, { Parent = window })
local pages, tabs = {}, {}
for _, name in { "Areas", "Easiest", "Travel" } do pages[name] = box(0, 0, W - SIDE, H, { Visible = false, Parent = content }) end
local showPage
do
	local x = 24
	for _, name in { "Areas", "Easiest", "Travel" } do
		local w = name == "Easiest" and 76 or 66
		local f = box(x, 16, w, 36, { Parent = content })
		local t = label(0, 0, w, 30, { Text = name, FontFace = FONT.bold, TextSize = 19, TextColor3 = C.sub, Parent = f })
		local bar = tint(box(0, 32, w - 12, 3, { BackgroundColor3 = accent, Visible = false, Parent = f }, { corner(2) }), "BackgroundColor3")
		tabs[name] = { label = t, bar = bar }
		target(f, function() showPage(name) end, function(over) if B.page ~= name then t.TextColor3 = over and C.text or C.sub end end)
		x += w + 14
	end
end

---------------------------------------------------------------- a grid that only builds the cards you see

local function grid(frame, cols, w, h, gap, build)
	local g = { items = {}, cards = {}, rows = math.ceil(frame.Size.Y.Offset / (h + gap)) + 1 }
	for i = 1, g.rows * cols do
		local holder = box(0, 0, w, h, { Visible = false, Parent = frame })
		g.cards[i] = build(holder, function() return g.cards[i].item end)
		g.cards[i].holder = holder
	end
	function g.Draw(all)
		local first = math.max(math.floor(frame.CanvasPosition.Y / scale.Scale / (h + gap)), 0)
		if first == g.first and not all then return end
		g.first = first
		for i, card in g.cards do
			-- Each card keeps its row while that row is in view.
			local row, col = (i - 1) // cols, (i - 1) % cols
			local r = first + (row - first) % g.rows
			local item = g.items[r * cols + col + 1]
			card.holder.Visible = item ~= nil
			if item and (all or card.row ~= r) then
				card.item, card.row = item, r
				card.holder.Position = UDim2.fromOffset(3 + col * (w + gap), 3 + r * (h + gap))
				card.Set(item, r * cols + col + 1)
			elseif not item then
				card.item, card.row = nil, nil
			end
		end
	end
	function g.Set(items, keep)
		g.items = items
		frame.CanvasSize = UDim2.fromOffset(0, math.ceil(#items / cols) * (h + gap) + 4)
		if not keep then frame.CanvasPosition = Vector2.zero end
		g.Draw(true)
	end
	on(frame:GetPropertyChangedSignal("CanvasPosition"), function() g.Draw() end)
	return g
end

-- The fish picture on a glow of its rarity. Missing fish are a dark shape.
local function drawIcon(icon, glow, name)
	local f, has = Fish[name], caught(name)
	icon.Image = type(f.Icon) == "string" and f.Icon or ""
	icon.ImageColor3 = has and C.white or C.black
	icon.ImageTransparency = has and 0 or 0.12
	glow.BackgroundColor3 = rarityColor(f.Rarity)
end

---------------------------------------------------------------- page: areas

local pickFish, pickArea
local pageAreas = pages.Areas
local MAINW = W - SIDE - DETAIL
local heroTitle = label(24, 78, MAINW - 48, 58, { FontFace = FONT.title, TextSize = 44, Parent = pageAreas })
local heroHint = label(24, 138, 660, 46, { TextSize = 17, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(206, 219, 227), Parent = pageAreas })
local heroCount = label(24, 192, 120, 28, { FontFace = FONT.bold, TextSize = 24, Parent = pageAreas })
local heroTrack = box(150, 203, 360, 8, { BackgroundColor3 = C.raised, Parent = pageAreas }, { corner(4) })
local heroBar = tint(make("Frame", { Size = UDim2.fromScale(0, 1), Parent = heroTrack }, { corner(4) }), "BackgroundColor3")
local heroPercent = label(524, 192, 100, 28, { TextSize = 17, TextColor3 = C.sub, Parent = pageAreas })
local heroGo, heroNote
local gridFrame = scroller(21, 339, MAINW - 31, H - 354, pageAreas)
local empty = label(24, 380, MAINW - 48, 60, { TextSize = 18, TextColor3 = C.sub, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Visible = false, Parent = pageAreas })

local cards = grid(gridFrame, 5, 164, 180, 11, function(f, item)
	f.BackgroundColor3, f.BackgroundTransparency = C.card, 0.08
	corner(10).Parent = f
	local stroke = make("UIStroke", { Thickness = 1, Color = C.line, Parent = f })
	local glow = make("Frame", { Size = UDim2.new(1, 0, 0, 118), Parent = f }, { corner(10), fade({ { 0, 0.45 }, { 1, 1 } }, 90) })
	local icon = make("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(100, 92), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Parent = f })
	local name = label(12, 110, 140, 36, { FontFace = FONT.bold, TextSize = 16, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, LineHeight = 0.95, Parent = f })
	local rare = label(12, 152, 74, 18, { TextSize = 14, Parent = f })
	local right = label(74, 152, 80, 18, { TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, Parent = f })
	local card = {}
	local function edge(over)
		local picked = item() == B.fish
		stroke.Color = picked and accent or over and C.sub or C.line
		stroke.Thickness = picked and 2.5 or 1
	end
	function card.Set(fish)
		drawIcon(icon, glow, fish)
		local r, has = records[fish], caught(fish)
		name.Text = fish
		name.TextColor3 = has and C.text or C.sub
		rare.Text = tostring(Fish[fish].Rarity)
		paint(rare, Fish[fish].Rarity)
		local shut = not has and infoOf(fish).shut and B.area == "All"
		right.Text = has and string.format("%s caught", commas(r.Total or 1)) or shut and "Locked area" or effort(fish)
		right.TextColor3 = has and C.sub or shut and C.warn or infoOf(fish).time and C.text or C.dim
		edge()
	end
	card.Edge = edge
	target(f, function() pickFish(item()) end, function(over)
		edge(over)
		tween(icon, 0.2, { Size = over and UDim2.fromOffset(110, 101) or UDim2.fromOffset(100, 92) })
	end)
	return card
end)

local show, order = "All", "Easiest"
local chips = {}
local function chip(parent, x, y, w, words, group, get, set)
	local f = box(x, y, w, 32, { BackgroundColor3 = C.card, Parent = parent }, { corner(8) })
	local t = label(0, 0, w, 32, { Text = words, FontFace = FONT.medium, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, Parent = f })
	local function draw(over)
		local picked = get() == group
		f.BackgroundColor3 = picked and C.raised or C.card
		f.BackgroundTransparency = picked and 0 or 0.25
		t.TextColor3 = (picked or over) and C.text or C.sub
	end
	table.insert(chips, draw)
	target(f, function()
		set(group)
		for _, d in chips do d() end
	end, draw)
	draw()
	return t
end

local function fillGrid(keep)
	local typed = search.Text:lower():gsub("^%s+", ""):gsub("%s+$", "")
	local list, source = {}, byName[B.area].fish
	if typed ~= "" then source = byName.All.fish end
	local seen = {}
	local function add(name)
		if seen[name] or typed ~= "" and not name:lower():find(typed, 1, true) then return end
		seen[name] = true
		local has = caught(name)
		if show == "All" or (show == "Caught") == has then table.insert(list, name) end
	end
	for _, name in source do add(name) end
	-- Event fish are not in the full list, a search still finds them.
	if typed ~= "" then
		for _, a in areas do
			if a.group ~= "First Sea" then for _, name in a.fish do add(name) end end
		end
	end
	table.sort(list, function(a, b)
		local x, y = caught(a), caught(b)
		if order == "Easiest" then
			if x ~= y then return y end
			if not x then
				local i, j = infoOf(a), infoOf(b)
				if i.rank ~= j.rank then return i.rank < j.rank end
				if (i.time or 0) ~= (j.time or 0) then return (i.time or 0) < (j.time or 0) end
			end
		end
		if order ~= "Name" then
			local r, s = rarityOrder(a), rarityOrder(b)
			if r ~= s then
				if order == "Rarity" then return r > s end
				return r < s
			end
		end
		return a < b
	end)
	cards.Set(list, keep)
	empty.Visible = #list == 0
	empty.Text = typed ~= "" and "No fish with that name. Check the spelling." or show == "Missing" and "Nothing missing here. This list is done." or "Nothing caught here yet."
	return list
end
for i, name in { "All", "Missing", "Caught" } do
	chip(pageAreas, 24 + (i - 1) * 88, 294, 82, name, name, function() return show end, function(v)
		show = v
		fillGrid()
	end)
end
label(MAINW - 316, 294, 60, 32, { Text = "Sort by", TextSize = 15, TextColor3 = C.sub, Parent = pageAreas })
for i, name in { "Easiest", "Rarity", "Name" } do
	chip(pageAreas, MAINW - 254 + (i - 1) * 80, 294, 74, name, name, function() return order end, function(v)
		order = v
		fillGrid()
	end)
end

---------------------------------------------------------------- trips

local close
-- Closes the screen first, so you see where you land.
local function trip(fn)
	close()
	task.spawn(function()
		task.wait(0.15)
		wake()
		local ok, e = pcall(fn)
		if not ok then log("trip error", e) end
	end)
end

heroGo = button(pageAreas, 24, 236, 230, 42, "Teleport", true, function()
	local a = byName[B.area]
	if a.way then trip(a.way.fn) end
end)
local heroArrow = Guide.switch(pageAreas, 266, 236, 126, 42, function() return B.area ~= "All" and B.area or nil end)
heroNote = label(406, 236, MAINW - 430, 42, { TextSize = 16, TextWrapped = true, Parent = pageAreas })

local function drawHero()
	local a = byName[B.area]
	local typed = search.Text:gsub("%s", "") ~= ""
	heroTitle.Text = typed and "Search" or a.title
	heroHint.Text = typed and "Matches from every area, your missing fish included." or a.hint or (a.past and "This event is over. Its fish come back only if the game brings them back." or "")
	heroCount.Text = string.format("%d of %d", a.got, a.all)
	heroPercent.Text = string.format("%.0f%%", a.got / a.all * 100)
	tween(heroBar, 0.5, { Size = UDim2.fromScale(a.got / a.all, 1) })
	local w = a.way
	heroGo.frame.Visible = w ~= nil and not typed
	heroArrow.hidden = typed
	heroArrow.Draw()
	local x = w and not typed and 266 or 24
	heroArrow.frame.Position = UDim2.fromOffset(x, 236)
	x += heroArrow.frame.Visible and 140 or 4
	heroNote.Position, heroNote.Size = UDim2.fromOffset(x, 236), UDim2.fromOffset(MAINW - x - 24, 42)
	if typed then
		heroNote.Text = ""
	elseif w and w.direct then
		heroGo.Set("Teleport there")
		heroNote.Text = a.open and "" or "You have not been here yet"
	elseif w then
		heroGo.Set("Go to the entrance")
		heroNote.Text = string.format("Takes you to %s. %s: %s", w.place, a.open and "Unlocked" or LEVEL[w.level], w.need)
	else
		heroNote.Text = (a.name == "All" or a.past) and "" or heroArrow.frame.Visible and "No teleport leads here, follow the arrow" or a.open and "Swim or sail there, no teleport leads here" or "Not reached yet, no teleport leads here"
	end
	heroNote.TextColor3 = a.open and C.sub or C.warn
end

---------------------------------------------------------------- sidebar rows

local rows, heads, folded = {}, {}, { ["Past events and specials"] = true }
local layoutSide
local function sideRow(a, depth)
	local x = 2 + depth * 14
	local f = box(x, 0, SIDE - 38 - x, 52, { BackgroundColor3 = C.card, Parent = sideList }, { corner(8) })
	local pic = make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = a.banner or "", ScaleType = Enum.ScaleType.Crop, Parent = f }, { corner(8), fade({ { 0, 0.88 }, { 0.5, 0.7 }, { 1, 0.25 } }, 0) })
	local stroke = make("UIStroke", { Thickness = 2, Color = a.color, Enabled = false, Parent = f })
	local w = SIDE - 38 - x
	local name = label(12, 7, w - 86, 22, { Text = a.title, FontFace = FONT.bold, TextSize = 16, Parent = f })
	local num = label(w - 78, 7, 68, 22, { TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.6, Parent = f })
	local track = box(12, 36, w - 24, 4, { BackgroundColor3 = C.black, Parent = f }, { corner(2) })
	track.BackgroundTransparency = 0.45
	local bar = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = a.color, Parent = track }, { corner(2) })
	local row = { area = a, frame = f }
	function row.Draw()
		num.Text = a.got == a.all and "Done" or string.format("%d / %d", a.got, a.all)
		num.TextColor3 = a.got == a.all and a.color or C.text
		bar.Size = UDim2.fromScale(a.got / a.all, 1)
		local picked = B.area == a.name and B.page == "Areas"
		stroke.Enabled = picked
		name.TextColor3 = (a.open or a.past) and C.text or C.sub
		pic.ImageColor3 = (a.open or picked) and C.white or Color3.fromRGB(120, 130, 140)
	end
	target(f, function() pickArea(a.name) end, function(over) tween(f, 0.15, { BackgroundColor3 = over and C.raised or C.card }) end)
	table.insert(rows, row)
	return row
end
do
	local kids = {}
	for _, a in areas do
		if a.parent and byName[a.parent] and a.group == "First Sea" then
			kids[a.parent] = kids[a.parent] or {}
			table.insert(kids[a.parent], a)
		end
	end
	local function sorted(list)
		table.sort(list, function(a, b)
			if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
			return a.title < b.title
		end)
		return list
	end
	sideRow(byName.All, 0)
	for _, group in { "On now", "First Sea", "Past events and specials" } do
		local list = {}
		for _, a in areas do
			if a.name ~= "All" and a.group == group and not (group == "First Sea" and a.parent and byName[a.parent]) then table.insert(list, a) end
		end
		if #list > 0 then
			local head = box(0, 0, SIDE - 38, 30, { Parent = sideList })
			local t = label(4, 4, SIDE - 50, 24, { FontFace = FONT.medium, TextSize = 15, TextColor3 = C.sub, Parent = head })
			table.insert(rows, { head = true, group = group, frame = head, Draw = function() t.Text = folded[group] and string.format("%s, show %d", group, #list) or group end })
			target(head, function()
				folded[group] = not folded[group]
				layoutSide()
			end, function(over) t.TextColor3 = over and C.text or C.sub end)
			for _, a in sorted(list) do
				sideRow(a, 0).group = group
				for _, k in sorted(kids[a.name] or {}) do sideRow(k, 1).group = group end
			end
		end
	end
end
function layoutSide()
	local y = 2
	for _, r in rows do
		local shown = r.head or not folded[r.group]
		r.frame.Visible = shown
		if shown then
			r.frame.Position = UDim2.fromOffset(r.frame.Position.X.Offset, y)
			y += r.head and 32 or 58
			r.Draw()
		end
	end
	sideList.CanvasSize = UDim2.fromOffset(0, y)
end

---------------------------------------------------------------- fish details

local detail = box(MAINW, 64, DETAIL - 16, H - 80, { BackgroundColor3 = C.side, Parent = content }, { corner(14), make("UIStroke", { Color = C.line }) })
detail.BackgroundTransparency = 0.06
local DW = DETAIL - 16
local stageGlow = make("Frame", { Size = UDim2.fromOffset(DW, 230), Parent = detail }, { corner(14), fade({ { 0, 0.4 }, { 1, 1 } }, 90) })
local stage = make("ViewportFrame", { Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(DW - 20, 196), BackgroundTransparency = 1, Ambient = Color3.fromRGB(218, 218, 218), LightColor = Color3.fromRGB(140, 140, 140), Parent = detail })
local flat = make("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(DW / 2, 16), Size = UDim2.fromOffset(176, 176), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Parent = detail })
local D = {}
D.Name = label(18, 204, DW - 36, 34, { FontFace = FONT.title, TextSize = 23, Parent = detail })
D.Rare = label(18, 238, 110, 22, { FontFace = FONT.bold, TextSize = 16, Parent = detail })
D.Area = label(128, 238, DW - 146, 22, { TextSize = 16, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right, Parent = detail })
D.State = label(18, 262, DW - 36, 22, { TextSize = 16, Parent = detail })
box(18, 294, DW - 36, 1, { BackgroundColor3 = C.line, Parent = detail })
D.Hint = label(18, 304, DW - 36, 60, { TextSize = 16, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })
D.Where = label(18, 368, DW - 36, 40, { TextSize = 15, TextWrapped = true, TextColor3 = C.sub, TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })
local facts = {}
for i, name in { "Time of day", "Weather", "Season", "Bait", "Your best rod", "Chance per cast", "Time to catch", "Weight", "Base price", "XP" } do
	local y = 418 + (i - 1) * 27
	label(18, y, 120, 24, { Text = name, TextSize = 15, TextColor3 = C.sub, Parent = detail })
	facts[name] = label(136, y, DW - 154, 24, { TextSize = 15, FontFace = FONT.medium, TextXAlignment = Enum.TextXAlignment.Right, Parent = detail })
end
D.Match = label(18, 692, DW - 36, 22, { TextSize = 15, Parent = detail })
D.Note = label(18, 716, DW - 36, 40, { TextSize = 15, TextWrapped = true, TextColor3 = C.warn, TextYAlignment = Enum.TextYAlignment.Center, Parent = detail })
local goKind
D.Go = button(detail, 18, H - 80 - 58, 196, 42, "Take me there", true, function()
	local name = B.fish
	if goKind == "water" then
		trip(function()
			local A = main()
			A.goFish(name)
			local at = A.whereTo(name)
			if at and at.here and at.zone and not A.cageOnly(name) then A.useBestRod({ [A.comesFrom(name) or name] = true }) end
		end)
	elseif goKind == "area" then
		trip(areaOf(name).way.fn)
	end
end)
D.Arrow = button(detail, 224, H - 80 - 58, DW - 242, 42, "Arrow", false, function()
	local name = B.fish
	if D.route then return Guide.set(D.route, not Guide.on[D.route]) end
	close()
	main().pickFish(name)
end)

local spin
local function setModel(name)
	if spin then
		spin.model:Destroy()
		spin.camera:Destroy()
		spin = nil
	end
	flat.Image = Fish[name].Icon or ""
	flat.Visible = true
	task.spawn(function()
		local ok, m = pcall(Assets.getAsync, "fish", name)
		wake()
		if not ok or not m or B.fish ~= name or not B.alive then return end
		local copy = m:Clone()
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") and d.Material == Enum.Material.Neon then d.Material = Enum.Material.Plastic end
		end
		local camera = Instance.new("Camera")
		copy.Parent, camera.Parent = stage, stage
		stage.CurrentCamera = camera
		local ok2, far, mid = pcall(function()
			local v = Viewport.new(stage, camera)
			local frame = copy:GetBoundingBox()
			v:SetModel(copy)
			return v:GetFitDistance(frame.Position) * (Fish[name].ViewportSizeOffset or 1), frame.Position
		end)
		if not ok2 then
			copy:Destroy()
			camera:Destroy()
			return log("model error", far)
		end
		spin = { model = copy, camera = camera, far = far, mid = mid, turn = 0.6 }
		flat.Visible = false
	end)
end

local function listed(v)
	if type(v) == "string" then v = { v } end
	if type(v) ~= "table" or #v == 0 or v[1] == "None" or v[1] == "Any" then return nil end
	return v
end
local function drawWhere()
	local name = B.fish
	if not name then return end
	local A, a, f = main(), areaOf(name), Fish[name]
	local ok, at = pcall(A.whereTo, name)
	if not ok then at = nil end
	local i = infoOf(name)
	D.Where.Text = at and at.text and at.text ~= f.Hint and "Where: " .. at.text or a and "Where: " .. a.title or ""
	goKind = nil
	D.Note.Text = ""
	if at and at.here then
		D.Go.Set("You are there", false)
		D.Note.Text = at.weak and at.best or ""
	elseif at and at.trip and not (a and a.past) then
		goKind = "water"
		D.Go.Set(at.trip == "search" and "Search for it" or "Take me there")
		D.Note.Text = at.weak and at.best or ""
	elseif a and a.way then
		goKind = "area"
		D.Go.Set(a.way.direct and "Teleport to area" or "Go to entrance")
		D.Note.Text = not a.way.direct and (a.open and "Entrance: " or LEVEL[a.way.level] .. ": ") .. a.way.need or ""
	else
		D.Go.Set("No teleport", false)
		D.Note.Text = a and a.past and "The event that gives this fish is over" or ""
	end
	local spot = at ~= nil and at.pos ~= nil and not at.here
	D.route = not spot and not (at and at.here) and a and Guide.route(a.name) and a.name or nil
	D.Arrow.Set(D.route and (Guide.on[D.route] and "Arrow on" or "Arrow off") or "Arrow", spot or D.route ~= nil)

	-- What the fish likes against what the world has now.
	local now = { ["Time of day"] = RS.world.cycle.Value, Weather = RS.world.weather.Value, Season = Season.get(player) }
	local likes = { ["Time of day"] = listed(f.FavouriteTime), Weather = listed(f.Weather), Season = listed(f.Seasons) }
	local fits, wants = 0, 0
	for key, current in now do
		local want = likes[key]
		facts[key].Text = want and table.concat(want, ", ") or "Any"
		local match = want ~= nil and table.find(want, current) ~= nil
		if want then wants += 1 end
		if match then fits += 1 end
		facts[key].TextColor3 = match and accent or want and C.text or C.sub
	end
	D.Match.Text = wants == 0 and "Bites in any conditions" or fits == wants and "Conditions are right, now" or string.format("%d of %d conditions fit now", fits, wants)
	D.Match.TextColor3 = (wants == 0 or fits == wants) and accent or C.sub
	return i
end
local function drawDetail()
	local name = B.fish
	detail.Visible = B.page ~= "Travel"
	if not name then return end
	local f, r, i, a = Fish[name], records[name], infoOf(name), areaOf(name)
	D.Name.Text = name
	D.Name.TextSize = #name > 22 and 18 or 23
	D.Rare.Text = tostring(f.Rarity)
	paint(D.Rare, f.Rarity)
	stageGlow.BackgroundColor3 = rarityColor(f.Rarity)
	D.Area.Text = a and a.title or tostring(f.From or "No fixed area")
	if caught(name) then
		D.State.Text = string.format("Caught %s, largest %s kg", (r.Total or 1) == 1 and "once" or commas(r.Total) .. " times", r.HighestWeight and kilos(r.HighestWeight) or "?")
		D.State.TextColor3 = accent
	else
		D.State.Text = "Not caught yet"
		D.State.TextColor3 = C.warn
	end
	local hint = tostring(f.Hint or "")
	D.Hint.Text = (hint == "" or hint == "???") and "The game keeps this one secret. The facts below still count." or hint
	local bait = listed(f.FavouriteBait)
	facts.Bait.Text = bait and table.concat(bait, ", ") or "Any"
	local rod
	if i.water then
		local ok, best = pcall(main().bestRod, { i.water }, f.WeightPool[1] / 10)
		rod = ok and best or nil
	end
	facts["Your best rod"].Text = rod or "-"
	facts["Chance per cast"].Text = i.harpoon and "Harpoon it" or i.time and (6 / i.time >= 0.01 and string.format("%.0f%%", math.min(600 / i.time, 100)) or string.format("1 in %s", commas(math.round(i.time / 6)))) or "-"
	facts["Time to catch"].Text = i.harpoon and "Swims around there" or i.time and clock(i.time) or not caught(name) and i.why or "-"
	facts.Weight.Text = string.format("%s to %s kg", kilos(f.WeightPool[1] / 10), kilos(f.WeightPool[2] / 10))
	facts["Base price"].Text = commas(tonumber(f.Price) or 0) .. " C$"
	facts.XP.Text = commas(tonumber(f.XP) or 0)
	drawWhere()
end
function pickFish(name)
	if not name then return end
	local new = B.fish ~= name
	B.fish = name
	for _, c in cards.cards do
		if c.item then c.Edge() end
	end
	if B.drawEasy then B.drawEasy() end
	if new then setModel(name) end
	drawDetail()
end

---------------------------------------------------------------- page: easiest

local pageEasy = pages.Easiest
label(24, 78, MAINW - 48, 58, { Text = "Easiest next", FontFace = FONT.title, TextSize = 44, Parent = pageEasy })
local easyHint = label(24, 138, MAINW - 60, 24, { TextSize = 17, TextColor3 = Color3.fromRGB(206, 219, 227), Parent = pageEasy })
local LEFTW = 540
local method, methods = "Rod", { "Rod", "Crab cage", "Other" }
local fillEasy
local methodLabels = {}
for i, name in methods do
	methodLabels[name] = chip(pageEasy, 24 + (i - 1) * 152, 184, 146, name, name, function() return method end, function(v)
		method = v
		local list = fillEasy()
		if list[1] then pickFish(list[1]) end
	end)
end
local easyFrame = scroller(21, 227, LEFTW + 3, H - 242, pageEasy)
local easy = grid(easyFrame, 1, LEFTW - 14, 66, 8, function(f, item)
	f.BackgroundColor3, f.BackgroundTransparency = C.card, 0.05
	corner(10).Parent = f
	local stroke = make("UIStroke", { Color = C.line, Parent = f })
	local rank = label(0, 0, 48, 66, { FontFace = FONT.bold, TextSize = 18, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Center, Parent = f })
	local glow = box(48, 6, 62, 54, { BackgroundColor3 = C.white, Parent = f }, { corner(8) })
	glow.BackgroundTransparency = 0.6
	local icon = make("ImageLabel", { Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(54, 50), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Parent = glow })
	local name = label(124, 11, 270, 24, { FontFace = FONT.bold, TextSize = 17, Parent = f })
	local place = label(124, 34, 270, 20, { TextSize = 15, TextColor3 = C.sub, Parent = f })
	local time = label(LEFTW - 144, 11, 116, 24, { FontFace = FONT.bold, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right, Parent = f })
	local rare = label(LEFTW - 144, 34, 116, 20, { TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, Parent = f })
	local card = {}
	function card.Edge(over)
		local picked = item() == B.fish
		stroke.Color = picked and accent or over and C.sub or C.line
		stroke.Thickness = picked and 2.5 or 1
	end
	function card.Set(fish, n)
		drawIcon(icon, glow, fish)
		rank.Text, name.Text, time.Text = tostring(n), fish, effort(fish)
		local a = areaOf(fish)
		place.Text = (infoOf(fish).water or a and a.title or "No fixed area"):gsub("^Astral Observatory %- ", "Astral cavern, ")
		rare.Text = tostring(Fish[fish].Rarity)
		paint(rare, Fish[fish].Rarity)
		card.Edge()
	end
	target(f, function() pickFish(item()) end, card.Edge)
	return card
end)
function B.drawEasy()
	for _, c in easy.cards do
		if c.item then c.Edge() end
	end
end

local RIGHTX, RIGHTW = 24 + LEFTW + 16, MAINW - LEFTW - 58
label(RIGHTX, 184, RIGHTW, 32, { Text = "Areas to unlock", FontFace = FONT.bold, TextSize = 19, Parent = pageEasy })
local unlockFrame = scroller(RIGHTX - 3, 227, RIGHTW + 13, H - 242, pageEasy)
local unlock = grid(unlockFrame, 1, RIGHTW - 4, 150, 10, function(f, item)
	f.BackgroundColor3, f.BackgroundTransparency = C.card, 0
	corner(10).Parent = f
	local pic = make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Parent = f }, { corner(10), fade({ { 0, 0.3 }, { 1, 0.86 } }, 90) })
	local w = RIGHTW - 4
	local name = label(14, 10, w - 140, 26, { FontFace = FONT.title, TextSize = 18, TextStrokeTransparency = 0.7, Parent = f })
	local gain = label(14, 37, w - 28, 20, { FontFace = FONT.bold, TextSize = 15, TextStrokeTransparency = 0.7, Parent = f })
	local need = label(14, 60, w - 28, 38, { TextSize = 15, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextStrokeTransparency = 0.7, Parent = f })
	local card = {}
	local go = button(f, 14, 106, 150, 34, "Go to entrance", false, function()
		local a = item()
		if a and a.way then trip(a.way.fn) end
	end)
	go.label.TextSize = 15
	local arrow = Guide.switch(f, w - 114, 10, 102, 28, function() local a = item() return a and a.name end)
	target(box(w - 122, 106, 108, 34, { Parent = f }, { label(0, 0, 108, 34, { Text = "See its fish", TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right }) }), function()
		local a = item()
		if a then pickArea(a.name) end
	end)
	function card.Set(a)
		pic.Image = a.banner or ""
		name.Text = a.title
		gain.Text = string.format("%s, %d quick fish of %d", a.way and LEVEL[a.way.level or 1] or "No teleport", a.quick, a.all)
		gain.TextColor3 = a.color
		need.Text = a.way and a.way.need or a.hint or ""
		go.Set(a.way and (a.way.direct and "Teleport there" or "Go to entrance") or "No teleport", a.way ~= nil)
		arrow.Draw()
	end
	return card
end)

function fillEasy(keep)
	local lists = { Rod = {}, ["Crab cage"] = {}, Other = {} }
	for _, name in byName.All.fish do
		if caught(name) then continue end
		local i, a = infoOf(name), areaOf(name)
		local reach = not a or a.open or a.way and a.way.direct
		if i.time then
			if reach then table.insert(lists.Rod, name) end
		elseif reach then
			table.insert(lists[i.why == "Crab cage" and "Crab cage" or "Other"], name)
		end
	end
	for key, list in lists do
		table.sort(list, function(a, b)
			local i, j = infoOf(a), infoOf(b)
			if i.time and j.time and i.time ~= j.time then return i.time < j.time end
			local r, s = rarityOrder(a), rarityOrder(b)
			if r ~= s then return r < s end
			return a < b
		end)
		methodLabels[key].Text = string.format("%s, %d", key, #list)
	end
	easy.Set(lists[method], keep)
	local locked = {}
	for _, e in main().ease.list do
		local a = byName[e.name]
		if a and not a.open and not (a.way and a.way.direct) and not a.past then
			a.quick = e.quick
			table.insert(locked, a)
		end
	end
	-- Short trips first, then the areas that give the most.
	table.sort(locked, function(a, b)
		local x, y = a.way and a.way.level or 4, b.way and b.way.level or 4
		if (a.quick > 0) ~= (b.quick > 0) then return a.quick > 0 end
		if x ~= y then return x < y end
		if a.quick ~= b.quick then return a.quick > b.quick end
		return a.name < b.name
	end)
	unlock.Set(locked, keep)
	local quick = 0
	for _, name in lists.Rod do
		if infoOf(name).time <= 600 then quick += 1 end
	end
	easyHint.Text = string.format("%d missing fish take under 10 minutes each in areas you reach. Ranked for your rods, without bait.", quick)
	return lists[method], locked
end

---------------------------------------------------------------- page: travel

local pageTravel = pages.Travel
label(24, 78, 700, 58, { Text = "Travel", FontFace = FONT.title, TextSize = 44, Parent = pageTravel })
label(24, 138, 900, 24, { Text = "Click a card to teleport. Its Arrow switch leads you there on foot, first to the entrance, then inside.", TextSize = 17, TextColor3 = Color3.fromRGB(206, 219, 227), Parent = pageTravel })
Guide.clear = button(pageTravel, W - SIDE - 226, 130, 190, 36, "", false, function()
	for name in table.clone(Guide.on) do Guide.set(name, false) end
end)
Guide.draw()
local travelFrame = scroller(21, 181, W - SIDE - 31, H - 196, pageTravel)
local ALIAS = { ["Statue Of Sovereignty"] = "Keepers Altar", ["The Laboratory"] = "Mariana's Veil", ["Trident"] = "Desolate Deep", ["Oscar's Locker"] = "Terrapin", ["The Arch"] = "Castaway Cliffs",
	["Harvesters Spike"] = "Ocean", ["Birch Cay"] = "Everturn Forest", ["Haddock Rock"] = "Ocean", ["Earmark Island"] = "Ocean", ["Reinforced Crab Cages"] = "Boreal Pines", ["Toxic Grove entrance"] = "Toxic Grove" }
local trips = {}
local function buildTravel()
	local A = main()
	local y, cols, w, h, gap = 3, 5, 232, 104, 12
	local function group(title, list)
		if #list == 0 then return end
		label(3, y, 800, 28, { Text = title, FontFace = FONT.bold, TextSize = 19, Parent = travelFrame })
		y += 38
		for i, t in list do
			local place = Places[t.art or t.name] or Places[ALIAS[t.name]] or {}
			local f = box(3 + ((i - 1) % cols) * (w + gap), y + (i - 1) // cols * (h + gap), w, h, { BackgroundColor3 = C.card, Parent = travelFrame }, { corner(10) })
			local pic = make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = place.Banner or "", ScaleType = Enum.ScaleType.Crop, Parent = f }, { corner(10), fade({ { 0, 0.15 }, { 0.45, 0.35 }, { 1, 0.9 } }, 90) })
			local stroke = make("UIStroke", { Color = C.line, Parent = f })
			label(12, h - 50, w - 24, 24, { Text = t.name, FontFace = FONT.bold, TextSize = 17, TextStrokeTransparency = 0.6, Parent = f })
			label(12, h - 28, w - 24, 20, { Text = t.note, TextSize = 14, TextColor3 = Color3.fromRGB(200, 214, 223), TextStrokeTransparency = 0.7, Parent = f })
			target(f, function() trip(t.fn) end, function(over)
				stroke.Color, stroke.Thickness = over and accent or C.line, over and 2.5 or 1
				pic.ImageColor3 = over and C.white or Color3.fromRGB(205, 212, 218)
			end)
			pic.ImageColor3 = Color3.fromRGB(205, 212, 218)
			t.key = t.key or t.art or t.name
			t.switch = Guide.switch(f, w - 104, 8, 96, 26, function() return t.key end)
			t.switch.Draw()
			table.insert(trips, t)
		end
		y += math.ceil(#list / cols) * (h + gap) + 14
	end
	local function area(name) local a = byName[name] return a and string.format("%d of %d fish", a.got, a.all) or "No bestiary of its own" end
	local islands, caves, gates, far, spots = {}, {}, {}, {}, {}
	for _, r in A.regions do table.insert(islands, { name = r.name, note = area(r.name), fn = function() return A.travel(r) end }) end
	for _, c in A.caves do table.insert(caves, { name = c[1], note = byName[c[1]] and area(c[1]) or c[2], fn = function() return A.cave(c[1]) end }) end
	for name, v in WAYS do
		if byName[name] then
			local guard = false
			for _, z in game:GetService("CollectionService"):GetTagged("Anti_Zone_Exploit") do
				if z.Name == name then guard = true end
			end
			table.insert(v[1].up and caves or (guard or name == "Fischmas 3") and gates or far, { name = byName[name].title, art = name, note = v[1].up and area(name) or "To " .. v[1].place, fn = function() return goVia(v[1]) end })
		end
	end
	for _, s in A.spots do table.insert(spots, { name = s[1], note = s[2], fn = function() return A.toPoint(s[3], s[1]) end }) end
	table.insert(spots, { name = "Chasm entrance", art = "Mineshaft", note = "Sunstone", key = "Mineshaft", fn = function() return goVia(WAYS.Mineshaft[1]) end })
	table.insert(spots, { name = "Moosewood train", art = "Moosewood", note = "To the North Pole", key = "Fischmas 3", fn = function() return goVia(V.TRAIN) end })
	for _, list in { islands, caves, gates, far } do table.sort(list, function(a, b) return a.name < b.name end) end
	group("Islands", islands)
	group("Caves and hidden places", caves)
	group("Guarded areas, you arrive at the entrance", gates)
	group("Other areas, you arrive at the closest place", far)
	group("Special spots", spots)
	travelFrame.CanvasSize = UDim2.fromOffset(0, y)
end

---------------------------------------------------------------- showing it

local building = false
local lastBuild, lastGot = 0, -1
local function redraw(keep)
	setRing(world.got / math.max(world.all, 1))
	sideCount.Text = string.format("%d of %d fish", world.got, world.all)
	sideLeft.Text = string.format("%d to go", world.all - world.got)
	layoutSide()
	if B.page == "Areas" then
		drawHero()
		local list = fillGrid(keep)
		if not B.fish and list[1] then pickFish(list[1]) end
	elseif B.page == "Easiest" then
		fillEasy(keep)
	end
	drawDetail()
end
B.redraw = redraw

-- The time estimates take a moment, so the screen opens first and fills them in after.
local function estimate()
	if building then return end
	building = true
	task.spawn(function()
		local A = main()
		local ok, e = pcall(A.ease.build)
		wake()
		building = false
		lastBuild = os.clock()
		if not ok then return log("estimate error", e) end
		table.clear(info)
		if B.alive and B.open then redraw(true) end
	end)
end

function showPage(name)
	B.page = name
	for key, p in pages do p.Visible = key == name end
	for key, t in tabs do
		t.bar.Visible = key == name
		t.label.TextColor3 = key == name and C.text or C.sub
	end
	if name == "Travel" and #trips == 0 then buildTravel() end
	local a = byName[B.area]
	setArt(name == "Areas" and a.banner or name == "Easiest" and Places["Coral Bastion"].Banner or Places["Ocean"].Banner)
	setAccent(name == "Areas" and a.color or byName.All.color)
	if name == "Easiest" then
		local list = fillEasy()
		if list[1] then pickFish(list[1]) end
	end
	redraw()
end
function pickArea(name)
	B.area = name
	if search.Text ~= "" then search.Text = "" end
	sound({ "player", "bestiaryCatagory" })
	B.fish = nil
	showPage("Areas")
end
B.pickArea, B.pickFish, B.showPage, B.trips, B.search, B.grid = pickArea, pickFish, showPage, trips, search, gridFrame

on(search:GetPropertyChangedSignal("Text"), function()
	if B.page ~= "Areas" then showPage("Areas") end
	drawHero()
	local list = fillGrid()
	if list[1] and search.Text ~= "" then pickFish(list[1]) end
end)

-- The game's own screen still holds the rod and companion lists.
local native = false
local function gameFrame()
	local hud = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("hud")
	return hud and hud:FindFirstChild("safezone") and hud.safezone:FindFirstChild("bestiary")
end
-- The game puts the item away when its screen hides, so that screen stays on and shrinks to nothing.
local shrink
local function shrinkGame(on)
	local frame = gameFrame()
	if not frame then return end
	if not shrink or shrink.scale.Parent ~= frame then
		local own = frame:FindFirstChildOfClass("UIScale")
		shrink = { scale = own or make("UIScale", { Parent = frame }), was = own and own.Scale or 1, made = own == nil }
	end
	shrink.scale.Scale = on and 0.001 or shrink.was
end
local function heldItem()
	local char = player.Character
	return char and char:FindFirstChild("Bestiary")
end

local menuWas, openedAt, byItem = false, 0, false
local function show2(item)
	patch()
	B.open, openedAt, byItem = true, os.clock(), item == true
	local ui = main().ui
	menuWas = ui.window.Visible
	if menuWas then ui:Show(false) end
	count()
	gui.Enabled = true
	local full = fit()
	scale.Scale = full * 0.95
	tween(scale, 0.28, { Scale = full })
	shade.BackgroundTransparency = 1
	tween(shade, 0.25, { BackgroundTransparency = 0.45 })
	halves[1].Rotation, halves[0].Rotation = 0, 180
	showPage(B.page)
	-- Cards measure against the final size, so they are placed once more when the window has settled.
	task.delay(0.3, function()
		wake()
		if B.open then
			cards.Draw(true)
			easy.Draw(true)
			unlock.Draw(true)
		end
	end)
	if not main().ease.ready or lastGot ~= world.got or os.clock() - lastBuild > 300 then
		lastGot = world.got
		estimate()
	end
end
-- Graft turns a thread away once in a while. Then the screen closes again and the next frame gets another try.
local wanted
function B.show(item)
	if B.open or not B.alive then return end
	wake()
	local ok, e = pcall(show2, item)
	if ok then
		wanted = nil
		return
	end
	log("open error", e)
	B.open = false
	pcall(function() gui.Enabled = false end)
	wanted = wanted or { item = item, tries = 0 }
	wanted.tries += 1
	if wanted.tries > 8 then wanted = nil end
end
function close(keepItem)
	if not B.open then return end
	B.open = false
	search:ReleaseFocus()
	gui.Enabled = false
	if menuWas and main() and main().alive then main().ui:Show(true) end
	if not keepItem and heldItem() then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:UnequipTools() end
	end
end
B.hide = close

do
	local x = W - SIDE - 16
	button(content, x - 80, 14, 80, 36, "Close", false, function() close() end)
	button(content, x - 270, 14, 180, 36, "Rods and companions", false, function()
		local frame = gameFrame()
		if not frame then return end
		native = true
		shrinkGame(false)
		local item = heldItem()
		close(true)
		if not item then Backpack.equipItemByName("Bestiary") end
	end)
end

-- The item turns the game's screen on. This one takes its place.
local hooked
local function hook()
	local frame = gameFrame()
	if not frame or frame == hooked then return end
	hooked = frame
	on(frame:GetPropertyChangedSignal("Visible"), function()
		if not B.alive or frame ~= hooked then return end
		if not frame.Visible then
			native = false
			shrinkGame(true)
		elseif not native then
			wanted = { item = true, tries = 0 }
		end
	end)
	native = false
	shrinkGame(true)
	if frame.Visible then wanted = { item = true, tries = 0 } end
end

---------------------------------------------------------------- input and clock

local held, changedAt, hovered = false, 0, nil
function B.mouseAt()
	local m = UIS:GetMouseLocation()
	return m.X, m.Y
end
local function press()
	held, changedAt = true, os.clock()
	if not B.open then return end
	local x, y = B.mouseAt()
	if overMenu(x, y) then return end
	local t = hit(x, y)
	if search:IsFocused() and not (t and t.obj == searchBack) then search:ReleaseFocus() end
	if t then return t.press() end
	if not inWindow(x, y) and os.clock() - openedAt > 0.4 then close() end
end
B.press, B.hit = press, hit
on(UIS.InputBegan, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 and (not held or os.clock() - changedAt > 0.08) then press() end
end)
on(UIS.InputEnded, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then held, changedAt = false, os.clock() end
end)

local nextLook, nextHook = 0, 0
on(RunService.Heartbeat, function(dt)
	local now = os.clock()
	if now > nextHook then
		nextHook = now + 0.5
		hook()
		if main() and main().alive then patch() end
	end
	if wanted and not B.open then B.show(wanted.item) end
	if next(Guide.on) then
		wake()
		Guide.step()
	end
	if not B.open then return end
	local down = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	if down ~= held and now - changedAt > 0.05 then
		if down then press() else held, changedAt = false, now end
		if not B.open then return end
	end
	local x, y = B.mouseAt()
	local t = not overMenu(x, y) and hit(x, y) or nil
	if t ~= hovered then
		if hovered and hovered.hover then hovered.hover(false) end
		hovered = t
		if t and t.hover then t.hover(true) end
	end
	if spin and detail.Visible then
		spin.turn += dt * 0.4
		spin.camera.CFrame = CFrame.new(spin.mid) * CFrame.fromEulerAnglesYXZ(0, spin.turn, 0.436) * CFrame.new(0, 0, spin.far)
	end
	if byItem and now - openedAt > 0.4 and not heldItem() then return close() end
	if now > nextLook then
		nextLook = now + 1
		if detail.Visible then drawWhere() end
		-- A new catch shows up on its own.
		local before = world.got
		count()
		if world.got ~= before then
			redraw(true)
			lastGot = world.got
			estimate()
		end
	end
end)

function B.unload()
	if not B.alive then return end
	close()
	for name in table.clone(Guide.on) do Guide.set(name, false) end
	B.alive = false
	for _, c in B.conns do pcall(function() c:Disconnect() end) end
	if patched then
		rawset(patched, "Covers", nil)
		rawset(patched, "_hit", nil)
	end
	if shrink then
		shrinkGame(false)
		if shrink.made then shrink.scale:Destroy() end
	end
	gui:Destroy()
end

count()
patch()
hook()
main().ui:Notify("Bestiary ready, take out the Bestiary item", 4)
log("loaded", #areas, "areas")
