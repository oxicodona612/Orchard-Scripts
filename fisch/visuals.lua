-- Fisch visuals. Changes what you see on your own screen, nothing else.
-- Roblox, Luau, Orchard + Graft. Press End to open the menu, PageDown to turn the effects off and on, PageUp to hide the HUD.

if game.PlaceId ~= 16732694052 then return warn("[visuals] this is not Fisch") end
local function wake() setthreadidentity(2) setthreadidentity(8) end
wake()
-- true = a new copy takes over, so the slowest switch stays as it is
if getgenv().FischVisuals then pcall(getgenv().FischVisuals.unload, true) end

local Lighting, RS = game:GetService("Lighting"), game:GetService("ReplicatedStorage")
local UIS, RunService = game:GetService("UserInputService"), game:GetService("RunService")
local Http, Materials = game:GetService("HttpService"), game:GetService("MaterialService")
local Terrain = workspace.Terrain
local FILE = "fisch_visuals.json"

local V = { alive = true, conns = {}, log = {}, cfg = { on = true, look = "Natural", strength = 100, light = true, materials = true, water = true, clouds = true, lamps = true, snow = true, wet = true, glow = true, photo = true, lens = false, realsky = false, city = "", skyshift = 0, reelfx = true, shakefx = true, catchfx = true, castfx = true, plates = false, hidemsg = true, rodfx = true, bodyfx = true, soulfx = true, aurafx = true, snowfx = true, waterfx = true, hourfx = true, nightfx = true, maxq = true } }
getgenv().FischVisuals = V
pcall(function()
	for k, v in Http:JSONDecode(readfile(FILE)) do
		if type(v) == type(V.cfg[k]) then V.cfg[k] = v end
	end
end)
local cfg = V.cfg
-- hidden and compare are temporary. They are never saved, so the next load starts with your settings.
V.hidden, V.compare, V.cleaned = false, false, false
local function active() return V.alive and cfg.on and not V.hidden end
local function log(...) table.insert(V.log, table.concat({ ... }, " ")) end
local function on(signal, fn) table.insert(V.conns, signal:Connect(fn)) end

-- Clears a copy that broke while it was starting. The full version at the end of this file takes its place.
function V.unload()
	V.alive = false
	for _, c in V.conns do pcall(function() c:Disconnect() end) end
	wake()
	local okUi, ui = pcall(function() return gethui() end)
	for _, home in { okUi and ui or game:GetService("CoreGui"), game.Players.LocalPlayer.PlayerGui, workspace } do
		for _, d in home:GetChildren() do if d.Name:find("^FischVisuals") then pcall(d.Destroy, d) end end
	end
end

---------------------------------------------------------------- the real sky outside

