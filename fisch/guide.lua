--[[
  Fisch bestiary guide
  Target : Fisch (PlaceId 16732694052)
  Engine : Roblox, Luau, run in Graft
  Run    : loadstring(game:HttpGet("https://raw.githubusercontent.com/oxicodona612/Orchard-Scripts/main/fisch/guide.lua"))()
  Needs  : the main Fisch script. It loads from GitHub when it is not running yet.
  Stop   : getgenv().FischGuide.unload()

  A small panel on the right side of the screen. Drag it by its title, fold it with the button beside it.
  Here   : the easiest place to go next, and every fish you miss where you stand. Click a fish to see what to do for it.
  Places : every place, easiest first. Click one to get its route.
  Route  : numbered steps with an arrow and a distance. The big button teleports you as far as the game allows.
           Guarded areas start at their entrance, and the steps take you on from there.
]]

local G = getgenv()
if G.FischGuide and G.FischGuide.unload then pcall(G.FischGuide.unload) end

local MAIN = "https://raw.githubusercontent.com/oxicodona612/Orchard-Scripts/main/fisch/main.lua"
if not (G.FischAuto and G.FischAuto.alive) then loadstring(game:HttpGet(MAIN))() end
do
	local t0 = os.clock()
	while not (G.FischAuto and G.FischAuto.ease and G.FischAuto.ui and G.FischAuto.marker) and os.clock() - t0 < 40 do task.wait(0.2) end
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Http = game:GetService("HttpService")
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
wake()

local V = Vector3.new
local B = { alive = true, conns = {}, log = {}, view = "Here", folded = false, targets = {}, fixed = {}, live = {} }
G.FischGuide = B
local function main() return G.FischAuto end
local function log(...)
	local t = table.pack(...)
	for i = 1, t.n do t[i] = tostring(t[i]) end
	table.insert(B.log, string.format("%.1f %s", os.clock(), table.concat(t, " ")))
	if #B.log > 60 then table.remove(B.log, 1) end
end
local function on(signal, fn)
	table.insert(B.conns, signal:Connect(function(...)
		wake()
		local ok, e = pcall(fn, ...)
		if not ok then log("error", e) end
	end))
end
local function notify(words) main().ui:Notify(words, 4) end

---------------------------------------------------------------- directions

-- One step: { words, at = point, zone = name of the area box you walk into, near = studs that count as arrived }
-- region, cave, spot, sea, sky, fish = other ways the teleport works
-- gear  = item you need, the step is done when you own it. at is then the shop.
-- act   = something you do there yourself, you confirm it with a button. Teleports do not skip it.
-- walk  = no teleport, there is no room to stand.
-- new   = only while you have not discovered the area. old = only when you have.
local DIVE = { "Get Advanced Diving Gear, 15,000 C$ at the Atlantis merchant", gear = "Diving Gear", at = V(-4452, -603, 1877) }
local SUIT = { "Get a Glimmerfin Suit from Dr. Glimmerfin at the Veil Research Platform. It holds off the pressure", gear = "Glimmerfin Suit", at = V(-1950, 124, -329) }
local WARM = { "Get warm: Glimmerfin Suit level 2, or a Winter Cloak for 7,500 C$ here", gear = { "Glimmerfin Suit", "Winter Cloak" }, at = V(20170, 780, 5720) }
local AIR = { "Buy an oxygen tank at the Northern Summit shop, 1,000 C$ and up. The climb kills you without one", gear = "Oxygen Tank", at = V(19521, 133, 5329) }
local MASK = { "Buy a Gas Mask, 75,000 C$ from the shop before the Toxic Cave", gear = "Gas Mask", at = V(-2987, 121, -2091) }
local SINK = { "You land on the ledge at the bottom of the big shaft, 880 studs below the sea", at = V(3214, -755.8, 905), near = 24 }
-- The halls below are guarded, so you swim in yourself. Inside Tidefall you teleport to the doors of the others.
local EDGE = { "Swim 45 studs west and down into the dip in the floor. That is the edge of Tidefall", at = V(3176, -774, 909), zone = "Tidefall", walk = true }
local GROVE = { "You land at the Toxic Grove entrance. Put your Gas Mask on", spot = "Toxic Grove entrance", at = V(-2963, -307, -2168) }
local DIP = { "You land on the ledge in Vertigo's Dip, the big pit", at = V(-100, -730, 1210) }
local HOLE = { "Dive through the opening in the middle of the Atlantis floor", at = V(-4295, -610, 1810) }

