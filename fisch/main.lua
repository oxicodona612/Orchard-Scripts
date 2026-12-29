--[[
  Fisch auto cast + auto shake + auto reel + auto harpoon pull
  Target : Fisch (PlaceId 16732694052)
  Engine : Roblox, Luau, run in Graft
  Run    : paste this whole file into the executor and run it once you are in the game. No other file is needed.
           Hold a rod and turn on Auto cast, or cast by hand. Running it again replaces the old copy.
  Menu   : Home. Settings are saved in workspace/fisch_auto_config.json.
  Stop   : getgenv().FischAuto.unload()

  Cast : calls the rod script's own click handler, then lets go when the power bar enters the perfect window.
  Shake: takes the popup's onShake function as the game connects it, and calls it each frame. The game drops clicks closer than
         0.25 / ShakeScale seconds, so this lands on its fastest accepted rate.
  Reel : clones the fish's seeded Random to read its next jumps, simulates the bar 1.2s ahead for
         a set of hold/release plans each frame, then applies the first input of the best plan
         through the game's own input methods.
  Pull : clicks the harpoon minigame's buttons through the button's own Click method, soonest to vanish first.
  Find : reads the fish models the game loads around you, and marks the kind you typed.
  Best : prices each swimming fish with the game's own sell formula, at its average weight and with its mutation.
  XP   : ranks swimming fish by the game's base XP. Your harpoon catches replace it with real numbers.
  Hunt : goes to the best XP or Peppermint fish, stops 16 to 45 studs away, and shoots through the gun's own fire function.
         It stays within a set distance of where you turned it on, and moves only where open space leads from there.
         It keeps clear of kill zones, sea mines and fish that hurt, and brings you back when it stops or you lose health.
  Area : harpoons the missing bestiary fish that swim near you, and uses the rod for the rest.
         A click on a missing fish shows where it bites, with an arrow and a pin on the map.
  Worth: adds up the game's own sell price for every fish you carry, and shows it beside your money.
  Line : the game tells your client which fish is on the line when the reel starts. The label above the bar shows it.
  Sell : teleports to the nearest merchant, picks the "sell my inventory" line of the talk menu, then teleports back.
         It turns on every option in the game's Auto-sell Preferences first. Favourites are never sold.
  Swim : raises the game's own water speed attribute, so the boost ends when you leave the water.
  Glide: raises the game's own glider speed attribute. Gliders you steer with the camera get a higher top speed and dive gain.
  Air  : the server counts air, and drains it only while your humanoid state is Swimming. When air runs low the script
         shows the Running state for about a second, which refills it, and steers you itself for that time.
  Jump : a Space press in the air starts a new jump.
  Click: Ctrl + click sends you to the spot under the mouse. Seats and catches block it. Guarded areas block it from outside.
  Log  : Graft drops prints from event threads, so results are kept in FischAuto.logs and history.
]]

local G = getgenv()
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
-- Graft drops a thread's access to the menu and to key presses after a yield, and ignores a request for the level it
-- still reports. Going down first makes the request count.
local function wake()
	if setthreadidentity then
		setthreadidentity(2)
		setthreadidentity(8)
	end
end
-- The loading screen. It is up before any of the heavy work, so a freeze never looks like a crash.
-- It takes itself down when a step fails or hangs.
do
	local ink, line, sky = Color3.fromRGB(8, 20, 34), Color3.fromRGB(30, 58, 84), Color3.fromRGB(96, 196, 255)
	local white, soft = Color3.fromRGB(244, 250, 255), Color3.fromRGB(150, 176, 202)
	local L = { alive = true, born = os.clock(), rows = {}, conns = {} }
	if G.FischLoader and G.FischLoader.drop then pcall(G.FischLoader.drop) end
	G.FischLoader = L
	wake()
	local function make(class, props, parent)
		local o = Instance.new(class)
		if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
		for k, v in props do o[k] = v end
		o.Parent = parent
		return o
	end
	local function text(props, parent)
		props.BackgroundTransparency, props.TextXAlignment = 1, props.TextXAlignment or Enum.TextXAlignment.Left
		return make("TextLabel", props, parent)
	end
	local function round(o) make("UICorner", { CornerRadius = UDim.new(1, 0) }, o) end
	local bold, plain = Font.fromEnum(Enum.Font.BuilderSansExtraBold), Font.fromEnum(Enum.Font.BuilderSansMedium)
	function L.drop()
		L.alive = false
		for _, c in L.conns do c:Disconnect() end
		if L.gui then L.gui:Destroy() end
		if G.FischLoader == L then G.FischLoader = nil end
	end
	local ok = pcall(function()
		L.gui = make("ScreenGui", { Name = "FischLoading", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
		L.page = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = white, Active = true, ClipsDescendants = true }, L.gui)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(14, 40, 66), ink) }, L.page)
		-- Slow waves along the bottom.
		local waves, COLS = {}, 96
		for i, tint in { Color3.fromRGB(12, 38, 60), Color3.fromRGB(16, 52, 80), Color3.fromRGB(22, 70, 104) } do
			waves[i] = {}
			for k = 1, COLS do
				waves[i][k] = make("Frame", { Size = UDim2.new(1 / COLS, 1, 0.5, 0), Position = UDim2.fromScale((k - 1) / COLS, 0.7 + i * 0.06), BackgroundColor3 = tint, ZIndex = 1 }, L.page)
			end
		end
		local box = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(440, 270), BackgroundTransparency = 1, ZIndex = 2 }, L.page)
		text({ Size = UDim2.new(1, 0, 0, 50), FontFace = bold, TextSize = 46, TextColor3 = white, Text = "Fisch Auto" }, box)
		L.note = text({ Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 24), FontFace = plain, TextSize = 19, TextColor3 = soft, Text = "Getting ready" }, box)
		local track = make("Frame", { Position = UDim2.fromOffset(0, 98), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = line }, box)
		round(track)
		L.bar = make("Frame", { Size = UDim2.new(0.04, 0, 1, 0), BackgroundColor3 = sky }, track)
		round(L.bar)
		for i, name in { "Menu", "Graphics", "Bestiary" } do
			local y = 130 + (i - 1) * 32
			local dot = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(8, y + 12), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = line }, box)
			round(dot)
			L.rows[i] = {
				dot = dot, name = text({ Position = UDim2.fromOffset(28, y), Size = UDim2.new(1, -28, 0, 24), FontFace = plain, TextSize = 19, TextColor3 = soft, Text = name }, box),
				state = text({ Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 24), FontFace = plain, TextSize = 17, TextColor3 = soft, Text = "", TextXAlignment = Enum.TextXAlignment.Right }, box),
			}
		end
		L.foot = text({ Position = UDim2.fromOffset(0, 240), Size = UDim2.new(1, 0, 0, 24), FontFace = plain, TextSize = 16, TextColor3 = soft, Text = "The game stands still for a few seconds. That is normal." }, box)
		table.insert(L.conns, RunService.RenderStepped:Connect(function()
			local t = os.clock()
			pcall(function()
				for i, row in waves do
					for k, w in row do w.Position = UDim2.fromScale((k - 1) / COLS, 0.7 + i * 0.06 + math.sin(t * (0.5 + i * 0.15) + k * (0.05 + i * 0.012) + i * 2) * 0.016 + math.sin(t * 0.9 + k * 0.13 + i) * 0.005) end
				end
				local r = L.rows[L.at or 1]
				if r then r.dot.Size = UDim2.fromOffset(13 + math.sin(t * 6) * 2, 13 + math.sin(t * 6) * 2) end
			end)
		end))
		L.gui.Parent = gethui and gethui() or game:GetService("CoreGui")
	end)
	if not ok then L.drop() end

	-- Step i begins. The steps before it are done.
	function L.step(i, note)
		if not L.alive then return end
		wake()
		L.at = i
		pcall(function()
			L.note.Text = note
			for k, r in L.rows do
				r.dot.Size = UDim2.fromOffset(12, 12)
				r.dot.BackgroundColor3 = k <= i and sky or line
				r.name.TextColor3 = k <= i and white or soft
				r.state.Text = k < i and "Ready" or k == i and "Loading" or ""
			end
			TweenService:Create(L.bar, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(math.min((i - 0.4) / #L.rows, 1), 1) }):Play()
		end)
	end
	-- Lets the screen draw the last change before the next heavy piece starts.
	function L.draw(n)
		for _ = 1, n or 3 do RunService.RenderStepped:Wait() end
		wake()
	end
	-- Everything is in. The screen slides away.
	function L.finish(note)
		if not L.alive or L.ending then return end
		L.ending = true
		L.step(#L.rows + 1, note or "Ready")
		task.wait(math.max(0.45, 1.2 - (os.clock() - L.born)))
		wake()
		pcall(function() TweenService:Create(L.page, TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Position = UDim2.fromScale(0, -1.02) }):Play() end)
		task.wait(0.6)
		wake()
		L.drop()
	end
	-- A step that broke must never leave you behind this screen.
	task.delay(8, function() if L.alive and not L.menu then L.finish("The menu did not load, see the console") end end)
	task.delay(45, function() if L.alive then L.drop() end end)
	if L.alive then
		L.step(1, "Building the menu")
		L.draw(4)
	end
end

if G.FischAuto and G.FischAuto.unload then
	-- Turning the visuals off and on again freezes the game for seconds, so they stay on while a new copy takes over.
	G.FischSwap = true
	pcall(G.FischAuto.unload)
	G.FischSwap = nil
end

local Reel = require(RS.client.legacyControllers.ReelController)
local Harpoon = require(RS.client.legacyControllers.HarpoonMinigameController)

local cfg = {
	cast = false,    -- cast again whenever the rod is ready
	castDelay = 0.5, -- seconds between a finished cast and the next one
	instant = false, -- throw without charging and put the bobber straight into the water
	knife = false,   -- report the Black Fairy's start knife as a drop
	early = false,   -- reel normal fish while the game still waits to start the reel
	shake = true,
	reel = true,
	pull = true,     -- harpoon minigame
	pullRate = 5,    -- harpoon clicks per second
	tourHurt = {},   -- areas that hurt you during Auto complete, skipped for a day
	bestRod = true,  -- the Bestiary tab equips your best rod for the water
	bossMoves = true, -- leave attacks, take prizes and drop the Black Fairy's sword while reeling
	natural = true,  -- vary casts, catches and timing like a person
	perfectCatch = 70, -- percent of catches that stay perfect while natural is on
	perfectCast = 40,  -- percent of casts that hit the perfect window while natural is on
	speed = 3,       -- reel time multiplier, 1 = normal. 3 passed on live casts
	shakeRate = 4,   -- clicks per second, 4 = as fast as the game accepts
	zones = true,    -- show fish zones without a radar
	zoneRange = 500, -- studs, the game uses 250 for labels and 200 for highlights
	fish = "",       -- fish picked in the finder
	fishMark = true, -- highlight that fish
	best = true,     -- green highlight and arrow on the most valuable fish near you
	bestXp = true,   -- blue highlight and arrow on the fish near you that gives the most XP
	xpSeen = { ["Grandpa Horseshoe Crab"] = 43800 }, -- average XP per harpooned fish, filled by your catches
	huntFor = "XP",  -- what auto harpoon goes for, "XP" or "Mints" (Fischmas fish by Peppermint value)
	huntRange = 300, -- studs around your start that auto harpoon works in
	huntWalls = false, -- auto harpoon also takes fish behind walls
	worth = true,    -- inventory worth beside your money
	mintWorth = true, -- what your event fish are worth in Peppermints
	cageAuto = false, -- claim crab cages as they fill
	totemBuy = 5, -- Aurora Totems bought in one run
	cageCount = 200, -- crab cages placed at once, 200 = all
	sellButton = true, -- Sell all button beside the inventory worth
	hookName = true, -- names the fish on your line above the reel bar
	swim = true,     -- fast swim
	swimSpeed = 3,   -- times the normal swim speed
	glide = true,    -- fast glide
	glideSpeed = 3,  -- times the normal glide speed
	air = true,      -- never run out of air underwater
	noFreeze = true, -- freezing water does not hurt you
	poison = true,   -- keeps you out of toxic water and warns you of poison
	jump = true,     -- jump again in the air
	clickTp = true,  -- Ctrl + click teleport
	skinOn = false,  -- show your rod with another look
	skin = "",       -- "skin/Name" or "rod/Name"
	savedLooks = {}, -- looks you saved, newest first
	skinReel = true, -- use that look's reel bar
	maze = true,     -- draw the way through the Depths maze
	antiAfk = true,  -- no idle kick, no AFK tag
	eventGuide = true, -- lead you to the next Fischmas objective
	eventPing = true,  -- sound when that objective changes
	rushAlarm = false, -- mute the game and chime when an Ornament Rush starts
	eventBuys = {},    -- event items you bought, so the guide moves on
	questGuide = false, -- lead you through the picked quest guide, pauses the Fischmas one
	appraiseFor = {},  -- mutations auto appraise stops at
	appraiseMax = 25000, -- C$ one auto appraise run spends at most
	zoom = true,     -- scroll out past the game's camera limit
	visuals = false, -- the realistic visuals, downloaded from GitHub
	book = true,     -- the new Bestiary screen, downloaded from GitHub
	dock = true,     -- the slim hotbar
	mapPlayers = true, mapShops = true, mapFolk = true, mapFish = true, mapDocks = true, -- what the Map page shows
	theme = "Childish", -- look of the menu, the names are in fisch_ui.lua
	log = true,
	key = "Home",
	castKey = "ScrollLock", -- turns Auto cast on and off, the helper sends the front mouse button as this key
	size = "Normal",
}
local LIMITS = { perfectCatch = { 0, 100 }, perfectCast = { 0, 100 }, castDelay = { 0, 5 }, speed = { 1, 3 }, shakeRate = { 1, 4 }, pullRate = { 2, 10 }, zoneRange = { 100, 1500 }, huntRange = { 50, 1000 }, swimSpeed = { 1.5, 5 }, glideSpeed = { 1.5, 5 }, appraiseMax = { 1000, 500000 } }

local HttpService = game:GetService("HttpService")
local CONFIG = "fisch_auto_config.json"
do
	local ok, saved = pcall(function() return HttpService:JSONDecode(readfile(CONFIG)) end)
	if ok and type(saved) == "table" then
		for k, v in saved do
			if type(cfg[k]) == type(v) then
				local lim = LIMITS[k]
				cfg[k] = lim and math.clamp(v, lim[1], lim[2]) or v
			end
		end
	end
	if cfg.huntFor ~= "Mints" then cfg.huntFor = "XP" end
	-- Shift keys send repeat events under Orchard, so older saved configs move to Home.
	if cfg.key:find("Shift") or not pcall(function() return Enum.KeyCode[cfg.key] end) then cfg.key = "Home" end
end

local saveQueued = false
local function save()
	if saveQueued then return end
	saveQueued = true
	task.delay(0.4, function()
		saveQueued = false
		pcall(writefile, CONFIG, HttpService:JSONEncode(cfg))
	end)
end

local UI = (function()
--[[
  Menu library for Fisch Auto
  Engine : Roblox, Luau. Loaded by fisch_auto.lua through readfile.

  local ui  = UI.new({ title = "Fisch Auto", key = "Home", size = "Normal", theme = "Childish", groups = {
     { "Catch", { "Fishing", "fish", "One line about the page" } } } })
     The groups set the page bar: caption, then { page name, icon, description, short name } for each page.
  local tab = ui:Tab("Fishing")
  local sub = tab:Sub("Side quests")  a page inside a page, both show as buttons under the header
  tab:Hero()                   water scene, Set(title, line)
  tab:Stats({ "Caught" })      a strip of numbers, Set({ "12" })
  local sec = tab:Section("Automation")
  sec:Toggle({ name, desc, value, callback })
  sec:Slider({ name, desc, min, max, step, value, format, callback })
  sec:Choice({ name, desc, options, value, callback })
  sec:Button({ name, desc, text, callback })
  sec:Tiles({ { name, icon, control } })  big switches for controls that exist, or { name, icon, callback } for actions
  sec:Action({ text, callback })  small button beside the section title, Set(shown)
  sec:Keybind({ name, desc, value, callback, mouse, none })   mouse = middle mouse counts, none = Backspace clears it
  sec:Info({ name, value })
  sec:List({ max, empty })
  sec:Input({ placeholder, value, callback })  callback(text) runs on every change
  sec:Card({ callback })  Set({ image, title, color, line1, line2, right })
  sec:Picks({ max, empty, callback })  clickable rows, Set({ { value, left, right, color, on } })
  sec:Map({ regions, sheet, sheets, picture, callback, spot })  a sea map you zoom and drag, see its comment
     callback(region) runs on a click from far, spot(region, x, z) on a click from close.
     Mark(x, z) pins one spot, Mark() removes it.
  sec:Themes({ value, callback })  a picture of every theme, a click changes the whole menu
  tab:Clear(sec) removes every section but one.
  ui:SetTheme(name)  UI.Themes lists the names
  ui:AddSearch() puts a search box in the header, call it after the last tab.
  Every control returns an object with :Set(value). List has :Push(left, right).
  Map has :You(x, z), :Dock(x, z), :Note(text), :Zoom(region) and .hover, the region under the mouse.
]]

local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

---------------------------------------------------------------- themes

local function hex(s) return Color3.fromHex(s) end
-- Shared defaults. A theme only names what it changes.
--   layout  left, right, slim (icons at the side), top or dock (icons above or below the page)
--   nav     fill or line, how the open page is marked
--   round   scales every corner, 0 makes them square
--   edge    card border width, glass and cardGlass how see-through the window and the cards are
--   font    { body family, title family, size of titles, width of the letters, body weight, body size }
--   motion  { rise, fall, rain or twinkle, count, color, size, all = the whole window instead of the page bar }
--   scene   { which one, its colors }
local BASE = {
	layout = "left", nav = "fill", round = 1, edge = 1, frameEdge = 1.5, glass = 0, cardGlass = 0, tint = 0.76, turn = 70,
	font = { "BuilderSans", "BuilderSans", 1, 1, "Medium", 1 },
}
local THEMES, ORDER = {}, {}
local function theme(name, note, t)
	for k, v in BASE do if t[k] == nil then t[k] = v end end
	t.name, t.note = name, note
	t.base, t.deep, t.rail, t.rail2, t.card, t.raised, t.line = hex(t.c[1]), hex(t.c[2]), hex(t.c[3]), hex(t.c[4]), hex(t.c[5]), hex(t.c[6]), hex(t.c[7])
	t.text, t.sub, t.ink, t.foam, t.sea, t.land, t.accent = hex(t.w[1]), hex(t.w[2]), hex(t.w[3]), hex(t.w[4]), hex(t.w[5]), hex(t.w[6]), hex(t.w[7])
	for i = 2, 5 do t.accents[i] = t.accents[i] or t.accents[1] end
	for i, a in t.accents do t.accents[i] = hex(a) end
	-- Text on the page bar, for a bar that is dark while the pages are light.
	t.barText, t.barSub = t.bar and hex(t.bar[1]) or t.text, t.bar and hex(t.bar[2]) or t.sub
	t.frame = { hex(t.frame[1]), hex(t.frame[2]) }
	THEMES[name] = t
	table.insert(ORDER, name)
end
-- c = window, window end, page bar, page bar end, card, button, line.
-- w = text, small text, text on color, knobs, map sea, map land, main color.

theme("Childish", "Cartoon sea and bubbles", {
	c = { "080F28", "092442", "101E4A", "0C4A70", "152754", "2A427E", "263E76" },
	w = { "F2F7FF", "A8BCE4", "080E22", "F6FAFF", "0C4A70", "ECD696", "FF7052" },
	accents = { "50D6EB", "FF8062", "48DCB0", "FFCC5C", "C4A0FF" }, frame = { "50D6EB", "FF7052" },
	motion = { "rise", 9, "F6FAFF", 11 },
	scene = { "sea", sky = { "1E3A8A", "FF8E6E" }, sun = "FFE2A0", waves = { "229EB2", "16749A", "0E4E7C" }, bob = { "FF7052", "F6FAFF" } },
})
theme("Abyss", "Deep dark water, one light", {
	layout = "slim", nav = "line", round = 1.5, tint = 0.88, font = { "Montserrat", "Montserrat", 0.93, 1.16, "Medium", 0.95 },
	c = { "01070B", "02161C", "031015", "02222A", "07191F", "0F3038", "123A42" },
	w = { "DDF7F2", "7FAAA8", "01110F", "E4FFF8", "04222B", "3D7A70", "3CF0C2" },
	accents = { "3CF0C2", "4FD8FF", "3CF0C2", "B8F26A", "8FA8FF" }, frame = { "3CF0C2", "0B3B44" },
	motion = { "twinkle", 26, "6FFFE0", 4, all = true },
	scene = { "deep", water = { "0A4C5C", "01090D" }, ray = "8FFFE8", fish = "02262E", lure = "D8FF9A" },
})
theme("Synthwave", "Neon sun over a grid", {
	layout = "top", nav = "line", round = 0.35, edge = 1.5, frameEdge = 2, tint = 0.7, font = { "Zekton", "Michroma", 0.78, 1, "Bold", 1.02 },
	c = { "12041F", "2A0840", "1C0730", "3A0A52", "1F0A36", "481A72", "7A2AA8" },
	w = { "FFF0FF", "CFA3EE", "16021F", "FFE9FF", "2B0A50", "FF6AD5", "FF3DB8" },
	accents = { "28F0FF", "FF3DB8", "28F0FF", "FFD23D", "B06CFF" }, frame = { "28F0FF", "FF3DB8" },
	motion = { "twinkle", 22, "FFD6FF", 3, all = true },
	scene = { "neon", sky = { "1A0538", "FF3D8E" }, sun = { "FFE45C", "FF2F92" }, floor = "14032A", grid = "28F0FF" },
})
theme("Terminal", "Green text and a sonar", {
	round = 0, nav = "line", tint = 0.94, turn = 90, font = { "BuilderMono", "BuilderMono", 0.97, 1.28, "Regular", 0.98 },
	c = { "020502", "030A04", "030803", "041006", "040D06", "0E2A14", "1C5A2C" },
	w = { "B9FFC4", "5FB574", "021003", "C8FFD2", "031A09", "2E9A4B", "3BFF6B" },
	accents = { "3BFF6B", "3BFF6B", "9BFF3B", "FFD83B", "3BFFC8" }, frame = { "3BFF6B", "0E3A1A" },
	motion = { "rain", 16, "3BFF6B", 26, all = true },
	scene = { "radar", back = { "041208", "020603" }, line = "3BFF6B" },
})
theme("Ink and Paper", "Bright pages, brush and seal", {
	layout = "right", light = true, nav = "line", round = 0.3, tint = 0.92, turn = 90, font = { "Merriweather", "Merriweather", 0.9, 1.18, "Regular", 0.92 },
	c = { "F6F0E2", "EDE3CD", "EFE6D2", "E4D8BC", "FCF8EE", "E3D7BD", "CDBE9E" },
	w = { "211C17", "6B5F50", "FFF9EE", "FFFDF7", "D3DDD6", "8C7B5C", "C2321F" },
	accents = { "C2321F", "C2321F", "2F6B57", "9A6410", "3E4C8A" }, frame = { "211C17", "8C7B5C" },
	motion = { "fall", 9, "D8A79C", 8 },
	scene = { "ink", paper = { "F9F3E4", "EADFC6" }, sun = "C2321F", line = "211C17" },
})
theme("Pixel", "Old console, thick borders", {
	layout = "dock", round = 0, edge = 3, frameEdge = 4, tint = 0.9, turn = 90, font = { "BuilderSans", "PressStart2P", 0.84, 1, "Bold", 1 },
	c = { "1D1B3A", "1D1B3A", "2B2856", "2B2856", "2E2C5E", "4B49A0", "0E0D22" },
	w = { "FFFFFF", "B7B6E8", "14132B", "FFFFFF", "2C6BD6", "57C84D", "FF4D6D" },
	accents = { "FFD23F", "FF4D6D", "57E05A", "FFD23F", "4DD2FF" }, frame = { "FFFFFF", "FFFFFF" },
	motion = { "twinkle", 14, "FFFFFF", 4, all = true },
	scene = { "pixel", sky = "5C94FC", cloud = "FFFFFF", sun = "FFD23F", waves = { "2C6BD6", "1E4AA8" }, bob = { "FF4D6D", "FFFFFF" } },
})
theme("Fischmas", "Snow, pines and red", {
	round = 1.3, tint = 0.8, font = { "Nunito", "FredokaOne", 0.96, 1.04, "Bold", 1.07 },
	c = { "4A0A16", "2A0610", "7A0F20", "4A0A16", "5E1220", "8A2233", "A23A48" },
	w = { "FFF6EC", "F2BFBF", "2A0610", "FFFFFF", "17405C", "F5F9FF", "FFD66B" },
	accents = { "FFD66B", "FFFFFF", "7BE08A", "FFD66B", "9FE3FF" }, frame = { "FFFFFF", "7BE08A" },
	motion = { "fall", 34, "FFFFFF", 6, all = true },
	scene = { "peaks", sky = { "12285A", "5B7FBE" }, moon = "FFF7DC", hills = { "8FB2DC", "DCE9F8", "FFFFFF" }, pine = "17573C", snow = true },
})
theme("Frost Glass", "See the game behind it", {
	layout = "dock", round = 1.7, glass = 0.22, cardGlass = 0.3, edge = 1, tint = 0.9, font = { "Montserrat", "Montserrat", 0.93, 1.16, "Medium", 0.95 },
	c = { "0E1D2C", "17344A", "27475F", "1C3A52", "24435B", "44708F", "7FA9C4" },
	w = { "FFFFFF", "D3E6F3", "0B1C2A", "FFFFFF", "1F5A7C", "DDEFFA", "9FE8FF" },
	accents = { "9FE8FF", "9FE8FF", "A8FFD9", "FFE7A3", "D9C7FF" }, frame = { "FFFFFF", "9FE8FF" },
	motion = { "fall", 16, "FFFFFF", 5, all = true },
	scene = { "peaks", sky = { "0B2036", "2B7C93" }, moon = "F2FBFF", hills = { "4E86A6", "8FC1D9", "E4F5FC" }, aurora = { "6BFFC8", "7FB8FF", "D89BFF" } },
})
theme("Volcano", "Black rock and lava", {
	layout = "right", round = 0.6, tint = 0.72, font = { "TitilliumWeb", "Oswald", 1.06, 0.96, "SemiBold", 1.2 },
	c = { "0F0A09", "2A0D07", "1A100D", "3B1208", "1E1411", "4A2A20", "553024" },
	w = { "FFF1E6", "D3A793", "1A0803", "FFF3E8", "3A0F06", "6A5048", "FF6A1F" },
	accents = { "FF6A1F", "FF6A1F", "FFB01F", "FFD45C", "FF5A5A" }, frame = { "FFB01F", "FF3A0F" },
	motion = { "rise", 24, "FF8A2F", 4, all = true, solid = true },
	scene = { "lava", back = { "1A0705", "5A1406" }, blob = { "FF7A1F", "FFB52E" }, rock = "120A08" },
})
theme("Blackout", "Black, white, nothing else", {
	layout = "slim", nav = "fill", round = 0.5, edge = 0, frameEdge = 1, tint = 1, turn = 90, font = { "JosefinSans", "JosefinSans", 1.02, 1.02, "Medium", 1 },
	c = { "000000", "000000", "000000", "000000", "121212", "2A2A2A", "262626" },
	w = { "FFFFFF", "9A9A9A", "000000", "FFFFFF", "0C0C0C", "D8D8D8", "FFFFFF" },
	accents = { "FFFFFF" }, frame = { "3A3A3A", "3A3A3A" },
	scene = { "line", back = "0A0A0A", line = "FFFFFF" },
})
theme("Treasure Chart", "Old map, compass and X", {
	light = true, round = 0.5, edge = 1.5, frameEdge = 3, tint = 0.86, font = { "Balthazar", "Fondamento", 1.08, 0.98, "Regular", 1.08 },
	c = { "D9B77C", "C49A5C", "5B3A1E", "3E2612", "EBD3A2", "CFA766", "A67C42" },
	w = { "3A2410", "6E4C27", "FFF3D6", "FFF6E0", "9DB8A4", "8A5F2C", "A3281A" },
	bar = { "F8E6BE", "D9BC88" }, accents = { "A3281A", "A3281A", "1F6A5E", "8A4B0C", "5A3A8A" }, frame = { "3E2612", "8A5F2C" },
	scene = { "chart", paper = { "E8CC96", "CBA365" }, line = "5B3A1E", mark = "A3281A" },
})
theme("Sakura", "Pink sky and petals", {
	layout = "top", light = true, round = 1.6, edge = 1, tint = 0.72, font = { "Nunito", "Nunito", 1.04, 1.03, "Bold", 1.07 },
	c = { "FFF1F5", "FFE0EA", "FFD9E6", "FFC9DB", "FFFFFF", "FFD3E1", "FFC4D7" },
	w = { "4A2238", "96637D", "FFFFFF", "FFFFFF", "BFE6F2", "FFB3CB", "E8437F" },
	accents = { "E8437F", "E8437F", "1E9A8A", "D9770F", "8A5BD6" }, frame = { "FFFFFF", "FF9DBF" },
	motion = { "fall", 22, "FF9DBF", 10, all = true, petal = true },
	scene = { "sea", sky = { "FF8FB4", "FFD9B8" }, sun = "FFF3E0", waves = { "FFC2D6", "FF9DBF", "F5749F" }, bob = { "E8437F", "FFFFFF" }, dark = true },
})

local T = THEMES.Childish

-- A role is a value that comes from the theme. make, tween and set remember it, so a new theme repaints every piece.
local ROLES = {}
local function role(fn) return { role = fn } end
local COLOR = setmetatable({}, { __index = function(self, k)
	local r = role(function() return T[k] end)
	rawset(self, k, r)
	return r
end })
local function mix(a, b, t) return role(function() return a.role():Lerp(b.role(), t) end) end
local function value(v)
	if type(v) == "table" and v.role then return v.role() end
	return v
end
local function set(o, k, v)
	local mine = ROLES[o]
	if type(v) == "table" and v.role then
		if not mine then
			mine = {}
			ROLES[o] = mine
		end
		mine[k] = v
	elseif mine then
		mine[k] = nil
	end
	v = value(v)
	if o[k] ~= v then o[k] = v end
end
local function forget(o)
	ROLES[o] = nil
	for _, d in o:GetDescendants() do ROLES[d] = nil end
end

local SIZES = { Small = 0.82, Normal = 1, Large = 1.2 }
local PAD, GAP, PANEL, TALL = 24, 16, 778, 690
local INNER = PANEL - PAD * 2
local HALF = (INNER - GAP) / 2
-- Window size and where the page bar and the page sit.
local LAYOUTS = {
	left = { w = 1000, h = TALL, rail = { 10, 10, 202, TALL - 20 }, page = { 212, 0 } },
	right = { w = 1000, h = TALL, rail = { 788, 10, 202, TALL - 20 }, page = { 0, 0 } },
	slim = { w = 850, h = TALL, rail = { 10, 10, 58, TALL - 20 }, page = { 70, 0 }, small = true },
	top = { w = 790, h = TALL + 58, rail = { 10, 10, 770, 54 }, page = { 4, 58 }, small = true, flat = true },
	dock = { w = 790, h = TALL + 58, rail = { 10, TALL - 6, 770, 54 }, page = { 4, 0 }, small = true, flat = true },
}

local function face(family, weight) return Font.new("rbxasset://fonts/families/" .. family .. ".json", Enum.FontWeight[weight]) end
local FONT = {
	regular = role(function() return face(T.font[1], "Regular") end),
	medium = role(function() return face(T.font[1], T.font[5]) end),
	bold = role(function() return face(T.font[2], "Bold") end),
	-- Roblox's own icon font. The text of a label is the name of its icon.
	icon = Font.new("rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json", Enum.FontWeight.Bold),
}
local function sized(n, title) return role(function() return n * T.font[title and 3 or 6] end) end

-- Graft drops a thread's menu access after a yield while it still reports level 8, and it ignores a request for the level
-- it reports. Going down first makes the request count.
local function wake()
	if setthreadidentity then
		setthreadidentity(2)
		setthreadidentity(8)
	end
end

local function make(class, props, children)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
	if o:IsA("GuiButton") then o.AutoButtonColor = false end
	local parent = props.Parent
	-- Letters follow the size of the theme's font, icons do not.
	if type(props.TextSize) == "number" and props.FontFace ~= FONT.icon then props.TextSize = sized(props.TextSize, props.FontFace == FONT.bold) end
	for k, v in props do
		if k ~= "Parent" then set(o, k, v) end
	end
	-- The executor can lose its rights for a moment, so they are renewed for each piece.
	wake()
	for _, c in children or {} do c.Parent = o end
	o.Parent = parent
	return o
end

local function corner(r) return make("UICorner", { CornerRadius = role(function() return UDim.new(0, math.min(r * T.round, r > 20 and 24 or 20)) end) }) end
local function disc() return make("UICorner", { CornerRadius = UDim.new(1, 0) }) end
local function edge(color, alpha)
	return make("UIStroke", { Color = color or COLOR.line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Thickness = role(function() return math.max(T.edge, 0.1) end), Transparency = role(function() return T.edge == 0 and 1 or alpha or 0 end) })
end
local function fade(a, b, turn)
	return make("UIGradient", { Color = role(function() return ColorSequence.new(value(a), value(b)) end), Rotation = turn or 90 })
end

local function text(props)
	props.BackgroundTransparency = 1
	props.FontFace = props.FontFace or FONT.regular
	props.TextColor3 = props.TextColor3 or COLOR.text
	props.TextSize = props.TextSize or 16
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextTruncate = Enum.TextTruncate.AtEnd
	return make("TextLabel", props)
end

local function icon(name, size, color, position, parent)
	return make("TextLabel", {
		Name = "Icon", Text = name, FontFace = FONT.icon, TextSize = size, TextColor3 = color, BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(size + 4, size + 4), Parent = parent,
	})
end

local function tween(o, t, goal, style)
	local real = {}
	for k, v in goal do
		if type(v) == "table" then
			ROLES[o] = ROLES[o] or {}
			ROLES[o][k] = v
		elseif ROLES[o] then
			ROLES[o][k] = nil
		end
		real[k] = value(v)
	end
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), real)
	tw:Play()
	return tw
end

-- Roblox never reports side buttons, so a small Windows helper sends the front one as F14, which the game calls ScrollLock.
local KEYNAMES = { ScrollLock = "Front mouse", MouseButton3 = "Middle mouse" }
local function pretty(key) return KEYNAMES[key] or (key:gsub("(%l)(%u)", "%1 %2")) end

-- About how wide a text is, because the real width is only known a frame later.
local function long(s, size) return (utf8.len(s) or #s) * size * 0.39 * T.font[4] * T.font[6] end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local UI, Tab, Section = {}, {}, {}
UI.__index, Tab.__index, Section.__index = UI, Tab, Section
UI.Themes = ORDER
-- The colors and settings of the theme in use, for pieces that live outside the window. It is another table after each switch.
function UI.look() return T end
-- The body font of the theme, "Medium" or "Bold".
function UI.face(weight) return face(T.font[1], weight == "Bold" and "Bold" or T.font[5]) end
-- Dresses a frame outside the window like the page bar: its colors, border and corners.
function UI.dress(o, r)
	local function part(home, class)
		local c = home:FindFirstChildOfClass(class) or Instance.new(class)
		c.Parent = home
		return c
	end
	o.BackgroundColor3, o.BackgroundTransparency = Color3.new(1, 1, 1), math.max(T.glass, 0.05)
	part(o, "UICorner").CornerRadius = UDim.new(0, math.min(r * T.round, o.Size.Y.Offset / 2))
	part(o, "UIGradient").Color = ColorSequence.new(T.rail, T.rail2)
	local border = part(o, "UIStroke")
	border.Color, border.Thickness, border.Transparency = Color3.new(1, 1, 1), math.min(T.frameEdge, 3), 0
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local g = part(border, "UIGradient")
	g.Rotation, g.Color, g.Transparency = 35, ColorSequence.new(T.frame[1], T.frame[2]), NumberSequence.new(T.frameEdge > 2 and 0 or 0.35)
end

---------------------------------------------------------------- scenes and motion

-- Each scene fills the box on the Home page and returns what moves it. t is the time, busy is true while the script works.
local SCENES = {}

local function part(stage, x, y, w, h, color, z, kids, more)
	local p = { BackgroundColor3 = type(color) == "string" and hex(color) or color, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = z or 1, Parent = stage }
	for k, v in more or {} do p[k] = v end
	return make("Frame", p, kids)
end
local function backdrop(stage, a, b, turn)
	stage.BackgroundColor3 = Color3.new(1, 1, 1)
	fade(hex(a), hex(b), turn).Parent = stage
end
local MID = Vector2.new(0.5, 0.5)
local function floatIn(stage, size, colors, square, z)
	local bob = part(stage, 0, 0, size, size, "FFFFFF", z, nil, { AnchorPoint = MID, BackgroundTransparency = 1 })
	part(bob, size / 2 - 2, -13, 4, 16, colors[2], z)
	part(bob, 0, 0, size, size, "FFFFFF", z, { not square and disc() or nil, make("UIGradient", { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, hex(colors[1])), ColorSequenceKeypoint.new(0.5, hex(colors[1])),
		ColorSequenceKeypoint.new(0.51, hex(colors[2])), ColorSequenceKeypoint.new(1, hex(colors[2])) }) }) })
	return bob
end

function SCENES.sea(stage, s)
	backdrop(stage, s.sky[1], s.sky[2], 62)
	part(stage, INNER - 133, 29, 74, 74, s.sun, 1, { disc() })
	local layers = {}
	for n, shade in s.waves do
		local layer = part(stage, 0, 0, INNER + 160, 80, shade, n * 2, nil, { BackgroundTransparency = 1 })
		for i = 0, 15 do
			local ring = make("UIStroke", { Color = hex(shade):Lerp(Color3.new(1, 1, 1), 0.3), Transparency = 0.35 })
			part(layer, i * 62 - 80, 0, 84, 84, shade, n * 2, { disc(), ring })
		end
		layers[n] = { frame = layer, y = 72 + n * 23, speed = 9 + n * 6 }
	end
	local bob = floatIn(stage, 40, s.bob, false, 3)
	return function(t, busy)
		for i, l in layers do l.frame.Position = UDim2.fromOffset((t * l.speed * (i == 2 and -1 or 1)) % 62 - 40, l.y + math.sin(t * 1.1 + i * 1.7) * 4) end
		bob.Position = UDim2.fromOffset(INNER - 212, 88 + (busy and math.sin(t * 7) * 8 or math.sin(t * 1.4) * 3))
		bob.Rotation = math.sin(t * (busy and 5 or 1.2)) * (busy and 14 or 6)
	end
end

function SCENES.deep(stage, s)
	backdrop(stage, s.water[1], s.water[2])
	local rays, fishes = {}, {}
	for i = 1, 4 do
		rays[i] = part(stage, 0, 0, 40 + i * 14, 300, s.ray, 1, { make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.86, 1) }) }, { AnchorPoint = Vector2.new(0.5, 0.2), Rotation = 14 + i * 3 })
	end
	for i, size in { 96, 52, 34 } do fishes[i] = icon("fish", size, hex(s.fish), UDim2.new(), stage) fishes[i].ZIndex = 2 end
	local lure = part(stage, 0, 0, 10, 10, s.lure, 4, { disc() }, { AnchorPoint = MID })
	local halo = {}
	for i = 1, 4 do halo[i] = part(stage, 0, 0, 10 + i * 22, 10 + i * 22, s.lure, 3, { disc() }, { AnchorPoint = MID, BackgroundTransparency = 0.8 + i * 0.04 }) end
	return function(t, busy)
		for i, r in rays do r.Position = UDim2.fromOffset(i * 170 - 60 + math.sin(t * 0.3 + i) * 26, 0) end
		local x, y = INNER - 150 + math.sin(t * 0.5) * 40, 92 + math.sin(t * 0.9) * 10
		fishes[1].Position = UDim2.fromOffset(x, y)
		fishes[2].Position = UDim2.fromOffset((t * 22) % (INNER + 120) - 60, 118 + math.sin(t) * 6)
		fishes[3].Position = UDim2.fromOffset(INNER + 40 - (t * 34) % (INNER + 120), 40 + math.sin(t * 1.4) * 5)
		local at = UDim2.fromOffset(x - 62, y - 34 + math.sin(t * (busy and 9 or 2)) * 4)
		lure.Position = at
		for i, h in halo do
			h.Position = at
			h.BackgroundTransparency = 0.8 + i * 0.045 - math.sin(t * (busy and 9 or 2)) * 0.03
		end
	end
end

function SCENES.neon(stage, s)
	backdrop(stage, s.sky[1], s.sky[2])
	local HOR, MX = 104, INNER - 170
	local sun = part(stage, MX - 62, 26, 124, 124, "FFFFFF", 1, { disc(), fade(hex(s.sun[1]), hex(s.sun[2])) })
	for i = 0, 5 do part(stage, MX - 66, 62 + i * 9, 132, 1 + i, "B8247C", 2) end
	part(stage, 0, HOR, INNER, 60, s.floor, 3)
	part(stage, 0, HOR, INNER, 2, s.grid, 5)
	for i = -12, 12 do
		local a, b = Vector2.new(MX + i * 16, HOR), Vector2.new(MX + i * 74, 158)
		local d = b - a
		part(stage, (a.X + b.X) / 2, (a.Y + b.Y) / 2, d.Magnitude, 1.5, s.grid, 4, nil, { AnchorPoint = MID, Rotation = math.deg(math.atan2(d.Y, d.X)), BackgroundTransparency = 0.45 })
	end
	local rows = {}
	for i = 1, 6 do rows[i] = part(stage, 0, 0, INNER, 1.5, s.grid, 4, nil, { BackgroundTransparency = 0.35 }) end
	return function(t, busy)
		for i, r in rows do
			local k = ((i - 1) / 6 + t * (busy and 0.5 or 0.12)) % 1
			r.Position = UDim2.fromOffset(0, HOR + k * k * 54)
		end
		sun.Position = UDim2.fromOffset(MX - 62, 26 + math.sin(t * 0.7) * 2)
	end
end

function SCENES.radar(stage, s)
	backdrop(stage, s.back[1], s.back[2])
	local MX, MY, R = INNER - 130, 78, 68
	for x = 0, INNER, 24 do part(stage, x, 0, 1, 156, s.line, 1, nil, { BackgroundTransparency = 0.93 }) end
	for y = 12, 156, 24 do part(stage, 0, y, INNER, 1, s.line, 1, nil, { BackgroundTransparency = 0.93 }) end
	for i = 1, 3 do part(stage, MX, MY, R * 2 * i / 3, R * 2 * i / 3, s.line, 2, { disc(), make("UIStroke", { Color = hex(s.line), Transparency = 0.5 }) }, { AnchorPoint = MID, BackgroundTransparency = 0.97 }) end
	local arms = {}
	for i = 1, 14 do
		-- Half of each arm is empty, so it turns around the middle.
		arms[i] = part(stage, MX, MY, R * 2, i == 1 and 2 or 3, s.line, 3, { make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.499, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0) }) }) },
			{ AnchorPoint = MID, BackgroundTransparency = i == 1 and 0 or 0.55 + i * 0.03 })
	end
	local blips = {}
	for i, b in { { 40, 0.6 }, { 130, 0.8 }, { 215, 0.45 }, { 300, 0.75 }, { 340, 0.35 } } do
		local a = math.rad(b[1])
		blips[i] = { angle = b[1], dot = part(stage, MX + math.cos(a) * R * b[2], MY + math.sin(a) * R * b[2], 7, 7, s.line, 4, { disc() }, { AnchorPoint = MID }) }
	end
	return function(t, busy)
		local at = t * (busy and 200 or 70) % 360
		for i, a in arms do a.Rotation = at - (i - 1) * 2 end
		for _, b in blips do b.dot.BackgroundTransparency = math.min((at - b.angle) % 360 / 300, 1) end
	end
end

function SCENES.ink(stage, s)
	backdrop(stage, s.paper[1], s.paper[2])
	part(stage, INNER - 186, 18, 112, 112, s.sun, 1, { disc() })
	local layers = {}
	for n = 1, 3 do
		local layer = part(stage, 0, 0, INNER + 160, 80, s.paper[1], n * 2, nil, { BackgroundTransparency = 1 })
		for i = 0, 15 do
			local scale = part(layer, i * 62 - 80, 0, 72, 72, s.paper[n == 3 and 2 or 1], n * 2, { disc(), make("UIStroke", { Color = hex(s.line), Thickness = 1.5 }) })
			for k = 1, 2 do part(scale, 36, 36, 72 - k * 20, 72 - k * 20, s.paper[1], n * 2, { disc(), make("UIStroke", { Color = hex(s.line), Transparency = 0.35 }) }, { AnchorPoint = MID, BackgroundTransparency = 1 }) end
		end
		layers[n] = { frame = layer, y = 80 + n * 20, x = n % 2 * 31 }
	end
	local koi = icon("fish", 58, hex(s.line), UDim2.new(), stage)
	koi.ZIndex = 3
	return function(t, busy)
		for i, l in layers do l.frame.Position = UDim2.fromOffset(l.x - 40 + math.sin(t * 0.5 + i) * 8, l.y + math.sin(t * 0.8 + i * 2) * 3) end
		koi.Position = UDim2.fromOffset(INNER - 130 + math.sin(t * 0.6) * 12, 78 - (busy and math.abs(math.sin(t * 4)) * 26 or math.sin(t) * 4))
		koi.Rotation = busy and math.sin(t * 4) * 22 or 0
	end
end

function SCENES.pixel(stage, s)
	stage.BackgroundColor3 = hex(s.sky)
	part(stage, INNER - 116, 22, 56, 56, s.sun, 1)
	local clouds, waves, last = {}, {}, nil
	for i = 1, 3 do
		local c = part(stage, 0, 0, 64, 16, s.cloud, 2)
		part(c, 16, -8, 32, 8, s.cloud, 2)
		clouds[i] = c
	end
	for n = 1, 2 do
		for i = 0, math.ceil(INNER / 16) do table.insert(waves, { n = n, i = i, bar = part(stage, i * 16, 110, 16, 80, s.waves[n], n * 2 + 1) }) end
	end
	local bob = floatIn(stage, 40, s.bob, true, 4)
	return function(t, busy)
		-- Everything moves in steps of 8 pixels, eight times a second.
		local step = math.floor(t * 8)
		if step == last then return end
		last = step
		t = step / 8
		local function snap(v) return math.round(v / 8) * 8 end
		for i, c in clouds do c.Position = UDim2.fromOffset(snap(330 + (t * (10 + i * 5) + i * 150) % (INNER - 330)), i * 24 - 2) end
		for _, w in waves do w.bar.Position = UDim2.fromOffset(w.i * 16, snap(96 + w.n * 20 + math.sin(t * (w.n == 1 and 1.6 or -2) + w.i * 0.55) * 8)) end
		bob.Position = UDim2.fromOffset(INNER - 220, snap(96 + math.sin(t * (busy and 8 or 1.6)) * (busy and 16 or 8)))
	end
end

function SCENES.peaks(stage, s)
	backdrop(stage, s.sky[1], s.sky[2])
	part(stage, INNER - 120, 18, 50, 50, s.moon, 1, { disc() })
	local bands = {}
	for i, c in s.aurora or {} do
		bands[i] = part(stage, 0, 0, INNER + 200, 70, c, 1, { make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) }) }) }, { AnchorPoint = MID })
	end
	for n, c in s.hills do
		for i = 0, 7 do
			local size = 150 - n * 18 + (i * 37 + n * 23) % 46
			part(stage, i * 112 + n * 41 - 60, 122 + n * 26 + (i < 4 and (4 - i) * 9 + 14 or 0), size, size, c, n + 1, nil, { AnchorPoint = MID, Rotation = 45 })
		end
	end
	if s.pine then
		for i = 0, 8 do
			local x, y, size = 330 + i * 48 + i * i % 3 * 9, 128 + i * 7 % 13, 20 + i * 5 % 12
			for k = 0, 2 do part(stage, x, y - k * size * 0.45, size * (1 - k * 0.22), size * (1 - k * 0.22), s.pine, 6, k == 2 and { fade(Color3.new(1, 1, 1), hex("6FB08A"), 45) } or nil, { AnchorPoint = MID, Rotation = 45 }) end
		end
	end
	part(stage, 0, 142, INNER, 20, s.hills[3], 7)
	local flakes = {}
	for i = 1, 26 do flakes[i] = part(stage, 0, 0, 3 + i % 3, 3 + i % 3, "FFFFFF", 8, { disc() }, { BackgroundTransparency = 0.15 }) end
	return function(t, busy)
		for i, b in bands do
			b.Position = UDim2.fromOffset(INNER / 2 + math.sin(t * 0.25 + i * 2) * 60, 22 + i * 17 + math.sin(t * 0.5 + i) * 6)
			b.Rotation = math.sin(t * 0.3 + i * 1.5) * 5 - 3
		end
		for i, f in flakes do f.Position = UDim2.fromOffset((i * 71 + math.sin(t + i) * 14 + (busy and t * 60 or 0)) % INNER, (t * (14 + i % 5 * 6) + i * 53) % 170 - 8) end
	end
end

function SCENES.lava(stage, s)
	backdrop(stage, s.back[1], s.back[2])
	local blobs = {}
	for i = 1, 9 do
		local size = 26 + i * 17 % 46
		blobs[i] = { size = size, x = 300 + i * 91 % 420, part = part(stage, 0, 0, size, size, "FFFFFF", 2, { disc(), fade(hex(s.blob[2]), hex(s.blob[1])) }, { AnchorPoint = MID }) }
	end
	part(stage, 0, 134, INNER, 30, "FFFFFF", 3, { fade(hex(s.blob[2]), hex(s.blob[1])) })
	for i = 0, 12 do part(stage, i * 62 - 6, 158, 44 + i * 19 % 30, 44 + i * 19 % 30, s.rock, 4, nil, { AnchorPoint = MID, Rotation = 45 + i * 13 % 20 }) end
	return function(t, busy)
		for i, b in blobs do
			local k = (t * (busy and 0.35 or 0.1) * (0.6 + i % 3 * 0.3) + i * 0.37) % 2
			local up = k < 1 and k or 2 - k
			up = up * up * (3 - 2 * up)
			b.part.Position = UDim2.fromOffset(b.x + math.sin(t * 0.6 + i) * 10, 150 - up * 128)
			b.part.Size = UDim2.fromOffset(b.size * (1.15 - up * 0.4), b.size * (0.9 + up * 0.3))
		end
	end
end

function SCENES.line(stage, s)
	stage.BackgroundColor3 = hex(s.back)
	local dots, wide = {}, 0
	for i = 0, INNER, 6 do table.insert(dots, part(stage, i, 100, 3, 3, s.line, 2, { disc() })) end
	return function(t, busy)
		wide += ((busy and 26 or 7) - wide) * 0.04
		for i, d in dots do
			local x = (i - 1) * 6
			local near = math.exp(-((x - INNER * 0.72) / 150) ^ 2)
			d.Position = UDim2.fromOffset(x, 112 + math.sin(x * 0.045 - t * 3) * wide * near + math.sin(x * 0.02 + t) * 3)
		end
	end
end

function SCENES.chart(stage, s)
	backdrop(stage, s.paper[1], s.paper[2], 20)
	local MX = INNER - 92
	for i = 1, 5 do part(stage, i * 146, 0, 1, 156, s.line, 1, nil, { BackgroundTransparency = 0.8 }) end
	for i = 1, 2 do part(stage, 0, i * 52, INNER, 1, s.line, 1, nil, { BackgroundTransparency = 0.8 }) end
	part(stage, MX, 78, 112, 112, s.line, 2, { disc(), make("UIStroke", { Color = hex(s.line), Thickness = 2 }) }, { AnchorPoint = MID, BackgroundTransparency = 0.94 })
	part(stage, MX, 78, 88, 88, s.line, 2, { disc(), make("UIStroke", { Color = hex(s.line), Transparency = 0.4 }) }, { AnchorPoint = MID, BackgroundTransparency = 1 })
	for i = 0, 3 do part(stage, MX, 78, 24, 24, s.line, 3, nil, { AnchorPoint = MID, Rotation = i * 22.5, BackgroundTransparency = 0.5 }) end
	local needle = part(stage, MX, 78, 8, 100, "FFFFFF", 4, { make("UIGradient", { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, hex(s.mark)), ColorSequenceKeypoint.new(0.5, hex(s.mark)), ColorSequenceKeypoint.new(0.51, hex(s.line)), ColorSequenceKeypoint.new(1, hex(s.line)) }) }) }, { AnchorPoint = MID })
	part(stage, MX, 78, 14, 14, s.paper[1], 5, { disc(), make("UIStroke", { Color = hex(s.line), Thickness = 2 }) }, { AnchorPoint = MID })
	local dash = {}
	local function at(k) return Vector2.new(40 + k * 420, 118 + math.sin(k * 7) * 16) end
	for i = 0, 25 do
		local a, b = at(i / 26), at((i + 0.55) / 26)
		dash[i + 1] = part(stage, (a.X + b.X) / 2, (a.Y + b.Y) / 2, 10, 3, s.line, 2, nil, { AnchorPoint = MID, Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X)) })
	end
	local goal = at(1)
	for i = 0, 1 do part(stage, goal.X + 8, goal.Y, 30, 6, s.mark, 3, nil, { AnchorPoint = MID, Rotation = 45 + i * 90 }) end
	local boat = floatIn(stage, 16, { s.mark, "FFF3D6" }, false, 4)
	return function(t, busy)
		local k = t * (busy and 0.12 or 0.03) % 1
		local p = at(k)
		boat.Position = UDim2.fromOffset(p.X, p.Y - 8 + math.sin(t * 3) * 2)
		for i, d in dash do d.BackgroundTransparency = (i - 1) / 26 < k and 0 or 0.6 end
		needle.Rotation = 24 + math.sin(t * 0.8) * 9 + (busy and math.sin(t * 9) * 16 or 0)
	end
end

-- Things that drift through the page bar, or through the whole window.
local function motion(host, m, w, h)
	local list = {}
	for i = 1, m[2] do
		local size = m[1] == "rain" and 2 or math.max(m[4] * (0.5 + i * 7 % 11 / 11), 2)
		local tall = m[1] == "rain" and m[4] * (0.6 + i * 5 % 7 / 7) or size
		local hollow = m[1] == "rise" and not m.solid
		local dot = part(host, 0, 0, size, m.petal and size * 0.6 or tall, m[3], 1, { m[1] ~= "rain" and T.round > 0 and disc() or nil, hollow and make("UIStroke", { Color = hex(m[3]), Transparency = 0.82 }) or nil },
			{ BackgroundTransparency = hollow and 0.94 or m[1] == "rain" and 0.65 or 0.35 })
		list[i] = { dot = dot, x = i * 0.618034 % 1 * w, y = i * 0.7549 % 1 * h, speed = 14 + i * 13 % 23, phase = i * 1.9, tall = tall }
	end
	return function(t)
		for _, d in list do
			local span, x, y = h + d.tall + 20, d.x, nil
			if m[1] == "twinkle" then
				d.dot.BackgroundTransparency = 0.55 + math.sin(t * d.speed * 0.08 + d.phase) * 0.42
				x, y = d.x + math.sin(t * 0.1 + d.phase) * 8, d.y
			elseif m[1] == "rise" then
				x, y = d.x + math.sin(t * 1.2 + d.phase) * 5, h + 10 - (t * d.speed + d.y) % span
			else
				y = (t * d.speed * (m[1] == "rain" and 4 or 1) + d.y) % span - d.tall - 10
				if m[1] == "fall" then x += math.sin(t * 0.7 + d.phase) * 16 end
				if m.petal then d.dot.Rotation = t * d.speed * 2 + d.phase * 40 end
			end
			d.dot.Position = UDim2.fromOffset(x, y)
		end
	end
end

---------------------------------------------------------------- window

function UI.new(opt)
	local self = setmetatable({ conns = {}, tabs = {}, index = {}, targets = {}, inputLog = {}, live = {}, hooks = {}, open = true, key = opt.key or "Home", busy = false }, UI)
	T = THEMES[opt.theme] or THEMES.Childish
	self.scale = SIZES[opt.size] or 1
	self.place = LAYOUTS[T.layout]
	self.action = "FischMenu" .. tostring(math.random(1e6, 9e6))

	local ok, host = pcall(function() return gethui() end)
	if not ok or not host then host = game:GetService("CoreGui") end
	self.gui = make("ScreenGui", {
		Name = self.action, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10000,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = host,
	})

	self.window = make("Frame", {
		Name = "Window", Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = COLOR.glass, Visible = false, Parent = self.gui,
	}, { corner(18), fade(COLOR.base, COLOR.deep, COLOR.turn) })
	make("UIGradient", { Rotation = 35, Color = role(function() return ColorSequence.new(T.frame[1], T.frame[2]) end), Transparency = role(function() return NumberSequence.new(T.frameEdge > 2 and 0 or 0.35) end),
		Parent = make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = COLOR.frameEdge, Parent = self.window }) })
	self.windowScale = make("UIScale", { Parent = self.window })
	-- A visible Modal button frees the cursor when the camera has it locked.
	make("TextButton", { Modal = true, Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1), Parent = self.window })
	self.sky = make("Frame", { Name = "Sky", BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ClipsDescendants = true, Parent = self.window })

	-- The bar with the page names.
	self.rail = make("Frame", { Name = "Rail", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = role(function() return T.glass > 0 and 0.35 or 0 end), ClipsDescendants = true, Parent = self.window },
		{ corner(12), fade(COLOR.rail, COLOR.rail2, role(function() return LAYOUTS[T.layout].flat and 0 or 90 end)) })

	-- Brand block. The bobber dips while the script works.
	local brand = make("TextButton", { Name = "Brand", Text = "", BackgroundTransparency = 1, ZIndex = 2, Parent = self.rail })
	self.brand = brand
	self.bobber = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = brand }, {
		corner(14),
		make("UIGradient", { Rotation = 90, Color = role(function() return ColorSequence.new({
			ColorSequenceKeypoint.new(0, T.accent), ColorSequenceKeypoint.new(0.5, T.accent),
			ColorSequenceKeypoint.new(0.51, (T.light or T.accent == T.foam) and T.sub or T.foam), ColorSequenceKeypoint.new(1, (T.light or T.accent == T.foam) and T.sub or T.foam) }) end) }),
	})
	self.title = text({ Text = opt.title or "Menu", FontFace = FONT.bold, TextSize = 21, TextColor3 = COLOR.barText, Position = UDim2.fromOffset(56, 13), Size = UDim2.new(1, -60, 0, 23), ZIndex = 2, Parent = brand })
	self.status = text({ Text = "Waiting for a cast", TextColor3 = COLOR.barSub, TextSize = 14, Position = UDim2.fromOffset(56, 36), Size = UDim2.new(1, -60, 0, 17), ZIndex = 2, Parent = brand })

	self.nav = make("Frame", { Name = "Nav", BackgroundTransparency = 1, ZIndex = 2, Parent = self.rail })
	-- The colored mark slides to the page you open.
	self.glider = make("Frame", { Name = "Glider", BackgroundColor3 = COLOR.accent, ZIndex = 2, Parent = self.nav }, { corner(9) })
	self.pages, self.count, self.captions = {}, 0, {}
	for g, list in opt.groups or {} do
		local color = self:_accent(g)
		if list[1] ~= "" then
			local c = text({ Text = list[1], FontFace = FONT.bold, TextSize = 13, TextColor3 = self:_accent(g, true), Position = UDim2.fromOffset(12, self.count * 33 + (g - 2) * 24 + 5), Size = UDim2.new(1, -20, 0, 16), ZIndex = 2, Parent = self.nav })
			table.insert(self.captions, c)
		end
		for i = 2, #list do
			self.count += 1
			self.pages[list[i][1]] = { icon = list[i][2], desc = list[i][3], short = list[i][4], color = color, soft = self:_accent(g, true), n = self.count, g = g }
		end
	end
	self.hint = text({ TextColor3 = COLOR.barSub, TextSize = 13, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 20, 1, -8), Size = UDim2.fromOffset(170, 16), ZIndex = 2, Parent = self.rail })

	-- Page side. The header takes the color of the page.
	self.panel = make("Frame", { Name = "Panel", BackgroundTransparency = 1, Size = UDim2.fromOffset(PANEL, TALL), Parent = self.window })
	self.glow = make("Frame", { Name = "Glow", BackgroundColor3 = COLOR.accent, Position = UDim2.fromOffset(8, 10), Size = UDim2.new(1, -16, 0, 150), Parent = self.panel },
		{ corner(12), make("UIGradient", { Rotation = 90, Transparency = role(function() return NumberSequence.new(T.tint, 1) end) }) })
	local header = make("TextButton", { Name = "Header", Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 84), Parent = self.panel })
	self.badge = make("Frame", { BackgroundColor3 = COLOR.accent, Position = UDim2.fromOffset(PAD, 22), Size = UDim2.fromOffset(46, 46), Parent = header }, { corner(12) })
	self.badgeIcon = icon("fish", 28, COLOR.ink, UDim2.fromScale(0.5, 0.5), self.badge)
	self.heading = text({ Text = "", FontFace = FONT.bold, TextSize = 27, Position = UDim2.fromOffset(PAD + 60, 18), Size = UDim2.new(1, -(PAD * 2 + 340), 0, 30), Parent = header })
	self.about = text({ Text = "", TextSize = 15, TextColor3 = COLOR.sub, Position = UDim2.fromOffset(PAD + 60, 48), Size = UDim2.new(1, -(PAD * 2 + 340), 0, 20), Parent = header })

	self.toasts = make("Frame", {
		Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -96), Size = UDim2.fromOffset(360, 320), Parent = self.gui,
	}, { make("UIListLayout", { Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Bottom, HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder }) })
	-- Names a page while the mouse is on its icon.
	self.tip = make("TextLabel", { Name = "Tip", Text = "", FontFace = FONT.medium, TextSize = 16, TextColor3 = COLOR.ink, BackgroundColor3 = COLOR.accent, ZIndex = 30, Visible = false, Parent = self.window }, { corner(9) })

	self:_drag(brand)
	self:_drag(header)
	local shut = make("Frame", { Name = "Close", BackgroundColor3 = COLOR.raised, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, 27), Size = UDim2.fromOffset(36, 36), Parent = self.panel }, { corner(10) })
	icon("x-small", 24, COLOR.text, UDim2.fromScale(0.5, 0.5), shut)
	local closing = self:_target(shut, function()
		self:Show(false)
		self:Notify(pretty(self.key) .. " opens the menu again", 3)
	end)
	closing.hover = function(on) tween(shut, 0.12, { BackgroundColor3 = on and COLOR.accent or COLOR.raised }) end

	self:_dress()
	self:_input()
	self:_hover()
	self:_bind()
	local t0 = os.clock()
	self:_on(RunService.Heartbeat, function()
		if not self.window.Visible then return end
		local t = os.clock() - t0
		local dip = self.busy and math.sin(t * 6) * 4 or math.sin(t * 1.6) * 1.5
		self.bobber.Position = UDim2.fromOffset(self.place.small and 28 or 32, (self.place.flat and 27 or 34) + dip)
		if self.drift then self.drift(t) end
		if self.current then
			self:_arrange(self.current)
			for _, fn in self.live[self.current] or {} do fn(t) end
		end
	end)
	self:_on(self.gui:GetPropertyChangedSignal("AbsoluteSize"), function()
		if self.open then self.windowScale.Scale = self:_fit() end
	end)
	self:_pointer()
	self:Show(true)
	return self
end

-- The color of a group. bar = on the page bar, which can be dark while the pages are light.
function UI:_accent(g, bar)
	return role(function() return bar and T.bar and hex(T.bar[1]) or T.accents[math.min(g, 5)] end)
end

-- Places the window, the page bar and the moving background for the theme.
function UI:_dress()
	local p = LAYOUTS[T.layout]
	self.place = p
	self.window.Size = UDim2.fromOffset(p.w, p.h)
	self.rail.Position, self.rail.Size = UDim2.fromOffset(p.rail[1], p.rail[2]), UDim2.fromOffset(p.rail[3], p.rail[4])
	self.panel.Position = UDim2.fromOffset(p.page[1], p.page[2])
	self.brand.Size = p.flat and UDim2.new(0, 56, 1, 0) or UDim2.new(1, 0, 0, 68)
	self.nav.Position = p.flat and UDim2.fromOffset(54, 6) or UDim2.fromOffset(p.small and 7 or 8, 72)
	self.nav.Size = p.flat and UDim2.new(1, -58, 1, -12) or UDim2.new(1, p.small and -14 or -16, 1, -100)
	self.title.Visible, self.status.Visible, self.hint.Visible = not p.small, not p.small, not p.small
	for _, c in self.captions do c.Visible = not p.small end
	for _, t in self.tabs do
		if t.mark then self:_seat(t) end
	end
	if self.current then self:_glide(self:_root(self.current), 0) end
	for _, host in { self.rail, self.sky } do
		local old = host:FindFirstChild("Motion")
		if old then
			forget(old)
			old:Destroy()
		end
	end
	self.tip.Visible = false
	self.drift = nil
	local m = T.motion
	if m then
		local host = m.all and self.sky or self.rail
		local w, h = m.all and p.w - 12 or p.rail[3], m.all and p.h - 12 or p.rail[4]
		local field = make("Frame", { Name = "Motion", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = host })
		self.drift = motion(field, m, w, h)
	end
end

-- Where the button of a page sits on the bar.
function UI:_seat(tab)
	local p, n, g = self.place, tab.at.n - 1, tab.at.g - 1
	if p.flat then
		tab.button.Position, tab.button.Size = UDim2.fromOffset(n * 48 + g * 8, 0), UDim2.fromOffset(44, 42)
	elseif p.small then
		tab.button.Position, tab.button.Size = UDim2.fromOffset(0, n * 40 + g * 6), UDim2.fromOffset(44, 37)
	else
		tab.button.Position, tab.button.Size = UDim2.fromOffset(0, n * 33 + g * 24), UDim2.new(1, 0, 0, 32)
	end
	tab.label.Visible = not p.small
	tab.mark.Position = p.small and UDim2.fromScale(0.5, 0.5) or UDim2.new(0, 22, 0.5, 0)
end

function UI:_glide(root, time)
	self.glider.Visible = not root.hidden
	if not root.button then return end
	local p, at, size = self.place, root.button.Position, root.button.Size
	if T.nav == "line" then
		if p.flat then
			at, size = at + UDim2.fromOffset(8, T.layout == "top" and 39 or 0), UDim2.fromOffset(28, 3)
		elseif T.layout == "right" then
			at, size = UDim2.new(1, -4, 0, at.Y.Offset + 5), UDim2.fromOffset(4, 22)
		else
			at, size = at + UDim2.fromOffset(p.small and -5 or 0, 5), UDim2.fromOffset(4, p.small and 27 or 22)
		end
	end
	tween(self.glider, time, { Position = at, Size = size, BackgroundColor3 = root.color })
end

function UI:_tip(tab)
	self.tip.Visible = tab and true or false
	if not tab then return end
	local p, scale = self.place, self.windowScale.Scale
	local at = (tab.button.AbsolutePosition - self.window.AbsolutePosition) / scale
	local w = math.max(#tab.name * 8.4 + 22, 60)
	self.tip.Text = tab.name
	set(self.tip, "BackgroundColor3", tab.color)
	self.tip.Size = UDim2.fromOffset(w, 28)
	self.tip.Position = p.flat and UDim2.fromOffset(math.clamp(at.X + 22 - w / 2, 8, p.w - w - 8), T.layout == "top" and 68 or p.h - 98) or UDim2.fromOffset(76, at.Y + 5)
end

-- Repaints every piece, moves the page bar and builds the Home scene of the new theme.
function UI:SetTheme(name)
	if not THEMES[name] or T == THEMES[name] then return end
	T = THEMES[name]
	local function paint()
		for o, props in ROLES do
			for k, v in props do
				local new = value(v)
				if o[k] ~= new then o[k] = new end
			end
		end
	end
	paint()
	self:_dress()
	for _, fn in self.hooks do fn() end
	for _, t in self.tabs do
		for _, sec in t.sections do sec.width = nil end
	end
	if self.current then self:_arrange(self.current) end
	self.windowScale.Scale = self:_fit() * 0.94
	tween(self.windowScale, 0.3, { Scale = self:_fit() }, Enum.EasingStyle.Back)
	-- A color that was still sliding when the theme changed ends on the old one, so this comes back once.
	task.delay(0.6, function()
		wake()
		if self.gui.Parent then paint() end
	end)
end

function UI:_on(signal, fn)
	local c = signal:Connect(function(...)
		wake()
		return fn(...)
	end)
	table.insert(self.conns, c)
	return c
end

-- Keeps the window inside small game windows.
function UI:_fit()
	local v = self.gui.AbsoluteSize
	if v.X < 50 or v.Y < 50 then return self.scale end
	return math.min(self.scale, (v.X - 24) / self.place.w, (v.Y - 24) / self.place.h)
end

-- Input runs on one loop with its own hit test. Under Orchard, GuiButton.Activated and
-- MouseButton1 events get lost at times, so the loop also polls the button state each frame.
-- target = { obj, pad, press(x, y), move(x, y), release(), hover(on) }. Later targets sit on top of earlier ones.
-- target.always = true is for objects outside the window. They work while the menu is hidden, and the window covers them.
function UI:_target(obj, press, move, pad)
	local t = { obj = obj, press = press, move = move, pad = pad or 0, page = obj:FindFirstAncestorWhichIsA("ScrollingFrame") or false }
	table.insert(self.targets, t)
	return t
end

function UI:_hit(x, y)
	y -= GuiService:GetGuiInset().Y
	local wp, ws = self.window.AbsolutePosition, self.window.AbsoluteSize
	local open = self.window.Visible
	local inside = open and x >= wp.X and x <= wp.X + ws.X and y >= wp.Y and y <= wp.Y + ws.Y
	local page = self.current and self.current.page
	local pp, ps = page and page.AbsolutePosition, page and page.AbsoluteSize
	for i = #self.targets, 1, -1 do
		local t = self.targets[i]
		if t.page and (t.page ~= page or y < pp.Y or y > pp.Y + ps.Y) then continue end
		if t.always and inside or not t.always and not inside or t.shown and not t.shown() then continue end
		local p, sz = t.obj.AbsolutePosition, t.obj.AbsoluteSize
		if x >= p.X and x <= p.X + sz.X and y >= p.Y - t.pad and y <= p.Y + sz.Y + t.pad then return t end
	end
	return nil
end

function UI:Covers(x, y)
	if not self.window.Visible then return false end
	local p, sz = self.window.AbsolutePosition, self.window.AbsoluteSize
	y -= GuiService:GetGuiInset().Y
	return x >= p.X and x <= p.X + sz.X and y >= p.Y and y <= p.Y + sz.Y
end

function UI:_note(line)
	table.insert(self.inputLog, string.format("%.2f %s", os.clock(), line))
	if #self.inputLog > 80 then table.remove(self.inputLog, 1) end
end

-- Replaceable, so a test can feed positions into the same loop the real mouse uses.
function UI.mouseAt()
	local m = UIS:GetMouseLocation()
	return m.X, m.Y
end
function UI.mouseDown() return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end

function UI:_input()
	local held, changedAt, active = false, 0, nil
	local function press(source)
		held, changedAt = true, os.clock()
		local x, y = self.mouseAt()
		active = self:_hit(x, y)
		self:_note(string.format("press %s %d,%d %s", source, x, y, active and active.obj:GetFullName():match("[^.]+%.[^.]+$") or "none"))
		-- A press outside the text box ends typing.
		if self.typing and not (active and active.obj == self.typing.Parent) then self.typing:ReleaseFocus() end
		if active and active.press then active.press(x, y) end
		-- onWorld gets every press that lands on neither the window nor another target.
		if not active and self.onWorld and not self:Covers(x, y) then self.onWorld(x, y) end
	end
	local function release(source)
		local was = active
		held, changedAt, active = false, os.clock(), nil
		if was and was.release then was.release() end
		self:_note("release " .. source)
	end
	self:_on(UIS.InputBegan, function(input)
		if isPress(input) and (not held or os.clock() - changedAt > 0.08) then press("event") end
	end)
	self:_on(UIS.InputEnded, function(input)
		if isPress(input) and held then release("event") end
	end)
	self:_on(RunService.Heartbeat, function()
		local down = self.mouseDown()
		-- Lets an event settle before the poll is trusted over it.
		if down ~= held and os.clock() - changedAt > 0.05 then
			if down then press("poll") else release("poll") end
		end
		if held and active and active.move then
			active.move(self.mouseAt())
		end
	end)
end

-- A harpoon gun hides the cursor and draws a dot that sits under the menu. So the real cursor shows while it is
-- over the menu, and hides again after that when the gun's dot is still on.
function UI:_pointer()
	local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local shown = false
	function self.pointerOff()
		if not shown then return end
		shown = false
		local dot = gui:FindFirstChild("HarpoonCrosshair")
		if dot and dot.Enabled then UIS.MouseIconEnabled = false end
	end
	self:_on(RunService.Heartbeat, function()
		if not self:Covers(self.mouseAt()) then return self.pointerOff() end
		if not UIS.MouseIconEnabled then
			UIS.MouseIconEnabled = true
			shown = true
		end
	end)
end

function UI:_drag(handle)
	local fx, fy, start
	self:_target(handle, function(x, y) fx, fy, start = x, y, self.window.Position end, function(x, y)
		local v = self.gui.AbsoluteSize
		self.window.Position = UDim2.new(0.5, math.clamp(start.X.Offset + x - fx, -v.X / 2, v.X / 2),
			0.5, math.clamp(start.Y.Offset + y - fy, -v.Y / 2, v.Y / 2))
	end)
end

function UI:_bind()
	CAS:UnbindAction(self.action)
	CAS:BindActionAtPriority(self.action, function(_, state)
		if self.capturing or UIS:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
		-- The gap drops repeat events, so holding the key toggles once.
		if state == Enum.UserInputState.Begin then
			local gap = os.clock() - (self.keyAt or 0)
			self.keyAt = os.clock()
			if gap > 0.2 then
				self:Show(not self.open)
				self:_note("key " .. self.key .. " open=" .. tostring(self.open))
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, 100000, Enum.KeyCode[self.key])
	self.hint.Text = pretty(self.key) .. " to hide"
end

-- Hover comes from the same hit test, because the engine's own hover events get lost too.
function UI:_hover()
	local at, x0, y0 = 0, nil, nil
	self:_on(RunService.Heartbeat, function()
		local x, y = self.mouseAt()
		if x == x0 and y == y0 and os.clock() - at < 0.15 then return end
		at, x0, y0 = os.clock(), x, y
		local t = self:_hit(x, y)
		local last = self.over
		if t == last then return end
		self.over = t
		if last and last.hover then pcall(last.hover, false) end
		if t and t.hover then t.hover(true) end
	end)
end

-- Hides at once and opens with a pop.
function UI:Show(on)
	self.open = on
	if not on and self.typing then self.typing:ReleaseFocus() end
	local full = self:_fit()
	self.window.Visible = on
	self.windowScale.Scale = on and full * 0.92 or full
	tween(self.windowScale, on and 0.24 or 0, { Scale = full }, Enum.EasingStyle.Back)
end

function UI:SetSize(name)
	self.scale = SIZES[name] or 1
	tween(self.windowScale, 0.2, { Scale = self:_fit() })
end

function UI:SetStatus(label, busy)
	self.busy = busy
	if self.status.Text ~= label then self.status.Text = label end
end

function UI:Notify(message, seconds)
	local height = long(message, 16) > 280 and 62 or 48
	local slot = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, height), Parent = self.toasts })
	-- Toasts outlive a theme, but not the list of pieces to repaint.
	local color = self.current and self.current.color or COLOR.accent
	local toast = make("Frame", { BackgroundColor3 = COLOR.card, Position = UDim2.fromScale(1.2, 0), Size = UDim2.fromScale(1, 1), Parent = slot }, { corner(12), edge(color, 0.4) })
	local tile = make("Frame", { BackgroundColor3 = color, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), Size = UDim2.fromOffset(32, 32), Parent = toast }, { corner(9) })
	icon("fish", 20, COLOR.ink, UDim2.fromScale(0.5, 0.5), tile)
	text({ Text = message, FontFace = FONT.medium, TextWrapped = true, Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -64, 1, 0), Parent = toast })
	tween(toast, 0.35, { Position = UDim2.new() })
	task.delay(seconds or 3, function()
		wake()
		tween(toast, 0.3, { Position = UDim2.fromScale(1.2, 0) }, Enum.EasingStyle.Quad)
		task.wait(0.32)
		wake()
		forget(slot)
		slot:Destroy()
	end)
end

function UI:Destroy()
	for _, c in self.conns do pcall(function() c:Disconnect() end) end
	pcall(function() CAS:UnbindAction(self.action) end)
	pcall(self.pointerOff)
	self.gui:Destroy()
end

---------------------------------------------------------------- tabs

function UI:_page(name, info)
	local tab = setmetatable({ ui = self, name = name, desc = info.desc or "", icon = info.icon or "fish", color = info.color or COLOR.accent, soft = info.soft, count = 0, top = 88, sections = {} }, Tab)
	tab.page = make("ScrollingFrame", {
		Name = name, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, tab.top), Size = UDim2.new(1, -4, 1, -tab.top - 10), Visible = false,
		CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = COLOR.raised, Parent = self.panel,
	})
	table.insert(self.tabs, tab)
	return tab
end

function UI:Tab(name)
	local info = self.pages[name]
	if not info then
		self.count += name == "Search" and 0 or 1
		info = { n = self.count, g = 6, soft = COLOR.accent }
	end
	local tab = self:_page(name, info)
	tab.short = info.short
	tab.at = info
	tab.button = make("TextButton", { Name = name, Text = "", BackgroundColor3 = COLOR.barText, BackgroundTransparency = 1, ZIndex = 3, Parent = self.nav }, { corner(9) })
	tab.mark = icon(tab.icon, 20, tab.soft or tab.color, UDim2.new(0, 22, 0.5, 0), tab.button)
	tab.label = text({ Text = name, FontFace = FONT.medium, TextSize = 17, TextColor3 = COLOR.barText, Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -46, 1, 0), Parent = tab.button })
	tab.mark.ZIndex, tab.label.ZIndex = 3, 3
	self:_seat(tab)
	local t = self:_target(tab.button, function() self:Select(tab) end)
	t.shown = function() return tab.button.Visible end
	t.hover = function(on)
		tween(tab.button, 0.12, { BackgroundTransparency = on and self:_root(self.current) ~= tab and 0.88 or 1 })
		self:_tip(on and self.place.small and tab)
	end
	if #self.tabs == 1 then self:Select(tab) end
	return tab
end

function UI:_root(tab) return tab and (tab.parent or tab) end

-- A page inside this one. Both show as buttons under the header while you are in either of them.
function Tab:Sub(name, short)
	local ui = self.ui
	local function pill(tab, label)
		local width = math.max(#label * 7.4 + 34, 70)
		local b = make("TextButton", { Name = label, Text = label, FontFace = FONT.medium, TextSize = 16, TextColor3 = COLOR.sub, BackgroundColor3 = COLOR.card, Position = UDim2.fromOffset(self.used, 0), Size = UDim2.fromOffset(width, 34), Parent = self.bar }, { corner(17) })
		self.used += width + 8
		tab.pill = b
		ui:_target(b, function() ui:Select(tab) end, nil, 2).shown = function() return self.bar.Visible end
		return b
	end
	local function lower(tab)
		tab.top = 134
		tab.page.Position, tab.page.Size = UDim2.fromOffset(0, tab.top), UDim2.new(1, -4, 1, -tab.top - 10)
	end
	if not self.bar then
		self.used = 0
		self.bar = make("Frame", { Name = "Bar", BackgroundTransparency = 1, Position = UDim2.fromOffset(PAD, 88), Size = UDim2.fromOffset(INNER, 34), Visible = false, Parent = ui.panel })
		pill(self, self.short or self.name)
		lower(self)
	end
	local sub = ui:_page(name, self)
	sub.parent, sub.bar = self, self.bar
	sub.button = pill(sub, short or name)
	sub.label = sub.button
	lower(sub)
	return sub
end

function UI:Select(tab)
	if self.current == tab then return end
	self.current = tab
	self.heading.Text, self.about.Text, self.badgeIcon.Text = tab.name, tab.desc, tab.icon
	if self.search and tab ~= self.search.tab then self.search.input:Set("") end
	local root = self:_root(tab)
	for _, t in self.tabs do
		local on = t == tab
		t.page.Visible = on
		if t.pill then
			t.bar.Visible = t.bar == tab.bar
			tween(t.pill, 0.15, { BackgroundColor3 = on and t.color or COLOR.card, TextColor3 = on and COLOR.ink or COLOR.sub })
		end
		if t.mark then
			local lit = t == root
			-- With a line as the mark, the open page keeps the color of its group.
			local bright = role(function() return T.nav == "line" and value(t.soft or t.color) or T.ink end)
			tween(t.mark, 0.15, { TextColor3 = lit and bright or t.soft or t.color })
			tween(t.label, 0.15, { TextColor3 = lit and bright or COLOR.barText })
			if lit then t.button.BackgroundTransparency = 1 end
		end
	end
	self.glider.Visible = not root.hidden
	self:_glide(root, 0.28)
	tween(self.badge, 0.2, { BackgroundColor3 = tab.color })
	tween(self.glow, 0.2, { BackgroundColor3 = tab.color })
	self:_arrange(tab)
	tab.page.Position = UDim2.fromOffset(0, tab.top + 14)
	tween(tab.page, 0.25, { Position = UDim2.fromOffset(0, tab.top) })
end

-- Search box in the header. It covers every tab, section, control, map island and clickable row of the menu.
-- Call it once, after all tabs exist.
function UI:AddSearch()
	self.pages.Search = { icon = "magnifying-glass", desc = "Enter opens the first one", color = self:_accent(1), soft = self:_accent(1), n = 1, g = 1 }
	local tab = self:Tab("Search")
	tab.hidden, tab.button.Visible = true, false
	local S = { tab = tab }
	local picks = tab:Section("Click one to go to it"):Picks({ max = 24, empty = "Nothing in the menu matches", callback = function(e) task.spawn(self.Goto, self, e) end })

	local function find(query)
		local words = {}
		for w in query:lower():gsub("’", "'"):gmatch("%S+") do table.insert(words, w == "tp" and "teleport" or w) end
		local hits, seen = {}, {}
		local function check(e, name, desc)
			local low, sec = name:lower(), e.section:lower()
			local rest = sec .. " " .. (desc or ""):lower() .. " " .. e.tab.name:lower()
			if rest:find("go there", 1, true) then rest ..= " teleport" end
			local score = 0
			for _, w in words do
				local at = low:find(w, 1, true)
				if at then
					score += at == 1 and 0 or low:sub(at - 1, at - 1):find("%W") and 1 or 2
				elseif rest:find(w, 1, true) then
					score += 4
				else
					return
				end
			end
			local key = e.tab.name .. "/" .. low
			if seen[key] then return end
			seen[key] = true
			table.insert(hits, { value = e, left = name, right = e.tab.name, color = e.tab.color, score = score, order = #hits })
		end
		for _, t in self.tabs do
			if not t.hidden then check({ tab = t, section = "" }, t.name) end
		end
		for _, e in self.index do
			if not e.pick then
				check(e, e.name, e.desc)
			elseif e.pick.value ~= nil then
				check(e, e.pick.left.Text, e.pick.right.Text)
			end
		end
		table.sort(hits, function(a, b)
			if a.score ~= b.score then return a.score < b.score end
			return a.order < b.order
		end)
		return hits
	end
	S.find = find
	local function run(query)
		if not query:find("%S") then
			if self.current == tab then self:Select(S.back or self.tabs[1]) end
			return
		end
		if self.current ~= tab then
			S.back = self.current
			self:Select(tab)
		end
		tab.page.CanvasPosition = Vector2.zero
		S.hits = find(query)
		picks:Set(S.hits)
	end
	S.input = self:_field(self.panel, { placeholder = "Search everything", callback = run, enter = function()
		if self.current == tab and S.hits and S.hits[1] then task.spawn(self.Goto, self, S.hits[1].value) end
	end }, UDim2.new(1, -(PAD + 46 + 230), 0, 27), UDim2.fromOffset(230, 36), "X", 28)
	self.search = S
end

-- Opens the tab an entry sits in, scrolls to it and lights it up for a moment.
function UI:Goto(e)
	self:Select(e.tab)
	if not e.obj then return end
	local page = e.tab.page
	page.CanvasPosition = Vector2.zero
	for _ = 1, 4 do
		task.wait(0.04)
		wake()
		local gap = e.obj.AbsolutePosition.Y - page.AbsolutePosition.Y - page.AbsoluteSize.Y * 0.3
		page.CanvasPosition = Vector2.new(0, math.max(page.CanvasPosition.Y + gap, 0))
	end
	local glow = make("Frame", { BackgroundColor3 = e.tab.color, BackgroundTransparency = 0.4, Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = e.obj }, { corner(8) })
	tween(glow, 1.6, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	task.wait(1.7)
	wake()
	glow:Destroy()
end

-- Puts the sections of a page in two columns. A wide one, or one that stands alone, takes the full width.
function UI:_arrange(tab)
	local scale = self.windowScale.Scale
	local left, right = 0, 0
	local function put(sec, x, y, width)
		if sec.width ~= width then
			sec.width = width
			sec.holder.Size = UDim2.fromOffset(width, 0)
			for _, fit in sec.fits do fit(width) end
		end
		if sec.x ~= x or math.abs((sec.y or -9) - y) > 1.5 then
			sec.x, sec.y = x, y
			sec.holder.Position = UDim2.fromOffset(PAD + x, math.round(y))
		end
		return y + sec.holder.AbsoluteSize.Y / scale + sec.gap
	end
	local list = tab.sections
	for i, sec in list do
		local before, after = list[i - 1], list[i + 1]
		if sec.wide or (not before or before.wide) and (not after or after.wide) then
			left = put(sec, 0, math.max(left, right), INNER)
			right = left
		elseif left <= right + 2 then
			left = put(sec, 0, left, HALF)
		else
			right = put(sec, HALF + GAP, right, HALF)
		end
	end
	local all = math.max(left, right)
	if math.abs((tab.height or 0) - all) > 1.5 then
		tab.height = all
		tab.page.CanvasSize = UDim2.fromOffset(0, all)
	end
end

function Tab:_holder(name, wide)
	self.count += 1
	local holder = make("Frame", { Name = name, BackgroundTransparency = 1, Position = UDim2.fromOffset(PAD, 0), Size = UDim2.fromOffset(INNER, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = self.count, Parent = self.page },
		{ make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local sec = { ui = self.ui, tab = self, holder = holder, wide = wide, fits = {}, rows = 0, gap = 18 }
	table.insert(self.sections, sec)
	return holder, sec
end

function Tab:Section(title)
	local holder, sec = self:_holder(title)
	sec.title = title
	sec.head = text({ Text = title, FontFace = FONT.bold, TextSize = 17, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1, Parent = holder })
	sec.card = make("Frame", { Name = "Card", BackgroundColor3 = COLOR.card, BackgroundTransparency = COLOR.cardGlass, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = holder },
		{ corner(12), edge(), make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }) })
	if not self.hidden then table.insert(self.ui.index, { name = title:match("^[^,]+"), desc = title, obj = sec.head, tab = self, section = "" }) end
	return setmetatable(sec, Section)
end

-- Removes every section but one, with everything the menu remembers about them.
function Tab:Clear(keep)
	local ui = self.ui
	for _, h in self.page:GetChildren() do
		if not h:IsA("Frame") or keep and h == keep.holder then continue end
		for _, list in { ui.targets, ui.index } do
			for i = #list, 1, -1 do
				local o = list[i].obj
				if typeof(o) == "Instance" and o:IsDescendantOf(h) then table.remove(list, i) end
			end
		end
		forget(h)
		h:Destroy()
	end
	self.sections = { keep }
end

-- Moving picture for the first page. Each theme has its own.
function Tab:Hero()
	local ui, holder = self.ui, self:_holder("Hero", true)
	local box = make("Frame", { Name = "Scene", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 156), Parent = holder })
	local shade = role(function() return T.scene.dark and hex("4A1230") or T.light and T.text or hex("FFFFFF") end)
	local title = text({ Text = "", FontFace = FONT.bold, TextSize = 36, TextColor3 = shade, Position = UDim2.fromOffset(24, 18), Size = UDim2.new(1, -260, 0, 42), ZIndex = 20, Parent = box })
	local line = text({ Text = "", FontFace = FONT.medium, TextSize = 17, TextColor3 = shade, Position = UDim2.fromOffset(24, 60), Size = UDim2.new(1, -230, 0, 22), ZIndex = 20, Parent = box })
	local stage, step
	local function build()
		if stage then
			forget(stage)
			stage:Destroy()
		end
		stage = make("Frame", { Name = "Stage", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = box }, { corner(14) })
		step = SCENES[T.scene[1]](stage, T.scene)
	end
	build()
	table.insert(ui.hooks, build)
	ui:_alive(self, function(t) step(t, ui.busy) end)
	return { box = box, Set = function(_, a, b)
		if title.Text ~= a then title.Text = a end
		if line.Text ~= b then line.Text = b end
	end }
end

function Tab:Stats(names)
	local holder = self:_holder("Stats", true)
	local strip, n, boxes = make("Frame", { Name = "Strip", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 68), Parent = holder }), #names, {}
	for i, name in names do
		local box = make("Frame", { Name = name, BackgroundColor3 = COLOR.card, BackgroundTransparency = COLOR.cardGlass, Position = UDim2.new((i - 1) / n, (i - 1) * 10 / n, 0, 0), Size = UDim2.new(1 / n, -10 * (n - 1) / n, 1, 0), Parent = strip }, { corner(12), edge() })
		boxes[i] = text({ Text = "", FontFace = FONT.bold, TextSize = 24, TextColor3 = self.color, Position = UDim2.fromOffset(14, 9), Size = UDim2.new(1, -24, 0, 28), Parent = box })
		text({ Text = name, TextSize = 15, TextColor3 = COLOR.sub, Position = UDim2.fromOffset(14, 38), Size = UDim2.new(1, -24, 0, 19), Parent = box })
	end
	return { Set = function(_, list)
		for i, b in boxes do if b.Text ~= list[i] then b.Text = list[i] end end
	end }
end

-- A small picture of every theme, three in a row. The picture always shows its own theme, whatever is on.
function Section:Themes(opt)
	self:_wide()
	set(self.card, "BackgroundTransparency", 1)
	self.card:FindFirstChildOfClass("UIStroke").Enabled = false
	local obj, tiles, W, H = { value = THEMES[opt.value] and opt.value or "Childish", hits = {} }, {}, (INNER - 24) / 3, 128
	local grid = make("Frame", { Name = "Themes", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, math.ceil(#ORDER / 3) * (H + 12) - 12), Parent = self.card })
	local function draw()
		for name, t in tiles do
			t.Transparency = name == obj.value and 0 or 1
		end
	end
	for i, name in ORDER do
		local t = THEMES[name]
		local function round(r) return make("UICorner", { CornerRadius = UDim.new(0, r * math.min(t.round, 1.5)) }) end
		local tile = make("TextButton", { Name = name, Text = "", BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset((i - 1) % 3 * (W + 12), (i - 1) // 3 * (H + 12)), Size = UDim2.fromOffset(W, H), Parent = grid },
			{ round(12), fade(t.base, t.deep) })
		tiles[name] = make("UIStroke", { Color = COLOR.accent, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = tile })
		make("UIStroke", { Color = t.frame[1], Thickness = 1, Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = part(tile, 1, 1, W - 2, H - 2, t.base, 1, { round(11) }, { BackgroundTransparency = 1 }) })
		-- The bar on its real side, then a card with a switch.
		local flat, right = LAYOUTS[t.layout].flat, t.layout == "right"
		local thin = LAYOUTS[t.layout].small and 14 or 44
		local bar = part(tile, right and W - 8 - thin or 8, t.layout == "dock" and 64 or 8, flat and W - 16 or thin, flat and 14 or 70, Color3.new(1, 1, 1), 2, { round(6), fade(t.rail, t.rail2) })
		for k = 1, 4 do
			local c = t.bar and hex(t.bar[1]) or t.accents[k]
			part(bar, flat and k * 18 - 10 or 4, flat and 4 or k * 15 - 8, flat and 12 or thin - 8, 6, c, 3, { round(3) }, { BackgroundTransparency = k == 1 and 0 or 0.45 })
		end
		local x, y = (flat or right) and 8 or thin + 14, t.layout == "top" and 28 or 8
		local first = t.scene.sky or t.scene.water or t.scene.paper or t.scene.back
		local wide = flat and W - 16 or W - thin - 22
		part(tile, x, y, wide, 24, Color3.new(1, 1, 1), 2, { round(6), fade(hex(type(first) == "table" and first[1] or first), type(first) == "table" and hex(first[2]) or t.accents[1], 0) })
		for k = 0, 1 do
			local card = part(tile, x, y + 29 + k * 13 * (flat and 0.92 or 1), wide, flat and 10 or 18, t.card, 2, { round(5), make("UIStroke", { Color = t.line, Thickness = math.max(t.edge, 0.1), Transparency = t.edge == 0 and 1 or 0 }) }, { Visible = flat or k == 0 })
			part(card, 6, flat and 3 or 7, wide * 0.45, 4, t.text, 3, { round(2) })
			part(card, wide - 24, flat and 2 or 5, 16, flat and 6 or 8, t.accents[k + 2], 3, { round(4) })
		end
		make("TextLabel", { Text = name, FontFace = face(t.font[2], "Bold"), TextSize = role(function() return 17 * t.font[3] end), TextColor3 = t.text, TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1, Position = UDim2.fromOffset(11, 83), Size = UDim2.new(1, -18, 0, 20), ZIndex = 3, Parent = tile })
		make("TextLabel", { Text = t.note, FontFace = face(t.font[1], "Regular"), TextSize = role(function() return 14 * t.font[6] end), TextColor3 = t.sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, BackgroundTransparency = 1, Position = UDim2.fromOffset(11, 103), Size = UDim2.new(1, -18, 0, 17), ZIndex = 3, Parent = tile })
		obj.hits[name] = tile
		self.ui:_target(tile, function() obj:Set(name) end).hover = function(on) tiles[name].Transparency = name == obj.value and 0 or on and 0.5 or 1 end
		table.insert(self.ui.index, { name = name .. " theme", desc = t.note .. " look skin color", obj = tile, tab = self.tab, section = self.title })
	end
	function obj:Set(name)
		if obj.value == name or not THEMES[name] then return end
		obj.value = name
		draw()
		opt.callback(name)
	end
	draw()
	return obj
end

---------------------------------------------------------------- controls

function Section:_wide() self.wide = true end
-- fn(t) runs every frame while the page is open.
function UI:_alive(tab, fn)
	self.live[tab] = self.live[tab] or {}
	table.insert(self.live[tab], fn)
end

-- One line of a card. side = room kept free on the right, tail = height under the text for a bar.
-- The height follows the width, because a description wraps to two lines in a narrow column.
function Section:_row(opt, side, tail)
	self.rows += 1
	tail = tail or 0
	-- With a bar under the text, only the name shares its line with something.
	local room = tail > 0 and 0 or side
	local row = make("Frame", { Name = opt.name or "Row", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, tail), LayoutOrder = self.rows, Parent = self.card })
	if self.rows > 1 then
		make("Frame", { BackgroundColor3 = COLOR.line, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -32, 0, 1), Parent = row })
	end
	if not opt.name then return row end
	table.insert(self.ui.index, { name = opt.name, desc = opt.desc, obj = row, tab = self.tab, section = self.title })
	local name = text({ Text = opt.name, FontFace = FONT.medium, TextSize = 17, Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -(side + 32), 0, 21), Parent = row })
	local note = opt.desc and text({ Text = opt.desc, TextColor3 = COLOR.sub, TextSize = 15, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(16, 34), Size = UDim2.new(1, -(room + 32), 0, 18), Parent = row })
	local function fit(width)
		local lines = note and (long(opt.desc, 15) > width - room - 38 and 2 or 1) or 0
		if note then note.Size = UDim2.new(1, -(room + 32), 0, lines * 18) end
		row.Size = UDim2.new(1, 0, 0, 45 + (note and lines * 18 + 1 or 0) + tail)
	end
	fit(INNER)
	table.insert(self.fits, fit)
	return row, name
end

function Section:Toggle(opt)
	local row = self:_row(opt, 56)
	local pill = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(46, 26), Parent = row }, { corner(13) })
	local knob = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = COLOR.foam, Parent = pill }, { corner(10) })
	local obj = { value = opt.value and true or false }
	local function draw(t)
		tween(pill, t, { BackgroundColor3 = obj.value and self.tab.color or COLOR.raised })
		tween(knob, t, { Position = UDim2.new(0, obj.value and 23 or 3, 0.5, 0) }, Enum.EasingStyle.Back)
	end
	function obj:Set(v)
		if obj.value == v then return end
		obj.value = v
		draw(0.2)
		opt.callback(v)
	end
	local hit = make("TextButton", { Name = "Hit", Text = "", BackgroundColor3 = COLOR.foam, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = row }, { corner(12) })
	self.ui:_target(hit, function() obj:Set(not obj.value) end).hover = function(on) tween(hit, 0.12, { BackgroundTransparency = on and 0.95 or 1 }) end
	obj.hit = hit
	draw(0)
	return obj
end

function Section:Slider(opt)
	local row = self:_row(opt, 90, 30)
	local value = text({ FontFace = FONT.bold, TextSize = 17, TextColor3 = self.tab.color, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 12), Size = UDim2.fromOffset(100, 21), Parent = row })
	local hit = make("TextButton", { Name = "Hit", Text = "", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -8), Size = UDim2.new(1, -32, 0, 26), Parent = row })
	local track = make("Frame", { BackgroundColor3 = COLOR.raised, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 8), Parent = hit }, { corner(4) })
	local fill = make("Frame", { BackgroundColor3 = self.tab.color, Size = UDim2.fromScale(0, 1), Parent = track }, { corner(4) })
	local knob = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = COLOR.foam, Parent = track }, { corner(10) })
	local obj = {}
	local function draw(t)
		local a = (obj.value - opt.min) / (opt.max - opt.min)
		value.Text = opt.format and opt.format(obj.value) or tostring(obj.value)
		tween(fill, t, { Size = UDim2.fromScale(a, 1) })
		tween(knob, t, { Position = UDim2.fromScale(a, 0.5) })
	end
	local function snap(v)
		return math.clamp(opt.min + math.round((v - opt.min) / opt.step) * opt.step, opt.min, opt.max)
	end
	function obj:Set(v)
		v = snap(v)
		if obj.value == v then return end
		obj.value = v
		draw(0.08)
		opt.callback(v)
	end
	local function at(x)
		obj:Set(opt.min + (x - track.AbsolutePosition.X) / track.AbsoluteSize.X * (opt.max - opt.min))
	end
	self.ui:_target(hit, at, at, 4).hover = function(on) tween(knob, 0.12, { Size = UDim2.fromOffset(on and 24 or 20, on and 24 or 20) }) end
	obj.hit = track
	obj.value = snap(opt.value)
	draw(0)
	return obj
end

function Section:Choice(opt)
	local row = self:_row(opt, 0, 46)
	local n = #opt.options
	local box = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.new(1, -28, 0, 36), BackgroundColor3 = COLOR.base, Parent = row }, { corner(10) })
	-- The colored bar slides to the option you pick.
	local bar = make("Frame", { BackgroundColor3 = self.tab.color, Size = UDim2.new(1 / n, -6, 1, -6), Parent = box }, { corner(8) })
	local obj, items = { value = opt.value, hits = {} }, {}
	local function draw(t)
		bar.Visible = items[obj.value] ~= nil
		for name, b in items do
			tween(b.hit, t, { TextColor3 = name == obj.value and COLOR.ink or COLOR.sub })
			if name == obj.value then tween(bar, t, { Position = UDim2.new((b.at - 1) / n, 3, 0, 3) }) end
		end
	end
	function obj:Set(v)
		if obj.value == v then return end
		obj.value = v
		draw(0.2)
		opt.callback(v)
	end
	for i, name in opt.options do
		local b = make("TextButton", { Text = name, FontFace = FONT.medium, TextSize = 15, TextColor3 = COLOR.sub, BackgroundTransparency = 1, Position = UDim2.fromScale((i - 1) / n, 0), Size = UDim2.fromScale(1 / n, 1), ZIndex = 2, Parent = box })
		items[name] = { hit = b, at = i }
		obj.hits[name] = b
		self.ui:_target(b, function() obj:Set(name) end, nil, 3)
	end
	draw(0)
	return obj
end

function Section:_button(row, label, width)
	return make("TextButton", {
		Text = label, FontFace = FONT.bold, TextSize = 15, TextColor3 = COLOR.text, BackgroundColor3 = COLOR.raised, TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(width, 34), Parent = row,
	}, { corner(10) })
end

-- Lights up under the mouse and flashes on a click.
function Section:_press(b, fn, rest)
	local color = self.tab.color
	rest = rest or COLOR.raised
	local function show(on, t) tween(b, t, { BackgroundColor3 = on and mix(rest, color, 0.45) or rest }) end
	local t = self.ui:_target(b, function()
		set(b, "BackgroundColor3", color)
		show(true, 0.35)
		fn()
	end, nil, 3)
	t.hover = function(on) show(on, 0.12) end
	return t
end

function Section:Button(opt)
	local row = self:_row(opt, 112)
	local b = self:_button(row, opt.text or "Run", 104)
	self:_press(b, function() opt.callback() end)
	return { hit = b, Set = function(_, v) b.Text = v end }
end

-- Small button on the right of the section title. Set(false) hides it.
function Section:Action(opt)
	local b = self:_button(self.head, opt.text, 96)
	b.Position, b.Size = UDim2.new(1, 0, 0.5, 0), UDim2.fromOffset(96, 26)
	b.Visible = false
	self:_press(b, function() opt.callback() end).shown = function() return b.Visible end
	return { hit = b, Set = function(_, on) if b.Visible ~= on then b.Visible = on end end }
end

-- Big switches and actions, four in a row. A switch follows a control that lives on another page.
function Section:Tiles(items)
	self:_wide()
	set(self.card, "BackgroundTransparency", 1)
	self.card:FindFirstChildOfClass("UIStroke").Enabled = false
	local color, obj = self.tab.color, { hits = {} }
	local height = items[1].control and 84 or 56
	local grid = make("Frame", { Name = "Tiles", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, math.ceil(#items / 4) * (height + 10) - 10), Parent = self.card })
	for i, item in items do
		local tile = make("TextButton", { Name = item.name, Text = "", BackgroundColor3 = COLOR.card, BackgroundTransparency = COLOR.cardGlass, Position = UDim2.fromOffset((i - 1) % 4 * (INNER + 10) / 4, (i - 1) // 4 * (height + 10)), Size = UDim2.fromOffset((INNER - 30) / 4, height), Parent = grid },
			{ corner(12), edge() })
		obj.hits[item.name] = tile
		if not item.control then
			icon(item.icon, 24, color, UDim2.new(0, 28, 0.5, 0), tile)
			local label = text({ Text = item.name, FontFace = FONT.medium, TextSize = 17, Position = UDim2.fromOffset(50, 0), Size = UDim2.new(1, -56, 1, 0), Parent = tile })
			self:_press(tile, function() item.callback() end, COLOR.card)
			if item.label then
				self.ui:_alive(self.tab, function()
					local s = item.label()
					if label.Text ~= s then label.Text = s end
				end)
			end
			continue
		end
		local mark = icon(item.icon, 28, color, UDim2.fromOffset(28, 27), tile)
		local state = text({ Text = "", FontFace = FONT.bold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 17), Size = UDim2.fromOffset(60, 20), Parent = tile })
		local label = text({ Text = item.name, FontFace = FONT.bold, TextSize = 17, Position = UDim2.fromOffset(14, 51), Size = UDim2.new(1, -24, 0, 22), Parent = tile })
		local shown, over
		local function draw()
			local on = item.control.value
			shown = on
			state.Text = on and "On" or "Off"
			tween(tile, 0.18, { BackgroundColor3 = on and color or over and COLOR.raised or COLOR.card })
			for o, c in { [mark] = on and COLOR.ink or color, [label] = on and COLOR.ink or COLOR.text, [state] = on and COLOR.ink or COLOR.sub } do tween(o, 0.18, { TextColor3 = c }) end
		end
		self.ui:_target(tile, function() item.control:Set(not item.control.value) end).hover = function(on) over = on draw() end
		self.ui:_alive(self.tab, function() if shown ~= item.control.value then draw() end end)
	end
	return obj
end

function Section:Keybind(opt)
	local row = self:_row(opt, 130)
	local b = self:_button(row, pretty(opt.value), 124)
	local obj = { value = opt.value, hit = b }
	function obj:Set(v)
		obj.value = v
		b.Text = pretty(v)
		opt.callback(v)
	end
	function obj.draw() b.Text = pretty(obj.value) end
	self.ui:_target(b, function()
		local other = self.ui.capturing
		if other and other ~= obj then other.draw() end
		self.ui.capturing = obj
		b.Text = "Press a key"
	end, nil, 4)
	self.ui:_on(UIS.InputBegan, function(input)
		if self.ui.capturing ~= obj then return end
		local middle = opt.mouse and input.UserInputType == Enum.UserInputType.MouseButton3
		if not middle and input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		local key = input.KeyCode
		if key.Name:find("Shift") then return end -- repeats while held under Orchard, keep waiting
		task.defer(function() if self.ui.capturing == obj then self.ui.capturing = false end end)
		if middle then
			obj:Set("MouseButton3")
		elseif opt.none and key == Enum.KeyCode.Backspace then
			obj:Set("None")
		elseif key == Enum.KeyCode.Escape or key == Enum.KeyCode.Unknown then
			obj.draw()
		else
			obj:Set(key.Name)
		end
	end)
	return obj
end

function Section:Info(opt)
	local row, name = self:_row({ name = opt.name }, 190)
	local v = text({ Text = "", FontFace = FONT.bold, TextColor3 = self.tab.color, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(190, 20), Parent = row })
	local obj = {}
	function obj:Set(s)
		if v.Text == s then return end
		v.Text = s
		local room = math.clamp(long(s, 16) * (T.font[2] == "PressStart2P" and 1.45 or 1.2) + 8, 40, 230)
		v.Size, name.Size = UDim2.fromOffset(room, 20), UDim2.new(1, -(room + 40), 0, 21)
	end
	obj:Set(tostring(opt.value or ""))
	table.insert(self.ui.hooks, function()
		local s = v.Text
		v.Text = ""
		obj:Set(s)
	end)
	return obj
end

-- Text box. callback(text) runs on every change.
function Section:Input(opt)
	return self.ui:_field(self:_row({}, 0, 60), opt, UDim2.fromOffset(14, 10), UDim2.new(1, -28, 0, 40), "Clear", 64)
end

function UI:_field(parent, opt, position, size, wipe, side)
	local field = make("Frame", { Name = "Field", BackgroundColor3 = COLOR.base, Position = position, Size = size, Parent = parent }, { corner(8) })
	local stroke = make("UIStroke", { Color = COLOR.line, Parent = field })
	local box = make("TextBox", {
		Text = opt.value or "", PlaceholderText = opt.placeholder or "", PlaceholderColor3 = COLOR.sub, TextColor3 = COLOR.text, FontFace = FONT.medium, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, BackgroundTransparency = 1, ClipsDescendants = true,
		Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -(side + 16), 1, 0), Parent = field,
	})
	local clear = make("TextButton", {
		Name = "Clear", Text = wipe, FontFace = FONT.medium, TextSize = 14, TextColor3 = COLOR.sub, BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, side, 1, 0), Visible = box.Text ~= "", Parent = field,
	})
	local obj, quiet = { hit = field, box = box, clear = clear }, nil
	self:_on(box.Focused, function()
		self.typing = box
		tween(stroke, 0.12, { Color = self.current and self.current.color or COLOR.accent })
	end)
	self:_on(box.FocusLost, function(enter)
		if self.typing == box then self.typing = nil end
		tween(stroke, 0.12, { Color = COLOR.line })
		if enter and opt.enter then opt.enter() end
	end)
	-- Under Orchard key presses do not always reach a text box as letters. When a key changes nothing,
	-- the letter goes in from here. The first letter the box adds by itself turns this off.
	-- Change signals arrive late in this game, so own changes are told apart by their text.
	local own, native = box.Text, false
	local function put(v)
		own = v
		box.Text = v
		-- The box limits the cursor to its old text until the next frame.
		task.delay(0, function()
			if box:IsFocused() then box.CursorPosition = #box.Text + 1 end
		end)
	end
	self:_on(UIS.InputBegan, function(input)
		if native or input.UserInputType ~= Enum.UserInputType.Keyboard or not box:IsFocused() then return end
		local v = input.KeyCode.Value
		local char = (v >= 97 and v <= 122 or v >= 48 and v <= 57 or v == 32 or v == 39 or v == 45) and string.char(v) or nil
		if not char then return end
		task.delay(0.08, function()
			if not native and box:IsFocused() then put(box.Text .. char) end
		end)
	end)
	self:_on(box:GetPropertyChangedSignal("Text"), function()
		if box.Text ~= own and box:IsFocused() then
			-- Backspace always works by itself, so only added letters count.
			if #box.Text > #own then native = true end
			own = box.Text
		end
		clear.Visible = box.Text ~= ""
		if box.Text ~= quiet then opt.callback(box.Text) end
		quiet = nil
	end)
	self:_target(field, function() if not box:IsFocused() then box:CaptureFocus() end end)
	self:_target(clear, function() put("") end).shown = function() return clear.Visible end
	-- Changes the text without running the callback.
	function obj:Set(v)
		if box.Text == v then return end
		quiet = v
		put(v)
	end
	return obj
end

-- Picture with a title, two lines and a value on the right.
function Section:Card(opt)
	self:_wide()
	local row = self:_row({}, 0, 100)
	local hit = make("Frame", { BackgroundColor3 = COLOR.foam, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = row }, { corner(12) })
	local pic = make("ImageLabel", { BackgroundColor3 = COLOR.base, Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(74, 74), ScaleType = Enum.ScaleType.Fit, Parent = row }, { corner(12) })
	local title = text({ FontFace = FONT.bold, TextSize = 21, Text = "", Position = UDim2.fromOffset(104, 14), Size = UDim2.new(1, -300, 0, 26), Parent = row })
	local right = text({ FontFace = FONT.bold, TextSize = 17, Text = "", TextColor3 = self.tab.color, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 14), Size = UDim2.fromOffset(180, 26), Parent = row })
	local line1 = text({ Text = "", TextColor3 = COLOR.sub, Position = UDim2.fromOffset(104, 41), Size = UDim2.new(1, -120, 0, 20), Parent = row })
	local line2 = text({ Text = "", TextColor3 = COLOR.sub, Position = UDim2.fromOffset(104, 63), Size = UDim2.new(1, -120, 0, 20), Parent = row })
	if opt.callback then
		self.ui:_target(row, function() opt.callback() end).hover = function(on) tween(hit, 0.12, { BackgroundTransparency = on and 0.95 or 1 }) end
	end
	return { hit = row, Set = function(_, v)
		local function put(o, p, x) if o[p] ~= x then o[p] = x end end
		put(pic, "Image", v.image or "") put(title, "Text", v.title or "") set(title, "TextColor3", v.color and role(function()
			local h, s, b = v.color:ToHSV()
			return T.light and Color3.fromHSV(h, math.min(s * 1.3, 1), b * 0.55) or v.color
		end) or COLOR.text)
		put(line1, "Text", v.line1 or "") put(line2, "Text", v.line2 or "") put(right, "Text", v.right or "")
	end }
end

-- Clickable rows, two beside each other. Set takes { { value, left, right, color, on } }.
function Section:Picks(opt)
	self:_wide()
	local obj, rows, color = { rows = {} }, {}, self.tab.color
	local one = opt.max == 1
	local holder = self:_row({}, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	local grid = make("Frame", { Name = "Grid", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = holder }, {
		make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }),
		make("UIGridLayout", { CellSize = UDim2.new(one and 1 or 0.5, one and 0 or -3, 0, 38), CellPadding = UDim2.fromOffset(6, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i = 1, opt.max do
		local row = make("Frame", { Name = "Row", BackgroundColor3 = COLOR.raised, BackgroundTransparency = 1, LayoutOrder = i, Parent = grid }, { corner(9) })
		local r = {
			frame = row,
			dot = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0), Size = UDim2.fromOffset(10, 10), Parent = row }, { corner(5) }),
			left = text({ Text = "", FontFace = FONT.medium, Parent = row }),
			right = text({ TextSize = 15, Text = "", TextColor3 = COLOR.sub, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -11, 0, 0), Parent = row }),
		}
		rows[i], obj.rows[i] = r, r
		if not self.tab.hidden then table.insert(self.ui.index, { pick = r, obj = row, tab = self.tab, section = self.title }) end
		local t = self.ui:_target(row, function()
			if not r.value then return end
			row.BackgroundTransparency = 0
			tween(row, 0.4, { BackgroundTransparency = 0.5 })
			opt.callback(r.value)
		end)
		t.shown = function() return row.Visible and r.value ~= nil end
		t.hover = function(on) tween(row, 0.12, { BackgroundTransparency = on and 0.5 or 1 }) end
	end
	function obj:Set(list)
		for i, r in rows do
			local d = list[i]
			r.value = d and d.value
			local first = i == 1 and not d
			local show = d ~= nil or first
			if r.frame.Visible ~= show then r.frame.Visible = show end
			if not show and r.was == false then continue end
			r.was = show
			r.dot.Visible = d ~= nil
			local left, right = d and d.left or first and opt.empty or "", d and d.right or ""
			if r.left.Text ~= left then r.left.Text = left end
			if r.right.Text ~= right or not r.room then
				r.right.Text = right
				r.room = right == "" and 0 or math.min(long(right, 15) * 1.16 + 10, one and 400 or 190)
				r.right.Size = UDim2.new(0, r.room, 1, 0)
			end
			local from = d and 32 or 11
			r.left.Position, r.left.Size = UDim2.fromOffset(from, 0), UDim2.new(1, -(from + r.room + 14), 1, 0)
			set(r.left, "TextColor3", first and COLOR.sub or d and d.on and color or COLOR.text)
			if d then set(r.dot, "BackgroundColor3", d.color or COLOR.sub) end
		end
	end
	local last = {}
	local fill = obj.Set
	function obj:Set(list)
		last = list
		fill(obj, list)
	end
	obj:Set({})
	table.insert(self.ui.hooks, function()
		for _, r in rows do r.room, r.was = nil, nil end
		fill(obj, last)
	end)
	return obj
end

function Section:List(opt)
	local rows, data = {}, {}
	for i = 1, opt.max do
		local row = self:_row({}, 0, 40)
		row.Visible = i == 1
		rows[i] = {
			frame = row,
			left = text({ FontFace = FONT.medium, Text = i == 1 and opt.empty or "", TextColor3 = i == 1 and COLOR.sub or COLOR.text, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, i == 1 and -32 or -150, 1, 0), Parent = row }),
			right = text({ TextSize = 15, Text = "", TextColor3 = COLOR.sub, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0), Size = UDim2.new(0, 120, 1, 0), Parent = row }),
		}
	end
	return { Push = function(_, left, right)
		table.insert(data, 1, { left, right })
		data[opt.max + 1] = nil
		for i, d in data do
			rows[i].frame.Visible = true
			rows[i].left.Text, rows[i].right.Text = d[1], d[2]
			rows[i].left.Size = UDim2.new(1, -150, 1, 0)
			set(rows[i].left, "TextColor3", COLOR.text)
		end
	end }
end

-- Wrapped lines of text. Set takes a list of strings.
function Section:Notes(opt)
	self:_wide()
	local rows = {}
	for i = 1, opt.max do
		self.rows += 1
		local row = make("Frame", { Name = "Note", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = self.rows, Visible = false, Parent = self.card },
			{ make("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9) }) })
		make("Frame", { BackgroundColor3 = self.tab.color, Position = UDim2.fromOffset(17, 5), Size = UDim2.fromOffset(8, 8), Parent = row }, { corner(4) })
		local label = text({ TextSize = 17, Text = "", Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -54, 0, 0), TextYAlignment = Enum.TextYAlignment.Top, Parent = row })
		label.TextTruncate, label.TextWrapped, label.AutomaticSize = Enum.TextTruncate.None, true, Enum.AutomaticSize.Y
		rows[i] = { frame = row, label = label }
	end
	return { rows = rows, Set = function(_, list)
		for i, r in rows do
			local s = list[i]
			if r.label.Text ~= (s or "") then r.label.Text = s or "" end
			if r.frame.Visible ~= (s ~= nil) then r.frame.Visible = s ~= nil end
		end
	end }
end

-- One picture of the whole sea that you zoom with the wheel and drag with the mouse. North (-Z) is up.
--   regions   { name, label, above, shift, x, z, w, d }
--   sheet     { x, z, w, d } the world the overview picture shows, sheets[name] the same for the picture of a region
--   picture(name)  returns the image of a region, or of "World". It runs on its own thread, so it can download first
--   callback(r) a click on an island from far, spot(r, x, z) a click from close
-- obj:Layer(id, icon, color, list) shows markers, { x, z, label, from, go }. from = the zoom that shows them, go = what a click does.
-- obj:Chips({ { id, label, on, callback } }) puts switches for the layers under the map.
function Section:Map(opt)
	self:_wide()
	local ui, color, WIDTH, TALL = self.ui, self.tab.color, INNER, 470
	local X0, Z0, WW, DD = opt.sheet.x, opt.sheet.z, opt.sheet.w, opt.sheet.d
	local FIT = math.min(WIDTH / WW, TALL / DD)
	local NEAR, MOST = 0.3, 5 -- pixels per stud. From NEAR on a click picks an exact spot
	local obj = { hits = {}, layers = {}, s = FIT, x = X0 + WW / 2, z = Z0 + DD / 2 }

	self.rows += 1
	-- The island pictures end in this blue, so the sea keeps it in every theme.
	local SEA, EDGE, WHITE = Color3.fromRGB(12, 74, 112), Color3.fromRGB(8, 14, 34), Color3.new(1, 1, 1)
	local sea = make("Frame", { Name = "Map", BackgroundColor3 = SEA, ClipsDescendants = true, Size = UDim2.new(1, 0, 0, TALL), LayoutOrder = self.rows, Parent = self.card }, { corner(8) })
	local canvas = make("Frame", { Name = "World", BackgroundTransparency = 1, Parent = sea })
	obj.sea, obj.canvas = sea, canvas
	local function at(x, z) return UDim2.fromScale((x - X0) / WW, (z - Z0) / DD) end
	for i = math.ceil(X0 / 1000), (X0 + WW) // 1000 do
		make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.93, Position = at(i * 1000, Z0), Size = UDim2.new(0, 1, 1, 0), Parent = canvas })
	end
	for i = math.ceil(Z0 / 1000), (Z0 + DD) // 1000 do
		make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.93, Position = at(X0, i * 1000), Size = UDim2.new(1, 0, 0, 1), Parent = canvas })
	end

	-- Pictures load once, when they are first needed, and fade in.
	local pictures = {}
	local function show(name, box, z, after)
		if pictures[name] then return end
		pictures[name] = "loading"
		task.spawn(function()
			local ok, id = pcall(opt.picture, name)
			wake()
			if not ok or not id then
				-- Another try later, so a lost connection does not leave a hole.
				task.delay(10, function() pictures[name] = nil end)
				return
			end
			local pic = make("ImageLabel", { Name = name, Image = id, ImageTransparency = 0.98, BackgroundTransparency = 1, Position = at(box.x, box.z), Size = UDim2.fromScale(box.w / WW, box.d / DD), ZIndex = z, Parent = canvas })
			pictures[name] = pic
			local t0 = os.clock()
			-- The executor drops its rights at times, so a failed read just means another try.
			local function loaded()
				wake()
				return pic.IsLoaded
			end
			while os.clock() - t0 < 6 do
				local fine, done = pcall(loaded)
				if fine and done or not fine and os.clock() - t0 > 1 then break end
				task.wait()
			end
			wake()
			tween(pic, 0.25, { ImageTransparency = 0 }, Enum.EasingStyle.Quad)
			if after then after() end
		end)
	end

	for _, r in opt.regions do
		-- Plain land until the picture is there.
		r.land = make("Frame", { Name = r.name, AnchorPoint = Vector2.new(0.5, 0.5), Position = at(r.x, r.z), Size = UDim2.fromScale(r.w * 0.7 / WW, r.d * 0.7 / DD), BackgroundColor3 = COLOR.land, Parent = canvas },
			{ make("UICorner", { CornerRadius = UDim.new(0.42, 0) }) })
		local pin = make("Frame", { Name = "Pin", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = at(r.x, r.z), Size = UDim2.fromScale(r.w / WW, r.d / DD), ZIndex = 5, Parent = canvas })
		r.tag = text({ TextColor3 = WHITE, Text = r.label or r.name, TextSize = 14, FontFace = FONT.bold, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, r.above and 1 or 0),
			Position = UDim2.new(0.5, r.shift or 0, r.above and 0.08 or 0.92, 0), Size = UDim2.fromOffset(150, 17), Visible = r.label ~= nil, ZIndex = 6, Parent = pin })
		make("UIStroke", { Color = EDGE, Thickness = 2, Transparency = 0.25, Parent = r.tag })
		obj.hits[r.name] = pin
		table.insert(ui.index, { name = r.name, desc = "teleport to this island", obj = pin, tab = self.tab, section = self.title })
	end
	ui:_alive(self.tab, function()
		show("World", opt.sheet, 2, function()
			for _, r in opt.regions do r.land.Visible = false end
		end)
	end)

	-- Marks that keep their size while the map grows.
	local function dot(size, color, z)
		return make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = color, ZIndex = z, Parent = canvas }, { disc(), make("UIStroke", { Color = EDGE, Thickness = 2 }) })
	end
	function obj:Layer(id, sign, paint, list)
		local layer = obj.layers[id]
		if not layer then
			layer = { marks = {}, on = true }
			obj.layers[id] = layer
		end
		layer.list = list
		for i = 1, math.max(#list, #layer.marks) do
			local m, d = layer.marks[i], list[i]
			if d and not m then
				local box = dot(22, paint, 8)
				icon(sign, 14, COLOR.ink, UDim2.fromScale(0.5, 0.5), box).ZIndex = 8
				local tag = text({ TextColor3 = WHITE, TextSize = 13, FontFace = FONT.medium, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(170, 16), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8, Parent = box })
				make("UIStroke", { Color = EDGE, Thickness = 2, Transparency = 0.2, Parent = tag })
				m = { box = box, tag = tag }
				layer.marks[i] = m
			end
			m.data = d
			if d then
				m.box.Position = at(d.x, d.z)
				if m.tag.Text ~= d.label then m.tag.Text = d.label end
			end
		end
		obj.stale = true
	end
	function obj:ShowLayer(id, on)
		if obj.layers[id] then obj.layers[id].on = on end
		obj.stale = true
	end

	local you = dot(12, COLOR.accent, 10)
	local nose = make("Frame", { Name = "Nose", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 30), ZIndex = 9, Parent = you })
	make("Frame", { BackgroundColor3 = COLOR.accent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.18), Size = UDim2.fromOffset(7, 7), Rotation = 45, ZIndex = 9, Parent = nose }, { make("UIStroke", { Color = EDGE, Thickness = 1.5 }) })
	local ring = make("Frame", { Name = "Ring", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 9, Parent = you }, { disc() })
	local pulse = make("UIStroke", { Color = COLOR.accent, Thickness = 2, Parent = ring })
	local flag = dot(16, COLOR.foam, 11)
	flag.Visible = false
	icon("flag", 11, EDGE, UDim2.fromScale(0.5, 0.5), flag).ZIndex = 11

	-- Frame of the map: north, a scale and the buttons.
	local north = make("Frame", { Name = "North", BackgroundColor3 = COLOR.card, BackgroundTransparency = 0.15, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(34, 34), ZIndex = 14, Parent = sea }, { disc(), edge() })
	text({ Text = "N", FontFace = FONT.bold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 11), Size = UDim2.new(1, 0, 0, 18), ZIndex = 14, Parent = north })
	make("Frame", { BackgroundColor3 = COLOR.accent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(17, 8), Size = UDim2.fromOffset(6, 6), Rotation = 45, ZIndex = 14, Parent = north })
	local bar = make("Frame", { Name = "Scale", BackgroundColor3 = WHITE, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.fromOffset(100, 3), ZIndex = 14, Parent = sea }, { make("UIStroke", { Color = EDGE, Thickness = 1.5, Transparency = 0.3 }) })
	local barText = text({ TextColor3 = WHITE, TextSize = 13, FontFace = FONT.bold, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 0, -3), Size = UDim2.fromOffset(120, 16), ZIndex = 14, Parent = bar })
	make("UIStroke", { Color = EDGE, Thickness = 2, Transparency = 0.25, Parent = barText })

	-- The card beside the mouse.
	local card = make("Frame", { Name = "Card", BackgroundColor3 = COLOR.card, BackgroundTransparency = 0.05, Size = UDim2.fromOffset(200, 50), Visible = false, ZIndex = 20, Parent = sea }, { corner(9), edge() })
	local cardTitle = text({ TextSize = 16, FontFace = FONT.bold, Position = UDim2.fromOffset(11, 6), Size = UDim2.new(1, -20, 0, 19), ZIndex = 20, Parent = card })
	local cardLine = text({ TextSize = 14, TextColor3 = COLOR.sub, Position = UDim2.fromOffset(11, 26), Size = UDim2.new(1, -20, 0, 17), ZIndex = 20, Parent = card })

	-- Camera. Everything on the canvas moves with two properties, so a zoom costs next to nothing.
	local want, hold, fly, slide, last = FIT, nil, nil, nil, os.clock()
	local function here()
		local mx, my = ui.mouseAt()
		local p, sz = sea.AbsolutePosition, sea.AbsoluteSize
		return (mx - p.X) * WIDTH / sz.X, (my - GuiService:GetGuiInset().Y - p.Y) * TALL / sz.Y
	end
	local function toWorld(px, py) return obj.x + (px - WIDTH / 2) / obj.s, obj.z + (py - TALL / 2) / obj.s end
	local function toView(x, z) return WIDTH / 2 + (x - obj.x) * obj.s, TALL / 2 + (z - obj.z) * obj.s end
	obj.toWorld, obj.toView = toWorld, toView
	local function keep()
		local hw, hd = WIDTH / 2 / obj.s, TALL / 2 / obj.s
		obj.x = WW <= hw * 2 and X0 + WW / 2 or math.clamp(obj.x, X0 + hw, X0 + WW - hw)
		obj.z = DD <= hd * 2 and Z0 + DD / 2 or math.clamp(obj.z, Z0 + hd, Z0 + DD - hd)
	end
	local function regionAt(x, z, pad)
		local best, score
		for _, r in opt.regions do
			local dx, dz = math.abs(x - r.x) - r.w / 2, math.abs(z - r.z) - r.d / 2
			if dx < pad and dz < pad then
				local d = (x - r.x) ^ 2 + (z - r.z) ^ 2
				if not score or d < score then best, score = r, d end
			end
		end
		return best
	end

	-- Moves to a place. The zoom and the way there end together.
	function obj:Fly(x, z, s)
		fly, hold, slide = { t = 0, x = obj.x, z = obj.z, s = obj.s, x1 = x, z1 = z, s1 = math.clamp(s, FIT, MOST) }, nil, nil
		want = fly.s1
	end
	function obj:Zoom(r)
		if not r then return obj:Fly(X0 + WW / 2, Z0 + DD / 2, FIT) end
		obj:Fly(r.x, r.z, math.min(WIDTH / (r.w + 60), TALL / (r.d + 60)))
	end
	function obj:Wheel(dir, px, py)
		if not px then px, py = WIDTH / 2, TALL / 2 end
		fly, slide = nil, nil
		want = math.clamp(want * (dir > 0 and 1.45 or 1 / 1.45), FIT, MOST)
		local x, z = toWorld(px, py)
		hold = { x = x, z = z, px = px, py = py }
	end

	-- Pictures of the regions in view, the sharp ones only from close.
	local function pull()
		for _, r in opt.regions do
			local box = opt.sheets[r.name]
			if box and not pictures[r.name] and box.w * obj.s > 170 then
				local px, py = toView(box.x + box.w / 2, box.z + box.d / 2)
				if math.abs(px - WIDTH / 2) < (WIDTH + box.w * obj.s) / 2 and math.abs(py - TALL / 2) < (TALL + box.d * obj.s) / 2 then show(r.name, box, 3) end
			end
		end
	end

	local drawnAt
	local function draw()
		canvas.Position = UDim2.fromOffset(WIDTH / 2 - (obj.x - X0) * obj.s, TALL / 2 - (obj.z - Z0) * obj.s)
		canvas.Size = UDim2.fromOffset(WW * obj.s, DD * obj.s)
		pull()
		if drawnAt and math.abs(obj.s / drawnAt - 1) < 0.02 and not obj.stale then return end
		drawnAt, obj.stale = obj.s, false
		for _, r in opt.regions do
			local on = r.label ~= nil and obj.s < 1.2 or obj.s > 0.12 and obj.s < 1.2
			if r.tag.Visible ~= on then r.tag.Visible = on end
		end
		for _, layer in obj.layers do
			for _, m in layer.marks do
				local d = m.data
				local on = d ~= nil and layer.on and obj.s >= (d.from or 0)
				if m.box.Visible ~= on then m.box.Visible = on end
				local named = on and obj.s >= (d.named or 1)
				if m.tag.Visible ~= named then m.tag.Visible = named end
			end
		end
		for _, n in { 50, 100, 200, 500, 1000, 2000 } do
			if n * obj.s > 60 or n == 2000 then
				bar.Size = UDim2.fromOffset(n * obj.s, 3)
				barText.Text = n .. " studs"
				break
			end
		end
	end

	-- What the mouse is on: a marker first, then the island.
	local over, grab
	local lit
	local function look()
		local mark, region, x, z
		if over and not (grab and grab.moved) then
			local px, py = here()
			x, z = toWorld(px, py)
			local best = 15
			for _, layer in obj.layers do
				for _, m in layer.marks do
					if m.data and m.box.Visible then
						local mx, my = toView(m.data.x, m.data.z)
						local d = math.sqrt((mx - px) ^ 2 + (my - py) ^ 2)
						if d < best then best, mark = d, m.data end
					end
				end
			end
			region = regionAt(x, z, obj.s < NEAR and 8 / obj.s or 0)
			if mark or region then
				local you = obj.at
				local tx, tz = mark and mark.x or obj.s < NEAR and region.x or x, mark and mark.z or obj.s < NEAR and region.z or z
				local far = you and string.format("%d studs, ", math.sqrt((tx - you[1]) ^ 2 + (tz - you[2]) ^ 2)) or ""
				local a = mark and mark.label or region.name
				local b = far .. (mark and (mark.note or "click to go there") or obj.s < NEAR and "click for its dock" or "click to go here")
				if cardTitle.Text ~= a then cardTitle.Text = a end
				if cardLine.Text ~= b then
					cardLine.Text = b
					card.Size = UDim2.fromOffset(math.max(long(a, 16) * 1.25, long(b, 14) * 1.2) + 30, 50)
				end
				local w = card.Size.X.Offset
				card.Position = UDim2.fromOffset(px + 18 + w > WIDTH - 6 and px - w - 12 or px + 18, math.clamp(py + 14, 6, TALL - 56))
			end
		end
		card.Visible = mark ~= nil or region ~= nil
		if lit ~= region then
			if lit then tween(lit.tag, 0.12, { TextColor3 = COLOR.text }) end
			if region then tween(region.tag, 0.12, { TextColor3 = color }) end
			lit = region
		end
		obj.hover, obj.mark = region, mark
		if region then obj.last = region end
	end

	ui:_alive(self.tab, function(t)
		local now = os.clock()
		local dt = math.min(now - last, 0.1)
		last = now
		if fly then
			fly.t = math.min(fly.t + dt / 0.55, 1)
			local e = 1 - (1 - fly.t) ^ 3
			obj.s = fly.s * (fly.s1 / fly.s) ^ e
			-- Slides in step with the zoom, so the target grows straight out of its place.
			local a = fly.s1 / fly.s
			local w = math.abs(a - 1) < 0.02 and e or (1 / fly.s - 1 / obj.s) / (1 / fly.s - 1 / fly.s1)
			obj.x, obj.z = fly.x + (fly.x1 - fly.x) * w, fly.z + (fly.z1 - fly.z) * w
			if fly.t == 1 then fly = nil end
		elseif math.abs(want / obj.s - 1) > 0.001 then
			obj.s *= (want / obj.s) ^ (1 - math.exp(-dt * 13))
			if math.abs(want / obj.s - 1) <= 0.001 then obj.s = want end
			if hold then obj.x, obj.z = hold.x - (hold.px - WIDTH / 2) / obj.s, hold.z - (hold.py - TALL / 2) / obj.s end
		else
			hold = nil
		end
		if slide then
			obj.x -= slide[1] * dt / obj.s
			obj.z -= slide[2] * dt / obj.s
			local f = math.exp(-dt * 5)
			slide = math.abs(slide[1]) + math.abs(slide[2]) > 8 and { slide[1] * f, slide[2] * f } or nil
		end
		keep()
		if obj.stale or obj.s ~= obj.ds or obj.x ~= obj.dx or obj.z ~= obj.dz then
			obj.ds, obj.dx, obj.dz = obj.s, obj.x, obj.z
			draw()
		end
		local k = t * 0.7 % 1
		ring.Size, pulse.Transparency = UDim2.fromOffset(12 + k * 30, 12 + k * 30), 0.2 + k * 0.8
		look()
	end)

	-- A press that moves drags the map, one that does not is a click.
	local target = ui:_target(sea, function()
		local px, py = here()
		grab = { px = px, py = py, x = obj.x, z = obj.z, t = os.clock(), vx = 0, vy = 0, lx = px, ly = py }
		fly, slide, hold, want = nil, nil, nil, obj.s
	end, function()
		if not grab then return end
		local px, py = here()
		if math.abs(px - grab.px) + math.abs(py - grab.py) > 5 then grab.moved = true end
		if not grab.moved then return end
		local dt = math.max(os.clock() - grab.t, 1 / 240)
		grab.vx, grab.vy = grab.vx * 0.7 + (px - grab.lx) / dt * 0.3, grab.vy * 0.7 + (py - grab.ly) / dt * 0.3
		grab.lx, grab.ly, grab.t = px, py, os.clock()
		obj.x, obj.z = grab.x - (px - grab.px) / obj.s, grab.z - (py - grab.py) / obj.s
	end)
	target.release = function()
		local g = grab
		grab = nil
		if not g then return end
		if g.moved then
			slide = { g.vx, g.vy }
			return
		end
		look()
		if obj.mark then
			if obj.mark.go then obj.mark.go() else opt.spot(regionAt(obj.mark.x, obj.mark.z, 200) or obj.last, obj.mark.x, obj.mark.z) end
		elseif obj.hover then
			if obj.s < NEAR then return opt.callback(obj.hover) end
			local x, z = toWorld(g.px, g.py)
			opt.spot(obj.hover, x, z)
		end
	end
	local page, still = self.tab.page, nil
	target.hover = function(on)
		over = on
		still = on and page.CanvasPosition or nil
		page.ScrollingEnabled = not on -- the wheel belongs to the map while the mouse is on it
	end
	-- The executor drops that switch at times, so the page also gets put back.
	ui:_on(page:GetPropertyChangedSignal("CanvasPosition"), function()
		if over and still and page.CanvasPosition ~= still then page.CanvasPosition = still end
	end)
	ui:_on(UIS.InputChanged, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseWheel or not over or ui.current ~= self.tab or not ui.window.Visible then return end
		local dir = input.Position.Z
		obj:Wheel(dir, here())
	end)

	for i, b in { { "plus-large", function() obj:Wheel(1) end }, { "minus", function() obj:Wheel(-1) end },
		{ "person-standing", function() if obj.at then obj:Fly(obj.at[1], obj.at[2], math.max(obj.s, 0.8)) end end }, { "globe-simplified", function() obj:Zoom(nil) end } } do
		local key = make("Frame", { Name = "Key", BackgroundColor3 = COLOR.card, BackgroundTransparency = 0.1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12 - (4 - i) * 40), Size = UDim2.fromOffset(34, 34), ZIndex = 14, Parent = sea }, { corner(9), edge() })
		icon(b[1], 20, COLOR.text, UDim2.fromScale(0.5, 0.5), key).ZIndex = 14
		ui:_target(key, b[2]).hover = function(on) tween(key, 0.12, { BackgroundColor3 = on and COLOR.raised or COLOR.card }) end
	end

	-- Mark(x, z) pins one spot, Mark() removes it.
	function obj:Mark(x, z)
		flag.Visible = x ~= nil
		if x then flag.Position = at(math.clamp(x, X0, X0 + WW), math.clamp(z, Z0, Z0 + DD)) end
	end
	-- turn = degrees from north, clockwise
	function obj:You(x, z, turn)
		obj.at = { x, z }
		you.Position = at(math.clamp(x, X0, X0 + WW), math.clamp(z, Z0, Z0 + DD))
		nose.Rotation = turn or 0
	end

	local row = self:_row({}, 0, 52)
	local note = text({ Text = "", TextColor3 = COLOR.sub, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0), Size = UDim2.new(0, 250, 1, 0), Parent = row })
	function obj:Note(s) if note.Text ~= s then note.Text = s end end
	function obj:Chips(list)
		local x = 14
		for _, c in list do
			local w = #c[2] * 7.6 + 26
			local on = c[3]
			local chip = make("TextButton", { Name = "Chip", Text = c[2], FontFace = FONT.medium, TextSize = 15, TextColor3 = COLOR.sub, BackgroundColor3 = COLOR.raised, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(w, 32), Parent = row }, { corner(16) })
			local function paint()
				tween(chip, 0.12, { BackgroundColor3 = on and color or COLOR.raised, TextColor3 = on and COLOR.ink or COLOR.sub })
				obj:ShowLayer(c[1], on)
			end
			ui:_target(chip, function()
				on = not on
				paint()
				c[4](on)
			end, nil, 4)
			paint()
			x += w + 8
		end
	end
	return obj
end

-- Every public call works from any thread.
local function waking(fn)
	return function(...)
		wake()
		return fn(...)
	end
end
for _, class in { UI, Tab, Section } do
	for name, fn in table.clone(class) do
		if type(fn) == "function" and name:match("^%u") and name ~= "Covers" then
			if class == UI then
				class[name] = waking(fn)
			else
				class[name] = function(...)
					wake()
					local obj = fn(...)
					for k, f in table.clone(obj or {}) do
						if type(f) == "function" and type(k) == "string" and k:match("^%u") then obj[k] = waking(f) end
					end
					return obj
				end
			end
		end
	end
end

return UI
end)()

local conns = {}
local A = { cfg = cfg, alive = true, history = {}, logs = {}, shakePhases = {} }
G.FischAuto = A

local function log(...)
	local parts = table.pack(...)
	for i = 1, parts.n do parts[i] = tostring(parts[i]) end
	local line = table.concat(parts, " ")
	table.insert(A.logs, line)
	if #A.logs > 200 then table.remove(A.logs, 1) end
	if cfg.log then print("[fisch]", line) end
end

---------------------------------------------------------------- memory search

-- A full search takes about 0.5s, which freezes the game when done in one frame.
-- This spreads it out, so call it from a thread that is allowed to yield.
local BUDGET = 0.003
local function searchFunctions(name, accept)
	local list, from = getgc(), os.clock()
	for i, f in list do
		if type(f) == "function" and debug.info(f, "n") == name and islclosure(f) and accept(f) then return f end
		if i % 64 == 0 and os.clock() - from > BUDGET then
			RunService.Heartbeat:Wait()
			if not A.alive then return nil end
			from = os.clock()
		end
	end
	return nil
end

-- Natural play: everything the server times or counts gets its own random draw.
local dice = Random.new()
local function chance(percent) return dice:NextNumber(0, 100) < percent end
-- Mostly short waits with a few long ones, like a person.
local function pause(low, high) return low + (high - low) * dice:NextNumber() ^ 2 end

---------------------------------------------------------------- cast

-- values.state on the rod: 3 = ready, 4 = casting, 5 = bobber out, 6 = shaking, 7 to 9 = reeling
local READY, CASTING, SEARCHING = 3, 4, 5
-- The perfect window starts at 96 minus twice the bar's step. The step is at least 1.5, so 93 is always inside.
local PERFECT = 93
local STUCK = 12 -- seconds with the bobber out and no bite phase, normal is about 1
local CLICK = { UserInputType = Enum.UserInputType.MouseButton1, UserInputState = Enum.UserInputState.Begin, KeyCode = Enum.KeyCode.Unknown }
local castRod, castFn, castState
A.casts, A.recasts = 0, 0

local function heldRod()
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local values = tool and tool:FindFirstChild("values")
	local state = values and values:FindFirstChild("state")
	if state and tool:FindFirstChild("rodClient") then return tool, state end
	return nil
end

-- Each rod runs its own copy of the handler, so match on the tool it holds.
local function findCast(tool)
	if castRod == tool then return castFn ~= nil end
	castRod, castFn, castState = nil, nil, nil
	local st
	local f = searchFunctions("handleInput", function(f)
		local mine = false
		st = nil
		for _, u in debug.getupvalues(f) do
			if u == tool then mine = true end
			if type(u) == "table" and rawget(u, "power") ~= nil then st = u end
		end
		return mine and st ~= nil
	end)
	if not f then return false end
	castRod, castFn, castState = tool, f, st
	return true
end

local function click()
	task.spawn(function()
		local ok, e = pcall(castFn, CLICK, false, true)
		if not ok then log("cast handler error", e) end
	end)
end

-- Follows the flight of a bobber to the water it meets, so Instant cast lands where a normal cast does.
-- Water is terrain, a tagged part, or a fishing area in the open air.
-- Returns nil when the arc meets land, then the bobber flies by itself.
function A.landing(from, speed)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character, workspace.zones, workspace.active, workspace:FindFirstChild("Pets") }
	local last = from
	for i = 1, 100 do
		local s = i * 0.04
		local at = from + speed * s - Vector3.new(0, workspace.Gravity / 2 * s * s, 0)
		local hit = workspace:Raycast(last, at - last, params)
		if hit then
			if hit.Material == Enum.Material.Water or hit.Instance:HasTag("PartWater") then return hit.Position end
			if hit.Instance.CanCollide then return nil end
		elseif at.Y < last.Y then
			for _, z in workspace.zones.fishing:GetChildren() do
				if z:IsA("BasePart") then
					local top = z.Position.Y + z.Size.Y / 2
					if top < last.Y and top >= at.Y then
						local p = z.CFrame:PointToObjectSpace(at)
						if math.abs(p.X) < z.Size.X / 2 and math.abs(p.Z) < z.Size.Z / 2 and not workspace:Raycast(at, Vector3.new(0, -600, 0), params) then
							return Vector3.new(at.X, top - 6, at.Z)
						end
					end
				end
			end
		end
		last = at
	end
	return nil
end

-- Your body still turns while the game throws, so the bobber's own flight gives the direction.
-- Then this holds it in the water until the game starts the bite.
function A.sink(tool, state)
	local goal
	local t0 = os.clock()
	while A.alive and state.Value > READY and state.Value <= SEARCHING and os.clock() - t0 < 1.5 do
		local bobber = tool:FindFirstChild("bobber")
		if bobber and state.Value == SEARCHING then
			local speed = bobber.AssemblyLinearVelocity
			if not goal and (speed * Vector3.new(1, 0, 1)).Magnitude > 10 then
				goal = A.landing(bobber.Position, speed)
				if not goal then return end
			end
			if goal then
				bobber.CFrame = CFrame.new(goal)
				bobber.AssemblyLinearVelocity = Vector3.zero
			end
		end
		RunService.Heartbeat:Wait()
	end
end

local function doCast(state)
	local st, from = castState, os.clock()
	A.charging = true
	st.power = 0 -- the last cast leaves its value here
	-- The game's window never opens below 90, so 88 and less is always a normal cast. 74 still reaches the water.
	local aim = cfg.natural and not chance(cfg.perfectCast) and dice:NextNumber(74, 88) or PERFECT
	click()
	while A.alive and st.power < aim and os.clock() - from < 4 do
		if cfg.instant and st.power > 0 then
			st.power = 94 -- the meter adds up to 3 more, which stays in the perfect window
			break
		end
		if st.power == 0 and os.clock() - from > 1 then break end -- the game refused the click
		RunService.Heartbeat:Wait()
	end
	local power = st.power
	st.mb1down = false
	A.charging = false
	from = os.clock()
	while A.alive and state.Value <= READY and os.clock() - from < 2 do task.wait() end
	if state.Value > READY then
		A.casts += 1
		log(string.format("cast %d, power %.0f", A.casts, power))
		if cfg.instant and castRod then task.spawn(A.sink, castRod, state) end
		return true
	end
	log(string.format("cast refused, power %.0f", power))
	return false
end

-- After a catch the rod takes a moment to come up. This sends the next cast during that moment, so it arrives when the rod is ready.
-- The server turns it down when it is too soon, then the normal cast follows.
function A.quickCast(tool, state)
	local call = require(RS.packages.Net):RemoteFunction("FishingRod/Cast", -1)
	wake()
	A.charging = true
	local ok, yes = pcall(call.InvokeServer, call, dice:NextNumber(94, 97), true)
	A.charging = false
	wake()
	if not ok or not yes then
		A.tooSoon = (A.tooSoon or 0) + 1
		return false
	end
	local from = os.clock()
	while A.alive and state.Value <= READY and os.clock() - from < 1 do task.wait() end
	if state.Value <= READY then return false end
	A.casts += 1
	A.quickCasts = (A.quickCasts or 0) + 1
	log(string.format("cast %d, early", A.casts))
	task.spawn(A.sink, tool, state)
	return true
end

task.spawn(function()
	local readySince, outSince
	local extra = 0
	local before, tried = 0, false -- the rod's state a moment ago, one early cast for each catch
	while A.alive do
		-- Every frame right after a catch, so no time gets lost.
		task.wait(cfg.instant and before < 7 and 0.03 or not cfg.instant and 0.1 or nil)
		local tool, state = heldRod()
		A.noRod = tool == nil
		local now9 = state and state.Value or 0
		if now9 == 9 then tried = false end
		if cfg.instant and not cfg.natural and cfg.cast and cfg.castDelay == 0 and now9 == 2 and before == 9 and not tried and not (A.selling or A.putAway or A.travelling or A.hunting)
			and not workspace:GetAttribute("ClientCutsceneRunning") and not player:GetAttribute("BlockCast") and not tool:GetAttribute("BlockCast") and not player:GetAttribute("RodEquipInProgress") then
			local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if body and body.Health > 0 and body.MoveDirection.Magnitude < 0.1 and body:GetState() ~= Enum.HumanoidStateType.Swimming then
				tried = true
				local fine, why = pcall(A.quickCast, tool, state)
				if not fine then
					A.charging = false
					log("early cast: " .. tostring(why))
				end
				now9 = state.Value
			end
		end
		before = now9
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not (cfg.cast or A.forceCast) or A.selling or A.putAway or not tool or not hum or hum.Health <= 0 then
			readySince, outSince = nil, nil
			continue
		end
		local now = os.clock()
		if state.Value == READY then
			outSince = nil
			readySince = readySince or now
			local still = hum.MoveDirection.Magnitude < 0.1 and hum:GetState() ~= Enum.HumanoidStateType.Swimming
			if not still then
				readySince = now
			elseif now - readySince >= cfg.castDelay + (cfg.natural and extra or 0) then
				extra = pause(0.4, 2.5)
				local found = findCast(tool)
				-- The first search takes a moment, so check the rod is still held and ready.
				if found and (heldRod() ~= tool or state.Value ~= READY or not (cfg.cast or A.forceCast) or A.selling or A.putAway) then
					readySince = nil
					continue
				end
				if found and not castState.mb1down then
					if not doCast(state) then task.wait(1) end
				else
					task.wait(1)
				end
				readySince = nil
			end
		elseif state.Value == SEARCHING then
			readySince = nil
			outSince = outSince or now
			-- A bobber on land never gets a bite, so pull it back.
			if now - outSince > STUCK and findCast(tool) then
				A.recasts += 1
				log("no bite, pulling the bobber back")
				click()
				outSince = nil
				task.wait(1)
			end
		else
			readySince, outSince = nil, nil
		end
	end
end)

---------------------------------------------------------------- shake

local VIM = game:GetService("VirtualInputManager")
local shakeGui, shakeButton, shakeStart, shakeFn, shakeOrigin, shakeKeyAt
local shakeAt, shakeNext = 0, 0

-- getconnections and firesignal do not reach the button, so its handler gets called directly.
-- The game passes that handler to Trove:Connect when the popup opens, and this keeps a copy.
local ShakeTrove = require(RS.client.legacyControllers.LureShakeController).Trove
local troveConnect = ShakeTrove.Connect
local seenShake
local function watchConnect(self, signal, fn, ...)
	if type(fn) == "function" and debug.info(fn, "n") == "onShake" then seenShake = fn end
	return troveConnect(self, signal, fn, ...)
end
rawset(ShakeTrove, "Connect", watchConnect)

local function ownsButton(f, button)
	for _, u in debug.getupvalues(f) do
		if u == button then return true end
	end
	return false
end

-- Covers a popup that was open before the script loaded.
local shakeSearching = false
local function searchHandler(gui, button)
	shakeSearching = true
	task.spawn(function()
		local ok, f = pcall(searchFunctions, "onShake", function(f) return ownsButton(f, button) end)
		shakeSearching = false
		if shakeGui ~= gui then return end
		if ok and f then
			shakeFn = f
		else
			log("shake handler not found, using Return key", ok and "" or f)
		end
	end)
end

local function sendReturn(down)
	for _ = 1, 6 do
		wake()
		if pcall(VIM.SendKeyEvent, VIM, down, Enum.KeyCode.Return, false, game) then return true end
		task.wait()
	end
	return false
end

local function pressKey()
	task.spawn(function()
		if not sendReturn(true) then return end
		task.wait(0.03)
		sendReturn(false)
	end)
end
A.pressKey = pressKey

local function trackShake(gui)
	if gui.Name ~= "shakeui" or not gui:IsA("ScreenGui") then return end
	shakeGui, shakeButton, shakeStart = gui, nil, os.clock()
	shakeFn, shakeOrigin, shakeKeyAt = nil, nil, 0
	A.shakeMoved, A.shakeMethod = false, nil
	shakeNext = os.clock() + pause(0.25, 0.6) -- time to notice the popup
end

local playerGui = player:WaitForChild("PlayerGui")
for _, d in playerGui:GetDescendants() do trackShake(d) end
table.insert(conns, playerGui.DescendantAdded:Connect(trackShake))

table.insert(conns, RunService.Heartbeat:Connect(function()
	wake()
	if not shakeGui then return end
	if not shakeGui:IsDescendantOf(playerGui) then
		A.lastShake = os.clock() - shakeStart
		table.insert(A.shakePhases, A.lastShake)
		log(string.format("shake phase %.2fs, method %s, button moved %s", A.lastShake, tostring(A.shakeMethod), tostring(A.shakeMoved)))
		shakeGui, shakeButton, shakeFn = nil, nil, nil
		return
	end
	if not (cfg.shake or A.hunting) or not shakeGui.Enabled then return end
	if not shakeButton then
		shakeButton = shakeGui:FindFirstChildWhichIsA("GuiButton", true)
		if not shakeButton then return end
		shakeOrigin = shakeButton.Position
		if seenShake and ownsButton(seenShake, shakeButton) then
			shakeFn = seenShake
		else
			A.searches = (A.searches or 0) + 1
			searchHandler(shakeGui, shakeButton)
		end
	end
	if shakeButton.Position ~= shakeOrigin then A.shakeMoved = true end
	if shakeSearching then return end
	if cfg.natural then
		if os.clock() < shakeNext then return end
		shakeNext = os.clock() + math.max(1 / cfg.shakeRate, 0.26) * dice:NextNumber(1, 1.6)
	elseif cfg.shakeRate < 4 then
		if os.clock() - shakeAt < 1 / cfg.shakeRate then return end
		shakeAt = os.clock()
	end
	if shakeFn then
		A.shakeMethod = "handler"
		local ok, e = pcall(shakeFn)
		if not ok then
			log("shake handler error, using Return key", e)
			shakeFn = nil
		end
	elseif os.clock() - shakeKeyAt > 0.27 then
		A.shakeMethod = "key"
		shakeKeyAt = os.clock()
		pressKey()
	end
end))

---------------------------------------------------------------- reel

local function smoothDamp(cur, target, vel, smooth, dt)
	smooth = math.max(1e-4, smooth)
	local omega = 2 / smooth
	local x = omega * dt
	local e = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
	local change = cur - target
	local temp = (vel + omega * change) * dt
	return target + (change + temp) * e, (vel - omega * temp) * e
end

local STEP, STEPS = 1 / 30, 36
-- Each plan is {first switch step, second switch step}.
local PLANS = {}
for _, a in { 1, 2, 3, 5, 7, 10, 14, 19, 26 } do
	for _, b in { 3, 7, 12, 20, 36 } do
		table.insert(PLANS, { a, a + b })
	end
end

local function rollout(r, rod, path, first, s1, s2, limit, hits, free, flee, pulls)
	local half = r.barSize / 2
	local lo, hi = r.minBarPosition + half, r.maxBarPosition - half
	local pos, vel, acc = r.barPosition, rod.CurrentVelocity, rod.CurrentAcceleration
	local top = r.barMoveSpeed * math.clamp(r.accel, -1, 1) * 1.5
	local smooth = 0.85 / math.sqrt(math.max(math.abs(r.accel), 1e-6))
	local legacy, bounce = rod.SimulateLegacyPhysics, rod.BarElasticity
	local dir, cost = rod.CurrentInputDirection, 0
	for i = 1, STEPS do
		local want = (i <= s1 or i > s2) and first or -first
		if want ~= dir then
			dir = want
			if legacy then acc = 0 end
		end
		local target = dir * top
		if (pos <= lo and target < 0) or (pos >= hi and target > 0) then target = 0 end
		if pulls then
			for _, w in pulls do
				if i * STEP <= w[2] then
					local gap = w[1] - pos
					vel += math.sign(gap) * (1 - math.abs(gap)) * w[3] * STEP
				end
			end
		end
		vel, acc = smoothDamp(vel, target, acc, smooth, STEP)
		pos = pos + vel * STEP
		if pos <= lo then
			pos = lo
			if vel < 0 then vel = -vel * bounce end
		elseif pos >= hi then
			pos = hi
			if vel > 0 then vel = -vel * bounce end
		end
		local err = math.abs(path[i] - pos)
		if flee then
			if err < half + 0.03 then cost = cost + 1.2 end
		elseif free then
			cost = cost + err * err * 0.1
		else
			cost = cost + err * err * 0.5
			local out = err - half * 0.85
			if out > 0 then cost = cost + (1 + out * 6) * (1.4 - i / STEPS) end
		end
		local here = hits and hits[i]
		if here then
			for _, h in here do
				local inside
				if h[3] then inside = pos >= h[1] and pos < h[2] else inside = pos + half > h[1] and pos - half < h[2] end
				if inside ~= h[4] then cost = cost + h[5] end
			end
		end
		if cost >= limit then return cost end
	end
	return cost
end

-- Predicts the fish position for the next STEPS steps, future jumps included.
local function fishPath(r)
	local fish = r.core.fish
	local path = table.create(STEPS)
	local p, v = r.fishPosition, fish.CurrentVelocity
	if fish.Disabled or fish.MovementPaused or tick() < r.frozenUntil then
		for i = 1, STEPS do path[i] = p end
		return path
	end
	local target, moveTime, maxSpeed = fish.CurrentTarget, fish.CurrentMoveTime, fish.CurrentMaxSpeed
	local behavior = fish.MovementBehavior
	local rng, nextMove
	if fish.MovementBehaviorEnabled and behavior and behavior.Name == "Default" then
		rng, nextMove = fish.random:Clone(), behavior.NextMovement
	end
	local res = math.max(r.resilience, 20) / 100
	local span = math.max(res, 0.8) * 0.8
	local dt = STEP / r.movementfactor
	for i = 1, STEPS do
		if rng then
			nextMove = nextMove - dt
			if nextMove <= 0 then
				local a = math.max(r.minFishPosition, p - span / 2)
				local b = math.min(r.maxFishPosition, p + span / 2)
				local room = r.maxFishPosition - r.minBarPosition
				if b - a < span and b - a < room then
					if room <= span then
						a, b = r.minFishPosition, r.maxFishPosition
					else
						local extra = span - (b - a)
						if r.minFishPosition + room / 2 < p then
							b = math.min(r.maxFishPosition, b + extra)
						else
							a = math.max(r.minFishPosition, a - extra)
						end
					end
				end
				target = rng:NextNumber(a, b)
				moveTime = rng:NextNumber(res * 1.3, res * 3.5) * r.movementfactor
				v = (target - p) / res
				nextMove = nextMove + rng:NextNumber(res * 2, res * 2.5) / r.moveIntervalFactor
			end
		end
		p, v = TweenService:SmoothDamp(p, target, v, moveTime, maxSpeed, dt)
		p = math.clamp(p, 0, 1)
		path[i] = p
	end
	return path
end

-- Boss attacks and falling prizes. Each one lands at a known place on the bar after a known time.
-- The game draws every place from its own seeded dice, so a copy of the dice tells the place at the warning.
-- An area is a range on the bar with a time window, in the reel's own clock, which runs faster with the reel speed.
-- cost is in progress points. center areas look at the middle of your bar, the others at its edges.
A.bossAreas = {}
do
	local W = A.bossAreas
	W.CENTER = table.create(STEPS, 0.5)

	function W.add(rec, name, lo, hi, after, waits, cost, more)
		local z = more or {}
		z.name, z.lo, z.hi, z.cost = name, lo, hi, cost
		z.from = rec.now + (z.starts or after) - 0.03
		-- Each wait in the game's code ends on a frame, so a chain of them lands a few frames late.
		z.to = rec.now + after + 0.04 + waits * rec.dt
		table.insert(rec.zones, z)
		return z
	end
	local add = W.add

	function W.inside(z, pos, half)
		if z.center then return pos >= z.lo and pos < z.hi end
		return pos + half > z.lo and pos - half < z.hi
	end

	-- What each step of the next stretch holds, or nil when nothing is coming.
	function W.ahead(r, rec)
		local zones, now = rec.zones, rec.now
		for i = #zones, 1, -1 do
			local z = zones[i]
			if now >= z.from and now <= z.to and W.inside(z, r.barPosition, r.barSize / 2) then z.touched = true end
			if now > z.to then
				table.remove(zones, i)
				if not z.rate then
					local k = z.good and (z.touched and "caught" or "missed") or (z.touched and "hit" or "dodged")
					rec[k] = (rec[k] or 0) + 1
				end
			end
		end
		if #zones == 0 then return end
		-- A second off the fish costs the planner about 36, and costs you this many points of progress.
		local swing = 12 * math.max(r.progressefficiency, 0) * math.max(r.trueprogressefficiency, 0.01) + 12 * r.progressLossMultiplier
		local worth = 1.5 * 36 / math.max(swing, 1) * math.clamp(r.trueprogressefficiency, 0.3, 3)
		local hits, any = {}, false
		for _, z in zones do
			local each = z.rate and z.rate * worth * STEP or z.cost * worth / math.clamp((z.to - z.from) / STEP, 1, 4)
			-- A little room to spare on both sides.
			local pad = z.pad or z.center and 0 or z.good and -0.012 or 0.012
			for i = math.max(1, math.ceil((z.from - now) / STEP)), math.min(STEPS, math.ceil((z.to - now) / STEP)) do
				hits[i] = hits[i] or {}
				table.insert(hits[i], { z.lo - pad, z.hi + pad, z.center, z.good or false, each })
				any = true
			end
		end
		return any and hits or nil
	end

	-- Runs before() with the attack's own arguments each time the boss starts it.
	local function on(p, name, before)
		p[name] = nil
		local real = p[name]
		if not real then return end
		p[name] = function(self, ...)
			if A.alive then
				local ok, e = pcall(before, ...)
				if not ok then log("boss area " .. name .. ": " .. tostring(e)) end
			end
			return real(self, ...)
		end
	end

	local BOSS = {}
	W.bosses = BOSS

	-- Wyvern, Hollyfrost Serpent, Ancient Hammerhead. The place is on the warning it draws.
	function BOSS.WyvernBehavior(p, r, rec)
		local c = p.config
		p.Attack = nil
		local real = p.Attack
		p.Attack = function(self)
			if not A.alive then return real(self) end
			local seen = {}
			for _, w in self.container:GetChildren() do seen[w] = true end
			task.spawn(real, self)
			for _, w in self.container:GetChildren() do
				if not seen[w] then
					local x, half = w.Position.X.Scale, c.AttackWidth * 0.325
					add(rec, "strike", x - half, x + half, c.WarningTime + 0.3, 5, r.progress * c.ProgressReduce + 8 + 12 * (1 - c.ControlReduce) + 4 * (c.ImpulseStrength or 0))
				end
			end
		end
	end

	-- The serpent's presents are good areas.
	function BOSS.HollyfrostSerpentBehavior(p, _, rec)
		local c = p.config
		on(p, "StartGiftDrop", function()
			local rng = p.giftRandom:Clone()
			for i = 1, rng:NextInteger(c.GiftCountMin, c.GiftCountMax) do
				local roll, sum, gift = rng:NextNumber(0, 100), 0, nil
				for _, g in c.PossibleGifts do
					if sum < roll and roll <= sum + g.SpawnChance then gift = g end
					sum += g.SpawnChance
				end
				local x = rng:NextNumber(0.1, 0.9)
				if gift then add(rec, "gift", x - 0.05, x + 0.05, 0.5 + (i - 1) * 0.1 + c.GiftDropTime, i + 1, gift.Progress, { good = true }) end
			end
		end)
	end

	function BOSS.PermafrostHydraBehavior(p, r, rec)
		local c = p.config
		on(p, "AttackMid", function()
			if p.cdMid > 0 then return end
			local half = c.Mid_AttackSize / 2
			local x = (p.breathActive or p.roarActive) and p.randomMid:Clone():NextNumber(half, 1 - half) or math.clamp(r.barPosition, half, 1 - half)
			add(rec, "bite", x - half, x + half, 0.73, 1, c.Mid_ProgressLoss + 15)
		end)
	end

	function BOSS.KrampusNaughtyMeter(p, r, rec)
		local half = p.config.AttackWidth / 2
		on(p, "TriggerAttack", function()
			local x = math.clamp(r.fishPosition, half, 1 - half)
			add(rec, "chains", x - half, x + half, p.config.WarnTime, 1, 35)
		end)
	end

	function BOSS.GreatTurkeyBehavior(p, r, rec)
		local c = p.config
		on(p, "Peck", function(_, warn)
			local x = math.clamp(r.barPosition + p.random:Clone():NextNumber(-0.4, 0.4) * math.max(r.barSize, 0.04), 0.06, 0.94)
			add(rec, "peck", x, x, math.max(warn, 0.4) + 0.2, 3, c.ProgressLoss + c.DodgeProgress + 4)
		end)
	end

	function BOSS.NorthstarShiningStars(p, _, rec)
		local c = p.config
		if not c.IsEvil then return end
		on(p, "CreateStar", function(_, x, _, gold)
			local v = gold and c.GoldProgressPerStar or c.ProgressPerStar or 0
			add(rec, "star", x - c.StarSize / 2, x + c.StarSize / 2, c.FallTime, 1, math.abs(v), { good = v > 0 })
		end)
	end

	-- The dark slashes hit one half. The fish sits still on your bar meanwhile, so only the slashes count.
	function BOSS.SkolopendraBehavior(p, _, rec)
		on(p, "RunSlash", function()
			local right = p.random:Clone():NextInteger(0, 1) == 1
			local speed = player:GetAttribute("MinigameSpeedMulti") or 1
			add(rec, "slash", right and 0.6 or -9, right and 9 or 0.4, p.config.SlashWarnTime * speed, 2, 25)
		end)
		return function() rec.free = p.darknessFullyActive end
	end

	-- Whirlpools shrink the bar and fill the danger meter, and a full meter loses the fish.
	-- Progress fills the meter too. Losing a little progress empties it 8 times as fast, so the bar steps off for a moment.
	-- Each whirlpool also drags the bar toward itself, and the planner counts that drag in.
	function BOSS.VeiledCharybdisBehavior(p, r, rec)
		local half = p.config.WhirlpoolSize / 2
		return function()
			for i = #rec.zones, 1, -1 do
				if rec.zones[i].name == "whirlpool" then table.remove(rec.zones, i) end
			end
			rec.pulls = nil
			for _, w in p.whirpools or {} do
				rec.pulls = rec.pulls or {}
				table.insert(rec.pulls, { w.position, w.lifetime, p.config.WhirlpoolPullPower or 0 })
				add(rec, "whirlpool", w.position - half, w.position + half, w.lifetime, 0, 0, { rate = 12, starts = 0 })
			end
			local danger = p.veiledActive and p.currentDanger or 0
			if danger >= 65 and r.progress > 18 then
				rec.flee = true
			elseif danger <= 25 or r.progress < 11 then
				rec.flee = false
			end
		end
	end

	-- Fireballs you catch speed up the reel and fill the overload meter. A full meter loses the fish, a missed ball cools it.
	function BOSS.FlameslasherBehavior(p, r, rec)
		local c, half = p.config, p.config.FireballSize / 2
		local slashes, balls = false, {}
		r.OnSlash:Connect(function() slashes = true end)
		on(p, "SpawnFireball", function()
			table.insert(balls, add(rec, "fireball", r.fishPosition - half, r.fishPosition + half, c.FireballFallTime, 1, 8))
		end)
		return function()
			local load, limit = p.currentOverload, slashes and 40 or 62
			while balls[1] and balls[1].to < rec.now do table.remove(balls, 1) end
			for _, z in balls do
				z.good = load + c.FireballHitOverload <= limit
				z.cost = z.good and 8 or load + c.FireballHitOverload > 85 and 80 or 12
				load = math.max(load + (z.good and c.FireballHitOverload or c.FireballMissOverload), 0)
			end
		end
	end

	-- Abaia bites a bar that stays in one place.
	function BOSS.AbaiaBehavior(p, _, rec)
		local c, last = p.config, nil
		return function()
			if last then
				local at = table.find(rec.zones, last)
				if at then table.remove(rec.zones, at) end
				last = nil
			end
			if p.campAnchor and p.campTimer > c.BiteCampTime - 1.2 then
				last = add(rec, "camp", p.campAnchor - c.BiteCampRange, p.campAnchor + c.BiteCampRange, c.BiteCampTime - p.campTimer, 0, 10, { center = true, rate = 60 })
			end
		end
	end

	-- The five god fights share their shape. In the real ones there is no fish to hold, only attacks to survive.
	local function god(p, _, rec)
		if p.config.IsGodFight then
			rec.free, rec.speed = true, 1 -- the fight lasts a fixed time, so a faster reel only brings more attacks
			A.setSpeed(1)
		end
	end
	local function live(p, r) return r.active and p.fightActive end
	-- Spears and tridents fall past the bar, and hit while they cross it.
	local function falling(p, r, rec, name, x, warn, fall, damage)
		if not live(p, r) then return end
		local y = r.reel_bar.Position.Y.Scale
		fall *= p:GetPhaseSpeedMult()
		local first = warn + fall * math.sqrt(math.clamp((y - 0.038) / (y + 0.45), 0, 1))
		add(rec, name, x - 0.02, x + 0.02, warn + fall * math.sqrt(math.clamp((y + 0.17) / (y + 0.45), 0, 1)), 2, damage + 3, { starts = first })
	end
	local function aimed(p, r, lo, hi)
		local rng = p.random:Clone()
		if rng:NextNumber(0, 1) < 0.5 then return math.clamp(r.barPosition + rng:NextNumber(-0.15, 0.15), lo, hi) end
		return rng:NextNumber(lo, hi)
	end

	function BOSS.BellonaGodFight(p, r, rec)
		local c = p.config
		god(p, r, rec)
		on(p, "SpawnSpear", function(x) falling(p, r, rec, "spear", x, c.SpearWarningTime or 0.6, c.SpearFallTime or 1.2, c.SpearDamage) end)
		on(p, "SpawnArrow", function(left, x)
			if not live(p, r) then return end
			local flight, zero = (c.ArrowArcTime or 0.8) * p:GetPhaseSpeedMult(), p:BarToScreenX(0)
			local from = ((left and -0.05 or 1.05) - zero) / math.max(p:BarToScreenX(1) - zero, 0.01)
			local tail = x + (from - x) * 0.056
			add(rec, "arrow", math.min(x, tail) - 0.015, math.max(x, tail) + 0.015, flight, 1, c.ArrowDamage + 1, { starts = flight * 0.94 })
		end)
		on(p, "SpawnSword", function(x)
			if not live(p, r) then return end
			local half = (c.SwordWidth or 0.3) / 2
			add(rec, "sword", x - half, x + half, (c.SwordWindupTime or 1) * p:GetPhaseSpeedMult() + (c.SwordSlashTime or 0.15), 2, c.SwordDamage + 3)
		end)
	end

	function BOSS.HadesGodFight(p, r, rec)
		local c = p.config
		god(p, r, rec)
		on(p, "SpawnBeam", function(x) add(rec, "beam", x - c.BeamWidth / 2, x + c.BeamWidth / 2, c.BeamWarnTime, 4, c.BeamDamage + 3) end)
	end

	function BOSS.PoseidonGodFight(p, r, rec)
		local c = p.config
		god(p, r, rec)
		on(p, "SpawnTrident", function(x) falling(p, r, rec, "trident", x, c.TridentWarningTime or 0.6, c.TridentFallTime or 1.2, c.TridentDamage) end)
		local function wave(lo, hi, cost)
			local after = (c.WaveWarningTime or 1.2) * p:GetPhaseSpeedMult() + 0.25
			local stays = 1.5 * (player:GetAttribute("MinigameSpeedMulti") or 1)
			add(rec, "wave", lo, hi, after, 2, cost, { center = true })
			add(rec, "wave", lo, hi, after + stays, 2, 0, { center = true, rate = 10, starts = after })
		end
		on(p, "SpawnWave", function(left)
			if live(p, r) then wave(left and -9 or 0.48, left and 0.52 or 9, c.WaveDamage + 10) end
		end)
		on(p, "SpawnDoubleWave", function()
			if not live(p, r) then return end
			wave(-9, 0.42, (c.WaveDamage or 20) * 1.5 + 10)
			wave(0.58, 9, (c.WaveDamage or 20) * 1.5 + 10)
		end)
		on(p, "SpawnWhirlpool", function(x)
			if not live(p, r) then return end
			local rng = p.random:Clone()
			rng:NextNumber() rng:NextNumber() rng:NextNumber() rng:NextNumber() rng:NextNumber()
			local moves = rng:NextNumber(0, 1) < 0.3
			rng:NextNumber()
			if moves then
				local far = rng:NextNumber(0.1, 0.25)
				x = math.clamp(x + (rng:NextNumber(0, 1) > 0.5 and far or -far), 0.08, 0.92)
			end
			local half = (c.WhirlpoolSize or 0.1) / 2
			add(rec, "whirl", x - half, x + half, (c.WhirlpoolSpiralTime or 2) * p:GetPhaseSpeedMult(), 1, (c.WhirlpoolDamage or 20) + 3)
		end)
	end

	function BOSS.ZeusGodFight(p, r, rec)
		local c = p.config
		god(p, r, rec)
		on(p, "SpawnSmite", function(x)
			if not live(p, r) then return end
			local half = (c.SmiteWidth or 0.35) / 2
			add(rec, "smite", x - half, x + half, (c.SmiteWindupTime or 1.2) * p:GetPhaseSpeedMult(), 1, c.SmiteDamage + 3)
		end)
		on(p, "OrbAttack", function(orb)
			if orb.attacking then return end
			local x = aimed(p, r, 0.1, 0.9)
			add(rec, "orb", x - 0.025, x + 0.025, (c.OrbWarningTime or 0.5) + (c.OrbDashTime or 0.15), 3, c.OrbDamage + 3)
		end)
	end

	function BOSS.ApolloGodFight(p, r, rec)
		local c = p.config
		god(p, r, rec)
		on(p, "SpawnSunRay", function(x) add(rec, "ray", x - c.RayWidth / 2, x + c.RayWidth / 2, c.RayFocusTime, 1, c.RayDamage + 3) end)
		on(p, "SpawnHarpString", function(x) add(rec, "string", x - c.StringWidth, x + c.StringWidth, c.StringWarnTime, 1, c.StringDamage + 3) end)
	end

	-- The Black Fairy's knife sweeps over four holes. The middle one drops the sword, the others give a little progress.
	local HOLES = { 0.248, 0.368, 0.5, 0.63 }
	local OTHERS = { 1, 2, 4 }
	function BOSS.BlackFairyJudgmentClient(p, r, rec)
		local c, aim, way = p.config, nil, nil
		return function()
			if not p.checking or p.pressed then aim = nil return end
			local check = r.reel_bar:FindFirstChild("skillcheck")
			local x = check and check.Indicator.Position.X.Scale
			if not x then return end
			if not aim then
				way = x < 0.5 and 1 or -1
				aim = cfg.natural and not chance(cfg.perfectCatch) and OTHERS[dice:NextInteger(1, 3)] or 3
			end
			-- A slow frame skips a hole. The next one still counts.
			while HOLES[aim] and (x - HOLES[aim]) * way > (aim == 3 and c.PerfectWindow or c.HoleWindow) do aim += way end
			if not HOLES[aim] then return end
			if math.abs(x - HOLES[aim]) <= (aim == 3 and c.PerfectWindow or c.HoleWindow) * 0.95 then
				p.pressed = true
				local k = aim == 3 and "swords" or "holes"
				rec[k] = (rec[k] or 0) + 1
			end
		end
	end

	-- Pinion's Aria drops notes on the bar. The game sets the landing spot and the fall time when a note appears, so the planner knows both.
	-- A note counts when it touches your bar as it lands. A miss takes a tenth of your progress and shrinks the bar, so notes go before the fish.
	-- After 7 notes in a row the fish follows your bar, and then only the notes matter.
	BOSS["Pinion's Aria"] = function(_, r, rec)
		local tweens = r.logicTweens
		local create = tweens.Create
		tweens.Create = function(self, target, info, goal, ...)
			if A.alive and typeof(target) == "Instance" and type(goal) == "table" and typeof(goal.Position) == "UDim2" and target.Parent and target.Parent.Name == "noteContainer" then
				local x, half = goal.Position.X.Scale, target.Size.X.Scale * 0.425
				-- The bar gets there a little early and stays a little late, since a note lands on whichever frame comes next.
				W.add(rec, "note", x - half, x + half, info.Time + 0.04, 2, 100, { good = true, pad = -0.03, starts = info.Time - 0.07 })
			end
			return create(self, target, info, goal, ...)
		end
		-- Accessories, companions and enchants that slash break the streak and the perfect, the same as a missed note.
		r.OnSlash:Connect(function(_, source)
			rec.slashes = (rec.slashes or 0) + 1
			source = tostring(source or "Something you wear")
			if not A.alive or r.mock or A.slashTold == source then return end
			A.slashTold = source
			A.notify("Take off " .. source .. " with this rod. Each slash counts as a missed note")
		end)
		return function()
			local behavior = r.core.fish.MovementBehavior
			local follows = behavior ~= nil and behavior.Name == "Follow"
			if follows or rec.follows then rec.free = follows or nil end
			rec.follows = follows
		end
	end

	-- The Bloop's meter drains while your progress climbs. An empty meter takes 40% of your progress and holds the rod for 3 seconds.
	-- Progress that stands still for a moment refills it, so the bar steps off the fish when the meter runs low.
	-- Close to the end it stays on, because the fish is caught before the meter is empty.
	function BOSS.BloopBehavior(p, r, rec)
		return function()
			if not p.recentProgressChanges then return end
			local list, sum = p.recentProgressChanges, r.progress - p.lastProgress
			for i = math.max(1, #list - 8), #list do sum += list[i] end
			local rate = 12 * r.progressefficiency * r.trueprogressefficiency * math.max(r.resilience, 20) / 100 * 2.25
			local moves = p.targetCharge / 12.5 / math.min(1, math.max(2 * rate, 0.05)) + 6
			if not rec.flee then
				rec.flee = p.currentCharge < 16 and not p.isExtremeActive and r.progress > 9 and r.progress + rate * moves < 100 and sum >= 1
			elseif sum < 1 or r.progress < 6 then
				rec.flee = false
			end
		end
	end

	-- These attack on a real clock, so a faster reel leaves them less time.
	W.TIMED = { MegalodonBehavior = true, KrakenBehavior = true, BloopBehavior = true, MossjawBehavior = true, LeviathanBehavior = true, ["Skeletal LeviathanBehavior"] = true,
		ScyllaBehavior = true, FrostwyrmBehavior = true, KingCrabstleBehavior = true, GoliathSiphonophoreBehavior = true, AbaiaBehavior = true, ColossalDragonBehavior = true }
	function W.timed(name)
		local info = require(RS.shared.modules.library.fish)[name]
		local own = type(info) == "table" and info.ClientFishingPassives
		if type(own) ~= "table" then return false end
		for k in own do
			if W.TIMED[k] then return true end
		end
		return false
	end

	-- Krakens, Abaias and the Bloop hold your rod for a second or more of real time. The reel nearly stops meanwhile, so the fish has no time to leave.
	function W.speedNow(r, rec)
		if cfg.bossMoves and (cfg.reel or A.hunting) and not rec.free and workspace:GetServerTimeNow() < r.core.rod.InputLockedUntil then return 0.1 end
		return rec.speed
	end

	function W.attach(r, rec)
		local ticks, mine = {}, {}
		for _, p in r.ActivePassives do
			local name = p.env and p.env.PassiveName
			local start = BOSS[name]
			if start and p.config then
				local ok, tick_ = pcall(start, p, r, rec)
				if not ok then
					log("boss " .. name .. ": " .. tostring(tick_))
				else
					if tick_ then table.insert(ticks, tick_) end
					table.insert(mine, p)
					if name ~= "BlackFairyJudgmentClient" then rec.boss, rec.slipAt = name, nil end
				end
			end
		end
		rec.ticks = ticks
		-- Rod effects live on after the reel, so the game gets its own functions back.
		r.Destroying:Connect(function()
			for _, p in mine do
				for k, v in next, p do
					local meta = getmetatable(p)
					if type(v) == "function" and meta and type(meta.__index) == "table" and meta.__index[k] then p[k] = nil end
				end
			end
		end)
	end
end

-- Some Roblox builds have no Atmosphere.StartDistance. The game sets it anyway, and its lighting update stops there.
-- The Veiled Charybdis cutscene calls that update, so without this the fight hangs on a black screen at 100%.
pcall(function()
	local Light = require(RS.client.legacyControllers.LightingController)
	wake()
	if pcall(function() return Light.ObjectMap.Atmosphere.StartDistance end) then return end
	table.insert(conns, Light.HookLighting:BindAtPriority(1e13, function(t)
		t.Atmosphere.StartDistance = nil
		return t
	end))
end)
wake()

-- Fish that run from your bar, like the Greater White Shark. They flee to the far side of the bar's edge, so chasing them never works.
-- With the bar's outer edge a hair short of the fish's last spot, every place it runs to is still on the bar.
-- Returns the direction to press. At the wall itself the fish turns and escapes, so the bar never touches it.
function A.pin(rod, fish, bar, size, minFish, maxFish, minBar, maxBar, moveSpeed, accel, dt)
	local side = fish >= bar and 1 or -1
	local wall = side == 1 and math.min(maxFish, maxBar) or math.max(minFish, minBar)
	-- Measured toward the wall, so both sides share the math.
	local goal = (wall - bar) * side - 0.0015 - size / 2
	local top = moveSpeed * math.clamp(accel, -1, 1) * 1.5
	local smooth = 0.85 / math.sqrt(math.max(math.abs(accel), 1e-6))
	local vel, acc, pos = rod.CurrentVelocity * side, 0, 0
	if rod.CurrentInputDirection == side then acc = rod.CurrentAcceleration * side end
	vel, acc = smoothDamp(vel, top, acc, smooth, dt)
	pos = vel * dt
	-- Presses on only while the bar still stops in time.
	acc = 0
	for _ = 1, 200 do
		if vel <= 0 or pos > goal then break end
		vel, acc = smoothDamp(vel, -top, acc, smooth, dt)
		pos += vel * dt
	end
	return pos > goal and -side or side
end

function A.runsAway(r)
	local fish = r.core and r.core.fish
	local behavior = fish and fish.MovementBehaviorEnabled and fish.MovementBehavior
	return behavior and behavior.Name == "RunAway" or false
end

local function steer(r, rec)
	local rod = r.core.rod
	if not r.active or rod.Disabled or rod.Paused or r.barSize >= r.maxBarPosition - r.minBarPosition then return end
	local dodge = cfg.bossMoves
	local free, flee = dodge and rec.free, dodge and rec.flee
	local hits = dodge and A.bossAreas.ahead(r, rec) or nil
	if not free and not flee and not hits and A.runsAway(r) then
		local dir = A.pin(rod, r.fishPosition, r.barPosition, r.barSize, r.minFishPosition, r.maxFishPosition, r.minBarPosition, r.maxBarPosition, r.barMoveSpeed, r.accel, math.clamp(rec.step or rec.dt, 1e-3, 0.15))
		if dir ~= rod.CurrentInputDirection then
			if dir == 1 then rod:InputBegan() else rod:InputEnded() end
		end
		return
	end
	local path = free and A.bossAreas.CENTER or fishPath(r)
	local pulls = dodge and rec.pulls or nil
	local bestDir, best = rod.CurrentInputDirection, math.huge
	for _, first in { bestDir, -bestDir } do
		for _, plan in PLANS do
			local c = rollout(r, rod, path, first, plan[1], plan[2], best, hits, free, flee, pulls)
			if c < best then best, bestDir = c, first end
		end
	end
	if bestDir ~= rod.CurrentInputDirection then
		if bestDir == 1 then rod:InputBegan() else rod:InputEnded() end
	end
end

-- Lets the fish leave the bar for a moment, which is how a person loses a perfect. Returns true while it does.
-- It waits for enough progress that the slip never risks the fish.
local function slip(r, rec)
	if not rec.slipAt or rec.slipped then return false end
	local rod = r.core.rod
	if rec.slipping then
		if not r.onbar or os.clock() - rec.slipping > 0.8 or r.progress < 30 then
			rec.slipped, rec.slipping = r.onbar and "stayed on" or "off", nil
			return false
		end
	else
		if r.progress < rec.slipAt then return false end
		local cost = 12 * r.progressLossMultiplier / math.max(r.trueprogressefficiency, 0.01) * rec.speed
		if r.progress - cost < 25 then return false end
		-- Leaves on the side with room to get off the fish, the nearer one first.
		local half = r.barSize / 2
		local bar, fish = r.barPosition, r.fishPosition
		local left, right = bar + half - fish, fish - (bar - half)
		local canLeft, canRight = bar - half - r.minBarPosition > left + 0.02, r.maxBarPosition - bar - half > right + 0.02
		if not canLeft and not canRight then return false end
		rec.slipDir = canLeft and (not canRight or left < right) and -1 or 1
		rec.slipping = os.clock()
	end
	if rod.CurrentInputDirection ~= rec.slipDir then
		if rec.slipDir == 1 then rod:InputBegan() else rod:InputEnded() end
	end
	return true
end

-- One pass of the reel's brain. Runs once a frame, and between the small steps of a slow frame.
function A.think(r, rec)
	if r.onbar then rec.on += 1 end
	rec.frames += 1
	if not (cfg.reel or A.hunting) then return end
	if not slip(r, rec) then steer(r, rec) end
end

-- The game moves the bar and the fish once per frame, so at 10 FPS and 3x speed one step spans 0.3 seconds and the fish is gone.
-- This splits a long frame into short steps of the game's own code and steers between them. 8 FPS then reels like 60.
A.LONG, A.SHORT = 0.04, 1 / 30
function A.smooth(r, rec)
	local parts, real, mine, done = {}, {}, {}, {}
	for name, part in r.core do
		if name == "rod" or name == "fish" or name == "minigame" or name == "markers" then
			table.insert(parts, part)
			real[part] = part.Tick
		end
	end
	local function whole()
		for _, part in parts do
			-- Another effect took over this part, so the frame stays in one piece.
			if part.Tick ~= mine[part] then return false end
		end
		return true
	end
	local function split(dt)
		local n = math.ceil(dt / A.SHORT)
		-- A slow PC gets longer steps, so the planning stays under a quarter of the frame.
		if rec.cost then n = math.min(n, math.max(math.ceil(dt * 12), math.floor(0.25 * dt / math.max(rec.speed, 1) / rec.cost))) end
		n = math.max(n, 1)
		local step = dt / n
		rec.step = step
		for i = 1, n do
			for _, part in parts do
				if not part.Disabled then real[part](part, step) end
			end
			if not r.active or i == n then break end
			rec.now += step
			rec.early += step
			local t = os.clock()
			local ok, e = pcall(A.think, r, rec)
			if not ok and not rec.thinkError then
				rec.thinkError = true
				log("reel step: " .. tostring(e))
			end
			t = os.clock() - t
			rec.cpu = (rec.cpu or 0) + t
			rec.cost = rec.cost and rec.cost + (t - rec.cost) * 0.1 or t
			r:Update(step)
		end
		rec.splits = (rec.splits or 0) + 1
	end
	for _, part in parts do
		mine[part] = function(self, dt)
			if done[part] then
				done[part] = nil
				return
			end
			if not A.alive or not r.active or dt <= A.LONG or not whole() then return real[part](self, dt) end
			for _, other in parts do done[other] = other ~= part or nil end
			split(dt)
		end
		part.Tick = mine[part]
	end
	-- Runs at the end of each frame.
	return function()
		table.clear(done)
	end
end

function A.isDragon(name)
	name = tostring(name)
	return name:find("Colossal") ~= nil and name:find("Dragon") ~= nil
end

local baseSpeed = player:GetAttribute("MinigameSpeedMulti")
local function setSpeed(mult)
	if mult == 1 then
		player:SetAttribute("MinigameSpeedMulti", baseSpeed)
	else
		player:SetAttribute("MinigameSpeedMulti", (baseSpeed or 1) * mult)
	end
end

A.setSpeed = setSpeed

-- The game shows the reel and waits 2 seconds before it runs. The server marks you as Reeling at about the same time and takes no finish before that.
-- This runs the reel at once and sends the finish shortly after the mark. Fish with attacks of their own keep the normal start.
A.FINISH = 0 -- seconds between the mark and the finish
function A.headStart(r, rec)
	local info, char = require(RS.shared.modules.library.fish)[rec.fish], player.Character
	wake()
	if not cfg.early or not cfg.reel or r.mock or not char or type(info) ~= "table" or type(info.ClientFishingPassives) == "table" and next(info.ClientFishingPassives) then return end
	if r.ready or r._preload_tasks > 0 or char:GetAttribute("Reeling") then return end
	local list, waiting = r.trove._objects, nil
	for i = #list, 1, -1 do
		local job = type(list[i]) == "table" and list[i][1]
		if type(job) == "thread" and coroutine.status(job) == "suspended" then
			waiting = job
			break
		end
	end
	if not waiting then return end
	local finish, ended, marked = r.EndMinigame, false, nil
	r.trove:Add(char:GetAttributeChangedSignal("Reeling"):Connect(function()
		if char:GetAttribute("Reeling") then marked = marked or os.clock() end
	end))
	r.EndMinigame = function(self, result)
		if ended then return end
		ended = true
		if result == nil then result = self.progress >= 100 end
		self.active = false
		rec.reeled = os.clock() - (rec.began or os.clock())
		task.spawn(function()
			local t0 = os.clock()
			while A.reel == self and os.clock() - t0 < 12 and not (marked and os.clock() - marked >= A.FINISH) do task.wait() end
			if A.reel ~= self then return end
			wake()
			self.cleanup_delay = math.min(self.cleanup_delay, 0.7) -- the next reel waits until this one is gone
			finish(self, result)
		end)
	end
	task.cancel(waiting)
	rec.headStart = true
	r.active, r.ready = true, true
	r.OnReady:Fire()
end

table.insert(conns, Reel.OnReelCreated:Connect(function(r)
	if not A.alive then return end
	local rec = { fish = r.fish and r.fish.Name, speed = cfg.speed, frames = 0, on = 0, mock = r.mock ~= nil, now = 0, dt = 0.05, early = 0, zones = {}, ticks = {} }
	if cfg.natural then
		rec.speed = math.max(1, cfg.speed * dice:NextNumber(0.85, 1))
		if not chance(cfg.perfectCatch) then rec.slipAt = dice:NextNumber(45, 80) end
	end
	-- These need every bit of progress and a steady hand.
	if A.runsAway(r) then rec.runner, rec.slipAt, rec.speed = true, nil, math.min(rec.speed, 2) end
	-- Charybdis gains progress slowly, so one bad second costs a lot.
	if tostring(rec.fish):find("Charybdis") then rec.careful, rec.slipAt, rec.speed = true, nil, math.min(rec.speed, 2) end
	-- A colossal dragon takes back a third of your progress about every 7 seconds of real time.
	-- At normal speed the reel gains less than that, so even a perfect one never ends. At 3x it wins.
	-- Other bosses with attacks on a real clock work the same way.
	local known, timed = pcall(A.bossAreas.timed, rec.fish)
	wake()
	if A.isDragon(rec.fish) or known and timed then rec.slipAt, rec.speed = nil, 3 end
	A.current, A.reel = rec, r
	setSpeed(rec.speed)
	-- The knife at the start of a reel counts as a hit but not as a drop. A drop has a chance to turn the fish Purgatorial.
	if not r.mock then
		local hook = r.BuildEndingData
		local build = hook.InvokeAsync
		hook.InvokeAsync = function(self, ...)
			local data = build(self, ...)
			if cfg.knife and type(data) == "table" and data.BlackFairyJudgment_Drops == 0 and (data.BlackFairyJudgment_Hits or 0) >= 1 then
				data.BlackFairyJudgment_Drops = 1
				rec.knife = true
			end
			if type(data) == "table" and data.PinionsAria_NoteHitCount then rec.notes, rec.notesMissed = data.PinionsAria_NoteHitCount, data.PinionsAria_NoteMissCount end
			return data
		end
	end
	local frameDone
	r.OnLoad:Connect(function()
		A.bossAreas.attach(r, rec)
		local ok, e = pcall(A.smooth, r, rec)
		if ok then frameDone = e else log("smooth reel: " .. tostring(e)) end
		local fine, why = pcall(A.headStart, r, rec)
		if not fine then log("early reel: " .. tostring(why)) end
	end)
	r.OnRenderStep:Connect(function(dt)
		if frameDone then frameDone() end
		rec.now += dt - rec.early
		rec.early = 0
		if dt <= A.LONG then rec.step = nil end
		rec.dt += (math.min(dt, 0.3) - rec.dt) * 0.1
		-- Big steps throw the bar past the wall, so a low frame rate gets the normal reel speed.
		if (rec.runner and rec.dt > 0.038 or rec.careful and rec.dt > 0.065) and rec.speed > 1 and rec.frames > 15 then
			rec.speed = 1
			setSpeed(1)
		end
		if not A.alive or not r.active then return end
		rec.began = rec.began or os.clock()
		local want = A.bossAreas.speedNow(r, rec)
		if want ~= rec.set then
			-- The first frame only notes the speed, it is set already.
			if rec.set then setSpeed(want) end
			if want < rec.speed then rec.held = (rec.held or 0) + 1 end
			rec.set = want
		end
		local t = os.clock()
		if cfg.reel or A.hunting then
			if cfg.bossMoves then
				for _, f in rec.ticks do
					local ok, e = pcall(f)
					if not ok and not rec.tickError then
						rec.tickError = true
						log("boss step: " .. tostring(e))
					end
				end
			end
		end
		A.think(r, rec)
		rec.cpu = (rec.cpu or 0) + os.clock() - t
	end)
	-- Covers reels the server aborts, which never reach OnMinigameEnd.
	r.Destroying:Connect(function()
		if A.reel ~= r then return end
		A.reel = nil
		setSpeed(1)
	end)
	r.OnMinigameEnd:Connect(function(won, perfect)
		rec.won, rec.perfect = won, perfect
		rec.time = os.clock() - (rec.began or os.clock())
		rec.onPct = rec.on / math.max(rec.frames, 1) * 100
		table.insert(A.history, rec)
		A.reel = nil
		if not r.mock then
			setSpeed(1)
			A.onCatch(rec)
		end
		log(string.format("reel %s: %s, perfect=%s, %.2fs, on fish %.1f%%, speed x%.2f",
			tostring(rec.fish), won and "caught" or "lost", tostring(perfect), rec.time, rec.onPct, rec.speed)
			.. (rec.splits and string.format(", %d slow frames smoothed", rec.splits) or "") .. (rec.held and string.format(", held %d times", rec.held) or "") .. (rec.headStart and string.format(", early, reeled in %.2fs", rec.reeled or 0) or ""))
		if rec.notes then log(string.format("  notes: caught %d, missed %d, slashes %d", rec.notes, rec.notesMissed or 0, rec.slashes or 0)) end
		if rec.boss or rec.swords or rec.holes then
			log(string.format("  %s: dodged %d, hit %d, caught %d, missed %d, swords %d, holes %d", rec.boss or "rod",
				rec.dodged or 0, rec.hit or 0, rec.caught or 0, rec.missed or 0, rec.swords or 0, rec.holes or 0))
		end
	end)
end))

---------------------------------------------------------------- harpoon pull

-- The Cusk boss spawns fake purple pulls that cost progress. The real purple pull takes endless clicks.
local function isFake(b) return b.buttonType == "darkpull" and b.clicksRemaining ~= math.huge end

local function nextPull(m)
	local best, score
	for _, b in m.activeButtons do
		if not b.removing and b.clicksRemaining > 0 and not isFake(b) then
			-- Endless pulls fill the gaps between normal ones.
			local v = (b.despawnTimer or 5) + (b.buttonType == "darkpull" and 100 or 0)
			if not score or v < score then best, score = b, v end
		end
	end
	return best
end

local pullAt, quietMouse = 0, nil
local function mouseBack()
	if quietMouse then quietMouse.Disabled = false end
	quietMouse = nil
end

local function watchPull(m)
	local rec = { fish = m.fish and m.fish.Name, harpoon = true, clicks = 0, missed = 0, rate = cfg.pullRate }
	A.pull, A.pullRec = m, rec
	m.OnButtonMissed:Connect(function(b) if not isFake(b) then rec.missed += 1 end end)
	m.OnMinigameEnd:Connect(function(won, perfect)
		rec.won, rec.perfect = won, perfect
		rec.time = os.clock() - (rec.began or os.clock())
		table.insert(A.history, rec)
		if A.alive then A.onCatch(rec) end
		log(string.format("harpoon %s: %s, perfect=%s, %.2fs, %d clicks, %d missed",
			tostring(rec.fish), won and "caught" or "lost", tostring(perfect), rec.time, rec.clicks, rec.missed))
	end)
end

table.insert(conns, RunService.Heartbeat:Connect(function()
	wake()
	local m = Harpoon.ActiveMinigame
	if m ~= A.pull then
		mouseBack()
		A.pull = nil
		if m and m.loaded then watchPull(m) end
	end
	if not m or m ~= A.pull or not m.active or m.isPaused then return end
	local rec, now = A.pullRec, os.clock()
	if not rec.began then
		rec.began = now
		pullAt = now + 0.25
	end
	-- A click beside a button counts as a miss, so your own clicks are ignored while this runs.
	local mouse = m.core and m.core.mouseTouchInput
	local pulling = cfg.pull or A.hunting ~= nil
	if pulling and mouse and not quietMouse then
		mouse.Disabled, quietMouse = true, mouse
	elseif not pulling then
		mouseBack()
	end
	if not pulling or now < pullAt then return end
	local b = nextPull(m)
	if not b then return end
	pullAt = now + (0.85 + math.random() * 0.3) / cfg.pullRate
	rec.clicks += 1
	b:Click("player", "pointer")
end))

---------------------------------------------------------------- fish zones

-- AbundanceVisualise builds a label (radar1) and a highlight (radar2) on every zone, then sets
-- Enabled to false. The Fish Radar only flips Enabled, so this does the same.
local CollectionService = game:GetService("CollectionService")
local zoneGuis = {} -- [gui] = its original Enabled and MaxDistance

local function showZones()
	for gui in zoneGuis do
		if not gui.Parent then zoneGuis[gui] = nil end
	end
	for _, gui in CollectionService:GetTagged("radarTag") do
		if gui.Name:match("^radar[12]") and gui:IsDescendantOf(workspace) then
			zoneGuis[gui] = zoneGuis[gui] or { enabled = gui.Enabled, range = gui.MaxDistance }
			if not gui.Enabled then gui.Enabled = true end
			if gui.MaxDistance ~= cfg.zoneRange then gui.MaxDistance = cfg.zoneRange end
		end
	end
end

local function hideZones()
	local radarOn = player:GetAttribute("RadarEnabled") == true
	for gui, was in zoneGuis do
		pcall(function()
			gui.Enabled = was.enabled or radarOn
			gui.MaxDistance = was.range
		end)
	end
	table.clear(zoneGuis)
end

-- Repeats, because zones stream in and the game switches new ones off.
local nextZones = 0
table.insert(conns, RunService.Heartbeat:Connect(function()
	wake()
	if not cfg.zones or os.clock() < nextZones then return end
	nextZones = os.clock() + 0.5
	showZones()
end))

---------------------------------------------------------------- fish finder

local FishLib = require(RS.shared.modules.library.fish)
local Rarities = require(RS.shared.modules.library.rarities).Rarities
local fishNames = {}
for name, f in FishLib do
	if type(name) == "string" and type(f) == "table" and f.Rarity then table.insert(fishNames, name) end
end
table.sort(fishNames)

local function plain(s) return (s:lower():gsub("%-", " "):gsub("[^%w%s]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end
local plainNames, tightNames = {}, {}
for _, n in fishNames do
	plainNames[n] = plain(n)
	tightNames[n] = plainNames[n]:gsub(" ", "")
end

-- The game keeps every loaded fish in here and writes its name on the hitbox.
local function swimming()
	local by = {}
	local root = player.Character and player.Character.PrimaryPart
	local folder = workspace:FindFirstChild("active") and workspace.active:FindFirstChild("roamingFish")
	if not root or not folder then return by end
	for _, group in folder:GetChildren() do
		for _, model in group:GetChildren() do
			local box = model:FindFirstChild("Hitbox")
			local name = box and box:GetAttribute("FishName")
			if name then
				local d = (box.Position - root.Position).Magnitude
				local e = by[name]
				if not e then
					e = { near = d, list = {} }
					by[name] = e
				end
				e.near = math.min(e.near, d)
				table.insert(e.list, { model = model, box = box, dist = d })
			end
		end
	end
	return by
end
A.swimming = swimming

-- Best names for what you typed. Exact first, then name starts, word starts, then anywhere in the name.
-- A fish that swims near you beats one that does not.
local function matches(query, by)
	local q = plain(query)
	if q == "" then return {} end
	local tight = q:gsub(" ", "")
	local out = {}
	for _, n in fishNames do
		local p = plainNames[n]
		local at = p:find(q, 1, true)
		if at then
			local score = p == q and -100 or at == 1 and 10 or p:sub(at - 1, at - 1) == " " and 20 or 30
			table.insert(out, { n, score - (by[n] and 25 or 0) + #p / 100 })
		elseif tightNames[n]:find(tight, 1, true) then
			-- Same letters with other spacing, like sail fish.
			table.insert(out, { n, (tightNames[n] == tight and -50 or 40) - (by[n] and 25 or 0) + #p / 100 })
		end
	end
	table.sort(out, function(a, b) return a[2] < b[2] end)
	for i, m in out do out[i] = m[1] end
	return out
end
A.matches = matches

local markHost, marks = nil, {}
local tops = {} -- best fish by money and by XP, each with its own mark
local function isTop(model)
	for _, t in tops do
		if t.best and t.best.model == model then return true end
	end
	return false
end
local MAX_MARKS = 30
local function clearMark(model)
	local m = marks[model]
	marks[model] = nil
	if m then
		m.glow:Destroy()
		m.gui:Destroy()
	end
end
A.marks = marks

local function showMarks(name, by)
	local want = {}
	local e = name and by[name]
	if e then
		table.sort(e.list, function(a, b) return a.dist < b.dist end)
		for i = 1, math.min(#e.list, MAX_MARKS) do
			local f = e.list[i]
			want[f.model] = true
			local m = marks[f.model]
			if not m then
				if not markHost then
					markHost = Instance.new("Folder")
					markHost.Name = "FischFinder"
					markHost.Parent = gethui()
				end
				local glow = Instance.new("Highlight")
				glow.FillColor, glow.OutlineColor = Color3.fromRGB(255, 107, 74), Color3.new(1, 1, 1)
				glow.FillTransparency, glow.OutlineTransparency = 0.25, 0
				glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				glow.Adornee = f.model
				glow.Parent = markHost
				local gui = Instance.new("BillboardGui")
				gui.AlwaysOnTop, gui.MaxDistance = true, 1000
				gui.Size, gui.StudsOffsetWorldSpace = UDim2.fromOffset(200, 36), Vector3.new(0, f.box.Size.Magnitude / 2 + 1.5, 0)
				gui.Adornee = f.box
				local label = Instance.new("TextLabel")
				label.BackgroundTransparency, label.Size = 1, UDim2.fromScale(1, 1)
				label.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
				label.TextSize, label.TextColor3, label.TextStrokeTransparency = 16, Color3.new(1, 1, 1), 0.35
				label.Parent = gui
				gui.Parent = markHost
				m = { glow = glow, gui = gui, label = label }
				marks[f.model] = m
			end
			m.label.Text = string.format("%s\n%d studs", name, f.dist)
			-- The best fish have their own marks.
			local free = not isTop(f.model)
			m.glow.Enabled, m.gui.Enabled = free, free
		end
	end
	for model in marks do
		if not want[model] or not model.Parent then clearMark(model) end
	end
end

---------------------------------------------------------------- best fish

local Fishing = require(RS.shared.modules.fishing)
local Roaming = require(RS.client.legacyControllers.RoamingFishController)
local Data = require(RS.client.legacyControllers.DataController)
local HarpoonGuns = require(RS.shared.modules.library.harpoonGuns)
HarpoonGuns = HarpoonGuns.HarpoonGuns or HarpoonGuns

local function commas(n) return (tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end

-- The controller keeps one record per fish: f = name, m = mutation, p = someone is pulling it.
local records
local function roamers()
	if records then return records end
	local ok, ups = pcall(debug.getupvalues, Roaming.CreateFish)
	for _, u in ok and ups or {} do
		if type(u) == "table" then
			local _, r = next(u)
			if type(r) == "table" and rawget(r, "f") and rawget(r, "b") then
				records = u
				return u
			end
		end
	end
	return {}
end

-- The server rolls the weight on the catch, so this uses the middle of the fish's weight range.
local function fishValue(name, mutation)
	local f = FishLib[name]
	if not f or not f.WeightPool then return 0 end
	local item = { name = name, sub = { Weight = (f.WeightPool[1] + f.WeightPool[2]) / 20, Mutation = mutation } }
	local ok, price = pcall(Fishing.SellFish, Fishing, player, item, true)
	return ok and price or 0
end
A.fishValue = fishValue

-- The server works out the real XP, and the share of the base number differs per fish.
-- A fish you harpooned before shows the average it gave you, any other one shows its base number.
local function fishXp(name)
	local f = FishLib[name]
	return cfg.xpSeen[name] or f and tonumber(f.XP) or 0
end
A.fishXp = fishXp

-- kind is money, xp or mints. The Merry Merchant buys Fischmas fish only, so mints gives other fish no value. held is the current pick, skip lists fish to leave out, only limits it to some names,
-- within(position) limits it to a place.
local function findBest(by, kind, held, skip, only, within)
	local recs = roamers()
	local gun = HarpoonGuns[Data.PlayerDataReplicator:TryIndex({ "HarpoonGuns", "Equipped" })]
	local limit = gun and gun.Strength or math.huge
	local top, kept
	for name, e in by do
		local f = FishLib[name]
		-- The game never lets gear catch a fish whose lightest weight is above the gear's limit.
		if f and f.WeightPool and f.WeightPool[1] / 10 <= limit and not (only and not only[name]) then
			for _, x in e.list do
				local uid = x.box:GetAttribute("UID")
				local r = recs[uid]
				if not (r and r.p) and not (skip and (skip[uid] or 0) > os.clock()) and not (within and not within(x.box.Position)) then
					local mutation = r and r.m
					local c = { model = x.model, box = x.box, name = name, mutation = mutation, dist = x.dist, uid = uid, value = kind == "xp" and fishXp(name) or kind == "mints" and f.From ~= "Fischmas 3" and 0 or fishValue(name, mutation) }
					if not top or c.value > top.value or c.value == top.value and c.dist < top.dist then top = c end
					if held and held.model == x.model then kept = c end
				end
			end
		end
	end
	-- Stays on the same fish while an equal one is only a little closer, so the arrow does not jump around.
	if kept and kept.value >= top.value and kept.dist < top.dist * 1.3 + 15 then return kept end
	return top
end
A.findBest = findBest

-- Highlights skip see-through parts, and some mutations make fish see-through.
-- Marked fish turn solid on your screen and get their own look back afterwards.
local solids = {}
local function syncSolids()
	for model, parts in solids do
		if not marks[model] and not isTop(model) then
			for part, t in parts do part.Transparency = t end
			solids[model] = nil
		end
	end
	local function solid(model)
		if solids[model] then return end
		local parts = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency > 0 and d.Transparency < 0.98 then
				parts[d] = d.Transparency
				d.Transparency = 0
			end
		end
		solids[model] = parts
	end
	for model in marks do solid(model) end
	for _, t in tops do
		if t.best then solid(t.best.model) end
	end
end
A.solids = solids

tops.money = { key = "best", color = Color3.fromRGB(80, 255, 130), unit = "C$" }
tops.xp = { key = "bestXp", color = Color3.fromRGB(90, 190, 255), unit = "XP" }
A.tops = tops

local function hideBest(t)
	if t.gui then t.gui.Enabled, t.glow.Enabled = false, false end
end

local function buildBest(t)
	t.gui = Instance.new("ScreenGui")
	t.gui.Name, t.gui.IgnoreGuiInset, t.gui.ResetOnSpawn, t.gui.Enabled = "FischBest", true, false, false
	local glow = Instance.new("Highlight")
	glow.FillColor, glow.OutlineColor = t.color, Color3.new(1, 1, 1)
	glow.FillTransparency, glow.OutlineTransparency = 0.25, 0
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Enabled = false
	glow.Parent = t.gui
	t.glow = glow
	-- Points down at rotation 0. The tip sits in the middle of the frame's lower edge.
	local arrow = Instance.new("Frame")
	arrow.BackgroundTransparency, arrow.AnchorPoint, arrow.Size = 1, Vector2.new(0.5, 0.5), UDim2.fromOffset(40, 40)
	for _, b in { { 20, 15, 7, 28, 0 }, { 12, 28, 7, 24, -45 }, { 28, 28, 7, 24, 45 } } do
		local bar = Instance.new("Frame")
		bar.AnchorPoint, bar.BorderSizePixel, bar.BackgroundColor3 = Vector2.new(0.5, 0.5), 0, t.color
		bar.Position, bar.Size, bar.Rotation = UDim2.fromOffset(b[1], b[2]), UDim2.fromOffset(b[3], b[4]), b[5]
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = bar
		bar.Parent = arrow
	end
	arrow.Parent = t.gui
	t.arrow = arrow
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.AnchorPoint, label.Size = 1, Vector2.new(0.5, 0.5), UDim2.fromOffset(260, 38)
	label.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	label.TextSize, label.TextColor3, label.TextStrokeTransparency = 16, t.color, 0.35
	label.Parent = t.gui
	t.label = label
	t.gui.Parent = gethui()
end

local function showBest(by)
	for kind, t in tops do
		t.best = cfg[t.key] and not (A.pull and A.pull.active) and findBest(by, kind, t.best) or nil
	end
	local same = tops.money.best and tops.xp.best and tops.money.best.model == tops.xp.best.model
	for _, t in tops do
		local best = t.best
		-- One fish that wins both shows one arrow with both numbers.
		if not best or same and t == tops.money then
			hideBest(t)
			continue
		end
		if not t.gui then buildBest(t) end
		t.glow.Adornee = best.model
		t.label.Text = string.format("%s%s\n~%s %s, %s%d studs", best.mutation and best.mutation .. " " or "", best.name, commas(best.value), t.unit,
			same and "~" .. commas(tops.money.best.value) .. " C$, " or "", best.dist)
		t.glow.Enabled, t.gui.Enabled = true, true
	end
end

-- Sits above the fish while you see it. Off screen, it moves to the edge and points the way to turn.
local function aimArrow(t)
	local best = t.best
	if not best or not t.gui or not t.gui.Enabled then return end
	local cam, box = workspace.CurrentCamera, best.box
	if not box.Parent then return hideBest(t) end
	local view = cam.ViewportSize
	local at = cam:WorldToViewportPoint(box.Position)
	local low, high = Vector2.new(90, 130), view - Vector2.new(90, 170)
	if at.Z > 0 and at.X > low.X and at.X < high.X and at.Y > 0 and at.Y < high.Y then
		local head = cam:WorldToViewportPoint(box.Position + Vector3.new(0, box.Size.Y / 2 + 1, 0))
		local y = math.max(head.Y - 26 + math.sin(os.clock() * 5) * 4, low.Y)
		t.arrow.Rotation = 0
		t.arrow.Position = UDim2.fromOffset(at.X, y)
		t.label.Position = UDim2.fromOffset(at.X, y - 42)
		return
	end
	local rel = cam.CFrame:PointToObjectSpace(box.Position)
	local dir = Vector2.new(rel.X, -rel.Y)
	dir = dir.Magnitude > 0.01 and dir.Unit or Vector2.new(0, 1)
	local mid, half = (low + high) / 2, (high - low) / 2
	local spot = mid + dir * math.min(half.X / math.max(math.abs(dir.X), 0.001), half.Y / math.max(math.abs(dir.Y), 0.001))
	t.arrow.Rotation = math.deg(math.atan2(dir.Y, dir.X)) - 90
	t.arrow.Position = UDim2.fromOffset(spot.X, spot.Y)
	local text = spot - dir * (45 + 85 * math.abs(dir.X))
	t.label.Position = UDim2.fromOffset(text.X, text.Y)
end
-- Points at the place picked in the Bestiary tab.
local guide = { color = Color3.fromRGB(255, 214, 90) }
A.guide = guide
function A.pointAt(where, name)
	if not where or not where.pos then
		guide.best = nil
		return hideBest(guide)
	end
	if not guide.gui then buildBest(guide) end
	local root = player.Character and player.Character.PrimaryPart
	guide.best = { box = { Position = where.pos, Size = Vector3.zero, Parent = workspace } }
	guide.label.Text = string.format("%s\n%d studs", name, root and (root.Position - where.pos).Magnitude or 0)
	guide.gui.Enabled = true
end
table.insert(conns, RunService.RenderStepped:Connect(function()
	wake()
	aimArrow(guide)
	for _, t in tops do aimArrow(t) end
end))

---------------------------------------------------------------- map travel

-- Zone name, label on the map, label above, label shift. Areas the game tags Anti_Zone_Exploit are left out on purpose.
local PLACES = {
	{ "Moosewood", "Moosewood" }, { "Roslit", "Roslit" }, { "Terrapin", "Terrapin" }, { "Mushgrove", "Mushgrove" },
	{ "Sunstone", "Sunstone", true, -6 }, { "Everturn Forest", "Everturn" }, { "Snowcap", "Snowcap" }, { "Statue Of Sovereignty", "Statue", false, 5 },
	{ "Forsaken Shores", "Forsaken" }, { "Ancient Isle", "Ancient Isle" }, { "Castaway Cliffs", "Castaway", true }, { "Lost Jungle", "Lost Jungle" },
	{ "The Arch", "The Arch", false, 11 }, { "Cursed Isle", "Cursed Isle" }, { "The Laboratory", "Laboratory" }, { "Grand Reef", "Grand Reef", true },
	{ "Harvesters Spike" }, { "Birch Cay" }, { "Haddock Rock" }, { "Earmark Island" },
}
-- Boat spawn folders, which sit in the water beside each dock.
local DOCKS = {
	Moosewood = { "Moosewood" }, Roslit = { "Roslit", "Roslit2" }, Terrapin = { "Terrapin Island" }, Mushgrove = { "Mushgrove Swamp", "Mushgrove Swamp2" },
	Sunstone = { "Sunstone" }, ["Everturn Forest"] = { "Everturn Forest" }, Snowcap = { "Snowcap", "Snowcap2" }, ["Statue Of Sovereignty"] = { "Statue" },
	["Forsaken Shores"] = { "Forsaken Shores", "Forsaken Shores2", "Forsaken Shores3" },
	["Ancient Isle"] = { "Ancient Isle", "Ancient Isle2", "Ancient Isle3", "Ancient Isle4", "Ancient Isle5" },
	["Castaway Cliffs"] = { "Castaway Cliffs" }, ["Lost Jungle"] = { "Lost Jungle" }, ["The Laboratory"] = { "Laboratory" },
	["Grand Reef"] = { "Grand Reef", "Grand Reef2", "Grand Reef3" },
}
local SHORE = 129 -- ground below this is under water

local regions = {}
do
	local banned, biggest = {}, {}
	for _, z in CollectionService:GetTagged("Anti_Zone_Exploit") do banned[z.Name] = true end
	for _, z in workspace.zones.player:GetChildren() do
		if z:IsA("BasePart") then
			local area, best = z.Size.X * z.Size.Z, biggest[z.Name]
			if not best or area > best.Size.X * best.Size.Z then biggest[z.Name] = z end
		end
	end
	for _, p in PLACES do
		local z = biggest[p[1]]
		if z and not banned[p[1]] then
			table.insert(regions, { name = p[1], label = p[2], above = p[3], shift = p[4], x = z.Position.X, z = z.Position.Z, w = z.Size.X, d = z.Size.Z, top = math.min(z.Position.Y + z.Size.Y / 2, 900) })
		end
	end
end
A.regions = regions

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

local SIDES = { Vector3.new(1.6, 0, 0), Vector3.new(-1.6, 0, 0), Vector3.new(0, 0, 1.6), Vector3.new(0, 0, -1.6) }

local footing = 4 -- sides that need ground

-- Returns a standing position on fixed, flat, dry ground, or nil.
local function groundAt(x, z, top)
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, SHORE - top, 0), groundParams)
	if not hit or hit.Normal.Y < 0.92 or hit.Material == Enum.Material.Water then return nil end
	if hit.Instance ~= workspace.Terrain and not hit.Instance.Anchored then return nil end
	local p = hit.Position
	if workspace:Raycast(p + Vector3.new(0, 0.5, 0), Vector3.new(0, 8, 0), groundParams) then return nil end
	-- Reads the cell at waist height, so a dock just above the sea still counts as dry.
	local c = Vector3.new(p.X // 4, (p.Y + 2.5) // 4, p.Z // 4) * 4
	if workspace.Terrain:ReadVoxels(Region3.new(c, c + Vector3.new(4, 4, 4)), 4)[1][1][1] == Enum.Material.Water then return nil end
	-- Solid footing on every side, so beams, rails and plank gaps are skipped.
	local firm = 0
	for _, o in SIDES do
		local side = workspace:Raycast(p + o + Vector3.new(0, 2.5, 0), Vector3.new(0, -4, 0), groundParams)
		if side and side.Material ~= Enum.Material.Water then firm += 1 end
	end
	if firm < footing then return nil end
	return p + Vector3.new(0, 3.4, 0)
end

-- The game often never answers this call, but the ground comes within a second. So this watches the parts arrive around the
-- point and goes on as soon as they stop coming.
local function streamAround(p, limit)
	local root = player.Character and player.Character.PrimaryPart
	if root and (root.Position - p).Magnitude < 120 then return true end
	local done, t0, last = false, os.clock(), nil
	local flat = Vector3.new(1, 0, 1)
	local watch = workspace.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and ((d.Position - p) * flat).Magnitude < 350 then last = os.clock() end
	end)
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, p, limit)
		done = true
	end)
	while os.clock() - t0 < limit do
		task.wait(0.03)
		local now = os.clock()
		if last then
			if now - last > 0.2 and now - t0 > 0.35 then break end
		elseif done and now - t0 > 0.35 or now - t0 > 1.2 then
			break -- it was here already, or it is open water
		end
	end
	watch:Disconnect()
	return done or last ~= nil
end

local function load(x, z)
	groundParams.FilterDescendantsInstances = { player.Character, workspace.zones }
	streamAround(Vector3.new(x, 145, z), 5)
	task.wait(0.05)
end

-- Best standing spot in rings around a point. cost(position, distance) picks between them.
local function nearest(x, z, reach, step, top, cost)
	local best, score
	for ring = 0, reach, step do
		for i = 0, ring == 0 and 0 or 15 do
			local a = i * math.pi / 8
			local p = groundAt(x + math.cos(a) * ring, z + math.sin(a) * ring, top)
			local v = p and cost(p, ring)
			if v and (not score or v < score) then best, score = p, v end
		end
		if score and score < ring then break end
	end
	return best
end

local function searchDock(r)
	local ox, oz = r.w * 0.35, r.d * 0.35
	for _, o in { { 0, 0 }, { ox, 0 }, { -ox, 0 }, { 0, oz }, { 0, -oz } } do
		load(r.x + o[1], r.z + o[2])
		for _, name in DOCKS[r.name] do
			local folder = workspace.world.boatspawns:FindFirstChild(name)
			local best, score
			for _, b in folder and folder:GetDescendants() or {} do
				if b:IsA("BasePart") then
					local at = b.Position
					-- Close to the boat and close to the water, which is the dock itself.
					local function cost(p, ring) return ring + math.abs(p.Y - 134) * 3 end
					local p = nearest(at.X, at.Z, 90, 5, 175, cost)
					local v = p and cost(p, ((p - at) * Vector3.new(1, 0, 1)).Magnitude)
					if v and (not score or v < score) then best, score = p, v end
				end
			end
			if best then return best, "dock" end
		end
	end
	return nil
end
-- Narrow piers have no spot with ground on all four sides, so the second pass accepts two.
local function findDock(r)
	if not DOCKS[r.name] then return nil end
	local p = searchDock(r)
	if p then return p, "dock" end
	footing = 2
	local ok, q = pcall(searchDock, r)
	footing = 4
	return ok and q or nil, "narrow dock"
end
A.findDock = findDock

local function findSpot(r, x, z)
	load(x, z)
	local t0 = os.clock()
	while true do
		local p = nearest(x, z, 30, 3, r.top, function(_, ring) return ring end)
		if p or os.clock() - t0 > 2 then return p, "picked spot" end
		task.wait(0.2)
	end
end
A.findSpot = findSpot

local function guarded(p)
	for _, z in CollectionService:GetTagged("Anti_Zone_Exploit") do
		if z:IsA("BasePart") then
			local l = z.CFrame:PointToObjectSpace(p)
			if math.abs(l.X) <= z.Size.X / 2 and math.abs(l.Y) <= z.Size.Y / 2 and math.abs(l.Z) <= z.Size.Z / 2 then return true end
		end
	end
	return false
end

-- The names of the guarded areas a point is in. They overlap, the Depths maze sits inside the Depths.
function A.areas(p)
	local set = {}
	for _, z in CollectionService:GetTagged("Anti_Zone_Exploit") do
		if z:IsA("BasePart") and not set[z.Name] then
			local l = z.CFrame:PointToObjectSpace(p)
			if math.abs(l.X) <= z.Size.X / 2 and math.abs(l.Y) <= z.Size.Y / 2 and math.abs(l.Z) <= z.Size.Z / 2 then set[z.Name] = true end
		end
	end
	return set
end
-- The North Pole counts as one area with the village inside it. Moves between the two were tested.
function A.inPole(p)
	for _, z in CollectionService:GetTagged("Anti_Zone_Exploit") do
		if z.Name == "North Pole" and z:IsA("BasePart") then
			local l = z.CFrame:PointToObjectSpace(p)
			if math.abs(l.X) <= z.Size.X / 2 and math.abs(l.Y) <= z.Size.Y / 2 and math.abs(l.Z) <= z.Size.Z / 2 then return true end
		end
	end
	return false
end
-- True when a move would enter a guarded area you are not in yet. from is where you start, by default where you are.
function A.barred(p, from)
	if not guarded(p) then return false end
	local root = player.Character and player.Character.PrimaryPart
	from = from or root and root.Position
	if not from then return true end
	if A.inPole(from) and A.inPole(p) then return false end
	local own = A.areas(from)
	for name in A.areas(p) do
		if not own[name] then return true end
	end
	return false
end
-- True when both points are inside the same guarded areas.
function A.within(a, b)
	return guarded(a) and guarded(b) and not A.barred(b, a) and not A.barred(a, b)
end

-- Used for islands with no dock.
local function findLanding(r)
	local ox, oz = r.w * 0.28, r.d * 0.28
	for _, o in { { 0, 0 }, { ox, 0 }, { -ox, 0 }, { 0, oz }, { 0, -oz } } do
		local cx, cz = r.x + o[1], r.z + o[2]
		load(cx, cz)
		-- The game's own arrival points come first.
		local spots = workspace.world.spawns:FindFirstChild("TpSpots")
		for _, s in spots and spots:GetChildren() or {} do
			if s:IsA("BasePart") and math.abs(s.Position.X - r.x) < r.w / 2 and math.abs(s.Position.Z - r.z) < r.d / 2 then
				local p = groundAt(s.Position.X, s.Position.Z, s.Position.Y + 6)
				if p then return p, "game spot " .. s.Name end
			end
		end
		local best, score
		for ring = 0, 180, 15 do
			for step = 0, ring == 0 and 0 or 11 do
				local a = step * math.pi / 6
				local x, z = cx + math.cos(a) * ring, cz + math.sin(a) * ring
				if math.abs(x - r.x) < r.w / 2 and math.abs(z - r.z) < r.d / 2 then
					local p = groundAt(x, z, 520)
					-- Low ground near the middle beats roofs and peaks.
					local v = p and math.abs(p.Y - 138) + ring * 0.15
					if v and (not score or v < score) then best, score = p, v end
				end
			end
		end
		if best then return best, "ground" end
	end
	return nil
end
A.findLanding = findLanding

local function travelBlock(casting, hunting) -- casting = true lets you leave while the power bar is up
	if A.hunting and not hunting then return A.hunting.tour and "Turn off Harpoon all areas first" or A.hunting.area and "Turn off Complete this area first" or "Turn off Auto harpoon first" end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or not char.PrimaryPart then return "Wait until you respawn" end
	if hum.SeatPart then return "Leave your seat first" end
	local _, state = heldRod()
	local pulling = char:GetAttribute("HarpoonMinigame") or char:GetAttribute("HarpoonMinigameActive")
	if A.charging and not casting or pulling or (state and state.Value > (casting and CASTING or READY)) then return "Finish your catch first" end
	return nil, char, hum
end

-- Puts you on a point. If its ground has not loaded yet, you hang still there until it has. False when it never came.
local function land(char, spot)
	local root = char.PrimaryPart
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char, workspace.zones }
	params.RespectCanCollide = true
	local function floor()
		local hit = workspace:Raycast(spot, Vector3.new(0, -7, 0), params)
		return hit and hit.Material ~= Enum.Material.Water
	end
	local at = CFrame.new(spot) * root.CFrame.Rotation
	root.AssemblyLinearVelocity = Vector3.zero
	if floor() then
		char:PivotTo(at)
		return true
	end
	root.Anchored = true
	char:PivotTo(at)
	local t0, ok = os.clock(), false
	while A.alive and os.clock() - t0 < 8 and not ok do
		task.wait()
		ok = floor()
	end
	if ok then task.wait(0.1) end
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = false
	return ok
end

local notify -- set once the menu exists
function A.travel(r, x, z)
	if A.travelling then return false, "busy" end
	A.travelling = true
	local ok, moved, why = pcall(function()
		local block = travelBlock()
		if block then return false, block end
		local spot, source
		local known = not x and A.seaMap.landings[r.name]
		if x then
			spot, source = findSpot(r, x, z)
		elseif known then
			-- The way to the dock was measured once, so there is nothing to look for.
			spot, source = Vector3.new(known[1], known[2], known[3]), "saved dock"
		else
			spot, source = findDock(r)
			if not spot then spot, source = findLanding(r) end
		end
		if not A.alive then return false, "unloaded" end
		if not spot then return false, x and "No dry ground there" or "No safe ground at " .. r.name end
		if guarded(spot) then return false, "The game guards that area" end
		local late, char, hum = travelBlock()
		if late then return false, late end
		if cfg.cast then A.controls.cast:Set(false) end
		hum:UnequipTools()
		task.wait()
		local root, from = char.PrimaryPart, char:GetPivot()
		if not land(char, spot) then
			char:PivotTo(from)
			return false, "The ground at " .. r.name .. " did not load, so you are back"
		end
		log(string.format("travel to %s, %s", r.name, source))
		-- The game can still pull you back a moment later.
		A.trips = (A.trips or 0) + 1
		local trip = A.trips
		task.delay(1.2, function()
			if A.alive and A.trips == trip and not A.travelling and root.Parent and (root.Position - from.Position).Magnitude < 30 and (spot - from.Position).Magnitude > 90 then
				wake()
				notify("The game moved you back")
			end
		end)
		return true, r.name
	end)
	A.travelling = false
	if not ok then
		log("travel error", moved)
		moved, why = false, "Travel failed, see the console"
	end
	if A.alive then notify(moved and "Arrived at " .. why or why) end
	return moved, why
end

-- Pictures of the sea from above, made once from the real ground. x, z, w, d is the part of the world a picture shows.
-- Each one downloads the first time you need it and stays in the fisch_map folder.
--@map
A.seaMap = {
	sheets = {
		["World"] = { file = "world-698b11.png", bytes = 644413, x = -4176.4, z = -2894.9, w = 10737.8, d = 6301.7 },
		["Moosewood"] = { file = "moosewood-4bd99a.png", bytes = 739771, x = 72, z = -172.1, w = 890.4, d = 892.8 },
		["Roslit"] = { file = "roslit-9c2d0b.png", bytes = 757237, x = -2311.6, z = -115.2, w = 1255.2, d = 1110.5 },
		["Terrapin"] = { file = "terrapin-99d9ab.png", bytes = 863803, x = -469.7, z = 1447.1, w = 1054.9, d = 985.2 },
		["Mushgrove"] = { file = "mushgrove-01126e.png", bytes = 486694, x = 2015.3, z = -1468, w = 1292.2, d = 1439 },
		["Sunstone"] = { file = "sunstone-9310b1.png", bytes = 790244, x = -1522.8, z = -1564.9, w = 949.1, d = 799.1 },
		["Everturn Forest"] = { file = "everturn-forest-57f6b3.png", bytes = 459730, x = 2199.3, z = -2834.9, w = 552, d = 640.8 },
		["Snowcap"] = { file = "snowcap-0059c7.png", bytes = 758774, x = 2137.1, z = 1979.7, w = 1393.9, d = 1366 },
		["Statue Of Sovereignty"] = { file = "statue-of-sovereignty-6478b6.png", bytes = 196468, x = -387.3, z = -1471, w = 709.8, d = 672.6 },
		["Forsaken Shores"] = { file = "forsaken-shores-9f9a2d.png", bytes = 755013, x = -3812, z = 920.1, w = 1591.2, d = 1414.1 },
		["Ancient Isle"] = { file = "ancient-isle-53cc0d.png", bytes = 696842, x = 5388.5, z = -463.7, w = 1108.6, d = 1605.1 },
		["Castaway Cliffs"] = { file = "castaway-cliffs-674669.png", bytes = 879848, x = -49.6, z = -2456.9, w = 1019.1, d = 1036.4 },
		["Lost Jungle"] = { file = "lost-jungle-06cce3.png", bytes = 1322796, x = -3235.6, z = -2550.3, w = 950.2, d = 882.4 },
		["The Arch"] = { file = "the-arch-c4107c.png", bytes = 308746, x = 700, z = -1646.6, w = 765, d = 706.2 },
		["The Laboratory"] = { file = "the-laboratory-5fb030.png", bytes = 145456, x = -2193.9, z = -734.3, w = 499.8, d = 445.2 },
		["Grand Reef"] = { file = "grand-reef-d277ff.png", bytes = 486245, x = -4116.4, z = -36.6, w = 996.3, d = 1077.5 },
		["Harvesters Spike"] = { file = "harvesters-spike-b514a6.png", bytes = 63151, x = -1493.4, z = 1383.1, w = 379.2, d = 373.8 },
		["Birch Cay"] = { file = "birch-cay-53fa15.png", bytes = 197084, x = 1457.1, z = -2686.6, w = 567.6, d = 535.8 },
		["Haddock Rock"] = { file = "haddock-rock-d78b3c.png", bytes = 87609, x = -839.7, z = -755.7, w = 568.8, d = 592.8 },
		["Earmark Island"] = { file = "earmark-island-e38c39.png", bytes = 94972, x = 1013.9, z = 304.8, w = 437.4, d = 460.2 },
	},
	people = {
		{ "Agaric", 2601, -729, 132 },
		{ "Alfredrickus", -1501, 769, 142 },
		{ "Analyst Archaeologist", 6086, 277, 195 },
		{ "Ancient Isle Angler", 5738, -52, 177 },
		{ "Ancient Shipwright", 6294, 889, 134 },
		{ "Ancient Skin Merchant", 6029, 266, 192 },
		{ "Appraiser", 453, 207, 151 },
		{ "Apprentice Archaeologist", 6088, 283, 195 },
		{ "Architect Brickshell", -1932, -433, 222 },
		{ "Ashe", -1710, 729, 150 },
		{ "Astronomer Vega", -1878, -414, 222 },
		{ "Axel", -971, -1067, 199 },
		{ "Bazaar Guard", 689, 323, 135 },
		{ "Brindle Oakshade", 2514, -2517, 129 },
		{ "Builder Archaeologist", 5551, -315, 169 },
		{ "Caleia", 979, -1231, 131 },
		{ "Callie", 378, 378, 135 },
		{ "Captain Ahab", 422, 300, 140 },
		{ "Captain Neptune", -3821, 580, 131 },
		{ "Carl", -2796, -1905, 160 },
		{ "Castaway Cliffs Shipwright", 706, -1691, 134 },
		{ "Chiseler", 6087, 295, 195 },
		{ "Chloe", -920, -1049, 204 },
		{ "Claudia", -8, -1066, 157 },
		{ "Cole", -21, -1136, 136 },
		{ "Construction Jim", -1938, -471, 222 },
		{ "Construction Lead", -944, -970, 219 },
		{ "Construction Sam", -1818, -522, 128 },
		{ "Construction Steel", -1999, -463, 253 },
		{ "Construction Worker", -932, -975, 241 },
		{ "Crazy Stylist", 663, 296, 168 },
		{ "Crew Architect", 622, 240, 164 },
		{ "Crew Herald", 604, 212, 161 },
		{ "Crew Overseer", 606, 232, 161 },
		{ "Daily Challenger", 625, 212, 161 },
		{ "Daily Shopkeeper", 224, 16, 139 },
		{ "Daisy", 562, 208, 167 },
		{ "Dave", 1078, -1225, 307 },
		{ "Dead Man Joe", -2949, 1625, 182 },
		{ "DevstringGoggobite", 5525, -277, 161 },
		{ "Diggity Dredge", 277, -2091, 210 },
		{ "Disco Dan", -1062, -937, 205 },
		{ "Doug", -1868, -602, 225 },
		{ "Drew", -36, -1105, 140 },
		{ "Everturn Shipwright", 2395, -2304, 135 },
		{ "Explorer", -2756, -2075, 157 },
		{ "Explorer Archaeologist", 5972, 237, 259 },
		{ "Forsaken Shipwright", -2674, 1830, 128 },
		{ "Forsaken Shores Angler", -2702, 1798, 165 },
		{ "Forsaken Skin Merchant", -2564, 1645, 146 },
		{ "Forsaken1", -3818, 574, 134 },
		{ "Forsaken2", -3815, 578, 134 },
		{ "Forsaken3", -3806, 572, 136 },
		{ "Furnisher", -980, -1001, 224 },
		{ "Gatherer Archaeologist", 6028, 299, 195 },
		{ "Grand Reef Shipwright", -3643, 773, 129 },
		{ "Harris", -3809, 567, 133 },
		{ "Henry", 484, 236, 152 },
		{ "Idle Fishing NPC 1", 72, 2139, 133 },
		{ "Idle Fishing NPC 2", -1779, 648, 148 },
		{ "Idle Fishing NPC 2.5", -1779, 653, 148 },
		{ "Idle Fishing NPC 3", -1429, 686, 133 },
		{ "Idle Fishing NPC Terrapin", -71, 2037, 133 },
		{ "Jack", -181, 1950, 146 },
		{ "Jack Marrow", -2830, 1517, 211 },
		{ "Jim", -2695, -2219, 219 },
		{ "John", -2890, -2078, 253 },
		{ "Jolly Zach", 319, -1835, 197 },
		{ "Joseph", -925, -1056, 185 },
		{ "Kenith", -1143, -1077, 135 },
		{ "Laboratory Shipwright", -1823, -437, 131 },
		{ "Lantern Keeper", -1763, 526, 130 },
		{ "Lost Jungle Shipwright", -2373, -2047, 132 },
		{ "LostJungleAngler", -2726, -2186, 226 },
		{ "Lucas", 449, 181, 182 },
		{ "Man Working On Rowboat", -1446, 702, 135 },
		{ "Marina", 68, -1041, 159 },
		{ "Marlon Friend", 358, 200, 132 },
		{ "Merlin", -950, -991, 222 },
		{ "Mermaid", -3552, 568, 130 },
		{ "Meteoriticist", 5922, 596, 262 },
		{ "Minish", -1322, 1541, 140 },
		{ "Moosewood Angler", 480, 302, 151 },
		{ "Moosewood Shipwright", 358, 258, 134 },
		{ "Moosewood Skin Merchant", 416, 189, 132 },
		{ "Mushgrove Guard", 2521, -891, 160 },
		{ "Mushgrove Shipwright", 2775, -622, 143 },
		{ "Mushgrove Skin Merchant", 2643, -708, 127 },
		{ "Oddie", -937, -923, 199 },
		{ "Old Man", -1430, 717, 131 },
		{ "Oliver", -2973, -2160, 144 },
		{ "Orc", -1848, 166, 166 },
		{ "Paul", 375, 322, 134 },
		{ "Phineas", 470, 278, 151 },
		{ "Quiet Synph", 566, 354, 152 },
		{ "Red Marlins", 432, -1785, 200 },
		{ "Rhea", -1038, -1116, 203 },
		{ "RoRed", -1922, 121, 260 },
		{ "Roslit Angler", -1513, 686, 140 },
		{ "Roslit Shipwright", -1452, 745, 133 },
		{ "Roslit Skin Merchant", -1626, 616, 130 },
		{ "Sangry", 632, -1862, 157 },
		{ "Sarah", -2673, -2022, 144 },
		{ "Snowcap Shipwright", 2944, 2398, 137 },
		{ "Snowcap Skin Merchant", 2652, 2538, 138 },
		{ "Sophisticated Glorp", -1717, 489, 155 },
		{ "Sprout", -2578, -2078, 156 },
		{ "Statue Shipwright", 23, -1007, 135 },
		{ "Sunstone Angler", -886, -1119, 134 },
		{ "Sunstone Shipwright", -945, -1116, 131 },
		{ "Terrapin Angler", -152, 1951, 144 },
		{ "Terrapin Shipwright", -228, 1915, 143 },
		{ "Thalor Virewood", 2396, -2444, 146 },
		{ "Thomas", -952, -923, 199 },
		{ "Todd", 495, 221, 159 },
		{ "Totem Carver", -1027, -936, 204 },
		{ "Trade Plaza Traveler", 354, 330, 135 },
		{ "Tyler", -2793, -1886, 160 },
		{ "Weekly Challenger", 629, 217, 161 },
		{ "Wilson", 2941, 2570, 281 },
		{ "Zoe", -2820, -1781, 185 },
	},
	-- Where you arrive at each island, measured in the game.
	landings = {
		["Moosewood"] = { 316.8, 134.0, 218.2 },
		["Roslit"] = { -2035.1, 142.6, 574.8 },
		["Terrapin"] = { -248.2, 136.5, 1850.6 },
		["Mushgrove"] = { 2790.5, 140.1, -626.3 },
		["Sunstone"] = { -891.5, 134.0, -1110.8 },
		["Everturn Forest"] = { 2338.7, 138.5, -2315.7 },
		["Snowcap"] = { 2609.0, 142.2, 2475.6 },
		["Statue Of Sovereignty"] = { 17.1, 135.4, -1011.1 },
		["Forsaken Shores"] = { -2426.2, 133.9, 1449.7 },
		["Ancient Isle"] = { 6260.5, 137.4, 261.7 },
		["Castaway Cliffs"] = { 611.5, 132.7, -1702.3 },
		["Lost Jungle"] = { -2378.6, 132.4, -2067.0 },
		["The Arch"] = { 917.5, 149.4, -1293.5 },
		["The Laboratory"] = { -1792.9, 134.3, -499.4 },
		["Grand Reef"] = { -3565.6, 142.4, 466.4 },
		["Harvesters Spike"] = { -1254.8, 138.1, 1554.2 },
		["Birch Cay"] = { 1737.9, 143.4, -2435.2 },
		["Haddock Rock"] = { -547.8, 155.0, -472.3 },
		["Earmark Island"] = { 1232.6, 141.0, 534.9 },
	},
	docks = {
		{ "Moosewood", 301, 256 },
		{ "Roslit", -2035, 520 },
		{ "Terrapin", -253, 1856 },
		{ "Mushgrove", 2810, -570 },
		{ "Mushgrove", 2375, -740 },
		{ "Sunstone", -930, -1098 },
		{ "Everturn Forest", 2363, -2289 },
		{ "Snowcap", 2569, 2476 },
		{ "Snowcap", 2943, 2325 },
		{ "Statue Of Sovereignty", 71, -999 },
		{ "Forsaken Shores", -2448, 1507 },
		{ "Ancient Isle", 6290, 235 },
		{ "Ancient Isle", 5481, 535 },
		{ "Ancient Isle", 5911, -91 },
		{ "Castaway Cliffs", 633, -1652 },
		{ "Lost Jungle", -2391, -1968 },
		{ "The Laboratory", -1719, -480 },
		{ "The Laboratory", -1935, -266 },
		{ "Grand Reef", -3581, 413 },
		{ "Grand Reef", -3775, 410 },
		{ "Grand Reef", -3607, 769 },
	},
}
--@end
function A.mapPicture(name)
	local sheet = A.seaMap.sheets[name]
	if not sheet or not getcustomasset then return nil end
	local path = "fisch_map/" .. sheet.file
	local ok, old = pcall(readfile, path)
	if not ok or #old ~= sheet.bytes then
		local data = game:HttpGet("https://raw.githubusercontent.com/oxicodona612/Orchard-Scripts/main/fisch/map/" .. sheet.file)
		if #data ~= sheet.bytes then error("the map picture of " .. name .. " is incomplete") end
		pcall(makefolder, "fisch_map")
		writefile(path, data)
	end
	return getcustomasset(path)
end

---------------------------------------------------------------- inventory worth

local Inventory = Data.InventoryReplicator

-- SellFish with true only returns the price. The backpack tooltip makes the same call. Stacks hold one weight.
-- sellable = true counts only what a merchant takes: no favourites, and only the rarities you turned on in the
-- game's own Auto-sell Preferences. Crates have their own switch there.
local function inventoryWorth(sellable)
	local total, count, kept = 0, 0, 0 -- kept is the part your favorites and preferences hold back
	local prefs = Data.PlayerDataReplicator:TryIndex({ "Settings", "autosell" }) or {}
	for _, item in Inventory:TryIndex({ "Inventory" }) or {} do
		local fish = FishLib[item.name]
		local keep = item.sub and fish and (item.sub.Favourited or prefs[fish.IsCrate and "Crates" or fish.Rarity] ~= true)
		if item.sub and fish and not (sellable and keep) then
			local ok, price = pcall(Fishing.SellFish, Fishing, player, item, true)
			if ok and price then
				local n = item.sub.Stack or 1
				total += math.ceil(price) * n
				count += n
				if keep then kept += math.ceil(price) * n end
			end
		end
	end
	return total, count, kept
end
A.inventoryWorth = inventoryWorth

-- Event fish only. The wiki's Peppermint values are the C$ price divided by 500.
-- Relics are left out, because the quests need them.
function A.mintWorth()
	local total = 0
	for _, item in Inventory:TryIndex({ "Inventory" }) or {} do
		local f = item.sub and FishLib[item.name]
		if f and f.From == "Fischmas 3" and not item.name:find("Relic") then
			local ok, price = pcall(Fishing.SellFish, Fishing, player, item, true)
			if ok and price then total += price * (item.sub.Stack or 1) end
		end
	end
	return math.floor(total / 500)
end

---------------------------------------------------------------- sell all

-- Merchants load only near you, so these are their places. Each entry is checked against the live merchant on arrival.
local MERCHANTS = {
	["Sea 1"] = {
		Vector3.new(466, 151, 224), Vector3.new(-1459, 133, 672), Vector3.new(-930, 131, -1105), Vector3.new(2718, 157, 2374),
		Vector3.new(-2509, 133, 1583), Vector3.new(6081, 195, 309), Vector3.new(-983, -245, -2693), Vector3.new(-1658, -214, -2819),
	},
	["Sea 2"] = { Vector3.new(162, 116, 707) },
}

local silent = {} -- merchants that did not answer, asked last from then on

local function merchantNear(p)
	local folder = workspace.world.npcs:FindFirstChild("Merchants")
	for _, m in folder and folder:GetChildren() or {} do
		if m:GetAttribute("NpcType") == "Merchant" and (m:GetPivot().Position - p).Magnitude < 40 then return m end
	end
	return nil
end

-- A spot on the floor within talking range, with nothing between you and the merchant.
local function standBy(m)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character }
	params.RespectCanCollide = true
	local at = m:GetPivot()
	for a = 0, 345, 15 do
		local dir = ((at.Rotation * CFrame.Angles(0, math.rad(a), 0)).LookVector * Vector3.new(1, 0, 1)).Unit
		local floor = workspace:Raycast(at.Position + dir * 4.5, Vector3.new(0, -7, 0), params)
		if floor and floor.Normal.Y > 0.8 and not workspace:Raycast(at.Position + dir * 1.5, dir * 4, params) then
			local p = floor.Position + Vector3.new(0, 3.2, 0)
			return CFrame.lookAt(p, Vector3.new(at.X, p.Y, at.Z))
		end
	end
	return nil
end

-- Remembers where you stand. On a boat it keeps your place on the plank under you, since the boat drifts while you are away.
-- The boat's own centre is no use here, it jumps as parts load.
local function rememberPlace(root)
	local home = root.CFrame
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character }
	params.RespectCanCollide, params.IgnoreWater = true, true
	local under = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params)
	local boats = workspace.active:FindFirstChild("boats")
	local plank = under and boats and under.Instance:IsDescendantOf(boats) and under.Instance
	if not plank then return function() return home end end
	local rel = plank.CFrame:ToObjectSpace(home)
	return function()
		if plank:IsDescendantOf(workspace) then home = plank.CFrame * rel end
		return home
	end
end

local function floorUnder(root)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character }
	params.RespectCanCollide, params.IgnoreWater = true, true
	return workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params) ~= nil
end

-- Brings you home and holds you in place until the floor is back. A fall into deep water kills you and costs money,
-- so with no floor you go to the safe spot instead.
local function settle(char, root, goHome, hadFloor, safe)
	if not hadFloor then
		char:PivotTo(goHome())
		return true
	end
	local t0, firm = os.clock(), 0
	root.Anchored = true
	while os.clock() - t0 < 15 do
		char:PivotTo(goHome())
		task.wait(0.1)
		firm = floorUnder(root) and firm + 1 or 0
		if firm >= 4 then
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = false
			-- Watches the landing for a second and catches a fall.
			local t1, fell = os.clock(), false
			while os.clock() - t1 < 1 and not fell do
				task.wait()
				fell = root.Position.Y < goHome().Y - 3
			end
			if not fell then return true end
			root.Anchored, firm = true, -10
		end
	end
	char:PivotTo(safe)
	task.wait(0.3)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = false
	return false
end

-- Talks to the merchant and returns the offer and the sell option, straight from the talk menu.
local function askMerchant(m)
	local talk
	local c = RS.events.dialogstart.OnClientEvent:Connect(function(npc, _, d)
		if type(npc) == "table" and npc.npc == m then talk = { npc, d } end
	end)
	for _ = 1, 3 do
		local prompt = m:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then fireproximityprompt(prompt) end
		local t0 = os.clock()
		while not talk and os.clock() - t0 < 1.2 do task.wait(0.05) end
		if talk then break end
	end
	c:Disconnect()
	for _, line in talk and talk[2].dialog or {} do
		for _, choice in line.choices or {} do
			if choice.run == RS.events.SellAll then
				local offer = choice.text:gsub("<[^>]->", ""):match("([%d,]+) C%$")
				return offer and tonumber((offer:gsub(",", ""))), function() return choice.run:InvokeServer(talk[1]) end
			end
		end
	end
	return nil
end

-- look = true makes the whole trip and reads the offer, but sells nothing.
function A.sellAll(look)
	if A.travelling or A.selling then return false, "busy" end
	A.selling = true
	local ok, sold, why = pcall(function()
		local expect = inventoryWorth(true)
		if expect <= 0 then return false, "Your sell preferences keep everything you carry" end
		-- Lets a catch finish first. Auto cast waits while A.selling is on.
		local t0 = os.clock()
		local block, char, hum = travelBlock()
		while block == "Finish your catch first" and os.clock() - t0 < 40 and A.alive do
			task.wait(0.2)
			block, char, hum = travelBlock()
		end
		if block then return false, block end
		-- The trip back would land in an area the game guards against teleports.
		if guarded(char.PrimaryPart.Position) then return false, "Leave this area first, the game guards it" end

		local root = char.PrimaryPart
		local world = require(RS.client.legacyControllers.WorldController):GetCurrentWorldIndex()
		local list = table.clone(MERCHANTS[world] or {})
		table.sort(list, function(a, b)
			if silent[a] ~= silent[b] then return not silent[a] end
			return (a - root.Position).Magnitude < (b - root.Position).Magnitude
		end)
		if #list == 0 then return false, "No merchant known in this sea" end

		A.travelling = true
		local tool = char:FindFirstChildOfClass("Tool")
		local goHome, hadFloor = rememberPlace(root), floorUnder(root)
		local safe
		local left, result, message = false, false, "No merchant answered, nothing sold"
		local fine, err = pcall(function()
			for i = 1, math.min(3, #list) do
				if guarded(list[i]) then continue end
				if not A.alive then return end
				local m = merchantNear(list[i])
				if not m then
					streamAround(list[i], 3)
					m = merchantNear(list[i])
				end
				if not left then hum:UnequipTools() end
				left = true
				root.AssemblyLinearVelocity = Vector3.zero
				if not m then
					-- Still not loaded. Holds you in place there until the ground and the merchant arrive.
					root.Anchored = true
					char:PivotTo(CFrame.new(list[i] + Vector3.new(0, 4, 0)))
					local t1 = os.clock()
					while not m and os.clock() - t1 < 8 do
						task.wait(0.1)
						m = merchantNear(list[i])
					end
					task.wait(0.2)
				end
				local spot = m and standBy(m)
				if spot then
					safe = spot
					char:PivotTo(spot)
				end
				root.Anchored = false
				if not spot then continue end
				task.wait(0.6)
				local offer, sell = askMerchant(m)
				log(string.format("%s offers %s, expected %d", m.Name, tostring(offer), expect))
				silent[list[i]] = not sell or nil
				if not sell then continue end
				if look then
					result, message = true, offer
					return
				end
				-- A higher offer means the merchant takes more than your preferences allow.
				if not offer then
					message = "The merchant's price was not readable, nothing sold"
					return
				end
				if offer > expect * 1.02 + 100 then
					message = string.format("The merchant wants %s C$ of fish, your preferences allow %s. Nothing sold", commas(offer), commas(expect))
					return
				end
				if offer == 0 then
					message = "The merchant found nothing to sell"
					return
				end
				local done, answer = false, nil
				task.spawn(function()
					local fineSell, r = pcall(sell)
					done, answer = true, fineSell and r
				end)
				local t2 = os.clock()
				while not done and os.clock() - t2 < 6 do task.wait(0.05) end
				-- The inventory itself tells what left, so a slow answer still counts.
				local rest = inventoryWorth(true)
				while rest >= expect and os.clock() - t2 < 8 and answer ~= false do
					task.wait(0.1)
					rest = inventoryWorth(true)
				end
				if rest < expect then
					result, message = true, "Sold for " .. commas(offer or expect - rest) .. " C$"
				else
					message = "The merchant sold nothing"
				end
				return
			end
		end)
		if not fine then
			log("sell error", err)
			message = "Selling failed, see the console"
		end
		if left and char.Parent and hum.Health > 0 then
			root.AssemblyLinearVelocity = Vector3.zero
			if not settle(char, root, goHome, hadFloor, safe or goHome()) then
				message ..= ". Your spot did not load, so you are at the merchant"
			end
			if tool and tool.Parent == player.Backpack then hum:EquipTool(tool) end
		end
		root.Anchored = false
		return result, message
	end)
	A.selling, A.travelling = false, false
	if not ok then
		log("sell error", sold)
		sold, why = false, "Selling failed, see the console"
	end
	if A.alive and not look then
		log(why)
		notify(why)
	end
	return sold, why
end

---------------------------------------------------------------- swimming

local endSwim -- puts everything back on unload
do
	local ATTRIBUTE, NORMAL = "TrenchRunningEnhancer", 16
	local char, applied, base
	local function fastSwim(on)
		if player.Character ~= char then char, applied, base = player.Character, nil, nil end
		if not char then return end
		local now = char:GetAttribute(ATTRIBUTE)
		if now ~= applied then base = now end -- the game set it itself, so keep that part
		local want = on and math.round(NORMAL * (cfg.swimSpeed - 1)) + (base or 0) or base
		if now ~= want then char:SetAttribute(ATTRIBUTE, want) end
		applied = want
	end

	-- Plain gliders fly at your walk speed plus the GliderSpeed attribute. Camera gliders build momentum up to a limit.
	-- The game switches boosts off in glider races, and so does this.
	local Glider = require(RS.client.legacyControllers.Items.GliderController)
	local tuned, top = nil, nil -- tuned = { data, its own MaxMomentum, its own VerticalMomentumFactor }
	local function fastGlide(on)
		local g, c = Glider.ActiveGlider, player.Character
		local fast = on and g and not player:GetAttribute("FairGlider")
		if tuned and (not fast or tuned[1] ~= g) then
			tuned[1].MaxMomentum, tuned[1].VerticalMomentumFactor = tuned[2], tuned[3]
			tuned = nil
		end
		if not g or not c or not c.PrimaryPart then
			if top then log(string.format("glide top speed %d studs a second", top)) end
			top = nil
			return
		end
		if g.UseCameraPhysics then
			if fast then
				tuned = tuned or { g, g.MaxMomentum, g.VerticalMomentumFactor }
				g.MaxMomentum, g.VerticalMomentumFactor = tuned[2] * cfg.glideSpeed, tuned[3] * cfg.glideSpeed
			end
		else
			local want = g.SpeedBoost + (fast and (NORMAL + g.SpeedBoost) * (cfg.glideSpeed - 1) or 0)
			if c:GetAttribute("GliderSpeed") ~= want then c:SetAttribute("GliderSpeed", want) end
		end
		top = math.max(top or 0, (c.PrimaryPart.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude)
	end

	local State = Enum.HumanoidStateType
	local BLOCK = { State.Swimming, State.Freefall, State.FallingDown, State.Jumping }
	local LOW, FULL = 45, 97
	local Resources = require(RS.client.legacyControllers.EnvironmentResourceController).ResourceData
	local Controls = require(player.PlayerScripts:WaitForChild("PlayerModule")):GetControls()

	-- Air left in percent, and what the server takes per second.
	function A.air()
		local o = Resources.Oxygen
		if not o or not o.LastUpdate then return 100, 0 end
		local passed = math.clamp(workspace:GetServerTimeNow() - o.LastUpdate, 0, 1)
		return math.clamp((o.ServerValue - passed * o.DrainRate) / o.Max * 100, 0, 100), o.DrainRate
	end

	-- Where your keys point, seen from the camera, the way the game steers a swimmer.
	function A.steer()
		local dir = workspace.CurrentCamera.CFrame:VectorToWorldSpace(Controls:GetMoveVector())
		return dir.Magnitude > 1 and dir.Unit or dir
	end

	local function inWater(root)
		local sensor = root:FindFirstChildWhichIsA("BuoyancySensor")
		return not sensor or sensor.FullySubmerged or sensor.TouchingSurface or sensor:GetAttribute("InFakeWater") == true
	end

	local breath, nextBreath = nil, 0
	local function stopBreath()
		if not breath then return end
		for _, s in BLOCK do breath.hum:SetStateEnabled(s, breath.was[s]) end
		if inWater(breath.root) then breath.hum:ChangeState(State.Swimming) end
		breath, A.breathing = nil, false
		nextBreath = os.clock() + 0.3
	end

	table.insert(conns, RunService.PreSimulation:Connect(function()
		local c = player.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c.PrimaryPart
		if breath and (breath.hum ~= hum or not root) then breath, A.breathing = nil, false end
		if not hum or not root then return end
		local left, drain = A.air()
		if not breath then
			if cfg.air and left < LOW and drain > 0 and os.clock() >= nextBreath and hum.Health > 0
				and hum:GetState() == State.Swimming and not root.Anchored then
				breath = { hum = hum, root = root, was = {}, at = os.clock(), speed = hum.WalkSpeed * 0.82 }
				for _, s in BLOCK do
					breath.was[s] = hum:GetStateEnabled(s)
					hum:SetStateEnabled(s, false)
				end
				A.breathing = true
				A.breaths += 1
			else
				return
			end
		end
		if not cfg.air or left >= FULL or hum.Health <= 0 or root.Anchored or os.clock() - breath.at > 3 or not inWater(root) then
			return stopBreath()
		end
		if hum:GetState() ~= State.Running then hum:ChangeState(State.Running) end
		root.AssemblyLinearVelocity = A.hold and A.holdPull(root) or A.steer() * breath.speed
	end))
	A.breaths = 0

	-- The server freezes you when your client reports that you touch the water's part. With touch off on those parts
	-- nothing gets reported. Fishing does not use touch, so it works as before.
	local frozen = {}
	local function thaw(part)
		if cfg.noFreeze and part:IsA("BasePart") and frozen[part] == nil then
			frozen[part] = part.CanTouch
			part.CanTouch = false
		end
	end
	function A.thaw(on)
		if on then
			for _, part in CollectionService:GetTagged("FreezingWater") do thaw(part) end
		else
			for part, was in frozen do part.CanTouch = was end
			table.clear(frozen)
		end
	end
	table.insert(conns, CollectionService:GetInstanceAddedSignal("FreezingWater"):Connect(thaw))
	table.insert(conns, CollectionService:GetInstanceRemovedSignal("FreezingWater"):Connect(function(part) frozen[part] = nil end))
	A.thaw(cfg.noFreeze)

	local nextSwim = 0
	table.insert(conns, RunService.Heartbeat:Connect(function()
		wake()
		if os.clock() < nextSwim then return end
		nextSwim = os.clock() + 0.2
		fastSwim(cfg.swim)
		fastGlide(cfg.glide)
	end))

	endSwim = function()
		stopBreath()
		fastSwim(false)
		fastGlide(false)
	end
end

---------------------------------------------------------------- infinite jump and click teleport

local clickTo
do
	local UIS = game:GetService("UserInputService")
	local State = Enum.HumanoidStateType
	-- Replaceable, so a test can press keys.
	function A.jumpDown() return UIS:IsKeyDown(Enum.KeyCode.Space) and not UIS:GetFocusedTextBox() end
	function A.ctrlDown()
		if UIS:GetFocusedTextBox() then return false end
		return UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
	end

	local held = false
	table.insert(conns, RunService.Heartbeat:Connect(function()
		wake()
		local down = A.jumpDown()
		local pressed = down and not held
		held = down
		if not pressed or not cfg.jump then return end
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		-- The first jump is the game's own. A jump power of 0 means the game locks you, during a catch for example.
		if not hum or hum.Health <= 0 or hum.JumpPower <= 0 then return end
		local state = hum:GetState()
		if state == State.Freefall or state == State.Jumping then hum:ChangeState(State.Jumping) end
	end))

	local REACH = 5000
	local function spotUnder(x, y)
		local ray = workspace.CurrentCamera:ViewportPointToRay(x, y)
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		local skip = { player.Character, workspace:FindFirstChild("zones") }
		for _ = 1, 12 do
			params.FilterDescendantsInstances = skip
			local hit = workspace:Raycast(ray.Origin, ray.Direction * REACH, params)
			if not hit then return nil end
			local part = hit.Instance
			if part == workspace.Terrain or part.Transparency < 0.95 then
				local n = hit.Normal
				-- On top of floors, clear of walls and ceilings.
				return hit.Position + (n.Y > 0.5 and Vector3.new(0, 3.2, 0) or n * 3)
			end
			table.insert(skip, part) -- invisible walls
		end
		return nil
	end

	local function overButton(x, y)
		local inset = game:GetService("GuiService"):GetGuiInset().Y
		for _, o in player.PlayerGui:GetGuiObjectsAtPosition(x, y - inset) do
			if o:IsA("GuiButton") and o.Visible then return true end
		end
		return false
	end

	local nextClick = 0
	function clickTo(x, y)
		if not cfg.clickTp or not A.ctrlDown() or os.clock() < nextClick or overButton(x, y) then return end
		nextClick = os.clock() + 0.25
		if A.travelling or A.selling then return end
		local block, char, hum = travelBlock(true)
		if block then return notify(block) end
		local spot = spotUnder(x, y)
		if not spot then return notify("Nothing to stand on there") end
		if A.barred(spot) then return notify("The game guards that area") end
		if A.deadly(spot) then return notify("That spot kills you") end
		local root = char.PrimaryPart
		-- Putting the tool away drops the cast that this same click started.
		local tool = char:FindFirstChildOfClass("Tool")
		if tool then hum:UnequipTools() end
		root.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(CFrame.new(spot) * root.CFrame.Rotation)
		A.lastClick = spot
		if tool then
			task.delay(0.3, function()
				if A.alive and tool.Parent == player.Backpack and not char:FindFirstChildOfClass("Tool") then hum:EquipTool(tool) end
			end)
		end
	end

	-- A Mac reports Ctrl + click as a right click, so a short right click without a drag counts too.
	local tapAt, tapX, tapY
	table.insert(conns, UIS.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			tapAt = os.clock()
			tapX, tapY = A.ui.mouseAt()
		end
	end))
	table.insert(conns, UIS.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton2 or not tapAt then return end
		local x, y = A.ui.mouseAt()
		local quick = os.clock() - tapAt < 0.3 and math.abs(x - tapX) + math.abs(y - tapY) < 8
		tapAt = nil
		if quick and not A.ui:Covers(x, y) and not A.ui:_hit(x, y) then clickTo(x, y) end
	end))
end

---------------------------------------------------------------- auto harpoon

do
	-- Things near a point that hurt you: kill zones, sea mines, lava, and fish with contact damage.
	local function dangers(p, reach)
		local list = {}
		for _, part in CollectionService:GetTagged("KillPart") do
			if part:IsA("BasePart") then table.insert(list, { part = part, gap = 12 }) end
		end
		for _, part in workspace:GetPartBoundsInRadius(p, reach) do
			if part.Parent and part.Parent.Name == "SeaMine" and part.Name == "Hitbox" then
				table.insert(list, { part = part, gap = 28 })
			elseif part.Name:lower():find("lava") then
				table.insert(list, { part = part, gap = 10 })
			end
		end
		for name, e in swimming() do
			if FishLib[name] and FishLib[name].ContactDamage then
				for _, x in e.list do table.insert(list, { part = x.box, gap = 14 }) end
			end
		end
		return list
	end
	local function hurts(p, list)
		for _, d in list do
			local l, half = d.part.CFrame:PointToObjectSpace(p), d.part.Size / 2
			local out = Vector3.new(math.max(math.abs(l.X) - half.X, 0), math.max(math.abs(l.Y) - half.Y, 0), math.max(math.abs(l.Z) - half.Z, 0))
			if out.Magnitude < d.gap then return true end
		end
		return false
	end
	function A.deadly(p) return hurts(p, dangers(p, 45)) end

	local function blocked(from, to)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { player.Character, workspace.zones, workspace.active.roamingFish }
		params.RespectCanCollide, params.IgnoreWater = true, true
		return workspace:Raycast(from, to - from, params) ~= nil
	end
	local function sees(p, fish) return not blocked(p, fish) and not blocked(fish, p) end

	-- trail holds your start and every spot reached from it. A new spot counts only when open space leads to it from one
	-- of those, so you never pass a wall. The cast is 3 studs wide, so seams between parts do not count as open.
	local function linked(trail, p)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { player.Character, workspace.zones, workspace.active.roamingFish }
		params.RespectCanCollide, params.IgnoreWater = true, true
		local function open(a, b)
			local d = b - a
			return d.Magnitude < 250 and not workspace:Spherecast(a, 1.5, d, params) and not workspace:Spherecast(b, 1.5, -d, params)
		end
		for i = #trail, 1, -1 do
			if open(trail[i], p) then return true end
		end
		-- No straight way, so it tries one corner: over the top of what is between, from your start and the latest spots.
		for i = #trail, 1, -1 do
			if i == 1 or i > #trail - 4 then
				local t = trail[i]
				local top = math.max(t.Y, p.Y)
				for _, y in { top, top + 25 } do
					local over, above = Vector3.new(p.X, y, p.Z), Vector3.new(t.X, y, t.Z)
					if open(over, p) and open(t, over) then return true end
					if open(t, above) and open(above, p) then return true end
				end
			end
		end
		return false
	end
	A.linked = linked

	-- Returns "stay" when you hit the fish from where you are, or the nearest open spot around it, or nil.
	-- With a trail, the spot has to be linked to it.
	local AROUND = { Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0), Vector3.new(0, 0, 4), Vector3.new(0, 0, -4), Vector3.new(0, 4.5, 0), Vector3.new(0, -4.5, 0) }
	local function standFor(root, fish, range, trail)
		local list, here = dangers(fish, 90), root.Position
		local d = (here - fish).Magnitude
		if d > 10 and d < range * 0.75 and sees(here + Vector3.new(0, 1, 0), fish) and not hurts(here, list) then return "stay" end
		local best, score
		local tries = 36 -- a fish behind a wall is given up after this many spots
		for _, r in { 24, 34, 16, 45 } do
			if r <= range * 0.7 then
				for _, up in { 0.3, 0.05, 0.7, -0.25 } do
					for i = 0, 11 do
						local a = i * math.pi / 6
						local p = fish + Vector3.new(math.cos(a) * math.cos(up), math.sin(up), math.sin(a) * math.cos(up)) * r
						local v = (p - here).Magnitude
						if (not score or v < score) and not hurts(p, list) and not A.barred(p) and sees(p, fish) then
							local open = true
							for _, o in AROUND do
								if blocked(p, p + o) then open = false break end
							end
							if open and trail then
								open = tries > 0 and linked(trail, p)
								if not open then tries -= 1 end
							end
							if open then best, score = p, v end
						end
					end
				end
			end
			if best then return best end
		end
		return nil
	end
	A.standFor = standFor

	-- Pulls you back to the hold spot, so you neither sink nor drift.
	function A.holdPull(root)
		local d = (A.hold - root.Position) * 8
		return d.Magnitude > 60 and d.Unit * 60 or d
	end

	-- The gun's own functions, one set per gun tool.
	local gunTool, gun
	local function findGun(tool)
		if gunTool == tool and gun then return gun end
		gunTool, gun = tool, nil
		local function mine(f)
			for _, u in debug.getupvalues(f) do
				if u == tool then return true end
			end
			return false
		end
		local modeAt
		local fire = searchFunctions("fire", function(f)
			if not mine(f) then return false end
			modeAt = nil
			for i, u in debug.getupvalues(f) do
				if u == "" or u == "mouse" or u == "center" then modeAt = i end -- empty until the first equip
			end
			return modeAt ~= nil
		end)
		if not fire then return nil end
		-- updateDetection holds no tool, so it is matched by the script it came from.
		local env = getfenv(fire).script
		local detect = searchFunctions("updateDetection", function(f) return getfenv(f).script == env end)
		if not detect then return nil end
		gun = { fire = fire, detect = detect, modeAt = modeAt }
		-- Reads range and reload from the game again, in case a value was lost.
		local stats = searchFunctions("refreshGunStats", function(f) return getfenv(f).script == env end)
		if stats then
			local ok, e = pcall(stats)
			if not ok then log("gun stats error", e) end
		end
		return gun
	end
	A.findGun = findGun

	-- Looks along the shot for one call and puts the view back before the next frame is drawn.
	local function shoot(g, tool, box)
		local cam = workspace.CurrentCamera
		local muzzle = tool:FindFirstChild("handle") and tool.handle:FindFirstChild("muzzle")
		if not muzzle then return false end
		local was, mode = cam.CFrame, debug.getupvalue(g.fire, g.modeAt)
		if type(mode) ~= "string" then mode = "mouse" end
		cam.CFrame = CFrame.lookAt(muzzle.WorldPosition, box.Position)
		debug.setupvalue(g.fire, g.modeAt, "center")
		local before = debug.getupvalues(g.fire)
		local ok, e = pcall(function()
			g.detect()
			g.fire()
		end)
		-- The reload timer is the one number the shot itself moves past the clock.
		if not g.timerAt then
			for i, u in debug.getupvalues(g.fire) do
				if type(u) == "number" and u ~= before[i] and u > os.clock() then g.timerAt = i end
			end
		end
		debug.setupvalue(g.fire, g.modeAt, mode)
		cam.CFrame = was
		if not ok then log("harpoon shot error", e) end
		return ok
	end

	local function myXp()
		local all = workspace:FindFirstChild("PlayerStats")
		local mine = all and all:FindFirstChild(player.Name)
		local st = mine and mine:FindFirstChild("Stats", true)
		if not st or not st:FindFirstChild("xp") or not st:FindFirstChild("realLevel") then return nil end
		-- Every level up takes 190 times the level, up to level 1000.
		local l = st.realLevel.Value
		return l <= 1000 and st.xp.Value + 95 * l * (l - 1) or nil
	end
	A.myXp = myXp

	local function hooked(char)
		return char:GetAttribute("HarpoonHooked") ~= nil or char:GetAttribute("HarpoonMinigame") ~= nil or Harpoon.ActiveMinigame ~= nil
	end

	local function goHome(h)
		A.hold = nil
		if not h.away then return end
		h.away = false
		local root = h.char.PrimaryPart
		if root and h.hum.Health > 0 then settle(h.char, root, h.home, h.hadFloor, h.home()) end
		if h.trail and not h.hadFloor then A.hold = h.home().Position end -- in open water you would sink or drift
	end

	-- Fish of an area's bestiary that you have not caught yet, by name.
	local Bestiary = require(RS.shared.modules.Bestiary)
	function A.areaHere()
		local zone = player.Character and player.Character:FindFirstChild("zone")
		zone = zone and zone.Value
		if not zone then return nil end
		for _, key in { "bestiary", "discover" } do
			local v = zone:FindFirstChild(key)
			if v and v.Value ~= "" and #Bestiary:GetCountedFishInBestiary(v.Value) > 0 then return v.Value end
		end
		for _, name in { zone.Name, zone:GetAttribute("ZoneGroup") } do
			if #Bestiary:GetCountedFishInBestiary(name) > 0 then return name end
		end
		return nil
	end
	function A.missing(area)
		local set, n, all = {}, 0, Bestiary:GetCountedFishInBestiary(area)
		for _, name in all do
			if not Bestiary:IsFishDiscovered(player, name) then
				set[name] = true
				n += 1
			end
		end
		return set, n, #all
	end

	function A.cageOnly(name)
		local hint = FishLib[name] and FishLib[name].Hint
		return hint ~= nil and tostring(hint):lower():find("crab cage") ~= nil
	end

	-- The game never lets a cage catch a fish whose lightest weight is above the cage's limit.
	local Cages = require(RS.shared.modules.library.crabcages).byName
	function A.cageHolds(cage, name)
		local c, f = Cages[cage], FishLib[name]
		return c ~= nil and f ~= nil and c.Strength >= f.WeightPool[1] / 10
	end

	-- Every fish the water around you gives, by name. Nil when the game lists nothing for it.
	-- Isonade counts for Vertigo and bites only at the whirlpool on the surface, so the bestiary alone is not enough.
	local Pools = require(RS.shared.modules.library.fish.zones)
	function A.bites(area)
		local root = player.Character and player.Character.PrimaryPart
		local all = workspace:FindFirstChild("zones") and workspace.zones:FindFirstChild("fishing")
		if not root or not all then return nil end
		local names = { [area] = true }
		for _, z in all:GetChildren() do
			if z:IsA("BasePart") and not names[z.Name] and Pools[z.Name] then
				local p, half = z.CFrame:PointToObjectSpace(root.Position), z.Size / 2
				local off = Vector3.new(math.max(math.abs(p.X) - half.X, 0), math.max(math.abs(p.Y) - half.Y, 0), math.max(math.abs(p.Z) - half.Z, 0))
				if off.Magnitude < 60 then names[z.Name] = true end
			end
		end
		local set
		for name in names do
			for _, fish in Pools[name] and Pools[name].Pool or {} do
				set = set or {}
				set[fish] = true
			end
		end
		return set
	end
	-- Pearls sit in no water of their own, they come out of Clams.
	function A.comesFrom(name)
		local hint = FishLib[name] and FishLib[name].Hint
		local from = hint and tostring(hint):match("^From catching (.-)%.?$")
		if not from then return nil end
		return FishLib[from] and from or FishLib[from:gsub("s$", "")] and (from:gsub("s$", "")) or nil
	end
	-- Why a missing fish does not come here, or nil.
	function A.whyNot(name, bites, by)
		if by[name] then return nil end
		if A.cageOnly(name) then return "Crab cage" end
		if A.comesFrom(name) then return "Comes from " .. A.comesFrom(name) end
		if bites and not bites[name] then return "Not in this water" end
		return nil
	end

	function A.caught(name) return (Bestiary:IsFishDiscovered(player, name)) end

	-- Where a fish bites: { text, best, pos, here }. The game loads fishing water only around you, so far water gives its place.
	local Rods = require(RS.shared.modules.library.rods)
	local CrabPools = require(RS.shared.modules.library.fish.zones.crabzone)
	local RodEnchants = require(RS.shared.modules.library.rods.enchants)
	local equipCall = require(RS.packages.Net):RemoteFunction("Rod/Equip")
	-- Your best rod for these waters. Some water snaps weak lines and some takes only a few rods, so the strongest rod is not always it.
	function A.bestRod(waters, kg)
		local need, lists = 0, {}
		for _, w in waters do
			local z = Pools[w]
			if z then
				need = math.max(need, tonumber(z.RequiredDurability) or 0)
				if z.ExclusiveRods and z.ExclusiveRods.AllowedRods then table.insert(lists, z.ExclusiveRods.AllowedRods) end
			end
		end
		local best, top
		for name in Data.PlayerDataReplicator:TryIndex({ "Rods" }) or {} do
			local fits = Rods[name] ~= nil
			for _, allowed in lists do fits = fits and table.find(allowed, name) ~= nil end
			if not fits then continue end
			local ok, stats = pcall(function() return Fishing:GetRodStats(player, name) end)
			local ok2, boosts = pcall(function() return RodEnchants:GetStatBoostsForPlayer(player, name) end)
			if not ok or type(stats) ~= "table" then stats = Rods[name] end
			local function get(key)
				local a, b = stats[key], ok2 and type(boosts) == "table" and boosts[key]
				return (type(a) == "number" and a or 0) + (type(b) == "number" and b or 0)
			end
			if get("Durability") < need then continue end
			-- Rare fish per second. A lower LureSpeed bites sooner, and shaking plus reeling takes about 5 s either way.
			local lure = math.clamp(get("LureSpeed") - get("Lure"), 0, 120)
			local score = (1 + math.max(get("Luck"), 0) / 100) / (5 + lure / 5)
			-- A rod that does not hold the fish loses to every rod that does.
			if get("Strength") < (kg or 0) then score = -1 / (1 + math.max(get("Strength"), 0)) end
			if not top or score > top then best, top = name, score end
		end
		return best, need
	end
	-- The rod you have equipped. The CurrentRod attribute stays empty after a join until the rod is taken out once, the stats always have it.
	function A.rodName()
		local all = workspace:FindFirstChild("PlayerStats")
		local mine = all and all:FindFirstChild(player.Name)
		local stats = mine and mine:FindFirstChild("Stats", true)
		local rod = stats and stats:FindFirstChild("rod")
		local name = rod and rod.Value
		if type(name) == "string" and Rods[name] then return name end
		return player:GetAttribute("CurrentRod")
	end
	-- Swaps to the best rod for these fish in the water around you. Never while a line is out.
	function A.useBestRod(set)
		local char, root = player.Character, player.Character and player.Character.PrimaryPart
		if not cfg.bestRod or not root then return false end
		local waters, kg, near, gap = {}, 0, nil, nil
		for _, z in workspace.zones.fishing:GetChildren() do
			local pool = z:IsA("BasePart") and Pools[z.Name] and Pools[z.Name].Pool
			if pool then
				local p, half = z.CFrame:PointToObjectSpace(root.Position), z.Size / 2
				local off = Vector3.new(math.max(math.abs(p.X) - half.X, 0), math.max(math.abs(p.Y) - half.Y, 0), math.max(math.abs(p.Z) - half.Z, 0)).Magnitude
				if off < 60 then
					local wanted = false
					for _, fish in pool do
						local f = set[fish] and FishLib[fish]
						if f then
							wanted = true
							kg = math.max(kg, f.WeightPool and f.WeightPool[1] / 10 or 0)
						end
					end
					if wanted then
						if not table.find(waters, z.Name) then table.insert(waters, z.Name) end
						if not gap or off < gap then near, gap = z.Name, off end
					end
				end
			end
		end
		if not near then return false end
		local best, need = A.bestRod(waters, kg)
		if not best then best, need = A.bestRod({ near }, kg) end
		local now = A.rodName()
		if not best then
			notify(need > 0 and string.format("%s needs a rod with %d durability", near, need) or "None of your rods works in " .. near)
			return false
		end
		if best == now then return false end
		local tool, state = heldRod()
		if A.reel or A.charging or state and state.Value > READY or player:GetAttribute("RodEquipInProgress") then return false end
		player:SetAttribute("RodEquipInProgress", true)
		pcall(function() equipCall:InvokeServer(best) end)
		player:SetAttribute("RodEquipInProgress", false)
		local t0 = os.clock()
		local function swapped() return A.rodName() == best and (char:FindFirstChild(best) or player.Backpack:FindFirstChild(best)) ~= nil end
		while not swapped() and os.clock() - t0 < 3 do task.wait(0.1) end
		local done = swapped()
		log("best rod", best, "for", table.concat(waters, ", "), done and "equipped" or "refused")
		if not done then return false end
		notify("Equipped " .. best)
		if tool and player.Character == char then
			local new
			while os.clock() - t0 < 5 and not new do
				new = char:FindFirstChild(best) or player.Backpack:FindFirstChild(best)
				task.wait(0.1)
			end
			local hum = char:FindFirstChildOfClass("Humanoid")
			if new and hum and new.Parent ~= char then hum:EquipTool(new) end
		end
		return true
	end
	-- True when one of your rods holds that weight.
	local function holds(kg)
		for name in Data.PlayerDataReplicator:TryIndex({ "Rods" }) or {} do
			if Rods[name] and (tonumber(Rods[name].Strength) or 0) >= kg then return true end
		end
		return false
	end
	function A.whereTo(name)
		local f, root = FishLib[name], player.Character and player.Character.PrimaryPart
		if not f or not root then return nil end
		local best = {}
		if f.FavouriteTime and f.FavouriteTime ~= "None" then table.insert(best, f.FavouriteTime == "Day" and "by day" or "at night") end
		if type(f.FavouriteBait) == "string" and f.FavouriteBait ~= "None" then table.insert(best, f.FavouriteBait .. (f.FavouriteBait:lower():find("bait$") and "" or " bait")) end
		if f.Weather and f.Weather[1] and f.Weather[1] ~= "None" then table.insert(best, table.concat(f.Weather, " or "):lower() .. " weather") end
		local out = { best = #best > 0 and "Best " .. table.concat(best, ", ") or "Any time, any bait" }

		local cage = A.cageOnly(name)
		-- The game never lets a rod catch a fish whose lightest weight is above the rod's limit.
		local rod = Rods[A.rodName()]
		if not cage and rod and tonumber(rod.Strength) and f.WeightPool and f.WeightPool[1] / 10 > rod.Strength and not (cfg.bestRod and holds(f.WeightPool[1] / 10)) then
			out.best = string.format("Your rod holds %s kg, this needs %s kg", commas(rod.Strength), commas(f.WeightPool[1] / 10))
			out.weak = true
		end
		local e = not cage and swimming()[name]
		if e then
			local near
			for _, x in e.list do
				if not near or x.dist < near.dist then near = x end
			end
			out.text, out.pos, out.here = "Swimming near you, use the harpoon", near.box.Position, true
			if out.weak then out.best = "Your rod is too weak for it" end
			return out
		end

		local names = {}
		local source = A.comesFrom(name)
		local sought = source or name
		if source then out.best = "Comes out of " .. source .. "s, fish for those" end
		for zone, z in cage and CrabPools or Pools do
			if type(z) == "table" and z.Pool and table.find(z.Pool, sought) then names[zone] = type(z.DisplayName) == "string" and z.DisplayName or zone end
		end
		-- The closest water wins. In the same water, a patch that favours this fish comes first and other fish's patches last.
		local pick, cost
		for _, z in workspace.zones.fishing:GetChildren() do
			local tag = cage and z:FindFirstChild("CrabZone")
			local key = z:IsA("BasePart") and (cage and (tag and tostring(tag.Value) or "") or z.Name)
			if key and names[key] then
				local p, half = z.CFrame:PointToObjectSpace(root.Position), z.Size / 2
				local off = Vector3.new(math.max(math.abs(p.X) - half.X, 0), math.max(math.abs(p.Y) - half.Y, 0), math.max(math.abs(p.Z) - half.Z, 0)).Magnitude
				local patch = z:FindFirstChild("Abundance")
				local c = math.max(off - 60, 0) + (patch and (tostring(patch.Value) == sought and 0 or 2) or 1)
				if not cost or c < cost then pick, cost, out.off, out.water = z, c, off, names[key] end
			end
		end
		out.names = names
		if pick then
			out.zone = pick
			out.pos = pick.Position + Vector3.new(0, pick.Size.Y / 2, 0)
			out.here = out.off < 60
			if out.here then
				out.text = cage and (A.cageHolds("Crab Cage", name) and "Put a crab cage in this water" or "Put a Reinforced Crab Cage in this water") or "Bites right here, cast into this water"
				return out
			end
		else
			local list = {}
			for zone, shown in names do table.insert(list, { zone, shown }) end
			table.sort(list, function(a, b) return a[1] < b[1] end)
			if f.From == "Second Sea" and game.PlaceId == 16732694052 then
				out.text = "Second Sea" .. (list[1] and ", " .. list[1][2] or "")
				return out
			end
			local limited = f.Rarity == "Limited"
			-- Water that shares no name with the fish's home opens at random, like the whirlpool.
			local word = tostring(f.From):match("%w+")
			local fixed = list[1] == nil
			for _, n in list do
				if word and n[1]:find(word, 1, true) then fixed = true end
				for _, z in workspace.zones.player:GetChildren() do
					if z.Name == n[1] then fixed = true end
				end
			end
			if not fixed and not cage then
				out.roams, out.water, out.trip = true, list[1][2], "search"
				out.text = out.water .. (limited and ", limited event" or ", not open near you")
				return out
			end
			table.insert(list, { f.From, f.From })
			for _, n in list do
				for _, z in workspace.zones.player:GetChildren() do
					if z.Name == n[1] and z:IsA("BasePart") and (not out.pos or (z.Position - root.Position).Magnitude < (out.pos - root.Position).Magnitude) then
						-- These boxes reach far up, so their middle hangs in the sky. The arrow goes to sea level inside the box.
						local p, low = z.Position, z.Position.Y - z.Size.Y / 2
						if p.Y > 132 and low <= 132 then p = Vector3.new(p.X, 132, p.Z) end
						out.pos, out.water, out.place = p, n[2], z.Name
					end
				end
			end
			if not out.pos then
				out.text = list[1][2] and list[1][2] .. (limited and ", limited event" or ", none loaded near you") or tostring(f.Hint or "The game does not say where")
				return out
			end
		end
		-- North is -Z, like on the map.
		local near, gap
		for _, r in A.regions do
			local d = Vector2.new(out.pos.X - r.x, out.pos.Z - r.z)
			if not gap or d.Magnitude < gap.Magnitude then near, gap = r, d end
		end
		out.region = near
		out.text = out.water
		if near and gap.Magnitude > math.max(near.w, near.d) / 2 then
			local way = math.floor(math.deg(math.atan2(gap.X, -gap.Y)) / 45 + 0.5) % 8 + 1
			out.text ..= string.format(", %s of %s", ({ "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" })[way], near.label or near.name)
		elseif near and near.name ~= out.water then
			out.text ..= ", at " .. (near.label or near.name)
		end
		out.trip = A.tripFor(out)
		if not out.trip then out.text ..= A.guarded(out.pos) and ", guarded" or ", no teleport" end
		return out
	end

	local function fishWithRod(h)
		if h.away then
			h.note = "Going back to fish"
			goHome(h)
		end
		local name = A.rodName()
		local rod = name and (h.char:FindFirstChild(name) or player.Backpack:FindFirstChild(name))
		if not rod then
			h.note = "Looking for fish"
			return task.wait(0.5)
		end
		if cfg.bestRod and os.clock() > (h.nextRod or 0) then
			local _, state = heldRod()
			if not (A.reel or A.charging or state and state.Value > READY) then
				h.nextRod = os.clock() + 15
				A.forceCast = false
				if A.useBestRod(h.only) then return end
			end
		end
		if rod.Parent ~= h.char then
			h.hum:UnequipTools()
			h.hum:EquipTool(rod)
			task.wait(0.4)
		end
		A.forceCast = true
		h.note = string.format("Fishing, %d missing", h.left)
		task.wait(0.2)
	end

	local function step(h)
		if h.area then
			h.only, h.left, h.all = A.missing(h.area)
			if h.left == 0 then
				h.stop = h.area .. " bestiary complete"
				return
			end
			local reachable = false
			local bites, by, rest = A.bites(h.area), swimming(), {}
			for name in h.only do
				if A.whyNot(name, bites, by) then table.insert(rest, name) else reachable = true end
			end
			if not reachable then
				h.stop = "Done here. The rod does not catch these: " .. table.concat(rest, ", ")
				return
			end
			local gun_ = Data.PlayerDataReplicator:TryIndex({ "HarpoonGuns", "Equipped" })
			local armed = gun_ and (h.char:FindFirstChild(gun_) or player.Backpack:FindFirstChild(gun_))
			if not armed or not findBest(swimming(), "xp", nil, h.skip, h.only) then
				if h.char ~= player.Character then
					h.stop = "You respawned"
					return
				end
				return fishWithRod(h)
			end
			-- The harpoon waits until the line is in.
			A.forceCast = false
		end
		local block, char, hum = travelBlock(false, true)
		if block then
			h.note = block
			return task.wait(0.5)
		end
		if char ~= h.char then
			h.stop = "You respawned"
			return
		end
		local name = Data.PlayerDataReplicator:TryIndex({ "HarpoonGuns", "Equipped" })
		local stats = HarpoonGuns[name]
		local tool = name and (char:FindFirstChild(name) or player.Backpack:FindFirstChild(name))
		if not stats or not tool then
			h.stop = "You need a harpoon gun"
			return
		end
		-- The server's own timer starts at the shot. The gun's script starts a second one after the catch,
		-- and that one only counts when the server turned down early shots.
		local function left()
			local server = (char:GetAttribute("HarpoonReloadUntil") or 0) - workspace:GetServerTimeNow() + 0.1
			return math.max(server, (A.quick and h.shotReady or h.ready) - os.clock())
		end
		local waiting = left() > 0.6
		local within
		if h.trail then
			local start = h.home().Position
			h.trail[1] = start + Vector3.new(0, 1, 0)
			within = function(p) return (p - start).Magnitude <= cfg.huntRange end
		end
		local mints = not h.area and not h.tour and cfg.huntFor == "Mints"
		local target = findBest(swimming(), mints and "mints" or "xp", nil, h.skip, h.only, within)
		if not target or target.value <= 0 then
			h.note = (h.walled or 0) > os.clock() and "Fish here are behind walls" or h.tour and h.tour.where or mints and "Looking for Fischmas fish" or "Looking for fish"
			h.idle = h.idle or os.clock()
			if os.clock() - h.idle > 3 then goHome(h) end
			return task.wait(0.5)
		end
		h.idle = nil
		h.note = (waiting and "Reloading, next " or "Going for ") .. target.name
		local root, range = char.PrimaryPart, stats.Range or 60
		-- Follows the fish during the reload, in steps, so the next shot starts next to it.
		if waiting and os.clock() < (h.nextMove or 0) then return task.wait(0.1) end
		local spot = standFor(root, target.box.Position, range, not cfg.huntWalls and h.trail or nil)
		if not spot then
			h.walled = os.clock() + 20
			h.wallSkip[target.uid] = true
			h.skip[target.uid] = os.clock() + 20
			return
		end
		h.seen = os.clock()
		if tool.Parent ~= char then
			hum:UnequipTools()
			hum:EquipTool(tool)
			task.wait(0.3)
		end
		local g = findGun(tool)
		if not g then
			h.stop = "The gun did not load, try again"
			return
		end
		if spot ~= "stay" then
			if not h.away and not h.trail then
				h.home, h.hadFloor = rememberPlace(root), floorUnder(root)
			end
			h.away = true
			root.AssemblyLinearVelocity = Vector3.zero
			char:PivotTo(CFrame.lookAt(spot, Vector3.new(target.box.Position.X, spot.Y, target.box.Position.Z)))
			A.hold = spot
			-- Spots behind a wall stay off the trail, so turning walls back off keeps you on your side.
			if h.trail and not cfg.huntWalls then
				local near = false
				for _, t in h.trail do near = near or (t - spot).Magnitude < 20 end
				if not near then
					table.insert(h.trail, spot)
					-- A new spot opens new ways, so fish given up before get another look.
					for uid in h.wallSkip do h.skip[uid] = nil end
					table.clear(h.wallSkip)
					if #h.trail > 40 then table.remove(h.trail, 2) end
				end
			end
			h.nextMove = os.clock() + 1.5
			task.wait(0.4) -- the server needs your new place first
		end
		if waiting then return task.wait(0.1) end
		while left() > 0 and not h.stop do task.wait() end
		if h.stop or not target.box.Parent then return end
		if not sees(root.Position + Vector3.new(0, 1, 0), target.box.Position) or (root.Position - target.box.Position).Magnitude > range * 0.9 then return end
		local xp, began = myXp(), os.clock()
		local early = A.quick and began < h.ready
		if early then
			-- Clears the gun script's second timer.
			if g.timerAt then debug.setupvalue(g.fire, g.timerAt, 0) end
		end
		local lastRec = A.pullRec
		if not shoot(g, tool, target.box) then
			h.stop = "The gun failed, see the console"
			return
		end
		A.shots += 1
		h.shotReady = os.clock() + (stats.Reload or 2) + 0.1
		h.ready = h.shotReady
		while os.clock() - began < 3 and not hooked(char) and not h.stop do task.wait(0.05) end
		if not hooked(char) then
			if early then
				A.earlyMisses += 1
				if A.earlyMisses >= 2 then
					A.quick = false
					log("early shots do not land, back to the full reload")
				end
			end
			h.miss[target.uid] = (h.miss[target.uid] or 0) + 1
			if h.miss[target.uid] >= 2 then h.skip[target.uid] = os.clock() + 60 end
			log("harpoon missed", target.name)
			return
		end
		if early then A.earlyMisses = 0 end
		while hooked(char) and os.clock() - began < 90 and hum.Health > 0 and A.alive do task.wait(0.1) end
		h.ready = os.clock() + (stats.Reload or 2) + 0.1
		log(string.format("server reload left after the catch: %.1fs", (char:GetAttribute("HarpoonReloadUntil") or 0) - workspace:GetServerTimeNow()))
		-- The XP arrives a moment later, so it is read on the side.
		-- Another fish sometimes swims into the shot, so the XP goes to the one the line held.
		local rec = A.pullRec
		local name = rec ~= lastRec and rec.won and FishLib[rec.fish] and rec.fish or nil
		task.delay(1, function()
			local now = myXp()
			local got, base = xp and now and now - xp or 0, name and tonumber(FishLib[name].XP) or 0
			if name and got > 0 then
				log(string.format("%s gave %s XP, base %s", name, commas(got), commas(base)))
				A.lastXp = { fish = name, got = got, base = base }
				local seen = cfg.xpSeen[name]
				cfg.xpSeen[name] = math.round(seen and seen + (got - seen) * 0.3 or got)
				save()
			end
		end)
	end

	A.shots, A.quick, A.earlyMisses = 0, true, 0
	local function run(h)
		while A.alive and not h.stop do
			local ok, e = pcall(step, h)
			if not ok then
				log("auto harpoon error", e)
				h.stop = "It failed, see the console"
			end
			task.wait()
		end
		A.forceCast = false
		if not A.alive then return end
		-- A fish on the line is finished first, unless you are getting hurt.
		local t0 = os.clock()
		local function biting()
			local _, state = heldRod()
			return state ~= nil and state.Value > SEARCHING
		end
		while not h.hurt and (hooked(h.char) or A.reel or biting()) and os.clock() - t0 < 60 do task.wait(0.1) end
		h.note = "Going back"
		pcall(goHome, h)
		if h.hum.Health > 0 then
			h.hum:UnequipTools()
			if h.tool and h.tool.Parent == player.Backpack then h.hum:EquipTool(h.tool) end
		end
		A.hold, A.hunting = nil, nil
		if type(h.stop) == "string" then notify(h.stop) end
		if h.tour then return end
		A.controls[h.area and "area" or "hunt"]:Set(false)
	end

	-- One stop of the harpoon run, only for the fish in this set. Returns the hunt, or nil and why not.
	function A.spear(T, only)
		local block, char, hum = travelBlock()
		if not block and (A.travelling or A.selling) then block = "Wait for the trip to end" end
		if block then return nil, block end
		local h = { char = char, hum = hum, hp = hum.Health, skip = {}, wallSkip = {}, miss = {}, ready = 0, shotReady = 0, note = T.where, tour = T, only = only, seen = os.clock() }
		A.hunting = h
		task.spawn(run, h)
		return h
	end

	-- forArea = true completes the bestiary of the area you stand in.
	function A.hunt(on, forArea)
		local now = A.hunting
		if now and now.tour then
			if not on then return end
			notify("Turn off Harpoon all areas first")
			return task.defer(function() A.controls[forArea and "area" or "hunt"]:Set(false) end)
		end
		if not on then
			if now and (now.area ~= nil) == (forArea == true) then now.stop = now.stop or true end
			return
		end
		if now and (now.area ~= nil) == (forArea == true) then return end
		local block, char, hum
		if now then
			block = now.area and "Turn off Complete this area first" or "Turn off Auto harpoon first"
		else
			block, char, hum = travelBlock()
		end
		if not block and (A.travelling or A.selling) then block = "Wait for the trip to end" end
		if not block and A.tour then block = A.tour.spear and "Turn off Harpoon all areas first" or "Turn off Auto complete all areas first" end
		local area = not block and forArea and A.areaHere() or nil
		if not block and forArea and not area then block = "This place has no bestiary" end
		if block then
			notify(block)
			return task.defer(function() A.controls[forArea and "area" or "hunt"]:Set(false) end)
		end
		if cfg.cast then A.controls.cast:Set(false) end
		local h = { char = char, hum = hum, hp = hum.Health, skip = {}, wallSkip = {}, miss = {}, ready = 0, shotReady = 0, note = "Looking for fish", area = area, tool = char:FindFirstChildOfClass("Tool") }
		if not area then
			-- Your start stays fixed for the whole run, so it never wanders off to another place.
			local root = char.PrimaryPart
			h.home, h.hadFloor = rememberPlace(root), floorUnder(root)
			h.trail = { root.Position + Vector3.new(0, 1, 0) }
			if not h.hadFloor then A.hold = root.Position end
		end
		A.hunting = h
		task.spawn(run, h)
	end

	table.insert(conns, RunService.PreSimulation:Connect(function()
		local h = A.hunting
		if not h then return end
		local root = h.char.PrimaryPart
		if not root then
			h.stop = h.stop or "You respawned"
			return
		end
		h.hp = math.max(h.hp, h.hum.Health)
		if h.hum.Health < h.hp - 15 and not h.hurt then
			h.hurt, h.stop = true, "You took damage, so it stopped"
			log("auto harpoon stopped at health", math.floor(h.hum.Health), "place", tostring(root.Position))
			if h.home and h.hum.Health > 0 then
				A.hold = nil
				root.AssemblyLinearVelocity = Vector3.zero
				h.char:PivotTo(h.home())
			end
		end
		if A.hold and not A.breathing and not root.Anchored then root.AssemblyLinearVelocity = A.holdPull(root) end
	end))
end

---------------------------------------------------------------- caves

-- Zone name, where it is, and the game's own arrival spot when it has one. Places the game guards are left out,
-- and so are the submarine layers, the freezing mountain and the boss trials, which hurt you without the right gear.
local CAVES = {
	{ "Vertigo", "Strange Whirlpool", "vertigo" },
	{ "Desolate Deep", "Near Sunstone", "desolate" },
	{ "Brine Pool", "Desolate Deep" },
	{ "Trident", "Desolate Deep", "trident" },
	{ "Luminescent Cavern", "Past Desolate Deep" },
	{ "Crimson Cavern", "Past Luminescent" },
	{ "Keepers Altar", "Under Statue" },
	{ "Enchanted Crevice", "Keepers Altar" },
	{ "Atlantis", "Under Grand Reef" },
	{ "Ancient Archives", "Under Ancient Isle" },
	{ "Cultist Lair", "Under Terrapin" },
	{ "Oscar's Locker", "South of Terrapin", nil, Vector3.new(240, -452, 3460) }, -- flooded, so it has a fixed spot below the door
	{ "Carrot Garden", "Under Mushgrove" },
	{ "Snowburrow", "Snowcap" },
}
A.caves = CAVES
-- Single spots you land beside. The Toxic Grove itself is guarded, this one is on the cave floor right outside its door.
A.spots = {
	{ "Toxic Grove entrance", "Wear a Gas Mask", Vector3.new(-2963, -307, -2168) },
	{ "Reinforced Crab Cages", "Boreal Pines", Vector3.new(21906.7, 135.1, 4159.2) },
	{ "Treasure Island", "Far south, by Hector", Vector3.new(8357, 188, -17204) },
	{ "Above the Clouds", "Sky, line of 160", Vector3.new(1491, 2598, -1725) },
}

-- Places under the map. They load only while you are there, so you hang still in the air until the ground arrives.
function A.cave(name)
	if A.travelling then return false end
	local zone, tp, wet
	for _, z in workspace.zones.player:GetChildren() do
		if z.Name == name and z:IsA("BasePart") and (not zone or z.Size.Magnitude > zone.Size.Magnitude) then zone = z end
	end
	for _, c in CAVES do
		if c[1] == name then tp, wet = c[3], c[4] end
	end
	if zone and guarded(zone.Position) then
		notify("The game guards that area")
		return false
	end
	if not zone then
		notify("The game has no " .. name .. " here")
		return false
	end
	local block, char, hum = travelBlock()
	if block then
		notify(block)
		return false
	end
	A.travelling = true
	local root = char.PrimaryPart
	local goHome, hadFloor = rememberPlace(root), floorUnder(root)
	local start = goHome()
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char, workspace.zones }
	params.RespectCanCollide = true
	local bad = {} -- spots you fell from
	-- Flat, dry, open ground under a point, outside guarded and deadly areas.
	local function standAt(from, depth)
		local hit = workspace:Raycast(from, Vector3.new(0, -depth, 0), params)
		if not hit or hit.Normal.Y < 0.9 or hit.Material == Enum.Material.Water then return nil end
		if hit.Instance ~= workspace.Terrain and not hit.Instance.Anchored then return nil end
		local p = hit.Position + Vector3.new(0, 3.4, 0)
		if workspace:Raycast(p, Vector3.new(0, 6, 0), params) then return nil end
		for _, o in SIDES do
			local side = workspace:Raycast(p + o, Vector3.new(0, -5, 0), params)
			if not side or side.Material == Enum.Material.Water then return nil end
		end
		for _, b in bad do
			if (p - b).Magnitude < 25 then return nil end
		end
		if guarded(p) or A.deadly(p) then return nil end
		return p
	end
	local function look()
		if wet then
			local under = RaycastParams.new()
			under.FilterDescendantsInstances = params.FilterDescendantsInstances
			under.RespectCanCollide, under.IgnoreWater = true, true
			local hit = workspace:Raycast(wet + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), under)
			local p = hit and hit.Position + Vector3.new(0, 3.4, 0)
			return p and not guarded(p) and not A.deadly(p) and p or nil, "fixed spot"
		end
		-- The game's own arrival points come first.
		local folder, spots = workspace.world.spawns:FindFirstChild(name), workspace.world.spawns:FindFirstChild("TpSpots")
		local own = folder and folder:GetDescendants() or {}
		if tp and spots and spots:FindFirstChild(tp) then table.insert(own, spots[tp]) end
		for _, d in own do
			local p = d:IsA("BasePart") and standAt(d.Position + Vector3.new(0, 3, 0), 40)
			if p then return p, "game spot" end
		end
		local best, score
		local half = zone.Size / 2
		local function inside(p)
			local l = zone.CFrame:PointToObjectSpace(p)
			return math.abs(l.X) < half.X and math.abs(l.Y) < half.Y and math.abs(l.Z) < half.Z
		end
		local function try(p, v)
			if p and inside(p) and (not score or v < score) then best, score = p, v end
		end
		-- Then beside a character, since they stand where players walk.
		for _, m in workspace.world:FindFirstChild("npcs") and workspace.world.npcs:GetChildren() or {} do
			local at = m:IsA("Model") and m:GetPivot().Position
			if at and inside(at) then
				for i = 0, 7 do
					local a = i * math.pi / 4
					try(standAt(at + Vector3.new(math.cos(a) * 7, 3, math.sin(a) * 7), 12), (at - zone.Position).Magnitude)
				end
			end
		end
		if best then return best, "beside a character" end
		-- Then open ground under a roof, at a few heights. No roof means the outside of the cave's shell.
		local reach = Vector3.new(math.min(half.X, 300), 0, math.min(half.Z, 300))
		for _, h in { 0, 0.4, -0.4, 0.8, -0.7 } do
			for i = -6, 6 do
				for j = -6, 6 do
					local from = zone.CFrame * Vector3.new(reach.X * i / 6.5, half.Y * h, reach.Z * j / 6.5)
					local p = standAt(from, half.Y)
					if p and workspace:Raycast(p, Vector3.new(0, 500, 0), params) then try(p, (p - zone.Position).Magnitude) end
				end
			end
			if best then return best, "ground" end
		end
		return nil, "ground"
	end
	local spot, source
	local ok, e = pcall(function()
		if cfg.cast then A.controls.cast:Set(false) end
		hum:UnequipTools()
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
		char:PivotTo(CFrame.new(zone.Position) * root.CFrame.Rotation)
		local t0, seen = os.clock(), nil
		while os.clock() - t0 < 20 and #bad < 4 and A.alive and hum.Health > 0 do
			task.wait(0.2)
			local p, from = look()
			-- The same answer twice means the ground there has settled.
			if not (p and seen and (p - seen).Magnitude < 1) then
				seen = p
				continue
			end
			char:PivotTo(CFrame.new(p) * root.CFrame.Rotation)
			task.wait(0.1)
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = false
			-- Catches a fall and tries somewhere else.
			local t1, fell = os.clock(), false
			while os.clock() - t1 < 0.7 and not fell do
				task.wait()
				fell = root.Position.Y < p.Y - 8
			end
			if not fell then
				spot, source = p, from
				break
			end
			log("fell at", name, tostring(p), from)
			table.insert(bad, p)
			seen = nil
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = true
			char:PivotTo(CFrame.new(zone.Position) * root.CFrame.Rotation)
		end
	end)
	if not ok then log("cave trip error", e) end
	if hum.Health > 0 and not (ok and spot) then settle(char, root, goHome, hadFloor, start) end
	root.Anchored = false
	A.travelling = false
	local there = ok and spot ~= nil
	log(string.format("trip to %s: %s", name, there and source or "no safe ground, went back"))
	if A.alive then notify(there and "Arrived at " .. name or "No safe ground at " .. name .. ", so you are back") end
	return there, spot
end

-- Open sea has no ground, and the server refuses casts from thin air. Your own boat counts as ground.
local function myBoat()
	local all = workspace.active:FindFirstChild("boats")
	local mine = all and all:FindFirstChild(player.Name)
	return mine and mine:FindFirstChildOfClass("Model")
end

local function leaveBoat(hum)
	local boat = myBoat()
	if hum and hum.SeatPart and boat and hum.SeatPart:IsDescendantOf(boat) then
		hum.Sit = false
		task.wait(0.5)
	end
end

-- Asks the game for a boat you own, the same way its boat menu does. You start in the owner seat.
-- It takes your fastest boat that stays on the water. calm takes the Rowboat instead, the steady one to fish from.
-- Submarines sink and flying boats lift off, so those come last.
local function callBoat(hum, calm)
	local stats = workspace.PlayerStats[player.Name].T[player.Name]
	local owned, best
	local library = require(RS.shared.modules.vessels).library
	for _, b in stats:FindFirstChild("Boats") and stats.Boats:GetChildren() or {} do
		local d = library[b.Name]
		if d then
			local score = (d.IsSubmarine or d.FlyingBoat) and -1e6 or tonumber(d.MaxSpeed) or 0
			if calm and b.Name == "Rowboat" then score = 1e6 end
			if not best or score > best then owned, best = b, score end
		end
	end
	if not owned then return nil, "You need a boat for open sea" end
	local net = require(RS.packages.Net)
	local answered = false
	task.spawn(function()
		pcall(function() net:RemoteFunction("Boats/Spawn"):InvokeServer(owned.Name) end)
		answered = true
	end)
	local t0 = os.clock()
	while os.clock() - t0 < 8 do
		task.wait(0.1)
		local boat = myBoat()
		if answered and boat and hum.SeatPart and hum.SeatPart:IsDescendantOf(boat) then return boat end
	end
	return nil, "The game gave you no boat"
end

-- Stands you beside a patch of water, facing its middle. Dry ground first, your boat at sea.
function A.toWater(zone, name)
	if A.travelling then return false end
	leaveBoat(player.Character and player.Character:FindFirstChildOfClass("Humanoid"))
	local block, char, hum = travelBlock()
	if block then
		notify(block)
		return false
	end
	A.travelling = true
	local mid, size, frame = zone.Position, zone.Size, zone.CFrame
	local top = mid.Y + size.Y / 2
	local why = "No safe place beside that water"
	local ok, spot = pcall(function()
		load(mid.X, mid.Z)
		local dry
		if math.max(size.X, size.Z) <= 400 then
			dry = nearest(mid.X, mid.Z, math.max(size.X, size.Z) / 2 + 30, 5, top + 45, function(p, ring)
				local l = frame:PointToObjectSpace(p)
				local off = math.max(math.abs(l.X) - size.X / 2, math.abs(l.Z) - size.Z / 2)
				return off > 3 and off < 25 and not guarded(p) and not A.deadly(p) and ring or nil
			end)
		end
		if cfg.cast then A.controls.cast:Set(false) end
		if dry then
			local late, c, h = travelBlock()
			if late then why = late return nil end
			char, hum = c, h
			hum:UnequipTools()
			char.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
			char:PivotTo(CFrame.lookAt(dry, Vector3.new(mid.X, dry.Y, mid.Z)))
			return dry
		end
		-- One of the four sides, clear of the water you want so a whirlpool does not take you.
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { char, workspace.zones }
		local over = OverlapParams.new()
		over.FilterDescendantsInstances = { char, workspace.zones, myBoat() }
		over.RespectCanCollide = true
		local at
		for _, d in { Vector3.zAxis, -Vector3.zAxis, Vector3.xAxis, -Vector3.xAxis } do
			local pad = math.max(size.X, size.Z) > 400 and -30 or 9
			local p = frame * (d * (size / 2 + Vector3.new(pad, 0, pad)))
			local hit = workspace:Raycast(Vector3.new(p.X, top + 40, p.Z), Vector3.new(0, -80, 0), params)
			if hit and hit.Material == Enum.Material.Water then
				p = Vector3.new(p.X, hit.Position.Y, p.Z)
				if not guarded(p) and not A.deadly(p) and #workspace:GetPartBoundsInBox(CFrame.new(p), Vector3.new(24, 8, 24), over) == 0 then
					at = p
					break
				end
			end
		end
		if not at then return nil end
		local late, c, h = travelBlock()
		if late then why = late return nil end
		char, hum = c, h
		hum:UnequipTools()
		local boat, no = callBoat(hum, true)
		if not boat then why = no return nil end
		local y = boat:GetPivot().Y
		if math.abs(y - at.Y) > 8 then y = at.Y end
		local frameTo = CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(mid.X, y, mid.Z)) * CFrame.Angles(0, math.pi / 2, 0)
		local t0 = os.clock()
		while os.clock() - t0 < 1 and hum.SeatPart do
			boat:PivotTo(frameTo)
			hum.SeatPart.AssemblyLinearVelocity, hum.SeatPart.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			task.wait()
		end
		task.wait(0.5)
		hum.Sit = false
		task.wait(1)
		local root = char.PrimaryPart
		root.CFrame = CFrame.lookAt(root.Position, Vector3.new(mid.X, root.Position.Y, mid.Z))
		return at
	end)
	if not ok then log("water trip error", spot) end
	local there = false
	if ok and spot then
		task.wait(0.5)
		local off = (char.PrimaryPart.Position - spot) * Vector3.new(1, 0, 1)
		there, why = off.Magnitude < 20, "You did not stay there"
	end
	A.travelling = false
	log("water trip to", name, there and tostring(spot) or why)
	if A.alive then notify(there and "Arrived at " .. name or why) end
	return there, spot
end

-- Brings a boat you own to where you are and leaves you in its seat. The game hands the boat out at a fixed spot
-- and seats you there, so you ride it straight back. On land it takes the closest open water.
function A.boatHere()
	if A.travelling then return false end
	local char, hum = player.Character, player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	leaveBoat(hum)
	local block
	block, char, hum = travelBlock()
	if block then
		notify(block)
		return false
	end
	local root = char.PrimaryPart
	local home, look = root.CFrame, root.CFrame.LookVector
	if guarded(home.Position) then
		notify("No boat here, the game guards this area")
		return false
	end
	A.travelling = true
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char, workspace.zones, workspace.active:FindFirstChild("boats") }
	local over = OverlapParams.new()
	over.FilterDescendantsInstances, over.RespectCanCollide = params.FilterDescendantsInstances, true
	-- Water level at a spot, close to your height. Starts low first so a roof does not hide it.
	local function waterAt(x, z)
		for _, up in { 4, 15, 40 } do
			local hit = workspace:Raycast(Vector3.new(x, home.Y + up, z), Vector3.new(0, -up - 40, 0), params)
			if hit and hit.Material == Enum.Material.Water then
				local p = hit.Position
				if #workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.yAxis), Vector3.new(14, 4, 14), over) == 0 and not guarded(p) and not A.deadly(p) then return p end
			end
		end
	end
	local why = "No open water close to you"
	local held
	local ok, at = pcall(function()
		local spot
		for ring = 0, 80, 8 do
			for i = 0, ring == 0 and 0 or 15 do
				local a = i * math.pi / 8
				spot = waterAt(home.X + math.cos(a) * ring, home.Z + math.sin(a) * ring)
				if spot then break end
			end
			if spot then break end
		end
		if not spot then return nil end
		hum:UnequipTools()
		local boat, no = callBoat(hum)
		if not boat then why = no return nil end
		local seat = hum.SeatPart
		-- Every boat floats at its own height, so this reads it where the game put the boat, once it lies still.
		local t1, calm = os.clock(), 0
		while os.clock() - t1 < 2 and calm < 0.25 and hum.SeatPart do
			local dt = task.wait()
			calm = os.clock() - t1 > 0.3 and math.abs(seat.AssemblyLinearVelocity.Y) < 1.5 and calm + dt or 0
		end
		local pivot = boat:GetPivot()
		local under = workspace:Raycast(pivot.Position + Vector3.new(0, 30, 0), Vector3.new(0, -70, 0), params)
		local float = under and under.Material == Enum.Material.Water and pivot.Y - under.Position.Y or -0.26
		-- The seat ends where you were, facing the way you faced. The boat keeps its own tilt.
		local face = seat.CFrame.LookVector
		local rot = CFrame.Angles(0, math.atan2(-look.X, -look.Z) - math.atan2(-face.X, -face.Z), 0) * pivot.Rotation
		local off = rot * pivot:ToObjectSpace(seat.CFrame).Position
		local to = rot + Vector3.new(spot.X - off.X, spot.Y + float, spot.Z - off.Z)
		log("boat", boat.Name, "floats", string.format("%.2f", float), "water", string.format("%.1f", spot.Y))
		held = { boat = boat, y = to.Y }
		local t0 = os.clock()
		while os.clock() - t0 < 1.2 and hum.SeatPart do
			boat:PivotTo(to)
			seat.AssemblyLinearVelocity, seat.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			task.wait()
		end
		return spot
	end)
	if not ok then log("boat error", at) end
	local there = false
	if ok and at then
		task.wait(0.6)
		there = char.PrimaryPart ~= nil and ((root.Position - at) * Vector3.new(1, 0, 1)).Magnitude < 20
		-- A boat that rises or sinks is no use to you, so you go back to where you stood.
		local t1 = os.clock()
		while there and held and os.clock() - t1 < 1.2 do
			task.wait(0.1)
			if not held.boat.Parent or math.abs(held.boat:GetPivot().Y - held.y) > 9 then there = false end
		end
		if held and held.boat.Parent then log("boat moved", string.format("%.2f", held.boat:GetPivot().Y - held.y), "studs up") end
		if not there then why = "The boat did not stay here" end
	end
	if not there and root.Parent and (root.Position - home.Position).Magnitude > (held and 8 or 60) then
		hum.Sit = false
		task.wait(0.3)
		char:PivotTo(home)
	end
	A.travelling = false
	log("boat here", there and tostring(at) or why)
	if A.alive then notify(there and "Your boat is here" or why) end
	return there
end

-- Some water opens at random for a few minutes. This loads the sea spot by spot from where you stand and stops at the first match.
function A.findWater(names)
	local function look()
		for _, z in workspace.zones.fishing:GetChildren() do
			if z:IsA("BasePart") and names[z.Name] then return z end
		end
	end
	local spots = {}
	for x = -4000, 3200, 800 do
		for z = -3000, 2800, 800 do table.insert(spots, Vector3.new(x, 130, z)) end
	end
	local from = Vector3.new(500, 130, 300) -- most of it opens around Moosewood
	table.sort(spots, function(a, b) return (a - from).Magnitude < (b - from).Magnitude end)
	local found = look()
	for _, p in spots do
		if found or not A.alive then break end
		streamAround(p, 2)
		task.wait(0.2)
		found = look()
	end
	return found
end

-- Goes to where a fish bites. Water loads only close by, so a far trip lands in the area first and then moves to the water.
function A.goFish(fish)
	if A.travelling or A.searching then return end
	for hop = 1, 2 do
		local at = A.whereTo(fish)
		if not at then return end
		if at.here then return hop == 1 and notify("You are at its water already") end
		if at.roams then
			notify("Searching the sea for " .. at.water)
			A.searching = true
			local ok, zone = pcall(A.findWater, at.names)
			A.searching = false
			if not A.alive then return end
			if not ok then log("search error", zone) end
			if not ok or not zone then return notify("No " .. at.water .. " is open now, try again later") end
			return A.toWater(zone, at.water)
		end
		local trip, cave
		if at.pos then trip, cave = A.tripFor(at) end
		if not trip then
			if hop == 1 then notify("No teleport for " .. fish) end
			return
		end
		local done
		if trip == "cave" then
			return A.cave(cave)
		elseif trip == "water" then
			return A.toWater(at.zone, at.water)
		else
			if hop == 2 then return end
			done = A.travel(at.region)
		end
		if not done then return end
		local t0 = os.clock()
		repeat
			task.wait(0.15)
			local now = A.whereTo(fish)
		until now and now.zone or os.clock() - t0 > 3
	end
end

-- Stands you beside a known point, on land or on the sea floor. exact() returns a better point once the place has loaded.
function A.toPoint(point, label, exact)
	if A.travelling or A.searching then return false end
	leaveBoat(player.Character and player.Character:FindFirstChildOfClass("Humanoid"))
	local block, char, hum = travelBlock()
	if block then
		notify(block)
		return false
	end
	A.travelling = true
	local root = char.PrimaryPart
	local goHome, hadFloor = rememberPlace(root), floorUnder(root)
	local start = goHome()
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char, workspace.zones }
	params.RespectCanCollide, params.IgnoreWater = true, true
	local bad = {} -- spots you fell from
	local function look()
		local target = exact and exact() or not exact and point
		if not target then return nil end
		for _, ring in { 5, 8, 12, 18, 25 } do
			for i = 0, 11 do
				local a = i * math.pi / 6
				local hit = workspace:Raycast(target + Vector3.new(math.cos(a) * ring, 6, math.sin(a) * ring), Vector3.new(0, -18, 0), params)
				if hit and hit.Normal.Y > 0.85 and (hit.Instance == workspace.Terrain or hit.Instance.Anchored) then
					local p, firm = hit.Position + Vector3.new(0, 3.4, 0), 0
					for _, o in SIDES do
						if workspace:Raycast(p + o, Vector3.new(0, -5, 0), params) then firm += 1 end
					end
					local open = not workspace:Raycast(p, Vector3.new(0, 3, 0), params)
					-- A wall between you and the point means the wrong room. The point's own model does not count.
					local eye = target + Vector3.new(0, 2, 0)
					local wall = workspace:Raycast(p, eye - p, params)
					local clear = not wall or (wall.Position - eye).Magnitude < 4
					local fell = false
					for _, b in bad do fell = fell or (p - b).Magnitude < 4 end
					if firm == 4 and open and clear and not fell and not A.barred(p, start.Position) and not A.deadly(p) then return p, target end
				end
			end
		end
	end
	local spot
	local ok, e = pcall(function()
		if cfg.cast then A.controls.cast:Set(false) end
		hum:UnequipTools()
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
		local hold = CFrame.new(point + Vector3.new(0, 5, 0)) * root.CFrame.Rotation
		char:PivotTo(hold)
		local t0, seen = os.clock(), nil
		while os.clock() - t0 < 15 and #bad < 4 and A.alive and hum.Health > 0 do
			task.wait(0.15)
			local p, target = look()
			if not (p and seen and (p - seen).Magnitude < 1) then
				seen = p
				continue
			end
			char:PivotTo(CFrame.lookAt(p, Vector3.new(target.X, p.Y, target.Z)))
			task.wait(0.1)
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = false
			local t1, fell = os.clock(), false
			while os.clock() - t1 < 0.6 and not fell do
				task.wait()
				fell = root.Position.Y < p.Y - 8
			end
			if not fell then
				spot = p
				break
			end
			table.insert(bad, p)
			seen = nil
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = true
			char:PivotTo(hold)
		end
	end)
	if not ok then log("point trip error", e) end
	if hum.Health > 0 and not spot then settle(char, root, goHome, hadFloor, start) end
	root.Anchored = false
	A.travelling = false
	log(string.format("trip to %s: %s", label, spot and tostring(spot) or "no safe ground, went back"))
	if A.alive then notify(spot and "Arrived at " .. label or "No safe ground at " .. label .. ", so you are back") end
	return spot ~= nil, spot
end

A.guarded = guarded
-- How to reach a fish's water: "cave", "water", "region", or nil when no tested way leads there.
function A.tripFor(at)
	for _, c in CAVES do
		if at.place == c[1] or at.pos.Y < 100 and at.zone and at.names[c[1]] then return "cave", c[1] end
	end
	if guarded(at.pos) then return nil end
	local r = at.region
	local inside = r and math.abs(at.pos.X - r.x) < r.w / 2 and math.abs(at.pos.Z - r.z) < r.d / 2
	if at.zone then
		if at.pos.Y < 100 then return nil end
		return inside and math.max(at.zone.Size.X, at.zone.Size.Z) > 400 and "region" or "water"
	end
	-- Some islands have a low centre, so their own name counts too.
	if inside and (at.pos.Y > 100 or at.place:sub(1, #r.name) == r.name) then return "region" end
	return nil
end

local function rootOf(p)
	local c = p and p.Parent and p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return hum and hum.Health > 0 and c:FindFirstChild("HumanoidRootPart") or nil
end

-- Far players leave your view. Loading the place they are in brings them back, so this tries the likely places first.
local function findPlayer(p)
	local found = rootOf(p)
	if found then return found end
	local spots = {}
	local c = p.Character
	if c then
		table.insert(spots, c:GetPivot().Position) -- where you last saw them
		local zone = c:FindFirstChild("zone") and c.zone.Value
		for _, z in zone and workspace.zones.player:GetChildren() or {} do
			if z.Name == zone.Name and z:IsA("BasePart") then table.insert(spots, z.Position) end
		end
	end
	for _, r in regions do table.insert(spots, Vector3.new(r.x, 130, r.z)) end
	for _, cave in CAVES do
		for _, z in workspace.zones.player:GetChildren() do
			if z.Name == cave[1] and z:IsA("BasePart") then table.insert(spots, z.Position) end
		end
	end
	for x = -4000, 3200, 800 do
		for z = -3000, 2800, 800 do table.insert(spots, Vector3.new(x, 130, z)) end
	end
	for _, at in spots do
		if not A.alive or not p.Parent then break end
		streamAround(at, 2)
		task.wait(0.2)
		found = rootOf(p)
		if found then break end
	end
	return found
end

-- Puts you beside another player: on their ground, on their boat, or in the water with them.
function A.toPlayer(p)
	if A.travelling or A.searching then return false end
	local label = p.DisplayName
	local other = rootOf(p)
	if not other then
		notify("Looking for " .. label)
		A.searching = true
		local ok, r = pcall(findPlayer, p)
		A.searching = false
		if not A.alive then return false end
		if not ok then log("player search error", r) end
		other = ok and r or nil
	end
	if not other then
		notify("Could not find " .. label)
		return false
	end
	if A.barred(other.Position) then
		notify("The game guards the area " .. label .. " is in")
		return false
	end
	leaveBoat(player.Character and player.Character:FindFirstChildOfClass("Humanoid"))
	local block, char, hum = travelBlock()
	if block then
		notify(block)
		return false
	end
	A.travelling = true
	local root = char.PrimaryPart
	local goHome, hadFloor = rememberPlace(root), floorUnder(root)
	local start = goHome()
	local boats = workspace.active:FindFirstChild("boats")
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char, workspace.zones }
	params.RespectCanCollide, params.IgnoreWater = true, true
	-- They move, so every look uses where they are now.
	local function look()
		local at = other.Position
		for _, ring in { 4, 6, 9, 13 } do
			for i = 0, 11 do
				local a = i * math.pi / 6
				local hit = workspace:Raycast(at + Vector3.new(math.cos(a) * ring, 5, math.sin(a) * ring), Vector3.new(0, -14, 0), params)
				local deck = hit and boats and hit.Instance:IsDescendantOf(boats)
				if hit and hit.Normal.Y > 0.8 and (deck or hit.Instance == workspace.Terrain or hit.Instance.Anchored) then
					local spot, firm = hit.Position + Vector3.new(0, 3.4, 0), 0
					for _, o in SIDES do
						if workspace:Raycast(spot + o, Vector3.new(0, -5, 0), params) then firm += 1 end
					end
					local wall = workspace:Raycast(spot, at - spot, params)
					local clear = not wall or (wall.Position - at).Magnitude < 4 or deck
					if firm >= (deck and 2 or 4) and clear and not workspace:Raycast(spot, Vector3.new(0, 3, 0), params) and not A.barred(spot, start.Position) and not A.deadly(spot) then
						return spot, deck and "their boat" or "ground"
					end
				end
			end
		end
	end
	local function wet(v)
		local c = Vector3.new(v.X // 4, v.Y // 4, v.Z // 4) * 4
		return workspace.Terrain:ReadVoxels(Region3.new(c, c + Vector3.new(4, 4, 4)), 4)[1][1][1] == Enum.Material.Water
	end
	local how
	local ok, e = pcall(function()
		if cfg.cast then A.controls.cast:Set(false) end
		hum:UnequipTools()
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
		local t0 = os.clock()
		while os.clock() - t0 < 10 and A.alive and hum.Health > 0 and rootOf(p) == other do
			char:PivotTo(CFrame.new(other.Position + Vector3.new(0, 7, 0)) * root.CFrame.Rotation)
			task.wait(0.15)
			if rootOf(p) ~= other then break end
			local at = other.Position
			if A.barred(at, start.Position) then break end
			local spot, kind = look()
			-- The ground gets time to load before the water counts.
			if not spot and os.clock() - t0 > 2 then
				local side = at + Vector3.new(6, -2, 0)
				if wet(side) and not A.deadly(side) then spot, kind = side, "water" end
			end
			if spot then
				char:PivotTo(CFrame.lookAt(spot, Vector3.new(at.X, spot.Y, at.Z)))
				root.Anchored = false
				root.AssemblyLinearVelocity = other.AssemblyLinearVelocity
				task.wait(0.5)
				local now = rootOf(p)
				if hum.Health > 0 and (root.Position.Y > spot.Y - 8 or now and (root.Position - now.Position).Magnitude < 40) then
					how = kind
					break
				end
				root.AssemblyLinearVelocity = Vector3.zero
				root.Anchored = true
			end
		end
	end)
	if not ok then log("player trip error", e) end
	if hum.Health > 0 and not how then settle(char, root, goHome, hadFloor, start) end
	root.Anchored = false
	A.travelling = false
	log(string.format("trip to a player: %s", how or "no safe spot, went back"))
	if A.alive then notify(how and "Arrived at " .. label or "No safe spot beside " .. label .. ", so you are back") end
	return how ~= nil, how
end

-- Treasure maps you own: { id, x, y, z, repaired }. The game puts a chest down only for a repaired map.
function A.maps()
	local list = {}
	for id, item in require(RS.client.legacyControllers.DataController).InventoryReplicator.Data.Inventory do
		local sub = item.name == "Treasure Map" and item.sub
		if sub and sub.x then table.insert(list, { id = id, x = sub.x, y = sub.y, z = sub.z, repaired = sub.Repaired == true }) end
	end
	table.sort(list, function(a, b)
		if a.repaired ~= b.repaired then return a.repaired end
		return a.id < b.id
	end)
	return list
end

local JACK = "Jack Marrow"
function A.toJack()
	return A.toPoint(Vector3.new(-2827, 214, 1521), JACK, function()
		local jack = workspace.world.npcs:FindFirstChild(JACK)
		return jack and jack:GetPivot().Position
	end)
end

-- A trip where you hover from spot to spot, so it needs no ground. It waits for your catch, holds the next cast and brings you
-- back with the same rod in your hand. body(go, start, hum) flies you with go(position) and returns the closing words.
function A.hover(run, waiting, body)
	local hold, beat, text, mine
	local ok, e = pcall(function()
		local block, char, hum = travelBlock()
		local t0 = os.clock()
		if block == "Finish your catch first" or A.putAway then
			notify(waiting)
			-- Another tool of the script finishes its own turn first.
			while A.putAway and run.on and A.alive and os.clock() - t0 < 30 do task.wait() end
			if not A.putAway then
				hold = {}
				A.putAway = hold
			end
			repeat
				task.wait()
				block, char, hum = travelBlock()
			until block ~= "Finish your catch first" or not run.on or not A.alive or os.clock() - t0 > 60
		end
		if not run.on then return end
		if block or A.travelling or A.selling or A.searching or A.putAway ~= hold then
			text = block or "Wait until you arrive"
			return
		end
		hold = hold or {}
		A.putAway = hold
		A.travelling, mine = true, true
		local root, before = char.PrimaryPart, char:FindFirstChildOfClass("Tool")
		local goHome, hadFloor = rememberPlace(root), floorUnder(root)
		local start = goHome()
		hum:UnequipTools()
		local at
		beat = RunService.Heartbeat:Connect(function()
			if at and root.Parent then
				root.CFrame = at
				root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			end
		end)
		local fine, words = pcall(body, function(p) at = CFrame.new(p) * start.Rotation end, start.Position, hum)
		local flew = at ~= nil
		at = nil
		beat:Disconnect()
		if hum.Health > 0 then
			if flew then settle(char, root, goHome, hadFloor, start) end
			if before and before.Parent == player.Backpack then hum:EquipTool(before) end
		end
		if not fine then error(words, 0) end
		text = words
	end)
	if beat then beat:Disconnect() end
	if hold and A.putAway == hold then A.putAway = nil end
	if mine then A.travelling = false end
	if not ok then
		log("flight error", e)
		text = "Something broke, see the console"
		local root = player.Character and player.Character.PrimaryPart
		if root then root.Anchored = false end
	end
	if text then
		log(text)
		if A.alive then notify(text) end
	end
end
-- Takes the entry closest to a point out of a list. Entries have a pos.
function A.nearestOf(list, from)
	local pick = 1
	for i, x in list do
		if (x.pos - from).Magnitude < (list[pick].pos - from).Magnitude then pick = i end
	end
	return table.remove(list, pick)
end

-- Opens the chests of your repaired maps, all of them or only the one with that id. A chest opens from 14 studs, also through
-- sand, water and walls. An opened map leaves your inventory.
function A.openChests(only)
	if A.chestRun then return end
	local run = { on = true, done = 0, total = 0, lost = 0 }
	A.chestRun = run
	A.hover(run, "Opens the chests after this catch", function(go, from, hum)
		local inventory = require(RS.client.legacyControllers.DataController).InventoryReplicator
		local left, skipped, misses, home = {}, 0, 0, from
		for _, m in A.maps() do
			if m.repaired and (not only or m.id == only) then
				m.pos = Vector3.new(m.x, m.y, m.z)
				if A.barred(m.pos, home) or A.deadly(m.pos) then skipped += 1 else table.insert(left, m) end
			end
		end
		run.total = #left
		if #left == 0 then return skipped > 0 and "The game guards that area" or "You have no repaired maps" end
		while #left > 0 and run.on and A.alive and hum.Health > 0 and misses < 3 do
			local m = A.nearestOf(left, from)
			from = m.pos
			local gone = false
			for try, up in { 5, 5, 1, 9 } do
				go(m.pos + Vector3.new(0, up, 0))
				task.wait((run.done == 0 and 0.8 or 0.3) + (try - 1) * 0.3) -- the first jump takes the server longer
				if hum.Health <= 0 or not A.alive then break end
				RS.events.open_treasure:FireServer(m.id)
				local t0 = os.clock()
				repeat
					task.wait()
					gone = inventory.Data.Inventory[m.id] == nil
				until gone or os.clock() - t0 > 1.2
				if gone then break end
			end
			if gone then
				run.done, misses = run.done + 1, 0
			else
				run.lost, misses = run.lost + 1, misses + 1
				log("chest did not open", m.id, m.pos)
			end
		end
		return string.format("Opened %d of %d chests", run.done, run.total) .. (run.lost > 0 and ", " .. run.lost .. " did not open" or "")
			.. (skipped > 0 and ", " .. skipped .. " sit in guarded or deadly places" or "")
	end)
	A.chestRun = nil
end

function A.pickMap(id)
	for _, m in A.maps() do
		if m.id == id and m.repaired then return A.openChests(id) end
	end
	return A.toJack()
end

local worthGui, worthLabel, sellButton
local nextWorth, sureUntil = 0, 0
local function hideWorth()
	if worthGui then worthGui:Destroy() end
	worthGui, worthLabel, sellButton, A.mintLabel = nil, nil, nil, nil
end

-- Sits left of the game's own Peppermint count. Where the game hides that count, it sits above the inventory worth.
local function placeMints(zone, edge, y)
	local count, label = zone:FindFirstChild("Peppermints"), A.mintLabel
	if not count or not cfg.mintWorth then
		if label then label.Visible = false end
		return
	end
	if not label then
		label = count:Clone()
		for _, c in label:GetChildren() do
			if not c:IsA("UIStroke") and not c:IsA("UIGradient") then c:Destroy() end
		end
		label.AnchorPoint = Vector2.new(1, 0)
		label.Parent = worthGui
		A.mintLabel = label
	end
	local n = A.mints or 0
	-- What your event fish would add. The unit stands in the game's count beside it.
	label.Text = "+~" .. commas(n) .. (count.Visible and "" or " Peppermints")
	label.TextScaled, label.TextSize = false, 17
	local at, size = count.AbsolutePosition - worthGui.AbsolutePosition, count.AbsoluteSize
	label.Size = UDim2.fromOffset(size.X, size.Y)
	if count.Visible then
		label.Position = UDim2.fromOffset(at.X + size.X - count.TextBounds.X - size.Y * 0.6, at.Y)
	else
		label.Position = UDim2.fromOffset(edge, y - size.Y)
	end
	label.Visible = count.Visible or n > 0
end

-- The first press shows the amount, a second press within 4 seconds sells.
local function pressSell()
	if A.selling or A.travelling then return end
	if os.clock() < sureUntil then
		sureUntil = 0
		task.spawn(A.sellAll)
	else
		sureUntil = os.clock() + 4
	end
	nextWorth = 0
end
A.pressSell = pressSell

local function showWorth()
	local hud = player.PlayerGui:FindFirstChild("hud")
	local zone = hud and hud:FindFirstChild("safezone")
	local coins = zone and zone:FindFirstChild("coins")
	if not (cfg.worth or cfg.sellButton or cfg.mintWorth) or not coins then return hideWorth() end
	if not worthLabel then
		worthGui = Instance.new("ScreenGui")
		worthGui.Name = "FischWorth"
		worthGui.IgnoreGuiInset = true
		worthGui.ResetOnSpawn = false
		local function make(class, props, parent)
			local o = Instance.new(class)
			for k, v in props do o[k] = v end
			o.Parent = parent
			return o
		end
		-- One small pill: what your bag sells for, and the button that sells it.
		A.worthBox = make("Frame", { Name = "Bag", AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(0, 32), BorderSizePixel = 0 }, worthGui)
		A.worthLook = nil
		worthLabel = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), RichText = true, TextXAlignment = Enum.TextXAlignment.Left }, A.worthBox)
		sellButton = make("TextButton", { AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), BorderSizePixel = 0 }, A.worthBox)
		A.sellCorner = make("UICorner", {}, sellButton)
		A.sellEdge = make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, sellButton)
		A.sellButton = sellButton
		worthGui.Parent = gethui()
		nextWorth = 0
	end
	-- The same look as the menu.
	local look = UI.look()
	if A.worthLook ~= look then
		A.worthLook, nextWorth = look, 0
		UI.dress(A.worthBox, 16)
		A.sellCorner.CornerRadius = UDim.new(0, math.min(12 * look.round, 12))
		worthLabel.FontFace, sellButton.FontFace = UI.face("Bold"), UI.face("Bold")
		worthLabel.TextSize, sellButton.TextSize = 17 * look.font[6], 16 * look.font[6]
		worthLabel.TextColor3 = look.barText
		A.sellEdge.Color, A.sellEdge.Enabled = look.sub, look.light == true
	end
	local function short(n) return n >= 1e6 and string.format("%.2fM", n / 1e6) or n >= 1e4 and string.format("%.1fK", n / 1e3) or commas(n) end
	if os.clock() >= nextWorth then
		nextWorth = os.clock() + 0.5
		local all, _, kept = inventoryWorth()
		-- Only what really sells, without favorites and the rarities you turned off.
		worthLabel.Text = '<font color="#' .. look.barSub:ToHex() .. '">Bag</font>  ' .. short(all - kept) .. " C$"
		A.mints = cfg.mintWorth and A.mintWorth() or 0
	end
	local sure = os.clock() < sureUntil
	sellButton.Text = A.selling and "Selling" or sure and "Sell for " .. short((inventoryWorth(true))) .. "?" or "Sell all"
	-- It lights up while it waits for the second press.
	sellButton.BackgroundColor3, sellButton.TextColor3 = sure and look.accents[1] or look.raised, sure and look.ink or look.text
	local TALL = 32
	local words, press = cfg.worth and worthLabel.TextBounds.X or 0, cfg.sellButton and sellButton.TextBounds.X + 24 or 0
	local wide = words + press + (cfg.worth and 28 or 8) - (cfg.worth and cfg.sellButton and 2 or 0)
	worthLabel.Size, sellButton.Size = UDim2.fromOffset(words + 4, TALL), UDim2.fromOffset(press, TALL - 8)
	A.worthBox.Size = UDim2.fromOffset(wide, TALL)
	-- The money text is right aligned, so its left end moves with the amount.
	local at, size = coins.AbsolutePosition - worthGui.AbsolutePosition, coins.AbsoluteSize
	local edge, y = at.X + size.X - coins.TextBounds.X - 16, at.Y
	-- On a small screen it moves up above the slim hotbar.
	if A.dockRight and edge - wide < A.dockRight + 10 then y = math.min(y, A.dockTop - size.Y - 4) end
	-- Up there it would cover the open inventory.
	local covers = y ~= at.Y and A.dockState().inventory and A.dockState().inventory.Visible
	A.worthBox.Position = UDim2.fromOffset(edge, y + size.Y / 2)
	placeMints(zone, edge, y)
	worthLabel.Visible, sellButton.Visible, A.worthBox.Visible = cfg.worth, cfg.sellButton, cfg.worth or cfg.sellButton
	worthGui.Enabled = hud.Enabled and zone.Visible and coins.Visible and not covers
end

---------------------------------------------------------------- fish on the line

-- Shows the fish above the reel bar while you reel, and for a second after.
do
	local gui, box, shown, left
	local Mutations = require(RS.shared.modules.fishing.mutations).Mutations
	local function line(size, y, face)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency, t.AnchorPoint = 1, Vector2.new(0.5, 1)
		t.Size, t.Position = UDim2.fromOffset(700, size + 6), UDim2.fromOffset(0, y)
		t.FontFace, t.TextSize, t.TextColor3 = face, size, Color3.new(1, 1, 1)
		local edge = Instance.new("UIStroke")
		edge.Thickness, edge.Transparency = 2, 0.25
		edge.Parent = t
		return t
	end
	function A.hideHook()
		if gui then gui:Destroy() end
		gui, shown, left = nil, nil, nil
	end
	-- Name and rarity color on top, then rarity, mutation, weight and price.
	function A.hookText(f)
		local lib = FishLib[f.Name] or {}
		local m = f.Mutation and Mutations[f.Mutation]
		local parts = { lib.Rarity }
		if f.Mutation then table.insert(parts, m and m.Display or f.Mutation) end
		if tonumber(f.Weight) then table.insert(parts, (string.format("%.1f", f.Weight):gsub("%.0$", "")) .. " kg") end
		local ok, price = pcall(Fishing.SellFish, Fishing, player, { name = f.Name, sub = { Weight = f.Weight, Mutation = f.Mutation, Shiny = f.Shiny, Sparkling = f.Sparkling } }, true)
		if ok and tonumber(price) and price > 0 then table.insert(parts, commas(math.ceil(price)) .. " C$") end
		return (f.Shiny and "Shiny " or "") .. (f.Sparkling and "Sparkling " or "") .. f.Name, table.concat(parts, ", "), Rarities[lib.Rarity]
	end
	function A.drawHook()
		local r = cfg.hookName and A.reel
		if not r or not r.fish then
			if not shown then return end
			left = left or os.clock()
			if not cfg.hookName or os.clock() - left > 1 then A.hideHook() end
			return
		end
		if shown ~= r then
			A.hideHook()
			local face = Font.fromEnum(Enum.Font.GothamBold)
			gui = Instance.new("ScreenGui")
			gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "FischHook", true, false, 50
			box = Instance.new("Frame")
			box.Name, box.BackgroundTransparency, box.Size = "Box", 1, UDim2.fromOffset(0, 0)
			box.Parent = gui
			local name, info = line(28, -24, face), line(17, 0, Font.fromEnum(Enum.Font.GothamMedium))
			name.Name, info.Name = "Fish", "Info"
			local top, under, rarity = A.hookText(r.fish)
			name.Text, info.Text = top, under
			if rarity then
				name.TextColor3 = rarity.ColorLight or rarity.Color
				if rarity.ColorGradient then
					local fade = Instance.new("UIGradient")
					fade.Color = rarity.ColorGradient
					fade.Parent = name
				end
			end
			name.Parent, info.Parent = box, box
			gui.Parent = gethui()
			shown, left = r, nil
		end
		-- Sits above the bar and the game's own hint.
		local bar = r.reel_bar
		if bar and bar.Parent and bar.AbsoluteSize.X > 0 then
			local at = bar.AbsolutePosition - gui.AbsolutePosition
			box.Position = UDim2.fromOffset(math.round(at.X + bar.AbsoluteSize.X / 2), math.round(math.max(90, at.Y - bar.AbsoluteSize.X * 0.185)))
		end
	end
	table.insert(conns, RunService.Heartbeat:Connect(function()
		if not shown and not A.reel then return end
		wake()
		A.drawHook()
	end))
end

---------------------------------------------------------------- menu

-- The page bar: caption, then page, icon, what it does and a short name for pages that hold another page.
local ui = UI.new({ title = "Fisch Auto", key = cfg.key, size = cfg.size, theme = cfg.theme, groups = {
	{ "",
		{ "Home", "house", "Your switches and what the script does right now" } },
	{ "Catch",
		{ "Fishing", "fish", "Cast, shake, reel, speed and crab cages" },
		{ "Fish finder", "crosshairs", "Find one fish, or harpoon the best ones" },
		{ "Radar", "location-pin", "Fish zones and Aurora Totems" },
		{ "Bestiary", "book-open", "What you still miss and where it swims" } },
	{ "Travel",
		{ "Map", "location-pin-map", "Click an island, a hidden place or a chest" },
		{ "Events", "gift-box", "Fischmas steps, side quests and rushes", "Wish Ticket" },
		{ "Quests", "flag", "Step by step guides", "All guides" } },
	{ "You",
		{ "Player", "person-running", "Move faster, stay alive, teleport to people" },
		{ "Skins", "paint-brush", "Give your rod another look" },
		{ "Appraise", "tag-sparkle", "Roll until you get the mutation you want" },
		{ "Stats", "chart-line", "This session in numbers" } },
	{ "Setup",
		{ "Visuals", "sun", "Light, sky, water and fishing effects" },
		{ "Settings", "gear", "Themes, menu key, menu size and screen text" } },
} })
A.ui, A.controls = ui, {}
A.home = ui:Tab("Home")
notify = function(s) ui:Notify(s, 3) end
A.notify = function(s) ui:Notify(s, 8) end

-- Binds a control to a cfg key and saves on change.
local function bind(key, extra)
	return function(v)
		cfg[key] = v
		save()
		if extra then extra(v) end
	end
end

local fishing = ui:Tab("Fishing")
local auto = fishing:Section("Automation")
A.controls.cast = auto:Toggle({ name = "Auto cast", desc = "Recasts while you hold a rod and stand still", value = cfg.cast, callback = bind("cast") })
A.controls.castKey = auto:Keybind({ name = "Auto cast key", desc = "Turns Auto cast on and off. Backspace clears it", value = cfg.castKey, callback = bind("castKey"), mouse = true, none = true })
do
	local UIS, last = game:GetService("UserInputService"), 0
	table.insert(conns, UIS.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		local name = kind == Enum.UserInputType.Keyboard and input.KeyCode.Name or kind == Enum.UserInputType.MouseButton3 and "MouseButton3" or nil
		if not name or name ~= cfg.castKey or ui.capturing or UIS:GetFocusedTextBox() then return end
		-- The gap drops repeat events, so holding the key flips it once.
		local gap = os.clock() - last
		last = os.clock()
		if gap < 0.2 then return end
		A.controls.cast:Set(not cfg.cast)
		ui:Notify(cfg.cast and "Auto cast on" or "Auto cast off", 2)
	end))
end
A.controls.shake = auto:Toggle({ name = "Auto shake", desc = "Clicks the shake popups after a cast", value = cfg.shake, callback = bind("shake") })
A.controls.reel = auto:Toggle({ name = "Auto reel", desc = "Holds the bar on the fish", value = cfg.reel, callback = bind("reel") })
A.controls.knife = auto:Toggle({ name = "Count the start knife", desc = "Black Fairy only. More Purgatorial fish, but the server sees a drop it did not expect", value = cfg.knife, callback = bind("knife") })
A.controls.bossMoves = auto:Toggle({ name = "Boss and rod moves", desc = "Auto reel leaves attacks, catches prizes and times the Black Fairy", value = cfg.bossMoves, callback = bind("bossMoves") })
A.controls.pull = auto:Toggle({ name = "Auto pull", desc = "Clicks the buttons after you harpoon a fish", value = cfg.pull, callback = bind("pull") })

-- Roblox calls you idle after 2 minutes without input and kicks you at 20. Fisch tags you [AFK] when the window loses focus.
function A.buildIdle()
	local UIS, afk = game:GetService("UserInputService"), RS.events:WaitForChild("afk")
	local last, wait_ = os.clock(), math.random(55, 95)
	A.idle = { presses = 0, refused = 0, idled = 0, tags = 0 }

	-- F15 does nothing in the game, but it counts as input. The executor loses the right to send keys for seconds at a time,
	-- so a refused press leaves the clock alone and the loop tries again a second later.
	local function send(down, tries)
		for _ = 1, tries do
			wake()
			if pcall(VIM.SendKeyEvent, VIM, down, Enum.KeyCode.F15, false, game) then return true end
			A.idle.refused += 1
			task.wait(0.1)
		end
		return false
	end
	local pressing = false
	local function press()
		if pressing then return end
		pressing = true
		if send(true, 5) then
			A.idle.presses += 1
			last, wait_ = os.clock(), math.random(55, 95)
			task.wait(0.05 + math.random() * 0.08)
			send(false, 300)
		end
		pressing = false
	end
	A.idle.press = press
	local function here()
		A.idle.tags += 1
		afk:FireServer(false)
	end
	local function touched() last = os.clock() end

	table.insert(conns, UIS.InputBegan:Connect(touched))
	table.insert(conns, UIS.InputChanged:Connect(touched))
	table.insert(conns, player.Idled:Connect(function()
		A.idle.idled += 1
		if cfg.antiAfk then
			last = -math.huge
			press()
		end
	end))
	-- The game reports you away first, this answers after it.
	table.insert(conns, UIS.WindowFocusReleased:Connect(function()
		task.wait(0.4 + math.random() * 0.4)
		if A.alive and cfg.antiAfk then here() end
	end))
	task.spawn(function()
		while A.alive do
			if cfg.antiAfk and os.clock() - last > wait_ then press() end
			task.wait(1)
		end
	end)

	A.controls.antiAfk = auto:Toggle({ name = "Anti AFK", desc = "Stops the idle kick and the AFK tag", value = cfg.antiAfk, callback = bind("antiAfk", function(v)
		if v and isrbxactive and not isrbxactive() then here() end
	end) })
	if cfg.antiAfk and isrbxactive and not isrbxactive() then here() end
end
A.buildIdle()

local human = fishing:Section("Natural play")
A.controls.natural = human:Toggle({ name = "Play like a person", desc = "Varies casts, catches and timing", value = cfg.natural, callback = bind("natural") })
local function percent(v) return string.format("%d%%", v) end
A.controls.perfectCatch = human:Slider({ name = "Perfect catches", desc = "How many catches stay perfect", min = 0, max = 100, step = 5, value = cfg.perfectCatch, format = percent, callback = bind("perfectCatch") })
A.controls.perfectCast = human:Slider({ name = "Perfect casts", desc = "How many casts hit the green", min = 0, max = 100, step = 5, value = cfg.perfectCast, format = percent, callback = bind("perfectCast") })
A.controls.record = human:Info({ name = "Perfect so far", value = "" })
task.spawn(function()
	while A.alive do
		local ok, text = pcall(function()
			local st = workspace.PlayerStats[player.Name].T[player.Name].Stats
			local all, good = st.tracker_fishcaught.Value, st.tracker_perfectcatches.Value
			return string.format("%s of %s, %.0f%%", commas(good), commas(all), all > 0 and good / all * 100 or 0)
		end)
		if ok then A.controls.record:Set(text) end
		task.wait(3)
	end
end)

local pace = fishing:Section("Speed")
A.controls.castDelay = pace:Slider({
	name = "Cast delay", desc = "Wait before the next cast", min = 0, max = 5, step = 0.5, value = cfg.castDelay,
	format = function(v) return string.format("%gs", v) end,
	callback = bind("castDelay"),
})
A.controls.instant = pace:Toggle({ name = "Instant cast", desc = "Throws at once and puts the bobber straight into the water", value = cfg.instant, callback = bind("instant") })
A.controls.early = pace:Toggle({ name = "Reel head start", desc = "Fills the bar while the game still waits, so you finish as soon as it allows. Not for bosses", value = cfg.early, callback = bind("early") })
A.controls.speed = pace:Slider({
	name = "Reel speed", desc = "How fast the reel runs. 1x is normal", min = 1, max = 3, step = 0.25, value = cfg.speed,
	format = function(v) return string.format("%gx", v) end,
	callback = bind("speed", function(v)
		if A.reel then
			A.current.speed = v
			setSpeed(v)
		end
	end),
})
A.controls.shakeRate = pace:Slider({
	name = "Shake clicks", desc = "Clicks per second. Max is the game's own limit", min = 1, max = 4, step = 0.5, value = cfg.shakeRate,
	format = function(v) return v >= 4 and "Max" or string.format("%g/s", v) end,
	callback = bind("shakeRate"),
})
A.controls.pullRate = pace:Slider({
	name = "Pull clicks", desc = "Harpoon clicks per second", min = 2, max = 10, step = 1, value = cfg.pullRate,
	format = function(v) return string.format("%g/s", v) end,
	callback = bind("pullRate"),
})

-- Crab cages. Placing and claiming are one server call each, so both run without the mouse.
-- Every spot passes the game's own reach, room and water checks first. The pace follows what the server accepts.
function A.buildCages()
	local C = require(RS.client.legacyControllers.CrabCageController)
	local Rules = require(RS.shared.modules.SharedCrabCage)
	local kinds = require(RS.shared.modules.library.crabcages)
	local net = require(RS.packages.Net)
	local placeCall, claimCall = net:RemoteFunction("CrabCage/Place"), net:RemoteFunction("CrabCage/Claim")
	local REACH = Rules.Constants.PLACE_RANGE - 1
	local ALL = 200
	local K = { state = "Idle", gap = Rules.Constants.PLACE_INTERVAL, claimGap = 0.1, placed = 0, claimed = 0 }
	A.cages = K

	local function stack(name)
		local n = 0
		for _, item in Inventory:TryIndex({ "Inventory" }) or {} do
			if item.name == name then n += item.sub and item.sub.Stack or 1 end
		end
		return n
	end
	-- The cage in your hand, or the strongest one you carry.
	local function pickTool()
		local char = player.Character
		local held = char and char:FindFirstChildOfClass("Tool")
		if held and kinds.byName[held.Name] then return held end
		local best
		for _, t in player.Backpack:GetChildren() do
			local k = kinds.byName[t.Name]
			if k and (not best or (k.Durability or 0) + (k.Luck or 0) > (kinds.byName[best.Name].Durability or 0) + (kinds.byName[best.Name].Luck or 0)) then best = t end
		end
		return best
	end

	local GRID = {}
	for x = -15, 15, 3 do
		for z = -15, 15, 3 do
			if x * x + z * z <= REACH * REACH then table.insert(GRID, Vector3.new(x, 0, z)) end
		end
	end
	table.sort(GRID, function(a, b) return a.Magnitude < b.Magnitude end)
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	down.FilterDescendantsInstances = { workspace.zones.fishing }
	-- Free water around you, nearest first. The second value is the game's own reason when there is none.
	local function spots(id)
		local from, list, why = player.Character.PrimaryPart.Position, {}, "Stand closer to the water"
		for _, o in GRID do
			for _, up in { 14, 6, 1 } do
				local hit = workspace:Raycast(from + o + Vector3.new(0, up, 0), Vector3.new(0, -up - 16, 0), down)
				if hit and hit.Normal.Y > 0.1 and (hit.Position - from).Magnitude <= REACH then
					local cf = Rules:RoundCFrame(hit.Position, CFrame.lookAt(hit.Position, from))
					local ok, no = Rules:OccupancyCheck(cf)
					if ok then ok, no = Rules:FindZone(cf, id) end
					if ok then
						table.insert(list, cf)
						break
					end
					why = no or why
				end
			end
		end
		return list, why
	end
	K.spots = spots

	-- Runs calls side by side. next() gives a job or nil, call(job) returns accepted and the server's words.
	local function pump(key, floor, nextJob, call, going)
		local flying, wins, losses, said, stop = 0, 0, 0, nil, false
		while going() and not stop do
			if flying >= 5 then
				task.wait()
				continue
			end
			local job = nextJob(flying)
			if not job then
				if flying == 0 then break end
				task.wait()
				continue
			end
			flying += 1
			task.spawn(function()
				local settled = false
				local function close(ok, text)
					if settled then return end
					settled = true
					flying -= 1
					if ok then
						wins, losses = wins + 1, 0
						if wins % 5 == 0 then K[key] = math.max(K[key] * 0.8, floor) end
					else
						losses += 1
						said = text or said
						K[key] = math.min(K[key] * 1.5, 0.6)
						if losses >= 6 then stop = true end
					end
				end
				task.delay(6, close, false, "The server did not answer")
				local fine, ok, text = pcall(call, job)
				if not fine then log("cage call error", ok) end
				close(fine and ok, fine and text or nil)
			end)
			task.wait(K[key])
		end
		local t0 = os.clock()
		while flying > 0 and os.clock() - t0 < 6 do task.wait() end
		return wins, stop and said or nil, said
	end

	-- Lets a catch finish and holds the next cast until the cages are done.
	local function settled()
		local block, char, hum = travelBlock()
		if block ~= "Finish your catch first" then return block, char, hum end
		K.hold = A.putAway or {}
		A.putAway = K.hold
		notify("Starts after this catch")
		local t0 = os.clock()
		while block == "Finish your catch first" and K.on and A.alive and os.clock() - t0 < 60 do
			task.wait()
			block, char, hum = travelBlock()
		end
		wake()
		return block, char, hum
	end

	local place, collect
	local function finish(ok, text)
		K.busy, K.on = nil, false
		if K.hold and A.putAway == K.hold then A.putAway = nil end
		K.hold = nil
		if not A.alive then return end
		wake()
		place:Set("Place")
		collect:Set("Collect")
		if not ok then
			log("cage error", text)
			text = "Something broke, see the console"
		end
		K.state = text
		notify(text)
		log("cages: " .. text)
	end
	local function start(kind, button, fn)
		if K.busy then
			K.on = false
			return
		end
		K.busy, K.on = kind, true
		button:Set("Stop")
		task.spawn(function()
			wake()
			finish(pcall(fn))
		end)
	end

	local function placeAll()
		local block, char, hum = settled()
		if block then return block end
		if A.travelling or A.selling then return "Wait until you arrive" end
		if not Rules.Constants.ALLOWED_STATES[hum:GetState()] then return "Stand on firm ground first" end
		local tool = pickTool()
		if not tool then return "You carry no crab cages" end
		local name, id = tool.Name, kinds.byName[tool.Name].Id
		local free, why = spots(id)
		if #free == 0 then return why end
		local before = char:FindFirstChildOfClass("Tool")
		if before ~= tool then hum:EquipTool(tool) end
		task.wait(0.35)
		wake()
		local have = stack(name)
		local want = cfg.cageCount >= ALL and have or math.min(cfg.cageCount, have)
		local sent, done, turn, from, again = 0, 0, 0, char.PrimaryPart.Position, {}
		local t0 = os.clock()
		local _, dead, said = pump("gap", 0.08, function(flying)
			if done + flying >= want then return nil end
			-- You walked, so the spots around you are other ones now.
			if (char.PrimaryPart.Position - from).Magnitude > 1.5 then
				from, turn = char.PrimaryPart.Position, 0
				free, again = spots(id), {}
			end
			local job = table.remove(again)
			if job then return job end
			if #free == 0 then return nil end
			-- Cages do not block each other, so a full round starts over at the first spot.
			turn = turn % #free + 1
			return free[turn]
		end, function(cf)
			local ok, text = placeCall:InvokeServer(cf, id)
			sent += 1
			if ok then
				done += 1
				K.placed += 1
			elseif #again < 5 then
				table.insert(again, cf)
			end
			return ok, text
		end, function()
			return K.on and A.alive and hum.Health > 0 and tool.Parent == char
		end)
		K.took = os.clock() - t0
		log(string.format("cages: %d calls, %d placed in %.1f s, pace %.2f s, last words %s", sent, done, K.took, K.gap, tostring(said)))
		if hum.Health > 0 and tool.Parent == char or not tool.Parent then
			hum:UnequipTools()
			if before and before ~= tool and before.Parent == player.Backpack then hum:EquipTool(before) end
		end
		if done == 0 then return dead or said or "No cage placed" end
		return string.format("Placed %d cages in %.1f s%s", done, K.took, dead and ". " .. dead or "")
	end

	local function ready()
		local root, list = player.Character and player.Character.PrimaryPart, {}
		for _, c in C.ActiveCages do
			if c.data.s == Rules.CageState.Claimable and not c.pending then table.insert(list, c) end
		end
		if root then
			table.sort(list, function(a, b) return (a.pos.Position - root.Position).Magnitude < (b.pos.Position - root.Position).Magnitude end)
		end
		return list
	end
	local function near(c, reach)
		local root = player.Character and player.Character.PrimaryPart
		return root ~= nil and (c.pos.Position - root.Position).Magnitude <= reach
	end
	-- The same steps the game takes when you hold E on a cage.
	local function claim(c)
		c.pending = "claim"
		local shown = c.model ~= nil
		if shown then C:RemoveModel(c) end
		local ok, text = claimCall:InvokeServer(c.id)
		if ok then
			K.claimed += 1
		else
			c.pending = nil
			if shown then
				wake()
				C:AddModel(c)
			end
		end
		return ok, text
	end
	local function claimAll(list, going)
		local i = 0
		return pump("claimGap", 0.05, function()
			i += 1
			return list[i]
		end, claim, going)
	end

	local function collectAll()
		local list = ready()
		if #list == 0 then return next(C.ActiveCages) and "No cage is ready yet" or "You have no cages out" end
		local function going() return K.on and A.alive end
		local t0, got, words = os.clock(), 0, nil
		local close, far = {}, {}
		for _, c in list do table.insert(near(c, REACH) and close or far, c) end
		if #close > 0 then
			local n, dead, said = claimAll(close, going)
			got, words = got + n, said
			if dead then return string.format("Collected %d. %s", got, dead) end
		end
		-- One far cage shows whether the server lets you claim from here.
		if #far > 0 and K.remote == nil and going() then
			local ok, text = claim(far[1])
			K.remote = ok and true or false
			log("far claim:", tostring(ok), tostring(text))
			if ok then got += 1 table.remove(far, 1) end
		end
		if #far > 0 and K.remote and going() then
			local n, _, said = claimAll(far, going)
			got, words, far = got + n, said or words, {}
		end
		local skipped = 0
		if #far > 0 and going() then
			local block, char, hum = settled()
			if block or A.travelling or A.selling then return string.format("Collected %d. For the rest: %s", got, block or "wait until you arrive") end
			A.travelling = true
			local root = char.PrimaryPart
			local goHome, hadFloor = rememberPlace(root), floorUnder(root)
			local first = goHome()
			local fine, e = pcall(function()
				root.AssemblyLinearVelocity = Vector3.zero
				root.Anchored = true
				while #far > 0 and going() and hum.Health > 0 do
					local c = table.remove(far, 1)
					if c.data.s ~= Rules.CageState.Claimable or c.pending or not C.ActiveCages[c.id] then continue end
					local at = c.pos.Position + Vector3.new(0, 5, 0)
					if A.barred(at, first.Position) or A.deadly(at) then
						skipped += 1
						continue
					end
					-- Held in the air above the cages, so you never touch the water.
					char:PivotTo(CFrame.new(at) * root.CFrame.Rotation)
					task.wait(0.35)
					wake()
					local here = { c }
					for i = #far, 1, -1 do
						if near(far[i], REACH) then table.insert(here, table.remove(far, i)) end
					end
					local n, dead, said = claimAll(here, going)
					got, words = got + n, said or words
					if dead then break end
				end
			end)
			if not fine then log("cage trip error", e) end
			wake()
			if hum.Health > 0 then settle(char, root, goHome, hadFloor, first) end
			root.Anchored = false
			A.travelling = false
		end
		local text = got > 0 and string.format("Collected %d cages in %.1f s", got, os.clock() - t0) or words or "The server gave you nothing"
		if skipped > 0 then text ..= string.format(". %d sit in a guarded or deadly area", skipped) end
		return text
	end
	K.collectAll, K.placeAll = collectAll, placeAll

	local box = fishing:Section("Crab cages")
	place = box:Button({ name = "Place cages", desc = "Fills the water around you with your cages", text = "Place", callback = function() A.placeCages() end })
	collect = box:Button({ name = "Collect cages", desc = "Claims every ready cage, wherever it is", text = "Collect", callback = function() A.collectCages() end })
	A.controls.cagePlace, A.controls.cageCollect = place, collect
	function A.placeCages() start("place", place, placeAll) end
	function A.collectCages() start("collect", collect, collectAll) end
	A.controls.cageAuto = box:Toggle({ name = "Auto collect", desc = "Claims cages as they fill, without moving you", value = cfg.cageAuto, callback = bind("cageAuto") })
	A.controls.cageCount = box:Slider({ name = "Cages to place", desc = "Uses the cage in your hand, or your best one", min = 5, max = ALL, step = 5, value = cfg.cageCount,
		format = function(v) return v >= ALL and "All" or tostring(v) end, callback = bind("cageCount") })
	local sOut, sHeld, sBait = box:Info({ name = "Cages out", value = "0" }), box:Info({ name = "Cages carried", value = "0" }), box:Info({ name = "Bait for them", value = "None" })

	task.spawn(function()
		local err
		while A.alive do
			wake()
			local ok, e = pcall(function()
				local full = ready()
				if cfg.cageAuto and not K.busy and #full > 0 then
					local list = {}
					for _, c in full do
						if K.remote or near(c, REACH) then table.insert(list, c) end
					end
					if #list > 0 then
						K.busy, K.on = "auto", true
						local fine, no = pcall(claimAll, list, function() return A.alive and cfg.cageAuto end)
						K.busy, K.on = nil, false
						if not fine then error(no) end
						wake()
					end
				end
				if not (ui.window.Visible and ui.current == fishing) then return end
				wake()
				local out = 0
				for _ in C.ActiveCages do out += 1 end
				sOut:Set(string.format("%d, %d ready", out, #full))
				local tool = pickTool()
				sHeld:Set(tool and string.format("%d %s", stack(tool.Name), (tool.Name:gsub(" Crab Cage", ""):gsub("^Crab Cage$", "normal"))) or "None")
				local bait = workspace.PlayerStats[player.Name].T[player.Name].Stats.bait
				local left = bait:FindFirstChild("bait_" .. bait.Value)
				sBait:Set(left and left.Value > 0 and string.format("%s x%s", bait.Value, commas(left.Value)) or "None")
			end)
			if not ok and err ~= e then
				err = e
				log("cage loop error", e)
			end
			task.wait(0.5)
		end
	end)
end
A.buildCages()

A.radarTab = ui:Tab("Radar")
local radar = A.radarTab:Section("Fish zones")
A.controls.zones = radar:Toggle({ name = "Show fish zones", desc = "Marks where each fish is common, no radar needed", value = cfg.zones, callback = bind("zones", function(v)
	if v then showZones() else hideZones() end
end) })
A.controls.zoneRange = radar:Slider({
	name = "View distance", desc = "How far away zones stay visible", min = 100, max = 1500, step = 50, value = cfg.zoneRange,
	format = function(v) return string.format("%d studs", v) end,
	callback = bind("zoneRange", function() if cfg.zones then showZones() end end),
})

local finder = ui:Tab("Fish finder")
local find = finder:Section("Look for a fish")
local typed, chosen = cfg.fish, FishLib[cfg.fish] and cfg.fish or nil
local nextFind = 0
local function choose(name)
	if name ~= chosen then
		chosen = name
		cfg.fish = name or ""
		save()
	end
	nextFind = 0
end
A.controls.fishBox = find:Input({ placeholder = "Type a fish name", value = cfg.fish, callback = function(s)
	typed = s
	choose(matches(s, swimming())[1])
end })
A.controls.fishCard = find:Card({})
A.controls.fishMark = find:Toggle({ name = "Highlight it", desc = "Marks every one near you with its distance", value = cfg.fishMark, callback = bind("fishMark", function() nextFind = 0 end) })
local gunSection = finder:Section("Harpoon")
A.controls.hunt = gunSection:Toggle({ name = "Auto harpoon", desc = "Harpoons the best fish around the spot where you turn this on", value = false, callback = function(v) A.hunt(v) end })
A.controls.huntFor = gunSection:Choice({ name = "Go for", desc = "Mints takes the Fischmas fish worth the most Peppermints", options = { "XP", "Mints" }, value = cfg.huntFor, callback = bind("huntFor") })
A.controls.huntRange = gunSection:Slider({
	name = "Stay within", desc = "How far from your start auto harpoon goes", min = 50, max = 1000, step = 25, value = cfg.huntRange,
	format = function(v) return string.format("%d studs", v) end,
	callback = bind("huntRange"),
})
A.controls.huntWalls = gunSection:Toggle({ name = "Go through walls", desc = "Also takes fish behind walls. Off keeps you on your side", value = cfg.huntWalls, callback = bind("huntWalls", function()
	local h = A.hunting
	if not h then return end
	for uid in h.wallSkip do h.skip[uid] = nil end
	table.clear(h.wallSkip)
	h.walled = nil
end) })
A.controls.bestXp = gunSection:Toggle({ name = "Mark the best XP fish", desc = "Blue arrow on the fish near you that gives the most XP", value = cfg.bestXp, callback = bind("bestXp", function() nextFind = 0 end) })
A.controls.best = gunSection:Toggle({ name = "Mark the best fish", desc = "Green arrow on the fish near you that sells for the most", value = cfg.best, callback = bind("best", function() nextFind = 0 end) })
A.controls.fishPicks = finder:Section("Matches and fish near you"):Picks({ max = 12, empty = "No fish swimming near you", callback = function(name)
	typed = name
	A.controls.fishBox:Set(name)
	choose(name)
end })

local function place(f) return f.From and f.From ~= "None" and ", " .. f.From or "" end
local function updateFinder(by)
	local f = chosen and FishLib[chosen]
	if f then
		local e = by[chosen]
		local r = Rarities[f.Rarity]
		A.controls.fishCard:Set({
			image = type(f.Icon) == "string" and f.Icon or "", title = chosen, color = r and r.Color,
			line1 = f.Rarity .. place(f), line2 = f.Hint and tostring(f.Hint) or "",
			right = e and string.format("%d near you", #e.list) or "None near you",
		})
	elseif plain(typed) == "" then
		A.controls.fishCard:Set({ title = "No fish picked", line1 = "Type a name, or click a fish below", line2 = "The game loads fish about 300 studs around you" })
	else
		A.controls.fishCard:Set({ title = "No fish with that name", line1 = "Check the spelling, or clear the box to see what swims near you" })
	end

	-- Matches for the text first. With an empty box or a full name, everything near you.
	local names, seen = {}, {}
	local function add(n)
		if not seen[n] and #names < 12 then
			seen[n] = true
			table.insert(names, n)
		end
	end
	if chosen then add(chosen) end
	if plain(typed) ~= "" and typed ~= chosen then
		for _, n in matches(typed, by) do add(n) end
	else
		local near = {}
		for n in by do table.insert(near, n) end
		table.sort(near, function(a, b)
			local x, y = FishLib[a] and Rarities[FishLib[a].Rarity], FishLib[b] and Rarities[FishLib[b].Rarity]
			local ox, oy = x and x.Order or 0, y and y.Order or 0
			if ox ~= oy then return ox > oy end
			return a < b
		end)
		for _, n in near do add(n) end
	end
	local rows = {}
	for i, n in names do
		local e, lib = by[n], FishLib[n]
		local r = lib and Rarities[lib.Rarity]
		rows[i] = { value = n, left = n, right = e and string.format("%d near, %d studs", #e.list, e.near) or "Not near you", color = r and r.Color, on = n == chosen }
	end
	A.controls.fishPicks:Set(rows)
end

table.insert(conns, RunService.Heartbeat:Connect(function()
	wake()
	if os.clock() < nextFind then return end
	nextFind = os.clock() + 0.2
	local shown = ui.window.Visible and ui.current == finder
	local mark = cfg.fishMark and chosen
	local arrows = cfg.best or cfg.bestXp
	if not arrows and (tops.money.best or tops.xp.best) then showBest({}) end
	if not shown and not mark and not arrows then
		if next(marks) then showMarks(nil, {}) end
		if next(solids) then syncSolids() end
		return
	end
	local by = swimming()
	showBest(by)
	showMarks(mark or nil, by)
	syncSolids()
	if shown then updateFinder(by) end
end))

-- How long each area's bestiary still takes you. It uses the game's own catch odds with your best rod for each water.
function A.buildEase()
	local RSL = RS.shared.modules.library
	local Bestiary = require(RS.shared.modules.Bestiary)
	local Pools, CrabPools = require(RSL.fish.zones), require(RSL.fish.zones.crabzone)
	local Places, RodInfo = require(RSL.locations), require(RSL.rods)
	local RodEnchants = require(RSL.rods.enchants)
	local Groups = require(RSL.rarities).OrderedChanceGroups
	local CAST = 6 -- seconds from one cast to the next
	local QUICK = 20 * 60 -- a fish that takes longer than this is not an easy one
	local E = { list = {}, fish = {}, ready = false }
	A.ease = E

	-- Chance per cast of every fish in a water, without bait. Nil when none of your rods works there.
	local function odds(water)
		local z = Pools[water]
		local rod = A.bestRod({ water }, 0)
		if not rod then return nil end
		local ok, stats = pcall(function() return Fishing:GetRodStats(player, rod) end)
		local ok2, boosts = pcall(function() return RodEnchants:GetStatBoostsForPlayer(player, rod) end)
		if not ok or type(stats) ~= "table" then stats = RodInfo[rod] end
		local luck = (tonumber(stats.Luck) or 0) + (ok2 and type(boosts) == "table" and tonumber(boosts.Luck) or 0)
		local strength = tonumber(stats.Strength) or math.huge
		local sums, fits, spare = {}, {}, 0
		for i = #Groups, 1, -1 do
			local g = Groups[i]
			local base = g.BaseChance * (z.RarityBaseChanceBoosts and z.RarityBaseChanceBoosts[g.Name] or 1)
				+ luck / 100 * g.LuckFactor * (z.RarityLuckFactorBoosts and z.RarityLuckFactorBoosts[g.Name] or 1)
			local sum = 0
			for _, name in z.Pool do
				local f = FishLib[name]
				local chance = f and tonumber(f.Chance) or 0
				if chance > 0 and not f.StrictZoneChance and (f.ChanceGroup or Rarities[f.Rarity] and Rarities[f.Rarity].ChanceGroup) == g.Name
					and strength >= f.WeightPool[1] / 10 and (tonumber(f.BlockPassiveCapture) or 0) <= 5 and not (f.BlockRods and table.find(f.BlockRods, rod)) then
					sum += chance
					fits[name] = { i, chance }
				end
			end
			-- A rarity with no fish here hands its share to the next one down.
			if sum > 0 then
				sums[i] = { sum, math.max(base, 0) + spare }
				spare = 0
			else
				spare += base
			end
		end
		if spare > 0 and sums[2] then sums[2][2] += spare end
		local weight, total = {}, 0
		for name, at in fits do
			local f, s = FishLib[name], sums[at[1]]
			local w = math.max(at[2] / (f.FinalChanceDivisor or 1) / s[1] * s[2], at[2] / 2000)
			-- Half of the time it is the wrong time of day, which leaves a quarter of the chance.
			if f.FavouriteTime and f.FavouriteTime ~= "None" then w *= 0.625 end
			weight[name] = w
			total += w
		end
		for name, w in weight do weight[name] = total > 0 and w / total or 0 end
		for _, name in z.Pool do
			local strict = FishLib[name] and tonumber(FishLib[name].StrictZoneChance)
			if strict then weight[name] = strict / 100 end
		end
		return weight, rod
	end

	-- Seconds until every one of these has bitten once.
	local function until_all(chances)
		local sum, t, step = 0, 0, 2
		while t < 20000 do
			local all = 1
			for _, p in chances do all *= 1 - math.exp(-p * t) end
			if all > 0.995 then break end
			sum += (1 - all) * step
			t += step
			step = math.max(2, t / 40)
		end
		return sum * CAST
	end

	local function passing(water)
		return Pools[water].IsHunt or water == "Brine Storm" or water == "Open Ocean" or water:find("Serpent$") ~= nil
	end

	-- Places the game counts as found.
	local function been(name)
		local stats = workspace:FindFirstChild("PlayerStats") and workspace.PlayerStats:FindFirstChild(player.Name)
		local found = stats and stats:FindFirstChild("tracker_locationsdiscovered", true)
		return found ~= nil and found:FindFirstChild(name .. "Discovered") ~= nil
	end
	-- How to get to an area: a function that takes you there, or nil.
	local function way(name)
		for _, r in A.regions do
			if r.name == name then return function() return A.travel(r) end end
		end
		for _, c in A.caves do
			if c[1] == name then return function() return A.cave(name) end end
		end
		for _, s in A.spots do
			if s[1]:sub(1, #name) == name or s[2] == name then return function() return A.toPoint(s[3], s[1]) end end
		end
		return nil
	end
	E.odds, E.passing = odds, passing

	-- What the server says when it turns your casts down in a water, or nil when you are free to fish there.
	function A.locked(water)
		local check = Pools[water] and Pools[water].CustomCondition
		if type(check) ~= "function" then return nil end
		local stats = workspace:FindFirstChild("PlayerStats") and workspace.PlayerStats:FindFirstChild(player.Name)
		stats = stats and stats:FindFirstChild("T") and stats.T:FindFirstChild(player.Name)
		-- The game keeps your save one level deeper than the copy it sends you.
		local ok, free, why = pcall(check, player, { Data = { NewFormat = Data.PlayerDataReplicator.Data } }, stats)
		if not ok or free then return nil end
		return (tostring(why or "This water is locked"):gsub("<.->", ""))
	end

	function E.build()
		local seen, homes, slice = {}, {}, os.clock()
		local pearls = {} -- chances of everything that comes out of one kind of Clam
		local shut, lock = {}, {} -- waters the server keeps closed for you, and the fish in them
		local function rest()
			if os.clock() - slice > 0.004 then
				task.wait()
				slice = os.clock()
			end
		end
		for water, z in Pools do
			if type(z) == "table" and z.Pool then
				for _, name in z.Pool do
					homes[name] = homes[name] or {}
					table.insert(homes[name], water)
				end
			end
		end
		local caged = {}
		for _, z in CrabPools do
			if type(z) == "table" and z.Pool then
				for _, name in z.Pool do caged[name] = true end
			end
		end
		-- Water that opens at random shares no name with a place.
		local boxes = {}
		for _, z in workspace.zones.player:GetChildren() do boxes[z.Name] = true end
		local function chance(water, name)
			if seen[water] == nil then
				local ok, weight, rod = pcall(odds, water)
				seen[water] = ok and weight and { weight, rod } or false
				rest()
			end
			return seen[water] and seen[water][1][name] or 0
		end
		local list, fish = {}, {}
		local world = #Bestiary:GetCountedFishInBestiary("All")
		for area, info in Places do
			if type(info) ~= "table" or area == "All" or area == "None" or info.Limited or info.UseChildrenFish then continue end
			local set, left, all = A.missing(area)
			if left == 0 or all == 0 then continue end
			local waters, best, quick, minutes, slow = {}, {}, {}, 0, 0
			local function water_of(name)
				local from = A.comesFrom(name)
				local word = tostring(FishLib[name].From):match("%w+")
				-- Storm, serpent and open sea pools come and go, so they count only when a fish has no other water.
				local steady = false
				for _, water in homes[from or name] or {} do steady = steady or not passing(water) end
				for _, water in homes[from or name] or {} do
					if steady and passing(water) then continue end
					if shut[water] == nil then shut[water] = A.locked(water) or false end
					if shut[water] then
						lock[name] = true
						continue
					end
					local fixed = boxes[water] or word and water:find(word, 1, true) or water:find("Ocean", 1, true)
					if not Pools[water].IsHunt and fixed then
						local p = chance(water, from or name)
						if from then
							-- One pearl out of each Clam, split by their own chances. The ones you own count too.
							if not pearls[from] then
								pearls[from] = 0
								for other in FishLib do
									if A.comesFrom(other) == from then pearls[from] += tonumber(FishLib[other].Chance) or 0 end
								end
							end
							p *= (tonumber(FishLib[name].Chance) or 0) / math.max(pearls[from], 1)
						end
						if p > 0 then
							waters[water] = waters[water] or {}
							waters[water][name] = p
							best[name] = math.max(best[name] or 0, p)
						end
					end
				end
			end
			for name in set do
				water_of(name)
				rest()
				local p = best[name]
				if p then
					fish[name] = { time = CAST / p }
				elseif lock[name] then
					fish[name] = { why = "Locked water" }
				elseif caged[name] or A.cageOnly(name) then
					fish[name] = { why = "Crab cage" }
				elseif homes[name] then
					fish[name] = { why = "Hunt or event" }
				else
					fish[name] = { why = "Other way" }
				end
				if p and CAST / p <= QUICK then quick[name] = true else slow += 1 end
			end
			-- One water at a time, the one that gives you the most first.
			local cages = 0
			for name in set do if fish[name].why == "Crab cage" then cages += 1 end end
			local count, todo, stops = 0, table.clone(quick), 0
			while next(todo) do
				local pick, most
				for water, has in waters do
					local n = 0
					for name in todo do
						if has[name] and has[name] >= best[name] / 2 then n += 1 + has[name] end
					end
					if n > 0 and (not most or n > most) then pick, most = water, n end
				end
				if not pick then break end
				local chances = {}
				for name in todo do
					local p = waters[pick][name]
					if p and p >= best[name] / 2 then
						table.insert(chances, p)
						fish[name].water = pick
						todo[name] = nil
						count += 1
					end
				end
				stops += 1
				minutes += until_all(chances) / 60
				rest()
			end
			local go = way(area)
			local open = area == "Ocean" or go ~= nil or been(area)
			minutes += stops + (go and 0 or 8) -- a minute per water, more when you travel there yourself
			table.insert(list, { name = area, set = set, left = left, all = all, quick = count, slow = slow, cages = cages, minutes = minutes, go = go, open = open,
				gain = count / world * 100, rate = count / math.max(minutes, 1), hint = info.Hint })
		end
		E.list, E.fish, E.ready = list, fish, true
		E.world = world
	end

	-- Areas you have been to come first.
	function E.sorted(by)
		local out = table.clone(E.list)
		table.sort(out, function(a, b)
			if a.open ~= b.open then return a.open end
			if (a.quick > 0) ~= (b.quick > 0) then return a.quick > 0 end
			if by == "Closest" and a.left ~= b.left then return a.left < b.left end
			if a.rate ~= b.rate then return a.rate > b.rate end
			return a.name < b.name
		end)
		return out
	end
end
A.buildEase()

-- Goes from area to area and catches every quick fish you miss. Only areas you have been to and that have a teleport.
function A.buildTour()
	local Bestiary = require(RS.shared.modules.Bestiary)
	local Pools = require(RS.shared.modules.library.fish.zones)
	local FLAT = Vector3.new(1, 0, 1)
	-- Studs a cast flies when you stand this much above the water. A bobber leaves at 34 studs a second forward and 45 up.
	local function throw(high) return 2.5 + 34.4 * (45 + math.sqrt(2025 + 392 * math.max(high + 5, 0))) / 196 end
	A.throw = throw

	local function quietParams()
		local rp = RaycastParams.new()
		rp.FilterDescendantsInstances = { player.Character, workspace.zones, workspace.active, workspace:FindFirstChild("Pets") }
		rp.RespectCanCollide = true
		return rp
	end
	local function within(z, p, pad)
		local l, half = z.CFrame:PointToObjectSpace(p), z.Size / 2
		return math.abs(l.X) < half.X - pad and math.abs(l.Z) < half.Z - pad and l.Y < half.Y + 12 and l.Y > -half.Y - 6
	end
	-- Where a bobber comes down at this point, when that is water.
	local function surface(z, p, rp)
		local top = z.Position.Y + z.Size.Y / 2
		for _, up in { 20, 6 } do
			local hit = workspace:Raycast(Vector3.new(p.X, top + up, p.Z), Vector3.new(0, -up - z.Size.Y - 4, 0), rp)
			if hit and (hit.Material == Enum.Material.Water or hit.Instance.Name:lower():find("water") or hit.Instance.Name:lower():find("lava")) and within(z, hit.Position, 0) then return hit.Position end
		end
		return nil
	end
	local function firm(from, depth, rp)
		local hit = workspace:Raycast(from, Vector3.new(0, -depth, 0), rp)
		if not hit or hit.Normal.Y < 0.85 or hit.Material == Enum.Material.Water then return nil end
		if hit.Instance ~= workspace.Terrain and not hit.Instance.Anchored then return nil end
		local p = hit.Position + Vector3.new(0, 3.4, 0)
		if workspace:Raycast(p, Vector3.new(0, 5, 0), rp) then return nil end
		for _, o in SIDES do
			local side = workspace:Raycast(p + o, Vector3.new(0, -5.5, 0), rp)
			if not side or side.Material == Enum.Material.Water then return nil end
		end
		if guarded(p) or A.deadly(p) then return nil end
		return p
	end
	-- The bobber flies in a flat arc from about head height.
	local function open(from, to, rp)
		local dry = RaycastParams.new()
		dry.FilterDescendantsInstances = rp.FilterDescendantsInstances
		dry.RespectCanCollide, dry.IgnoreWater = true, true
		local a, b = from + Vector3.new(0, 2, 0), to + Vector3.new(0, 1.5, 0)
		local mid = a:Lerp(b, 0.45) + Vector3.new(0, 6, 0)
		return not workspace:Spherecast(a, 0.8, mid - a, dry) and not workspace:Spherecast(mid, 0.8, b - mid, dry)
	end

	-- Places to stand for a water, best first: { spot, look }.
	local function stands(water)
		local rp, root = quietParams(), player.Character.PrimaryPart
		local parts, found, slice = {}, {}, os.clock()
		for _, z in workspace.zones.fishing:GetChildren() do
			if z:IsA("BasePart") and z.Name == water then table.insert(parts, z) end
		end
		table.sort(parts, function(a, b) return (a.Position - root.Position).Magnitude < (b.Position - root.Position).Magnitude end)
		for n = 1, math.min(#parts, 6) do
			local z = parts[n]
			local half = z.Size / 2
			-- Big water is searched around you, small water as a whole.
			local me = z.CFrame:PointToObjectSpace(root.Position)
			local rx, rz = math.min(half.X, 140), math.min(half.Z, 140)
			local cx = math.clamp(me.X, -half.X + rx, half.X - rx)
			local cz = math.clamp(me.Z, -half.Z + rz, half.Z - rz)
			for i = -3, 3 do
				for j = -3, 3 do
					local land = surface(z, z.CFrame * Vector3.new(cx + rx * i / 3.6, 0, cz + rz * j / 3.6), rp)
					if land then
						for k = 0, 11 do
							local a = k * math.pi / 6
							local dir = Vector3.new(math.cos(a), 0, math.sin(a))
							local at = land + dir * throw(4)
							for _, up in { 30, 9 } do
								local p = firm(Vector3.new(at.X, land.Y + up, at.Z), up + 3, rp)
								if p then
									-- Higher ground throws farther, so the landing point is worked out again from there.
									local hit = p - dir * throw(p.Y - land.Y)
									hit = surface(z, Vector3.new(hit.X, land.Y, hit.Z), rp)
									if hit and open(p, hit, rp) then
										-- The water has to go on around the spot, since no throw is exact.
										local room = 0
										for _, d in { -7, -4, 4, 7 } do
											if within(z, hit + dir * d, 0) then room += 1 end
											if within(z, hit + dir:Cross(Vector3.yAxis) * d, 0) then room += 1 end
										end
										table.insert(found, { spot = p, look = hit, cost = (p.Y - land.Y) * 0.6 - room * 6 + (p - root.Position).Magnitude * 0.03 + n * 2 })
										break
									end
								end
							end
						end
					end
					if os.clock() - slice > 0.006 then
						task.wait()
						slice = os.clock()
					end
				end
			end
		end
		table.sort(found, function(a, b) return a.cost < b.cost end)
		local out = {}
		for _, f in found do
			local new = #out < 8
			for _, o in out do new = new and (o.spot - f.spot).Magnitude > 9 end
			if new then table.insert(out, f) end
		end
		return out, #parts
	end
	A.stands = stands

	-- Waits until no line is out. The fish on it is still caught.
	local function lineIn()
		A.forceCast = false
		local t0 = os.clock()
		while A.alive and os.clock() - t0 < 60 do
			local tool, state = heldRod()
			if not A.charging and not A.reel and (not state or state.Value <= READY) then return true end
			-- A bobber without a bite is pulled back.
			if state and state.Value == SEARCHING and os.clock() - t0 > 6 and findCast(tool) then
				click()
				task.wait(1.5)
			end
			task.wait(0.2)
		end
		return false
	end

	local function left(set)
		local n, some = 0, nil
		for name in set do
			if not Bestiary:IsFishDiscovered(player, name) then n, some = n + 1, name else set[name] = nil end
		end
		return n, some
	end

	-- Fishes one water until its quick fish are done or the time is up.
	local function fishWater(T, area, water, set, seconds)
		local root = player.Character.PrimaryPart
		local spots, parts = stands(water)
		if #spots == 0 then
			-- The water loads only around you, so it goes closer first.
			local _, some = left(set)
			if some then
				T.note = "Going to " .. water
				A.goFish(some)
				task.wait(1.5)
				if T.stop or T.hurt or not player.Character or not player.Character.PrimaryPart then return "stop" end
				root = player.Character.PrimaryPart
				spots, parts = stands(water)
			end
		end
		log("auto complete", area, water, "spots", #spots, "waters", parts)
		if #spots == 0 then return "no spot" end
		local t0, refused = os.clock(), 0
		for _, s in spots do
			-- Two places with nothing but empty casts, so the server does not want you in this water.
			if refused >= 2 then
				lineIn()
				return "refused"
			end
			if T.stop or T.hurt or left(set) == 0 or os.clock() - t0 > seconds then break end
			if not lineIn() then return "line stuck" end
			local char, hum = player.Character, player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			root = char and char.PrimaryPart
			if not root or not hum or hum.Health <= 0 then return "stop" end
			T.note = "Moving to " .. water
			root.AssemblyLinearVelocity = Vector3.zero
			char:PivotTo(CFrame.lookAt(s.spot, Vector3.new(s.look.X, s.spot.Y, s.look.Z)))
			task.wait(1.2)
			if (root.Position - s.spot).Magnitude > 12 then
				log("auto complete, did not stay at", tostring(s.spot), "now", tostring(root.Position))
				continue
			end
			A.useBestRod(set)
			local name, rod = A.rodName(), nil
			for _ = 1, 30 do
				rod = name and (char:FindFirstChild(name) or player.Backpack:FindFirstChild(name))
				if rod then break end
				task.wait(0.1)
			end
			if not rod then
				T.stop = "Auto complete stopped, your rod is not in your bag"
				return "no rod"
			end
			if rod.Parent ~= char then
				hum:UnequipTools()
				hum:EquipTool(rod)
				task.wait(0.6)
			end
			root.CFrame = CFrame.lookAt(root.Position, Vector3.new(s.look.X, root.Position.Y, s.look.Z))
			A.forceCast = true
			local good, misses, checked, quietSince, was = 0, 0, false, os.clock(), 0
			local casts, reels = A.casts, #A.history
			while A.alive and not T.stop and not T.hurt and os.clock() - t0 < seconds do
				task.wait(0.2)
				local n = left(set)
				if n == 0 then break end
				T.note = string.format("%s, %d left here", area, n)
				local tool, state = heldRod()
				if not tool then
					if os.clock() - quietSince > 15 then break end
					continue
				end
				if state.Value ~= was then was, quietSince = state.Value, os.clock() end
				-- Casts that end without a fish mean the server turns this spot down.
				if #A.history ~= reels then
					casts, reels = A.casts, #A.history
				elseif A.casts - casts >= 5 then
					local bobber = tool:FindFirstChild("bobber")
					log("auto complete, 5 casts without a fish from", tostring(root.Position), "bobber", bobber and tostring(bobber.Position) or "none")
					good = 0
					refused += 1
					break
				end
				if state.Value <= READY then
					checked = false
					-- Nothing goes out from here, so the next spot is tried.
					if os.clock() - quietSince > 20 then
						log("auto complete, no cast from here")
						break
					end
				elseif state.Value >= SEARCHING and not checked then
					local bobber = tool:FindFirstChild("bobber")
					if bobber and (state.Value > SEARCHING or bobber.AssemblyLinearVelocity.Magnitude < 8 and os.clock() - quietSince > 1) then
						-- A bite proves there is water, the box tells which one.
						local fits = false
						for _, z in workspace.zones.fishing:GetChildren() do
							fits = fits or z:IsA("BasePart") and z.Name == water and within(z, bobber.Position, -3)
						end
						if fits or state.Value > SEARCHING then
							checked = true
							if fits then good += 1 else misses += 1 end
							if good + misses <= 2 or not fits then
								log(string.format("auto complete, bobber %.0f studs away, wanted %.0f, %s", ((bobber.Position - root.Position) * FLAT).Magnitude, ((s.look - root.Position) * FLAT).Magnitude, fits and "right water" or "wrong water"))
							end
							if not fits and misses >= 2 and misses > good then break end
						end
					end
					if checked then
						-- nothing more to look at for this cast
					elseif state.Value == SEARCHING and os.clock() - quietSince > 8 then
						checked = true
						misses += 1
						log("auto complete, the bobber is not in water")
						if misses >= 2 and misses > good then break end
					end
				end
			end
			A.forceCast = false
			if good >= 3 and good > misses then break end -- a good spot that ended by itself
		end
		lineIn()
		if T.hurt or T.stop then return "stop" end
		return left(set) == 0 and "done" or "time"
	end

	-- Harpoon run. Swimming fish come from the same lists as biting fish, except the ones the game keeps from swimming.
	local swims
	local function swimsIn(name)
		if not swims then
			swims = {}
			for water, z in Pools do
				if type(z) == "table" and z.Pool and not A.ease.passing(water) then
					for _, list in { z.Pool, z.AdditionalPossibleRoamers or {} } do
						for _, fish in list do
							if FishLib[fish] and not FishLib[fish].BlockRoaming and not A.comesFrom(fish) then
								swims[fish] = swims[fish] or {}
								if not table.find(swims[fish], water) then table.insert(swims[fish], water) end
							end
						end
					end
				end
			end
		end
		return swims[name]
	end
	-- Rough chance to meet this fish during one stay, 0 when the gun or the game rules it out.
	local function meets(name, limit)
		local f, e, waters = FishLib[name], A.ease.fish[name], swimsIn(name)
		if not f or not e or not waters or not f.WeightPool or f.WeightPool[1] / 10 > limit then return 0 end
		local t = e.time or e.why == "Other way" and 300
		if not t then return 0 end
		return 1 - math.exp(-300 / (t * (tonumber(f.RoamerChanceDivisor) or 1)))
	end
	-- Areas with missing fish that swim, best first: { area, gain, n, groups }.
	local function spearPlan(T)
		local gun = HarpoonGuns[Data.PlayerDataReplicator:TryIndex({ "HarpoonGuns", "Equipped" })]
		local limit, shut, out = gun and gun.Strength or math.huge, {}, {}
		for _, a in A.ease.sorted("Easy") do
			if a.open and a.go and not T.skip[a.name] and os.time() - (tonumber(cfg.tourHurt[a.name]) or 0) > 86400 then
				local by, todo = {}, {}
				for name in a.set do
					local p = meets(name, limit)
					if p >= 0.03 then
						for _, water in swimsIn(name) do
							if shut[water] == nil then shut[water] = A.locked(water) or false end
							if not shut[water] then
								by[water] = by[water] or {}
								by[water][name] = p
								todo[name] = p
							end
						end
					end
				end
				local groups, gain, n = {}, 0, 0
				while next(todo) do
					local best, most
					for water, has in by do
						local sum = water == a.name and 0.01 or 0
						for name in todo do sum += has[name] or 0 end
						if not most or sum > most then best, most = water, sum end
					end
					local g = { water = best, set = {}, gain = 0 }
					for name in by[best] do
						if todo[name] then
							g.set[name] = true
							g.gain += todo[name]
							n += 1
							todo[name] = nil
						end
					end
					gain += g.gain
					table.insert(groups, g)
				end
				if gain >= 0.1 then table.insert(out, { area = a, gain = gain, n = n, groups = groups }) end
			end
		end
		table.sort(out, function(x, y) return x.gain / (#x.groups + 1) > y.gain / (#y.groups + 1) end)
		return out
	end
	A.spearPlan = spearPlan

	-- Harpoons around you until these fish are found, or no missing fish has come by for a while.
	local function spearHere(T, area, set, quiet)
		local want = {}
		for _, name in Bestiary:GetCountedFishInBestiary("All") do
			if not Bestiary:IsFishDiscovered(player, name) then want[name] = true end
		end
		T.where = string.format("%s, %d to harpoon", area, (left(set)))
		local h, block = A.spear(T, want)
		if not h then
			log("harpoon run waits:", block)
			T.note = block
			return task.wait(2)
		end
		local t0 = os.clock()
		while A.alive and A.hunting == h do
			task.wait(0.25)
			local now = os.clock()
			if A.pull and A.pull.active then h.seen = now end
			local n = left(set)
			local idle = now - h.seen
			if idle > 3 and next(set) then
				T.where = string.format("Waiting for %s%s, %d s", next(set), n > 1 and " and " .. n - 1 .. " more" or "", math.max(quiet - idle, 0))
			else
				T.where = string.format("%s, %d to harpoon", area, n)
			end
			left(want)
			if T.stop or T.hurt or now - h.seen > (n == 0 and 6 or quiet) or now - t0 > 600 then h.stop = h.stop or true end
		end
		if type(h.stop) == "string" and not T.stop then
			if h.hurt or h.stop == "You respawned" then
				T.hurt = true
			else
				T.fails += 1
				if h.stop == "You need a harpoon gun" or T.fails >= 3 then T.stop = h.stop end
			end
		end
	end

	local function spearArea(T, area, groups)
		for i, g in groups do
			if T.stop or T.hurt or not A.alive then return end
			local n, some = left(g.set)
			if n > 0 then
				local at, quiet = A.whereTo(some), 20 -- the fish around you change every 10 to 15 seconds
				if at and not at.here and at.trip and at.trip ~= "search" then
					T.note = "Going to " .. g.water
					A.goFish(some)
					task.wait(1.5)
					at = A.whereTo(some)
				end
				if not (at and at.here) then quiet = i == 1 and 15 or 0 end
				local before = T.new()
				if quiet > 0 and not T.stop and not T.hurt then spearHere(T, area, g.set, quiet) end
				log("harpoon run,", area, g.water, quiet > 0 and "new here" or "no way there", T.new() - before, "left", (left(g.set)))
			end
		end
	end

	local function run(T)
		local E = A.ease
		while A.alive and not T.stop do
			-- Getting hurt or dying ends the area, not the run. The third time ends the run.
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if T.hurt or not hum or hum.Health <= 0 then
				A.forceCast = false
				T.hurts += 1
				if T.area then
					T.skip[T.area] = true
					cfg.tourHurt[T.area] = os.time()
					save()
				end
				log("auto complete, hurt in", T.area or "?", "times", T.hurts)
				if T.hurts >= 3 then
					T.stop = T.title .. " stopped, you got hurt 3 times"
				end
				T.note = "Getting you to safety"
				if hum and hum.Health > 0 then
					lineIn()
					for _, r in A.regions do
						if r.name == "Moosewood" then A.travel(r) end
					end
				end
				local t0 = os.clock()
				repeat
					task.wait(1)
					hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				until T.stop or hum and hum.Health >= hum.MaxHealth * 0.9 or os.clock() - t0 > 60
				T.hp, T.hurt = nil, false
				if T.stop then break end
			end
			T.note = "Picking the next area"
			E.build()
			local pick, groups
			if T.spear then
				local best = spearPlan(T)[1]
				if best then
					pick, groups = best.area, best.groups
					T.stops += 1
				elseif T.stops > 0 and (T.new() > T.had or T.dry < 2) then
					-- Fish come at random, so it goes around until three rounds in a row give nothing new.
					T.dry = T.new() > T.had and 0 or T.dry + 1
					T.had, T.stops = T.new(), 0
					table.clear(T.skip)
					log("harpoon run, next round, new so far", T.had)
					task.wait(1)
					continue
				end
			end
			for _, a in T.spear and {} or E.sorted("Easy") do
				if a.open and a.go and a.quick > 0 and not T.skip[a.name] and os.time() - (tonumber(cfg.tourHurt[a.name]) or 0) > 86400 then
					local by, any = {}, false
					for name in a.set do
						local water = E.fish[name] and E.fish[name].water
						if water and not T.slow[name] then
							by[water] = by[water] or { water = water, set = {}, n = 0, time = 0 }
							by[water].set[name] = true
							by[water].n += 1
							by[water].time = math.max(by[water].time, E.fish[name].time)
							any = true
						end
					end
					if any then pick, groups = a, by break end
					T.skip[a.name] = true
				end
			end
			if not pick then
				T.stop = string.format("%s is done, %d new fish", T.title, T.new())
				break
			end
			T.area = pick.name
			log("auto complete, next area", pick.name, "quick", pick.quick, "about", math.ceil(pick.minutes), "min")
			lineIn()
			if A.areaHere() ~= pick.name then
				T.note = "Going to " .. pick.name
				pick.go()
				task.wait(2)
			end
			local order = {}
			if T.spear then spearArea(T, pick.name, groups) end
			for _, g in T.spear and {} or groups do table.insert(order, g) end
			table.sort(order, function(a, b) return a.n > b.n end)
			for _, g in order do
				if T.stop or T.hurt or not A.alive then break end
				-- Long enough to get the rarest one nine times out of ten, 45 minutes at most.
				local why = fishWater(T, pick.name, g.water, g.set, math.clamp(g.time * 2.3, 240, 2700))
				log("auto complete,", pick.name, g.water, why, "new so far", T.new())
				if why ~= "stop" then
					for name in g.set do T.slow[name] = true end
				end
			end
			if not T.stop and not T.hurt then T.skip[pick.name] = true end
			task.wait(1)
		end
		A.forceCast = false
		lineIn()
		A.tour = nil
		T.note = ""
		if A.alive then
			notify(type(T.stop) == "string" and T.stop or string.format("%s off, %d new fish", T.title, T.new()))
			log("auto complete ended", tostring(T.stop), "new", T.new())
			A.controls[T.key]:Set(false)
		end
	end

	-- spear = true harpoons only, without the rod.
	function A.runTour(on, spear)
		local now, key = A.tour, spear and "spearTour" or "tour"
		if not on then
			if now and now.key == key then
				now.stop = now.stop or true
				A.forceCast = false
			end
			return
		end
		if now and now.key == key then return end
		local block = now and (now.spear and "Turn off Harpoon all areas first" or "Turn off Auto complete all areas first") or A.hunting and "Turn off Auto harpoon or Complete this area first" or (A.travelling or A.selling or A.searching) and "Wait for the trip to end" or not spear and not (cfg.shake and cfg.reel) and "Turn on Auto shake and Auto reel first" or nil
		if block then
			notify(block)
			return task.defer(function() A.controls[key]:Set(false) end)
		end
		if cfg.cast then A.controls.cast:Set(false) end
		local before = Bestiary:GetDiscoveryCounts(player, "All")
		local T = { key = key, spear = spear, title = spear and "Harpoon run" or "Auto complete", stops = 0, had = 0, dry = 0, fails = 0, where = "", skip = {}, slow = {}, hurts = 0, note = "Starting", started = os.clock(), before = before }
		function T.new() return (Bestiary:GetDiscoveryCounts(player, "All")) - before end
		A.tour = T
		task.spawn(function()
			local ok, e = pcall(run, T)
			if ok then return end
			log("auto complete error", e)
			A.forceCast, A.tour = false, nil
			if A.alive then
				notify(T.title .. " failed, see the console")
				A.controls[key]:Set(false)
			end
		end)
	end

	table.insert(conns, RunService.Heartbeat:Connect(function()
		local T = A.tour
		if not T then return end
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		T.hp = math.max(T.hp or 0, hum.Health)
		if hum.Health < T.hp - 15 and not T.hurt then
			T.hurt = true
			A.forceCast = false
			log("auto complete, health", math.floor(hum.Health), "at", tostring(player.Character:GetPivot().Position))
		end
	end))
end
A.buildTour()

function A.buildBestiary()
	local tab = ui:Tab("Bestiary")
	local Bestiary = require(RS.shared.modules.Bestiary)
	A.bookSection = tab:Section("New Bestiary screen")
	local top = tab:Section("This area")
	A.controls.area = top:Toggle({ name = "Complete this area", desc = "Harpoons and fishes until nothing is missing. Face the water first", value = false, callback = function(v) A.hunt(v, true) end })
	local found = top:Info({ name = "Found", value = "" })
	local world = top:Info({ name = "All areas", value = "" })
	local pick, refresh, fresh
	local typed, hits = "", {}
	local browse, order = nil, "Easy" -- area picked in the list below
	local easy = tab:Section("Easiest areas for you, click one")
	local showAreas
	A.controls.tour = easy:Toggle({ name = "Auto complete all areas", desc = "Travels to each green area and catches its quick fish", value = false, callback = function(v) A.runTour(v) end })
	A.controls.spearTour = easy:Toggle({ name = "Harpoon all areas", desc = "Travels around and harpoons only fish you are missing", value = false, callback = function(v) A.runTour(v, true) end })
	A.controls.areaOrder = easy:Choice({ name = "Sort by", desc = "New fish per minute, or fewest left", options = { "Easy", "Closest" }, value = order, callback = function(v)
		order = v
		showAreas()
	end })
	function A.pickArea(name)
		browse = name ~= browse and name or nil
		showAreas()
		refresh()
	end
	local areas = easy:Picks({ max = 40, empty = "Working it out", callback = A.pickArea })
	A.controls.areas = areas
	local areaCard = easy:Card({ callback = function()
		browse = nil
		showAreas()
		refresh()
	end })
	local areaGo = easy:Action({ text = "Go there", callback = function()
		for _, a in A.ease.list do
			if a.name == browse and a.go then task.spawn(a.go) end
		end
	end })
	A.controls.areaCard, A.controls.areaGo = areaCard, areaGo
	function showAreas()
		local rows, picked = {}, nil
		for _, a in A.ease.sorted(order) do
			if a.name == browse then picked = a end
			local right = not a.open and "Not reached yet" or a.quick > 0 and string.format("+%d in ~%d min", a.quick, math.ceil(a.minutes)) or "No quick fish"
			table.insert(rows, { value = a.name, left = string.format("%s, %d of %d", a.name, a.all - a.left, a.all), right = right, on = a.name == browse,
				color = not a.open and Color3.fromRGB(110, 114, 124) or a.quick == 0 and Color3.fromRGB(214, 110, 96) or a.go and Color3.fromRGB(110, 214, 140) or Color3.fromRGB(240, 196, 92) })
		end
		areas:Set(rows)
		if not picked then
			browse = nil
			areaGo:Set(false)
			return areaCard:Set({ title = "Click an area", line1 = "Shows its missing fish below, easiest first", line2 = "Green = teleport, yellow = travel there yourself" })
		end
		local rest = {}
		if picked.cages > 0 then table.insert(rest, picked.cages .. " from crab cages") end
		if picked.slow > picked.cages then table.insert(rest, picked.slow - picked.cages .. " slow or special") end
		areaGo:Set(picked.go ~= nil)
		areaCard:Set({ title = picked.name, right = string.format("+%.1f%%", picked.gain),
			line1 = string.format("%d quick fish in about %d min", picked.quick, math.ceil(picked.minutes)) .. (#rest > 0 and ", " .. table.concat(rest, ", ") or ""),
			line2 = picked.open and (picked.go and "Teleport ready" or "Travel there yourself, no teleport") or tostring(picked.hint or "You have not been there yet") })
	end
	task.spawn(function()
		local last, at
		while A.alive do
			if ui.current == tab and ui.window.Visible then
				local all = Bestiary:GetCountedFishInBestiary("All")
				local got = Bestiary:GetDiscoveryCounts(player, "All")
				world:Set(string.format("%d of %d, %.1f%%", got, #all, got / math.max(#all, 1) * 100))
				-- New fish or five minutes make a new list.
				if got ~= last or os.clock() - at > 300 then
					last, at = got, os.clock()
					local ok, e = pcall(A.ease.build)
					if not ok then log("area list error", e) end
					wake()
					showAreas()
					refresh()
				end
			end
			task.wait(0.5)
		end
	end)
	local where = tab:Section("Where to fish it, click the card to clear")
	local showPick, box
	-- Typing shows the best match at once and lists the others below.
	box = where:Input({ placeholder = "Type any fish name", value = "", callback = function(text)
		typed, hits = text, matches(text, swimming())
		pick = hits[1]
		fresh = pick ~= nil and not A.caught(pick)
		showPick()
		refresh()
	end })
	A.controls.anyFish = box
	local card = where:Card({ callback = function() A.pickFish(nil) end })
	local go = where:Action({ text = "Go there", callback = function()
		local fish = pick
		if not fish then return end
		task.spawn(function()
			A.goFish(fish)
			local at = A.alive and A.whereTo(fish)
			if at and at.here and at.zone and not A.cageOnly(fish) then A.useBestRod({ [A.comesFrom(fish) or fish] = true }) end
		end)
	end })
	A.controls.go = go
	A.controls.bestRod = where:Toggle({ name = "Equip the best rod", desc = "Go there and Complete this area switch to your best rod for that water", value = cfg.bestRod, callback = bind("bestRod") })
	local listSection = tab:Section("Still missing, click one")
	local list = listSection:Picks({ max = 24, empty = "Nothing to show", callback = function(name)
		A.pickFish(name ~= pick and name or nil)
	end })
	A.controls.where = card
	function showPick()
		if pick and fresh and A.caught(pick) then
			notify("Caught " .. pick)
			pick, fresh, typed = nil, nil, ""
			box:Set("")
		end
		local f, at = FishLib[pick], pick and A.whereTo(pick)
		A.pointAt(at, pick)
		A.whereNow = at
		go:Set(at ~= nil and at.trip ~= nil and not at.here)
		if at and at.pos then A.controls.map:Mark(at.pos.X, at.pos.Z) elseif A.controls.map then A.controls.map:Mark() end
		if not at and plain(typed) ~= "" then return card:Set({ title = "No fish with that name", line1 = "Check the spelling" }) end
		if not at then return card:Set({ title = "Type or click a fish", line1 = "Shows where it bites, with an arrow", line2 = "and a pin on the Map tab" }) end
		local r, root = Rarities[f.Rarity], player.Character and player.Character.PrimaryPart
		card:Set({ image = f.Icon, title = pick, color = r and r.Color, line1 = at.text, line2 = at.best,
			right = at.here and "Here" or at.pos and root and commas(math.floor((at.pos - root.Position).Magnitude)) .. " studs" or "" })
	end
	function A.pickFish(name)
		pick, fresh, typed = name, name ~= nil and not A.caught(name), ""
		box:Set(name or "")
		showPick()
		refresh()
		local at = A.whereNow
		if name and at and at.here and at.zone and not A.cageOnly(name) then task.spawn(A.useBestRod, { [A.comesFrom(name) or name] = true }) end
	end
	A.controls.missing = list
	local nextLook = 0
	table.insert(conns, RunService.Heartbeat:Connect(function()
		wake()
		if os.clock() < nextLook then return end
		nextLook = os.clock() + 0.5
		if pick or ui.current == tab then showPick() end
		refresh()
	end))
	function refresh()
		if not ui.window.Visible or ui.current ~= tab then return end
		local matching = plain(typed) ~= ""
		local title = matching and "Matches, click one" or browse and "Missing in " .. browse .. ", easiest first" or "Still missing, click one"
		if listSection.head.Text ~= title then listSection.head.Text = title end
		if matching then
			local rows = {}
			for i = 1, math.min(#hits, 24) do
				local f = FishLib[hits[i]]
				local r = f and Rarities[f.Rarity]
				rows[i] = { value = hits[i], left = hits[i], right = A.caught(hits[i]) and "Caught" or f and f.Rarity or "", color = r and r.Color, on = hits[i] == pick }
			end
			list:Set(rows)
		end
		local area = A.hunting and A.hunting.area or A.areaHere()
		local set, left, all
		if area then set, left, all = A.missing(area) end
		found:Set(area and string.format("%s, %d of %d", area, all - left, all) or "No bestiary here")
		if matching then return end
		if browse then
			local rows = {}
			for name in (A.missing(browse)) do
				local f, info = FishLib[name], A.ease.fish[name] or {}
				local r = f and Rarities[f.Rarity]
				table.insert(rows, { value = name, left = name, right = info.time and (info.time < 60 and "Under 1 min" or info.time < 7200 and string.format("~%d min", math.round(info.time / 60)) or "Hours") or info.why or "",
					color = r and r.Color, on = name == pick, order = info.time or info.why == "Crab cage" and 1e8 or 1e9 })
			end
			table.sort(rows, function(a, b)
				if a.order ~= b.order then return a.order < b.order end
				return a.left < b.left
			end)
			return list:Set(rows)
		end
		if not area then return list:Set({}) end
		local by, rows, bites = swimming(), {}, A.bites(area)
		for name in set do
			local f, e = FishLib[name], by[name]
			local r = f and Rarities[f.Rarity]
			local why = A.whyNot(name, bites, by)
			table.insert(rows, { value = name, left = name, right = e and string.format("%d swimming", #e.list) or why or f and f.Rarity or "", color = r and r.Color, on = name == pick, order = (e and 0 or why and 200 or 100) + (r and r.Order or 0) })
		end
		table.sort(rows, function(a, b)
			if a.order ~= b.order then return a.order < b.order end
			return a.left < b.left
		end)
		list:Set(rows)
	end
end
A.buildBestiary()

local mapTab = ui:Tab("Map")
A.controls.map = mapTab:Section("First Sea"):Map({
	regions = regions, sheet = A.seaMap.sheets.World, sheets = A.seaMap.sheets,
	callback = function(r) task.spawn(A.travel, r) end,
	spot = function(r, x, z) if r then task.spawn(A.travel, r, x, z) end end,
	picture = function(name)
		local ok, id = pcall(A.mapPicture, name)
		if not ok then log("map picture", id) end
		return ok and id or nil
	end,
})
do
	local map = A.controls.map
	local SHOPS = { "Shipwright", "Merchant", "Shopkeeper", "Shop", "Apprais", "Trader", "Vendor", "Marc", "Smith" }
	local shops, folk, docks = {}, {}, {}
	for _, p in A.seaMap.people do
		local shop = false
		for _, word in SHOPS do shop = shop or p[1]:find(word) ~= nil end
		table.insert(shop and shops or folk, { label = p[1], x = p[2], z = p[3], from = shop and 0.22 or 0.45, named = shop and 0.6 or 1, go = function()
			local point, t0 = Vector3.new(p[2], p[4], p[3]), os.clock()
			if A.barred(point) then return notify("The game guards that area") end
			-- They stand where they stood when the map was made, or where the game shows them now.
			task.spawn(A.toPoint, point, p[1], function()
				local m = workspace.world.npcs:FindFirstChild(p[1])
				return m and m:GetPivot().Position or os.clock() - t0 > 2 and point or nil
			end)
		end })
	end
	for _, d in A.seaMap.docks do
		for _, r in regions do
			if r.name == d[1] then table.insert(docks, { label = "Dock", note = "the dock of " .. r.name, x = d[2], z = d[3], from = 0.22, named = 0.6, go = function() task.spawn(A.travel, r) end }) end
		end
	end
	map:Layer("fish", "fish", Color3.fromRGB(80, 214, 235), {})
	map:Layer("folk", "person-standing", Color3.fromRGB(196, 160, 255), folk)
	map:Layer("shops", "shopping-cart", Color3.fromRGB(255, 204, 92), shops)
	map:Layer("docks", "flag", Color3.fromRGB(246, 250, 255), docks)
	map:Layer("chests", "gift-box", Color3.fromRGB(255, 128, 98), {})
	map:Layer("players", "person-running", Color3.fromRGB(72, 220, 176), {})
	map:Chips({
		{ "players", "Players", cfg.mapPlayers, bind("mapPlayers") }, { "shops", "Shops", cfg.mapShops, bind("mapShops") }, { "folk", "Characters", cfg.mapFolk, bind("mapFolk") },
		{ "fish", "Fish", cfg.mapFish, bind("mapFish") }, { "docks", "Docks", cfg.mapDocks, bind("mapDocks") },
	})
	-- What moves or comes and goes. Runs while the page is open.
	local Pools = require(RS.shared.modules.library.fish.zones)
	function A.drawMapMarks()
		local list = {}
		for _, p in Players:GetPlayers() do
			local root = p ~= player and p.Character and p.Character.PrimaryPart
			if root then table.insert(list, { label = p.DisplayName, x = root.Position.X, z = root.Position.Z, named = 0, go = function() task.spawn(A.toPlayer, p) end }) end
		end
		map:Layer("players", "person-running", nil, list)
		local spots, seen = {}, {}
		for _, z in workspace.zones.fishing:GetChildren() do
			if z:IsA("BasePart") and Pools[z.Name] and Pools[z.Name].Pool and math.max(z.Size.X, z.Size.Z) < 900 then
				local near = false
				for _, q in seen[z.Name] or {} do near = near or (q - z.Position).Magnitude < 160 end
				if not near then
					seen[z.Name] = seen[z.Name] or {}
					table.insert(seen[z.Name], z.Position)
					table.insert(spots, { label = z.Name, note = #Pools[z.Name].Pool .. " kinds of fish", x = z.Position.X, z = z.Position.Z, from = 0.15, named = 0.6 })
				end
			end
		end
		map:Layer("fish", "fish", nil, spots)
	end
end
do
	local mapSection = mapTab:Section("Treasure maps, Jack Marrow repairs them")
	A.controls.chests = mapSection:Toggle({ name = "Open every chest", desc = "Flies to the chest of each repaired map, opens it and brings you back", value = false, callback = function(v)
		if v then
			task.spawn(function()
				A.openChests()
				if A.alive then A.controls.chests:Set(false) end
			end)
		elseif A.chestRun then
			A.chestRun.on = false
		end
	end })
	A.controls.chestInfo = mapSection:Info({ name = "Chests ready", value = "" })
	A.controls.maps = mapSection:Picks({ max = 8, empty = "None", callback = function(id) task.spawn(A.pickMap, id) end })
end
task.spawn(function()
	while A.alive do
		if ui.current == mapTab then
			local ok, maps = pcall(A.maps)
			local rows, chests = { { value = JACK, left = JACK, right = "Go there" } }, {}
			for i, m in ok and maps or {} do
				table.insert(rows, { value = m.id, left = "Map " .. i, right = m.repaired and "Open it" or "Needs repair" })
				if m.repaired then table.insert(chests, { label = "Chest, map " .. i, x = m.x, z = m.z, named = 0.3, go = function() task.spawn(A.pickMap, m.id) end }) end
			end
			local run = A.chestRun
			A.controls.chestInfo:Set(run and run.total > 0 and string.format("%d of %d opened", run.done, run.total) or tostring(#chests))
			A.controls.map:Layer("chests", "gift-box", nil, chests)
			local fine, why = pcall(A.drawMapMarks)
			if not fine then log("map marks", why) end
			A.controls.maps:Set(rows)
		end
		task.wait(1)
	end
end)
-- Draws the way through the Depths maze. It only looks at the walls, you do the swimming.
function A.buildMaze()
	local ZONE, GOAL, REACH = "The Depths - Maze", Vector3.new(1683.6, -896.8, 1440.5), 6
	local LO, HI = Vector3.new(1080, -1250, 670), Vector3.new(1830, -825, 1660)
	local STEPS = { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }
	local M = { path = nil, lines = {} }
	A.maze = M

	local function walls()
		local map = workspace.world.map:FindFirstChild("The Depths")
		local maze = map and map:FindFirstChild("Maze")
		return maze and maze:FindFirstChild("VerticalMovingWalls")
	end

	local function eyes(skipWalls)
		local skip = { workspace:FindFirstChild("Pets") }
		for _, p in Players:GetPlayers() do table.insert(skip, p.Character) end
		if skipWalls then table.insert(skip, walls()) end
		local rp = RaycastParams.new()
		rp.FilterDescendantsInstances = skip
		rp.RespectCanCollide, rp.IgnoreWater = true, true
		return rp
	end

	-- A* over a grid that starts at you. wide = how much room the way needs on each side.
	function M.solve(start, wide, skipWalls)
		local rp = eyes(skipWalls)
		local cost, from, done, heap = { [Vector3.zero] = 0 }, {}, {}, { { 0, Vector3.zero } }
		local function push(f, k)
			local i = #heap + 1
			heap[i] = { f, k }
			while i > 1 and heap[i // 2][1] > heap[i][1] do
				heap[i // 2], heap[i] = heap[i], heap[i // 2]
				i //= 2
			end
		end
		local function pop()
			local top, n = heap[1], #heap
			heap[1], heap[n] = heap[n], nil
			n -= 1
			local i = 1
			while true do
				local a, m = i * 2, i
				if a <= n and heap[a][1] < heap[m][1] then m = a end
				if a < n and heap[a + 1][1] < heap[m][1] then m = a + 1 end
				if m == i then return top[2] end
				heap[m], heap[i] = heap[i], heap[m]
				i = m
			end
		end
		local slice, last = os.clock(), nil
		while #heap > 0 and A.alive do
			local k = pop()
			if done[k] then continue end
			done[k] = true
			if (start + k * REACH - GOAL).Magnitude < REACH * 1.2 then last = k break end
			for _, v in STEPS do
				local q = k + v
				local at, c = start + q * REACH, cost[k] + 1
				if done[q] or at:Max(LO) ~= at or at:Min(HI) ~= at or cost[q] and cost[q] <= c then continue end
				if workspace:Spherecast(at - v * REACH, wide, v * REACH, rp) then continue end
				cost[q], from[q] = c, k
				push(c + (at - GOAL).Magnitude / REACH, q)
			end
			if os.clock() - slice > 0.004 then
				task.wait()
				slice = os.clock()
			end
		end
		if not last then return nil end
		local cells = {}
		while last do
			table.insert(cells, 1, start + last * REACH)
			last = from[last]
		end
		local path, i = { cells[1] }, 1
		while i < #cells do
			local j = math.min(#cells, i + 40)
			while j > i + 1 and workspace:Spherecast(cells[i], wide, cells[j] - cells[i], rp) do j -= 1 end
			table.insert(path, cells[j])
			i = j
		end
		return path
	end

	-- Closed walls count first. With no way left it waits at a wall that opens again.
	function M.find(start)
		for _, skip in { false, true } do
			for _, wide in { 2.4, 1.6 } do
				local p = M.solve(start, wide, skip)
				if p then return p, skip end
			end
		end
		return nil
	end

	local function clear()
		for _, l in M.lines do l:Destroy() end
		table.clear(M.lines)
	end

	local function draw(points)
		wake()
		if not M.host then
			M.host = Instance.new("Folder")
			M.host.Name = "FischMaze"
			M.host.Parent = gethui()
		end
		for i = #points, #M.lines + 1 do
			if M.lines[i] then
				M.lines[i]:Destroy()
				M.lines[i] = nil
			end
		end
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local l = M.lines[i]
			if not l then
				l = Instance.new("CylinderHandleAdornment")
				l.Adornee, l.AlwaysOnTop, l.ZIndex = workspace.Terrain, true, 1
				l.Parent = M.host
				M.lines[i] = l
			end
			local len = (b - a).Magnitude
			l.Height, l.Radius = len, i == 1 and 0.45 or 0.35
			if len > 0.1 then l.CFrame = CFrame.lookAt((a + b) / 2, b) end
			l.Color3 = i == 1 and Color3.fromRGB(255, 214, 90) or Color3.fromRGB(90, 220, 200)
			l.Transparency = i == 1 and 0 or i < 4 and 0.25 or 0.7
		end
	end

	-- Closest spot on the path, so passed turns drop off.
	local function onPath(p)
		local best, leg, spot = math.huge, 1, nil
		for i = 1, #M.path - 1 do
			local a, d = M.path[i], M.path[i + 1] - M.path[i]
			local at = a + d * math.clamp((p - a):Dot(d) / math.max(d:Dot(d), 1e-3), 0, 1)
			if (at - p).Magnitude < best then best, leg, spot = (at - p).Magnitude, i, at end
		end
		return best, leg, spot
	end

	local function sight()
		local s = ""
		local w = walls()
		for _, d in w and w:GetChildren() or {} do
			s ..= string.format("%d,%d,%d;", d.Position.X, (d.Position.Y + 965) // 1 > 0 and 1 or 0, d.Position.Z)
		end
		return s
	end

	task.spawn(function()
		local seen, solvedAt = nil, 0
		while A.alive do
			local ok, e = pcall(function()
				local char = player.Character
				local root, zone = char and char.PrimaryPart, char and char:FindFirstChild("zone")
				local inside = root and zone and zone.Value and zone.Value.Name == ZONE
				if not cfg.maze or not inside or (root.Position - GOAL).Magnitude < 25 then
					M.path, seen = nil, nil
					if #M.lines > 0 then clear() end
					return
				end
				local now, off = sight(), M.path and onPath(root.Position) or math.huge
				if os.clock() - solvedAt > (M.path and 1.5 or 4) and (not M.path or now ~= seen or off > 20) then
					M.path, M.waits = M.find(root.Position)
					seen, solvedAt = now, os.clock()
					if not M.path then clear() end
				end
				if not M.path then return end
				local _, leg, spot = onPath(root.Position)
				local points = { root.Position }
				if (spot - root.Position).Magnitude > 6 then table.insert(points, spot) end
				for i = leg + 1, #M.path do table.insert(points, M.path[i]) end
				draw(points)
			end)
			if not ok and M.err ~= tostring(e) then
				M.err = tostring(e)
				log("maze error", e)
			end
			task.wait(cfg.maze and M.path and 0.05 or 0.5)
		end
		clear()
		if M.host then M.host:Destroy() end
	end)

	A.controls.maze = mapTab:Section("Depths maze"):Toggle({
		name = "Show the way", desc = "Draws a line to the Rod Of The Depths while you are in the maze", value = cfg.maze, callback = bind("maze"),
	})
end
A.buildMaze()

A.controls.caves = mapTab:Section("Hidden places, click one to go there"):Picks({ max = #CAVES + #A.spots, empty = "None", callback = function(name)
	for _, s in A.spots do
		if s[1] == name then return task.spawn(A.toPoint, s[3], name) end
	end
	task.spawn(A.cave, name)
end })
do
	local rows = {}
	for i, c in CAVES do rows[i] = { value = c[1], left = c[1], right = c[2] } end
	for _, s in A.spots do table.insert(rows, { value = s[1], left = s[1], right = s[2] }) end
	A.controls.caves:Set(rows)
end

do
	local tab = ui:Tab("Player")
	local move = tab:Section("Movement")
	A.controls.jump = move:Toggle({ name = "Infinite jump", desc = "Press Space in the air to jump again", value = cfg.jump, callback = bind("jump") })
	A.controls.clickTp = move:Toggle({ name = "Click teleport", desc = "Hold Ctrl and click a spot to go there", value = cfg.clickTp, callback = bind("clickTp") })
	ui.onWorld = clickTo
	A.controls.boat = tab:Section("Boat"):Button({ name = "Boat here", desc = "Brings your boat to you and puts you in its seat", text = "Spawn", callback = function() task.spawn(A.boatHere) end })
	A.controls.players = tab:Section("Players here, click one to go there"):Picks({ max = 24, empty = "Nobody else is here", callback = function(id)
		local p = Players:GetPlayerByUserId(id)
		if p then task.spawn(A.toPlayer, p) end
	end })
	task.spawn(function()
		while A.alive do
			if ui.current == tab then
				local mine, rows = rootOf(player), {}
				for _, p in Players:GetPlayers() do
					if p ~= player then
						local r = rootOf(p)
						local gap = r and mine and (r.Position - mine.Position).Magnitude
						table.insert(rows, { value = p.UserId, left = p.DisplayName, right = gap and commas(gap) .. " studs" or "Far away", gap = gap or math.huge })
					end
				end
				table.sort(rows, function(a, b) return a.gap < b.gap end)
				A.controls.players:Set(rows)
			end
			task.wait(1)
		end
	end)
	-- The game's own limit comes back when this is off or the script unloads.
	if getgenv().ZoomLock then pcall(getgenv().ZoomLock) end
	local normal = player.CameraMaxZoomDistance
	local function zoom()
		local far = cfg.zoom and A.alive and 5000 or normal
		if player.CameraMaxZoomDistance ~= far then player.CameraMaxZoomDistance = far end
	end
	A.controls.zoom = tab:Section("Camera"):Toggle({ name = "No zoom limit", desc = "Scroll out as far as you want", value = cfg.zoom, callback = bind("zoom", zoom) })
	zoom()
	table.insert(conns, player:GetPropertyChangedSignal("CameraMaxZoomDistance"):Connect(function()
		if cfg.zoom then zoom() end
	end))
	function A.stopZoom() player.CameraMaxZoomDistance = normal end
	local glide = tab:Section("Gliding")
	A.controls.glide = glide:Toggle({ name = "Fast glide", desc = "Speeds up any glider you hold in the air", value = cfg.glide, callback = bind("glide") })
	A.controls.glideSpeed = glide:Slider({
		name = "Glide speed", desc = "Times your glider's normal speed", min = 1.5, max = 5, step = 0.5, value = cfg.glideSpeed,
		format = function(v) return string.format("%gx", v) end,
		callback = bind("glideSpeed"),
	})
	local swim = tab:Section("Swimming")
	A.controls.swim = swim:Toggle({ name = "Fast swim", desc = "Speeds you up in water only", value = cfg.swim, callback = bind("swim") })
	A.controls.swimSpeed = swim:Slider({
		name = "Swim speed", desc = "Times your normal swim speed", min = 1.5, max = 5, step = 0.5, value = cfg.swimSpeed,
		format = function(v) return string.format("%gx", v) end,
		callback = bind("swimSpeed"),
	})
	A.controls.air = swim:Toggle({ name = "Endless air", desc = "Refills your air underwater before it runs out", value = cfg.air, callback = bind("air") })
	A.controls.noFreeze = swim:Toggle({ name = "No freezing water", desc = "Icy water at the North Pole does not hurt you", value = cfg.noFreeze, callback = bind("noFreeze", A.thaw) })
	A.controls.poison = swim:Toggle({ name = "Poison guard", desc = "Walk on toxic water, warns and pulls you out of gas", value = cfg.poison, callback = bind("poison") })
end

---------------------------------------------------------------- poison

-- The server fills a poison meter while you stand in gas or toxic water. When it is full you die in about a second.
-- The meter itself cannot be stopped from here, so this keeps you out of what fills it.
function A.buildPoison()
	local Meters = require(RS.client.legacyControllers.EnvironmentResourceController).ResourceData
	local P = { rescues = 0, warned = 0 }
	A.poison = P
	local floor -- invisible, solid for you only, never in the way of a cast or a raycast
	local clean = {} -- your last spots without poison, oldest first
	local nextSpot, nextWarn, nextMask, nextRescue = 0, 0, 0, 0

	-- Poison in percent and how much the server adds per second.
	function P.level()
		local m = Meters.ToxicFumes
		if not m or not m.Enabled or not m.LastUpdate then return 0, 0 end
		local passed = math.max(workspace:GetServerTimeNow() - m.LastUpdate, 0)
		return math.clamp((m.ServerValue + passed * m.DrainRate) / m.Max * 100, 0, 100), m.DrainRate / m.Max * 100
	end

	local function over(z, p, pad)
		local l, half = z.CFrame:PointToObjectSpace(p), z.Size / 2
		return math.abs(l.X) < half.X + pad and math.abs(l.Z) < half.Z + pad, l.Y, half.Y
	end
	-- Height of the toxic water below or around this point.
	local function toxicTop(p)
		local top
		for _, z in CollectionService:GetTagged("ToxicWater") do
			if z:IsA("BasePart") then
				local on, y, half = over(z, p, 3)
				if on and y > -half - 2 and y < half + 80 then top = math.max(top or -math.huge, z.Position.Y + half) end
			end
		end
		return top
	end
	local function inGas(p, pad)
		for _, z in CollectionService:GetTagged("ToxicFumes") do
			if z:IsA("BasePart") then
				local on, y, half = over(z, p, pad)
				if on and math.abs(y) < half + pad then return true end
			end
		end
		return false
	end
	P.toxicTop, P.inGas = toxicTop, inGas

	local function drop()
		if floor then floor:Destroy() end
		floor = nil
	end
	P.stop = drop

	local function alert(text)
		P.warned += 1
		log("poison:", text)
		task.spawn(function()
			wake()
			notify(text)
			if A.rush and A.rush.soft then A.rush.soft() end
		end)
	end

	table.insert(conns, RunService.Heartbeat:Connect(function()
		local char = player.Character
		local root, hum = char and char.PrimaryPart, char and char:FindFirstChildOfClass("Humanoid")
		if not cfg.poison or not root or not hum or hum.Health <= 0 or A.hunting then return drop() end
		local pos, now = root.Position, os.clock()

		-- The floor on top of the water.
		local top = toxicTop(pos)
		if top and not root.Anchored then
			if not floor then
				floor = Instance.new("Part")
				floor.Name, floor.Anchored, floor.CanQuery, floor.CanTouch, floor.Transparency, floor.Size = "FischFloor", true, false, false, 1, Vector3.new(10, 4, 10)
				floor.Parent = workspace
			end
			floor.CFrame = CFrame.new(pos.X, top - 1, pos.Z) -- its upper side is 1 stud above the water box
			if pos.Y < top + 1.5 then
				root.AssemblyLinearVelocity = Vector3.zero
				local _, yaw = root.CFrame:ToOrientation()
				char:PivotTo(CFrame.new(pos.X, top + 4.6, pos.Z) * CFrame.Angles(0, yaw, 0))
				P.lifts = (P.lifts or 0) + 1
			end
		elseif floor then
			drop()
		end

		local level, rate = P.level()
		if level < 1 and rate <= 0 and now > nextSpot and hum.FloorMaterial ~= Enum.Material.Air and hum.FloorMaterial ~= Enum.Material.Water and not root.Anchored and (char:GetAttribute("GasMaskEquipped") or not inGas(pos, 6)) then
			nextSpot = now + 0.4
			if #clean == 0 or (clean[#clean].Position - pos).Magnitude > 4 then
				table.insert(clean, root.CFrame)
				if #clean > 12 then table.remove(clean, 1) end
			end
		end

		if rate > 0 and level > 3 then
			local seconds = (100 - level) / rate
			if now > nextWarn then
				nextWarn = now + 6
				alert(string.format("Poison is at %d%%, get out", level))
			end
			-- Moving you takes the server a moment to see, so this does not wait for the last second.
			local back = clean[#clean]
			if seconds < 1.1 and now > nextRescue and back and (back.Position - pos).Magnitude < 400 and not root.Anchored and not A.travelling and not A.barred(back.Position, pos) then
				nextRescue = now + 1.5
				table.remove(clean)
				P.rescues += 1
				root.AssemblyLinearVelocity = Vector3.zero
				char:PivotTo(back + Vector3.new(0, 0.5, 0))
				alert(string.format("Pulled you out of the poison at %d%%", level))
			end
		elseif not char:GetAttribute("GasMaskEquipped") and now > nextMask then
			nextMask = now + 0.5
			if inGas(pos, 30) then
				nextMask = now + 25
				alert("Poison gas ahead, put your Gas Mask on")
			end
		end
	end))
	table.insert(conns, player.CharacterAdded:Connect(function() table.clear(clean) end))
end
A.buildPoison()

---------------------------------------------------------------- rod looks

-- Only this screen changes. The server keeps your real rod, its model and its stats.
-- A function, because the main script is near Lua's limit of 200 locals.
function A.buildLooks()
	local Assets = require(RS.shared.utils.assets)
	local Skins = require(RS.shared.modules.RodSkins).Skins
	local RodLib = require(RS.shared.modules.library.rods)
	local reels = RS.resources.replicated.fishing.customreels
	local worn, seen, loaded = {}, {}, {}

	-- Extra pieces a look hangs on your body, like the Tiger's Maw sword and tiger.
	local function piecesOf(e)
		local p = type(e) == "table" and (type(e.RodPatches) == "table" and e.RodPatches.FishingPassives or e.FishingPassives)
		local w = type(p) == "table" and p.Generic_WeldAccessory
		return type(w) == "table" and type(w.Models) == "table" and w.Models or nil
	end

	local all = {}
	local function info(key)
		local kind, name = key:match("^(%a+)/(.+)$")
		local e = kind == "skin" and Skins[name] or kind == "rod" and RodLib[name]
		if type(e) ~= "table" then return nil end
		local r = Rarities[e.Rarity]
		local base = kind == "skin" and RodLib[e.TargetRod]
		return {
			kind = kind, name = name, title = e.DisplayText or name, icon = type(e.Icon) == "string" and e.Icon or "",
			color = r and r.Color or typeof(e.Color) == "Color3" and e.Color or nil,
			about = kind == "skin" and "Skin for " .. tostring(e.TargetRod) or "Rod", rarity = kind == "skin" and tostring(e.Rarity or "Skin") or "Rod",
			reel = type(e.RodPatches) == "table" and e.RodPatches.ReelGuiName or e.ReelGuiName or type(base) == "table" and base.ReelGuiName or nil,
			pieces = piecesOf(e) or piecesOf(base),
		}
	end
	A.lookInfo = info
	for prefix, lib in { ["skin/"] = Skins, ["rod/"] = RodLib } do
		for name in lib do
			local d = type(name) == "string" and info(prefix .. name)
			if d and (d.kind == "skin" or d.icon ~= "") then table.insert(all, { key = prefix .. name, name = plain(d.title), more = plain(d.about), info = d }) end
		end
	end
	local function search(query)
		local q, out = plain(query), {}
		if q == "" then return out end
		for _, e in all do
			local at = e.name:find(q, 1, true)
			local score = e.name == q and 0 or at == 1 and 1 or at and 2 or e.more:find(q, 1, true) and 3
			if score then table.insert(out, { e, score }) end
		end
		table.sort(out, function(a, b)
			if a[2] ~= b[2] then return a[2] < b[2] end
			return a[1].key < b[1].key
		end)
		return out
	end
	A.findLook = search

	-- The game streams a model on request, the same way its shop does. It drops old ones, so this keeps a copy.
	local function fetch(key)
		local d = info(key)
		if not d then return nil end
		local ok, box = pcall(Assets.getAsync, d.kind, d.name, 8)
		if not ok or typeof(box) ~= "Instance" then return nil end
		local model = box:FindFirstChild(d.kind == "skin" and "Skin" or d.name) or box:FindFirstChildWhichIsA("Model") or box
		if not model:IsA("Model") or not model.PrimaryPart then return nil end
		local out, left, mode = { model = model:Clone(), pieces = {} }, 0, nil
		for _, m in d.pieces or {} do
			-- Rods with modes have one set per mode, so take the first.
			mode = mode or m.OnlyMode
			if m.OnlyMode and m.OnlyMode ~= mode then continue end
			left += 1
			task.spawn(function()
				local fine, src = pcall(Assets.getAsync, "weldAccessory", m.ModelName, 8)
				if fine and typeof(src) == "Instance" and src:IsA("Model") and src.PrimaryPart then
					table.insert(out.pieces, { source = src:Clone(), limb = m.WeldToLimb, always = m.ActiveUnequipped == true, away = m.HideEquipped == true })
				else
					log("look piece missing", m.ModelName)
				end
				left -= 1
			end)
		end
		local from = os.clock()
		while left > 0 and os.clock() - from < 10 do task.wait() end
		return out
	end

	local SWITCH = { "ParticleEmitter", "Beam", "Trail", "Fire", "Smoke", "Sparkles", "Highlight", "BillboardGui", "SurfaceGui" }
	local function undress(target)
		local w = worn[target]
		worn[target] = nil
		if not w then return end
		for i = #w.undo, 1, -1 do pcall(w.undo[i]) end
	end

	local function dress(target, key, source, onBack)
		local handle = target:FindFirstChild("handle")
		local undo = {}
		local own = {}
		worn[target] = { key = key, undo = undo, own = own }
		local function set(o, prop, v)
			local old = o[prop]
			o[prop] = v
			table.insert(undo, function() o[prop] = old end)
		end
		local bobber = target:FindFirstChild("bobber")
		for _, d in target:GetDescendants() do
			if bobber and (d == bobber or d:IsDescendantOf(bobber)) or d.Parent == target and d:IsA("ParticleEmitter") then continue end
			if d:IsA("BasePart") or d:IsA("Decal") then
				set(d, "Transparency", 1)
			elseif d:IsA("Light") then
				set(d, "Brightness", 0)
			else
				for _, class in SWITCH do
					if d:IsA(class) then
						set(d, "Enabled", false)
						break
					end
				end
			end
		end

		local look = source:Clone()
		local grip = look.PrimaryPart
		look.Name = "Look"
		for _, d in look:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:HasTag(onBack and "DontShowOnBody" or "BodyModelOnly") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, false, true
			elseif d:IsA("Motor6D") then
				-- Moving parts hang on the real grip, or the animations would not reach them.
				if d.Part0 == grip then d.Part0 = handle end
				if d.Part1 == grip then d.Part1 = handle end
			end
		end
		look:PivotTo(handle.CFrame * grip.CFrame:ToObjectSpace(look:GetPivot()))
		grip.Name = "lookGrip"
		for _, n in { "tip", "root" } do
			local from, to = grip:FindFirstChild(n), handle:FindFirstChild(n)
			if from and to then set(to, "CFrame", from.CFrame) end
			if from then from:Destroy() end
		end
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.Parent = handle, grip, grip

		-- The game looks for a rod's animations and sounds on its grip.
		if not onBack then
			local function mine(d) return d:IsA("Animation") or d:IsA("Sound") or d.Name == "disabledAnimations" end
			for _, d in handle:GetChildren() do
				if mine(d) then
					if d:IsA("Animation") then own[d.AnimationId] = d.Name end
					d.Parent = nil
					table.insert(undo, function() d.Parent = handle end)
				end
			end
			for _, d in grip:GetChildren() do
				if mine(d) then
					if d:IsA("Sound") then
						d:SetAttribute("Owner", player.Name)
						d:SetAttribute("OriginalVolume", d.Volume)
						d:AddTag("FishingSound")
					end
					d.Parent = handle
					table.insert(undo, function() d:Destroy() end)
				end
			end
		end
		look.Parent = target
		table.insert(undo, function() look:Destroy() end)
	end

	local animator
	local body = { list = {} }
	local function hang(piece, char)
		local limb = char:FindFirstChild(piece.limb)
		if not limb then return nil end
		local model = piece.source:Clone()
		local root = model.PrimaryPart
		model.Name = "LookPiece"
		local clips, parts = {}, {}
		for _, d in model:GetDescendants() do
			if d:IsA("Animation") then
				table.insert(clips, d)
			elseif d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, false, true
				if d:GetAttribute("ShowWhileFishing") ~= nil then table.insert(parts, d) end
			end
		end
		local joint = root:FindFirstChild("weld")
		if not joint or not joint:IsA("JointInstance") then
			joint = Instance.new("Motor6D")
			joint.Part1, joint.Parent = root, root
		end
		model:PivotTo(limb.CFrame * joint.C0 * joint.C1:Inverse() * root.CFrame:ToObjectSpace(model:GetPivot()))
		joint.Part0 = limb
		-- Some pieces swap places while a line is out, like the sword from the tiger's mouth to your hand.
		local swaps = {}
		for _, p in parts do
			local when = p:GetAttribute("ShowWhileFishing")
			table.insert(swaps, { o = p, prop = "Transparency", when = when, on = 0, off = 1 })
			for _, d in (p == root and model or p):GetDescendants() do
				if d:IsA("Highlight") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Light") then
					table.insert(swaps, { o = d, prop = "Enabled", when = when, on = d.Enabled, off = false })
				end
			end
		end
		model.Parent = char
		-- The piece's own server script starts its animation, so do that here.
		local mover = model:FindFirstChildWhichIsA("Animator", true)
		for _, clip in mover and clips or {} do
			local track = mover:LoadAnimation(clip)
			track.Looped = true
			track:Play()
		end
		return { model = model, swaps = swaps }
	end
	local function clearBody()
		for _, h in body.list do pcall(function() h.model:Destroy() end) end
		body = { list = {} }
		A.body = body
	end
	A.body = body
	local function dressBody(key, tool, state)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if body.key ~= key or body.char ~= char then
			clearBody()
			body.key, body.char = key, char
		end
		if not key or not hum or hum.Health <= 0 then return end
		local held = tool ~= nil and worn[tool] ~= nil
		local fishing_ = held and state ~= nil and state >= CASTING
		for i, piece in loaded[key].pieces do
			local want = piece.always or piece.away and not held or not piece.away and held
			local h = body.list[i]
			if h and (not want or not h.model.Parent) then
				h.model:Destroy()
				body.list[i], h = nil, nil
			end
			if want and not h then
				h = hang(piece, char)
				body.list[i] = h
			end
			if h and h.fishing ~= fishing_ then
				h.fishing = fishing_
				for _, w in h.swaps do w.o[w.prop] = if w.when == fishing_ then w.on else w.off end
			end
		end
		-- Taking the rod out has its own move on some looks.
		if held and body.tool ~= tool and animator then
			local out = tool.handle:FindFirstChild("equip")
			local off = tool.handle:FindFirstChild("disabledAnimations")
			if out and out:IsA("Animation") and not (off and off:GetAttribute("equip")) then
				local track = animator:LoadAnimation(out)
				track.Priority, track.Looped = Enum.AnimationPriority.Action, false
				track:Play(0.1)
				track.Stopped:Once(function() track:Destroy() end)
			end
		end
		body.tool = held and tool or nil
	end

	-- The server plays idle, bite, shake and fighting itself, with your real rod's poses.
	-- Each one gets covered by the look's pose for as long as it plays.
	local poses = {}
	for _, a in RS.resources.animations.fishing:GetChildren() do
		if a:IsA("Animation") then poses[a.AnimationId] = a end
	end
	local covers, played = {}, nil
	local function cover(track)
		local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
		local w = tool and worn[tool]
		local a = track.Animation
		if not w or covers[track] or not a or a:IsDescendantOf(game) then return end
		local name = w.own[a.AnimationId] or poses[a.AnimationId] and poses[a.AnimationId].Name
		if not name then return end
		local handle = tool.handle
		local off = handle:FindFirstChild("disabledAnimations")
		local new = handle:FindFirstChild(name)
		if not (new and new:IsA("Animation")) then new = w.own[a.AnimationId] and RS.resources.animations.fishing:FindFirstChild(name) end
		if off and off:GetAttribute(name) then new = nil elseif not new or new.AnimationId == a.AnimationId then return end
		local mine = new and animator:LoadAnimation(new)
		covers[track] = { track = mine, weight = track.WeightTarget }
		if mine then
			mine.Priority = track.Priority
			mine:Play(0.15)
		end
		track:AdjustWeight(0.001, 0.1)
		track.Stopped:Once(function()
			if covers[track] and covers[track].track == mine then covers[track] = nil end
			if mine then
				mine:Stop(0.15)
				task.delay(0.5, function() mine:Destroy() end)
			end
		end)
	end
	local function repose()
		for track, c in covers do
			covers[track] = nil
			if c.track then c.track:Stop(0.15) end
			if track.IsPlaying then track:AdjustWeight(c.weight, 0.1) end
		end
		if not A.alive then return end
		for _, track in animator and animator:GetPlayingAnimationTracks() or {} do cover(track) end
	end
	local function follow()
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local now = hum and hum:FindFirstChildOfClass("Animator")
		if now == animator then return end
		if played then played:Disconnect() end
		animator, played = now, nil
		table.clear(covers)
		if now then
			played = now.AnimationPlayed:Connect(function(track)
				local ok, e = pcall(cover, track)
				if not ok then log("pose error", e) end
			end)
			table.insert(conns, played)
		end
	end
	A.covers = covers

	local function wanted()
		if not cfg.skinOn or cfg.skin == "" then return nil end
		local key = cfg.skin
		if loaded[key] == nil then
			loaded[key] = fetch(key) or false
			if not loaded[key] then
				notify("The game did not send that look")
				task.delay(20, function() loaded[key] = nil end)
			end
		end
		return loaded[key] and cfg.skin == key and key or nil
	end

	local function round()
		follow()
		local key = wanted()
		local source, targets = key and loaded[key], {}
		for _, place in { player.Character or false, player:FindFirstChildOfClass("Backpack") or false } do
			for _, d in place and place:GetChildren() or {} do
				if d:IsA("Tool") and d:HasTag("RodTool") then targets[d] = false end
				if d.Name == "RodBodyModel" and d:GetAttribute("OwnerId") == player.UserId then targets[d] = true end
			end
		end
		for t in worn do
			if targets[t] == nil then worn[t] = nil end
		end
		for t in seen do
			if targets[t] == nil then seen[t] = nil end
		end
		for t, onBack in targets do
			seen[t] = seen[t] or os.clock()
			local now = worn[t] and worn[t].key
			if now == key or not t:FindFirstChild("handle") or os.clock() - seen[t] < 0.3 then continue end
			-- Never while a line is out.
			local values = t:FindFirstChild("values")
			local state = values and values:FindFirstChild("state")
			if state and t.Parent == player.Character and state.Value >= CASTING then continue end
			undress(t)
			if key then
				local ok, e = pcall(dress, t, key, source.model, onBack)
				if not ok then
					undress(t)
					loaded[key] = false
					task.delay(20, function() loaded[key] = nil end)
					log("look error", key, e)
					notify("That look does not fit your rod")
				end
			end
			if not onBack and t.Parent == player.Character then repose() end
		end
		local tool, state = heldRod()
		dressBody(key and loaded[key] and key or nil, tool, state and state.Value)
	end
	A.worn = worn
	task.spawn(function()
		while A.alive do
			local ok, e = pcall(round)
			if not ok then log("look error", e) end
			task.wait(0.2)
		end
	end)

	local startReel = Reel.StartReel
	local function styled(self, ...)
		local d = A.alive and cfg.skinOn and cfg.skinReel and info(cfg.skin)
		if d and d.reel and reels:FindFirstChild(d.reel) then self.reel_name = d.reel end
		return startReel(self, ...)
	end
	Reel.StartReel = styled
	function A.stopLooks()
		if Reel.StartReel == styled then Reel.StartReel = startReel end
		for t in worn do undress(t) end
		clearBody()
		pcall(repose)
	end

	local tab = ui:Tab("Skins")
	local top = tab:Section("Your rod, click the card to clear")
	A.controls.skinOn = top:Toggle({ name = "Change my rod's look", desc = "Only you see it. Your rod keeps its own stats", value = cfg.skinOn, callback = bind("skinOn") })
	A.controls.skinReel = top:Toggle({ name = "Use its reel bar", desc = "Changes the reel screen too, when that look has one", value = cfg.skinReel, callback = bind("skinReel") })
	local card, near, list, saved, keep, drop
	local typed = ""
	local function show()
		local d = info(cfg.skin)
		card:Set(d and { image = d.icon, title = d.title, color = d.color, line1 = d.about, line2 = d.reel and "Has its own reel bar" or "Normal reel bar", right = cfg.skinOn and "On" or "Off" }
			or { title = "No look picked", line1 = "Copy one from a player, or search below" })
		local kept = table.find(cfg.savedLooks, cfg.skin) ~= nil
		keep:Set(d ~= nil and not kept)
		drop:Set(kept)
		local rows = {}
		for _, key in cfg.savedLooks do
			local e = info(key)
			if e then table.insert(rows, { value = key, left = e.title, right = e.rarity, color = e.color, on = key == cfg.skin }) end
		end
		saved:Set(rows)
		rows = {}
		for _, p in Players:GetPlayers() do
			local body = p ~= player and p.Character and p.Character:FindFirstChild("RodBodyModel")
			if body then
				local skin, rod = body:GetAttribute("SkinName"), body:GetAttribute("RodName")
				local key = skin and Skins[skin] and "skin/" .. skin or "rod/" .. tostring(rod)
				local e = info(key)
				if e then table.insert(rows, { value = key, left = p.DisplayName .. ", " .. e.title, right = e.rarity, color = e.color, on = key == cfg.skin }) end
			end
		end
		near:Set(rows)
		rows = {}
		for i, m in search(typed) do
			if i > 24 then break end
			local e = m[1]
			rows[i] = { value = e.key, left = e.info.title, right = e.info.rarity, color = e.info.color, on = e.key == cfg.skin }
		end
		list:Set(rows)
	end
	function A.wear(key)
		cfg.skin = key or ""
		save()
		if key then A.controls.skinOn:Set(true) end
		show()
	end
	card = top:Card({ callback = function() A.wear(nil) end })
	local shelf = tab:Section("Saved rods, click one to wear it")
	-- Save and Remove share one spot, only one shows at a time.
	keep = shelf:Action({ text = "Save", callback = function()
		if cfg.skin == "" or table.find(cfg.savedLooks, cfg.skin) then return end
		table.insert(cfg.savedLooks, 1, cfg.skin)
		cfg.savedLooks[25] = nil
		save()
		show()
	end })
	drop = shelf:Action({ text = "Remove", callback = function()
		local i = table.find(cfg.savedLooks, cfg.skin)
		if i then table.remove(cfg.savedLooks, i) end
		save()
		show()
	end })
	saved = shelf:Picks({ max = 24, empty = "Pick a rod, then press Save", callback = A.wear })
	A.controls.lookSave, A.controls.lookDrop, A.controls.lookSaved = keep, drop, saved
	near = tab:Section("Rods near you, click one to copy it"):Picks({ max = 8, empty = "Nobody near you has a rod out", callback = A.wear })
	local finder_ = tab:Section("Find a look, click one to wear it")
	A.controls.lookBox = finder_:Input({ placeholder = "Type a skin or a rod", value = "", callback = function(text)
		typed = text
		show()
	end })
	list = finder_:Picks({ max = 24, empty = "Every skin and rod in the game is here", callback = A.wear })
	A.controls.lookCard, A.controls.lookNear, A.controls.lookList = card, near, list
	show()
	task.spawn(function()
		while A.alive do
			if ui.window.Visible and ui.current == tab then
				wake()
				show()
			end
			task.wait(0.5)
		end
	end)
end
A.buildLooks()

---------------------------------------------------------------- events

-- The side quests of Fischmas 3, read from the game's own list, on a page of their own under Events.
function A.buildSides(E)
	local Quests = require(RS.shared.modules.QuestShared)
	local okList, All = pcall(function() return require(RS.shared.modules.SimpleFetchQuests) end)
	if not okList then return log("no side quest list in this game version") end
	local Event = require(RS.shared.modules.EventConfig.Fischmas26)
	local V = Vector3.new
	local GREEN, GOLD = Color3.fromRGB(80, 255, 130), Color3.fromRGB(255, 214, 90)
	-- Fixed places, used until the villager itself has loaded.
	local AT = {
		["Penguin Pete Of The North The Third"] = V(17099, 139, -14519), ["Jingle the Elf"] = V(17029, 141, -14318), ["Ornament Maker Olga"] = V(17443, 141, -14215),
		["Stocking Stuffer Stan"] = V(17437, 141, -14248), ["Old Man Winter"] = V(17521, 140, -14162), ["Mrs. Mittens"] = V(17088, 142, -14296),
		["Reindeer Keeper Rafi"] = V(17258, 141, -14256), ["Postmaster Pip"] = V(16911, 147, -14288), ["Sleet the Snowman"] = V(17011, 142, -14345),
		["Tinsel Tilly"] = V(17020, 141, -14329), ["Blizz the Snowman"] = V(17011, 142, -14222), ["Carol Singer Cora"] = V(17043, 141, -14297),
		["Freezy the Snowman"] = V(17104, 143, -14340), ["Slushy the Snowman"] = V(17112, 142, -14370), ["Chilly the Snowman"] = V(17151, 143, -14213),
		["Fireside Fred"] = V(17182, 139, -14374), ["Wrapper Wendy"] = V(17233, 141, -14303), ["Nippy the Snowman"] = V(17242, 143, -14201),
		["Flurry the Snowman"] = V(17300, 140, -14248), ["Chimney Sweep Chester"] = V(17370, 141, -14302), ["Powder the Snowman"] = V(17585, 142, -14256),
		["Drift the Snowman"] = V(17329, 149, -14127),
	}
	local PARTS = {
		["Blizz the Snowman"] = V(16950, 144.9, -14203), ["Sleet the Snowman"] = V(16998, 140.9, -14303), ["Chilly the Snowman"] = V(17158, 139.9, -14233),
		["Flurry the Snowman"] = V(17289, 140.1, -14214), ["Freezy the Snowman"] = V(17272.5, 140, -14304), ["Slushy the Snowman"] = V(17149, 139.6, -14341),
		["Nippy the Snowman"] = V(17264, 140.1, -14182), ["Drift the Snowman"] = V(17320, 145.3, -14145), ["Powder the Snowman"] = V(17540, 138.4, -14287),
	}
	local TIPS = {
		["Postmaster Pip"] = "Accept it before you fish. Catches from before do not count.",
		["Nippy the Snowman"] = "Only perfect catches after you accept count. Set Perfect catches to 100% in Fishing until it is done.",
		["Mayor Molasses"] = "He takes any 15, the cheapest first. Do him last, after the quests that need certain fish.",
		["Ginger Grandpa"] = "Giant means over 4.58 kg for a Ginger Snapper.",
		["Freezy the Snowman"] = "Help the 8 other snowmen first. The hat lies in a house, beside a Fischmas tree.",
	}
	-- Santa's step that opens the train to an area.
	local OPENS = { ["Tinsel Timberlands"] = "Fischmas26_07_Spirit3", ["Gingerbread Town"] = "Fischmas26_11_Delivery" }
	local function stepNumber(id)
		for i, s in E.steps do
			if s.id == id then return i end
		end
	end
	local function isOpen(area)
		return not OPENS[area] or Quests:IsRewardCollected(player, OPENS[area]) or E.areaOf(rootOf(player) and rootOf(player).Position or V(0, 0, 0)) == area
	end

	local S = { list = {} }
	A.sides = S
	local total = 0
	for npc, q in All do
		if type(q) == "table" and tostring(q.QuestName):find("Fischmas 2026", 1, true) then
			local pay, extra = 0, {}
			for _, r in q.Rewards do
				if r[2] == "Peppermints" then pay = r[3]
				elseif r[1] == "ItemOrFish" then table.insert(extra, r[4] .. " " .. r[2] .. (r[4] > 1 and "s" or ""))
				elseif r[1] == "HarpoonGun" then table.insert(extra, "the " .. r[2] .. " harpoon")
				elseif r[1] == "Xp" then table.insert(extra, commas(r[2]) .. " XP") end
			end
			if pay > 0 then
				local name = npc:gsub(" Of The North The Third", "")
				total += pay
				table.insert(S.list, { npc = npc, name = name, id = "SFQ-" .. npc, q = q, pay = pay, extra = extra, area = q.Location,
					spot = { name, AT[npc], npc = npc, area = q.Location }, part = PARTS[npc] and { name:gsub(" the Snowman", "") .. "'s lost part", PARTS[npc], area = q.Location } })
			end
		end
	end

	local function bag()
		local list = {}
		for _, item in Inventory:TryIndex({ "Inventory" }) or {} do
			local f = FishLib[item.name]
			if f and f.From == "Fischmas 3" then
				local s = item.sub or {}
				table.insert(list, { name = item.name, n = s.Stack or 1, shiny = s.Shiny, giant = s.Weight and s.Weight > f.WeightPool[2] / 10 * 1.99 })
			end
		end
		return list
	end
	local function count(held, names, need)
		local n = 0
		for _, f in held do
			if table.find(names, f.name) and (not need.Shiny or f.shiny) and (need.WeightClass ~= "Giant" or f.giant) then n += f.n end
		end
		return n
	end

	-- Where one quest stands. rows holds what it asks for, short is how many fish are missing.
	local function look(d, held)
		local r = { state = "new", rows = {}, short = 0, ready = true, open = isOpen(d.area) }
		local left
		if Quests:IsRewardCollected(player, d.id) then
			r.state = "done"
		elseif Quests:GetQuestInstance(player, d.id) ~= nil then
			r.state = "on"
			local ok, list = pcall(function() return Quests:GetActiveObjectives(player, d.id) end)
			left = ok and type(list) == "table" and list or nil
		end
		for n, ob in d.q.Objectives do
			local kind, goal, v = ob[1], tonumber(ob[2]) or 1, 0
			local row = { kind = kind }
			if kind == "ObtainItem" then
				local need = ob[4] or {}
				v = count(held, ob[3], need)
				row.fish = #ob[3] == 1 and ob[3][1] or nil
				row.text = (need.Shiny and "Shiny " or need.WeightClass and need.WeightClass .. " " or "") .. (row.fish or "Fischmas fish, any kind")
			elseif kind == "SubObjectives" then
				row.text = "Other snowmen helped"
				for _, sub in ob[4] do
					if Quests:IsRewardCollected(player, sub[3]) then v += 1 end
				end
			else
				row.text = kind == "CatchFishAny" and (d.npc == "Nippy the Snowman" and "Perfect catches, Fischmas fish" or "Fischmas fish to catch") or tostring(ob[3])
				row.part = kind == "CustomTrigger"
				if r.state == "on" then
					local ok, got = pcall(function() return Quests:GetObjectiveValue(player, d.id, n) end)
					v = ok and tonumber(got) or 0
				end
			end
			if r.state == "done" or left and not table.find(left, n) then v = goal end
			row.v, row.goal = math.min(v, goal), goal
			if v < goal then
				r.ready = false
				if kind == "ObtainItem" then r.short += goal - v end
				if row.part then r.part = true end
				if kind == "CatchFishAny" then r.catch = row end
				r.miss = r.miss or row
			end
			r.rows[n] = row
		end
		r.rank = r.state == "done" and 4 or not r.open and 3 or r.ready and 1 or 2
		return r
	end
	S.look = function(d) return look(d, bag()) end

	local function scan()
		local held, all = bag(), {}
		for _, d in S.list do table.insert(all, { d = d, r = look(d, held) }) end
		table.sort(all, function(a, b)
			if a.r.rank ~= b.r.rank then return a.r.rank < b.r.rank end
			if a.r.ready ~= b.r.ready then return a.r.ready end
			if a.d.pay ~= b.d.pay then return a.d.pay > b.d.pay end
			return a.d.npc < b.d.npc
		end)
		return all
	end
	S.scan = scan

	-- The best paid quest you are able to hand in at the North Pole now. Santa's guide sends you there when you are short.
	local nextAt, nextOne = 0, nil
	function S.next()
		if os.clock() > nextAt then
			nextAt, nextOne = os.clock() + 2, nil
			for _, x in scan() do
				if x.r.rank == 1 and x.d.area == "North Pole" then
					local ask = {}
					for _, row in x.r.rows do table.insert(ask, row.goal .. " " .. row.text) end
					nextOne = { spot = x.d.spot, say = string.format("Hand in %s for %d Peppermints", table.concat(ask, ", "), x.d.pay) }
					break
				end
			end
		end
		return nextOne
	end

	function S.go(s)
		if E.target == s then return E.aim(nil) end
		local root = rootOf(player)
		if not root then return notify("Wait until you respawn") end
		local p = E.place(s)
		local far = s.area ~= E.areaOf(root.Position)
		if far or not p or A.barred(p) or (root.Position - p).Magnitude < 25 then
			E.aim(s)
			return notify(far and "Arrow on. Take the train to " .. s.area or "Arrow on")
		end
		E.aim(nil)
		return A.toPoint(p, s[1])
	end

	-- Goes to the next stop of the quest on the page: the lost part once you accepted, else the villager. Other areas go through the train.
	function S.take()
		wake()
		local x, root = S.shown, rootOf(player)
		if not x or not root then return notify("Wait until you respawn") end
		local d, r = x.d, look(x.d, bag())
		if r.state == "done" then return notify("This quest is done") end
		if not r.open then return notify(string.format("%s opens after step %d", d.area, stepNumber(OPENS[d.area]))) end
		local s = r.state == "on" and r.part and d.part or d.spot
		E.aim(nil)
		if d.area == E.areaOf(root.Position) then return S.go(s) end
		E.aim(s)
		E.now = E.lookup()
		return E.take()
	end

	local tab = E.tab:Sub("Fischmas side quests", "Side quests")
	S.tab = tab
	local top = tab:Section("Side quests, each pays once")
	local readyInfo = top:Info({ name = "Ready to hand in", value = "" })
	local paidInfo = top:Info({ name = "Peppermints paid", value = "" })
	local doneInfo = top:Info({ name = "Quests done", value = "" })
	local weekInfo = top:Info({ name = "Winter Weekend, 10% more", value = "" })
	local one = tab:Section("Quest")
	local refresh
	local back = one:Action({ text = "Best one", callback = function()
		S.pick = nil
		refresh()
	end })
	one:Button({ name = "Take me there", desc = "Teleports you to this quest, or to the closest train", text = "Go", callback = function() task.spawn(S.take) end })
	local todo = one:Picks({ max = 3, empty = "", callback = function(n)
		local row = S.shown and S.shown.r.rows[n]
		if not row then return end
		if row.part then return task.spawn(S.go, S.shown.d.part) end
		if not row.fish then return end
		A.pickFish(row.fish)
		for _, t in ui.tabs do
			if t.name == "Bestiary" then ui:Select(t) end
		end
	end })
	local how = tab:Section("What to do"):Notes({ max = 5 })
	local places = tab:Section("Places, click one to teleport or get an arrow"):Picks({ max = 2, empty = "", callback = function(n)
		local d = S.shown and S.shown.d
		if d then task.spawn(S.go, n == 1 and d.spot or d.part) end
	end })
	local lists = {}
	for _, area in { "North Pole", "Tinsel Timberlands", "Gingerbread Town" } do
		local n = 0
		for _, d in S.list do n += d.area == area and 1 or 0 end
		lists[area] = tab:Section(area .. ", click a quest"):Picks({ max = math.max(n, 1), empty = "None", callback = function(npc)
			S.pick = npc
			tab.page.CanvasPosition = Vector2.zero
			refresh()
		end })
	end
	tab:Section("Good to know"):Notes({ max = 8 }):Set({
		"Do not sell event fish until these are done. Sell all follows your Auto-sell Preferences and skips favorites.",
		"The game takes the fish in your hand first, then your cheapest ones, favorites last. Put shiny ones away before you talk.",
		string.format("Keep shiny fish. Santa asks for 10 different shiny ones in step %d.", stepNumber("Fischmas26_09_Spirit5")),
		string.format("Santa also takes 15 cookies, a Big Peppermint Mocha and 3 presents in step %d, then 3 Ginger Snappers and 3 Cinnamon Cod in step %d.", stepNumber("Fischmas26_06_Spirit2"), stepNumber("Fischmas26_12_Gingerbread")),
		"Holiday and Workshop Presents hold cookies, cocoa, mochas, pufferfish or Christmas Lights, plus some Peppermints.",
		"Winter Weekend pays 10% more for quests and fish, and Peppermint prices drop 10%. Keep spare fish and big purchases for it.",
		"Do not wait with Santa's own quests. His Wish closes on Dec 27, 17:00 UTC, before the weekend ends.",
		"Rudolph gives 10% more Peppermints. You find him in last year's workshop after Santa's last quest.",
	})

	local function span(t)
		t = math.max(0, math.floor(t))
		if t >= 86400 then return string.format("%dd %dh", t // 86400, t % 86400 // 3600) end
		return string.format("%dh %dm", t // 3600, t % 3600 // 60)
	end
	local function weekend()
		local t = workspace:GetServerTimeNow()
		if Event:IsWinterWeekend() then
			local stop = Event:GetWinterWeekendEnd()
			return stop and "On, " .. span(stop - t) .. " left" or "On"
		end
		local start = t + 604800 - (t - Event.WeekendAnchor.UnixTimestamp) % 604800
		return start < Event.ExpiresAt.UnixTimestamp and "In " .. span(start - t) or "Over"
	end
	local function status(d, r)
		if r.state == "done" then return "Done", GREEN end
		if not r.open then return d.pay .. (r.ready and ", have it" or ", later") end
		if r.ready then return d.pay .. ", ready", GREEN end
		local word = r.short > 0 and r.short .. " short" or r.part and "find the part" or r.catch and (r.state == "on" and r.catch.v .. " of " .. r.catch.goal or "accept it") or "not yet"
		return d.pay .. ", " .. word, r.state == "on" and GOLD or nil
	end

	function refresh()
		local all = scan()
		local done, paid, ready, worth, shown = 0, 0, 0, 0, nil
		local rows = {}
		for _, x in all do
			local d, r = x.d, x.r
			if r.state == "done" then done += 1 paid += d.pay end
			if r.rank == 1 then ready += 1 worth += d.pay end
			if d.npc == S.pick then shown = x end
		end
		shown = shown or all[1]
		S.shown = shown
		for _, x in all do
			local list = rows[x.d.area] or {}
			rows[x.d.area] = list
			local right, color = status(x.d, x.r)
			table.insert(list, { value = x.d.npc, left = x.d.name, right = right, color = color, on = x == shown })
		end
		for area, list in lists do list:Set(rows[area] or {}) end
		readyInfo:Set(ready == 0 and "None" or string.format("%d, pay %s", ready, commas(worth)))
		paidInfo:Set(commas(paid) .. " of " .. commas(total))
		doneInfo:Set(done .. " of " .. #all)
		weekInfo:Set(weekend())
		back:Set(S.pick ~= nil and all[1] ~= shown)
		if not shown then return end

		local d, r = shown.d, shown.r
		local title = string.format("%s, %d Peppermints", d.name, d.pay)
		if one.head.Text ~= title then one.head.Text = title end
		local want = {}
		for n, row in r.rows do
			local fine = row.v >= row.goal
			want[n] = { value = n, left = row.text, right = fine and (row.kind == "ObtainItem" and r.state ~= "done" and "Have " .. row.goal or "Done") or row.v .. " of " .. row.goal, color = fine and GREEN or GOLD }
		end
		todo:Set(want)

		local notes = {}
		if r.state == "done" then
			table.insert(notes, "Done and paid.")
		elseif not r.open then
			table.insert(notes, string.format("%s opens after step %d of Santa's quests. Keep these fish until then.", d.area, stepNumber(OPENS[d.area])))
		elseif r.ready then
			table.insert(notes, r.state == "on" and "You have everything. Go back and hand it in." or "You have everything. Talk to them, accept, then hand it in.")
		elseif r.part then
			table.insert(notes, r.state == "on" and "Click the part under Places and pick it up." or "Accept the quest first. The lost part shows up after that.")
		end
		if r.state ~= "done" and TIPS[d.npc] then table.insert(notes, TIPS[d.npc]) end
		for _, row in r.rows do
			local f = row.fish and row.v < row.goal and FishLib[row.fish]
			if f and #notes < 4 then
				local sky, bait = f.Weather and f.Weather[1], f.FavouriteBait
				table.insert(notes, string.format("%s likes %s%s%s.", row.fish, sky and sky ~= "None" and sky:lower() .. " weather" or "any weather",
					f.FavouriteTime and " by " .. f.FavouriteTime:lower() or "", bait and " and " .. bait or ""))
			end
		end
		if #d.extra > 0 then table.insert(notes, "Also gives " .. table.concat(d.extra, ", ") .. ".") end
		how:Set(notes)

		local root = rootOf(player)
		local here = root and E.areaOf(root.Position)
		local spots = {}
		for n, s in { d.spot, r.part and d.part or nil } do
			local p = n == 1 and E.place(s) or s[2]
			local gap = p and root and (root.Position - p).Magnitude
			spots[n] = { value = n, left = s[1], on = E.target == s, color = E.target == s and E.arrow.color or nil,
				right = E.target == s and "Arrow on" or here ~= s.area and "Arrow to train" or (not p or A.barred(p) or gap and gap < 25) and "Arrow" or "Teleport" }
		end
		places:Set(spots)
		S.link:Set({ { value = 1, left = "Side quests, " .. commas(total - paid) .. " left to earn", right = ready == 0 and "Open" or ready .. " ready", color = ready > 0 and GREEN or GOLD } })
	end
	S.refresh = refresh
	S.link = E.sideLink
	refresh()
	task.spawn(function()
		local slow = 0
		while A.alive do
			wake()
			if ui.window.Visible and (ui.current == tab or ui.current == E.tab and os.clock() > slow) then
				slow = os.clock() + 3
				local ok, e = pcall(refresh)
				if not ok and S.err ~= e then
					S.err = e
					log("side quests error", e)
				end
			end
			task.wait(0.5)
		end
	end)
end

-- Santa's quests from Fischmas 3, read from the game's own quest list. Delete this block and its call when the event is over.
-- A spot with a step follows the nearest prompt you still have to use. Its fixed point serves until those load.
-- Mutes every other sound and rings a chime when an Ornament Rush starts.
function A.buildAlarm(tab)
	local SoundService, Tags = game:GetService("SoundService"), game:GetService("CollectionService")
	local RS = game:GetService("ReplicatedStorage")
	local FILE, FLOOR, LOUD, LONG = "fisch_chime.wav", 0.6, 1, 2.1
	local R = { muted = false, players = {}, filters = {} }
	A.rush = R

	local function group(name)
		local g = SoundService:FindFirstChild(name) or Instance.new("SoundGroup")
		g.Name, g.Volume, g.Parent = name, 1, SoundService
		return g
	end
	local rest, own = group("FischRest"), group("FischChime")

	-- Sounds without a group go to a group at volume 0. The game's own groups keep their volume and get a filter.
	local function hush(d)
		local class = d.ClassName
		if class == "Sound" then
			if not d.SoundGroup then d.SoundGroup = rest end
		elseif class == "SoundGroup" then
			if d == rest or d == own or R.filters[d] or not d.Parent or d.Parent:IsA("SoundGroup") then return end
			local q = Instance.new("EqualizerSoundEffect")
			q.HighGain, q.MidGain, q.LowGain, q.Priority, q.Parent = -80, -80, -80, 1000, d
			R.filters[d] = q
		elseif class == "AudioPlayer" and not R.players[d] then
			local p = { want = d.Volume }
			R.players[d] = p
			p.conn = d:GetPropertyChangedSignal("Volume"):Connect(function()
				if d.Volume == 0 then return end
				p.want, d.Volume = d.Volume, 0
			end)
			d.Volume = 0
		end
	end
	local function mute(on)
		if R.muted == on then return end
		wake()
		R.muted = on
		rest.Volume = on and 0 or 1
		if on then
			R.conn = game.DescendantAdded:Connect(function(d) pcall(hush, d) end)
			for _, d in game:GetDescendants() do pcall(hush, d) end
			return
		end
		R.conn:Disconnect()
		for _, q in R.filters do q:Destroy() end
		for d, p in R.players do
			p.conn:Disconnect()
			pcall(function() d.Volume = p.want end)
		end
		R.filters, R.players = {}, {}
	end

	-- Four rising bell notes, written once as a wav file.
	local function build()
		local rate, out = 22050, {}
		for i = 0, math.floor(rate * 1.9) - 1 do
			local v = 0
			for n, hz in { 1046.5, 1318.5, 1568, 2093 } do
				local t = i / rate - (n - 1) * 0.16
				if t > 0 then
					local w = 2 * math.pi * hz * t
					v += (math.sin(w) + 0.4 * math.sin(2 * w) * math.exp(-4 * t)) * math.exp(-3.2 * t) * math.min(1, t * 400)
				end
			end
			out[i + 1] = string.pack("<i2", math.floor(math.clamp(v * 0.36, -1, 1) * 32000))
		end
		local data = table.concat(out)
		writefile(FILE, "RIFF" .. string.pack("<I4", 36 + #data) .. "WAVEfmt " .. string.pack("<I4I2I2I4I4I2I2", 16, 1, 1, rate, rate * 2, 2, 16) .. "data" .. string.pack("<I4", #data) .. data)
	end
	local function chime()
		if R.sound then return R.sound end
		local s = Instance.new("Sound")
		local ok, id = pcall(function()
			if not isfile(FILE) then build() end
			return getcustomasset(FILE)
		end)
		s.Name, s.SoundGroup, s.SoundId, s.Parent = "Chime", own, ok and id or "", SoundService
		local t0 = os.clock()
		while ok and not s.IsLoaded and os.clock() - t0 < 2 do task.wait(0.1) end
		wake()
		-- The game's own bell, for executors that do not load files as sound.
		if not s.IsLoaded then s.SoundId = "rbxassetid://120425997379803" end
		R.sound = s
		return s
	end

	-- Your Roblox volume is lifted for the chime only.
	local function lower()
		if not R.lifted then return end
		pcall(function()
			local g = UserSettings():GetService("UserGameSettings")
			if math.abs(g.MasterVolume - FLOOR) < 0.01 then g.MasterVolume = R.lifted end
		end)
		R.lifted = nil
	end
	-- One quiet chime, nothing gets muted.
	function R.soft()
		if R.ringing then return end
		local s = chime()
		s.Volume = 0.5
		s:Play()
	end
	function R.ring(times)
		if R.ringing then return end
		R.ringing = true
		task.spawn(function()
			local ok, e = pcall(function()
				wake()
				local s, master = chime(), 1
				mute(true)
				pcall(function()
					local g = UserSettings():GetService("UserGameSettings")
					master = g.MasterVolume
					if master < FLOOR then
						R.lifted, g.MasterVolume, master = master, FLOOR, FLOOR
					end
				end)
				s.Volume = LOUD / master
				for n = 1, times do
					if not A.alive or n > 1 and not cfg.rushAlarm then break end
					wake()
					s:Play()
					R.rings = (R.rings or 0) + 1
					task.wait(LONG)
				end
			end)
			wake()
			lower()
			if A.alive then mute(cfg.rushAlarm) end
			R.ringing = false
			if not ok then log("chime error", e) end
		end)
	end

	local section = tab:Section("Ornament Rush")
	A.controls.rushAlarm = section:Toggle({ name = "Rush alarm", desc = "Mutes the game, then chimes when a rush starts", value = cfg.rushAlarm, callback = bind("rushAlarm", function(v)
		if not R.ringing then mute(v) end
	end) })
	A.controls.rushTest = section:Button({ name = "Test the chime", desc = "Plays it once at the real volume", text = "Test", callback = function() R.ring(1) end })
	local last = section:Info({ name = "Last rush", value = "None yet" })
	local function show()
		if not R.at then return end
		local min = math.floor((os.clock() - R.at) / 60)
		last:Set((R.place and "Near " .. R.place .. ", " or "") .. (min < 1 and "now" or min .. " min ago"))
	end

	-- One rush sends several signals. Santa's arrival always counts, the others only when no rush is known.
	function R.seen(arrived, place)
		local now = os.clock()
		R.place = place or R.place
		if R.at and now - R.at < (arrived and 30 or 1800) then return show() end
		R.at, R.place = now, place
		wake()
		show()
		log("Ornament Rush", place or "")
		notify("Ornament Rush" .. (place and ", Santa is near " .. place or " started"))
		if cfg.rushAlarm then R.ring(3) end
	end
	local function flat(v, out, depth)
		if type(v) == "string" then
			out[#out + 1] = v
		elseif type(v) == "table" and depth < 4 then
			for _, x in v do flat(x, out, depth + 1) end
		end
		return out
	end
	function R.hear(...)
		local text = table.concat(flat({ ... }, {}, 0), " "):gsub("<[^>]->", "")
		local letters = text:lower():gsub("%A", "")
		if letters:find("santahasarrived", 1, true) then
			R.seen(true, text:match("[Nn]ear%s+(.-)%s*!"))
		elseif letters:find("ornamentrush", 1, true) and letters:find("started", 1, true) then
			R.seen(false)
		end
	end
	local function listen(folder)
		for _, d in folder:GetChildren() do
			local name = d.Name:lower()
			if d:IsA("RemoteEvent") and name ~= "anno_quest" and name ~= "anno_catch" and (name:find("anno") or name:find("notif")) then
				table.insert(conns, d.OnClientEvent:Connect(R.hear))
				R.heard = (R.heard or 0) + 1
			end
		end
	end
	listen(RS.events)
	listen(RS.packages.Net)
	table.insert(conns, game:GetService("TextChatService").MessageReceived:Connect(function(m)
		if not m.TextSource then R.hear(m.Text) end
	end))
	for _, tag in { "OrnamentRushSanta", "OrnamentRushSleigh" } do
		table.insert(conns, Tags:GetInstanceAddedSignal(tag):Connect(function() R.seen(false) end))
		if Tags:GetTagged(tag)[1] then task.defer(R.seen, false) end
	end
	task.spawn(function()
		while A.alive do
			wake()
			pcall(show)
			task.wait(10)
		end
	end)
	if cfg.rushAlarm then mute(true) end

	function A.stopAlarm()
		if R.sound then R.sound:Destroy() end
		lower()
		mute(false)
	end
end

function A.buildEvents()
	local Quests = require(RS.shared.modules.QuestShared)
	local okList, QuestList = pcall(function() return require(RS.shared.modules.Quests.Fischmas26.SantaQuestline) end)
	local okEvent, Event = pcall(function() return require(RS.shared.modules.EventConfig.Fischmas26) end)
	if not okList or not okEvent then return log("Fischmas is not in this game version") end

	local V = Vector3.new
	local santa = { "Santa", V(17322, 149, -14842) }
	local sprocket = { "Sprocket, Moosewood train", V(426.7, 133.5, 381.8) }
	local merchant = { "Merry Merchant, sells and buys", V(17277, 142, -14263) }
	local baits = { "Holiday Bait Crate, 1,150 C$", V(17264, 140, -14258) }
	local villageWater = { "Water in Snowfall Village", V(17385, 135, -14076) }
	local gingerman = { "Gingerbread Man", V(14594.9, 152.1, -14100.6) }
	villageWater.wide = 45
	local townWater = { "Water by Gingerbread Town", V(14582, 135, -14125), wide = 45 }
	local timberWater = { "Water in Tinsel Timberlands", area = "Tinsel Timberlands" }
	local presents = { "Holiday Present", "Workshop Present", "Northstar Present" }
	local cookies = { "Sugar Cookie", "Molasses Cookie" }
	local eventFish = { "Peppermint Perch", "Chestnut Chub", "Cinnamon Cod", "Marshmallow Mahi", "Ginger Snapper", "Christmas Tree Trout", "Coal Cod", "Mistletoe Mullet",
		"Snowglobe Sculpin", "Figgy Flounder", "Sugar Cookie", "Molasses Cookie", "Peppermint Mocha", "Oarfishnament", "Santa Walrus" }
	-- go holds the stops for each objective, in order: { place or its number in spots, what to do, conditions }.
	-- buy = price of a one time purchase, have = items to hold before the next stop, cost = price of such an item, turn = numbers visited in order.
	local function stat(name)
		local s = workspace:FindFirstChild("PlayerStats")
		for _, part in { player.Name, "T", player.Name, "Stats", name } do s = s and s:FindFirstChild(part) end
		return s
	end
	-- Santa turned a title and the Tiny Snowman bobber down. He asks you to dress the part, so this looks at worn accessories.
	local FESTIVE = { "Christmas Mittens", "Christmas Pajamas", "Snow-Skis", "Ugly Sweater", "Snowshoes" }
	local function festive()
		local worn = Data.PlayerDataReplicator:TryIndex({ "EquippedAccessories" }) or {}
		for _, name in FESTIVE do
			if worn[name] then return true end
		end
		return false
	end
	local STEPS = {
		{ id = "Fischmas26_01_Factory", name = "Trouble at the North Pole",
			todo = { "Find Santa's Factory", "Speak to CarbonMeister" },
			how = {
				"Follow the pink arrow and the light beam. They lead you to Sprocket first, then to the Factory.",
				"Far from Moosewood? Click Take me there above. Then talk to Sprocket and ride to the North Pole.",
				"The Factory is the big building with a neon present on its roof. CarbonMeister stands right of the door.",
				"Open the calendar at Tom Elf each day. Today's door is free. A missed day costs Robux, so skip those.",
			},
			go = { { { 3, "Walk to the building with the neon present on its roof" } }, { { 4, "Talk to him, right of the Factory door" } } },
			spots = { sprocket, { "Tom Elf, daily calendar", V(386, 134, 379) }, { "Santa's Factory", V(17336, 150, -14717), front = true }, { "CarbonMeister", V(17358, 148.5, -14704) } } },
		{ id = "Fischmas26_02_Santa", name = "The Man in the Chair",
			todo = { "Find Santa inside the Factory" },
			how = { "Go inside and talk to Santa in his office at the back." },
			go = { { { 1, "Go through the Factory door. His office is at the back" } } },
			spots = { santa } },
		{ id = "Fischmas26_03_Repairs", name = "Minor Issues",
			todo = { "Clear stuck materials", "Replace missing parts", "Clean up messes" },
			how = {
				"All nine spots are inside the Factory. Follow the arrow from one to the next.",
				"Keep the 3 Holiday Presents you get. Step 6 needs 3 presents. You also get 250 Peppermints.",
			},
			go = { { { 1, "Clear the jam" } }, { { 2, "Replace the part" } }, { { 3, "Clean up the mess" } } },
			spots = { { "Nearest jam", V(17336, 148, -14771), step = "ClearJam" }, { "Nearest missing part", V(17359, 152, -14819), step = "ReplacePart" }, { "Nearest mess", V(17323, 149, -14737), step = "CleanMess" }, santa } },
		{ id = "Fischmas26_04_Stream", name = "Large Living Foreign Object",
			todo = { "Pick up CarbonMeister's camera", "Start a stream and read chat" },
			how = { "The camera lies on the Factory floor. Pick it up, start the stream and stay until chat is done." },
			go = { { { 1, "Pick up the camera" } }, { { false, "Start the stream and read chat until it is done" } } },
			spots = { { "Camera", V(17336, 148, -14771), step = "PickUpCamera" }, santa } },
		{ id = "Fischmas26_05_Spirit1", name = "Fischmas Spirit I",
			todo = { "Any Fischmas 3 fish, to show", "Talk to Santa in a Fischmas cosmetic" },
			how = {
				"Cast into any water at the North Pole. The first event fish counts, and you keep it.",
				"Santa wants you to dress the part. Guides name the Christmas Mittens. The Christmas Pajamas are worn too. Ask players to trade or lend you one.",
				"Do not buy the Tiny Snowman bobber for this. Santa turned it down. Titles fail too, and the Wreath in the shop is furniture.",
				"Equip it in your Equipment Bag, Accessories tab. Then talk to Santa.",
				"From now on, favorite one Shiny of each event fish. Step 9 needs 10 different ones.",
				"You get the Snowglobe, which fast travels between event areas.",
			},
			go = { { { 1, "Cast here. Any event fish counts", have = eventFish }, { 2, "Talk to Santa with your event cosmetic on" } }, { { false, "Get the Christmas Mittens or Pajamas in a trade, then equip them under Accessories", done = festive }, { 2, "Talk to Santa with it on" } } },
			spots = { villageWater, santa } },
		{ id = "Fischmas26_06_Spirit2", name = "Fischmas Spirit II",
			todo = { "Sugar or Molasses Cookies, any mix", "Big Peppermint Mocha", "Presents, any kind" },
			fish = { "Sugar Cookie", "Molasses Cookie", "Peppermint Mocha" },
			how = {
				"Buy the Cookie Caster first, 500 Peppermints. Cookies bite twice as often on it, and step 7 needs a Fischmas rod.",
				"Fish cookies in clear weather with Gingerbread Grub. Your Clearcast Totem clears the sky.",
				"Fish the Mocha on a rainy night until one says Big.",
				"The 3 presents from step 3 count. More cost 20 Peppermints each in the Factory.",
				"The cookie bait also brings Ginger Snapper and Cinnamon Cod. Keep 3 of each for step 12.",
			},
			go = { { { 1, "Buy the Cookie Caster", buy = 500 }, { 3, "Catch the cookies here", have = cookies }, { 5, "Bring Santa the cookies" } }, { { 3, "Catch a Big Peppermint Mocha, then bring it to Santa" } }, { { 4, "Buy presents", have = presents, cost = 20 }, { 5, "Bring Santa the presents" } } },
			spots = { { "Cookie Caster, 500 Peppermints", V(17367.5, 139.4, -14310.5) }, baits, villageWater, { "Holiday Present, 20 Peppermints", V(17328.7, 146.3, -14762.3) }, santa } },
		{ id = "Fischmas26_07_Spirit3", name = "Fischmas Spirit III", cost = 2500,
			todo = { "Hang Oarfishnaments on the tree", "Show Santa a Fischmas rod", "Holiday Relic, to show" },
			fish = { "Oarfishnament" },
			how = {
				"Catch 10 Oarfishnaments with Mistletoe Cluster on a windy night. Hang them at the big tree.",
				"Hold the Cookie Caster when you talk to Santa.",
				"Buy the Holiday Relic for 2,000 Peppermints. Fishing one up is a 0.2% roll per catch.",
				"This opens the train to Tinsel Timberlands.",
			},
			go = { { { 2, "Catch the Oarfishnaments here", have = { "Oarfishnament" } }, { 3, "Hang an Oarfishnament here" } }, { { 6, "Hold the Cookie Caster, then talk to Santa" } }, { { 4, "Buy the Holiday Relic", have = { "Holiday Relic" }, cost = 2000 }, { 6, "Show Santa the Holiday Relic" } } },
			spots = { baits, villageWater, { "Next spot on the tree", V(17488, 150, -14238), step = "PlaceOarfishnament" }, { "Holiday Relic, 2,000 Peppermints", V(17289, 140, -14253.5) }, merchant, santa } },
		{ id = "Fischmas26_08_Spirit4", name = "Fischmas Spirit IV", cost = 5000,
			todo = { "Catch any fish in Tinsel Timberlands", "Give 3 villagers a present", "Ribboned Relic, to show" },
			how = {
				"Any fish counts. Stand at the water, turn on Auto cast and let 50 catches run.",
				"Bring 3 Holiday Presents for the villagers, 20 Peppermints each. All three live in Snowfall Village.",
				"Buy the Ribboned Relic in Tinsel Timberlands for 5,000 Peppermints. Fishing one up is a 0.05% roll per catch.",
			},
			go = { { { timberWater, "Cast into any water here until 50 are done" } }, { { { "Holiday Present, 20 Peppermints", V(17328.7, 146.3, -14762.3) }, "Buy presents", have = presents, cost = 20 }, { 2, "Give a present", turn = { 2, 3, 4 } } }, { { 1, "Buy the Ribboned Relic", have = { "Ribboned Relic" }, cost = 5000 }, { 6, "Show Santa the Ribboned Relic" } } },
			spots = { { "Ribboned Relic, 5,000 Peppermints", V(14625.7, 147.6, -15968.8) }, { "Northern Librarian", V(17409, 144.7, -14267) }, { "Northern Toymaker", V(17384.6, 145.6, -14174) }, { "Northern Baker", V(17410, 142.6, -14328) }, merchant, santa } },
		{ id = "Fischmas26_09_Spirit5", name = "Fischmas Spirit V", cost = 10000,
			todo = { "Northstar Shark, to show", "Different Shiny event fish", "Help in an Ornament Rush", "Northstar Relic, to show" },
			fish = { "Northstar Shark", "Peppermint Perch", "Mistletoe Mullet", "Christmas Tree Trout" },
			how = {
				"The slowest step. Work on all four parts together.",
				"Shark: Northstar Bait on a clear day. It weighs 14,000 kg or more. Rod Of The Depths holds 30,000 kg, Cookie Caster holds 200.",
				"Shiny: the common fish listed here bite the most, so they fill the 10 fastest.",
				"Ornament Rush: a 1% roll each minute per server, 2% after a shark. Talk to Santa when he lands, then fish an ornament from the marked pools. Join another server if yours stays quiet.",
				"Relic: 10,000 Peppermints at the top of the big tree. A rush gift holds one 1% of the time.",
			},
			go = { { { 2, "Catch a Northstar Shark here", have = { "Northstar Shark" } }, { 4, "Show Santa the Northstar Shark" } }, { { 2, "Catch 10 different Shiny event fish, then show Santa" } }, { { false, "Wait for an Ornament Rush, then talk to Santa when he lands" } }, { { 1, "Buy the Northstar Relic", have = { "Northstar Relic" }, cost = 10000 }, { 4, "Show Santa the Northstar Relic" } } },
			spots = { { "Northstar Relic, 10,000 Peppermints", V(17508, 345, -14198) }, villageWater, merchant, santa } },
		{ id = "Fischmas26_10_Chute", name = "Down the Gift Chute",
			todo = { "Jump down the Gift Chute", "Catch the Krampus Kraken", "Follow the conveyor out" },
			fish = { "Krampus Kraken" },
			how = {
				"Before you jump: Endless air on, Rod Of The Depths in hand, Northstar Bait on. The Kraken weighs 18,000 kg or more.",
				"The room floods for 2 minutes. Stand on the boxes on the conveyor and cast from there.",
				"The water freezes once you land it. Walk out along the conveyor. You get 1,000 Peppermints, keep them for step 12.",
			},
			go = { { { 1, "Jump in. Endless air on, strong rod in hand" } }, { { false, "Stand on the conveyor boxes and catch the Krampus Kraken" } }, { { false, "Follow the conveyor out" } } },
			spots = { { "Gift Chute", V(17336.4, 150.5, -14811.6) } } },
		{ id = "Fischmas26_11_Delivery", name = "Special Delivery",
			todo = { "Question the Cargo Elf", "Ask Santa about his sleigh" },
			how = { "The tunnel from the chute ends at the train. The Cargo Elf stands there.", "Then talk to Santa. His sleigh shrinks you and flies you to Gingerbread Town." },
			go = { { { 1, "Talk to the Cargo Elf at the end of the tunnel" } }, { { 2, "Ask Santa about his sleigh" } } },
			spots = { { "Cargo Elf", nil, npc = "Cargo Elf" }, santa } },
		{ id = "Fischmas26_12_Gingerbread", name = "A Small Problem", cost = 1000,
			todo = { "Ask 3 people in town", "Pay the Gingerbread Man in Peppermints", "Ginger Snapper", "Cinnamon Cod" },
			fish = { "Ginger Snapper", "Cinnamon Cod" },
			how = {
				"Talk to 3 people in town. Mayor Molasses, Sid and Ivan stand close together.",
				"Give 1,000 Peppermints and the fish to the Gingerbread Man, not to Santa.",
				"Both fish bite in the water around town on Gingerbread Grub.",
			},
			go = { { { 1, "Talk to people in town", turn = { 1, 2, 3 } } }, { { 4, "Pay 1,000 Peppermints", cost = 1000 } }, { { townWater, "Catch Ginger Snappers here", have = { "Ginger Snapper" } }, { 4, "Hand over the Ginger Snappers" } }, { { townWater, "Catch Cinnamon Cods here", have = { "Cinnamon Cod" } }, { 4, "Hand over the Cinnamon Cods" } } },
			spots = { { "Mayor Molasses", V(14607.5, 150, -14100) }, { "Snickerdoodle Sid", V(14629.5, 149.6, -14120) }, { "Icing Ivan", V(14563, 149.8, -14170) }, gingerman } },
		{ id = "Fischmas26_12b_Rescue", name = "Some Assembly Required",
			todo = { "Open the large red present", "Get Elf Hats from the Station Elf", "Ride the train to the North Pole" },
			how = { "Open the present on the Gingerbread House porch, talk to the Station Elf, then ride with Sprocket beside the elf." },
			go = { { { 1, "Open the present on the porch" } }, { { 2, "Get the Elf Hats" } }, { { 3, "Ride to the North Pole" } } },
			spots = { { "Large red present", V(14569.3, 157.8, -14120.2) }, { "Station Elf", V(14765, 153, -14032) }, { "Sprocket, Gingerbread train", V(14767, 153, -14056) }, santa } },
		{ id = "Fischmas26_13_Workshop", name = "Saving Fischmas",
			todo = { "Gather workshop materials", "Deliver presents down chimneys" },
			how = {
				"The 6 materials lie around the Abandoned Workshop beside the Factory.",
				"Infinite jump gets you onto the 8 roofs in Snowfall Village.",
				"You land inside each house. Eat the milk and cookies by the fireplace before you leave. That is step 15.",
				"You get the Northstar Ticket for the train to the castle.",
			},
			go = { { { 1, "Pick up the material" } }, { { 2, "Climb the roof and use the chimney" } } },
			spots = { { "Nearest material", V(17336, 150, -14717), step = "WorkshopMaterial" }, { "Nearest chimney", V(17439, 167.6, -14174.4), step = "Chimney" }, santa } },
		{ id = "Fischmas26_Milk", name = "Tradition, for the Milk Rod",
			todo = { "Eat milk and cookies in the houses" },
			how = {
				"Do this together with step 14, one plate in each house.",
				"The Milk Rod has no weight limit and adds 30% progress on every catch. Use it for the serpent.",
			},
			go = { { { 1, "Eat the milk and cookies" } } },
			spots = { { "Nearest plate", V(17415.6, 141.8, -14197.8), step = "MilkAndCookies" } } },
		{ id = "Fischmas26_14_Serpent", name = "Chasing the Hollyfrost Serpent",
			todo = { "Reel it in at Northstar Castle", "Follow the presents in Winter Village", "Hollyfrost Serpent, to show" },
			fish = { "Hollyfrost Serpent" },
			how = {
				"Hold the Milk Rod for both fights. Guides say the last bite needs a Fischmas rod. The serpent weighs 5,500 kg or more, too much for the Cookie Caster.",
				"Take the train to Northstar Castle and use the serpent prompt at the water.",
				"Then go to Winter Village, follow the presents to the water and catch it there.",
				"Show it to Santa. You get Santa's Wishkeeper and 5,000 Peppermints.",
			},
			go = { { { 1, "Hold the Milk Rod, then use the prompt" } }, { { 2, "Follow the presents to the water" } }, { { 3, "Show Santa the serpent" } } },
			spots = { { "Serpent at Northstar Castle", V(14948.4, 167.5, -23632.6) }, { "Present trail, Winter Village", V(23050, -18.8, -24072) }, santa } },
		{ id = "Fischmas26_Legacy1", name = "Get the Wish Ticket",
			todo = { "Enter the old workshop in Winter Village" },
			how = {
				"Click the workshop below, then walk inside. The ticket lands in your bag.",
				"Favorite it. Keep it in your bag, since a ticket in storage does not count.",
				"Use the Santa's Letter button while his wish is open. Send your normal wish first. The second letter uses the ticket.",
				"Letters are final. The game warns you when a rod needs a higher level than yours.",
			},
			go = { { { 1, "Walk inside to get the ticket" } } },
			spots = { { "Old workshop, Winter Village", V(22712, 3, -23825) } } },
	}

	local tab = ui:Tab("Events")
	local top = tab:Section("Fischmas, Santa's quests to the Wish Ticket")
	local wishInfo = top:Info({ name = "Santa's Wish", value = "" })
	local doneInfo = top:Info({ name = "Steps done", value = "" })
	local mintInfo = top:Info({ name = "Peppermints, have and need", value = "" })
	local E = { steps = STEPS, tab = tab, arrow = { color = Color3.fromRGB(255, 120, 122) } }
	A.events = E
	E.sideLink = tab:Section("The fastest Peppermints"):Picks({ max = 1, empty = "", callback = function()
		if A.sides then ui:Select(A.sides.tab) end
	end })
	local lead = tab:Section("Go here now")
	local leadText = lead:Notes({ max = 1 })
	lead:Button({ name = "Take me there", desc = "Teleports you, or to the closest train", text = "Go", callback = function() task.spawn(E.take) end })
	lead:Button({ name = "Ping it", desc = "Shows and sounds the spot again", text = "Ping", callback = function() E.ping() end })
	A.controls.eventGuide = lead:Toggle({ name = "Guide me", desc = "Arrow, light beam and highlight on your next objective", value = cfg.eventGuide, callback = bind("eventGuide") })
	A.controls.eventPing = lead:Toggle({ name = "Ping sound", desc = "Plays when your objective changes", value = cfg.eventPing, callback = bind("eventPing") })
	do
		local ok, e = pcall(A.buildAlarm, tab)
		if not ok then log("rush alarm did not load", e) end
	end
	local pick, refresh -- nil follows your current step
	local focus -- objective you clicked in your current step
	local todoSection = tab:Section("To do")
	local now = todoSection:Action({ text = "My step", callback = function()
		pick = nil
		refresh()
	end })
	local todo = todoSection:Picks({ max = 4, empty = "", callback = function(n)
		if E.shown ~= E.current() then return notify("The guide follows your current step") end
		focus = { step = E.shown, n = n }
		E.aim(nil)
		refresh()
	end })
	local how = tab:Section("Easiest way"):Notes({ max = 6 })
	local places = tab:Section("Places, click one to teleport or get an arrow")
	local spotPicks
	local fishSection = tab:Section("Fish for this step, click one for its card")
	local fishPicks = fishSection:Picks({ max = 4, empty = "No fish needed", callback = function(name)
		A.pickFish(name)
		for _, t in ui.tabs do
			if t.name == "Bestiary" then ui:Select(t) end
		end
	end })
	local stepPicks = tab:Section("All steps, click one"):Picks({ max = #STEPS, empty = "", callback = function(i)
		pick = i
		tab.page.CanvasPosition = Vector2.zero
		refresh()
	end })
	tab:Section("Peppermints"):Notes({ max = 5 }):Set({
		"Side quests first. They pay up to 1,000 each for fish the merchant buys for 1 to 5. Do not sell those fish before.",
		"The Merry Merchant buys Fischmas fish only. 500 C$ of value gives about 1 Peppermint. In a test, fishing gave 6 to 15 a minute and harpooning about 7.",
		"In a Northstar Borealis use the rod instead. It gives 10 times the luck and mutations worth up to 10 times more.",
		"Relics are the big cost, 17,000 of the total. A relic you fish up or get from a rush saves its price.",
		"From Dec 26, 23:00 UTC, shops cost 10% less and sales pay 10% more for 36 hours.",
	})

	local GREEN, GOLD = Color3.fromRGB(80, 255, 130), Color3.fromRGB(255, 214, 90)

	local function state(i)
		local id = STEPS[i].id
		if Quests:IsRewardCollected(player, id) then return "done" end
		return Quests:GetQuestInstance(player, id) ~= nil and "now" or "locked"
	end
	E.state = state
	-- Your step is the first open one. With none open it is the first one left.
	local function current()
		local left
		for i in STEPS do
			local s = state(i)
			if s == "now" then return i end
			if s ~= "done" then left = left or i end
		end
		return left or #STEPS
	end
	E.current = current

	local function place(s)
		local root = rootOf(player)
		if s.step and root then
			local best, gap
			for _, x in CollectionService:GetTagged("Fischmas26StoryPrompt") do
				if x:GetAttribute("Step") == s.step and x:GetAttribute("Fischmas26Used") ~= true and x:IsA("PVInstance") and x:IsDescendantOf(workspace) then
					local prompt = x:FindFirstChildWhichIsA("ProximityPrompt", true)
					local p = x:GetPivot().Position
					local d = (p - root.Position).Magnitude + (prompt and prompt.Enabled and 0 or 100000)
					if not gap or d < gap then best, gap = p, d end
				end
			end
			if best then return best end
		elseif s.npc then
			for _, x in workspace.world.npcs:GetDescendants() do
				if x.Name == s.npc and x:IsA("Model") then return x:GetPivot().Position end
			end
		end
		return s[2]
	end
	E.place = place

	local function mints()
		local s = workspace:FindFirstChild("PlayerStats")
		for _, name in { player.Name, "T", player.Name, "LocalCurrencies", "Peppermints" } do s = s and s:FindFirstChild(name) end
		return s and s.Value or 0
	end

	-- Your count and the goal for one objective.
	local function progress(i, n)
		local id, st = STEPS[i].id, state(i)
		local o = QuestList[id] and QuestList[id].List[n]
		local goal = o and tonumber(o[2]) or 1
		if st == "done" then return goal, goal end
		if st == "locked" then return 0, goal end
		local ok, got = pcall(function() return Quests:GetObjectiveValue(player, id, n) end)
		local fine, open = pcall(function() return Quests:GetActiveObjectives(player, id) end)
		if fine and type(open) == "table" and not table.find(open, n) then return goal, goal end
		return ok and tonumber(got) or 0, goal
	end

	local function holding(names)
		local n = 0
		for _, item in Inventory:TryIndex({ "Inventory" }) or {} do
			if table.find(names, item.name) then n += item.sub and item.sub.Stack or 1 end
		end
		return n
	end

	-- Event areas, each with its own train stop. Anything else counts as the open sea.
	local AREAS = {
		{ "North Pole", V(17231, 0, -14361), 1100 }, { "Gingerbread Town", V(14600, 0, -14100), 900, V(14767, 153, -14056) },
		{ "Tinsel Timberlands", V(14620, 0, -16000), 900, V(14621.8, 153, -16107) }, { "Northstar Castle", V(15400, 0, -23800), 1300, V(15972, 161, -24025) },
		{ "Winter Village", V(22800, 0, -23950), 900, V(22888, 2.6, -24031) },
	}
	local function areaOf(p)
		for _, a in AREAS do
			if (p * V(1, 0, 1) - a[2]).Magnitude < a[3] then return a[1], a end
		end
		return "Moosewood"
	end
	E.areaOf = areaOf
	-- The conductor of an area, and his model once it has loaded.
	local function train(name, a)
		local node = workspace.world.map.Fischmas3["Northstar Express Nodes"]:FindFirstChild(name)
		local m = node and node:FindFirstChild("Sprocket")
		if m then return m:GetPivot().Position, m end
		return a and a[4] or not a and sprocket[2] or nil
	end

	local function aim(s)
		E.target = s
	end
	E.aim = aim

	-- The next stop on your current step.
	local function spotOf(step, h, k) return type(h[1]) == "number" and step.spots[k or h[1]] or h[1] or nil end
	local function nextStop(i)
		i = i or current()
		local step, n = STEPS[i], nil
		if focus and focus.step ~= i then focus = nil end
		for k = 0, #step.todo do
			local at = k == 0 and (focus and focus.n) or k
			if at > 0 then
				local v, goal = progress(i, at)
				if v < goal then n = at break end
			end
		end
		if not n then
			local last = step.go[#step.go]
			last = spotOf(step, last[#last])
			return last, "Finish the step here", i, 0
		end
		local v, goal = progress(i, n)
		for k, h in step.go[n] do
			local s = spotOf(step, h, h.turn and h.turn[math.min(v + 1, #h.turn)])
			local wants = h.done and not h.done() or h.buy and not cfg.eventBuys[s[1]] or h.have and holding(h.have) < goal - v or k == #step.go[n]
			if wants then
				local price = h.buy or h.cost
				if price and mints() < price then
					local side = A.sides and A.sides.next()
					if side then return side.spot, side.say, i, n end
					return merchant, string.format("You need %s Peppermints. Sell fish here", commas(price)), i, n
				end
				return s, h[2], i, n
			end
		end
		return nil
	end

	E.nextStop = nextStop

	-- Where you go right now. A stop in another area turns into the train that leads there.
	local function lookup()
		local root = rootOf(player)
		if not root then return nil end
		local s, say, i, n = E.target, nil, nil, 0
		if s then say = "You picked this place" else
			if not cfg.eventGuide or cfg.questGuide then return nil end
			s, say, i, n = nextStop()
		end
		local g = { spot = s, say = say, manual = E.target ~= nil, key = tostring(i) .. "/" .. n .. "/" .. tostring(s and s[1]) .. "/" .. tostring(say) }
		if not s then return g end
		g.name = s[1]
		local p = place(s)
		g.final = p
		local here, a = areaOf(root.Position)
		if here == "North Pole" and root.Position.Y < -200 then
			g.say = "Follow the conveyor out first"
			return g
		end
		local there = s.area or p and areaOf(p)
		if there and there ~= here then
			g.pos, g.model = train(here, a)
			g.name = "Sprocket, " .. here .. " train"
			g.say = "Talk to Sprocket, ride to " .. (there == "North Pole" and "the " or "") .. there
			g.ride = there
			g.key ..= "/" .. here
			return g
		end
		g.pos = p
		return g
	end
	E.lookup = lookup

	-- The thing to light up at a stop.
	local function modelAt(s, p)
		if s.front then
			for _, m in workspace.world.map.Fischmas3.Factory:GetChildren() do
				if m:IsA("Model") and (m:GetPivot().Position - V(17336.5, 160.3, -14715)).Magnitude < 40 then
					local at, size = m:GetBoundingBox()
					if size.X > 50 and size.X < 60 and (at.Position - V(17336.5, 160.3, -14715)).Magnitude < 6 then return m end
				end
			end
			return nil
		end
		if s.wide then return nil end
		if s.step then
			for _, x in CollectionService:GetTagged("Fischmas26StoryPrompt") do
				if x:GetAttribute("Step") == s.step and x:IsA("PVInstance") and (x:GetPivot().Position - p).Magnitude < 1 then return x end
			end
			return nil
		end
		local best, gap = nil, 9
		for _, list in { workspace.world.npcs:GetDescendants(), workspace.world.interactables.FischmasInteractables:GetChildren() } do
			for _, m in list do
				if m:IsA("Model") then
					local d = (m:GetPivot().Position - p).Magnitude
					if d < gap then best, gap = m, d end
				end
			end
		end
		return best
	end

	E.thing = modelAt

	local function buildMarks()
		buildBest(E.arrow)
		local t = E.arrow
		t.glow.FillTransparency = 0.6
		t.label.Size, t.label.AnchorPoint, t.label.TextWrapped = UDim2.fromOffset(300, 74), Vector2.new(0.5, 0.74), true
		t.label.TextYAlignment = Enum.TextYAlignment.Bottom
		local beam = Instance.new("CylinderHandleAdornment")
		beam.Adornee, beam.AlwaysOnTop, beam.ZIndex, beam.Height = workspace.Terrain, true, 0, 400
		beam.Color3, beam.Transparency, beam.Visible = t.color, 0.55, false
		beam.Parent = t.gui
		E.beam = beam
		E.rings = {}
		for n = 1, 3 do
			local ring = Instance.new("Frame")
			ring.BackgroundTransparency, ring.AnchorPoint, ring.Visible = 1, Vector2.new(0.5, 0.5), false
			local line, round = Instance.new("UIStroke"), Instance.new("UICorner")
			line.Color, line.Thickness, line.Parent = t.color, 4, ring
			round.CornerRadius, round.Parent = UDim.new(1, 0), ring
			ring.Parent = t.gui
			E.rings[n] = { frame = ring, line = line }
		end
		local sound = Instance.new("Sound")
		sound.SoundId, sound.Volume, sound.Parent = "rbxasset://sounds/electronicpingshort.wav", 0.6, t.gui
		E.sound = sound
	end

	function E.ping(quiet)
		wake()
		local g = E.now
		if not g then return notify(cfg.eventGuide and "Nothing to ping yet" or "Turn on Guide me first") end
		if g.pos then E.pingAt = os.clock() end
		if E.sound and not (quiet and not cfg.eventPing) then game:GetService("SoundService"):PlayLocalSound(E.sound) end
		notify(g.name or g.say)
	end

	function E.take()
		local g, root = E.now, rootOf(player)
		if not g or not root then return notify("No objective to go to") end
		local to, name = g.pos, g.name
		-- An open area needs no train once you reached its step.
		if g.ride and g.final and not guarded(g.final) and state(current()) == "now" then to, name = g.final, g.spot[1] end
		if not to then return notify(g.say or "No spot for this one") end
		if guarded(root.Position) and not A.within(root.Position, to) then return notify("The game guards this area. Follow the arrow") end
		if A.barred(to) then return notify("The game guards that area. Follow the arrow") end
		if (root.Position - to).Magnitude < 25 then return E.ping() end
		return A.toPoint(to, name)
	end
	local function hideMarks()
		E.arrow.best = nil
		hideBest(E.arrow)
		if E.beam then E.beam.Visible = false end
	end

	local lastMints
	local function drawArrow()
		local root = rootOf(player)
		-- Peppermints that drop beside a shop mean you bought its item.
		local m = mints()
		if root and lastMints and m < lastMints then
			for _, step in STEPS do
				for _, stops in step.go do
					for _, h in stops do
						local s = h.buy and step.spots[h[1]]
						if s and lastMints - m >= h.buy * 0.85 and (root.Position - s[2]).Magnitude < 40 then
							cfg.eventBuys[s[1]] = true
							save()
						end
					end
				end
			end
		end
		lastMints = m

		if not E.arrow.gui then buildMarks() end
		local g = lookup()
		E.now = g
		if not g then
			E.key = nil
			return hideMarks()
		end
		local p, s = g.pos, g.spot
		local gap = p and (root.Position - p).Magnitude
		g.gap = gap
		if g.manual and gap and gap < 9 and not s.step and not g.ride then
			notify("You are at " .. g.name)
			return aim(nil)
		end
		if E.key ~= g.key then
			E.key, E.model, E.modelAt = g.key, nil, 0
			E.ping(true)
		end
		if p and not g.ride and s.wide and gap < s.wide then return hideMarks() end
		-- A stop without a place shows its text at the top of the screen.
		E.arrow.arrow.Visible = p ~= nil
		if not p then
			hideMarks()
			E.arrow.label.Text = g.say or ""
			E.arrow.label.Position = UDim2.new(0.5, 0, 0, 120)
			E.arrow.gui.Enabled = true
			return
		end
		if g.model then
			E.model = g.model
		elseif not E.model or not E.model.Parent or s.step then
			if s.step or os.clock() - E.modelAt > 2 then E.model, E.modelAt = not g.ride and gap < 900 and modelAt(s, p) or nil, os.clock() end
		end
		local t = E.arrow
		t.best = { box = { Position = p, Size = V(0, 5, 0), Parent = workspace } }
		t.label.Text = string.format("%s\n%s\n%s studs", g.name, g.say or "", commas(gap))
		t.glow.Adornee = E.model
		t.glow.Enabled, t.gui.Enabled = E.model ~= nil, true
		E.beam.CFrame = CFrame.new(p + V(0, 200, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
		E.beam.Radius = math.clamp(gap / 250, 0.5, 12)
		E.beam.Visible = gap > 20
	end

	-- Real trips only between areas the game leaves open. The rest get an arrow.
	function E.go(i, n)
		local s = STEPS[i].spots[n]
		if E.target == s then return aim(nil) end
		local p, root = place(s), rootOf(player)
		if not p then return notify("Not loaded yet. Get closer first") end
		if not root then return notify("Wait until you respawn") end
		local stuck = guarded(root.Position) and not A.within(root.Position, p)
		if A.barred(p) then
			aim(s)
			return notify("Arrow on. The game guards that area, so take the train or Snowglobe")
		end
		if (root.Position - p).Magnitude < 60 or stuck then
			aim(s)
			return notify(stuck and "Arrow on. Leave this guarded area by train first" or "Arrow on, you are close")
		end
		if s ~= sprocket and s[1] ~= "Tom Elf, daily calendar" and state(i) == "locked" then return notify("Reach step " .. i .. " first") end
		aim(nil)
		return A.toPoint(p, s[1])
	end

	spotPicks = places:Picks({ max = 6, empty = "", callback = function(n) task.spawn(E.go, E.shown, n) end })

	local function span(t)
		t = math.max(0, math.floor(t))
		if t >= 86400 then return string.format("%dd %dh", t // 86400, t % 86400 // 3600) end
		return string.format("%dh %dm", t // 3600, t % 3600 // 60)
	end
	function refresh()
		local at = current()
		local i = pick or at
		E.shown = i
		local step, t = STEPS[i], workspace:GetServerTimeNow()
		local wish = Event:GetSantaWishState()
		wishInfo:Set(wish == "Open" and "Open, " .. span(Event.SantaWishExpiresAt.UnixTimestamp - t) .. " left" or t < Event.SantaWishStartsAt.UnixTimestamp and "Opens in " .. span(Event.SantaWishStartsAt.UnixTimestamp - t) or "Closed")
		local rows, done, need = {}, 0, 0
		for n, s in STEPS do
			local st = state(n)
			if st == "done" then done += 1 else need += s.cost or 0 end
			rows[n] = { value = n, left = n .. ". " .. s.name, right = st == "done" and "Done" or n == at and "Your step" or st == "now" and "Open" or "", color = st == "done" and GREEN or (st == "now" or n == at) and GOLD or nil, on = n == i }
		end
		stepPicks:Set(rows)
		now:Set(pick ~= nil and pick ~= at)
		doneInfo:Set(string.format("%d of %d", done, #STEPS))
		mintInfo:Set(commas(mints()) .. " of " .. commas(need))

		local title = string.format("Step %d, %s", i, step.name)
		if todoSection.head.Text ~= title then todoSection.head.Text = title end
		local list = {}
		for n, words in step.todo do
			local v, goal = progress(i, n)
			list[n] = { value = n, left = words, right = v >= goal and "Done" or string.format("%s of %s", commas(v), commas(goal)), color = v >= goal and GREEN or GOLD, on = focus ~= nil and focus.step == i and focus.n == n }
		end
		todo:Set(list)
		how:Set(step.how)
		local g = E.now
		leadText:Set({ g and (g.name and g.name .. ". " or "") .. (g.say or "") .. (g.gap and ". " .. commas(g.gap) .. " studs away." or ".") or cfg.questGuide and "Paused while the guide in Quests is on." or "Turn on Guide me to see your next stop." })

		local root = rootOf(player)
		local spots = {}
		for n, s in step.spots do
			local p = place(s)
			local gap = p and root and (root.Position - p).Magnitude
			spots[n] = { value = n, left = s[1], on = E.target == s, color = E.target == s and E.arrow.color or nil,
				right = not p and "Not loaded" or E.target == s and "Arrow on" or (A.barred(p) or gap and gap < 60) and "Arrow" or "Teleport" }
		end
		spotPicks:Set(spots)

		local sky, cycle = RS.world.weather.Value, RS.world.cycle.Value
		local fishes = {}
		for n, name in step.fish or {} do
			local f = FishLib[name]
			if f then
				local w = f.Weather and f.Weather[1]
				local when = f.FavouriteTime
				local good = (not w or w == "None" or w == sky) and (not when or when == cycle)
				local bait = f.FavouriteBait
				table.insert(fishes, { value = name, left = name .. (bait and ", " .. bait or ""), color = good and GREEN or nil,
					right = good and "Good now" or (w and w ~= "None" and w or "Any sky") .. (when and ", " .. when:lower() or "") })
			end
		end
		fishPicks:Set(fishes)
	end
	E.refresh = refresh
	function E.pick(i)
		pick = i
		refresh()
	end

	table.insert(conns, RunService.RenderStepped:Connect(function()
		local t = E.arrow
		if not t.best or not t.gui or not t.gui.Enabled then
			for _, r in E.rings or {} do
				if r.frame.Visible then r.frame.Visible = false end
			end
			return
		end
		wake()
		aimArrow(t)
		local at, wide = t.label.Position, workspace.CurrentCamera.ViewportSize.X
		t.label.Position = UDim2.fromOffset(math.clamp(at.X.Offset, 156, wide - 156), at.Y.Offset)
		-- Three rings spread from the arrow after a ping.
		local age = os.clock() - (E.pingAt or -10)
		for n, r in E.rings do
			local x = (age - (n - 1) * 0.35) / 0.9
			r.frame.Visible = x > 0 and x < 1
			if r.frame.Visible then
				r.frame.Position, r.frame.Size = t.arrow.Position, UDim2.fromOffset(40 + 160 * x, 40 + 160 * x)
				r.line.Transparency = x
			end
		end
	end))
	task.spawn(function()
		while A.alive do
			wake()
			local ok, e = pcall(function()
				drawArrow()
				if ui.window.Visible and ui.current == tab then refresh() end
			end)
			if not ok and E.err ~= e then
				E.err = e
				log("events tab error", e)
			end
			task.wait(0.5)
		end
	end)
	local ok, e = pcall(A.buildSides, E)
	if not ok then log("side quests did not load", e) end
	function A.stopEvents()
		E.arrow.best = nil
		if E.arrow.gui then E.arrow.gui:Destroy() end
	end
end
A.buildEvents()

---------------------------------------------------------------- quests

-- Arrow, light beam, highlight and ping rings for one spot.
function A.marker(color)
	local t = { color = color }
	buildBest(t)
	t.glow.FillTransparency = 0.6
	t.label.Size, t.label.AnchorPoint, t.label.TextWrapped = UDim2.fromOffset(300, 74), Vector2.new(0.5, 0.74), true
	t.label.TextYAlignment = Enum.TextYAlignment.Bottom
	local beam = Instance.new("CylinderHandleAdornment")
	beam.Adornee, beam.AlwaysOnTop, beam.ZIndex, beam.Height = workspace.Terrain, true, 0, 400
	beam.Color3, beam.Transparency, beam.Visible = color, 0.55, false
	beam.Parent = t.gui
	local rings = {}
	for n = 1, 3 do
		local ring, line, round = Instance.new("Frame"), Instance.new("UIStroke"), Instance.new("UICorner")
		ring.BackgroundTransparency, ring.AnchorPoint, ring.Visible = 1, Vector2.new(0.5, 0.5), false
		line.Color, line.Thickness, line.Parent = color, 4, ring
		round.CornerRadius, round.Parent = UDim.new(1, 0), ring
		ring.Parent = t.gui
		rings[n] = { frame = ring, line = line }
	end
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.Parent = "rbxasset://sounds/electronicpingshort.wav", 0.6, t.gui

	function t.Show(p, words, model, gap)
		t.best = { box = { Position = p, Size = Vector3.new(0, 5, 0), Parent = workspace } }
		t.label.Text = words
		t.glow.Adornee = model
		t.glow.Enabled, t.gui.Enabled = model ~= nil, true
		beam.CFrame = CFrame.new(p + Vector3.new(0, 200, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
		beam.Radius = math.clamp(gap / 250, 0.5, 12)
		beam.Visible = gap > 60
	end
	function t.Hide()
		t.best = nil
		hideBest(t)
		beam.Visible = false
	end
	function t.Ping(loud)
		t.pingAt = os.clock()
		if loud then game:GetService("SoundService"):PlayLocalSound(sound) end
	end
	table.insert(conns, RunService.RenderStepped:Connect(function()
		if not t.best or not t.gui.Enabled then
			for _, r in rings do
				if r.frame.Visible then r.frame.Visible = false end
			end
			return
		end
		wake()
		aimArrow(t)
		local at, wide = t.label.Position, workspace.CurrentCamera.ViewportSize.X
		t.label.Position = UDim2.fromOffset(math.clamp(at.X.Offset, 156, wide - 156), at.Y.Offset)
		local age = os.clock() - (t.pingAt or -10)
		for n, r in rings do
			local x = (age - (n - 1) * 0.35) / 0.9
			r.frame.Visible = x > 0 and x < 1
			if r.frame.Visible then
				r.frame.Position, r.frame.Size = t.arrow.Position, UDim2.fromOffset(40 + 160 * x, 40 + 160 * x)
				r.line.Transparency = x
			end
		end
	end))
	return t
end

-- The Trident Striker ritual. Every step reads its progress from the game.
function A.buildQuests()
	local V = Vector3.new
	local GUN, RELIC, AREA, PRICE = "Trident Striker", "Enchant Relic", "Desolate Deep", 175000
	local GREEN, GOLD = Color3.fromRGB(80, 255, 130), Color3.fromRGB(255, 214, 90)
	local Q = { lit = {}, steady = {}, offered = {}, was = {}, off = {} }
	A.quest = Q

	local merlin = { "Merlin, sells Enchant Relics", V(-949.9, 222.3, -990.9) }
	local gunShop = { "Harpoon guns, Roslit Bay", V(-1479, 133, 791) }
	local cageShop = { "Crab cages, Desolate Deep", V(-1647.6, -214.5, -2841) }
	local strongShop = { "Reinforced Crab Cages, Boreal Pines", V(21906.7, 135.1, 4159.2) }
	local crates = { "Bait Crates, Roslit Bay", V(-1467.6, 131.6, 670.2) }
	local STOCK = 20
	local room = { "Ritual room", V(-1478, -226, -2345) }
	local pit = { "Desolate Deep water", V(-1560.6, -239.5, -2825.1), cave = AREA }
	local striker = { "Trident Striker, in the vault", V(-1765, -400, -2162.7), vault = true }
	-- Carvings by the game's own number: where it is, and open ground with a clear shot at it.
	local CARVINGS = {
		{ V(-1515.9, -219.2, -2340.6), V(-1510, -226, -2330) },
		{ V(-1510.8, -195.1, -2296.8), V(-1511, -211, -2292.5) },
		{ V(-1513.8, -199.7, -2375.6), V(-1515, -217, -2375) },
		{ V(-1460.6, -226, -2363.9), V(-1470, -226, -2355) },
		{ V(-1438.4, -205.5, -2324.9), V(-1445, -215, -2315) },
	}
	local SPOT = {}
	for n, c in CARVINGS do SPOT[n] = { "Carving " .. n, c[1], stand = c[2], carving = n } end
	-- Only the three middle pedestals take a relic. Listed from left to right.
	local PEDESTALS = { { "4", V(-1485.1, -224.9, -2329) }, { "1", V(-1477.1, -224.9, -2329.6) }, { "2", V(-1469.1, -224.9, -2328.3) } }

	local STEPS = {
		{ name = "Get your gear", spots = { gunShop, merlin }, how = {
			"Any harpoon gun works for the ritual. The Steady Harpoon Gun costs 9,000 C$ in Roslit Bay.",
			"You need 3 Enchant Relics. Merlin on Sunstone Island sells them, from level 30.",
			"Keep 175,000 C$ for the Trident Striker. Relics you buy come on top.",
		} },
		{ name = "Finish the Desolate Deep bestiary", spots = { strongShop, crates, pit, cageShop }, how = {
			"The pedestals refuse your relics until you found every fish here. Brine Pool fish do not count.",
			"Click a missing fish below for its card.",
			"A Sea Mine weighs at least 200 kg. The normal Crab Cage holds 100 kg, so it never gives one.",
			"Use Reinforced Crab Cages, 1,000 C$ each. Equip Magnet bait before you place them. That gives about 1 in 10 per cage.",
			"Magnets come out of Bait Crates, 120 C$ each. The arrow comes back when a cage is ready to claim.",
		} },
		{ name = "Enter the ritual room", spots = { room }, how = {
			"Click Take me there. It teleports you into the room.",
			"By foot: jump down the hole at -1510, -223, -2569 in the Desolate Deep.",
		} },
		{ name = "Light the five carvings", spots = SPOT, how = {
			"Hold your harpoon gun and shoot the carving the arrow shows. A lit carving keeps glowing.",
			"Unlit carvings flash for a moment at times. That does not count as lit.",
			"Any order works. The arrow goes from 1 to 5.",
			"Take me there puts you on ground with a clear shot. Stay until all five glow.",
			"Other players in the room light the same carvings.",
		} },
		{ name = "Offer three Enchant Relics", spots = { room }, how = {
			"The outer two pedestals go dark. Use the Offer prompt on the three in the middle.",
			"Each one takes one Enchant Relic. If a prompt does nothing, hold the relic in your hand.",
			"All pedestals dark? A carving is not lit. Go back to step 4.",
		} },
		{ name = "Buy the Trident Striker", spots = { striker }, how = {
			"A staircase opens in the floor. Walk down into the dark and you reach the vault.",
			"The Trident Striker floats in the middle of the vault. It costs 175,000 C$.",
			"Buy it on this visit. No guide says how long the vault stays open.",
			"Then equip it in your Equipment Bag, Harpoon Guns.",
		} },
	}

	local hub = ui:Tab("Quests")
	local tab = hub:Sub("How to get Trident Striker", "Trident Striker")
	local list = hub:Section("Pick a guide"):Picks({ max = 1, empty = "", callback = function() ui:Select(tab) end })

	local lead = tab:Section("Go here now")
	local leadText = lead:Notes({ max = 1 })
	lead:Button({ name = "Take me there", desc = "Teleports you to your next stop", text = "Go", callback = function() task.spawn(Q.take) end })
	lead:Button({ name = "Ping it", desc = "Shows and sounds the spot again", text = "Ping", callback = function() Q.ping() end })
	A.controls.questGuide = lead:Toggle({ name = "Guide me", desc = "Arrow and highlight. Pauses the Fischmas guide", value = cfg.questGuide, callback = bind("questGuide") })
	local todoSection = tab:Section("To do")
	local pick, refresh -- nil follows your current step
	local now = todoSection:Action({ text = "My step", callback = function()
		pick = nil
		refresh()
	end })
	local todo = todoSection:Picks({ max = 3, empty = "", callback = function() end })
	local how = tab:Section("How to do it"):Notes({ max = 5 })
	local places = tab:Section("Places, click one to teleport or get an arrow")
	local again = places:Action({ text = "Recheck", callback = function()
		Q.lit, Q.steady = {}, {}
		notify("Checking the carvings again")
	end })
	local spotPicks = places:Picks({ max = 5, empty = "", callback = function(n) task.spawn(Q.go, Q.shown, n) end })
	local fishPicks = tab:Section("Fish you still need, click one for its card"):Picks({ max = 12, empty = "None", callback = function(name)
		A.pickFish(name)
		for _, t in ui.tabs do
			if t.name == "Bestiary" then ui:Select(t) end
		end
	end })
	local stepPicks = tab:Section("All steps, click one"):Picks({ max = #STEPS, empty = "", callback = function(i)
		pick = i
		tab.page.CanvasPosition = Vector2.zero
		refresh()
	end })

	local function guns() return Data.PlayerDataReplicator:TryIndex({ "HarpoonGuns", "Owned" }) or {} end
	local function relics()
		local n = 0
		for _, item in Inventory:TryIndex({ "Inventory" }) or {} do
			if item.name == RELIC then n += item.sub and item.sub.Stack or 1 end
		end
		return n
	end
	local function coins()
		local s = workspace:FindFirstChild("PlayerStats")
		for _, name in { player.Name, "T", player.Name, "Stats", "coins" } do s = s and s:FindFirstChild(name) end
		return s and s.Value or 0
	end
	local function stat(...)
		local s = workspace:FindFirstChild("PlayerStats")
		for _, name in { player.Name, "T", player.Name, "Stats", ... } do s = s and s:FindFirstChild(name) end
		return s and s.Value
	end
	-- Cages that hold a fish: how many you carry, how many are placed, and one that is ready.
	local function cagesFor(name)
		local held, placed, ready = 0, 0, nil
		for _, item in Inventory:TryIndex({ "Inventory" }) or {} do
			if A.cageHolds(item.name, name) then held += item.sub and item.sub.Stack or 1 end
		end
		local folder = workspace.active:FindFirstChild("crabcages")
		for _, m in folder and folder:GetChildren() or {} do
			local prompt = m:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt and A.cageHolds(prompt.ObjectText, name) then
				placed += 1
				if prompt.Enabled and prompt.ActionText == "Claim" then ready = ready or m end
			end
		end
		return held, placed, ready
	end
	Q.cagesFor = cagesFor
	local function within(name)
		local root = rootOf(player)
		for _, z in root and workspace.zones.player:GetChildren() or {} do
			if z.Name == name and z:IsA("BasePart") then
				local l = z.CFrame:PointToObjectSpace(root.Position)
				if math.abs(l.X) < z.Size.X / 2 and math.abs(l.Y) < z.Size.Y / 2 and math.abs(l.Z) < z.Size.Z / 2 then return true end
			end
		end
		return false
	end
	local function temple()
		local map = workspace.world.map:FindFirstChild(AREA)
		return map and map:FindFirstChild("TridentTemple")
	end
	local function carving(n)
		for _, t in CollectionService:GetTagged("TridentVaultTarget") do
			if t:GetAttribute("TargetId") == n and t:IsDescendantOf(workspace) then return t end
		end
		return nil
	end
	local function pedestal(name)
		local t = temple()
		t = t and t:FindFirstChild("Interactive")
		t = t and t:FindFirstChild("Pedestals")
		return t and t:FindFirstChild(name)
	end

	-- Same ray the game uses to tell the server which carving you hit.
	function Q.shot(who, dir, reach, _, _, from)
		local room_, char = temple(), player.Character
		if who ~= player.UserId or not room_ or not char or typeof(dir) ~= "Vector3" or type(reach) ~= "number" then return end
		local params, skip = RaycastParams.new(), { char }
		local has = typeof(from) == "Vector3"
		from = has and from or workspace.CurrentCamera.CFrame.Position
		for _ = 1, 4 do
			params.FilterDescendantsInstances = skip
			local hit = workspace:Raycast(from, dir * math.min(reach + (has and 2 or 24), 300), params)
			if not hit then return end
			local x = hit.Instance
			while x and x ~= room_ and not (x.Name == "Target" and x:GetAttribute("TargetId")) do x = x.Parent end
			if x and x ~= room_ then
				local n = x:GetAttribute("TargetId")
				if not Q.lit[n] then log("carving hit", n) end
				Q.lit[n] = true
				return
			end
			if hit.Instance.CanCollide then return end
			table.insert(skip, hit.Instance)
		end
	end
	local net = RS.packages.Net:FindFirstChild("RE/HarpoonGun/FireFx")
	if net then
		table.insert(conns, net.OnClientEvent:Connect(function(...)
			wake()
			Q.shot(...)
		end))
	end

	-- Reads the room twice a second. An unlit carving flashes for about a second, a lit one stays on.
	local function watch()
		for n in CARVINGS do
			local t = carving(n)
			local glow = t and t:FindFirstChild("neon(invisible until hit)", true)
			if glow then
				Q.steady[n] = glow.Transparency < 0.6 and (Q.steady[n] or 0) + 1 or 0
				if Q.steady[n] >= 6 then Q.lit[n] = true end
			end
		end
		for n, p in PEDESTALS do
			local m = pedestal(p[1])
			local prompt = m and m:FindFirstChild("VaultOfferPrompt", true)
			if prompt then
				if prompt.Enabled then
					Q.was[n], Q.off[n], Q.offered[n] = true, 0, nil
				elseif Q.was[n] then
					-- The prompts go off for a moment between offers, so three seconds count.
					Q.off[n] = (Q.off[n] or 0) + 1
					if Q.off[n] >= 6 then Q.offered[n] = true end
				end
			end
		end
	end
	local function count(t)
		local n = 0
		for _ in t do n += 1 end
		return n
	end

	-- Everything the steps need, read once per round.
	local function read()
		local s = { owned = guns()[GUN] ~= nil, gun = next(guns()) ~= nil, relics = relics(), coins = coins(), lit = count(Q.lit), offered = count(Q.offered) }
		s.missing, s.left, s.all = A.missing(AREA)
		s.open = player:GetAttribute("CanPurchaseTridentStriker") == true
		s.ready = next(Q.was) ~= nil
		s.inside = within("Trident Entrance") or within("Trident Vault")
		if s.owned then s.step = #STEPS
		elseif s.open or s.offered >= 3 then s.step = 6
		elseif s.ready and s.left == 0 then s.step = 5
		elseif not s.gun or s.relics < 3 or s.coins < PRICE then s.step = 1
		elseif s.left > 0 then s.step = 2
		elseif s.lit >= #CARVINGS then s.step = 5
		elseif not s.inside then s.step = 3
		else s.step = 4 end
		return s
	end
	Q.read = read

	-- { left text, count, goal } for each objective.
	local function goals(i, s)
		if i == 1 then return { { "Own a harpoon gun", s.gun and 1 or 0, 1 }, { "Enchant Relics", math.min(s.relics, 3), 3 }, { "C$ for the gun", math.min(s.coins, PRICE), PRICE } } end
		if i == 2 then
			local rows = { { "Desolate Deep fish found", s.all - s.left, s.all } }
			if s.missing["Sea Mine"] then
				local held, placed = cagesFor("Sea Mine")
				rows[2] = { "Reinforced cages, held or placed", math.min(held + placed, STOCK), STOCK }
				rows[3] = { "Magnet bait", math.min(stat("bait", "bait_Magnet") or 0, STOCK), STOCK }
			end
			return rows
		end
		if i == 3 then return { { "Stand in the ritual room", (s.inside or s.step > 3) and 1 or 0, 1 } } end
		if i == 4 then return { { "Carvings lit, any order", s.step > 4 and 5 or s.lit, 5 } } end
		if i == 5 then return { { "Relics offered", s.step > 5 and 3 or s.offered, 3 } } end
		return { { "Buy the Trident Striker", s.owned and 1 or 0, 1 } }
	end

	-- Where you go right now: { name, say, pos, model, stand }. quiet = stay here, so no arrow.
	local function nextStop(s)
		if Q.target then
			local t = Q.target
			return { name = t[1], say = t.carving and "Shoot it with your harpoon gun" or "You picked this place", pos = t[2], stand = t.stand, model = t.carving and carving(t.carving), manual = true }
		end
		if s.owned then return { say = "You own the Trident Striker. Equip it in your Equipment Bag, Harpoon Guns", quiet = true } end
		if s.step == 1 then
			if not s.gun then return { name = gunShop[1], say = "Buy the Steady Harpoon Gun, 9,000 C$", pos = gunShop[2] } end
			if s.relics < 3 then return { name = merlin[1], say = "Buy " .. 3 - s.relics .. " Enchant Relic" .. (s.relics == 2 and "" or "s"), pos = merlin[2] } end
			return { say = "Earn " .. commas(PRICE - s.coins) .. " C$ more. Sell your fish", quiet = true }
		elseif s.step == 2 then
			local cage
			for name in s.missing do
				if A.cageOnly(name) then cage = name else
					local w = A.whereTo(name)
					if w and w.here then return { name = name, say = "Cast into the water around you. " .. w.best, quiet = true } end
					return { name = name, say = "Cast into the Desolate Deep water", pos = w and w.pos or pit[2], cave = AREA }
				end
			end
			local held, placed, ready = cagesFor(cage)
			if ready then return { name = "Crab cage", say = "Ready, claim it", pos = ready:GetPivot().Position, model = ready } end
			local root = rootOf(player)
			local function at(t) return root ~= nil and (root.Position - t[2]).Magnitude < 60 end
			local light = A.cageHolds("Crab Cage", cage)
			local shop = light and cageShop or strongShop
			if held + placed == 0 or at(shop) and held < STOCK then
				return { name = shop[1], say = "Buy about " .. STOCK .. " for the " .. cage .. (light and "" or ", 1,000 C$ each"), pos = shop[2] }
			end
			if held > 0 then
				local bait = FishLib[cage].FavouriteBait
				local magnets = bait == "Magnet"
				local n = magnets and stat("bait", "bait_Magnet") or 0
				if magnets and (n == 0 or at(crates) and n < STOCK) then return { name = crates[1], say = "Buy and open crates until you have about " .. STOCK .. " Magnets", pos = crates[2] } end
				if magnets and stat("bait") ~= bait then return { say = "Equip Magnet bait in your Equipment Bag, then place your cages", quiet = true } end
				return { name = pit[1], say = "Hold a cage and place it in the water here", pos = pit[2], cave = AREA, quiet = root ~= nil and (root.Position - pit[2]).Magnitude < 250 }
			end
			return { name = cage, say = "Wait for your cages. The arrow comes back when one is ready", quiet = true }
		elseif s.step == 3 then
			return { name = room[1], say = "Click Take me there in the menu", pos = room[2] }
		elseif s.step == 4 then
			for n, t in SPOT do
				if not Q.lit[n] then
					local gun = HarpoonGuns[Data.PlayerDataReplicator:TryIndex({ "HarpoonGuns", "Equipped" })]
					local root = rootOf(player)
					local far = gun and gun.Range and root and (root.Position - t[2]).Magnitude > gun.Range
					return { name = t[1] .. " of 5", say = far and "Get closer, your gun reaches " .. gun.Range .. " studs" or "Shoot it with your harpoon gun", pos = t[2], stand = t.stand, model = carving(n) }
				end
			end
		elseif s.step == 5 then
			for n, p in PEDESTALS do
				local m = pedestal(p[1])
				local prompt = m and m:FindFirstChild("VaultOfferPrompt", true)
				if prompt and prompt.Enabled then return { name = "Pedestal " .. n .. " of 3", say = "Offer one Enchant Relic", pos = p[2], model = m } end
			end
			return { name = "Pedestals", say = s.offered > 0 and "Wait for the next pedestal" or "Wait for them to light up", pos = PEDESTALS[2][2], model = pedestal("1") }
		end
		if within("Trident Vault") then return { name = GUN, say = "Buy it, 175,000 C$", pos = striker[2], model = workspace.world.interactables:FindFirstChild(GUN) } end
		return { name = "Staircase", say = "Walk down into the dark, it leads to the vault", pos = V(-1479.5, -240, -2330) }
	end

	function Q.ping(quiet)
		wake()
		local g = Q.now
		if not cfg.questGuide and not quiet then
			A.controls.questGuide:Set(true)
			return
		end
		if not g then return end
		if Q.mark and g.pos and not g.quiet then Q.mark.Ping(not quiet or cfg.eventPing) end
		notify(g.name and g.name .. ". " .. g.say or g.say)
	end

	Q.nextStop = nextStop
	local function trip(p, name, cave)
		local root = rootOf(player)
		if not root then return notify("Wait until you respawn") end
		if guarded(root.Position) and not A.within(root.Position, p) then return notify("The game guards this area. Leave it first") end
		if (root.Position - p).Magnitude < 12 then return Q.ping() end
		if cave and (root.Position - p).Magnitude > 600 then return A.cave(cave) end
		return A.toPoint(p, name)
	end
	function Q.take()
		wake()
		local g = Q.now or nextStop(read())
		if not g.pos or g.quiet then return notify(g.say) end
		return trip(g.stand or g.pos, g.name, g.cave)
	end
	function Q.go(i, n)
		wake()
		local t, root = STEPS[i].spots[n], rootOf(player)
		if Q.target == t then
			Q.target = nil
			return
		end
		if not root then return notify("Wait until you respawn") end
		if t.vault and read().step < 6 then return notify("Finish the ritual first") end
		if (root.Position - t[2]).Magnitude < 60 then
			Q.target = t
			if not cfg.questGuide then A.controls.questGuide:Set(true) end
			return notify("Arrow on, you are close")
		end
		Q.target = nil
		return trip(t.stand or t[2], t[1], t.cave)
	end

	local function draw(s)
		local g, root = nextStop(s), rootOf(player)
		Q.now = g
		g.gap = g.pos and root and (root.Position - g.pos).Magnitude
		if s.owned and cfg.questGuide then
			A.controls.questGuide:Set(false)
			notify(g.say)
		end
		if g.manual and g.gap and (g.gap < 9 or Q.target.carving and Q.lit[Q.target.carving]) then
			Q.target = nil
			return
		end
		if not cfg.questGuide or not g.gap or g.quiet then
			if Q.mark then Q.mark.Hide() end
		else
			Q.mark = Q.mark or A.marker(Color3.fromRGB(255, 188, 53))
			Q.mark.Show(g.pos, string.format("%s\n%s\n%s studs", g.name, g.say, commas(g.gap)), g.model, g.gap)
		end
		local key = s.step .. "/" .. tostring(g.name) .. "/" .. tostring(g.quiet)
		if cfg.questGuide and Q.key ~= key then Q.ping(true) end
		Q.key = cfg.questGuide and key or nil
	end

	function refresh(s)
		s = s or Q.state
		if not s then return end
		local i = pick or s.step
		Q.shown = i
		list:Set({ { value = 1, left = "How to get Trident Striker", right = s.owned and "Done" or string.format("Step %d of %d", s.step, #STEPS), color = s.owned and GREEN or GOLD } })
		local step = STEPS[i]
		local title = string.format("Step %d, %s", i, step.name)
		if todoSection.head.Text ~= title then todoSection.head.Text = title end
		now:Set(pick ~= nil and pick ~= s.step)
		again:Set(i == 4 and s.lit > 0)
		local rows = {}
		for n, o in goals(i, s) do
			rows[n] = { value = n, left = o[1], right = o[2] >= o[3] and "Done" or string.format("%s of %s", commas(o[2]), commas(o[3])), color = o[2] >= o[3] and GREEN or GOLD }
		end
		todo:Set(rows)
		how:Set(step.how)
		local g = Q.now
		leadText:Set({ g and (g.name and g.name .. ". " or "") .. g.say .. (g.gap and not g.quiet and ". " .. commas(g.gap) .. " studs away." or ".") or "" })

		local root, spots = rootOf(player), {}
		for n, t in step.spots do
			local lit = t.carving and Q.lit[t.carving]
			local close = root and (root.Position - t[2]).Magnitude < 60
			spots[n] = { value = n, left = t[1], on = Q.target == t, color = lit and GREEN or t.carving and GOLD or nil,
				right = lit and "Lit" or Q.target == t and "Arrow on" or t.vault and s.step < 6 and "After the ritual" or close and "Arrow" or "Teleport" }
		end
		spotPicks:Set(spots)
		local names, fishes = {}, {}
		for name in s.missing do table.insert(names, name) end
		table.sort(names)
		for _, name in names do table.insert(fishes, { value = name, left = name, right = A.cageOnly(name) and (A.cageHolds("Crab Cage", name) and "Crab cage" or "Reinforced cage") or "Rod", color = GOLD }) end
		fishPicks:Set(fishes)
		local all = {}
		for n, x in STEPS do
			local done = s.owned or n < s.step or n == 4 and s.lit >= #CARVINGS
			all[n] = { value = n, left = n .. ". " .. x.name, right = done and "Done" or n == s.step and "Your step" or "", color = done and GREEN or n == s.step and GOLD or nil, on = n == i }
		end
		stepPicks:Set(all)
	end
	Q.refresh = refresh
	function Q.pick(i)
		pick = i
		refresh()
	end

	task.spawn(function()
		while A.alive do
			wake()
			local ok, e = pcall(function()
				watch()
				local seen = ui.window.Visible and (ui.current == tab or ui.current == hub)
				if cfg.questGuide or seen or not Q.state then
					Q.state = read()
					draw(Q.state)
					if seen then refresh() end
				elseif Q.mark then
					Q.mark.Hide()
				end
			end)
			if not ok and Q.err ~= e then
				Q.err = e
				log("quests tab error", e)
			end
			task.wait(0.5)
		end
	end)
	function A.stopQuests()
		if Q.mark then
			Q.mark.best = nil
			Q.mark.gui:Destroy()
		end
	end
end
A.buildQuests()

-- Finds Aurora Totems. Each spot sells you one, so spots you bought drop off the list.
function A.buildTotems()
	-- name, does it need special gear, the game's id of each totem, then x, y, z of each spot. Loaded totems give the exact place.
	local AREAS = {
		{ "Brine Pool", false, "brine1 brine2 brine3", -1813, -137, -3281, -1836, -103, -3321, -1716, -100, -3392 },
		{ "Desolate Deep cave", false, "desolate1", -950, -232, -2751 },
		{ "Luminescent Cavern", false, "lumi1", -1155, -329, -4366 },
		{ "Crimson Cavern", false, "crimson1 crimson2", -1161, -345, -4922, -934, -361, -4771 },
		{ "Scoria Reach", true, "scoria3 scoria2 scoria4 scoria1", -5120, 158, -1629, -5502, 153, -1962, -5219, 158, -1511, -4508, -699, -2027 },
		{ "Terrapin", false, "terrapin1", 15, 136, 1933 },
		{ "Cultist Lair", true, "cultist1", 4376, -2009, -4728 },
		{ "The Sanctum", true, "sanctum2 sanctum1", 4453, -2710, -4600, 4376, -2706, -4749 },
		{ "Atlantis", false, "atlantis1", -4061, -561, 1529 },
		{ "Poseidon Temple", false, "atlantis2", -3552, -550, 924 },
		{ "Zeus Trial", false, "atlantis5 atlantis3", -4231, -627, 2664, -3952, -673, 2421 },
		{ "Sunken Depths", false, "atlantis4", -5018, -589, 1762 },
		{ "Bellona's Frenzy of War", true, "bellona2 bellona1", -9068, -2346, 1050, -8972, -2272, 150 },
		{ "Apollo's Song of Light", true, "apollo2 apollo3 apollo1", -8560, -2881, 847, -8780, -2838, 786, -9084, -2799, 860 },
		{ "Poseidon's Storm of Floods", true, "poseidon2 poseidon1", -8635, -3091, 504, -8905, -3171, 464 },
		{ "Hades' Underworld", true, "hades1 hades3 hades2", -7638, -4242, 426, -8406, -4250, 148, -8279, -4252, 596 },
		{ "Olympian Fissure", true, "fissure2 fissure1 ogb2 ogb1", -8699, -4196, -521, -8685, -4243, -313, -8862, -4303, -892, -8904, -4300, -874 },
		{ "Lost Jungle", false, "jungle1", -2885, 142, -2258 },
		{ "Toxic Grove", true, "toxic2 toxic1", -2819, -286, -2431, -2437, -267, -2557 },
		{ "Living Garden", false, "garden1 garden2", -2584, -309, -3109, -2570, -310, -2928 },
		{ "Nectar Den", false, "nectar1", -1934, -302, -3349 },
		{ "Roslit Volcano", true, "roslit1", -1885, 354, 198 },
		{ "Volcanic Vents", true, "volcanicvents2 volcanicvents1", -3393, -1974, 3887, -2941, -1954, 4252 },
		{ "Calm Zone", true, "calmzone1", -4418, -11167, 1595 },
		{ "Vertigo", false, "vertigo1 vertigo2", -106, -566, 1578, -87, -724, 1154 },
		{ "Depths", false, "depths2 depths1", 908, -620, 616, 1007, -596, 1212 },
		{ "Crystal Cove", false, "crystal1", 1357, -614, 2357 },
		{ "Ancient Isle", false, "ancient1 ancient2", 6026, 258, 589, 5944, 154, 453 },
		{ "Ancient Archives", false, "archives1 archives2", -3105, -756, 1667, -3222, -768, 1866 },
		{ "Sunken Reliquary", false, "tidefall3", 3038, -1102, 431 },
		{ "Tidefall Castle", false, "tidefall1 tidefall2", 4630, -1083, 835, 4311, -1086, 1045 },
		{ "Crowned Ruins", false, "tidefall4", 2999, -1126, 2046 },
		{ "Coral Bastion", false, "tidefall5", 2383, -1011, 747 },
		{ "Overgrowth Caves", true, "northern3", 20260, 273, 5596 },
		{ "Frigid Cavern", true, "northern2", 19862, 424, 5390 },
		{ "Glacial Grotto", true, "northern1 northern4", 19989.6, 929, 5689.5, 20067, 1226, 5413 },
		{ "Boreal Pines", true, "boreal2 boreal1", 21236, 617, 3561, 21779, 133, 3909.5 },
		{ "Mineshaft", false, "mineshaft2 mineshaft3 mineshaft1", -711, -864, -9, -790, -812, -316, -265, -897, -99 },
		{ "Keepers Altar", false, "keepers1 keepers2", 1523, -802, -238, 790, -716, -14 },
		{ "Castaway Cliffs", false, "castaway2 castaway1", 567, 281, -2121, 285, 211, -2233 },
		{ "Forsaken Shores", false, "forsaken1", -2796, 208, 1542 },
		{ "Snowcap", false, "snowcap2", 2884, 136, 2705 },
		{ "Snowburrow", false, "snowcap1", 2794, 89, 2498 },
	}
	local GREEN, GOLD, RED = Color3.fromRGB(121, 255, 192), Color3.fromRGB(255, 214, 90), Color3.fromRGB(255, 110, 100)
	local T = { spots = {} }
	A.totems = T
	for _, a in AREAS do
		local codes = a[3]:split(" ")
		for i = 4, #a, 3 do
			table.insert(T.spots, { id = #T.spots + 1, name = a[1], gear = a[2], code = codes[(i - 1) / 3], pos = Vector3.new(a[i], a[i + 1], a[i + 2]), barred = false })
		end
	end
	-- The server sells here only after you unlocked the area. Its water has the same lock.
	local LOCKED = { ["Crimson Cavern"] = "Crimson Cavern", Mineshaft = "Mineshaft", ["Cultist Lair"] = "Cultist Lair", ["The Sanctum"] = "The Sanctum",
		["Apollo's Song of Light"] = "Apollo's Song of Light", ["Poseidon's Storm of Floods"] = "Poseidon's Storm of Floods",
		["Hades' Underworld"] = "Hades' Underworld of Indefinite", ["Olympian Fissure"] = "Olympian Fissure" }

	local section = A.radarTab:Section("Aurora Totems")
	local on, picks = false, nil
	-- Matches loaded totems to spots, then sorts by distance. Spots you bought are left out.
	local function scan()
		local root = rootOf(player)
		if not root then return nil end
		local owned = Data.PlayerDataReplicator:TryIndex({ "PurchasedAuroraTotems" }) or {}
		for _, s in T.spots do
			s.model = nil
			if owned[s.code] then s.bought = true end
		end
		for _, m in CollectionService:GetTagged("AuroraTotemSpawn") do
			if m:IsA("Model") and m:IsDescendantOf(workspace) then
				local p, best = m:GetPivot().Position, nil
				for _, s in T.spots do
					local d = (s.pos - p).Magnitude
					if d < 30 and (not best or d < (best.pos - p).Magnitude) then best = s end
				end
				if not best then
					best = { id = #T.spots + 1, name = "New spot", gear = true }
					table.insert(T.spots, best)
				end
				best.pos, best.model, best.code = p, m, m:GetAttribute("Id")
				if owned[best.code] then best.bought = true end
			end
		end
		local check = os.clock() > (T.checkAt or 0)
		local shut = {}
		if check then
			T.checkAt = os.clock() + 2
			for name, water in LOCKED do shut[name] = A.locked and A.locked(water) end
		end
		local list = {}
		for _, s in T.spots do
			if check then s.barred, s.shut = A.barred(s.pos, root.Position), shut[s.name] end
			s.gap = (s.pos - root.Position).Magnitude
			if not s.bought then table.insert(list, s) end
		end
		table.sort(list, function(a, b) return a.gap < b.gap end)
		return list
	end
	-- Your pick, or the nearest one you can reach without special gear.
	local function goal(list)
		if T.pick and not T.pick.bought then return T.pick end
		for _, s in list do
			if not s.barred and not s.shut and not s.refused and (not s.gear or s.gap < 600) then return s end
		end
	end
	T.scan, T.goal = scan, goal

	local function refresh()
		local list = scan()
		if not list then return end
		local s = goal(list)
		if on and s then
			T.mark = T.mark or A.marker(GREEN)
			T.mark.Show(s.pos, string.format("Aurora Totem\n%s\n%s studs", s.name, commas(s.gap)), s.model, s.gap)
		elseif T.mark then
			T.mark.Hide()
		end
		if not (ui.window.Visible and ui.current == A.radarTab) then return end
		local run = T.run
		if run then
			A.controls.totemInfo:Set(string.format("%d of %d bought", run.done, run.want))
		elseif os.clock() > (T.openAt or 0) then
			T.openAt = os.clock() + 3
			A.controls.totemInfo:Set(tostring(#T.open()))
		end
		local rows = {}
		for i = 1, math.min(12, #list) do
			local x = list[i]
			rows[i] = { value = x.id, left = x.name, on = x == s, color = (x.barred or x.shut or x.refused or x.hurt) and RED or x.gear and GOLD or GREEN,
				right = commas(x.gap) .. ((x.shut or x.refused) and ", locked" or x.barred and ", walk in" or x.hurt and ", hurts you" or x.gear and ", quick visit" or " studs") }
		end
		picks:Set(rows)
	end

	function T.take()
		wake()
		local list = scan()
		local s = list and goal(list)
		if not s then return notify(list and "No spot you can reach from here" or "Wait until you respawn") end
		if s.shut or s.refused then return notify("Unlock " .. s.name .. " first, the game does not sell there before that") end
		if s.gap < 14 then return notify("You are at it. Use the View prompt to buy") end
		if A.barred(s.pos) then return notify("The game guards " .. s.name .. ". Walk in, then this works") end
		local t0 = os.clock()
		return A.toPoint(s.pos, "the totem in " .. s.name, function()
			wake()
			scan()
			if s.model or os.clock() - t0 > 6 then return s.pos end
		end)
	end
	A.controls.totemFind = section:Toggle({ name = "Point to a totem", desc = "Arrow to the nearest one, or to the one you pick below", value = false, callback = function(v)
		on = v
		pcall(refresh)
	end })
	-- Spots a run goes to: not bought, not locked, not guarded and nothing deadly around. Hot, cold and deep places count, because
	-- a run stays there for about a second. Places that hurt you too much drop off.
	local function open(from)
		local list = {}
		for _, s in scan() or {} do
			if not s.hurt and not s.shut and not s.refused and not A.barred(s.pos, from) and not A.deadly(s.pos) then table.insert(list, s) end
		end
		return list
	end
	T.open = open

	local PRICE = 500000
	-- Hovers at one spot after the other and buys through the game's own call, the one its Confirm button makes.
	function T.buy(want)
		if T.run then return end
		local run = { on = true, done = 0, want = want }
		T.run = run
		A.hover(run, "Buys the totems after this catch", function(go, from, hum)
			local call = require(RS.packages.Net):RemoteFunction("AuroraTotem/Purchase")
			wake()
			local cash = workspace.PlayerStats[player.Name].T[player.Name].Stats.coins
			local home, left, risky, misses, missing, why = from, {}, {}, 0, 0, nil
			for _, s in T.open(from) do table.insert(s.gear and risky or left, s) end
			if #left + #risky == 0 then return "You bought every totem you can fly to" end
			while run.done < want and run.on and A.alive and hum.Health > 0 do
				local list = #left > 0 and left or risky
				if #list == 0 then why = "no more spots you can fly to" break end
				if misses >= 3 then why = "three spots in a row did not sell" break end
				if cash.Value < PRICE then why = "not enough C$" break end
				local s = A.nearestOf(list, from)
				-- Hot, cold and deep places only with full health, and you wait for them at home.
				if s.gear and from ~= home then
					from = home
					go(home)
				end
				local t0 = os.clock()
				while hum.Health > 0 and hum.Health < hum.MaxHealth * 0.9 and run.on and os.clock() - t0 < 30 do task.wait(0.1) end
				if hum.Health < hum.MaxHealth * 0.6 then why = "your health is too low" break end
				-- The totem loads before you fly, so you never go to an empty spot.
				local again = 0
				t0 = os.clock()
				repeat
					if os.clock() > again then
						again = os.clock() + 3
						task.spawn(function() pcall(player.RequestStreamAroundAsync, player, s.pos, 5) end)
					end
					task.wait(0.1)
					wake()
					scan()
				until s.model or s.bought or not run.on or hum.Health <= 0 or os.clock() - t0 > 8
				if s.bought or not run.on or hum.Health <= 0 then continue end
				if not s.model then
					missing += 1
					log("no totem loaded at " .. s.name, s.pos)
					continue
				end
				from = s.pos
				local prompt = s.model:FindFirstChildWhichIsA("ProximityPrompt", true)
				local price = prompt and tonumber((prompt.ActionText:gsub("%D", "")))
				if price and price > PRICE then why = "the price went up to " .. commas(price) .. " C$" break end
				local full = hum.Health
				go(s.pos + Vector3.new(0, 4, 0))
				-- True once the place took a third of your health. Then you are home already.
				local function burned()
					if not s.hurt and hum.Health < full * 0.67 then
						s.hurt, from = true, home
						go(home)
						log(s.name .. " hurt you, went home with " .. math.floor(hum.Health) .. " health")
					end
					return s.hurt
				end
				local sold, words
				for try = 1, 3 do
					local t2 = os.clock()
					while os.clock() - t2 < 0.5 + try * 0.3 and not burned() do task.wait() end
					if not run.on or hum.Health <= 0 or s.hurt then break end
					local answered = false
					task.spawn(function()
						local ok, a, b = pcall(call.InvokeServer, call, s.model)
						sold, words, answered = ok and a, ok and b or a, true
					end)
					local t1 = os.clock()
					while not answered and os.clock() - t1 < 6 do
						burned()
						task.wait()
					end
					wake()
					-- No answer can still be a purchase, so it never asks twice.
					if sold or not answered or tostring(words):find("already") or tostring(words):find("unlock") then break end
				end
				if sold then
					s.bought, misses = true, 0
					run.done += 1
				elseif tostring(words):find("already") then
					s.bought = true
				elseif tostring(words):find("unlock") then
					s.refused = tostring(words)
					for _, l in { left, risky } do
						for i = #l, 1, -1 do
							if l[i].name == s.name then table.remove(l, i) end
						end
					end
					log("totem in " .. s.name .. " is locked: " .. s.refused)
				elseif not s.hurt then
					misses += 1
					log("totem in " .. s.name .. " was not sold: " .. tostring(words))
				end
			end
			return string.format("Bought %d Aurora Totem%s", run.done, run.done == 1 and "" or "s") .. (run.done < want and why and ", " .. why or "")
				.. (missing > 0 and string.format(", %d did not load", missing) or "")
		end)
		T.run = nil
	end
	A.controls.totemCount = section:Slider({ name = "How many to buy", desc = "500,000 C$ each, one per spot", min = 1, max = 30, step = 1, value = cfg.totemBuy, callback = bind("totemBuy") })
	A.controls.totemBuy = section:Toggle({ name = "Buy Aurora Totems", desc = "Flies to each spot, buys one there and brings you back. Skips guarded and locked places, and leaves when one hurts you", value = false, callback = function(v)
		if v then
			task.spawn(function()
				T.buy(cfg.totemBuy)
				if A.alive then A.controls.totemBuy:Set(false) end
			end)
		elseif T.run then
			T.run.on = false
		end
	end })
	A.controls.totemInfo = section:Info({ name = "Spots left to buy from", value = "" })
	A.controls.totemGo = section:Button({ name = "Take me to it", desc = "You buy it yourself, 500,000 C$ and one per spot", text = "Go", callback = function() task.spawn(T.take) end })
	picks = section:Picks({ max = 12, empty = "No totems left to buy", callback = function(id)
		local s = T.spots[id]
		T.pick = T.pick ~= s and s or nil
		if T.pick and s.gear then notify(s.name .. " can hurt you without the right gear") end
		pcall(refresh)
	end })

	task.spawn(function()
		while A.alive do
			wake()
			if on or T.mark and T.mark.best or ui.window.Visible and ui.current == A.radarTab then
				local ok, e = pcall(refresh)
				if not ok and T.err ~= e then
					T.err = e
					log("totem finder error", e)
				end
			end
			task.wait(0.5)
		end
	end)
	function A.stopTotems()
		if T.mark then
			T.mark.best = nil
			T.mark.gui:Destroy()
		end
	end
end
A.buildTotems()

-- Appraises the fish in your hand until it has a mutation you picked. Every try is one normal, paid appraisal.
function A.buildAppraise()
	local Mutations = require(RS.shared.modules.fishing.mutations).Mutations
	local GREEN, GOLD = Color3.fromRGB(80, 255, 130), Color3.fromRGB(255, 214, 90)
	local P = { tries = 0, spent = 0, gap = 0.3, state = "Idle", last = "None yet" }
	A.appraise = P

	-- Only the mutations an appraiser can roll. 7% of tries give one, shared out by these weights.
	local pool, weight = {}, 0
	for name, m in Mutations do
		local c = tonumber(m.Chance) or 0
		if c > 0 and m.Obtainable ~= false and not m.BlockAppraisal then
			table.insert(pool, { name = name, chance = c, worth = m.PriceMultiply or 1, color = typeof(m.Color) == "Color3" and m.Color or nil })
			weight += c
		end
	end
	table.sort(pool, function(a, b) return a.name < b.name end)
	P.pool = pool
	-- A rolled mutation changes the price of the next try.
	P.extra = 1
	for _, m in pool do P.extra += 0.07 * m.chance / weight * (m.worth - 1) end
	for name in cfg.appraiseFor do
		local known = false
		for _, m in pool do known = known or m.name == name end
		if not known then cfg.appraiseFor[name] = nil end
	end

	local net = RS.packages.Net["RF/DialogInteract"]
	table.insert(conns, RS.events.dialogstart.OnClientEvent:Connect(function(npc, _, d)
		if type(npc) == "table" and typeof(npc.npc) == "Instance" then P.talk = { npc = npc.npc, lines = d.dialog } end
	end))

	local function held()
		local char = player.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		local link = tool and tool:FindFirstChild("link")
		if not link then return nil end
		return link.Value, Inventory:TryIndex({ "Inventory", link.Value })
	end
	-- One try costs 30% of what the item sells for. Shiny, Sparkling and Alpha stay on it and raise that,
	-- so the likely total counts how soon each of them shows up. Returns the cost now and the likely total.
	local STICKY = { { "Shiny", 0.01 }, { "Sparkling", 0.01 }, { "Alpha", 0.001 } }
	local function costs(item, odds)
		local test = table.clone(item)
		test.sub = table.clone(item.sub)
		test.sub.Stack = 1
		local function price()
			local ok, p = pcall(Fishing.SellFish, Fishing, player, test, true)
			return ok and p or 0
		end
		local now = math.round(price() * 0.3)
		test.sub.Mutation = nil
		local base = price()
		if base <= 0 or odds <= 0 then return now end
		local terms = { { 1, 1 - odds } }
		for _, k in STICKY do
			if not test.sub[k[1]] then
				test.sub[k[1]] = true
				local times = price() / base
				test.sub[k[1]] = nil
				local more = {}
				for _, t in terms do
					table.insert(more, { t[1] * times, t[2] })
					table.insert(more, { t[1] * (1 - times), t[2] * (1 - k[2]) })
				end
				terms = more
			end
		end
		local tries = 0
		for _, t in terms do tries += t[1] / (1 - t[2]) end
		return now, base * 0.3 * tries * P.extra
	end
	local function appraiser()
		local root = rootOf(player)
		for _, n in root and workspace.world.npcs:GetChildren() or {} do
			if n.Name:find("Appraiser") and n:IsA("Model") and (n:GetPivot().Position - root.Position).Magnitude < 13 then return n end
		end
	end
	local function talking(npc)
		local link = player.Character and player.Character:FindFirstChild("dialoglink")
		return link ~= nil and link.Value == npc
	end
	-- The answer that leads on to an appraisal.
	local function answer(line)
		for i, c in line.choices or {} do
			local s = (c.text or ""):lower()
			if c.callback and (s:find("appraise") or s:find("^yes")) and not s:find("how") and not s:find("price") then return i end
		end
	end
	-- A talk opened before the script loaded was never seen, so its lines come from memory.
	local function openTalk()
		for _, t in getgc(true) do
			local lines = type(t) == "table" and rawget(t, "locked") ~= nil and rawget(t, "dialog")
			if type(lines) == "table" and type(lines[1]) == "table" and answer(lines[1]) then return lines end
		end
	end
	local function words(line, data)
		local s = (line and line.text or ""):gsub("<%$(%w+)%$>", function(k) return tostring(type(data) == "table" and data[k] or "") end)
		return (s:gsub("<[^>]->", ""))
	end

	-- Returns true and the mutation, or false and why it stopped.
	local function run()
		if not next(cfg.appraiseFor) then return false, "Pick a mutation first" end
		local id, item = held()
		if not item or not item.sub or not FishLib[item.name] then return false, "Hold the fish you want to appraise" end
		if item.sub.Favourited then return false, "That one is a favorite. Unfavorite it first" end
		if cfg.appraiseFor[item.sub.Mutation or ""] then return false, "It is already " .. item.sub.Mutation end
		local npc = appraiser()
		if not npc then return false, "Stand next to an Appraiser first" end
		if not talking(npc) or not P.talk or P.talk.npc ~= npc then
			local open = talking(npc) and openTalk()
			P.talk = open and { npc = npc, lines = open } or nil
			for _ = 1, P.talk and 0 or 3 do
				local prompt = npc:FindFirstChildWhichIsA("ProximityPrompt", true)
				if prompt then fireproximityprompt(prompt) end
				local t0 = os.clock()
				while not P.talk and os.clock() - t0 < 1.2 do task.wait() end
				if P.talk then break end
			end
			if not P.talk or P.talk.npc ~= npc then return false, "The Appraiser did not answer" end
		end
		local lines, lineFor = P.talk.lines, {}
		for _, l in lines do
			if l.cs_await then lineFor[l.cs_await] = l end
		end

		local line, data, lastAt, waits = lines[1], nil, nil, 0
		while P.on and A.alive do
			local pick = answer(line)
			if not pick then return false, words(line, data) end
			local cost = type(data) == "table" and tonumber((tostring(data.AppraiseCost or ""):gsub(",", ""))) or nil
			if cost and P.spent + cost > cfg.appraiseMax then return false, "Spending limit reached" end
			-- The game wants a short break between two appraisals.
			while P.on and lastAt and os.clock() - lastAt < P.gap do task.wait() end
			if not P.on then break end
			if held() ~= id then return false, "You put the fish away" end
			if not player.Character:FindFirstChild("dialoglink") then return false, "You left the Appraiser" end
			local at = os.clock()
			local key, extra = net:InvokeServer(line.nodeIndex, pick)
			wake()
			if key == "error" then
				local why = words({ text = "<$ErrorMessage$>" }, extra)
				waits += 1
				if not why:lower():find("wait") or waits > 25 then return false, why end
				-- Too early. The break grows until it fits.
				P.gap = math.min(3, lastAt and math.max(P.gap, at - lastAt) + 0.1 or P.gap + 0.1)
				continue
			end
			waits = 0
			local nextLine = lineFor[key]
			if not nextLine then return false, "The Appraiser ended the talk" end
			if key ~= "preappraise" then
				if nextLine.cs_trigger or key == "nofish" then return false, words(nextLine, extra) end
				-- The new fish has to be in your hand before the next try, or a good one is rolled over.
				local t0, new, now = os.clock(), nil, nil
				while os.clock() - t0 < 4 do
					new, now = held()
					if new and new ~= id and now and now.sub then break end
					new = nil
					task.wait()
				end
				if not new then return false, "The fish did not change, so it stopped" end
				lastAt, id = at, new
				P.tries += 1
				P.spent += cost or 0
				P.last = now.sub.Mutation or "None"
				P.seen = P.seen or {}
				P.seen[P.last] = (P.seen[P.last] or 0) + 1
				if cfg.appraiseFor[now.sub.Mutation or ""] then
					-- Out of your hand, so nothing rolls it again by accident.
					local hum = player.Character:FindFirstChildOfClass("Humanoid")
					if hum then hum:UnequipTools() end
					return true, now.sub.Mutation
				end
			end
			line, data = nextLine, extra
		end
		return false, "Stopped"
	end

	local tab = ui:Tab("Appraise")
	P.tab = tab
	local top = tab:Section("Auto appraise")
	local typed = ""
	local button
	local function finish(ok, hit, why)
		P.on, P.busy = false, false
		if not A.alive then return end
		wake()
		button:Set("Start")
		if not ok then
			log("appraise error", hit)
			hit, why = false, "Something broke, see the console"
		end
		P.state = hit and "Got " .. why or why
		notify(hit and string.format("Got %s after %s tries. Favorite it now", why, commas(P.tries)) or why)
		log(string.format("appraise: %s, %d tries, %d C$, break %.2f s", P.state, P.tries, P.spent, P.gap))
	end
	function P.start()
		if P.busy then return end
		P.on, P.busy, P.tries, P.spent, P.last, P.seen, P.state, P.from = true, true, 0, 0, "None yet", nil, "Appraising", os.clock()
		button:Set("Stop")
		task.spawn(function()
			wake()
			finish(pcall(run))
		end)
	end
	function P.stop() P.on = false end
	button = top:Button({ name = "Appraise until I get it", desc = "Hold one fish next to an Appraiser. Each try rolls over its old mutation", text = "Start", callback = function()
		if P.busy then P.stop() else P.start() end
	end })
	A.controls.appraise = button
	A.controls.appraiseMax = top:Slider({
		name = "Spend at most", desc = "Stops before a run costs more than this", min = 1000, max = 500000, step = 1000, value = cfg.appraiseMax,
		format = function(v) return commas(v) .. " C$" end, callback = bind("appraiseMax"),
	})
	local sState, sTries, sOdds = top:Info({ name = "Now", value = "Idle" }), top:Info({ name = "Tries and cost", value = "0" }), top:Info({ name = "Chance per try", value = "Pick one" })
	local sCost, sTotal = top:Info({ name = "Cost per try now", value = "Hold a fish" }), top:Info({ name = "Average cost to get it", value = "Hold a fish" })
	local want = tab:Section("Mutations you want, click to turn on or off")
	A.controls.appraiseBox = want:Input({ placeholder = "Type a mutation name", value = "", callback = function(s) typed = plain(s) end })
	local picks = want:Picks({ max = 40, empty = "An Appraiser cannot give that one", callback = function(name)
		cfg.appraiseFor[name] = not cfg.appraiseFor[name] and true or nil
		save()
		P.refresh()
	end })

	function P.refresh()
		local on, odds = {}, 0
		local npc = appraiser()
		local rate = npc and npc.Name:find("Drowned") and 0.14 or 0.07
		local rows, rest = {}, {}
		for _, m in pool do
			local wanted = cfg.appraiseFor[m.name]
			if wanted then odds += rate * m.chance / weight end
			if wanted or typed == "" or plain(m.name):find(typed, 1, true) then
				table.insert(wanted and rows or rest, { value = m.name, left = m.name, on = wanted, color = wanted and GREEN or m.color or GOLD,
					right = string.format("%gx, 1 in %s", m.worth, commas(weight / (rate * m.chance))) })
			end
		end
		table.move(rest, 1, #rest, #rows + 1, rows)
		picks:Set(rows)
		sState:Set(P.busy and "Last: " .. P.last or #P.state < 22 and P.state or "Stopped")
		sTries:Set(string.format("%s, %s C$", commas(P.tries), commas(P.spent)))
		sOdds:Set(odds > 0 and "1 in " .. commas(1 / odds) or "Pick one")
		-- Between two tries your hand is empty for a moment, so the last numbers stay up while it runs.
		local _, item = held()
		if item and item.sub and FishLib[item.name] then
			local now, total = costs(item, odds)
			P.costNow, P.costTotal = now, total
			sCost:Set(commas(now) .. " C$")
			sTotal:Set(total and commas(total) .. " C$" or "Pick one")
		elseif not P.busy then
			sCost:Set("Hold a fish")
			sTotal:Set("Hold a fish")
		end
	end
	task.spawn(function()
		while A.alive do
			wake()
			if ui.window.Visible and ui.current == tab then
				local ok, e = pcall(P.refresh)
				if not ok and P.err ~= e then
					P.err = e
					log("appraise tab error", e)
				end
			end
			task.wait(0.3)
		end
	end)
end
A.buildAppraise()

-- The game ignores the hotbar while the reel bar is up, and auto cast leaves only a short gap after that.
-- This remembers the press, holds the next cast and does it as soon as the game allows. The catch still finishes.
function A.buildPutAway()
	local UIS = game:GetService("UserInputService")
	local Backpack = require(RS.client.modules.ui.Backpack)
	local hotbar = player.PlayerGui:WaitForChild("backpack"):WaitForChild("hotbar")
	local SLOT = {}
	for i, name in { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" } do SLOT[Enum.KeyCode[name]] = i end

	local function clicked(p)
		local slots = {}
		for _, b in hotbar:GetChildren() do
			if b:IsA("ImageButton") and b.Visible then table.insert(slots, b) end
		end
		table.sort(slots, function(a, b) return a.AbsolutePosition.X < b.AbsolutePosition.X end)
		for i, b in slots do
			local at, size = b.AbsolutePosition, b.AbsoluteSize
			if p.X >= at.X and p.X <= at.X + size.X and p.Y >= at.Y and p.Y <= at.Y + size.Y then return i end
		end
	end
	local function free()
		return not player.PlayerGui:FindFirstChild("reel") and not A.charging
	end

	-- When each tool came out, so the press that takes the rod out does not count as putting it away.
	local outAt = setmetatable({}, { __mode = "k" })
	local function watch(char)
		table.insert(conns, char.ChildAdded:Connect(function(c)
			if c:IsA("Tool") then outAt[c] = os.clock() end
		end))
	end
	if player.Character then watch(player.Character) end
	table.insert(conns, player.CharacterAdded:Connect(watch))

	local function press(slot)
		local tool = heldRod()
		local key = tool and cfg.cast and not A.hunting and Backpack.getHotbarSlotKey(slot)
		if not key then return end
		if A.putAway then
			A.putAway.key = key
			return
		end
		local job, began = { key = key }, os.clock()
		A.putAway = job
		task.spawn(function()
			local ok, e = pcall(function()
				-- When the game takes the press by itself, the rod is gone a moment later.
				local from = os.clock()
				while heldRod() == tool and os.clock() - from < 0.2 do task.wait() end
				if heldRod() ~= tool or (outAt[tool] or 0) > began - 0.3 then return end
				if not free() then
					wake()
					notify(key == "rod" and "Rod goes away after this catch" or "Switching after this catch")
				end
				while A.alive and cfg.cast and heldRod() == tool and not free() and os.clock() - from < 60 do task.wait() end
				if not A.alive or not cfg.cast or heldRod() ~= tool or not free() then return end
				local hum = player.Character:FindFirstChildOfClass("Humanoid")
				if job.key == "rod" then hum:UnequipTools() else Backpack.handleInput(job.key, "equip") end
				A.putCount = (A.putCount or 0) + 1
				-- One more tap of the key right after this would take the rod straight back out.
				from = os.clock()
				while A.alive and os.clock() - from < 0.6 do
					task.wait()
					if job.key == "rod" and heldRod() == tool then hum:UnequipTools() end
				end
			end)
			if not ok then log("put away error", e) end
			A.putAway = nil
		end)
	end

	table.insert(conns, UIS.InputBegan:Connect(function(input)
		if UIS:GetFocusedTextBox() then return end
		local kind = input.UserInputType
		local slot = SLOT[input.KeyCode]
		if not slot and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then slot = clicked(input.Position) end
		if slot then press(slot) end
	end))
end
A.buildPutAway()

---------------------------------------------------------------- visuals

-- The visuals are their own script. This tab downloads it from GitHub and shows its switches, so both stay up to date apart.
do
	local LINK = "https://raw.githubusercontent.com/oxicodona612/Orchard-Scripts/main/fisch/visuals.lua"
	local tab = ui:Tab("Visuals")
	A.visuals = { tab = tab, controls = {} }
	local C = A.visuals.controls
	local quiet, busy, mine, built, first = false, false, false, false, true
	local typed = ""
	local top = tab:Section("Realistic visuals")
	local power
	local state = top:Info({ name = "Status", value = "Off" })
	local function running()
		local v = getgenv().FischVisuals
		return v and v.alive and v or nil
	end
	-- Moves the switches to what the visuals script really has, without sending it back.
	local function sync()
		local v = running()
		quiet = true
		power:Set(v ~= nil)
		if v and built then
			for key, c in C do
				local now = v.cfg[key]
				if key == "clean" then now = v.cleaned elseif key == "compare" then now = v.compare end
				if now ~= nil then c:Set(now) end
			end
		end
		quiet = false
	end
	local function send(key, fn)
		return function(value)
			if quiet then return end
			wake()
			local v = running()
			if not v then
				ui:Notify("Turn the visuals on first", 3)
				return task.defer(sync)
			end
			v.hidden = false
			if fn then fn(v, value) else v.set(key, value) end
		end
	end
	local function build(v)
		if built then return end
		built = true
		local sky, look = tab:Section("Real life sky"), tab:Section("Look")
		C.look = look:Choice({ name = "Style", options = { "Photo", "Natural", "Vivid", "Cinematic" }, value = v.cfg.look, callback = send("look") })
		local turn = 0
		C.strength = look:Slider({ name = "Strength", desc = "How far it goes from the game's own look", min = 0, max = 150, step = 5, value = v.cfg.strength,
			format = function(n) return n .. "%" end,
			-- Each change makes new lighting, so it waits until you let go.
			callback = send("strength", function(_, n)
				turn += 1
				local my = turn
				task.delay(0.4, function()
					local now = running()
					if my ~= turn or not now then return end
					wake()
					now.set("strength", n)
				end)
			end) })

		C.realsky = sky:Toggle({ name = "Real life sky", desc = "The sky follows your real time of day and weather", value = v.cfg.realsky, callback = send("realsky") })
		local outside, place = sky:Info({ name = "Outside now", value = "" }), sky:Info({ name = "City", value = "" })
		local function use()
			if not typed:find("%S") then return ui:Notify("Type your city first", 3) end
			send("city", function(now) now.setCity(typed) end)()
		end
		typed = v.cfg.city
		A.visuals.cityBox = sky:Input({ placeholder = "Your city, for its weather", value = typed, callback = function(s) typed = s end, enter = use })
		sky:Button({ name = "Use this city", desc = "Only the city name goes to open-meteo.com", text = "Use", callback = use })
		sky:Button({ name = "Forget my city", desc = "Uses only your clock, no weather", text = "Forget", callback = function()
			typed = ""
			A.visuals.cityBox:Set("")
			send("city", function(now) now.setCity("") end)()
		end })
		C.skyshift = sky:Slider({ name = "Clock shift", desc = "Without a city, fixes the time above if it is wrong", min = -14, max = 14, step = 0.5, value = v.cfg.skyshift,
			format = function(n) return string.format("%+g h", n) end, callback = send("skyshift", function(now, n)
				now.cfg.skyshift = n
				now.save()
			end) })
		function A.visuals.words()
			local now = running()
			if not now or not now.skyText then return end
			local a, b = now.skyText()
			outside:Set(a)
			place:Set(b)
		end

		-- Everything else comes from the script's own list, so new switches show up here by themselves.
		local sections = { Look = look }
		for _, item in v.list do
			if item.key ~= "on" and not C[item.key] then
				sections[item.group] = sections[item.group] or tab:Section(item.group)
				local fn = item.key == "clean" and function(now, on) now.clean(on) end or item.key == "compare" and function(now, on) now.setCompare(on) end or nil
				C[item.key] = sections[item.group]:Toggle({ name = item.name, desc = item.note, value = v.cfg[item.key], callback = send(item.key, fn) })
			end
		end
		sections.View:Button({ name = "Preview the effects", desc = "Shows them all with a pretend fish", text = "Preview", callback = send("preview", function(now) now.preview() end) })
	end
	local function ready(v)
		wake()
		if not v.list or not v.skyText then return ui:Notify("This visuals script is an old version", 5) end
		if not v.cfg.on then v.set("on", true) end
		-- A failed build is cleared and tried again, so the tab never stays half empty.
		for try = 1, 3 do
			local fine, why = pcall(build, v)
			wake()
			if fine then break end
			log("visuals menu:", tostring(why))
			built = false
			table.clear(C)
			tab:Clear(top)
			task.wait(0.2)
			wake()
		end
		v.changed = function() if A.alive then wake() sync() end end
		sync()
	end
	local function start()
		if busy then return end
		-- A copy the last script left on stays, unless GitHub has a newer one.
		if running() and not first then
			mine = cfg.visuals
			return ready(running())
		end
		first = false
		busy = true
		state:Set("Downloading")
		task.spawn(function()
			wake()
			local ok, e = pcall(function()
				local code = game:HttpGet(LINK)
				wake()
				local f, why = loadstring(code)
				if not f then error(why, 0) end
				if running() and getgenv().FischVisualsCode == code then
					mine = cfg.visuals
					return
				end
				-- Turned off, or unloaded, while it was downloading.
				if not A.alive or not cfg.visuals then return end
				getgenv().FischVisualsCode = code
				state:Set("Starting")
				-- The executor can lose its rights while this starts. A broken copy is cleared, then it starts again.
				for try = 1, 4 do
					local good, bad = pcall(f)
					wake()
					if good then mine = true break end
					log("visuals, try " .. try .. ":", tostring(bad))
					local half = getgenv().FischVisuals
					if half then half.alive = false pcall(half.unload) end
					if try == 4 then error(bad, 0) end
					task.wait(0.7)
					wake()
				end
			end)
			wake()
			busy = false
			if not A.alive then return end
			if not ok or cfg.visuals and not running() then
				log("visuals:", tostring(e))
				ui:Notify("The visuals did not load, see the console", 5)
			elseif running() then
				ready(running())
			end
			sync()
		end)
	end
	function A.stopVisuals(all)
		wake()
		local v = running()
		if not v then return end
		v.changed = nil
		if getgenv().FischSwap then return end
		if all or mine then v.unload() end
		mine = false
	end
	power = top:Toggle({ name = "Visuals", desc = "Downloads the newest version and turns it on", value = running() ~= nil, callback = function(on)
		if quiet then return end
		cfg.visuals = on
		save()
		if on then start() else A.stopVisuals(true) end
	end })
	task.spawn(function()
		while A.alive do
			wake()
			local v = running()
			if not busy then state:Set(v and (v.hidden and "Hidden, press PageDown" or math.round(v.fps or 0) .. " FPS") or "Off") end
			if v == nil and power.value and not busy then sync() end
			if v and ui.current == tab and A.visuals.words then A.visuals.words() end
			task.wait(1)
		end
	end)
	-- The menu finishes first.
	-- The loading screen calls these one after the other.
	function A.startVisuals()
		if cfg.visuals or running() then start() end
	end
	function A.visualsBusy() return busy end
	if not getgenv().FischLoader then task.delay(1.5, function() if A.alive then wake() A.startVisuals() end end) end
end

---------------------------------------------------------------- bestiary screen

-- Its own script too. It opens in place of the game's screen when you take out the Bestiary item.
do
	local LINK = "https://raw.githubusercontent.com/oxicodona612/Orchard-Scripts/main/fisch/bestiary.lua"
	local busy, mine = false, false
	local function running()
		local b = getgenv().FischBestiary
		return b and b.alive and b or nil
	end
	local function start()
		if busy or running() then return end
		busy = true
		task.spawn(function()
			wake()
			local ok, e = pcall(function()
				local code = game:HttpGet(LINK)
				wake()
				local f, why = loadstring(code)
				if not f then error(why, 0) end
				for try = 1, 3 do
					-- Turned off, or unloaded, in the meantime.
					if not A.alive or not cfg.book or running() then return end
					local good, bad = pcall(f)
					wake()
					if good then mine = true break end
					log("bestiary, try " .. try .. ":", tostring(bad))
					local half = running()
					if half and half.unload then pcall(half.unload) end
					getgenv().FischBestiary = nil
					if try == 3 then error(bad, 0) end
					task.wait(0.7)
					wake()
				end
			end)
			wake()
			busy = false
			if not A.alive then return A.stopBook() end
			if not cfg.book then return A.stopBook(true) end
			if not ok then
				log("bestiary:", tostring(e))
				ui:Notify("The Bestiary screen did not load, see the console", 5)
			end
		end)
	end
	-- all = also a copy you started by hand
	function A.stopBook(all)
		wake()
		local b = running()
		if b and (all or mine) then pcall(b.unload) end
		mine = false
	end
	A.controls.book = A.bookSection:Toggle({ name = "New Bestiary screen", desc = "Take out the Bestiary item to open it. Off brings back the game's own", value = cfg.book, callback = bind("book", function(on)
		if on then start() else A.stopBook(true) end
	end) })
	function A.startBook()
		if cfg.book then start() end
	end
	function A.bookBusy() return busy end
	if not getgenv().FischLoader then task.delay(2.5, function() if A.alive then wake() A.startBook() end end) end
end

local stats = ui:Tab("Stats")
local session = stats:Section("This session")
local sCaught = session:Info({ name = "Caught", value = "0" })
local sPerfect = session:Info({ name = "Perfect catches", value = "0%" })
local sRate = session:Info({ name = "Fish per hour", value = "0" })
local sShake = session:Info({ name = "Average shake", value = "0s" })
local sReel = session:Info({ name = "Average reel", value = "0s" })
local recent = stats:Section("Recent catches"):List({ max = 8, empty = "Your next catch shows up here" })

local settings = ui:Tab("Settings")
A.controls.theme = settings:Section("Themes, click one"):Themes({ value = cfg.theme, callback = bind("theme", function(v) ui:SetTheme(v) end) })
local menu = settings:Section("Menu")
A.controls.key = menu:Keybind({ name = "Menu key", desc = "Shows and hides this menu", value = cfg.key, callback = bind("key", function(v)
	ui.key = v
	ui:_bind()
end) })
A.controls.size = menu:Choice({ name = "Menu size", options = { "Small", "Normal", "Large" }, value = cfg.size, callback = bind("size", function(v) ui:SetSize(v) end) })
-- The button is made again when the game's screen text returns, so the target follows the current one.
do
	local spot = ui:_target(ui.window, pressSell, nil, 3)
	spot.always = true
	spot.obj = setmetatable({}, { __index = function(_, k)
		local b = sellButton
		if k == "FindFirstAncestorWhichIsA" then return function() return nil end end
		if k == "GetFullName" then return function() return "FischWorth.SellAll" end end
		return b and b[k]
	end })
	spot.shown = function() return sellButton ~= nil and worthGui.Enabled and sellButton.Visible end
end
---------------------------------------------------------------- slim dock

-- Draws the hotbar as a slim row of icons. The game's own slots stay underneath, see-through and smaller,
-- so keys, clicks and dragging from the inventory work as before.
function A.buildDock()
	local Backpack = require(RS.client.modules.ui.Backpack)
	local UIS = game:GetService("UserInputService")
	local TweenService = game:GetService("TweenService")
	local SLOT, HIGH, PALE = 66, 60, Color3.fromRGB(223, 233, 244)
	local WHITE = Color3.new(1, 1, 1)
	local T = UI.look() -- the menu theme, checked on each frame
	local D, broken = nil, 0

	local function make(class, props, parent)
		local o = Instance.new(class)
		for k, v in props do o[k] = v end
		o.Parent = parent
		return o
	end
	local function tween(o, t, goal) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal):Play() end
	local function round(o, r) make("UICorner", { CornerRadius = r or UDim.new(1, 0) }, o) end

	-- Hides one thing of the game and remembers how it was.
	local function fade(o)
		if D.was[o] then return end
		local was = {}
		if o:IsA("UIStroke") then
			was.Enabled = o.Enabled
			o.Enabled = false
		elseif o:IsA("GuiObject") then
			was.BackgroundTransparency = o.BackgroundTransparency
			if o:IsA("ImageLabel") or o:IsA("ImageButton") then was.ImageTransparency = o.ImageTransparency end
			if o:IsA("TextLabel") or o:IsA("TextButton") then was.TextTransparency = o.TextTransparency end
			for k in was do o[k] = 1 end
		else
			return
		end
		D.was[o] = was
	end
	-- What a slot shows. The game turns some of these on again with every change, so this runs on every frame.
	-- The stack only turns see-through, because its Visible tells if there is a stack.
	local OWN = { ItemName = true, ImageLabel = true, Rarity = true, Favourited = true, TextLabel = true }
	local function blank(b)
		if b.BackgroundTransparency ~= 1 then b.BackgroundTransparency = 1 end
		for _, o in b:GetChildren() do
			if o.Name == "Stack" then
				if o.TextTransparency ~= 1 then
					o.TextTransparency = 1
					for _, e in o:GetChildren() do if e:IsA("UIStroke") then e.Enabled = false end end
				end
			elseif o:IsA("GuiObject") then
				if o.Visible then o.Visible = false end
			elseif o:IsA("UIStroke") and o.Enabled then
				o.Enabled = false
			end
		end
	end
	local function unblank(b)
		b.BackgroundTransparency = 0.3
		for _, o in b:GetChildren() do
			if o.Name == "Stack" then
				o.TextTransparency = 0
				for _, e in o:GetChildren() do if e:IsA("UIStroke") then e.Enabled = true end end
			elseif o:IsA("UIStroke") then
				o.Enabled = true
			elseif OWN[o.Name] then
				o.Visible = true
			end
		end
	end
	local function slots()
		local list = {}
		for _, b in D.hotbar:GetChildren() do
			if b:IsA("ImageButton") and b:FindFirstChild("ItemName") then table.insert(list, b) end
		end
		-- The number in the corner is the key.
		local function key(b)
			local n = b:FindFirstChild("TextLabel")
			return n and tonumber(n.Text) or 99
		end
		table.sort(list, function(a, b) return key(a) < key(b) end)
		return list
	end
	local function color(b)
		local c = b.ImageLabel.ImageColor3
		local h, s, v = c:ToHSV()
		if s < 0.12 then return PALE end
		return Color3.fromHSV(h, math.min(s, 0.75), math.max(v, 0.95))
	end
	-- "Empyrean Peppermint Black Fairy" becomes Black Fairy, with its enchants as the note.
	local function words(i, b)
		local all = b.ItemName.ContentText
		local stack = b:FindFirstChild("Stack")
		local note = stack and stack.Visible and stack.Text or "key " .. i
		local key = Backpack.getHotbarSlotKey(i)
		local id = key and Backpack.getItemIdFromHotbarKey(key)
		if id and #all > #id and all:sub(-#id) == id then return id, (all:sub(1, #all - #id):gsub("%s+$", "")) end
		return all, note
	end

	-- The name under an icon. A name that does not fit keeps its last word: Equipment Bag becomes Bag.
	-- A word that is still too wide for the theme's font gets smaller letters.
	local function tiny(label, name)
		local size, room = 13 * T.font[6], SLOT - 6
		-- Measured on a wide label of its own, because a cut name reports the width of what is left.
		local ruler = D.ruler
		ruler.FontFace, ruler.TextSize = label.FontFace, size
		local function wide(t)
			ruler.Text = t
			return ruler.TextBounds.X
		end
		if wide(name) > room then name = name:match("(%S+)%s*$") or name end
		local w = wide(name)
		label.TextSize, label.Text = w > room and math.max(math.floor(size * room / w), 9) or size, name
	end

	-- Puts the menu theme on every piece.
	local function dress()
		T = UI.look()
		D.theme = T
		UI.dress(D.bar, 18)
		D.pillCorner.CornerRadius = UDim.new(0, math.min(13 * T.round, T.nav == "line" and 2 or 20))
		D.line.BackgroundColor3 = T.line
		D.bag.FontFace, D.bag.TextSize = UI.face("Bold"), 16 * T.font[6]
		D.title.FontFace, D.title.TextSize = UI.face("Bold"), 18 * T.font[6]
		D.text, D.pillAt = nil, nil
		-- A font that is still loading measures wrong, so the names are fitted again a moment later.
		D.again = { os.clock() + 0.4, os.clock() + 1.5, os.clock() + 5 }
		for _, cell in D.cells do
			cell.dot.BackgroundColor3 = T.line
			cell.count.FontFace, cell.count.TextSize, cell.count.TextColor3 = UI.face("Bold"), 13 * T.font[6], T.barText
			cell.edge.Color = T.rail2
			cell.label.FontFace = UI.face("Medium")
			cell.all, cell.state = nil, nil
		end
	end

	local function build()
		local pack = player.PlayerGui:FindFirstChild("backpack")
		local hotbar = pack and pack:FindFirstChild("hotbar")
		if not hotbar then return end
		D = { pack = pack, hotbar = hotbar, inventory = pack:FindFirstChild("inventory"), was = {}, cells = {}, size = nil, scan = 0 }
		local open = hotbar:FindFirstChild("Open", true)
		D.open = open
		local gui = make("ScreenGui", { Name = "FischDock", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = -5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
		D.gui = gui
		D.bar = make("Frame", { BorderSizePixel = 0, Size = UDim2.fromOffset(0, HIGH) }, gui)
		D.ruler = make("TextLabel", { BackgroundTransparency = 1, TextTransparency = 1, Size = UDim2.fromOffset(500, 20), Text = "" }, gui)
		D.pill = make("Frame", { BackgroundColor3 = PALE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 0), Visible = false }, D.bar)
		D.pillCorner = make("UICorner", {}, D.pill)
		D.title = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(700, 22), RichText = true, TextColor3 = PALE, Text = "", TextTransparency = 1 }, gui)
		D.edge = make("UIStroke", { Thickness = 2, Transparency = 1, Color = Color3.fromRGB(8, 16, 26) }, D.title)
		-- Opens the inventory, in place of the game's "Press G" words.
		D.bag = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(32, 32), Text = "G" }, D.bar)
		D.line = make("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(1, 26) }, D.bar)
		for i = 1, 9 do
			local icon = make("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(28, 28), ZIndex = 3 }, D.bar)
			local dot = make("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), ZIndex = 2, Visible = false }, D.bar)
			round(dot)
			local count = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(40, 14), TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 4 }, D.bar)
			local edge = make("UIStroke", { Thickness = 1.5 }, count)
			local label = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(SLOT - 2, 14), TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 3 }, D.bar)
			D.cells[i] = { edge = edge, label = label, icon = icon, dot = dot, count = count, scale = make("UIScale", {}, icon) }
		end
		gui.Parent = gethui()
		dress()
	end

	local function paint()
		local now = os.clock()
		if D.theme ~= UI.look() then dress() end
		if D.again[1] and now > D.again[1] then
			table.remove(D.again, 1)
			for _, cell in D.cells do cell.all = nil end
		end
		local list = D.list
		if now > D.scan or not list then
			D.scan = now + 0.4
			list = slots()
			D.list = list
			if D.open then
				fade(D.open)
				for _, o in D.open:GetDescendants() do fade(o) end
				local pad = D.open.Parent and D.open.Parent:FindFirstChild("dpad")
				if pad then fade(pad) end
			end
			if not D.size and list[1] then D.size = list[1].Size end
		end
		local shown = D.pack.Enabled and D.hotbar.Visible
		for _, name in { "hover", "tooltip" } do
			local o = D.pack:FindFirstChild(name)
			if o and shown and not (D.inventory and D.inventory.Visible) and o.Visible and o.AbsolutePosition.Y > D.hotbar.AbsolutePosition.Y - 90 then o.Visible = false D.hid = D.hid or {} D.hid[o] = true
			elseif o and D.hid and D.hid[o] and D.inventory and D.inventory.Visible then o.Visible = true D.hid[o] = nil end
		end
		D.gui.Enabled = shown
		if not shown then return end

		local want, mouse = UDim2.fromOffset(SLOT, SLOT), UIS:GetMouseLocation()
		local base = D.gui.AbsolutePosition
		local left, right, mid = math.huge, -math.huge, 0
		local held, over
		for i, b in list do
			if b.Size ~= want then b.Size = want end
			blank(b)
			if b.Visible then
				local at, size = b.AbsolutePosition - base, b.AbsoluteSize
				left, right, mid = math.min(left, at.X), math.max(right, at.X + size.X), at.Y + size.Y / 2
				if b.ItemName.ContentText ~= "" then
					if b.UIStroke.Color == WHITE then held = i end
					if mouse.X >= at.X and mouse.X < at.X + size.X and math.abs(mouse.Y - mid) < SLOT / 2 then over = i end
				end
			end
		end
		if right < left then
			D.gui.Enabled = false
			return
		end
		local x0, wide = left - 8, right - left + 16 + 40
		-- The letter sits on the right, so the bar starts where the game's slots start.
		D.bar.Position, D.bar.Size = UDim2.fromOffset(x0, mid - HIGH / 2), UDim2.fromOffset(wide, HIGH)
		D.line.Position, D.bag.Position = UDim2.fromOffset(right - x0 + 6, HIGH / 2), UDim2.fromOffset(wide - 23, HIGH / 2)
		A.dockRight, A.dockTop = x0 + wide, mid - HIGH / 2
		local onBag = mouse.X >= right + 6 and mouse.X < x0 + wide and math.abs(mouse.Y - mid) < HIGH / 2
		D.onBag = onBag
		D.bag.TextColor3 = onBag and T.barText or T.barSub

		-- Themes that mark the open page with a line mark your item the same way.
		local lined = T.nav == "line"
		local lit = lined and T.accents[1] or T.ink
		for i, cell in D.cells do
			local b = list[i]
			local on = b and b.Visible
			local full = on and b.ItemName.ContentText ~= ""
			cell.icon.Visible, cell.dot.Visible = full or false, on and not full or false
			local stack = full and b:FindFirstChild("Stack")
			cell.count.Text = stack and stack.Visible and stack.Text or ""
			local all = full and b.ItemName.ContentText or ""
			if cell.all ~= all then
				cell.all = all
				tiny(cell.label, full and (words(i, b)) or "")
			end
			if on then
				local x = b.AbsolutePosition.X - base.X + b.AbsoluteSize.X / 2 - x0
				cell.x = x
				cell.icon.Position, cell.dot.Position = UDim2.fromOffset(x, 23), UDim2.fromOffset(x, HIGH / 2)
				cell.label.Position = UDim2.fromOffset(x, HIGH - 5)
				cell.count.Position = UDim2.fromOffset(x + 28, 18)
				if cell.icon.Image ~= b.ImageLabel.Image then cell.icon.Image = b.ImageLabel.Image end
				local state = (held == i and "held" or over == i and "over" or "rest")
				if cell.state ~= state then
					cell.state = state
					tween(cell.icon, 0.2, { ImageColor3 = held == i and lit or T.barText })
					tween(cell.scale, 0.2, { Scale = (held == i or over == i) and 1.12 or 1 })
					tween(cell.label, 0.2, { TextColor3 = held == i and lit or over == i and T.barText or T.barSub })
				end
			end
		end

		-- The pill slides to the item in your hand.
		if held then
			local goal, c = UDim2.fromOffset(D.cells[held].x, lined and 3 or HIGH / 2), T.accents[1]
			if not D.pill.Visible then
				D.pill.Visible, D.pill.Position, D.pill.Size, D.pill.BackgroundColor3 = true, goal, UDim2.fromOffset(20, 20), c
			end
			if D.held ~= held or D.pillAt ~= goal or D.pillColor ~= c then
				D.pillAt, D.pillColor = goal, c
				tween(D.pill, 0.28, { Position = goal, Size = lined and UDim2.fromOffset(34, 3) or UDim2.fromOffset(SLOT - 2, HIGH - 8), BackgroundColor3 = c })
			end
		elseif D.held then
			D.pillAt = nil
			tween(D.pill, 0.18, { Size = UDim2.fromOffset(0, 0) })
			local mine = D
			task.delay(0.2, function()
				wake()
				if D == mine and not D.held then D.pill.Visible = false end
			end)
		end
		D.held = held

		-- Name of the item under the mouse, or in your hand.
		local tell = over or held
		D.title.Position = UDim2.fromOffset((left + right) / 2, mid - HIGH / 2 - 5)
		local text = ""
		if onBag then
			text = D.inventory and D.inventory.Visible and "Close inventory" or "Open inventory"
		elseif tell then
			local name, note = words(tell, list[tell])
			name, note = name:gsub("&", "&amp;"):gsub("<", "&lt;"), note:gsub("&", "&amp;"):gsub("<", "&lt;")
			text = string.format('<font color="#%s">%s</font>  <font size="14" color="#c4d4e4">%s</font>', color(list[tell]):ToHex(), name, note)
		end
		if text ~= D.text then
			D.text = text
			if text ~= "" then
				D.title.Text = text
				D.title.TextTransparency = 0.6
			end
			tween(D.title, 0.2, { TextTransparency = text == "" and 1 or 0 })
			tween(D.edge, 0.2, { Transparency = text == "" and 1 or 0.2 })
		end
	end

	function A.stopDock()
		wake()
		if not D then return end
		local old = D
		D, A.dockRight = nil, nil
		old.gui:Destroy()
		for o in old.hid or {} do pcall(function() o.Visible = true end) end
		for o, was in old.was do
			pcall(function() for k, v in was do o[k] = v end end)
		end
		for _, b in old.list or {} do
			pcall(unblank, b)
			if old.size then pcall(function() b.Size = old.size end) end
		end
		pcall(Backpack.updateHotbarItems)
	end
	A.dockState = function() return D end

	table.insert(conns, UIS.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 or not D or not D.onBag or not D.gui.Enabled then return end
		wake()
		local p = UIS:GetMouseLocation()
		if ui.window.Visible and ui:Covers(p.X, p.Y) then return end
		Backpack.toggleInventory()
	end))
	table.insert(conns, RunService.RenderStepped:Connect(function()
		if not A.alive or not cfg.dock then
			if D then A.stopDock() end
			return
		end
		if os.clock() < broken then return end
		wake()
		local ok, e = pcall(function()
			if not D or not D.hotbar.Parent then
				A.stopDock()
				build()
			end
			if D then paint() end
		end)
		if not ok then
			-- Back to the game's own look, then another try.
			A.dockError = e
			log("dock:", tostring(e))
			pcall(A.stopDock)
			broken = os.clock() + 3
		end
	end))
end
A.buildDock()

local screen = settings:Section("Screen")
A.controls.dock = screen:Toggle({ name = "Slim hotbar", desc = "Icons in one bar, the name of your item above it", value = cfg.dock, callback = bind("dock") })
A.controls.sellButton = screen:Toggle({ name = "Sell all button", desc = "Follows your Auto-sell Preferences, favourites stay", value = cfg.sellButton, callback = bind("sellButton", showWorth) })
A.controls.worth = screen:Toggle({ name = "Inventory worth", desc = "Shows what your fish sell for, beside your money", value = cfg.worth, callback = bind("worth", showWorth) })
A.controls.mintWorth = screen:Toggle({ name = "Peppermint worth", desc = "Shows about how many Peppermints your event fish are worth", value = cfg.mintWorth, callback = bind("mintWorth", showWorth) })
A.controls.hookName = screen:Toggle({ name = "Fish on the line", desc = "Names the fish above the bar while you reel it in", value = cfg.hookName, callback = bind("hookName", function() A.drawHook() end) })
local script_ = settings:Section("Script")
A.controls.log = script_:Toggle({ name = "Console log", desc = "Prints shake and reel results in Graft", value = cfg.log, callback = bind("log") })
A.controls.unload = script_:Button({ name = "Unload", desc = "Stops everything and removes the menu", text = "Unload", callback = function() A.unload() end })

local S = { caught = 0, perfect = 0, reels = 0, reelTime = 0, first = nil }
A.stats = S
function A.onCatch(rec)
	S.first = S.first or os.clock() - rec.time - (A.lastShake or 0)
	if not rec.harpoon then
		S.reels += 1
		S.reelTime += rec.time
	end
	if rec.won then
		S.caught += 1
		if rec.perfect then S.perfect += 1 end
	end
	recent:Push(tostring(rec.fish), string.format("%s, %.1fs", not rec.won and "lost" or rec.perfect and "perfect" or "caught", rec.time))
end

local nextDraw = 0
table.insert(conns, RunService.Heartbeat:Connect(function()
	wake()
	if os.clock() < nextDraw then return end
	nextDraw = os.clock() + 0.2
	showWorth()
	local root = player.Character and player.Character.PrimaryPart
	if root and ui.window.Visible and ui.current == mapTab then
		local map, look = A.controls.map, root.CFrame.LookVector
		map:You(root.Position.X, root.Position.Z, math.deg(math.atan2(look.X, -look.Z)))
		map:Note("Wheel zooms, drag moves")
	end
	if A.selling then
		ui:SetStatus("Selling", true)
	elseif A.travelling then
		ui:SetStatus("Teleporting", true)
	elseif A.pull and A.pull.active then
		ui:SetStatus("Pulling", true)
	elseif A.hunting then
		ui:SetStatus(A.hunting.note, true)
	elseif A.tour then
		ui:SetStatus(A.tour.note, true)
	elseif A.reel then
		ui:SetStatus("Reeling", true)
	elseif A.breathing then
		ui:SetStatus("Refilling air", true)
	elseif shakeGui then
		ui:SetStatus("Shaking", true)
	elseif A.charging then
		ui:SetStatus("Casting", true)
	elseif cfg.cast and A.noRod then
		ui:SetStatus("Hold your rod", false)
	else
		ui:SetStatus("Waiting for a cast", false)
	end
	if not ui.window.Visible then return end
	if ui.current == A.home then A.drawHome() end
	if ui.current ~= stats then return end
	sCaught:Set(tostring(S.caught))
	sPerfect:Set(string.format("%.0f%%", S.caught > 0 and S.perfect / S.caught * 100 or 0))
	local hours = S.first and (os.clock() - S.first) / 3600 or 0
	sRate:Set(hours > 0 and string.format("%.0f", S.caught / hours) or "0")
	local sum = 0
	for _, t in A.shakePhases do sum += t end
	sShake:Set(string.format("%.1fs", #A.shakePhases > 0 and sum / #A.shakePhases or 0))
	sReel:Set(string.format("%.1fs", S.reels > 0 and S.reelTime / S.reels or 0))
end))

function A.unload()
	if not A.alive then return end
	A.alive = false
	-- Without this you would be left in open water.
	if A.hunting and A.hunting.home then pcall(function() player.Character:PivotTo(A.hunting.home()) end) end
	A.hold, A.forceCast = nil, false
	if A.charging and castState then castState.mb1down = false end
	for _, c in conns do pcall(function() c:Disconnect() end) end
	mouseBack()
	for model in marks do clearMark(model) end
	if markHost then markHost:Destroy() end
	if rawget(ShakeTrove, "Connect") == watchConnect then rawset(ShakeTrove, "Connect", nil) end
	player:SetAttribute("MinigameSpeedMulti", baseSpeed)
	A.stopLooks()
	if A.stopEvents then A.stopEvents() end
	if A.stopAlarm then pcall(A.stopAlarm) end
	if A.stopQuests then A.stopQuests() end
	if A.stopTotems then A.stopTotems() end
	if A.appraise then A.appraise.on = false end
	if A.stopZoom then A.stopZoom() end
	if A.poison then A.poison.stop() end
	if A.stopVisuals then pcall(A.stopVisuals) end
	if A.stopBook then pcall(A.stopBook) end
	if A.stopDock then pcall(A.stopDock) end
	hideZones()
	hideWorth()
	A.hideHook()
	pcall(endSwim)
	A.thaw(false)
	for _, t in tops do
		t.best = nil
		if t.gui then t.gui:Destroy() end
	end
	guide.best = nil
	if guide.gui then guide.gui:Destroy() end
	syncSolids()
	ui:Destroy()
	log("unloaded")
end

-- The first page. Its switches are the same ones as on the other pages.
do
	local C, home = A.controls, A.home
	local hero, strip = home:Hero(), home:Stats({ "Caught this session", "Perfect catches", "Fish per hour", "Inventory" })
	A.controls.tiles = home:Section("Quick switches"):Tiles({
		{ name = "Auto cast", icon = "fish", control = C.cast },
		{ name = "Auto shake", icon = "lightning-bolt", control = C.shake },
		{ name = "Auto reel", icon = "two-arrows-spin-clockwise", control = C.reel },
		{ name = "Auto harpoon", icon = "crosshairs", control = C.hunt },
		{ name = "Fast swim", icon = "person-swimming", control = C.swim },
		{ name = "Fast glide", icon = "cloud", control = C.glide },
		{ name = "Fish zones", icon = "location-pin", control = C.zones },
		{ name = "Anti AFK", icon = "clock", control = C.antiAfk },
	})
	A.controls.actions = home:Section("Quick actions"):Tiles({
		{ name = "Sell all", icon = "shopping-cart", callback = function() A.pressSell() end, label = function() return sellButton and sellButton.Text or "Sell all" end },
		{ name = "Collect cages", icon = "shopping-basket-check", callback = function() A.collectCages() end },
		{ name = "Place cages", icon = "shopping-basket", callback = function() A.placeCages() end },
		{ name = "Boat here", icon = "flag", callback = function() task.spawn(A.boatHere) end },
	})
	local worth, at = 0, 0
	function A.drawHome()
		if os.clock() - at > 2 then
			at = os.clock()
			local ok, all = pcall(inventoryWorth)
			worth = ok and all or worth
		end
		local st = workspace:FindFirstChild("PlayerStats")
		for _, name in { player.Name, "T", player.Name, "Stats" } do st = st and st:FindFirstChild(name) end
		local level, coins, fish = st and st:FindFirstChild("realLevel"), st and st:FindFirstChild("coins"), A.reel and A.reel.fish
		hero:Set(ui.status.Text, fish and fish.Name and "On the line: " .. fish.Name
			or level and coins and string.format("Level %s, %s C$", commas(level.Value), commas(coins.Value)) or "")
		local hours = S.first and (os.clock() - S.first) / 3600 or 0
		strip:Set({ commas(S.caught), string.format("%.0f%%", S.caught > 0 and S.perfect / S.caught * 100 or 0), hours > 0 and string.format("%.0f", S.caught / hours) or "0",
			(worth >= 1e6 and string.format("%.2fM", worth / 1e6) or commas(worth)) .. " C$" })
	end
end

ui:AddSearch()
ui:Notify(cfg.key:gsub("(%l)(%u)", "%1 %2") .. " opens and closes the menu", 4)
log("loaded. MinigameSpeedMulti was", tostring(baseSpeed))

-- The visuals and the bestiary follow one after the other behind the loading screen.
task.spawn(function()
	local L = G.FischLoader
	if not L then return end
	L.menu = true
	-- Goes on when the part is in and the game runs smoothly again.
	local function settle(busy)
		local t0, calm, last = os.clock(), 0, os.clock()
		while A.alive and L.alive and os.clock() - t0 < 18 and (busy() or calm < 6) do
			RunService.Heartbeat:Wait()
			local now = os.clock()
			calm = now - last < 0.08 and calm + 1 or 0
			last = now
		end
		wake()
	end
	local ok, e = pcall(function()
		L.step(2, "Loading the graphics")
		L.draw(6)
		A.startVisuals()
		settle(A.visualsBusy)
		L.step(3, "Loading the bestiary")
		L.draw(3)
		A.startBook()
		settle(A.bookBusy)
	end)
	if not ok then log("loading:", e) end
	L.finish(A.alive and "Ready. " .. cfg.key:gsub("(%l)(%u)", "%1 %2") .. " opens the menu" or "Stopped")
end)