-- Your own clock moves the sun. With a city, Open-Meteo (free, no account) adds sunrise, sunset and the weather there.
-- Only the city name you typed goes out, and only while this is on.
local Sky = { on = false, rain = 0, snow = 0, fog = 0, turn = 0, next = 0 }
V.sky = Sky
do
	local WORDS = { [0] = "Clear", "Mostly clear", "Partly cloudy", "Overcast", [45] = "Fog", [48] = "Fog", [51] = "Drizzle", [53] = "Drizzle", [55] = "Drizzle", [56] = "Drizzle", [57] = "Drizzle",
		[61] = "Light rain", [63] = "Rain", [65] = "Heavy rain", [66] = "Icy rain", [67] = "Icy rain", [71] = "Light snow", [73] = "Snow", [75] = "Heavy snow", [77] = "Snow",
		[80] = "Showers", [81] = "Showers", [82] = "Heavy showers", [85] = "Snow showers", [86] = "Snow showers", [95] = "Thunderstorm", [96] = "Thunderstorm", [99] = "Thunderstorm" }
	local HEAVY = { [65] = true, [67] = true, [75] = true, [82] = true, [86] = true, [95] = true, [96] = true, [99] = true }
	local function clear()
		Sky.place, Sky.offset, Sky.rise, Sky.set, Sky.lat, Sky.cloud, Sky.word = nil, nil, nil, nil, nil, nil, nil
		Sky.rain, Sky.snow, Sky.fog = 0, 0, 0
	end
	-- Hours into the real day, 0 to 24, and the day of the year.
	function Sky.now()
		local d = DateTime.now()
		local shift = Sky.offset
		if not shift then
			local l = d:ToLocalTime()
			shift = DateTime.fromUniversalTime(l.Year, l.Month, l.Day, l.Hour, l.Minute, l.Second).UnixTimestamp - d.UnixTimestamp + cfg.skyshift * 3600
		end
		local t = d.UnixTimestamp + shift
		return t % 86400 / 3600, os.date("!*t", t).yday
	end
	-- The real hour as a game hour. The sun rises at 6 and sets at 18 in the game.
	function Sky.hour()
		local h, day = Sky.now()
		local rise, set = Sky.rise, Sky.set
		if not rise then
			-- No city yet, so this is a guess for the middle of the northern half of the world.
			local tilt = 0.409 * math.sin(2 * math.pi / 365 * day - 1.39)
			local half = math.acos(math.clamp(-math.tan(math.rad(40)) * math.tan(tilt), -0.95, 0.95)) * 12 / math.pi
			rise, set = 12.2 - half, 12.2 + half
		end
		local long = set - rise
		if h >= rise and h <= set then return 6 + (h - rise) / long * 12 end
		return (18 + (h - set) % 24 / (24 - long) * 12) % 24
	end
	-- The game builds its light in steps: 0 day or night, 500 the area, 1000 the weather. The real hour goes in after the
	-- first one, so each area picks its own day or night look by your time.
	function Sky.start(t)
		local L = t.Lighting
		L.ClockTime = Sky.hour()
		L.Brightness = math.cos(L.ClockTime * math.pi / 12 + math.pi) + 2
		L.Ambient = (L.ClockTime < 6.5 or L.ClockTime >= 18) and Color3.fromRGB(140, 142, 222) or Color3.fromRGB(138, 138, 138)
	end
	-- Real weather takes the place of the game's own weather light.
	function Sky.keep(t)
		Sky.saved = nil
		if not Sky.cloud then return end
		Sky.saved = {}
		for k, v in t do Sky.saved[k] = table.clone(v) end
	end
	function Sky.back(t)
		if not Sky.saved then return end
		for k, v in Sky.saved do
			for key, value in v do t[k][key] = value end
		end
		Sky.saved = nil
	end
	function Sky.apply(t)
		local L, C, A = t.Lighting, t.ColorCorrectionEffect, t.Atmosphere
		-- Caves and areas that are always dark set their own hour.
		Sky.on = math.abs(L.ClockTime - Sky.hour()) < 0.05
		local c = Sky.on and Sky.cloud
		if not c then return end
		t.Clouds.Cover = c < 0.08 and 0 or 0.3 + 0.62 * c
		t.Clouds.Density = c < 0.08 and 0 or 0.25 + 0.5 * c
		t.Clouds.Color = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(150, 157, 170), math.max(c * c * 0.5, Sky.rain))
		L.Brightness *= 1 - 0.55 * c * c
		t.SunRaysEffect.Intensity *= 1 - 0.9 * c
		A.Haze += 1.1 * c * c + 3.5 * Sky.fog + Sky.rain + Sky.snow
		A.Density += 0.18 * Sky.fog + 0.05 * math.max(Sky.rain, Sky.snow)
		C.Saturation -= 0.05 * c
	end
	local function get(url)
		local body = game:HttpGet(url)
		wake()
		return Http:JSONDecode(body)
	end
	local function clock(s)
		local h, m = tostring(s):match("T(%d+):(%d+)")
		return h and tonumber(h) + tonumber(m) / 60
	end
	function Sky.fetch()
		Sky.turn += 1
		local turn, name = Sky.turn, cfg.city
		Sky.next = os.clock() + 900
		if not cfg.realsky or name == "" then clear() Sky.note = nil return end
		task.spawn(function()
			wake()
			local ok, e = pcall(function()
				if Sky.name ~= name then
					local found = get("https://geocoding-api.open-meteo.com/v1/search?count=1&format=json&name=" .. Http:UrlEncode(name)).results
					if turn ~= Sky.turn then return end
					if not found or not found[1] then
						clear()
						Sky.name, Sky.note = nil, "City not found"
						return
					end
					Sky.name, Sky.spot = name, found[1]
				end
				local at = Sky.spot
				local w = get(string.format("https://api.open-meteo.com/v1/forecast?latitude=%.2f&longitude=%.2f&current=cloud_cover,weather_code&daily=sunrise,sunset&timezone=auto&forecast_days=1", at.latitude, at.longitude))
				if turn ~= Sky.turn then return end
				local code = w.current.weather_code
				local rise, set = clock(w.daily.sunrise[1]), clock(w.daily.sunset[1])
				Sky.rise, Sky.set = nil, nil
				-- Near the poles the sun can stay up or down all day.
				if rise and set and set - rise > 0.5 and set - rise < 23.5 then Sky.rise, Sky.set = rise, set end
				Sky.offset, Sky.cloud, Sky.word = w.utc_offset_seconds, w.current.cloud_cover / 100, WORDS[code] or "Clear"
				Sky.place, Sky.note = at.name .. (at.country and ", " .. at.country or ""), nil
				local much = HEAVY[code] and 1 or (code == 61 or code == 71 or code < 60) and 0.35 or 0.65
				Sky.snow = (code >= 71 and code <= 77 or code == 85 or code == 86) and much or 0
				Sky.rain = code >= 51 and Sky.snow == 0 and much or 0
				Sky.fog = (code == 45 or code == 48) and 1 or 0
			end)
			if turn ~= Sky.turn or not V.alive then return end
			wake()
			if not ok then
				Sky.next, Sky.note = os.clock() + 120, "No answer, trying again soon"
				log("sky:", tostring(e))
			end
			V.refresh(3)
		end)
	end
	function V.setCity(name)
		cfg.city = tostring(name):match("^%s*(.-)%s*$")
		clear()
		Sky.name, Sky.note = nil, cfg.city ~= "" and "Looking it up" or nil
		V.save()
		Sky.fetch()
		V.refresh(1)
	end
	-- The time and weather in words, for a menu.
	function V.skyText()
		if not cfg.realsky then return "Off", cfg.city == "" and "None" or cfg.city end
		local h = Sky.now()
		return string.format("%02d:%02d%s", h // 1, h % 1 * 60 // 1, Sky.word and ", " .. Sky.word or ""), Sky.note or Sky.place or "None"
	end
end

---------------------------------------------------------------- the looks

-- Added on top of what the game wants for the place, the weather and the hour.
local LOOKS = {
	Natural = { fill = 0.55, sun = 1.15, exposure = 0.12, contrast = 0.10, saturation = 0.10, haze = 0.8, glare = 0.15, bloom = 0.10, rays = 0.05, warm = Color3.fromRGB(18, 12, 4) },
	Vivid = { fill = 0.60, sun = 1.20, exposure = 0.18, contrast = 0.16, saturation = 0.32, haze = 0.4, glare = 0.15, bloom = 0.20, rays = 0.08, warm = Color3.fromRGB(16, 10, 6) },
	-- Like a camera: deep shadows, calm colors, air between you and the horizon.
	Photo = { fill = 0.34, sun = 1.3, exposure = 0.16, contrast = 0.17, saturation = 0.04, haze = 1.4, glare = 0.3, bloom = 0.05, rays = 0.10, warm = Color3.fromRGB(26, 16, 2) },
	Cinematic = { fill = 0.42, sun = 1.25, exposure = 0.10, contrast = 0.22, saturation = -0.02, haze = 1.6, glare = 0.45, bloom = 0.30, rays = 0.14, warm = Color3.fromRGB(34, 20, 4), focus = 170 },
}
if not LOOKS[cfg.look] then cfg.look = "Natural" end

local Controller = require(RS.client.legacyControllers.LightingController)
wake()

-- This Roblox build has no Atmosphere.StartDistance. The game sets it anyway and its whole update stops there.
local noStart = not pcall(function() return Controller.ObjectMap.Atmosphere.StartDistance end)

-- The game asks this for its lighting. It runs last, so zones, storms and nights keep their own mood.
local function shade(t)
	if noStart then t.Atmosphere.StartDistance = nil end
	if not active() then return t end
	if cfg.realsky then Sky.apply(t) end
	local look, k = LOOKS[cfg.look], cfg.strength / 100
	local L, C, A, B, S = t.Lighting, t.ColorCorrectionEffect, t.Atmosphere, t.BloomEffect, t.SunRaysEffect
	local dark = L.ClockTime < 6.5 or L.ClockTime >= 18
	-- Caves and nights keep more of the fill light, so you still see where you walk.
	local fill = 1 - (1 - look.fill) * k * (dark and 0.35 or 1)
	L.Ambient = Color3.new(L.Ambient.R * fill, L.Ambient.G * fill, L.Ambient.B * fill)
	-- Daylight is bright enough. More exposure burns out snow and sand.
	L.ExposureCompensation += (dark and look.exposure or -0.06) * k
	if not dark then
		L.Brightness *= 1 + (look.sun - 1) * k
		L.ColorShift_Top = L.ColorShift_Top:Lerp(look.warm, k > 1 and 1 or k)
	end
	C.Contrast += look.contrast * k
	C.Saturation += look.saturation * k
	A.Haze += look.haze * k
	A.Glare += look.glare * k
	B.Intensity += look.bloom * k
	B.Size = math.max(B.Size, 24 + 16 * k)
	B.Threshold = math.max(B.Threshold, dark and 1.1 or 1.8)
	if look.focus then
		local D = t.DepthOfFieldEffect
		D.InFocusRadius = math.min(D.InFocusRadius, look.focus)
		D.FarIntensity = math.min(D.FarIntensity, 0.45)
	end
	if V.cleaned then
		-- Sharp on you, soft behind you, like a portrait lens.
		local D, char = t.DepthOfFieldEffect, game.Players.LocalPlayer.Character
		if char then D.FocusDistance = (workspace.CurrentCamera.CFrame.Position - char:GetPivot().Position).Magnitude end
		D.InFocusRadius, D.FarIntensity, D.NearIntensity = 35, 0.4, 0.15
	end
	S.Intensity += look.rays * k
	if cfg.water then t.Terrain.WaterWaveSize = math.max(t.Terrain.WaterWaveSize, 0.22) end
	if cfg.clouds and t.Clouds.Cover == 0 and not (cfg.realsky and Sky.on and Sky.cloud) then
		t.Clouds.Cover, t.Clouds.Density = 0.55, 0.45
	end
	return t
end
local steps = {}
for at, name in { [100] = "start", [999] = "keep", [1001] = "back" } do
	table.insert(steps, Controller.HookLighting:BindAtPriority(at, function(t)
		if active() and cfg.realsky then pcall(Sky[name], t) end
		return t
	end))
end
local hook = Controller.HookLighting:BindAtPriority(1e6, function(t)
	local ok, r = pcall(shade, t)
	return ok and r or t
end)
local function refresh(time)
	local ok, e = pcall(Controller.UpdateLighting, time or 0.6)
	wake()
	if not ok then log("refresh:", tostring(e)) end
end

---------------------------------------------------------------- engine switches

-- Every value the game had is kept here and put back when a switch goes off.
local kept = { materials = getgenv().FischVisualsKept }
getgenv().FischVisualsKept = nil
V.refresh = refresh
local function read(obj, key)
	local ok, v = pcall(function() return obj[key] end)
	if ok then return true, v end
	return pcall(gethiddenproperty, obj, key)
end
local function write(obj, key, value)
	-- Some of these freeze the game for seconds, even when the value stays the same.
	local had, was = read(obj, key)
	if had and was == value then return true end
	if not pcall(function() obj[key] = value end) then
		local ok, e = pcall(sethiddenproperty, obj, key, value)
		if not ok then log(key, tostring(e)) return false end
	end
	local ok, now = read(obj, key)
	return ok and (now == value or type(value) == "number" and math.abs(now - value) < 0.01)
end
local function engine(group, active, list)
	kept[group] = kept[group] or {}
	local all = true
	for _, e in list do
		local key = e[2]
		if active then
			if kept[group][key] == nil then
				local ok, v = read(e[1], key)
				if ok then kept[group][key] = { v } end
			end
			if kept[group][key] then all = write(e[1], key, e[3]) and all else all = false end
		elseif kept[group][key] then
			write(e[1], key, kept[group][key][1])
			kept[group][key] = nil
		end
	end
	return all
end

-- Photo textures. Every part that uses one of these materials gets the photo version, in the color the game gave it.
-- The images are free ones from ambientCG (CC0) in workspace/fisch_textures.
local PHOTOS = {
	{ "snowy", "Snow", 11, true }, { "wood", "Wood", 8 }, { "planks", "WoodPlanks", 9 }, { "rock", "Slate", 14, true },
	{ "pebble", "Pebble", 8, true }, { "beach", "Sand", 11, true }, { "concrete", "Concrete", 12 }, { "brick", "Brick", 8 },
	{ "lawn", "Grass", 8, true }, { "metal", "Metal", 8 }, { "plate", "DiamondPlate", 6 },
}
local photos = {}
local function photo(want)
	local all = true
	for _, e in PHOTOS do
		local key, material = e[1], Enum.Material[e[2]]
		local p = photos[key]
		if want and not p then
			local base = "fisch_textures/fvtex_" .. key
			local ok, err = pcall(function()
				local v = Instance.new("MaterialVariant")
				v.Name, v.BaseMaterial, v.StudsPerTile = "NyxPhoto_" .. key, material, e[3]
				if e[4] then v.MaterialPattern = Enum.MaterialPattern.Organic end
				v.ColorMap = getcustomasset(base .. "_color.jpg")
				v.NormalMap = getcustomasset(base .. "_normal.jpg")
				v.RoughnessMap = getcustomasset(base .. "_rough.jpg")
				if isfile(base .. "_metal.jpg") then v.MetalnessMap = getcustomasset(base .. "_metal.jpg") end
				wake()
				v.Parent = Materials
				photos[key] = { v = v, old = Materials:GetBaseMaterialOverride(material) }
			end)
			wake()
			if not ok then log("photo", key, tostring(err)) end
			p = photos[key]
		end
		if p and p.on ~= want then
			local ok, err = pcall(Materials.SetBaseMaterialOverride, Materials, material, want and p.v.Name or p.old)
			if ok then p.on = want else log("photo", key, tostring(err)) end
		end
		if want and not (p and p.on) then all = false end
	end
	return all
end
local function unphoto()
	photo(false)
	for _, p in photos do p.v:Destroy() end
	table.clear(photos)
end

V.works, V.noStart = {}, noStart
local function apply()
	wake()
	local a = active()
	V.works.light = engine("light", a and cfg.light, {
		{ Lighting, "Technology", Enum.Technology.Future },
		{ Lighting, "LightingStyle", Enum.LightingStyle.Realistic },
		{ Lighting, "ShadowSoftness", 0.15 },
	})
	if not V.swap then V.works.materials = engine("materials", a and cfg.materials, {
		{ Materials, "Use2022Materials", true },
		-- Full detail models at every distance.
		{ settings().Rendering, "MeshPartDetailLevel", Enum.MeshPartDetailLevel.Level04 },
	}) end
	if V.lens then V.lens.Enabled = a and cfg.lens end
	V.works.photo = photo(a and cfg.photo)
	V.works.water = engine("water", a and cfg.water, {
		{ Terrain, "WaterReflectance", 0.85 },
		{ Terrain, "WaterTransparency", 0.8 },
	})
end

-- Lamps near you cast real shadows. Eight at once keeps the frame rate up.
local lamps, lit = {}, {}
local function known(d) if d:IsA("Light") and d.Name ~= "VisualsGlow" then lamps[d] = true end end
local function dim()
	for d in lit do pcall(function() d.Shadows = false end) end
	table.clear(lit)
end
local function light()
	local cam = workspace.CurrentCamera
	if not (active() and cfg.lamps and cam) then return dim() end
	local at, near = cam.CFrame.Position, {}
	for d in lamps do
		local p = d.Parent
		if not p or not d:IsDescendantOf(workspace) then
			lamps[d], lit[d] = nil, nil
		elseif d.Enabled and (lit[d] or not d.Shadows) then
			local pos = p:IsA("BasePart") and p.Position or p:IsA("Attachment") and p.WorldPosition
			local far = pos and (pos - at).Magnitude
			if far and far < 140 then table.insert(near, { far, d }) end
		end
	end
	table.sort(near, function(x, y) return x[1] < y[1] end)
	local keep = {}
	for i = 1, math.min(8, #near) do keep[near[i][2]] = true end
	for d in lit do if not keep[d] then d.Shadows = false lit[d] = nil end end
	for d in keep do if not lit[d] then d.Shadows = true lit[d] = true end end
end

---------------------------------------------------------------- surfaces

-- Snow that is really snow, wet wood and stone in the rain, and fairy lights that light what is around them.
local WETS = {}
for _, n in { "Wood", "WoodPlanks", "Slate", "Concrete", "Brick", "Cobblestone", "Pebble", "Rock", "Basalt", "Granite", "Marble", "Metal", "DiamondPlate", "CorrodedMetal", "Pavement", "Asphalt", "RoofShingles", "Limestone" } do
	pcall(function() WETS[Enum.Material[n]] = true end)
end
local Zones = require(RS.client.legacyControllers.ZoneController)
wake()
local S = { list = {}, seen = {}, snow = {}, wet = {}, glow = {}, dry = {} }
V.surfaces = S
local function sort(d)
	if not d:IsA("BasePart") or S.seen[d] or d.Transparency > 0.9 then return end
	local kind
	if d.Material == Enum.Material.Sand or d.Material == Enum.Material.Snow then
		local _, sat, val = d.Color:ToHSV()
		if sat < 0.12 and val > 0.65 then kind = "snow" end
	elseif d.Material == Enum.Material.Grass or d.Material == Enum.Material.LeafyGrass then
		-- White leaves carry snow. With the grass texture they look grainy.
		local _, sat, val = d.Color:ToHSV()
		if sat < 0.12 and val > 0.65 then kind = "snow" end
	elseif d.Material == Enum.Material.Neon then
		local s = d.Size
		if math.max(s.X, s.Y, s.Z) < 10 and not d:FindFirstChildWhichIsA("Light", true) then kind = "glow" end
	elseif WETS[d.Material] then
		kind = "wet"
	end
	if not kind then return end
	local m = d:FindFirstAncestorWhichIsA("Model")
	if m and m:FindFirstChildOfClass("Humanoid") or d:FindFirstAncestorOfClass("Tool") or d:IsDescendantOf(workspace.zones) then return end
	S.seen[d] = true
	table.insert(S.list, { d, kind })
end
local function raining()
	local zone = Zones.CurrentZone
	local under = zone and zone:FindFirstChild("underground")
	if under and under.Value then return false end
	if active() and cfg.realsky and Sky.on and Sky.rain > 0 then return true end
	local w = (RS.world.weather.Value .. " " .. RS.world.clientWeather.Value):lower()
	return (w:find("rain") or w:find("storm") or w:find("squall") or w:find("hurricane")) ~= nil
end
-- Under a roof things stay dry.
local ray = RaycastParams.new()
local function covered(d)
	if S.dry[d] == nil then
		ray.FilterDescendantsInstances = { d, workspace.zones }
		S.dry[d] = workspace:Raycast(d.Position + Vector3.new(0, d.Size.Y / 2 + 0.2, 0), Vector3.new(0, 45, 0), ray) ~= nil
	end
	return S.dry[d]
end
-- Each returns true when it changed the part.
local function snow(d, want)
	local old = S.snow[d]
	if want and not old then
		S.snow[d] = { d.Material, d.Color }
		d.Material = Enum.Material.Snow
		d.Color = Color3.new(d.Color.R * 0.85, d.Color.G * 0.885, d.Color.B * 0.94)
		return true
	elseif not want and old then
		d.Material, d.Color = old[1], old[2]
		S.snow[d] = nil
		return true
	end
end
local function wet(d, want)
	local old = S.wet[d]
	if want and not old then
		if covered(d) then return end
		S.wet[d] = d.Reflectance
		d.Reflectance = math.max(d.Reflectance, 0.13)
		return true
	elseif not want and old then
		d.Reflectance = old
		S.wet[d] = nil
		return true
	end
end
local function glow(near)
	table.sort(near, function(a, b) return a[1] < b[1] end)
	local keep = {}
	for i = 1, math.min(24, #near) do keep[near[i][2]] = true end
	for d, l in S.glow do if not keep[d] then l:Destroy() S.glow[d] = nil end end
	for d in keep do
		if not S.glow[d] then
			local s = d.Size
			local l = Instance.new("PointLight")
			l.Name = "VisualsGlow"
			l.Color, l.Shadows = d.Color, false
			l.Range = 7 + math.min(math.max(s.X, s.Y, s.Z), 6)
			l.Brightness = 0.9
			l.Parent = d
			S.glow[d] = l
		end
	end
end
local function pass()
	S.dirty = false
	local a, cam = active(), workspace.CurrentCamera
	local doSnow, doWet, doGlow = a and cfg.snow, a and cfg.wet and raining(), a and cfg.glow
	local at, near, changed, i = cam.CFrame.Position, {}, 0, 1
	S.raining = doWet
	while i <= #S.list do
		local e = S.list[i]
		local d = e[1]
		if not d:IsDescendantOf(workspace) then
			S.list[i] = S.list[#S.list]
			S.list[#S.list] = nil
			S.seen[d], S.dry[d] = nil, nil
			snow(d, false)
			wet(d, false)
			continue
		end
		local hit
		if e[2] == "snow" then
			hit = snow(d, doSnow)
		else
			local far = (d.Position - at).Magnitude - d.Size.Magnitude / 2
			if e[2] == "wet" then
				-- The gap between 200 and 240 stops parts at the edge from switching back and forth.
				hit = wet(d, doWet and far < (S.wet[d] and 240 or 200))
			elseif doGlow and far < 90 and d.Transparency < 0.9 then
				table.insert(near, { far, d })
			end
		end
		if hit then changed += 1 end
		if hit and changed % 100 == 0 or i % 500 == 0 then
			task.wait()
			wake()
			if S.dirty or not V.alive then return end
			at = cam.CFrame.Position
		end
		i += 1
	end
	glow(near)
end
local function surfaces()
	while V.alive do
		wake()
		local ok, e = pcall(pass)
		if not ok and S.err ~= e then S.err = e log("surfaces:", tostring(e)) end
		local t0 = os.clock()
		while V.alive and not S.dirty and os.clock() - t0 < 1.5 do task.wait(0.1) end
	end
end
local function bare()
	for d in table.clone(S.snow) do pcall(snow, d, false) end
	for d in table.clone(S.wet) do pcall(wet, d, false) end
	glow({})
end

local function save() pcall(writefile, FILE, Http:JSONEncode(cfg)) end
V.save = save
local LIGHT_ONLY = { reelfx = true, shakefx = true, catchfx = true, castfx = true, plates = true, hidemsg = true, rodfx = true, bodyfx = true, soulfx = true, aurafx = true, snowfx = true, waterfx = true, hourfx = true, nightfx = true, maxq = true }
function V.set(key, value)
	cfg[key] = value
	-- The UI effects need no new lighting, so nothing freezes.
	if LIGHT_ONLY[key] then save() return V.draw() end
	S.dirty = true
	if key == "realsky" then Sky.fetch() end
	apply()
	refresh()
	light()
	save()
	if V.draw then V.draw() end
end

-- Off and on for a moment, without touching your settings.
function V.flip(hidden)
	if hidden == nil then hidden = not V.hidden end
	V.hidden = hidden
	S.dirty = true
	apply()
	refresh(0.15)
	light()
	if V.draw then V.draw() end
end
-- Flips by itself every 3 seconds, so you see both looks.
function V.setCompare(state)
	V.compare = state
	V.nextFlip = os.clock() + 3
	V.flip(state)
end

-- Hides the HUD, the name tags and the top bar. The fishing and harpoon minigames stay visible.
local STAY = { reel = true, shakeui = true, harpoonMinigame = true, FischVisualsLens = true }
local veiled, SG = {}, game:GetService("StarterGui")
local function veil(g)
	if veiled[g] or not g.Enabled then return end
	veiled[g] = true
	g.Enabled = false
end
function V.clean(state)
	if state == V.cleaned then return end
	V.cleaned = state
	pcall(SG.SetCore, SG, "TopbarEnabled", not state)
	wake()
	if state then
		for _, g in game.Players.LocalPlayer.PlayerGui:GetDescendants() do
			if g:IsA("BillboardGui") or g:IsA("ScreenGui") and not STAY[g.Name] then pcall(veil, g) end
		end
		task.spawn(function()
			wake()
			for i, d in workspace:GetDescendants() do
				if i % 15000 == 0 then task.wait() wake() end
				if not V.cleaned then return end
				if d:IsA("BillboardGui") then pcall(veil, d) end
			end
		end)
	else
		for g in veiled do pcall(function() g.Enabled = true end) end
		table.clear(veiled)
	end
	refresh(0.3)
	if V.draw then V.draw() end
end

---------------------------------------------------------------- menu

local INK, PANEL, LINE = Color3.fromRGB(236, 241, 248), Color3.fromRGB(17, 21, 30), Color3.fromRGB(46, 55, 74)
local DIM, HOT = Color3.fromRGB(140, 152, 172), Color3.fromRGB(94, 196, 255)
local function build(class, props, kids)
	wake()
	local o = Instance.new(class)
	for k, v in props do if k ~= "Parent" then o[k] = v end end
	for _, c in kids or {} do wake() c.Parent = o end
	-- The game's performance setting turns off particles and trails. This tag is the game's own way to leave one alone.
	if class == "ParticleEmitter" or class == "Trail" then o:AddTag("IgnorePerformance") end
	wake()
	o.Parent = props.Parent
	return o
end
-- The executor sometimes loses its rights for a moment, so a failed build gets a second try.
local function make(class, props, kids)
	for _ = 1, 4 do
		local ok, o = pcall(build, class, props, kids)
		if ok then return o end
	end
	return build(class, props, kids)
end
local function round(r) return make("UICorner", { CornerRadius = UDim.new(0, r) }) end
local function text(parent, s, x, y, w, size, color, font)
	return make("TextLabel", { Parent = parent, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 20), Text = s, TextSize = size, TextColor3 = color, Font = font or Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left })
end
local okHost, host = pcall(function() return gethui() end)
if not okHost or not host then host = game:GetService("CoreGui") end
local gui = make("ScreenGui", { Name = "FischVisuals", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9500, Enabled = false, Parent = host })
local win = make("Frame", { Parent = gui, Active = true, Position = UDim2.new(1, -950, 0, 70), Size = UDim2.fromOffset(920, 690), BackgroundColor3 = PANEL }, { round(14), make("UIStroke", { Color = LINE, Thickness = 1.5 }) })
make("TextButton", { Parent = win, Modal = true, Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1) })
text(win, "Visuals", 20, 16, 150, 20, INK, Enum.Font.GothamBold)
local fps = text(win, "", 780, 16, 120, 13, DIM)
fps.TextXAlignment = Enum.TextXAlignment.Right

-- Darker corners, like a real lens. Sits under the game's own menus.
local lens = make("ScreenGui", { Name = "FischVisualsLens", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = -100, Enabled = false, Parent = game.Players.LocalPlayer.PlayerGui })
for _, side in { { 0, 0, 1, 0.3, 90 }, { 0, 0.72, 1, 0.28, 270 }, { 0, 0, 0.22, 1, 0 }, { 0.78, 0, 0.22, 1, 180 } } do
	make("Frame", { Parent = lens, Position = UDim2.fromScale(side[1], side[2]), Size = UDim2.fromScale(side[3], side[4]), BackgroundColor3 = Color3.new(), BorderSizePixel = 0 }, { make("UIGradient", { Rotation = side[5], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(0.5, 0.96), NumberSequenceKeypoint.new(1, 1) }) }) })
end
V.lens = lens
lens.Enabled = active() and cfg.lens

local hits, draws = {}, {}
local function target(obj, press, drag) table.insert(hits, { obj = obj, press = press, drag = drag }) end
-- Other menus read this list, so they always show the same switches.
V.list = {}
local group = "Look"
local function switch(name, note, key, y, x)
	x = x or 20
	table.insert(V.list, { group = group, name = name, note = note, key = key })
	text(win, name, x, y, 200, 14, INK)
	local sub = text(win, note, x, y + 17, 230, 11, DIM, Enum.Font.Gotham)
	local track = make("Frame", { Parent = win, Position = UDim2.fromOffset(x + 238, y + 7), Size = UDim2.fromOffset(42, 22) }, { round(11) })
	local knob = make("Frame", { Parent = track, Size = UDim2.fromOffset(16, 16), BackgroundColor3 = INK }, { round(8) })
	table.insert(draws, function()
		local lit = cfg[key]
		if key == "compare" then lit = V.compare elseif key == "clean" then lit = V.cleaned end
		track.BackgroundColor3 = lit and HOT or LINE
		knob.Position = UDim2.fromOffset(lit and 23 or 3, 3)
		local blocked = active() and cfg[key] and V.works[key] == false
		sub.Text = blocked and "The engine refused part of this" or note
	end)
	target(track, function()
		if key == "compare" then return V.setCompare(not V.compare) end
		if key == "clean" then return V.clean(not V.cleaned) end
		-- Changing a setting shows its effect right away.
		V.hidden, V.compare = false, false
		V.set(key, not cfg[key])
	end)
end
switch("Realistic look", "Master switch", "on", 50)
for i, name in { "Photo", "Natural", "Vivid", "Cinematic" } do
	local b = make("TextLabel", { Parent = win, Position = UDim2.fromOffset(20 + (i - 1) * 71, 98), Size = UDim2.fromOffset(67, 30), Text = name, TextSize = 12, Font = Enum.Font.GothamMedium }, { round(8) })
	table.insert(draws, function()
		b.BackgroundColor3 = cfg.look == name and HOT or LINE
		b.TextColor3 = cfg.look == name and PANEL or INK
	end)
	target(b, function() V.set("look", name) end)
end
local amount = text(win, "", 20, 140, 200, 13, INK)
local bar = make("Frame", { Parent = win, Position = UDim2.fromOffset(20, 166), Size = UDim2.fromOffset(280, 8), BackgroundColor3 = LINE }, { round(4) })
local full = make("Frame", { Parent = bar, BackgroundColor3 = HOT, Size = UDim2.fromScale(0.5, 1) }, { round(4) })
local grab = make("Frame", { Parent = win, Position = UDim2.fromOffset(14, 158), Size = UDim2.fromOffset(292, 24), BackgroundTransparency = 1 })
table.insert(draws, function()
	amount.Text = "Strength " .. cfg.strength .. "%"
	full.Size = UDim2.fromScale(cfg.strength / 150, 1)
end)
switch("Realistic lighting", "Newest light engine, soft shadows", "light", 196)
switch("Detailed materials", "Sharper wood, metal, sand and stone", "materials", 240)
switch("Glossy water", "Stronger reflections and waves", "water", 284)
switch("Real clouds", "Moving 3D clouds in clear weather", "clouds", 328)
switch("Lamp shadows", "The 8 nearest lamps cast shadows", "lamps", 372)
switch("Fresh snow", "Real snow instead of white sand", "snow", 416)
switch("Wet in the rain", "Wood and stone shine when it rains", "wet", 460)
switch("Glowing lights", "Fairy lights and neon light things up", "glow", 504)
switch("Photo textures", "Photo style wood, stone, snow and metal", "photo", 548)
switch("Camera lens", "Darker corners, like a real photo", "lens", 592)
group = "Fishing effects"
text(win, "Game UI", 320, 54, 200, 13, HOT, Enum.Font.GothamBold)
switch("Reel effects", "Glow, sparks and live progress", "reelfx", 82, 320)
switch("Shake effects", "Rings and bursts on the popups", "shakefx", 122, 320)
switch("Catch banner", "The fish, its size, odds and worth", "catchfx", 162, 320)
switch("Catch in the water", "Splashes, and the fish leaps to you", "castfx", 202, 320)
switch("Hide the game's message", "The one at the bottom on a catch", "hidemsg", 242, 320)
switch("Living rod", "Light, motes and a swing trail", "rodfx", 282, 320)
switch("Rod aura", "Mist in the main colors of your rod", "aurafx", 322, 320)
switch("Body motion", "You breathe and lean with the fight", "bodyfx", 362, 320)
switch("Souls", "They orbit you with the Black Fairy", "soulfx", 402, 320)
local show = make("TextLabel", { Parent = win, Position = UDim2.fromOffset(320, 448), Size = UDim2.fromOffset(280, 34), BackgroundColor3 = HOT, TextColor3 = PANEL, Text = "Preview the effects", TextSize = 13, Font = Enum.Font.GothamBold }, { round(8) })
target(show, function() V.show(false) V.preview() end)
group = "View"
text(win, "View", 320, 532, 200, 13, HOT, Enum.Font.GothamBold)
switch("Clean view", "Hides the HUD and name tags", "clean", 558, 320)
switch("Compare", "Flips the effects every 3 seconds", "compare", 602, 320)
group = "World"
text(win, "World", 620, 54, 200, 13, HOT, Enum.Font.GothamBold)
switch("Living snow", "Footprints, powder, breath and glitter", "snowfx", 82, 620)
switch("Living water", "Sun glitter, rain rings and wakes", "waterfx", 122, 620)
switch("Golden hours", "Warm low sun, cool blue nights", "hourfx", 162, 620)
switch("Night lights", "Lamp halos, motes, shooting stars", "nightfx", 202, 620)
switch("Top quality", "Highest Roblox graphics level", "maxq", 242, 620)
switch("Real life sky", "Your real time of day and weather", "realsky", 282, 620)
text(win, "End: menu.  PageDown: effects.  PageUp: clean view.", 20, 656, 400, 11, DIM, Enum.Font.Gotham)
local badge = make("TextLabel", { Parent = make("ScreenGui", { Name = "FischVisualsBadge", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9400, Parent = host }), Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.fromOffset(130, 28), BackgroundColor3 = PANEL, BackgroundTransparency = 0.15, TextSize = 13, Font = Enum.Font.GothamMedium }, { round(8) })
table.insert(draws, function()
	badge.Visible = V.compare or V.hidden
	badge.Text = V.hidden and "Effects off" or "Effects on"
	badge.TextColor3 = V.hidden and DIM or HOT
end)
function V.draw()
	wake()
	for _, d in draws do d() end
	if V.changed then pcall(V.changed) end
end

---------------------------------------------------------------- effects on the game's own UI

-- All of this is drawn on top in its own screen. The game's bars and buttons are only read, never moved.
local Tween, Player = game:GetService("TweenService"), game.Players.LocalPlayer
local FX = { err = {} }
V.fx = FX
local GLOW, RIPPLE = "rbxassetid://8697780388", "rbxassetid://6835970470"
-- The glow picture has square edges as a particle, so particles use the engine spark.
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local GOOD, BAD, GOLD = Color3.fromRGB(110, 255, 190), Color3.fromRGB(255, 104, 88), Color3.fromRGB(255, 208, 96)
for _, name in { "FischVisualsFx", "FischVisualsPretend" } do
	local old = host:FindFirstChild(name)
	while old do old:Destroy() old = host:FindFirstChild(name) end
end
local stage = make("ScreenGui", { Name = "FischVisualsFx", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true, DisplayOrder = 9000, Parent = host })
local function safe(name, fn, ...)
	wake()
	local ok, e = xpcall(fn, function(m) return tostring(m) .. " @ " .. debug.traceback(nil, 2):gsub("%s+", " ") end, ...)
	if not ok and FX.err[name] ~= e then FX.err[name] = e log(name .. ":", tostring(e)) end
end
-- Changing an object can hand control to the game and back, and that drops the executor rights. So every helper takes them again.
local function ease(o, t, props, style, dir)
	wake()
	local tw = Tween:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function look(o) wake() return o.AbsolutePosition - stage.AbsolutePosition, o.AbsoluteSize end
-- The rights sometimes drop between two reads, so a failed look gets a second try.
local function spot(o)
	local ok, p, s = pcall(look, o)
	if ok then return p, s end
	return look(o)
end
local function gone(o, t) task.delay(t, function() wake() pcall(o.Destroy, o) end) end

-- A ring that grows and fades.
local function ring(x, y, from, to, color, t, thick)
	local line = make("UIStroke", { Color = color, Thickness = thick or 3 })
	local f = make("Frame", { Parent = stage, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(from, from), BackgroundTransparency = 1, ZIndex = 5 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }), line })
	ease(f, t, { Size = UDim2.fromOffset(to, to) })
	ease(line, t, { Transparency = 1, Thickness = 0.5 })
	gone(f, t)