local ROUTES = {
	["Cursed Isle"] = { open = { time = "Night", weather = { "Foggy" }, season = { "Spring", "Autumn" } },
		{ "Wait for the island. It is there only at night, with fog, in spring or autumn", isle = "Cursed Isle" },
		{ "You land on the island", at = V(1795, 136, 1240) } },

	-- Atlantis
	["Sunken Depths"] = { DIVE,
		{ "You land at the locked door of the Sunken Trial", at = V(-4606, -594, 1843), new = true },
		{ "Swim to the maze, click the 5 symbols of the Sunken Sigil and remember their order", at = V(-5167, -719, 1710), act = true, new = true },
		{ "Enter the same order on the panel beside the door", at = V(-4606, -594, 1843), act = true, new = true },
		{ "You land inside, beside the Tempest Rod", at = V(-4928, -595, 1857), old = true },
		{ "Go down into the water below", zone = "Sunken Depths" } },
	["Ethereal Abyss"] = { DIVE,
		{ "You land at the Ethereal Trial. It takes 2 players, one in each room", at = V(-4107, -603, 1823), act = true, new = true },
		{ "You land inside, beside the Abyssal Specter Rod", at = V(-3804, -567, 1870), old = true },
		{ "Go to the water below the ledge", zone = "Ethereal Abyss" } },
	["Poseidon Temple"] = { DIVE,
		{ "You land at Poseidon's Trial", at = V(-4299, -604, 1587), new = true },
		{ "Left room: Great Hammerhead, Whale Shark, Icebeard Shark. Right room: Great White, Ancient Megalodon, Ginsu Shark. The trial eats the fish", act = true, new = true },
		{ "You land beside the Poseidon Rod", at = V(-4086, -559, 895), old = true },
		{ "Go down into the temple water", zone = "Poseidon Temple" } },
	["Zeus's Sanctuary"] = { DIVE,
		{ "You land at the portal of Zeus's Trial", at = V(-4295, -583, 2021), new = true },
		{ "Finish both courses in 5 minutes. Each one gives 4 digits, type all 8 at the door", act = true, new = true },
		{ "You land inside, beside the Zeus Rod", at = V(-4272, -629, 2665), old = true },
		{ "Walk to the water", zone = "Zeus's Sanctuary" } },
	["Kraken Lair"] = { DIVE,
		{ "Finish the Sunken, Ethereal, Poseidon and Zeus trials first. The last clock opens the grate", at = V(-4319, -970, 1768), act = true, new = true },
		{ "You land beside the Kraken Rod", at = V(-4415, -997, 2055), old = true },
		{ "Go to the kraken pool", zone = "Kraken Lair" } },
	["Atlantean Storm"] = {
		{ "You land on the small island inside the whirlpool ring", at = V(-3407, 134, 262) },
		{ "Stay inside the box around it and cast from here", zone = "Atlantean Storm" } },

	-- Wrath of Olympus
	["Bellona's Frenzy of War"] = { DIVE, { "Dive through the opening in the middle of the Atlantis floor", at = V(-4295, -610, 1810), new = true },
		{ "You land in the first layer, inside Bellona's arena", at = V(-8555, -2361, 739), old = true }, { "Go to the water of this layer", zone = "Bellona's Frenzy of War" } },

	-- Tidefall
	["Tidefall"] = { SINK, EDGE, { "You land beside the Tidefall water", at = V(2993, -1112, 774) } },
	["Sunken Reliquary"] = { SINK, EDGE, { "You land at the open side of the Reliquary, facing north", at = V(2930, -1099.7, 556), near = 14 },
		{ "Walk north a few steps to enter", at = V(2930, -1100, 535), zone = "Sunken Reliquary", walk = true }, { "You land beside the water", at = V(2878, -1100.5, -144) } },
	["Coral Bastion"] = { SINK, EDGE, { "You land at the coral halls, facing west", at = V(2680, -1105, 852), near = 14 },
		{ "Walk west a few steps to enter", at = V(2655, -1100, 856), zone = "Coral Bastion", walk = true }, { "You land beside the water", at = V(2424, -1098, 832) } },
	["Collapsed Ruins"] = { SINK, EDGE, { "You land on the steps to the ruins", at = V(3154, -1055.5, 1332), near = 14 },
		{ "Walk south a few steps to enter", at = V(3150, -1057, 1364), zone = "Collapsed Ruins", walk = true }, { "You land beside the water", at = V(3082, -1137, 1744) } },
	["Crowned Ruins"] = { SINK, EDGE, { "You land on the steps to the Collapsed Ruins", at = V(3154, -1055.5, 1332), near = 14 },
		{ "Walk south a few steps to enter the ruins", at = V(3150, -1057, 1364), zone = "Collapsed Ruins", walk = true },
		{ "You land at the north side of the golden castle", at = V(3143, -1129.4, 1885), near = 14 },
		{ "Walk south 20 studs to enter", at = V(3143, -1129, 1914), zone = "Crowned Ruins", walk = true }, { "You land beside the water", at = V(3143.5, -1128, 2219) } },
	["Skycrest"] = { { "You arrive on the sea under the island", sea = V(3224, 126, 925), near = 120 }, { "Swim up the waterfall, about 1,250 studs, onto the floating island", zone = "Skycrest" } },

	-- Mariana's Veil
	["Volcanic Vents"] = { SUIT, { "You land on the shore of the lava lake", at = V(-3174, -2036, 3975) } },
	["Challenger's Deep"] = { SUIT, { "You land beside the frozen pool", at = V(693, -3363, -1642) } },
	["Abyssal Zenith"] = { SUIT, { "You land beside the Rod Of The Zenith", at = V(-13625, -11034, 358) }, { "Walk west to the pool of Tenebris", at = V(-13837, -11050, 115), near = 60, walk = true } },
	["Calm Zone"] = { SUIT, { "You land at the entrance of the Calm Zone", at = V(-4205, -11204, 1425) }, { "Walk down to the rainbow water", zone = "Calm Zone" } },
	["Veil of the Forsaken"] = { SUIT,
		{ "You land in the Calm Zone. Place 3 Exotic fish at the Large Gate: Frozen Leviathan, Crowned Anglerfish, Magma Leviathan", at = V(-4205, -11204, 1425), act = true, new = true },
		{ "You land beside Resonus", at = V(-2376, -11145, 6544), old = true },
		{ "Walk to the water below", zone = "Veil of the Forsaken" } },
	["Obsidian Trench"] = { SUIT,
		{ "Finish the quests of Vaelor in Roslit Bay", at = V(-1415, 134, 482), act = true, new = true },
		{ "You land in the Obsidian Pocket. Solve the riddle on the wall and bring a Scylla with the mutation it names", at = V(135, -6550, 18), act = true, new = true },
		{ "You land at the Magic Mirror of the trench", at = V(-1659, -12355, -83), old = true },
		{ "Go to the trench water", zone = "Obsidian Trench" } },

	-- The Deep
	["Outer Deep"] = { { "You land on the sea floor of the Outer Deep, inside its fishing water", at = V(-488, -2080, -12069) } },
	["Lower Deep"] = { { "You land on the floor of the Lower Deep, inside its fishing water", at = V(1604, -2826, -11787) } },
	["Gloomy Crevice"] = { { "You land on the floor of the crevice, inside its fishing water. It is dark down there", at = V(-40, -2692, -11745) } },

	-- The north
	["Overgrowth Caves"] = { WARM, AIR, { "You land in the fishing cave of the second camp", at = V(20301, 272, 5470) } },
	["Frigid Cavern"] = { WARM, AIR, { "You land in the third camp", at = V(19737, 426, 5588) }, { "Walk into the cavern", zone = "Frigid Cavern" } },
	["Cryogenic Canal"] = { WARM, AIR, { "You land under the bridge of the canal", at = V(19937, 636, 5709) }, { "Follow the ice water", zone = "Cryogenic Canal" } },
	["Glacial Grotto"] = { WARM, AIR, { "You land at the fishing entrance near the summit", at = V(20000, 1042, 5717) }, { "Walk in to the water", zone = "Glacial Grotto" } },
	["Frozen Furnace"] = { WARM, AIR,
		{ "You land beside Dr. Isbert. He needs his first quest done, Inferno Gloves and the full Northern Expedition bestiary", at = V(19713, 144, 5311), act = true },
		{ "Go down the path beside him, through the drilled ice", zone = "Frozen Furnace" } },
	["Zero Pocket"] = { WARM, AIR,
		{ "You land beside Dr. Isbert", at = V(19713, 144, 5311) }, { "Go down the path into the Frozen Furnace", zone = "Frozen Furnace" },
		{ "Go through Nevermoor behind it. You need the Multi-Explorer Suit", zone = "Nevermoor" }, { "The pocket is below Nevermoor", zone = "Zero Pocket" } },

	-- Lost Jungle
	["Toxic Grove"] = { MASK, GROVE, { "Walk through the cave into the green valley", zone = "Toxic Grove" } },
	["Living Garden"] = { MASK, GROVE, { "Walk through the cave into the green valley", zone = "Toxic Grove" },
		{ "Cross the toxic river north on the Toxic-Proof Raft. Olivia's quest gives it", zone = "Living Garden" } },
	["Nectar Den"] = { MASK, GROVE, { "Walk through the cave into the green valley", zone = "Toxic Grove" },
		{ "Cross the toxic river north on the Toxic-Proof Raft", zone = "Living Garden" },
		{ "Find Ralph in the Verdant Pocket, at the back of the garden", at = V(-2225, -315, -3021), near = 35 }, { "Go on into the honey den", zone = "Nectar Den" } },

	-- Vertigo
	["The Depths"] = { DIP,
		{ "Get The Depths Key: complete the Vertigo bestiary, then fish the Dip with Magnet bait", act = true, new = true },
		{ "Go to the bottom, cross the floating platforms east and enter the crack in the wall", zone = "The Depths" } },
	["Crystal Cove"] = { DIP, { "Go to the bottom, cross the floating platforms east and enter the crack in the wall", zone = "The Depths" },
		{ "Find the tunnel in the ruins", at = V(1302, -701, 1604), near = 30 }, { "Follow it south into the crystal cave", zone = "Crystal Cove" } },

	-- The rest
	["Mineshaft"] = { { "You land beside Merlin. Get Merlin's Veil from him, it lasts 5 minutes", at = V(-950, 222, -991), act = true },
		{ "The Chasm, an opening under water", at = V(-840, 80, -980) }, { "Swim through it and follow the cave down", zone = "Mineshaft" } },
	["Scoria Reach"] = { { "You arrive on the sea beside the volcano island", sea = V(-4685, 126, -1519), near = 120 },
		{ "Climb ashore and walk west to Ashbrook Town. Scoria Armor costs 75,000 C$ there", at = V(-5159, 193, -1451), near = 60 },
		{ "The water is lava. Use a rod that fishes lava, or the Invincible enchant", zone = "Scoria Reach" } },
	["Drylands"] = { { "You arrive on the sea south of the Drylands", sea = V(-6304, 126, -515), near = 120 },
		{ "Go ashore and walk north to Dunehaven. Dunehaven Wraps cut the storm damage", at = V(-6543, 200, -1832), near = 120 },
		{ "Fish the dunes with a Marrow Rod and a Sand Sifter", zone = "Drylands" } },
	["Roslit Volcano"] = { { "You land on the side of the volcano, beside the Blazebringer Rod", at = V(-1969, 182, 274) },
		{ "Climb in to the lava. You need the Magma Rod or an Invincible rod", zone = "Roslit Volcano" } },
	["Above the Clouds"] = { { "You land on the cloud", sky = true, zone = "Above the Clouds" } },
	["Blue Moon - First Sea"] = {
		{ "Start a Blue Moon: use a Blue Moon Totem on a clear night. It costs 1,200,000 C$ here", at = V(2715, 140, 2480), act = true },
		{ "The door opens while the Blue Moon is up", at = V(2710, 190, 2560) }, { "Go down through the door to the pool", zone = "Blue Moon - First Sea" } },
	["Astral Observatory"] = {
		{ "Talk to Astronomer Vega at The Laboratory and build the Astral Activator", region = "The Laboratory", act = true },
		{ "Everturn Forest: the cavern entrance is behind the waterfall", at = V(2510, 125, -2587) } },
	["Fischmas 3"] = { { "You land at the Moosewood train. Take it to the North Pole", at = V(426.7, 133.5, 381.8), near = 40 }, { "Fish any water around the North Pole", zone = "North Pole" } },
}
do
	local before = "Beat the boss of "
	local layers = { { "Bellona's Frenzy of War", "Legionnaire Lamprey" }, { "Apollo's Song of Light", "Helios Sunray" }, { "Poseidon's Storm of Floods", "Tidecrasher Archon" },
		{ "Zeus's Thunder of Chaos", "Kerauno Wyrm" }, { "Hades' Underworld of Indefinite", "Styx Angler" }, { "Olympian Fissure" } }
	for i = 2, #layers do
		local r = { DIVE, HOLE }
		for k = 1, i - 1 do
			table.insert(r, { string.format("Layer %d. %s: catch %s to open the seal in the middle", k, layers[k][1], layers[k][2]), zone = layers[k][1] })
		end
		table.insert(r, { "Drop through the open seal", zone = layers[i][1] })
		ROUTES[layers[i][1]] = r
	end