end
-- Soft sparks that fly out and fall.
local function sparks(x, y, n, color, reach, t)
	for _ = 1, n do
		local a, r, s = math.random() * math.pi * 2, reach * (0.45 + math.random() * 0.55), math.random(9, 17)
		local f = make("ImageLabel", { Parent = stage, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(s, s), BackgroundTransparency = 1, Image = GLOW, ImageColor3 = color:Lerp(Color3.new(1, 1, 1), math.random() * 0.6), ZIndex = 6 })
		ease(f, t, { Position = UDim2.fromOffset(x + math.cos(a) * r, y + math.sin(a) * r + reach * 0.25), Size = UDim2.fromOffset(2, 2), ImageTransparency = 1 })
		gone(f, t)
	end
end

-- The reel bar: your bar glows green on the fish and red off it, the progress shimmers and counts.
-- get() gives on the fish or not, and the progress from 0 to 100.
function FX.reel(bar, get)
	local me, fish, prog = bar:WaitForChild("playerbar", 2), bar:WaitForChild("fish", 2), bar:WaitForChild("progress", 2)
	wake()
	if not me or not fish then return function() end end
	local box = make("Frame", { Parent = stage, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	local edge = make("UIStroke", { Color = GOOD, Thickness = 2.5 })
	local halo = make("ImageLabel", { Parent = box, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = GLOW, ImageColor3 = GOOD, ImageTransparency = 0.55 })
	local frame = make("Frame", { Parent = box, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 3 }, { round(6), edge })
	local star = make("ImageLabel", { Parent = box, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = GLOW, ImageTransparency = 0.35, ZIndex = 2 })
	local wash = make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }) })
	local shine = make("Frame", { Parent = box, BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4 }, { wash })
	local pct = make("TextLabel", { Parent = box, AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 1, Size = UDim2.fromOffset(80, 24), Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, { make("UIStroke", { Transparency = 0.4, Thickness = 1.5 }) })
	-- The fish leaves a short comet tail, and a gold tag stays as long as you never slipped off it.
	local tail, path = {}, {}
	for i = 1, 6 do tail[i] = make("ImageLabel", { Parent = box, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = GLOW, ImageTransparency = 0.45 + i * 0.08, ZIndex = 2 }) end
	local tag = make("TextLabel", { Parent = box, AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1, Size = UDim2.fromOffset(110, 24), FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold), Text = "PERFECT", TextSize = 16, TextColor3 = GOLD, TextTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, { make("UIStroke", { Transparency = 0.4, Thickness = 1.5 }) })
	ease(tag, 0.5, { TextTransparency = 0 })
	local clean, off, mark = true, 0, 50
	-- Two lines sweep out from the middle when the fight starts.
	local p, s = spot(bar)
	for _, y in { p.Y - 10, p.Y + s.Y + 10 } do
		local l = make("Frame", { Parent = box, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(p.X + s.X / 2, y), Size = UDim2.fromOffset(0, 2), BorderSizePixel = 0, BackgroundColor3 = HOT })
		ease(l, 0.45, { Size = UDim2.fromOffset(s.X * 1.1, 2) }, Enum.EasingStyle.Quint)
		task.delay(0.4, function() wake() pcall(ease, l, 0.4, { BackgroundTransparency = 1 }) end)
	end
	-- Asking for the parent is not safe here. In the executor's own folder it sometimes answers nil.
	local dead = false
	bar.Destroying:Once(function() dead = true end)
	local mix, nextSpark, t0, last = 1, 0, os.clock(), Vector2.new(p.X + s.X / 2, p.Y + s.Y / 2)
	local step
	step = RunService.RenderStepped:Connect(function(dt)
		safe("reel", function()
			if dead then step:Disconnect() box:Destroy() return end
			local now = os.clock()
			local hit, progress, going = get()
			wake()
			mix += ((hit and 1 or 0) - mix) * math.min(dt * 12, 1)
			local color, beat = BAD:Lerp(GOOD, mix), math.sin((now - t0) * 7) * 0.5 + 0.5
			local mp, ms = spot(me)
			local mid = UDim2.fromOffset(mp.X + ms.X / 2, mp.Y + ms.Y / 2)
			frame.Position, frame.Size = mid, UDim2.fromOffset(ms.X + 6, ms.Y + 6)
			halo.Position, halo.Size = mid, UDim2.fromOffset(ms.X * 1.5, ms.Y * 3.4)
			edge.Color, halo.ImageColor3 = color, color
			halo.ImageTransparency = 0.72 - 0.2 * mix * beat
			local fp, fs = spot(fish)
			last = Vector2.new(fp.X + fs.X / 2, fp.Y + fs.Y / 2)
			star.Position, star.Size = UDim2.fromOffset(last.X, last.Y), UDim2.fromOffset(fs.Y * 1.3, fs.Y * 1.5)
			star.ImageColor3 = color
			table.insert(path, 1, last)
			path[14] = nil
			for i, g in tail do
				local q = path[i * 2] or last
				g.Position, g.Size, g.ImageColor3 = UDim2.fromOffset(q.X, q.Y), UDim2.fromOffset(fs.Y * (1.1 - i * 0.12), fs.Y * (1.2 - i * 0.13)), color
			end
			off = going ~= false and not hit and now - t0 > 0.8 and off + dt or 0
			if clean and off > 0.05 then
				clean = false
				ease(tag, 0.4, { TextTransparency = 1, TextColor3 = BAD })
			end
			if hit and now > nextSpark then
				nextSpark = now + 0.09
				sparks(last.X, last.Y - fs.Y * 0.4, 1, color, 38, 0.5)
			end
			if prog and progress then
				local pp, ps = spot(prog)
				local k = math.clamp(progress / 100, 0, 1)
				shine.Position, shine.Size = UDim2.fromOffset(pp.X, pp.Y), UDim2.fromOffset(ps.X * k, ps.Y)
				wash.Offset = Vector2.new(((now - t0) * 0.9) % 2 - 1, 0)
				pct.Position = UDim2.fromOffset(pp.X + ps.X + 10, pp.Y + ps.Y / 2)
				pct.Text = math.floor(k * 100) .. "%"
				pct.TextColor3 = INK:Lerp(GOLD, k)
				pct.TextSize = 16 + 5 * k
				tag.Position = UDim2.fromOffset(pp.X - 10, pp.Y + ps.Y / 2 + (clean and 0 or 8))
				if progress >= mark and mark < 100 then
					mark += 25
					ring(pp.X + ps.X * k, pp.Y + ps.Y / 2, 8, 90, GOLD, 0.5, 3)
				end
			end
		end)
	end)
	table.insert(V.conns, step)
	return function(won)
		if step.Connected then step:Disconnect() end
		ring(last.X, last.Y, 20, won and 260 or 140, won and GOOD or BAD, 0.6, won and 5 or 3)
		if won then
			sparks(last.X, last.Y, 26, GOOD, 150, 0.8)
			local bp, bs = spot(bar)
			if bs.X > 10 then
				local g = make("UIGradient", { Rotation = 12, Offset = Vector2.new(-1, 0), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(1, 1) }) })
				local flash = make("Frame", { Parent = stage, Position = UDim2.fromOffset(bp.X, bp.Y - 8), Size = UDim2.fromOffset(bs.X, bs.Y + 16), BackgroundColor3 = GOOD:Lerp(Color3.new(1, 1, 1), 0.5), BorderSizePixel = 0, ZIndex = 6 }, { g })
				ease(g, 0.5, { Offset = Vector2.new(1, 0) })
				gone(flash, 0.5)
			end
		end
		box:Destroy()
	end
end

-- The shake popups: a ring closes in on each one, and it bursts when it is hit.
function FX.shake(b)
	local x, y, size, nextRing, dead = 0, 0, 0, 0, false
	b.Destroying:Once(function() dead = true end)
	local step
	step = RunService.RenderStepped:Connect(function()
		safe("shake", function()
			local okIn, inGame = pcall(b.IsDescendantOf, b, game)
			wake()
			if dead or okIn and not inGame then
				step:Disconnect()
				if size > 5 then
					ring(x, y, size * 0.6, size * 1.9, HOT, 0.4, 4)
					sparks(x, y, 12, HOT, size * 0.95, 0.5)
				end
				return
			end
			local p, s = spot(b)
			x, y, size = p.X + s.X / 2, p.Y + s.Y / 2, math.max(s.X, s.Y)
			if size > 5 and os.clock() > nextRing then
				nextRing = os.clock() + 0.4
				ring(x, y, size * 1.9, size * 0.95, HOT, 0.45, 3)
			end
		end)
	end)
	table.insert(V.conns, step)
end

-- The catch card.
local Library = RS.shared.modules.library
local okLib, FishLib = pcall(require, Library.fish)
local okRare, Rare = pcall(function() return require(Library.rarities).Rarities end)
wake()
local card
local function comma(n)
	local s = tostring(math.floor(n))
	while true do
		local t, k = s:gsub("^(%-?%d+)(%d%d%d)", "%1,%2")
		s = t
		if k == 0 then return s end
	end
end
function FX.catch(item, info, perfect)
	local lib = okLib and FishLib[item.Name] or {}
	local r = okRare and Rare[lib.Rarity]
	local color = r and (r.ColorLight or r.Color) or HOT
	local odds = type(info) == "table" and info.Chance or type(info) == "number" and info or nil
	local rare = item.Shiny or item.Sparkling or odds and odds > 0 and odds < 0.5
	local weight = tonumber(item.Weight) or 0
	local fresh = FX.known and not FX.known[item.Name]
	if FX.known and not item.Pretend then FX.known[item.Name] = true end
	local price = 0
	if FX.price then
		local ok, p = pcall(FX.price, item)
		wake()
		if ok and tonumber(p) then price = math.ceil(p) end
	end
	if card then card.leave(0.15) end

	-- No CanvasGroup here. Roblox draws those into a small texture, which blurs the text and the picture.
	local face = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	local prefix = (item.Shiny and "Shiny " or "") .. (item.Sparkling and "Sparkling " or "") .. (type(item.Mutation) == "string" and item.Mutation .. " " or "")
	-- The banner is as wide as the name needs.
	local probe = make("TextLabel", { Parent = stage, Size = UDim2.fromOffset(1200, 30), BackgroundTransparency = 1, TextTransparency = 1, Text = prefix .. item.Name, TextSize = 24, FontFace = face })
	local long = math.clamp(math.ceil(probe.TextBounds.X) + 8, 236, 520)
	probe:Destroy()
	local W, H = 178 + long + 190, 76
	local root = make("Frame", { Parent = stage, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 88), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 8 })
	local fades = {}
	local function part(class, props, shown, prop, kids)
		props.Parent, props.BorderSizePixel = root, 0
		local o = make(class, props, kids)
		o[prop] = 1
		table.insert(fades, { o, prop, shown })
		return o
	end
	local function ends(mid, at)
		return make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(at, mid), NumberSequenceKeypoint.new(1 - at, mid), NumberSequenceKeypoint.new(1, 1) }) })
	end
	local mid = Vector2.new(0.5, 0.5)
	local glass = part("Frame", { AnchorPoint = mid, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(60, H), BackgroundColor3 = Color3.fromRGB(8, 10, 16) }, 0, "BackgroundTransparency", { ends(0.18, 0.09) })
	local top = part("Frame", { AnchorPoint = mid, Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, 1), BackgroundColor3 = color, ZIndex = 2 }, 0, "BackgroundTransparency", { ends(0.1, 0.2) })
	local low = part("Frame", { AnchorPoint = mid, Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(0, 1), BackgroundColor3 = color, ZIndex = 2 }, 0, "BackgroundTransparency", { ends(0.1, 0.2) })
	local glow = part("ImageLabel", { AnchorPoint = mid, Position = UDim2.fromOffset(112, H / 2), Size = UDim2.fromOffset(190, 130), BackgroundTransparency = 1, Image = GLOW, ImageColor3 = color, ZIndex = 1 }, rare and 0.35 or 0.6, "ImageTransparency")
	local icon = type(lib.Icon) == "string" and lib.Icon or ""
	local shade = part("ImageLabel", { AnchorPoint = mid, Position = UDim2.fromOffset(114, H / 2 + 22), Size = UDim2.fromOffset(104, 104), BackgroundTransparency = 1, Image = icon, ImageColor3 = Color3.new(), ScaleType = Enum.ScaleType.Fit, ZIndex = 3 }, 0.6, "ImageTransparency")
	local pic = part("ImageLabel", { AnchorPoint = mid, Position = UDim2.fromOffset(112, H / 2 - 16), Size = UDim2.fromOffset(104, 104), Rotation = -14, BackgroundTransparency = 1, Image = icon, ScaleType = Enum.ScaleType.Fit, ZIndex = 4 }, 0, "ImageTransparency")
	local function word(s, x, y, w, size, tint, bold, right)
		return part("TextLabel", { AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, size + 4), BackgroundTransparency = 1, RichText = true, Text = s, TextSize = size, TextColor3 = tint, FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", bold and Enum.FontWeight.Bold or Enum.FontWeight.Medium), TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, 0, "TextTransparency")
	end
	local tags = (lib.Rarity or "Item"):upper()
	if perfect then tags ..= "   <font color='#ffd060'>PERFECT</font>" end
	if fresh then tags ..= "   <font color='#8cffc4'>NEW</font>" end
	local over = word(tags, 178, 9, 250, 13, color, true)
	local name = word((prefix ~= "" and "<font color='#a9b6ca'>" .. prefix .. "</font>" or "") .. item.Name, 178, 23, long, 24, INK, true)
	local worth = word("", W - 66, 14, 130, 22, GOLD, true, true)
	local chance = word(odds and odds > 0 and "1 in " .. comma(math.max(1, math.ceil(100 / odds))) or "", W - 66, 47, 110, 14, DIM, false, true)
	-- The line shows how big this one is for its kind.
	local pool, size = lib.WeightPool, 0
	if type(pool) == "table" and tonumber(pool[1]) and tonumber(pool[2]) and pool[2] > pool[1] then
		size = math.clamp((weight - pool[1] / 10) / ((pool[2] - pool[1]) / 10), 0.02, 1)
	end
	local heavy = word("", 306, 49, 90, 14, INK, false)
	if size > 0 then
		part("Frame", { Position = UDim2.fromOffset(178, 57), Size = UDim2.fromOffset(118, 3), BackgroundColor3 = LINE, ZIndex = 5 }, 0, "BackgroundTransparency", { round(2) })
	else
		heavy.Position = UDim2.fromOffset(178, 49)
	end
	local fill = part("Frame", { Position = UDim2.fromOffset(178, 57), Size = UDim2.fromOffset(0, 3), BackgroundColor3 = color, ZIndex = 6 }, 0, "BackgroundTransparency", { round(2) })

	for i, f in fades do
		wake()
		Tween:Create(f[1], TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, i > 6 and 0.14 or 0), { [f[2]] = f[3] }):Play()
	end
	ease(glass, 0.55, { Size = UDim2.fromOffset(W, H) }, Enum.EasingStyle.Quint)
	ease(top, 0.7, { Size = UDim2.fromOffset(W, 1) }, Enum.EasingStyle.Quint)
	ease(low, 0.7, { Size = UDim2.fromOffset(W, 1) }, Enum.EasingStyle.Quint)
	ease(pic, 0.7, { Position = UDim2.fromOffset(112, H / 2), Rotation = 0 }, Enum.EasingStyle.Back)
	ease(shade, 0.7, { Position = UDim2.fromOffset(114, H / 2 + 7) }, Enum.EasingStyle.Back)
	for _, w in { over, name, heavy } do
		local at = w.Position
		w.Position = at + UDim2.fromOffset(-14, 0)
		ease(w, 0.6, { Position = at }, Enum.EasingStyle.Quint)
	end
	for _, w in { worth, chance } do
		local at = w.Position
		w.Position = at + UDim2.fromOffset(14, 0)
		ease(w, 0.6, { Position = at }, Enum.EasingStyle.Quint)
	end

	local me, step = { root = root }, nil
	card = me
	function me.leave(t)
		if me.left then return end
		me.left = true
		step:Disconnect()
		if card == me then card = nil end
		for _, f in fades do ease(f[1], t, { [f[2]] = 1 }) end
		ease(root, t, { Position = UDim2.new(0.5, 0, 0, 80) })
		gone(root, t + 0.05)
	end
	local t0, stay = os.clock(), rare and 4.5 or 3.2
	step = RunService.RenderStepped:Connect(function()
		safe("catch", function()
			local t = os.clock() - t0
			local k = math.clamp((t - 0.15) / 0.8, 0, 1)
			k = 1 - (1 - k) ^ 3
			heavy.Text = weight >= 0.05 and (weight >= 1000 and comma(weight * k) or string.format("%.1f", weight * k)) .. " kg" or ""
			worth.Text = price > 0 and comma(price * k) .. " C$" or ""
			fill.Size = UDim2.fromOffset(118 * size * k, 3)
			-- The fish hangs in the air a little.
			if t > 0.75 then pic.Position = UDim2.fromOffset(112, H / 2 + math.sin((t - 0.75) * 2.4) * 2.5) end
			if t > stay then me.leave(0.35) end
		end)
	end)
	table.insert(V.conns, step)
	return color