end
-- What to know before you fish there.
local TIPS = {
	["Brine Pool"] = "Your rod needs 200 durability or the Invincible enchant.",
	["Keepers Altar"] = "The water kills you. Stay on the stone.",
	["Enchanted Crevice"] = "The water kills you. Cast from the ground.",
	["Toxic Grove"] = "Your rod needs 150 durability or the Invincible enchant.",
	["Tidefall"] = "Abyssal Tonic holds off the pressure. Watch your health on the way down.",
	["Sunken Reliquary"] = "Abyssal Tonic holds off the pressure. Watch your health on the way down.",
	["Nectar Den"] = "Bees sting. Get Pollinated from the garden flowers first.",
	["Above the Clouds"] = "Your rod needs a line of about 160 studs.",
	["Abyssal Zenith"] = "Keep the Glimmerfin Suit on.",
	["Ancient Isle"] = "The sea around it breaks slow boats. Stay on land.",
}

---------------------------------------------------------------- data

local areas, byName = {}, {}
local total = { got = 0, all = 0, fish = {} }
do
	local now = os.time() * 1000
	local here = require(RS.client.legacyControllers.WorldController):GetCurrentWorldIndex()
	wake()
	local function stamp(t) return typeof(t) == "DateTime" and t.UnixTimestampMillis or tonumber(t) or 0 end
	for name, p in Places do
		if type(p) ~= "table" or name == "None" or name == "Limited" then continue end
		local fish = Bestiary:GetCountedFishInBestiary(name)
		if name == "All" then
			total.fish, total.all = fish, #fish
			continue
		end
		if #fish == 0 or p.UseChildrenFish or p.Worlds and not table.find(p.Worlds, here) then continue end
		if p.Limited and not (p.StartTime and p.EndTime and stamp(p.StartTime) <= now and stamp(p.EndTime) > now) then continue end
		local a = { name = name, title = p.Name or name, fish = fish, all = #fish, got = 0, hint = p.Hint, event = p.Limited == true }
		-- The game reuses one long name for its layers, so the short one stays readable.
		areas[#areas + 1], byName[name] = a, a
	end
end
wake()

local records = {}
local function caught(name)
	local r = records[name]
	return r ~= nil and not r.GivenBy
end
local function found(name)
	local stats = workspace:FindFirstChild("PlayerStats") and workspace.PlayerStats:FindFirstChild(player.Name)
	local list = stats and stats:FindFirstChild("tracker_locationsdiscovered", true)
	return name == "Ocean" or list ~= nil and list:FindFirstChild(name .. "Discovered") ~= nil
end
local function count()
	records = Data.BestiaryReplicator:TryIndex({ "Bestiary" }) or records
	local n = 0
	for _, name in total.fish do if caught(name) then n += 1 end end
	total.got = n
	for _, a in areas do
		n = 0
		for _, name in a.fish do if caught(name) then n += 1 end end
		a.got = n
		a.been = n > 0 or found(a.name)
	end
end

-- Items you carry, by name.
local bag, bagAt = {}, -100
local function items()
	if os.clock() - bagAt > 3 then
		bagAt = os.clock()
		local list = {}
		for _, x in Data.InventoryReplicator:TryIndex({ "Inventory" }) or {} do
			local n = tostring(x.name)
			list[n] = (list[n] or 0) + (x.sub and tonumber(x.sub.Stack) or 1)
		end
		bag = list
	end
	return bag
end
local function owns(words)
	for _, w in type(words) == "table" and words or { words } do
		for name in items() do
			if name:find(w, 1, true) then return true end
		end
	end
	return false
end
local function baits(name)
	local stats = workspace.PlayerStats:FindFirstChild(player.Name)
	local v = stats and stats:FindFirstChild("bait_" .. name, true)
	return v and tonumber(v.Value) or 0
end
local function commas(n) return (tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
local function clock(t)
	if t < 60 then return "1 min" end
	if t < 5400 then return string.format("%d min", math.round(t / 60)) end
	if t < 36000 then return string.format("%.1f h", t / 3600) end
	return "Very rare"
end
local function listed(v)
	if type(v) == "string" then v = { v } end
	if type(v) ~= "table" or #v == 0 or v[1] == "None" or v[1] == "Any" then return nil end
	return v
end

-- time in seconds, or why it takes another way.
local function infoOf(name)
	local ease = main().ease
	local e = ease.fish and ease.fish[name]
	if e and e.time then
		if e.water and e.water:find("Roaming$") then return { time = 120, water = e.water, harpoon = true, short = "Harpoon" } end
		if e.water and ease.passing(e.water) then return { why = "Hunt or event", water = e.water, short = "Hunt" } end
		return { time = e.time, water = e.water, short = clock(e.time) }
	end
	local why = e and e.why or tostring(Fish[name].Hint):lower():find("cage") and "Crab cage" or "Other way"
	return { why = why, short = ({ ["Crab cage"] = "Crab cage", ["Hunt or event"] = "Hunt", ["Locked water"] = "Locked" })[why] or "Special" }
end

-- The world now against what is wanted: { label, wanted, now, fits, help }
local TOTEM = { Day = "Sundial Totem", Night = "Sundial Totem", Foggy = "Smokescreen Totem", Clear = "Clearcast Totem", Windy = "Windset Totem", Rain = "Tempest Totem" }
local function compare(want)
	local out = {}
	local function add(label, list, now)
		if not list then return end
		local fits = table.find(list, now) ~= nil
		local help
		if not fits and label ~= "Season" then
			for _, w in list do
				local n = TOTEM[w] and items()[TOTEM[w]]
				if n then help = string.format("Use a %s, you have %d", TOTEM[w], n) break end
			end
		end
		table.insert(out, { label = label, want = table.concat(list, " or "), now = now, fits = fits, help = help })
	end
	add("Time", listed(want.time), RS.world.cycle.Value)
	add("Weather", listed(want.weather), RS.world.weather.Value)
	add("Season", listed(want.season), Season.get(player))
	return out
end
local function likes(name)
	local f = Fish[name]
	return compare({ time = f.FavouriteTime, weather = f.Weather, season = f.Seasons })
end
local function missing(a)
	local list = {}
	for _, name in a.fish do
		if not caught(name) then
			local i, fits, wants = infoOf(name), 0, 0
			for _, c in likes(name) do
				wants += 1
				if c.fits then fits += 1 end
			end
			table.insert(list, { name = name, info = i, now = fits == wants, key = i.time or i.why == "Crab cage" and 1e6 or 1e7 })
		end
	end
	table.sort(list, function(x, y)
		if x.key ~= y.key then return x.key < y.key end
		return x.name < y.name
	end)
	return list
end

local function boxes(name)
	local list = {}
	for _, z in workspace.zones.player:GetChildren() do
		if z.Name == name and z:IsA("BasePart") then table.insert(list, z) end
	end
	return list
end
local function inside(name, at)
	for _, z in boxes(name) do
		local r, s = z.CFrame:PointToObjectSpace(at), z.Size / 2
		if math.abs(r.X) <= s.X and math.abs(r.Y) <= s.Y and math.abs(r.Z) <= s.Z then return true end
	end
	return false
end
-- The point of an area closest to you, a bit inside its edge.
local function edgeOf(name, at)
	local best, gap
	for _, z in boxes(name) do
		local r, s = z.CFrame:PointToObjectSpace(at), z.Size / 2 - V(12, 12, 12)
		s = V(math.max(s.X, 1), math.max(s.Y, 1), math.max(s.Z, 1))
		local p = z.CFrame:PointToWorldSpace(V(math.clamp(r.X, -s.X, s.X), math.clamp(r.Y, -s.Y, s.Y), math.clamp(r.Z, -s.Z, s.Z)))
		local d = (p - at).Magnitude
		if not gap or d < gap then best, gap = p, d end
	end
	return best
end
local function root()
	local c = player.Character
	return c and c.PrimaryPart
end
-- The place you stand in. Small areas win over the big ones around them.
local function whereNow()
	local r = root()
	if not r then return byName.Ocean end
	local best, size
	for _, z in workspace.zones.player:GetChildren() do
		local a = z:IsA("BasePart") and byName[z.Name]
		if a then
			local p, s = z.CFrame:PointToObjectSpace(r.Position), z.Size / 2
			if math.abs(p.X) <= s.X and math.abs(p.Y) <= s.Y and math.abs(p.Z) <= s.Z and (not size or z.Size.Magnitude < size) then best, size = a, z.Size.Magnitude end
		end
	end
	if best then return best end
	local zone = player.Character:FindFirstChild("zone")
	local name = zone and tostring(zone.Value)
	return byName[name] or name == "Vertigo Dip" and byName.Vertigo or name == "Roslit Bay Volcano" and byName["Roslit Volcano"] or byName.Ocean
end

---------------------------------------------------------------- routes

local function regionOf(name)
	for _, r in main().regions do
		if r.name == name then return r end
	end
end
local function quickOf(a)
	local n, first = 0, nil
	for _, m in missing(a) do
		if m.info.time and m.info.time <= 600 then
			n += 1
			first = first or m.name
		end
	end
	return n, first
end

-- The steps to a place, made for what you own and what you have been to.
local function stepsTo(a)
	local list = {}
	local r = ROUTES[a.name]
	if r then
		for _, s in ipairs(r) do
			if s.new and a.been or s.old and not a.been then continue end
			table.insert(list, s)
		end
	elseif a.name == "Ocean" then
		local _, fish = quickOf(a)
		if fish then table.insert(list, { "You arrive at the water of " .. fish .. ", " .. tostring(infoOf(fish).water), fish = fish }) end
	elseif regionOf(a.name) then
		table.insert(list, { "You land at the dock or on open ground of " .. a.title, region = a.name })
	else
		for _, c in main().caves do
			if c[1] == a.name then table.insert(list, { "You land on dry ground inside " .. a.title, cave = a.name }) end
		end
		for _, s in main().spots do
			if s[1] == a.name or s[2] == a.name then table.insert(list, { "You land at " .. s[1], at = s[3] }) end
		end
	end
	if #list == 0 then return nil end
	table.insert(list, { "Stand beside the water and cast", water = true })
	return list
end

local function gearOk(s) return not s.gear or owns(s.gear) end
local function isleUp(s)
	if #boxes(s.isle) > 0 then return true end
	for _, c in compare(ROUTES[s.isle].open) do
		if not c.fits then return false end
	end
	return true
end
local function tele(s)
	if s.walk then return false end
	if s.region or s.cave or s.sea or s.sky or s.fish then return true end
	return s.at ~= nil and not main().barred(s.at)
end

-- Rank of the places: quick fish per minute, with the trip and what is missing for it counted in.
local QUICK = 600
local function rank()
	local ease = main().ease
	local list = {}
	for _, e in ease.list or {} do
		local a = byName[e.name]
		if not a or a.got >= a.all then continue end
		local quick, sum = quickOf(a), 0
		local steps = stepsTo(a)
		-- A place you never visited takes a while to learn.
		local trip, blocked = a.been and 1 or 14, nil
		for _, s in steps or {} do
			if s.gear and not gearOk(s) then
				trip += 12
				blocked = blocked or "Needs " .. (type(s.gear) == "table" and s.gear[1] or s.gear)
			elseif s.isle and not isleUp(s) then
				trip += 6
				blocked = blocked or "Wait for the island"
			elseif s.act then
				trip += 20
				blocked = blocked or "Quest first"
			elseif s.zone and s.at == nil and not s.sky and main().guarded(edgeOf(s.zone, V(0, 0, 0)) or V(0, 0, 0)) then
				trip += 5
			end
		end
		sum = e.quick > 0 and e.minutes * quick / e.quick or 0
		if not steps then blocked, trip = "No route", 60 end
		table.insert(list, { area = a, quick = quick, left = a.all - a.got, minutes = sum + trip, blocked = blocked, score = quick / (sum + trip), steps = steps })
	end
	for _, a in areas do
		if a.event and a.got < a.all then
			table.insert(list, { area = a, quick = 0, left = a.all - a.got, minutes = 0, score = 0, steps = stepsTo(a), blocked = "Event" })
		end
	end
	table.sort(list, function(x, y)
		if x.score ~= y.score then return x.score > y.score end
		if x.left ~= y.left then return x.left < y.left end
		return x.area.name < y.area.name
	end)
	return list
end

-- north is -Z
local WAY = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }
local function heading(from, to)
	local d = to - from
	local flat = Vector2.new(d.X, d.Z)
	local words = {}
	if flat.Magnitude > 12 then
		table.insert(words, string.format("%s studs %s", commas(flat.Magnitude), WAY[math.floor(math.deg(math.atan2(d.X, -d.Z)) / 45 + 0.5) % 8 + 1]))
	end
	if math.abs(d.Y) > 12 then table.insert(words, string.format("%s %s", commas(math.abs(d.Y)), d.Y > 0 and "up" or "down")) end
	return #words > 0 and table.concat(words, ", ") or "You are there"
end

local Route = nil -- { area, steps, i, arrow }
B.route = function() return Route end
local dirty = true
local function redraw() dirty = true end

local waterAt, waterNext, waterFor = nil, 0, nil
local function waterOf(a)
	if os.clock() > waterNext or waterFor ~= a then
		waterNext, waterFor = os.clock() + 1, a
		waterAt = nil
		for _, m in missing(a) do
			if m.info.why == "Crab cage" or m.info.why == "Other way" then continue end
			local ok, at = pcall(main().whereTo, m.name)
			if ok and at and (at.zone or at.here) and at.pos then
				waterAt = { pos = at.pos, here = at.here, fish = m.name }
				break
			end
		end
	end
	return waterAt
end
local function aimOf(s, at)
	if s.water then
		local w = waterOf(Route.area)
		return w and w.pos
	end
	if s.at then return s.at end
	if s.sea then return s.sea end
	if s.zone then return edgeOf(s.zone, at) end
	if s.cave then return edgeOf(s.cave, at) end
	if s.region then
		local r = regionOf(s.region)
		return r and V(r.x, 135, r.z)
	end
end
local function reached(s, at)
	if s.gear then return gearOk(s) end
	if s.isle then return isleUp(s) end
	if s.fish then
		local ok, w = pcall(main().whereTo, s.fish)
		return ok and w ~= nil and w.here == true
	end
	if s.water then
		local w = waterOf(Route.area)
		return w ~= nil and w.here == true
	end
	if s.zone then return inside(s.zone, at) end
	if s.region or s.cave then return inside(s.region or s.cave, at) end
	local p = s.at or s.sea
	if not p then return false end
	local near = s.near or 32
	return Vector2.new(p.X - at.X, p.Z - at.Z).Magnitude < near and math.abs(p.Y - at.Y) < math.max(near, 40)
end

local mark, markOwner
local function arrow(point, words, gap)
	local A = main()
	if markOwner ~= A then
		A.guideMark = A.guideMark or A.marker(Color3.fromRGB(255, 214, 90))
		mark, markOwner = A.guideMark, A
	end
	if point then mark.Show(point, words, nil, gap) else mark.Hide() end
end

local function stopRoute()
	Route = nil
	pcall(arrow)
	if B.view == "Route" then B.view = "Here" end
	redraw()
end
local function startRoute(a)
	local steps = stepsTo(a)
	Route = { area = a, steps = steps, i = 1 }
	waterNext = 0
	B.view = "Route"
	redraw()
end
-- Moves on when you did the step you are on, or a later one.
local function follow()
	if not Route or not Route.steps then return end
	local r = root()
	if not r then return end
	local at, steps = r.Position, Route.steps
	local was = Route.i
	for j = #steps - 1, Route.i + 1, -1 do
		local s = steps[j]
		if not s.gear and not s.isle and reached(s, at) then
			Route.i = j
			break
		end
	end
	while Route.i < #steps and not steps[Route.i].act and reached(steps[Route.i], at) do Route.i += 1 end
	local s = steps[Route.i]
	if Route.i == #steps and reached(s, at) then
		notify("You are at " .. Route.area.title .. ". The panel shows its fish")
		return stopRoute()
	end
	if Route.i ~= was then redraw() end
	local p = aimOf(s, at)
	Route.to = p
	if p and not main().travelling then
		arrow(p, string.format("Step %d\n%s", Route.i, heading(at, p)), (p - at).Magnitude)
	else
		arrow()
	end
end
-- How far the next teleport goes: the last step before one you have to do yourself.
local function target()
	if not Route or not Route.steps then return nil end
	local pick
	for j = Route.i, #Route.steps do
		local s = Route.steps[j]
		if s.gear then
			if not gearOk(s) then
				if s.at and tele(s) then pick = j end
				break
			end
			continue
		end
		if s.isle and not isleUp(s) then break end
		if s.water then
			if not pick and waterAt and not waterAt.here then pick = j end
			break
		end
		if tele(s) then pick = j end
		if s.act then break end
	end
	-- Standing on that step already leaves nothing to teleport to.
	local r = root()
	if pick and r and not Route.steps[pick].water and not Route.steps[pick].gear and reached(Route.steps[pick], r.Position) then return nil end
	return pick
end

local function busy()
	local A, gui = main(), player.PlayerGui
	if A.reel or A.charging or gui:FindFirstChild("reel") or gui:FindFirstChild("shakeui") or gui:FindFirstChild("harpoonMinigame") then return true end
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local values = tool and tool:FindFirstChild("values")
	local state = values and values:FindFirstChild("state")
	return state ~= nil and tonumber(state.Value) ~= nil and state.Value > 3
end
local function move(s)
	local A = main()
	if s.water then return A.goFish(waterAt.fish) end
	if s.fish then return A.goFish(s.fish) end
	if s.region then return A.travel(regionOf(s.region)) end
	if s.cave then return A.cave(s.cave) end
	if s.sky then
		local book = G.FischBestiary
		if book and book.alive and book.sky then return book.sky() end
		return A.toPoint(V(617, 324.5, -2045), "the glider start")
	end
	if s.sea then return A.toWater({ Position = s.sea, Size = V(10, 6, 10), CFrame = CFrame.new(s.sea) }, Route.area.title) end
	return A.toPoint(s.at, Route.area.title)
end
-- Lets your catch finish first, then teleports.
local function run(fn)
	if B.going or main().travelling then return end
	B.going = "wait"
	redraw()
	task.spawn(function()
		wake()
		local A = main()
		local ok, e = pcall(function()
			local cast = A.cfg.cast
			if busy() then
				notify("You go when this catch is done")
				if cast then A.controls.cast:Set(false) end
				local t0 = os.clock()
				while busy() and os.clock() - t0 < 60 and B.alive and B.going do
					task.wait(0.2)
					wake()
				end
				if not B.alive or not B.going or busy() then
					if cast and A.alive then A.controls.cast:Set(true) end
					return
				end
				task.wait(0.4)
				wake()
			end
			B.going = "go"
			redraw()
			local done = fn()
			wake()
			-- A trip that failed puts you back, so auto cast goes on again too.
			if done == false and cast and A.alive and not A.cfg.cast then A.controls.cast:Set(true) end
			return done
		end)
		wake()
		if not ok then log("trip error", e) end
		B.going = nil
		waterNext = 0
		redraw()
	end)
end
local function take()
	local j = target()
	if not j then return end
	local mine = Route
	mine.failed = nil
	run(function()
		local done = move(mine.steps[j])
		wake()
		mine.failed = done == false and j or nil
		if done and Route == mine and mine.i <= j then
			mine.i = mine.steps[j].act and j or mine.steps[j].gear and mine.i or math.min(j + 1, #mine.steps)
		end
		return done
	end)
end

---------------------------------------------------------------- look

local function look() return getmetatable(main().ui).look() end
local function face(weight) return getmetatable(main().ui).face(weight) end
local T = look()
local W, H, HEAD, FOOT = 326, 536, 40, 42 -- H is the most, a short list makes the panel shorter
local tall = H
local GOOD, WARN

local function make(class, props, kids)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" then o[k] = v end
	end
	for _, c in kids or {} do c.Parent = o end
	o.Parent = parent
	return o
end
local function corner(r) return make("UICorner", { CornerRadius = UDim.new(0, r * T.round) }) end
local function text(props)
	local size = (props.TextSize or 15) * T.font[6]
	props.BackgroundTransparency, props.TextSize = 1, size
	props.FontFace = props.FontFace or face("Medium")
	props.TextColor3 = props.TextColor3 or T.text
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.Text = props.Text or ""
	return make("TextLabel", props)
end
local function code(c) return "#" .. c:ToHex() end
local function paint(words, color) return string.format('<font color="%s">%s</font>', code(color), words) end
local function safe(s) return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end

local okHost, host = pcall(function() return gethui() end)
if not okHost or not host then host = game:GetService("CoreGui") end
local gui = make("ScreenGui", { Name = "FischGuide", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = host })
B.gui = gui

local FILE = "fisch_guide.json"
local saved = {}
pcall(function() saved = Http:JSONDecode(readfile(FILE)) end)
if type(saved) ~= "table" then saved = {} end
B.folded = saved.folded == true
local function save()
	pcall(function() writefile(FILE, Http:JSONEncode({ x = saved.x, y = saved.y, folded = B.folded })) end)
end

local window, scale, body, foot, title, tally, foldLabel
local tabs = {}
local function screen()
	local v = gui.AbsoluteSize
	return v.X > 50 and v or workspace.CurrentCamera.ViewportSize
end
local function place()
	local v = screen()
	scale.Scale = math.clamp(v.Y / 1009, 0.7, 1.3)
	local w, h = W * scale.Scale, (B.folded and HEAD or tall) * scale.Scale
	-- Below the player list, above the level and money.
	local x, y = saved.x or v.X - w - 10, saved.y or math.max(v.Y * 0.232, 200)
	window.Position = UDim2.fromOffset(math.clamp(x, 0, math.max(v.X - w, 0)), math.clamp(y, 0, math.max(v.Y - h, 0)))
end

local function hot(obj, press, home, extra)
	local t = { obj = obj, press = press }
	for k, v in extra or {} do t[k] = v end
	table.insert(home or B.targets, t)
	return t
end
local function button(parent, props, words, primary, press, home)
	local rest = primary and T.accent or T.raised
	props.BackgroundColor3, props.Parent = rest, parent
	local f = make("Frame", props, { corner(8) })
	local t = text({ Size = UDim2.fromScale(1, 1), Text = words, FontFace = face("Bold"), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = primary and T.ink or T.text, Parent = f })
	local b = { frame = f, label = t, on = true }
	function b.Set(new, enabled)
		b.on = enabled ~= false
		t.Text = new
		f.BackgroundTransparency, t.TextTransparency = b.on and 0 or 0.7, b.on and 0 or 0.35
		t.TextColor3 = primary and b.on and T.ink or T.text
	end
	hot(f, function() if b.on then press() end end, home, { hover = function(over) f.BackgroundColor3 = over and b.on and rest:Lerp(primary and T.ink or T.text, 0.16) or rest end })
	return b
end

local order = 0
-- A block of the scrolling list. It grows with its content.
local function block(color, pad, gap)
	order += 1
	local f = make("Frame", { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = color or T.card, BackgroundTransparency = color and 0 or 1, Parent = body }, {
		corner(9),
		make("UIPadding", { PaddingTop = UDim.new(0, pad or 9), PaddingBottom = UDim.new(0, pad or 9), PaddingLeft = UDim.new(0, color and 11 or 3), PaddingRight = UDim.new(0, color and 11 or 3) }),
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap or 3) }),
	})
	return f