end
-- What the fish sells for. With true the game only works out the price, its own backpack does the same.
pcall(function()
	local Fishing = require(RS.shared.modules.fishing)
	FX.price = function(item)
		return Fishing.SellFish(Fishing, Player, { name = item.Name, sub = { Weight = item.Weight, Mutation = item.Mutation, Shiny = item.Shiny, Sparkling = item.Sparkling } }, true)
	end
end)
wake()
-- The fish you had before this session, so a first catch can say NEW.
task.spawn(function()
	pcall(function()
		local Bestiary = require(RS.shared.modules.Bestiary)
		-- Right after a join your data is still empty, and then each fish would say NEW. So it asks again until something is there.
		while V.alive do
			local known, i = {}, 0
			for n in FishLib do
				i += 1
				if i % 100 == 0 then task.wait() end
				if Bestiary:IsFishDiscovered(Player, n) then known[n] = true end
			end
			if next(known) then
				FX.known = known
				return
			end
			task.wait(5)
		end
	end)
end)

-- Splashes and light in the water.
local emitters = {}
local function drops(at, color, n, strong)
	local a = make("Attachment", { WorldPosition = at, Parent = Terrain })
	a.WorldPosition = at
	table.insert(emitters, a)
	local up = make("ParticleEmitter", { Parent = a, Enabled = false, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 225, 245)), LightInfluence = 0.6, Lifetime = NumberRange.new(0.5, 0.95), Speed = NumberRange.new(strong and 14 or 7, strong and 26 or 14), SpreadAngle = Vector2.new(28, 28), Acceleration = Vector3.new(0, -48, 0), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, strong and 0.7 or 0.4), NumberSequenceKeypoint.new(1, 0.05) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }) })
	local flat = make("ParticleEmitter", { Parent = a, Enabled = false, Texture = RIPPLE, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Speed = NumberRange.new(0.02), SpreadAngle = Vector2.zero, Lifetime = NumberRange.new(1.3), Color = ColorSequence.new(color), LightEmission = 0.4, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, strong and 14 or 8) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }) })
	up:Emit(n)
	flat:Emit(1)
	task.delay(0.25, function() wake() pcall(flat.Emit, flat, 1) end)
	if strong then
		local l = make("PointLight", { Parent = a, Color = color, Range = 16, Brightness = 1.2 })
		ease(l, 1.4, { Brightness = 0 })
	end
	gone(a, 2.6)
end
FX.drops = drops

local function rodBobber()
	local tool = Player.Character and Player.Character:FindFirstChildOfClass("Tool")
	return tool and tool:FindFirstChild("bobber")
end
local lastWater, splashed, landed, perfectAt = nil, nil, 0, nil
on(RunService.Heartbeat, function()
	if not active() or not cfg.castfx then return end
	safe("cast", function()
		local b = rodBobber()
		if not b or not b:IsA("BasePart") then splashed = nil return end
		if splashed == b then lastWater = b.Position return end
		if b.AssemblyLinearVelocity.Magnitude > 8 then landed = os.clock() return end
		if os.clock() - landed > 0.08 and landed > 0 then
			splashed, lastWater, landed = b, b.Position, 0
			drops(b.Position, Color3.fromRGB(225, 242, 255), 16)
		end
	end)
end)

local okReel, Reel = pcall(require, RS.client.legacyControllers.ReelController)
wake()
if okReel and Reel.OnReelCreated then
	on(Reel.OnReelCreated, function(r)
		if not active() then return end
		local finish
		local live = { onbar = true, at = 0.5 }
		r.OnLoad:Connect(function()
			if not r.mock then FX.now = live end
			safe("reel", function()
				local f = r.reel_bar:FindFirstChild("fish")
				r.OnRenderStep:Connect(function()
					live.onbar = r.onbar
					if f then live.at = f.Position.X.Scale end
				end)
			end)
			if not cfg.reelfx then return end
			safe("reel", function() finish = FX.reel(r.reel_bar, function() return r.onbar, r.progress, r.active end) end)
		end)
		r.OnMinigameEnd:Connect(function(won, perfect)
			perfectAt = won and perfect and os.clock() or nil
			if FX.now == live then FX.now = nil end
			if finish then safe("reel", finish, won) finish = nil end
		end)
		r.Destroying:Connect(function() if FX.now == live then FX.now = nil end if finish then safe("reel", finish, false) finish = nil end end)
	end)
else
	log("reel effects:", tostring(Reel))
end
on(Player.PlayerGui.DescendantAdded, function(d)
	if not d:IsA("GuiButton") or not active() or not cfg.shakefx then return end
	local g = d:FindFirstAncestorOfClass("ScreenGui")
	if g and g.Name == "shakeui" then task.defer(function() safe("shake", FX.shake, d) end) end
end)
on(RS.events.anno_catch.OnClientEvent, function(item, info)
	if not active() or type(item) ~= "table" or not item.Name then return end
	local perfect = perfectAt and os.clock() - perfectAt < 4
	perfectAt = nil
	safe("catch", FX.landed, item, info, perfect, lastWater)
end)

-- Money: a gold pulse when you earn some. Quests: a dark plate, so white text stays readable on snow.
local pulse = make("ImageLabel", { Parent = make("ScreenGui", { Name = "FischVisualsPlate", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 3, Parent = Player.PlayerGui }), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = GLOW, ImageColor3 = GOLD, ImageTransparency = 1 })
local plates = pulse.Parent
STAY.FischVisualsPlate = true
local plate = make("Frame", { Parent = plates, BorderSizePixel = 0, BackgroundColor3 = Color3.new(), Visible = false }, { make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) }) }) })
local hud = Player.PlayerGui:FindFirstChild("hud")
local coins = hud and hud:FindFirstChild("safezone") and hud.safezone:FindFirstChild("coins")
if coins then
	local had = tonumber((coins.Text:gsub("%D", ""))) or 0
	on(coins:GetPropertyChangedSignal("Text"), function()
		local now = tonumber((coins.Text:gsub("%D", ""))) or had
		local more = now > had
		had = now
		if not more or not active() or not cfg.catchfx then return end
		safe("money", function()
			local p = coins.AbsolutePosition - plates.AbsolutePosition
			local w, h = coins.TextBounds.X, coins.AbsoluteSize.Y
			pulse.Position = UDim2.fromOffset(p.X + coins.AbsoluteSize.X - w / 2, p.Y + h / 2)
			pulse.Size, pulse.ImageTransparency = UDim2.fromOffset(w * 1.1, h * 2), 0.1
			ease(pulse, 0.7, { Size = UDim2.fromOffset(w * 1.9, h * 4), ImageTransparency = 1 })
		end)
	end)
end
task.spawn(function()
	while V.alive do
		safe("plate", function()
			local inset = hud and hud:FindFirstChild("deviceinset")
			local quests = inset and inset:FindFirstChild("quests")
			local x0, y0, x1, y1 = math.huge, math.huge, 0, 0
			if quests and quests.Visible and hud.Enabled and active() and cfg.plates and not V.cleaned then
				local screen = workspace.CurrentCamera.ViewportSize
				for _, d in quests:GetDescendants() do
					if d:IsA("TextLabel") and d.Visible and d.Text ~= "" and d.TextTransparency < 0.9 then
						local p, s = d.AbsolutePosition - plates.AbsolutePosition, d.AbsoluteSize
						if s.Y > 4 and p.Y < screen.Y and p.Y + s.Y > 0 then
							x0, y0 = math.min(x0, p.X), math.min(y0, p.Y)
							x1, y1 = math.max(x1, p.X + math.min(s.X, d.TextBounds.X)), math.max(y1, math.min(p.Y + s.Y, screen.Y))
						end
					end
				end
			end
			plate.Visible = x1 > x0 and y1 > y0
			if plate.Visible then
				plate.Position = UDim2.fromOffset(0, y0 - 8)
				plate.Size = UDim2.fromOffset(x1 + 70, y1 - y0 + 16)
			end
		end)
		task.wait(1)
	end
end)

---------------------------------------------------------------- the rod, your body, the camera, the catch and the souls

do
	local old = workspace:FindFirstChild("FischVisualsWorld")
	if old then old:Destroy() end
	local world = make("Folder", { Name = "FischVisualsWorld", Parent = workspace })
	FX.world = world
	local MINT = Color3.fromRGB(190, 255, 215)
	local function spring(k, d) return { x = 0, v = 0, k = k, d = d } end
	local function push(s, goal, dt)
		dt = math.min(dt, 1 / 30)
		s.v += ((goal - s.x) * s.k - s.v * s.d) * dt
		s.x += s.v * dt
		return s.x
	end
	local body, side, wide = spring(60, 9), spring(50, 9), spring(40, 7)
	local energy, state, was = 0, 0, 0

	-- The game's own message at the bottom. The banner replaces it, so it only goes away while the banner is on.
	-- The HUD can be built again after you join, so this looks for the current one.
	local bottom
	local function hook()
		wake()
		local h = Player.PlayerGui:FindFirstChild("hud")
		local z = h and h:FindFirstChild("safezone")
		local now = z and z:FindFirstChild("announcements")
		if not now or now == bottom then return end
		bottom = now
		on(now.ChildAdded, function(c)
			if c.Name == "catch" and active() and cfg.catchfx and cfg.hidemsg then wake() c.Visible = false end
		end)
	end
	hook()
	task.spawn(function()
		while V.alive do
			task.wait(3)
			safe("hud", hook)
		end
	end)

	local function puff(at, color, n, size, speed)
		local a = make("Attachment", { Parent = Terrain })
		a.WorldPosition = at
		local e = make("ParticleEmitter", { Parent = a, Enabled = false, Texture = SPARK, Color = ColorSequence.new(color), LightEmission = 1, Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(speed * 0.5, speed), SpreadAngle = Vector2.new(180, 180), Drag = 3, Acceleration = Vector3.new(0, 3, 0), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }) })
		local flat = make("ParticleEmitter", { Parent = a, Enabled = false, Texture = RIPPLE, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Speed = NumberRange.new(0.02), SpreadAngle = Vector2.zero, Lifetime = NumberRange.new(0.8), Color = ColorSequence.new(color), LightEmission = 0.8, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 7) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) }) })
		e:Emit(n)
		flat:Emit(1)
		gone(a, 1.6)
	end

	------------ the aura: black mist that clings to the rod, drifts off it and trails behind it
	local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local BLACK, DUSK = Color3.fromRGB(4, 4, 7), Color3.fromRGB(22, 18, 32)
	local function keys(...)
		local t = {}
		for i, v in { ... } do t[i] = NumberSequenceKeypoint.new(v[1], v[2]) end
		return NumberSequence.new(t)
	end
	-- The main colors of a rod, read from its real pictures and its own glow effects. Grey, black and white hardly count.
	local pictures = {}
	local function picture(id)
		if pictures[id] then return pictures[id] end
		local list, image = {}, nil
		pcall(function()
			image = game:GetService("AssetService"):CreateEditableImageAsync(Content.fromUri(id))
			wake()
			local size = image.Size
			local data = image.ReadPixelsBuffer(image, Vector2.zero, size)
			for y = 0, 47 do
				for x = 0, 47 do
					local i = (math.floor((y + 0.5) / 48 * size.Y) * size.X + math.floor((x + 0.5) / 48 * size.X)) * 4
					if buffer.readu8(data, i + 3) > 100 then table.insert(list, Color3.fromRGB(buffer.readu8(data, i), buffer.readu8(data, i + 1), buffer.readu8(data, i + 2))) end
				end
			end
		end)
		wake()
		pcall(function() image:Destroy() end)
		if #list > 0 then pictures[id] = list end
		return list
	end
	local function colorsOf(tool)
		local bins, plain, total = {}, { 0, 0, 0, 0 }, 0
		local function add(c, w)
			local h, s, v = c:ToHSV()
			local much = s * v * w
			plain[1] += c.R * w plain[2] += c.G * w plain[3] += c.B * w plain[4] += w
			if s < 0.2 or v < 0.12 then return end
			local i = math.floor(h * 24 + 0.5) % 24
			local b = bins[i] or { 0, 0, 0, 0 }
			bins[i] = b
			b[1] += c.R * much b[2] += c.G * much b[3] += c.B * much b[4] += much
			total += much
		end
		local parts, sum, fx = {}, 0, {}
		for _, d in tool:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.9 and d.Name ~= "bobber" and d.Name ~= "handle" then
				local size = d.Size.Magnitude
				table.insert(parts, { d, size })
				sum += size
			elseif (d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")) and d.Name ~= "AutoFishingParticles" then
				table.insert(fx, d.Color.Keypoints[1].Value)
				table.insert(fx, d.Color.Keypoints[#d.Color.Keypoints].Value)
			end
		end
		table.sort(parts, function(a, b) return a[2] > b[2] end)
		for i, e in parts do
			local d, w = e[1], e[2] / sum
			local id = d:IsA("MeshPart") and d.TextureID or ""
			-- The six biggest parts are enough, small ones change little.
			local list = i <= 6 and id ~= "" and picture(id) or {}
			for _, c in list do add(c, w / #list) end
			if #list == 0 and id == "" then add(d.Color, w) end
		end
		for _, c in fx do add(c, 0.35 / #fx) end
		local function best(not_)
			local top
			for i, b in bins do
				local gap = not_ and math.min((i - not_) % 24, (not_ - i) % 24)
				if (not gap or gap >= 2) and (not top or b[4] > bins[top][4]) then top = i end
			end
			return top
		end
		local function bright(b)
			local c = Color3.new(math.clamp(b[1] / b[4], 0, 1), math.clamp(b[2] / b[4], 0, 1), math.clamp(b[3] / b[4], 0, 1))
			local h, s, v = c:ToHSV()
			return Color3.fromHSV(h, s, math.max(v, 0.75))
		end
		local one = best()
		if not one or total < 0.03 then
			-- A rod without real color keeps its own grey.
			local c = plain[4] > 0 and bright(plain) or Color3.fromRGB(190, 190, 200)
			return c, c:Lerp(Color3.new(), 0.45)
		end
		local two = best(one)
		local a = bright(bins[one])
		return a, two and bins[two][4] > bins[one][4] * 0.15 and bright(bins[two]) or a:Lerp(Color3.new(), 0.45)
	end
	FX.colorsOf = colorsOf

	local function aura(part, axis, long)
		local a = { made = {}, axis = axis, long = long }
		local function add(class, props)
			local o = make(class, props)
			table.insert(a.made, o)
			return o
		end
		local function smoke(props)
			props.Parent, props.Texture, props.LightEmission, props.LightInfluence = part, SMOKE, 0.35, 0
			props.SpreadAngle, props.Rotation = Vector2.new(180, 180), NumberRange.new(0, 360)
			return add("ParticleEmitter", props)
		end
		-- Close to the wood it is dense and moves with the rod. Further out it is thin, stays behind and curls down.
		a.core = smoke({ Color = ColorSequence.new(BLACK), LockedToPart = true, Rate = 16, Lifetime = NumberRange.new(0.9, 1.5), Speed = NumberRange.new(0.1, 0.35), RotSpeed = NumberRange.new(-50, 50), ZOffset = 0.3, Size = keys({ 0, 0.6 }, { 0.5, 1.3 }, { 1, 1.6 }), Transparency = keys({ 0, 1 }, { 0.25, 0.45 }, { 0.6, 0.62 }, { 1, 1 }) })
		a.drift = smoke({ Color = ColorSequence.new(BLACK, DUSK), Rate = 10, Lifetime = NumberRange.new(1.6, 2.8), Speed = NumberRange.new(0.3, 0.9), Drag = 1, Acceleration = Vector3.new(0, -0.7, 0), RotSpeed = NumberRange.new(-35, 35), Size = keys({ 0, 0.7 }, { 1, 3 }), Transparency = keys({ 0, 1 }, { 0.2, 0.5 }, { 0.6, 0.76 }, { 1, 1 }) })
		-- A few embers in the color of the fish, only on a catch.
		a.ember = add("ParticleEmitter", { Parent = part, Enabled = false, Texture = SPARK, LightEmission = 0.6, LightInfluence = 0, Lifetime = NumberRange.new(0.6, 1.3), Speed = NumberRange.new(1, 3), Drag = 2, SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 2, 0), Size = keys({ 0, 0.28 }, { 1, 0 }), Transparency = keys({ 0, 0 }, { 1, 1 }) })
		-- Two streams of smoke circle around the short sides of the rod.
		local s = part.Size
		a.u = axis:Cross(math.abs(axis.X) > 0.5 and Vector3.yAxis or Vector3.xAxis).Unit
		a.w = axis:Cross(a.u).Unit
		a.ru = math.clamp(math.abs(a.u:Dot(s)) / 2 + 0.2, 0.35, 1.3)
		a.rw = math.clamp(math.abs(a.w:Dot(s)) / 2 + 0.2, 0.35, 1.3)
		a.ribbons = {}
		for i = 1, 2 do
			local p = add("Attachment", { Parent = part })
			local e = smoke({ Color = ColorSequence.new(BLACK, DUSK), Rate = 34, Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(0, 0.15), RotSpeed = NumberRange.new(-60, 60), Size = keys({ 0, 0.3 }, { 1, 1 }), Transparency = keys({ 0, 0.15 }, { 0.5, 0.45 }, { 1, 1 }) })
			e.Parent = p
			a.ribbons[i] = { p = p, e = e, phase = (i - 1) * math.pi, k = (i - 1) * 0.5 }
		end
		return a
	end
	-- One stream takes the first color, the other the second, and the mist fades from one into the other.
	local function tint(r, one, two)
		local deep = Color3.new()
		r.color = one:Lerp(Color3.new(1, 1, 1), 0.2)
		r.motes.Color, r.trail.Color, r.light.Color = ColorSequence.new(r.color, two), ColorSequence.new(r.color, two), r.color
		local a = r.aura
		if not a then return end
		a.core.Color = ColorSequence.new(one:Lerp(deep, 0.35), two:Lerp(deep, 0.5))
		a.drift.Color = ColorSequence.new(one:Lerp(deep, 0.15), two:Lerp(deep, 0.35))
		a.ribbons[1].e.Color = ColorSequence.new(one, one:Lerp(deep, 0.4))
		a.ribbons[2].e.Color = ColorSequence.new(two, two:Lerp(deep, 0.4))
	end
	local function stir(a, dt)
		local flare = FX.flare
		local left = flare and 1 - (os.clock() - flare.t) / 1.4 or 0
		if left <= 0 then FX.flare, left = nil, 0 end
		if flare and left > 0 and not flare.done then
			flare.done = true
			a.ember.Color = ColorSequence.new(flare.color)
			a.ember:Emit(18)
			a.drift:Emit(12)
		end
		local power = math.min(energy + left, 1.4)
		a.core.Rate = 14 + 5 * power
		a.drift.Rate = 8 + 7 * power
		a.turn = (a.turn or 0) + dt * (1.8 + 4 * power)
		for _, r in a.ribbons do
			r.k += dt * (0.16 + 0.35 * power)
			-- At the tip a stream starts again at the handle.
			if r.k >= 1 then r.k -= 1 end
			r.e.Rate = 26 + 8 * power
			local ang, slim = a.turn + r.phase, 1 - 0.75 * r.k
			r.p.Position = a.axis * a.long * (r.k - 0.5) + (a.u * math.cos(ang) * a.ru + a.w * math.sin(ang) * a.rw) * slim
		end
	end

	------------ the rod: motes and light that follow what you do, and a trail when it swings
	local rod
	local function undress()
		if not rod then return end
		for _, o in rod.made do pcall(o.Destroy, o) end
		for _, o in rod.aura and rod.aura.made or {} do pcall(o.Destroy, o) end
		rod = nil
	end
	local function dress(tool)
		undress()
		local hand, best, long = tool:FindFirstChild("handle"), nil, 0
		for _, d in tool:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.9 and d.Name ~= "bobber" and d.Name ~= "handle" then
				local m = math.max(d.Size.X, d.Size.Y, d.Size.Z)
				if m > long then best, long = d, m end
			end
		end
		if not best or not hand then return end
		local s = best.Size
		local axis = s.X == long and Vector3.xAxis or s.Y == long and Vector3.yAxis or Vector3.zAxis
		if (best.CFrame:PointToWorldSpace(axis * long / 2) - hand.Position).Magnitude < (best.CFrame:PointToWorldSpace(-axis * long / 2) - hand.Position).Magnitude then axis = -axis end
		local color = tool.Name == "Black Fairy" and MINT or best.Color:Lerp(Color3.new(1, 1, 1), 0.4)
		-- The game turns off particles and trails inside a rod, so they sit on a hidden part that follows it.
		local ghost = make("Part", { Name = "RodGhost", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1, Size = best.Size, CFrame = best.CFrame, Parent = world })
		local tip = make("Attachment", { Parent = ghost, Position = axis * long * 0.5 })
		local mid = make("Attachment", { Parent = ghost, Position = axis * long * 0.12 })
		local motes = make("ParticleEmitter", { Parent = ghost, Texture = SPARK, Color = ColorSequence.new(color), LightEmission = 1, Rate = 3, Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(0.2, 0.8), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 0.9, 0), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.22), NumberSequenceKeypoint.new(1, 0) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }) })
		local trail = make("Trail", { Parent = ghost, Attachment0 = tip, Attachment1 = mid, Enabled = false, Lifetime = 0.24, LightEmission = 0.9, FaceCamera = false, Color = ColorSequence.new(color), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) }) })
		local light = make("PointLight", { Parent = tip, Color = color, Range = 10, Brightness = 0, Shadows = false })
		rod = { tool = tool, color = color, tip = tip, motes = motes, trail = trail, light = light, best = best, ghost = ghost, made = { tip, mid, motes, trail, light, ghost }, rodfx = cfg.rodfx, aurafx = cfg.aurafx }
		light.Enabled = cfg.rodfx
		if cfg.aurafx then rod.aura = aura(ghost, axis, long) end
		task.spawn(function()
			wake()
			local mine = rod
			local ok, one, two = pcall(colorsOf, tool)
			wake()
			if ok and rod == mine and ghost.Parent then safe("rod color", tint, rod, one, two) end
			if not ok then log("rod color:", tostring(one)) end
		end)
	end
	FX.undress = undress

	------------ souls that keep you company, only with the Black Fairy
	local Souls = RS.client.legacyControllers.ReplicatedPassiveVfx:FindFirstChild("BlackFairySouls")
	local pets = {}
	local function dismiss()
		for _, s in pets do pcall(s.model.Destroy, s.model) end
		table.clear(pets)
	end
	local function summon()
		local proto = Souls and Souls:FindFirstChild("Soul")
		if not proto then return end
		for i = 1, 3 do
			local p = proto:Clone()
			for _, d in p:GetDescendants() do if d:IsA("ParticleEmitter") or d:IsA("Trail") then d:AddTag("IgnorePerformance") end end
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			local m = make("Model", { Name = "Companion", Parent = world })
			p.Parent = m
			m.PrimaryPart = p
			m:ScaleTo(0.5)
			make("PointLight", { Parent = p, Color = MINT, Range = 5, Brightness = 0.2 })
			table.insert(pets, { model = m, phase = i / 3 * math.pi * 2, tilt = CFrame.Angles(math.rad(12 * (i - 2)), 0, math.rad(9 * (2 - i))) })
		end
	end
	-- The souls the rod gives you: brighter on the way, and you glow when one goes in.
	local debris = workspace:FindFirstChild("active") and workspace.active:FindFirstChild("debrisfx")
	function FX.absorb()
		local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
		if not root then return end
		puff(root.Position - Vector3.new(0, 2.4, 0), MINT, 14, 0.4, 7)
		wide.v += 5
		body.v -= 14
	end
	if debris then
		on(debris.ChildAdded, function(c)
			if c.Name ~= "Soul" or not c:IsA("BasePart") or not active() or not cfg.soulfx then return end
			safe("souls", function()
				local fx = {}
				for _, d in c:GetDescendants() do if d:IsA("ParticleEmitter") or d:IsA("Trail") then table.insert(fx, d) end end
				task.delay(0.05, function()
					wake()
					for _, d in fx do pcall(function() d.Enabled = true end) end
				end)
				local l = make("PointLight", { Parent = c, Color = MINT, Range = 9, Brightness = 1 })
				local a, b = make("Attachment", { Parent = c, Position = Vector3.new(0, 0.3, 0) }), make("Attachment", { Parent = c, Position = Vector3.new(0, -0.3, 0) })
				make("Trail", { Parent = c, Attachment0 = a, Attachment1 = b, FaceCamera = true, Lifetime = 0.7, LightEmission = 1, Color = ColorSequence.new(MINT, Color3.fromRGB(120, 190, 255)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }), WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }) })
				c:GetPropertyChangedSignal("LocalTransparencyModifier"):Once(function()
					safe("souls", function()
						l:Destroy()
						FX.absorb()
					end)
				end)
			end)
		end)
	end

	------------ the fish leaps out of the water and lands with you
	function FX.leap(from, icon, color, rare)
		local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
		if not root or (root.Position - from).Magnitude > 400 then return end
		local p = make("Part", { Name = "Leap", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one * 0.2, Position = from, Parent = world })
		local a, b = make("Attachment", { Parent = p, Position = Vector3.new(0, 0.5, 0) }), make("Attachment", { Parent = p, Position = Vector3.new(0, -0.5, 0) })
		make("Trail", { Parent = p, Attachment0 = a, Attachment1 = b, FaceCamera = true, Lifetime = 0.5, LightEmission = 0.8, Color = ColorSequence.new(color), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }), WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }) })
		make("PointLight", { Parent = p, Color = color, Range = 9, Brightness = 0.6 })
		local board = make("BillboardGui", { Name = "FischVisualsLeap", Adornee = p, Size = UDim2.fromScale(3.6, 3.6), LightInfluence = 0.3, Parent = host })
		local pic = make("ImageLabel", { Parent = board, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = icon or "", ScaleType = Enum.ScaleType.Fit })
		if rare then
			local beam = make("Part", { Name = "Pillar", Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = color, Transparency = 0.6, Size = Vector3.new(60, 0.7, 0.7), CFrame = CFrame.new(from + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.pi / 2), Parent = world })
			ease(beam, 1.5, { Size = Vector3.new(60, 0.1, 0.1), Transparency = 1 })
			gone(beam, 1.6)
		end
		local t0, time, step = os.clock(), 0.95, nil
		step = RunService.RenderStepped:Connect(function()
			safe("leap", function()
				local k = math.min((os.clock() - t0) / time, 1)
				local to = root.Position + Vector3.new(0, 1.5, 0)
				local top = from:Lerp(to, 0.45) + Vector3.new(0, 9 + (to - from).Magnitude * 0.18, 0)
				p.Position = from:Lerp(top, k):Lerp(top:Lerp(to, k), k)
				pic.Rotation = -50 + 130 * k + math.sin(k * 26) * 9
				local s = 1 - math.max(k - 0.8, 0) * 4
				pic.Size = UDim2.fromScale(s, s)
				if k == 1 or not root.Parent then
					step:Disconnect()
					board:Destroy()
					gone(p, 0.5)
					puff(to, color, rare and 30 or 14, rare and 0.7 or 0.45, rare and 13 or 8)
					body.v += 26
				end
			end)
		end)
		table.insert(V.conns, step)
	end

	------------ your body leans with the fight. Only on your screen, others see you as always
	local kept, given
	on(RunService.Stepped, function(_, dt)
		local char = Player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local j = root and root:FindFirstChild("RootJoint")
		if not j or not hum or hum.RigType ~= Enum.HumanoidRigType.R6 then return end
		safe("body", function()
			local use = active() and cfg.bodyfx and rod and state ~= 4 and hum.MoveDirection.Magnitude < 0.1 and not hum.Sit
			local t, lean, roll = os.clock(), 0, 0
			local r = FX.now
			if use and r then
				local calm = r.onbar and 1 or 2
				lean = -7 + math.noise(t * 5, 1) * 4 * calm
				local f = r.at or 0.5
				roll = (f - 0.5) * 16 + math.noise(t * 4, 7) * 3 * calm
			elseif use and state >= 5 then
				lean, roll = 3 + math.sin(t * 1.3) * 1.2, math.sin(t * 0.7) * 1.2
			elseif use then
				lean, roll = math.sin(t * 1.7) * 1.4, math.sin(t * 0.85) * 1.8
			end
			push(body, lean, dt)
			push(side, roll, dt)
			-- The animation writes this joint each frame. When it did not, my last offset is taken out first.
			local now = j.Transform
			local base = given and now == given and kept or now
			if math.abs(body.x) < 0.02 and math.abs(side.x) < 0.02 and not use then
				if given and now == given then j.Transform = kept end
				kept, given = nil, nil
				return
			end
			kept = base
			j.Transform = base * CFrame.Angles(math.rad(math.clamp(body.x, -14, 14)), math.rad(math.clamp(side.x, -10, 10)), 0)
			given = j.Transform
		end)
	end)

	------------ one loop that reads the rod and feeds all of the above
	local spot0, look, pow = nil, 0, 0
	on(RunService.RenderStepped, function(dt)
		safe("rod", function()
			local char = Player.Character
			local tool = char and char:FindFirstChildOfClass("Tool")
			local values = tool and tool:FindFirstChild("values")
			local st = values and values:FindFirstChild("state")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			state = st and st.Value or 0
			if rod and (rod.tool ~= tool or not rod.best.Parent or not rod.tip.Parent or not active() or rod.rodfx ~= cfg.rodfx or rod.aurafx ~= cfg.aurafx) then undress() end
			if st and not rod and active() and (cfg.rodfx or cfg.aurafx) and os.clock() > look then
				look = os.clock() + 0.5
				dress(tool)
			end
			local r = FX.now
			local power = values and values:FindFirstChild("power")
			if power and power.Value > 0 then pow = power.Value end
			local goal = r and (r.onbar and 0.9 or 0.65) or state == 4 and 0.3 + 0.7 * math.clamp((power and power.Value or 0) / 100, 0, 1) or state >= 5 and 0.4 or 0.2
			energy += (goal - energy) * math.min(dt * 6, 1)
			if state ~= was then
				if was == 4 and state == 5 then
					-- Thrown. A stronger cast pushes the view more.
					if rod and cfg.rodfx then rod.motes:Emit(16) end
				elseif state >= 7 and was < 7 and was > 0 then
					if rod and cfg.rodfx then rod.motes:Emit(24) end
				end
				was = state
			end
			if rod and root then
				rod.ghost.CFrame = rod.best.CFrame
				rod.motes.Enabled = cfg.rodfx
				rod.motes.Rate = 2 + 15 * energy
				rod.light.Brightness = 0.05 + 0.6 * energy * (0.85 + 0.15 * math.sin(os.clock() * 6))
				rod.light.Color = r and not r.onbar and BAD or rod.color
				local at = root.CFrame:PointToObjectSpace(rod.tip.WorldPosition)
				if spot0 then rod.trail.Enabled = cfg.rodfx and (at - spot0).Magnitude / math.max(dt, 1 / 240) > 16 end
				spot0 = at
				if rod.aura then stir(rod.aura, dt) end
			else
				spot0 = nil
			end
			-- Companions
			local with = tool and tool.Name == "Black Fairy" and active() and cfg.soulfx and root
			if with and #pets == 0 then summon() elseif not with and #pets > 0 then dismiss() end
			push(wide, 0, dt)
			if #pets > 0 and root then
				FX.turn = (FX.turn or 0) + dt * (0.8 + 2.4 * energy)
				for _, s in pets do
					local a = FX.turn + s.phase
					local off = s.tilt:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)) * (3 + wide.x))
					local goalAt = root.Position + off + Vector3.new(0, 0.8 + math.sin(os.clock() * 1.8 + s.phase) * 0.5, 0)
					s.at = s.at and s.at:Lerp(goalAt, 1 - math.exp(-dt * 7)) or goalAt
					s.model:PivotTo(CFrame.new(s.at))
				end
			end
		end)
	end)

	-- Everything that happens when a fish is landed.
	function FX.landed(item, info, perfect, at)
		local lib = okLib and FishLib[item.Name] or {}
		local r = okRare and Rare[lib.Rarity]
		local color = r and (r.ColorLight or r.Color) or GOLD
		local odds = type(info) == "table" and info.Chance or type(info) == "number" and info or nil
		local rare = (item.Shiny or item.Sparkling or odds and odds > 0 and odds < 0.5) and true or false
		FX.flare = { color = color, t = os.clock() }
		if cfg.catchfx then safe("catch", FX.catch, item, info, perfect) end
		if not at then return end
		if cfg.castfx then
			safe("cast", drops, at, color, 34, true)
			if type(lib.Icon) == "string" and lib.Icon ~= "" then safe("leap", FX.leap, at, lib.Icon, color, rare) end
		end
	end
	function FX.rest()
		wake()
		local cam = workspace.CurrentCamera
		if set and math.abs(cam.FieldOfView - set) < 0.01 then cam.FieldOfView = lens2 end
		local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
		local j = root and root:FindFirstChild("RootJoint")
		if j and given and j.Transform == given then j.Transform = kept end
		undress()
		world:Destroy()
	end