end
local function line(parent, words, props)
	order += 1
	props = props or {}
	props.LayoutOrder, props.Size, props.AutomaticSize = order, UDim2.new(1, 0, 0, 0), Enum.AutomaticSize.Y
	props.TextWrapped, props.RichText, props.Text, props.Parent = true, true, words, parent
	return text(props)
end
local function row(parent, high)
	order += 1
	return make("Frame", { LayoutOrder = order, Size = UDim2.new(1, 0, 0, high), BackgroundTransparency = 1, Parent = parent })
end
local function bar(parent, share)
	local r = row(parent, 6)
	make("Frame", { Size = UDim2.new(1, 0, 0, 4), Position = UDim2.fromOffset(0, 1), BackgroundColor3 = T.raised, Parent = r }, { corner(2), make("Frame", { Size = UDim2.fromScale(share, 1), BackgroundColor3 = GOOD, BorderSizePixel = 0 }, { corner(2) }) })
end

---------------------------------------------------------------- the three views

local places, placesAt = {}, -100
local function ranked()
	if os.clock() - placesAt > 10 then
		placesAt = os.clock()
		places = rank()
	end
	return places
end
local function open(view)
	B.view = view
	body.CanvasPosition = Vector2.zero
	redraw()
end
local function worth(p)
	if p.quick == 0 then return string.format("%d missing, none quick", p.left) end
	return string.format("%d quick of %d missing, about %s", p.quick, p.left, clock(p.minutes * 60))