end

---------------------------------------------------------------- the world: snow, water, the hours of the day and the nights

do
	local function keys(...)
		local t = {}
		for i, v in { ... } do t[i] = NumberSequenceKeypoint.new(v[1], v[2]) end
		return NumberSequence.new(t)
	end
	-- A particle appears where its attachment is a moment later, so each effect takes turns on a row of them.
	local function pool(n, props)
		local list, i = {}, 0
		for k = 1, n do
			local a = make("Attachment", { Name = "VisualsWorld", Parent = Terrain })
			local q = table.clone(props)
			q.Parent, q.Enabled = a, false
			list[k] = { a = a, e = make("ParticleEmitter", q) }
		end
		return function(at, count, tint)
			i = i % n + 1
			local s = list[i]
			s.a.WorldPosition = at
			if tint then s.e.Color = ColorSequence.new(tint) end
			s.e:Emit(count or 1)
		end, list
	end
	local all = {}
	local function row(n, props)
		local emit, list = pool(n, props)
		for _, s in list do table.insert(all, s.a) end
		return emit
	end
	local WHITE, FROST = Color3.new(1, 1, 1), Color3.fromRGB(225, 236, 250)
	local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local flat = { Texture = RIPPLE, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Speed = NumberRange.new(0.02), SpreadAngle = Vector2.zero, LightEmission = 0.2 }
	local function ripple(life, from, to, clear)
		local q = table.clone(flat)
		q.Lifetime, q.Size, q.Transparency = NumberRange.new(life), keys({ 0, from }, { 1, to }), keys({ 0, clear }, { 1, 1 })
		return q
	end
	local glint = row(28, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Lifetime = NumberRange.new(0.25, 0.55), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 90), Size = keys({ 0, 0 }, { 0.4, 0.5 }, { 1, 0 }), Transparency = keys({ 0, 0.1 }, { 1, 0.5 }) })
	local farGlint = row(28, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Lifetime = NumberRange.new(0.25, 0.6), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 90), Size = keys({ 0, 0 }, { 0.4, 1.7 }, { 1, 0 }), Transparency = keys({ 0, 0.15 }, { 1, 0.5 }) })
	local twinkle = row(12, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 90), Size = keys({ 0, 0 }, { 0.5, 0.22 }, { 1, 0 }), Transparency = keys({ 0, 0 }, { 1, 0.4 }) })
	local powder = row(8, { Texture = SMOKE, Color = ColorSequence.new(FROST), LightInfluence = 0.8, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(60, 60), Drag = 3, Acceleration = Vector3.new(0, -4, 0), Rotation = NumberRange.new(0, 360), Size = keys({ 0, 0.3 }, { 1, 1.1 }), Transparency = keys({ 0, 0.45 }, { 1, 1 }) })
	local breath = row(4, { Texture = SMOKE, Color = ColorSequence.new(WHITE), LightInfluence = 0.7, Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(0.6, 1.1), SpreadAngle = Vector2.new(14, 14), Drag = 1.5, Acceleration = Vector3.new(0, 0.5, 0), Rotation = NumberRange.new(0, 360), Size = keys({ 0, 0.12 }, { 1, 0.9 }), Transparency = keys({ 0, 0.72 }, { 1, 1 }) })
	local drop = row(30, ripple(0.7, 0.1, 1.6, 0.35))
	local wake2 = row(16, ripple(1.6, 0.8, 7, 0.45))
	local foam = row(12, { Texture = SMOKE, Color = ColorSequence.new(WHITE), LightInfluence = 0.8, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(50, 50), Drag = 2, Acceleration = Vector3.new(0, -14, 0), Rotation = NumberRange.new(0, 360), Size = keys({ 0, 0.4 }, { 1, 1.5 }), Transparency = keys({ 0, 0.4 }, { 1, 1 }) })

	local rays = RaycastParams.new()
	rays.FilterType, rays.IgnoreWater = Enum.RaycastFilterType.Exclude, false
	local function cast(from, dir)
		return workspace:Raycast(from, dir, rays)
	end
	local function chance(n) return math.random() < n end

	------------ snow: prints, powder, breath and glitter
	local prints, side, lastStep, cold, nextBreath = {}, 1, nil, -100, 0
	local function print2(at, look, normal)
		local p = make("Part", { Name = "Print", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(120, 142, 182), Transparency = 0.5, Size = Vector3.new(0.75, 0.05, 1.25), Parent = FX.world }, { make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }) })
		local right = look:Cross(normal).Unit
		p.CFrame = CFrame.fromMatrix(at, right, normal)
		table.insert(prints, p)
		if #prints > 40 then table.remove(prints, 1):Destroy() end
		Tween:Create(p, TweenInfo.new(5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 9), { Transparency = 1 }):Play()
		task.delay(14.2, function()
			wake()
			local i = table.find(prints, p)
			if i then table.remove(prints, i) p:Destroy() end
		end)
	end
	local function snowy(char, root, hum, cam, day, now)
		local hit = cast(root.Position, Vector3.new(0, -5, 0))
		local on2 = hit and hit.Material == Enum.Material.Snow
		if on2 then
			cold = now
			local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			if v.Magnitude > 4 and hum.FloorMaterial ~= Enum.Material.Air then
				if not lastStep or (root.Position - lastStep).Magnitude > 2.4 then
					lastStep, side = root.Position, -side
					local look = v.Unit
					local at = hit.Position + look:Cross(Vector3.yAxis) * 0.5 * side
					print2(at + hit.Normal * 0.01, (look - hit.Normal * look:Dot(hit.Normal)).Unit, hit.Normal)
					powder(at + Vector3.new(0, 0.2, 0), v.Magnitude > 22 and 5 or 3)
				end
			end
		end
		local head = char:FindFirstChild("Head")
		if head and now - cold < 12 and now > nextBreath then
			nextBreath = now + 3.4 + math.random()
			breath(head.Position + head.CFrame.LookVector * 0.75 - Vector3.new(0, 0.25, 0), 3)
		end
		if day and now - cold < 12 then
			for _ = 1, 2 do
				local a, r = math.random() * math.pi * 2, 4 + math.random() * 34
				local h = cast(root.Position + Vector3.new(math.cos(a) * r, 14, math.sin(a) * r), Vector3.new(0, -30, 0))
				if h and h.Material == Enum.Material.Snow then twinkle(h.Position + h.Normal * 0.05, 1, WHITE) end
			end
		end
	end

	------------ water: the sun or moon glitters on it, rain rings, and a wake behind you
	local lastWake
	local function watery(root, hum, cam, day, low, now)
		local eye = cam.CFrame.Position
		local dir = day and Lighting:GetSunDirection() or Lighting:GetMoonDirection()
		local tint = day and WHITE:Lerp(Color3.fromRGB(255, 196, 110), low) or Color3.fromRGB(190, 214, 255)
		local level = FX.level
		if not level or chance(0.05) then
			local h = cast(Vector3.new(root.Position.X, eye.Y, root.Position.Z) + cam.CFrame.LookVector * Vector3.new(1, 0, 1) * math.random(5, 90), Vector3.new(0, -160, 0))
			if h and h.Material == Enum.Material.Water then level = h.Position.Y FX.level = level end
		end
		if level and eye.Y > level + 1 and dir.Y > 0.04 then
			local flatDir = (dir * Vector3.new(1, 0, 1))
			flatDir = flatDir.Magnitude > 0.01 and flatDir.Unit or Vector3.xAxis
			local up = eye.Y - level
			-- A mirror would show the sun at this distance. Waves smear it into a long path.
			local far = math.clamp(up * flatDir:Dot(dir) / dir.Y, 6, 170)
			local cross = flatDir:Cross(Vector3.yAxis)
			for _ = 1, day and 4 or 2 do
				local d = far * (0.45 + math.random() ^ 1.6 * 1.9)
				local spot2 = Vector3.new(eye.X, level, eye.Z) + flatDir * d + cross * (math.random() - math.random()) * (5 + d * 0.22)
				local _, seen = cam:WorldToViewportPoint(spot2)
				if seen then
					local h = cast(eye, (spot2 - eye) * 1.05)
					if h and h.Material == Enum.Material.Water then (d > 55 and farGlint or glint)(h.Position + Vector3.new(0, 0.12, 0), 1, tint) end
				end
			end
		end
		if raining() then
			for _ = 1, 5 do
				local a, r = math.random() * math.pi * 2, math.random() ^ 0.7 * 55
				local h = cast(Vector3.new(eye.X + math.cos(a) * r, eye.Y + 25, eye.Z + math.sin(a) * r), Vector3.new(0, -140, 0))
				if h and h.Normal.Y > 0.8 then
					if h.Material == Enum.Material.Water then drop(h.Position + Vector3.new(0, 0.08, 0), 1, WHITE) else twinkle(h.Position + Vector3.new(0, 0.1, 0), 1, FROST) end
				end
			end
		end
		local seat = hum.SeatPart
		local body = seat and seat.AssemblyRootPart or root
		local v = body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		if v.Magnitude > (seat and 10 or 5) and (not lastWake or now - lastWake > (seat and 0.05 or 0.16)) and (seat or hum:GetState() == Enum.HumanoidStateType.Swimming) then
			local back = seat and body.Position - v.Unit * 5 or body.Position
			local h = cast(back + Vector3.new(0, 8, 0), Vector3.new(0, -24, 0))
			if h and h.Material == Enum.Material.Water then
				lastWake = now
				wake2(h.Position + Vector3.new(0, 0.1, 0), 1, WHITE)
				if seat then foam(h.Position + Vector3.new(math.random() * 3 - 1.5, 0.2, math.random() * 3 - 1.5), 3) end
			end
		end
	end

	------------ rain and snow from the real sky
	local fall = make("Part", { Name = "Fall", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1, Size = Vector3.new(90, 1, 90), Parent = FX.world })
	local DOWN = Enum.NormalId.Bottom
	local streaks = make("ParticleEmitter", { Parent = fall, Enabled = false, Texture = SMOKE, EmissionDirection = DOWN, Orientation = Enum.ParticleOrientation.FacingCameraWorldUp, Color = ColorSequence.new(Color3.fromRGB(200, 215, 235)), LightInfluence = 0.6, LightEmission = 0.15, Lifetime = NumberRange.new(0.55, 0.75), Speed = NumberRange.new(75, 95), SpreadAngle = Vector2.new(3, 3), Size = keys({ 0, 0.5 }, { 1, 0.5 }), Squash = keys({ 0, 3 }, { 1, 3 }), Transparency = keys({ 0, 0.45 }, { 1, 0.6 }) })
	local flakes = make("ParticleEmitter", { Parent = fall, Enabled = false, Texture = SMOKE, Rotation = NumberRange.new(0, 360), EmissionDirection = DOWN, Color = ColorSequence.new(WHITE), LightInfluence = 0.7, LightEmission = 0.2, Lifetime = NumberRange.new(5, 7), Speed = NumberRange.new(6, 10), SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(1.2, 0, 0.6), Size = keys({ 0, 0.34 }, { 1, 0.26 }), Transparency = keys({ 0, 0 }, { 0.9, 0.1 }, { 1, 1 }) })
	local nextRoof, roof = 0, false
	local function falling(cam, now)
		local rain, snow2 = 0, 0
		if cam and active() and cfg.realsky and Sky.on then rain, snow2 = Sky.rain, Sky.snow end
		if rain + snow2 > 0 then
			local eye = cam.CFrame.Position
			if now > nextRoof then
				nextRoof = now + 0.25
				roof = cast(eye, Vector3.new(0, 70, 0)) ~= nil or FX.level ~= nil and eye.Y < FX.level
			end
			local ahead = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
			fall.CFrame = CFrame.new(eye + ahead * 22 + Vector3.new(0, 26, 0))
		end
		local r, s = not roof and rain or 0, not roof and snow2 or 0
		streaks.Enabled, flakes.Enabled = r > 0, s > 0
		streaks.Rate, flakes.Rate = 900 * r, 420 * s
	end

	------------ the hours: gold when the sun is low, clear at noon, cool blue at night
	local grade = make("ColorCorrectionEffect", { Name = "VisualsHours", Parent = Lighting })
	local function hours(low, night, dt)
		local want = cfg.on and active() and cfg.hourfx
		local tint = want and WHITE:Lerp(Color3.fromRGB(255, 244, 230), low):Lerp(Color3.fromRGB(226, 235, 255), night) or WHITE
		local k = math.min(dt * 2, 1)
		grade.TintColor = grade.TintColor:Lerp(tint, k)
		grade.Saturation += ((want and 0.06 + 0.14 * low + 0.06 * night or 0) - grade.Saturation) * k
		grade.Contrast += ((want and 0.04 or 0) - grade.Contrast) * k
	end

	------------ nights: halos on the lamps, warm motes around them, and a shooting star now and then
	local halos, nextStar, nextHalo = {}, 0, 0
	local mote = row(10, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Lifetime = NumberRange.new(2.5, 4.5), Speed = NumberRange.new(0.3, 0.9), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 0.25, 0), Size = keys({ 0, 0 }, { 0.3, 0.2 }, { 1, 0 }), Transparency = keys({ 0, 0.2 }, { 1, 0.6 }) })
	local function darken()
		for d, b in halos do b:Destroy() halos[d] = nil end
	end
	local function lampy(cam)
		local near, at = {}, cam.CFrame.Position
		for d in lamps do
			local p = d.Parent
			if p and d.Enabled and d:IsDescendantOf(workspace) and d.Brightness > 0.2 and not d:IsDescendantOf(FX.world) and not d:IsDescendantOf(Player.Character) then
				local pos = p:IsA("BasePart") and p.Position or p:IsA("Attachment") and p.WorldPosition
				local far = pos and (pos - at).Magnitude
				if far and far < 170 then table.insert(near, { far, d, p, pos }) end
			end
		end
		table.sort(near, function(x, y) return x[1] < y[1] end)
		local keep, taken = {}, {}
		for _, e in near do
			if #taken >= 20 then break end
			local free = true
			for _, q in taken do if (q - e[4]).Magnitude < 3 then free = false break end end
			if free then
				table.insert(taken, e[4])
				keep[e[2]] = e
			end
		end
		for d, b in halos do if not keep[d] then b:Destroy() halos[d] = nil end end
		for d, e in keep do
			if not halos[d] then
				local s = math.clamp(d.Range * 0.42, 3, 9)
				local b = make("BillboardGui", { Name = "VisualsHalo", Adornee = e[3], Size = UDim2.fromScale(s, s), LightInfluence = 0, Brightness = 1, Parent = host })
				local g = make("ImageLabel", { Parent = b, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = GLOW, ImageColor3 = d.Color, ImageTransparency = 1 })
				ease(g, 0.8, { ImageTransparency = 0.7 })
				halos[d] = b
			end
			if e[1] < 70 and chance(0.35) then mote(e[4] + Vector3.new(math.random() * 6 - 3, math.random() * 3 - 1.5, math.random() * 6 - 3), 1, d.Color:Lerp(Color3.fromRGB(255, 205, 130), 0.5)) end
		end
	end
	function FX.star()
		local cam = workspace.CurrentCamera
		local a = math.atan2(cam.CFrame.LookVector.Z, cam.CFrame.LookVector.X) + (math.random() - 0.5) * 1.2
		local from = cam.CFrame.Position + Vector3.new(math.cos(a) * 900, 380 + math.random() * 160, math.sin(a) * 900)
		local go = Vector3.new(-math.sin(a), -0.35, math.cos(a)) * (chance(0.5) and 1 or -1)
		go = Vector3.new(go.X, -0.35, go.Z) * 520
		local p = make("Part", { Name = "Star", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = WHITE, Shape = Enum.PartType.Ball, Size = Vector3.one * 3, Position = from, Parent = FX.world })
		local x, y = make("Attachment", { Parent = p, Position = Vector3.new(0, 1.6, 0) }), make("Attachment", { Parent = p, Position = Vector3.new(0, -1.6, 0) })
		make("Trail", { Parent = p, Attachment0 = x, Attachment1 = y, FaceCamera = true, Lifetime = 0.55, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 195, 255)), Transparency = keys({ 0, 0 }, { 1, 1 }), WidthScale = keys({ 0, 1 }, { 1, 0 }) })
		ease(p, 1.1, { Position = from + go, Transparency = 1 }, Enum.EasingStyle.Linear)
		gone(p, 1.8)
	end

	------------ top graphics quality, with a way back when the frame rate cannot take it
	local R, before, slow, rest = settings().Rendering, nil, 0, 0
	local function quality(dt, now)
		if active() and cfg.maxq and now > rest then
			if not before then
				before = R.QualityLevel
				R.QualityLevel = Enum.QualityLevel.Level21
			end
			slow = V.fps and V.fps < 42 and slow + dt or 0
			if slow > 8 then
				rest, slow = now + 90, 0
				R.QualityLevel, before = before, nil
			end
		elseif before then
			R.QualityLevel, before = before, nil
		end
	end

	local tick2, tock = 0, 0
	on(RunService.RenderStepped, function(dt)
		tick2 += dt
		if tick2 < 1 / 30 then return end
		local step = tick2
		tick2 = 0
		safe("world", function()
			local now = os.clock()
			local char, cam = Player.Character, workspace.CurrentCamera
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local h = Lighting.ClockTime
			local day = h > 6 and h < 18
			-- 1 when the sun touches the horizon, 0 one and a half hours away from it.
			local low = math.clamp(1 - math.min(math.abs(h - 6.2), math.abs(h - 17.8)) / 1.5, 0, 1)
			local night = day and 0 or 1 - low
			hours(low, night, step)
			tock += step
			if tock > 1 then
				quality(tock, now)
				tock = 0
			end
			if not (active() and root and hum and cam) then falling() return darken() end
			rays.FilterDescendantsInstances = { char, workspace.zones, FX.world }
			falling(cam, now)
			if cfg.snowfx then snowy(char, root, hum, cam, day, now) end
			if cfg.waterfx then watery(root, hum, cam, day, low, now) end
			if cfg.nightfx and not day then
				if now > nextHalo then nextHalo = now + 0.5 lampy(cam) end
				if nextStar == 0 then nextStar = now + 12 end
				if now > nextStar then nextStar = now + 25 + math.random() * 35 FX.star() end
			else
				nextStar = 0
				if next(halos) then darken() end
			end
		end)
	end)
	local rest0 = FX.rest
	function FX.rest()
		rest0()
		wake()
		darken()
		for _, a in all do a:Destroy() end
		grade:Destroy()
		if before then R.QualityLevel = before end
	end