end

-- What to do for one fish, line by line.
local function todo(name)
	local f, i, out = Fish[name], infoOf(name), {}
	local function add(words, color) table.insert(out, color and paint(words, color) or words) end
	if i.why == "Crab cage" then
		add("Put a crab cage in this water and collect it later.")
	elseif i.why == "Locked water" then
		add("The game keeps its water closed for you until you unlock it.")
	elseif i.harpoon then
		add("It swims around here. Use a harpoon gun.")
	elseif i.why == "Hunt or event" then
		add("It comes only during a hunt or an event" .. (i.water and ": " .. safe(i.water) or "") .. ".")
	elseif i.time then
		add("Cast into " .. safe(i.water or "this water") .. ".")
	end
	local hint = tostring(f.Hint or "")
	if hint ~= "" and hint ~= "???" and hint ~= "nil" and not (i.time and not i.harpoon) then add(safe(hint)) end
	local bait = i.why ~= "Crab cage" and listed(f.FavouriteBait)
	if bait then
		local have = {}
		for _, b in bait do table.insert(have, string.format("%s, you have %s", b, commas(baits(b)))) end
		local any = false
		for _, b in bait do any = any or baits(b) > 0 end
		add("Bait: " .. table.concat(have, " or "), any and GOOD or WARN)
	end
	for _, c in likes(name) do
		if c.fits then
			add(string.format("%s: %s, right now", c.label, c.want), GOOD)
		else
			add(string.format("%s: %s, now %s%s", c.label, c.want, c.now, c.help and ". " .. c.help or ""), WARN)
		end
	end
	if i.time and i.water and not i.harpoon then
		local ok, rod = pcall(main().bestRod, { i.water }, f.WeightPool and f.WeightPool[1] / 10 or 0)
		wake()
		if ok and rod then add("Rod: " .. safe(rod)) end
	end
	return out
end
local function short(name)
	local parts = {}
	local bait = listed(Fish[name].FavouriteBait)
	if bait and infoOf(name).why ~= "Crab cage" then table.insert(parts, paint(bait[1], baits(bait[1]) > 0 and GOOD or T.sub)) end
	for _, c in likes(name) do table.insert(parts, paint(c.want, c.fits and GOOD or T.sub)) end
	return #parts > 0 and table.concat(parts, paint(", ", T.sub)) or paint("Any bait, any time", GOOD)
end

local function drawFish(a, list)
	for _, m in list do
		local name = m.name
		local f = block(T.card, 7, 2)
		local top = row(f, 19)
		text({ Size = UDim2.new(1, -82, 1, 0), Text = name, FontFace = face("Bold"), TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, Parent = top })
		local r = Rarities[Fish[name].Rarity]
		text({ Size = UDim2.new(0, 80, 1, 0), Position = UDim2.new(1, -80, 0, 0), Text = m.info.short, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = m.now and m.info.time and GOOD or T.sub, Parent = top })
		if B.fish ~= name then
			local sub = line(f, short(name), { TextSize = 13 })
			table.insert(B.live, function() local s = short(name) if sub.Text ~= s then sub.Text = s end end)
		else
			line(f, tostring(Fish[name].Rarity), { TextSize = 13, TextColor3 = r and not T.light and r.Color:Lerp(Color3.new(1, 1, 1), 0.2) or T.sub })
			for _, words in todo(name) do line(f, words, { TextSize = 14 }) end
			local ok, at = pcall(main().whereTo, name)
			wake()
			if ok and at and at.here then
				line(f, paint("Its water is right here", GOOD), { TextSize = 14 })
			elseif ok and at and at.trip then
				local holder = row(f, 34)
				button(holder, { Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 6) }, "Go to its water", true, function()
					run(function() return main().goFish(name) end)
				end)
			end
		end
		hot(f, function()
			B.fish = B.fish ~= name and name or nil
			redraw()
		end, nil, { hover = function(over) f.BackgroundColor3 = over and T.card:Lerp(T.raised, 0.6) or T.card end, low = true })
	end
end