end

-- Shows every effect with a pretend fish. Nothing is sent to the game.
function V.preview()
	if FX.busy or Player.PlayerGui:FindFirstChild("reel") or Player.PlayerGui:FindFirstChild("shakeui") then return end
	FX.busy = true
	task.spawn(function()
		safe("preview", function()
			local b = make("Frame", { Parent = stage, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.42, 0.42), Size = UDim2.fromOffset(120, 120), BackgroundColor3 = INK, BackgroundTransparency = 0.7 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
			FX.shake(b)
			task.wait(1.4)
			wake()
			b:Destroy()
			task.wait(0.5)
			wake()
			local g = RS.resources.replicated.fishing.reel:Clone()
			g.Name, g.Enabled, g.DisplayOrder = "FischVisualsPretend", true, 8990
			for _, d in g:GetDescendants() do if d:IsA("LuaSourceContainer") then d:Destroy() end end
			g.Parent = host
			local bar = g:FindFirstChild("bar") or g:FindFirstChildWhichIsA("Frame", true)
			local t0, hit, progress = os.clock(), true, 25
			local done = FX.reel(bar, function() return hit, progress end)
			FX.now = { onbar = true, at = 0.5 }
			while os.clock() - t0 < 4 and not Player.PlayerGui:FindFirstChild("reel") do
				wake()
				local t = os.clock() - t0
				bar.fish.Position = UDim2.fromScale(0.5 + 0.28 * math.sin(t * 2.1), bar.fish.Position.Y.Scale)
				bar.playerbar.Position = UDim2.fromScale(0.5 + 0.28 * math.sin(t * 2.1 - 0.5) * (t > 1.4 and t < 2 and -1 or 1), 0.5)
				FX.now.at = bar.fish.Position.X.Scale
				FX.now.onbar = hit
				hit = math.abs(bar.fish.Position.X.Scale - bar.playerbar.Position.X.Scale) < 0.15
				progress = math.min(100, 25 + t * 19)
				bar.progress.bar.Size = UDim2.fromScale(progress / 100, 1)
				task.wait()
			end
			wake()
			FX.now = nil
			done(true)
			g:Destroy()
			local best
			for n, f in okLib and FishLib or {} do
				if type(f) == "table" and f.Rarity == "Mythical" and type(f.Icon) == "string" then best = n break end
			end
			local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
			FX.landed({ Name = best or "Megalodon", Weight = 640.2, Shiny = true, Pretend = true }, { Chance = 0.04 }, true, root and root.Position + root.CFrame.LookVector * 22 - Vector3.new(0, 3, 0))
			task.wait(1.6)
			if cfg.soulfx then for _ = 1, 3 do safe("souls", FX.absorb) task.wait(0.25) end end
		end)
		FX.now = nil
		task.wait(3)
		FX.busy = false
	end)
end
function FX.stop()
	wake()
	pcall(FX.rest)
	wake()
	for _, a in emitters do pcall(a.Destroy, a) end
	stage:Destroy()
	plates:Destroy()
end


local function mouse() local m = UIS:GetMouseLocation() return m.X, m.Y end
local function over(o)
	local x, y = mouse()
	local p, s = o.AbsolutePosition - gui.AbsolutePosition, o.AbsoluteSize
	return x >= p.X and x <= p.X + s.X and y >= p.Y and y <= p.Y + s.Y
end
local held, sliding, moving = false, false, nil
local function press()
	held = true
	if not V.open or not over(win) then return end
	if over(grab) then sliding = true return end
	for _, h in hits do if over(h.obj) then return h.press() end end
	local x, y = mouse()
	local p = win.AbsolutePosition - gui.AbsolutePosition
	if y < p.Y + 46 then moving = Vector2.new(x - p.X, y - p.Y) end
end
local function release()
	held, moving = false, nil
	if sliding then
		sliding = false
		V.set("strength", cfg.strength)
	end
end
function V.show(state)
	wake()
	V.open = state
	gui.Enabled = state
	if state then V.draw() end
end
on(UIS.InputBegan, function(input)
	if input.KeyCode == Enum.KeyCode.End and not UIS:GetFocusedTextBox() then V.show(not V.open) end
	if input.KeyCode == Enum.KeyCode.PageUp and not UIS:GetFocusedTextBox() then
		wake()
		V.clean(not V.cleaned)
	end
	if input.KeyCode == Enum.KeyCode.PageDown and cfg.on and not UIS:GetFocusedTextBox() then
		wake()
		V.compare = false
		V.flip()
	end
end)
local frames, since, nextLamp = 0, os.clock(), 0
on(RunService.RenderStepped, function()
	frames += 1
	local now = os.clock()
	if now - since >= 1 then
		V.fps = frames / (now - since)
		frames, since = 0, now
		if V.open then wake() fps.Text = math.round(V.fps) .. " FPS" end
	end
	-- A flip freezes the game for about half a second, so it waits while you reel or harpoon.
	local gui2 = V.compare and now > V.nextFlip and game.Players.LocalPlayer.PlayerGui
	if gui2 and not gui2:FindFirstChild("reel") and not gui2:FindFirstChild("harpoonMinigame") then
		V.nextFlip = now + 3
		wake()
		V.flip()
	end
	if now > nextLamp then
		nextLamp = now + 2
		wake()
		local ok, e = pcall(light)
		if not ok and V.err ~= e then V.err = e log("lamps:", tostring(e)) end
	end
	if not V.open and not held then return end
	wake()
	local down = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	if down ~= held then
		wake()
		if down then press() else release() end
	end
	if sliding then
		wake()
		local x = mouse()
		cfg.strength = math.round(math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1) * 30) * 5
		V.draw()
	elseif moving then
		wake()
		local x, y = mouse()
		win.Position = UDim2.fromOffset(x - moving.X, y - moving.Y)
	end
end)

function V.unload(swap)
	if not V.alive then return end
	wake()
	V.swap = swap == true
	if V.swap then getgenv().FischVisualsKept = kept.materials end
	V.clean(false)
	V.alive = false
	for _, c in V.conns do pcall(function() c:Disconnect() end) end
	pcall(function() hook:Disconnect() end)
	for _, h in steps do pcall(function() h:Disconnect() end) end
	apply()
	dim()
	bare()
	unphoto()
	refresh()
	pcall(FX.stop)
	gui:Destroy()
	badge.Parent:Destroy()
	lens:Destroy()
end

task.spawn(function()
	for i, d in workspace:GetDescendants() do
		if i % 10000 == 0 then task.wait() wake() end
		known(d)
		sort(d)
	end
	on(workspace.DescendantAdded, function(d)
		known(d)
		if V.cleaned and d:IsA("BillboardGui") then wake() pcall(veil, d) end
		-- Parts get their final look a moment after they appear.
		if d:IsA("BasePart") then task.delay(1, function() if V.alive and d.Parent then wake() sort(d) end end) end
	end)
	surfaces()
end)
task.spawn(function()
	while V.alive do
		if cfg.realsky and cfg.city ~= "" and os.clock() >= Sky.next then Sky.fetch() end
		task.wait(2)
	end
end)
apply()
refresh()
V.draw()
V.ready = true
log("loaded")