local function drawHere()
	local here = B.here or whereNow()
	local list = ranked()
	local best
	for _, p in list do
		if p.area ~= here and p.quick > 0 then best = p break end
	end
	local mine
	for _, p in list do if p.area == here then mine = p end end
	local top = mine and best and mine.score >= best.score
	if best then
		local f = block(T.card, 10, 4)
		line(f, top and "You are in the easiest place. After it:" or "Easiest place to go next", { TextSize = 13, TextColor3 = T.sub })
		line(f, safe(best.area.title), { FontFace = face("Bold"), TextSize = 19 })
		line(f, worth(best) .. (best.blocked and ". " .. paint(best.blocked, WARN) or ""), { TextSize = 14, TextColor3 = T.sub })
		local r = row(f, 36)
		button(r, { Size = UDim2.new(0.5, -3, 0, 30), Position = UDim2.fromOffset(0, 6) }, "Take me", true, function()
			startRoute(best.area)
			take()
		end)
		button(r, { Size = UDim2.new(0.5, -3, 0, 30), Position = UDim2.new(0.5, 3, 0, 6) }, "How to get there", false, function() startRoute(best.area) end)
	elseif not main().ease.ready then
		line(block(T.card), "Working out the easiest place", { TextColor3 = T.sub })
	end
	local head = block(nil, 5, 3)
	local r = row(head, 22)
	text({ Size = UDim2.new(1, -70, 1, 0), Text = "Here: " .. here.title, FontFace = face("Bold"), TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd, Parent = r })
	text({ Size = UDim2.new(0, 66, 1, 0), Position = UDim2.new(1, -66, 0, 0), Text = here.got .. " / " .. here.all, TextSize = 15, TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Right, Parent = r })
	bar(head, here.got / here.all)
	if TIPS[here.name] and here.got < here.all then line(head, TIPS[here.name], { TextSize = 13, TextColor3 = WARN }) end
	local fish = missing(here)
	if #fish == 0 then
		line(head, "You have every fish of this place", { TextSize = 14, TextColor3 = GOOD })
	else
		line(head, "Green fits now. Click a fish to see what to do.", { TextSize = 13, TextColor3 = T.sub })
	end
	drawFish(here, fish)
end

local function drawPlaces()
	line(block(nil, 4), "Easiest first. Click a place for its route.", { TextSize = 13, TextColor3 = T.sub })
	local here = B.here
	for i, p in ranked() do
		local f = block(T.card, 7, 1)
		local r = row(f, 20)
		text({ Size = UDim2.new(1, -62, 1, 0), Text = i .. ". " .. p.area.title, FontFace = face("Bold"), TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, Parent = r })
		text({ Size = UDim2.new(0, 60, 1, 0), Position = UDim2.new(1, -60, 0, 0), Text = p.area.got .. " / " .. p.area.all, TextSize = 14, TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Right, Parent = r })
		line(f, worth(p) .. (p.area == here and ". " .. paint("You are here", GOOD) or p.blocked and ". " .. paint(p.blocked, WARN) or not p.area.been and ". " .. paint("Not visited yet", WARN) or ""), { TextSize = 13, TextColor3 = T.sub })
		hot(f, function() startRoute(p.area) end, nil, { hover = function(over) f.BackgroundColor3 = over and T.card:Lerp(T.raised, 0.6) or T.card end })
	end
end

local function drawRoute()
	if not Route then
		line(block(T.card), "No route yet. Pick a place first.", { TextColor3 = T.sub })
		return
	end
	local a = Route.area
	local head = block(nil, 4, 3)
	line(head, "Route to " .. safe(a.title), { FontFace = face("Bold"), TextSize = 18 })
	line(head, string.format("%d of %d fish caught there", a.got, a.all), { TextSize = 13, TextColor3 = T.sub })
	if TIPS[a.name] then line(head, TIPS[a.name], { TextSize = 13, TextColor3 = WARN }) end
	if not Route.steps then
		line(block(T.card), safe(a.hint or "The game gives no way there yet"), {})
		button(row(block(nil, 2), 32), { Size = UDim2.new(1, 0, 0, 30) }, "Back to the places", false, function()
			Route = nil
			open("Places")
		end)
		return
	end
	local go = target()
	for j, s in Route.steps do
		local done, now = j < Route.i, j == Route.i
		local f = block(now and T.raised or T.card, 8, 3)
		if done then f.BackgroundTransparency = 0.5 end
		local words = s[1]
		if s.gear and done then words = "You have the " .. (type(s.gear) == "table" and s.gear[1] or s.gear) end
		line(f, string.format("%s  %s", paint(done and "Done" or "Step " .. j, done and GOOD or now and T.accent or T.sub), safe(words)), { TextSize = now and 15 or 14, TextColor3 = done and T.sub or T.text, FontFace = now and face("Bold") or nil })
		if now then
			if s.isle then
				for _, c in compare(ROUTES[s.isle].open) do
					line(f, string.format("%s: %s, now %s%s", c.label, c.want, c.now, c.help and ". " .. c.help or ""), { TextSize = 14, TextColor3 = c.fits and GOOD or WARN })
				end
			end
			local far = line(f, "", { TextSize = 14, TextColor3 = GOOD })
			table.insert(B.live, function()
				local r = root()
				local p = Route and Route.to
				local new = B.going == "wait" and "Waits for your catch" or B.going and "Teleporting" or p and r and heading(r.Position, p) .. (go and "" or ", follow the yellow arrow") or ""
				if far.Text ~= new then far.Text, far.Visible = new, new ~= "" end
			end)
			if s.act then
				button(row(f, 34), { Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 5) }, "I did this, next step", false, function()
					if Route then Route.i = math.min(Route.i + 1, #Route.steps) end
					redraw()
				end)
			end
		end
	end
	if Route.failed and not B.going then
		line(block(nil, 4), string.format("The teleport to step %d did not work, so you are back where you were. Try again, or follow the arrow.", Route.failed), { TextSize = 14, TextColor3 = WARN })
	end
	local r = row(block(nil, 2), 34)
	local b = button(r, { Size = UDim2.new(0.68, -3, 0, 32) }, "", true, take)
	if B.going then
		b.Set(B.going == "wait" and "Waits for your catch" or "Teleporting", false)
	elseif go then
		b.Set(Route.steps[go].gear and "Teleport to the shop" or "Teleport to step " .. go)
	else
		b.Set("Follow the arrow", false)
	end
	button(r, { Size = UDim2.new(0.32, -3, 0, 32), Position = UDim2.new(0.68, 3, 0, 0) }, "Stop", false, function()
		B.going = B.going == "go" and B.going or nil
		stopRoute()
	end)
	if a ~= B.here and a.got < a.all then
		line(block(nil, 4), "What you catch there", { FontFace = face("Bold"), TextSize = 15 })
		drawFish(a, missing(a))
	end
end

local function draw()
	dirty = false
	B.targets, B.live, B.hovered = {}, {}, nil
	order = 0
	local keep = body.CanvasPosition
	for _, o in body:GetChildren() do
		if not o:IsA("UIListLayout") and not o:IsA("UIPadding") then o:Destroy() end
	end
	tally.Text = total.got .. " / " .. total.all
	for name, t in tabs do
		t.label.TextColor3 = name == B.view and T.accent or T.sub
		t.line.Visible = name == B.view
	end
	local ok, e = pcall(B.view == "Places" and drawPlaces or B.view == "Route" and drawRoute or drawHere)
	if not ok then log("draw error", e) end
	body.CanvasPosition = keep
	for _, f in B.live do pcall(f) end
end

local function fold()
	window.Size = UDim2.fromOffset(W, B.folded and HEAD or tall)
	body.Visible, foot.Visible = not B.folded, not B.folded
	foldLabel.Text = B.folded and "+" or "-"
	place()
end
local function build()
	T = look()
	GOOD = T.light and Color3.fromRGB(26, 122, 66) or Color3.fromRGB(126, 226, 142)
	WARN = T.light and Color3.fromRGB(158, 92, 0) or Color3.fromRGB(247, 194, 104)
	if window then window:Destroy() end
	B.fixed = {}
	window = make("Frame", { Active = true, Size = UDim2.fromOffset(W, H), Parent = gui })
	B.window = window
	getmetatable(main().ui).dress(window, 14)
	window.BackgroundTransparency = math.max(T.glass or 0, 0.08)
	window:FindFirstChildOfClass("UIGradient").Color = ColorSequence.new(T.base, T.deep)
	scale = make("UIScale", { Parent = window })
	local head = make("Frame", { Size = UDim2.new(1, 0, 0, HEAD), BackgroundTransparency = 1, Parent = window })
	title = text({ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -150, 1, 0), Text = "Bestiary guide", FontFace = face("Bold"), TextSize = 17, Parent = head })
	tally = text({ Position = UDim2.new(1, -136, 0, 0), Size = UDim2.new(0, 92, 1, 0), TextSize = 15, TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Right, Parent = head })
	foldLabel = text({ Position = UDim2.new(1, -38, 0, 5), Size = UDim2.fromOffset(30, 30), Text = "-", FontFace = face("Bold"), TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Parent = head })
	local fx, fy, sx, sy
	hot(head, function(x, y) fx, fy, sx, sy = x, y, window.Position.X.Offset, window.Position.Y.Offset end, B.fixed, {
		move = function(x, y)
			saved.x, saved.y = sx + x - fx, sy + y - fy
			place()
			saved.x, saved.y = window.Position.X.Offset, window.Position.Y.Offset
		end, release = save })
	hot(foldLabel, function()
		B.folded = not B.folded
		fold()
		save()
	end, B.fixed)
	body = make("ScrollingFrame", { Active = true, Position = UDim2.fromOffset(10, HEAD), Size = UDim2.new(1, -14, 1, -HEAD - FOOT - 4), BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4, ScrollBarImageColor3 = T.sub, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = window }, {
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5) }), make("UIPadding", { PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 6) }) })
	B.body = body
	foot = make("Frame", { Position = UDim2.new(0, 10, 1, -FOOT), Size = UDim2.new(1, -20, 0, FOOT - 4), BackgroundTransparency = 1, Parent = window })
	tabs = {}
	for i, name in { "Here", "Places", "Route" } do
		local f = make("Frame", { Position = UDim2.fromScale((i - 1) / 3, 0), Size = UDim2.fromScale(1 / 3, 1), BackgroundTransparency = 1, Parent = foot })
		local t = text({ Size = UDim2.fromScale(1, 1), Text = name, FontFace = face("Bold"), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Parent = f })
		tabs[name] = { label = t, line = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.fromOffset(44, 2), BackgroundColor3 = T.accent, Parent = f }) }
		hot(f, function() open(name) end, B.fixed)
	end
	fold()
	dirty = true
end

---------------------------------------------------------------- input and clock

-- Clicks run on their own hit test, because button events get lost at times under Orchard.
local function over(o, x, y)
	local p, s = o.AbsolutePosition, o.AbsoluteSize
	return x >= p.X and x <= p.X + s.X and y >= p.Y and y <= p.Y + s.Y
end
local function hit(x, y)
	local ui, book = main().ui, G.FischBestiary
	if book and book.alive and book.open or getmetatable(ui).Covers(ui, x, y) then return nil end
	y -= GuiService:GetGuiInset().Y
	if not over(window, x, y) then return nil end
	if not B.folded and over(body, x, y) then
		-- Buttons win over the card they sit on.
		local low
		for i = #B.targets, 1, -1 do
			local t = B.targets[i]
			if over(t.obj, x, y) then
				if not t.low then return t end
				low = low or t
			end
		end
		return low
	end
	for i = #B.fixed, 1, -1 do
		local t = B.fixed[i]
		if (not B.folded or t.obj ~= foot and not t.obj:IsDescendantOf(foot)) and over(t.obj, x, y) then return t end
	end
end
B.hit = hit
function B.mouseAt()
	local m = UIS:GetMouseLocation()
	return m.X, m.Y
end
local held, changedAt, active = false, 0, nil
local function press()
	held, changedAt = true, os.clock()
	local x, y = B.mouseAt()
	active = hit(x, y)
	if active then active.press(x, y) end
end
local function release()
	local was = active
	held, changedAt, active = false, os.clock(), nil
	if was and was.release then was.release() end
end
B.press, B.release = press, release
on(UIS.InputBegan, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 and (not held or os.clock() - changedAt > 0.08) then press() end
end)
on(UIS.InputEnded, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 and held then release() end
end)

local sign, nextLook, nextStep, showed = nil, 0, 0, false
on(RunService.Heartbeat, function()
	local A = main()
	if not A or not A.alive or not A.ui then return end
	local now = os.clock()
	local down = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	if down ~= held and now - changedAt > 0.05 then
		if down then press() else release() end
	end
	local x, y = B.mouseAt()
	if held and active and active.move then active.move(x, y) end
	local t = hit(x, y)
	if t ~= B.hovered then
		if B.hovered and B.hovered.hover then pcall(B.hovered.hover, false) end
		B.hovered = t
		if t and t.hover then t.hover(true) end
	end
	-- A harpoon gun hides the cursor. It shows while you point at the panel.
	local dot = player.PlayerGui:FindFirstChild("HarpoonCrosshair")
	if t and not UIS.MouseIconEnabled then
		UIS.MouseIconEnabled, showed = true, true
	elseif not t and showed then
		showed = false
		if dot and dot.Enabled then UIS.MouseIconEnabled = false end
	end
	if T ~= look() then build() end
	if now > nextStep then
		nextStep = now + 0.2
		follow()
		if not B.folded and Route then
			for _, f in B.live do pcall(f) end
		end
	end
	if now > nextLook then
		nextLook = now + 1.5
		count()
		B.here = whereNow()
		-- Asked once for each copy of the main script, and again after a failure.
		if not A.ease.ready and (B.asked ~= A.ease or now > (B.askAgain or math.huge)) then
			local ease = A.ease
			B.asked, B.askAgain = ease, nil
			task.spawn(function()
				local ok, e = pcall(ease.build)
				wake()
				if ok or B.asked ~= ease then return end
				log("places failed", e)
				B.askAgain = os.clock() + 10
			end)
		end
		local new = table.concat({ B.here.name, total.got, RS.world.cycle.Value, RS.world.weather.Value, tostring(Season.get(player)), tostring(A.ease), tostring(A.ease.ready), tostring(target()) }, "|")
		if new ~= sign then
			sign = new
			placesAt = -100
			dirty = true
		elseif not B.folded then
			for _, f in B.live do pcall(f) end
		end
	end
	if not B.folded then
		local need = math.clamp(math.ceil(body.UIListLayout.AbsoluteContentSize.Y / scale.Scale) + HEAD + FOOT + 12, 200, H)
		if need ~= tall then
			tall = need
			fold()
		end
	end
	if dirty and not B.folded then draw() elseif dirty then tally.Text = total.got .. " / " .. total.all end
end)
on(gui:GetPropertyChangedSignal("AbsoluteSize"), function() place() end)

-- For tests and other scripts.
B.busy = busy
B.areas, B.byName, B.rank, B.stepsTo, B.start, B.stop, B.take, B.target, B.show = areas, byName, rank, stepsTo, startRoute, stopRoute, take, target, open
function B.unload()
	if not B.alive then return end
	B.alive, B.going = false, nil
	pcall(function() if mark then mark.Hide() end end)
	for _, c in B.conns do pcall(function() c:Disconnect() end) end
	gui:Destroy()
end

count()
B.here = whereNow()
build()
notify("Bestiary guide is on the right side")
log("loaded", #areas, "areas")
