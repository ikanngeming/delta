--[[
  BP Grid + Inventory + Auto Collect (Growblox)
  Memakai cara yang sama dengan script Kzoyz: data world / inventori / fungsi
  place & pukul milik game dicari lewat getgc(), jadi TIDAK perlu rekam remote.

  Fitur:
   - Dropdown block otomatis dari inventori (refresh sendiri saat inventori berubah)
   - Grid 5x5 bisa dipilih tile-nya (+ preset) dan bisa dikalibrasi X/Y
   - Mode: Place + Break / Break saja / Place saja
   - Auto Collect drop di tile grid (dan opsional di sekitar karakter)
]]

local G = (getgenv and getgenv()) or _G
if G.__KzoyzBP and G.__KzoyzBP.Cleanup then pcall(G.__KzoyzBP.Cleanup) end
local Session = { Conns = {} }
G.__KzoyzBP = Session
local function alive() return G.__KzoyzBP == Session end


---------------------------------------------------------------------
-- GUI AWAL (muncul duluan, menampilkan tahap & error kalau gagal)
---------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "KzoyzBP"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
if syn and syn.protect_gui then pcall(syn.protect_gui, gui) end
do
	local cands = {}
	if gethui then cands[#cands + 1] = function() return gethui() end end
	cands[#cands + 1] = function() return game:GetService("CoreGui") end
	cands[#cands + 1] = function() return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui", 5) end
	for _, f in ipairs(cands) do
		local ok, parent = pcall(f)
		if ok and parent then
			local ok2 = pcall(function() gui.Parent = parent end)
			if ok2 and gui.Parent then break end
		end
	end
end

local bootLabel = Instance.new("TextBox")
bootLabel.Size = UDim2.fromOffset(380, 70)
bootLabel.Position = UDim2.fromOffset(20, 60)
bootLabel.BackgroundColor3 = Color3.fromRGB(22, 22, 30)
bootLabel.TextColor3 = Color3.fromRGB(230, 230, 245)
bootLabel.Font, bootLabel.TextSize = Enum.Font.Code, 12
bootLabel.TextWrapped, bootLabel.MultiLine = true, true
bootLabel.ClearTextOnFocus = false
bootLabel.TextXAlignment, bootLabel.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
bootLabel.Text = "BP memuat..."
bootLabel.Parent = gui

local stage = "awal"
local function step(t)
	stage = t
	bootLabel.Text = "BP memuat: " .. t
end

local function need(parent, name, sec)
	local x = parent:WaitForChild(name, sec or 10)
	if not x then
		local names = {}
		for _, c in ipairs(parent:GetChildren()) do names[#names + 1] = c.Name end
		error("tidak ketemu: " .. name .. " di " .. parent.Name .. "\nIsi " .. parent.Name .. ": " .. table.concat(names, ", "))
	end
	return x
end

Session.Cleanup = function()
	Session.Dead = true
	if Session.OnCleanup then pcall(Session.OnCleanup) end
	for _, c in ipairs(Session.Conns) do pcall(function() c:Disconnect() end) end
	pcall(function() gui:Destroy() end)
	if G.__KzoyzBP == Session then G.__KzoyzBP = nil end
end

local function main()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = need(LocalPlayer, "PlayerGui")
step("modul game")

-- Nama folder/modul game sekarang diacak, jadi modul dicari lewat BENTUK isinya (bukan namanya)
local WorldRemotes = nil -- game lama saja
for _, ch in ipairs(ReplicatedStorage:GetChildren()) do
	if ch.Name == "WorldRemotes" then WorldRemotes = ch end
end
local SetTileRemote = WorldRemotes and WorldRemotes:FindFirstChild("SetTile")
local TakeDropRemote = WorldRemotes and WorldRemotes:FindFirstChild("TakeDrop")

local function looksItemDB(t)
	local n = 0
	for k, v in pairs(t) do
		if type(k) == "number" and type(v) == "table" and type(rawget(v, "name")) == "string" then
			n += 1
			if n >= 10 then return true end
		end
	end
	return false
end
local function looksInv(t)
	return type(rawget(t, "count")) == "function" and type(rawget(t, "room")) == "function"
		and type(rawget(t, "add")) == "function" and type(rawget(t, "remove")) == "function"
end
local function looksNet(t)
	return type(rawget(t, "call")) == "function" and type(rawget(t, "on")) == "function"
		and rawget(t, "tile") ~= nil
end

local ItemDB, InventoryModule, Net = nil, nil, nil
local NetOk = false
local ModNames = {}

step("cari modul game")
do
	local function scan(list)
		for _, m in ipairs(list) do
			if ItemDB and InventoryModule and Net then return end
			if typeof(m) == "Instance" and m:IsA("ModuleScript") then
				ModNames[#ModNames + 1] = m.Name
				local ok, res = pcall(require, m)
				if ok and type(res) == "table" then
					pcall(function()
						if not ItemDB and looksItemDB(res) then ItemDB = res
						elseif not InventoryModule and looksInv(res) then InventoryModule = res
						elseif not Net and looksNet(res) then Net = res end
					end)
				end
			end
		end
	end
	-- 1) modul yang sudah dimuat game, di dalam ReplicatedStorage
	local loaded = {}
	if getloadedmodules then
		local ok, l = pcall(getloadedmodules)
		if ok and type(l) == "table" then loaded = l end
	end
	local inRS = {}
	for _, m in ipairs(loaded) do
		if typeof(m) == "Instance" and m:IsDescendantOf(ReplicatedStorage) then inRS[#inRS + 1] = m end
	end
	scan(inRS)
	-- 2) semua ModuleScript di ReplicatedStorage
	if not (ItemDB and InventoryModule) then scan(ReplicatedStorage:GetDescendants()) end
	-- 3) modul lain yang sudah dimuat (selain milik Roblox sendiri)
	if not (ItemDB and InventoryModule) then
		local skip = { game:GetService("CoreGui"), game:GetService("CorePackages") }
		local rest = {}
		for _, m in ipairs(loaded) do
			if typeof(m) == "Instance" then
				local bad = false
				for _, p in ipairs(skip) do if m:IsDescendantOf(p) then bad = true break end end
				if not bad then rest[#rest + 1] = m end
			end
		end
		scan(rest)
	end
end
NetOk = Net ~= nil
local ItemDBOk = ItemDB ~= nil
if not ItemDB then ItemDB = {} end -- cadangan: nama item tampil "Item #id"
step("modul game selesai")

---------------------------------------------------------------------
-- PENGATURAN
---------------------------------------------------------------------
local MODES = { "Place + Break", "Break saja", "Place saja" }
local S = {
	Running = false, RunId = 0,
	Mode = "Place + Break",
	PlaceMs = 250, BreakMs = 220, AfterBreakMs = 300,
	SelectedId = nil,
	Offsets = {},            -- tile grid terpilih, kunci "dx,dy"
	CalibX = 0, CalibY = 0,
	BreakBg = true,          -- ikut pecah background
	MutePunch = true,
	AutoCollect = true,      -- ambil drop di tile grid
	CollectAround = false,   -- ambil drop di sekitar karakter
	CollectRadius = 3,
	Placed = 0, Broken = 0, Collected = 0, CollectFail = 0,
	LastAction = "-",
}
local Refs = {}
local Drops = {}
local DropFailUntil = {}
local HitCount, PlacedAt = {}, {}
local PLACE_GUARD = 0.32
local statusLabel -- diisi saat UI dibuat

---------------------------------------------------------------------
-- CARI DATA & FUNGSI GAME (getgc)
---------------------------------------------------------------------
local getconsts = (debug and debug.getconstants) or getconstants

local function isSetTileFn(fn)
	if not getconsts then return false end
	if islclosure and not islclosure(fn) then return false end
	local ok, consts = pcall(getconsts, fn)
	if not ok or type(consts) ~= "table" then return false end
	local a, b, c = false, false, false
	for _, k in pairs(consts) do
		if k == "tile" or k == "SetTile" then a = true
		elseif k == "placedAt" then b = true
		elseif k == "flips" then c = true end
	end
	return a and b and c
end

local function isPunchFn(fn)
	if not getconsts then return false end
	if islclosure and not islclosure(fn) then return false end
	local ok, consts = pcall(getconsts, fn)
	if not ok or type(consts) ~= "table" then return false end
	local a, b = false, false
	for _, k in pairs(consts) do
		if k == "Empty the Vending Machine first!" then a = true
		elseif k == "newCrack" or k == "HarvestProvider" then b = true end
	end
	return a and b
end

local function isStateHolder(v)
	local fn = rawget(v, "state")
	if type(fn) ~= "function" then return false end
	local ok, s = pcall(fn)
	return ok and type(s) == "table" and type(s.x) == "number" and type(s.y) == "number"
		and s.facing ~= nil and s.vx ~= nil
end

-- pastikan fungsi milik game, bukan milik script ini
local function isGameFn(fn)
	if isexecutorclosure then
		local ok, res = pcall(isexecutorclosure, fn)
		if ok and res then return false end
	end
	local ok, src = pcall(debug.info, fn, "s")
	if ok and type(src) == "string" and src ~= "" and not string.find(src, "GameGui", 1, true) then
		return false
	end
	return true
end

local function getUpvalues(fn)
	if debug and debug.getupvalues then
		local ok, ups = pcall(debug.getupvalues, fn)
		if ok and type(ups) == "table" then return ups end
	end
	local out = {}
	local gu = (debug and debug.getupvalue) or getupvalue
	if gu then
		for i = 1, 60 do
			local ok, v = pcall(gu, fn, i)
			if not ok then break end
			out[i] = v
		end
	end
	return out
end

local function isDropList(t)
	if type(t) ~= "table" or t == Refs.World then return false end
	local first = rawget(t, 1)
	if first == nil then return next(t) == nil end
	return type(first) == "table" and rawget(first, "uid") ~= nil and rawget(first, "frame") ~= nil
end

function Drops.findUpdate()
	local w, list = Refs.World, Drops.list
	local wd = w and rawget(w, "dropTaken")
	if type(wd) ~= "function" or not list then return false end
	for _, u in pairs(getUpvalues(wd)) do
		if type(u) == "function" then
			for _, uu in pairs(getUpvalues(u)) do
				if rawequal(uu, list) then Drops.update = u return true end
			end
		end
	end
	return false
end

local function findDropList()
	local w = Refs.World
	local dl = w and rawget(w, "dropList")
	if type(dl) == "function" then
		local ok, l = pcall(dl)
		if ok and isDropList(l) then
			if Drops.list ~= l then Drops.update = nil end
			Drops.list = l
			if not Drops.update then Drops.findUpdate() end
			return true
		end
	end
	return Drops.list ~= nil
end

local function findRefs()
	Refs.World, Refs.Inv, Refs.SetTile, Refs.State, Refs.Punch, Refs.Gems = nil, nil, nil, nil, nil, nil
	if not getgc then return false, "Executor tidak punya getgc()" end
	local n = 0
	for _, v in ipairs(getgc(true)) do
		n += 1
		if n % 4000 == 0 then task.wait() end
		local tv = type(v)
		if tv == "table" then
			if not Refs.World then
				local ok, isWorld = pcall(function()
					return type(rawget(v, "fg")) == "table" and type(rawget(v, "bg")) == "table"
						and type(rawget(v, "w")) == "number" and type(rawget(v, "h")) == "number"
						and rawget(v, "spawn") ~= nil
				end)
				if ok and isWorld then Refs.World = v end
			end
			if not Refs.Inv then
				local ok, isInv = pcall(function()
					if type(rawget(v, "slots")) ~= "table" or rawget(v, "capacity") == nil then return false end
					local mt = getmetatable(v)
					if InventoryModule and mt == InventoryModule then return true end
					return type(mt) == "table" and type(rawget(mt, "count")) == "function"
						and type(rawget(mt, "room")) == "function"
				end)
				if ok and isInv then Refs.Inv = v end
			end
			if not Refs.State then
				local ok, isHolder = pcall(isStateHolder, v)
				if ok and isHolder then Refs.State = rawget(v, "state") end
			end
			if not Refs.Gems then
				local ok, isG = pcall(function() return type(rawget(v, "addGems")) == "function" end)
				if ok and isG then Refs.Gems = v end
			end
		elseif tv == "function" and (not Refs.SetTile or not Refs.Punch) and isGameFn(v) then
			if not Refs.SetTile and isSetTileFn(v) then Refs.SetTile = v
			elseif not Refs.Punch and isPunchFn(v) then Refs.Punch = v end
		end
		if Refs.World and Refs.Inv and Refs.SetTile and Refs.State and Refs.Punch and Refs.Gems then break end
	end
	if Refs.World then findDropList() end
	return Refs.World ~= nil
end

local function refsText()
	return "ItemDB " .. (ItemDBOk and "OK" or "TIDAK") .. " | World " .. (Refs.World and "OK" or "TIDAK")
		.. " | Inv " .. (Refs.Inv and "OK" or "TIDAK")
		.. " | Place " .. (Refs.SetTile and "OK" or "cadangan")
		.. " | Pukul " .. (Refs.Punch and "OK" or "cadangan")
		.. " | Posisi " .. (Refs.State and "OK" or "cadangan")
		.. " | Drop " .. (Drops.list and "OK" or "TIDAK")
end

---------------------------------------------------------------------
-- ITEM & INVENTORI
---------------------------------------------------------------------
local function itemName(id)
	local it = ItemDB[id]
	return (it and it.name) or ("Item #" .. tostring(id))
end

local function invCount(id)
	if not Refs.Inv then return 0 end
	local ok, n = pcall(function() return Refs.Inv:count(id) end)
	return ok and n or 0
end

local function isPlaceable(id)
	if not ItemDBOk then return true end
	local it = ItemDB[id]
	if not it then return false end
	if it.kind == "tool" or it.kind == "cloth" or it.kind == "clothes" or it.kind == "consumable" then return false end
	if it.lock or it.area then return false end
	return true
end

local function placeableIds()
	local ids, seen = {}, {}
	if Refs.Inv then
		for _, slot in ipairs(Refs.Inv.slots) do
			if slot.id and (slot.n or 0) > 0 and isPlaceable(slot.id) and not seen[slot.id] then
				seen[slot.id] = true
				ids[#ids + 1] = slot.id
			end
		end
	end
	table.sort(ids)
	return ids
end

---------------------------------------------------------------------
-- WORLD: tile & posisi karakter
---------------------------------------------------------------------
local function tileAt(layer, x, y)
	local w = Refs.World
	if not w or x < 0 or y < 0 or x >= w.w or y >= w.h then return nil end
	local grid = w[layer]
	local row = grid and grid[y]
	return row and (row[x] or 0) or nil
end

local function getView()
	local gg = PlayerGui:FindFirstChild("GameGui")
	local cam = gg and gg:FindFirstChild("World") and gg.World:FindFirstChild("Camera")
	local tiles = cam and cam:FindFirstChild("Tiles")
	local pv = cam and cam:FindFirstChild("PlayerView")
	if not (tiles and pv) then return nil end
	local sample = tiles:FindFirstChildWhichIsA("ImageLabel")
	if not sample or sample.AbsoluteSize.X <= 0 then return nil end
	return { tiles = tiles, pv = pv, ts = sample.AbsoluteSize.X }
end

local function getPlayerTile()
	if Refs.State then
		local ok, s = pcall(Refs.State)
		if ok and type(s) == "table" and type(s.x) == "number" then
			if s.active == false then return nil end
			return math.floor(s.x) + S.CalibX, math.floor(s.y - 0.475) + S.CalibY
		end
	end
	local v = getView()
	if not v then return nil end
	local center = v.pv.AbsolutePosition + v.pv.AbsoluteSize / 2
	local rel = center - v.tiles.AbsolutePosition
	return math.floor(rel.X / v.ts) + S.CalibX, math.floor(rel.Y / v.ts) + S.CalibY
end

local function sortedOffsets()
	local list = {}
	for key in pairs(S.Offsets) do
		local dx, dy = string.match(key, "^(-?%d+),(-?%d+)$")
		list[#list + 1] = { dx = tonumber(dx), dy = tonumber(dy) }
	end
	table.sort(list, function(a, b)
		if a.dy ~= b.dy then return a.dy < b.dy end
		return a.dx < b.dx
	end)
	return list
end

---------------------------------------------------------------------
-- AKSI DASAR: place & pukul
---------------------------------------------------------------------
local function sendSetTile(layer, x, y, id)
	if Refs.SetTile then
		local ok, err = pcall(Refs.SetTile, layer, x, y, id, false, false)
		if ok then return true end
		warn("[BP] setTile game gagal, pakai remote langsung: " .. tostring(err))
	end
	if NetOk and type(Net) == "table" and type(Net.tile) == "table" then
		local ok = pcall(Net.tile.send, { layer = (layer == "bg") and 2 or 1, x = x, y = y, id = id, flip = false })
		if not ok then return false end
	elseif SetTileRemote then
		SetTileRemote:FireServer(layer, x, y, id, false)
	else
		return false
	end
	local grid = Refs.World and Refs.World[layer]
	if grid and grid[y] then grid[y][x] = id end
	return true
end

local function sendHitFx(x, y)
	if NetOk and type(Net) == "table" and Net.act then
		pcall(Net.act.send, { x = x + 0.5, y = y + 0.5 })
	end
end

local function hitsNeeded(id)
	local it = ItemDB[id]
	if not it then return 4 end
	local h = (it.kind == "seed") and 20 or it.hits
	return tonumber(h) or 4
end

local function canBreak(id)
	if id == 0 then return false end
	local it = ItemDB[id]
	if not it then return true end
	if it.lock or it.area or it.vend or it.display then return false end
	local h = (it.kind == "seed") and 20 or it.hits
	return h == nil or h > 0
end

-- Place 1 tile kalau kosong. Hasil: "place" / "habis" / nil
local function tryPlace(x, y)
	local sel = S.SelectedId
	if not sel then return nil end
	local fg = tileAt("fg", x, y)
	if fg == nil then return nil end
	local bg = tileAt("bg", x, y)
	local it = ItemDB[sel]
	local layer = (it and it.background) and "bg" or "fg"
	local cur = (layer == "bg") and bg or fg
	if not (cur == 0 and (layer == "bg" or fg == 0)) then return nil end
	if invCount(sel) <= 0 then return "habis" end

	sendSetTile(layer, x, y, sel)
	if Refs.Inv then pcall(function() Refs.Inv:remove(sel, 1) end) end
	local key = x .. "," .. y
	HitCount[key] = nil
	PlacedAt[key] = os.clock()
	S.Placed += 1
	S.LastAction = "Place " .. itemName(sel) .. " (" .. x .. "," .. y .. ")"
	return "place"
end

local function breakableAt(x, y)
	local fg = tileAt("fg", x, y)
	if fg == nil then return false end
	if fg ~= 0 then return canBreak(fg) end
	local bg = tileAt("bg", x, y)
	return S.BreakBg and bg ~= nil and bg ~= 0 and canBreak(bg)
end

-- Pukul 1 kali. Hasil: "hit" / "broke" / nil
local function tryBreak(x, y)
	local key = x .. "," .. y
	local fg = tileAt("fg", x, y)
	if fg == nil then return nil end
	local bg = tileAt("bg", x, y)
	local layer, id
	if fg ~= 0 then layer, id = "fg", fg
	elseif S.BreakBg and bg ~= 0 then layer, id = "bg", bg end
	if not layer or not canBreak(id) then return nil end

	local t = PlacedAt[key]
	if t then
		local age = os.clock() - t
		if age < PLACE_GUARD then task.wait(PLACE_GUARD - age) end
		PlacedAt[key] = nil
	end

	if Refs.Punch then
		local ok, err = pcall(Refs.Punch, x, y, S.MutePunch or nil, nil)
		if not ok then
			S.LastAction = "Error pukul: " .. tostring(err)
			return nil
		end
		if tileAt(layer, x, y) ~= id then
			S.Broken += 1
			S.LastAction = "Break " .. itemName(id) .. " (" .. x .. "," .. y .. ")"
			return "broke"
		end
		S.LastAction = "Pukul " .. itemName(id) .. " (" .. x .. "," .. y .. ")"
		return "hit"
	end

	-- cadangan: hitung pukulan sendiri
	local hc = HitCount[key]
	if not hc or hc.id ~= id or hc.layer ~= layer then
		hc = { id = id, layer = layer, n = 0 }
		HitCount[key] = hc
	end
	hc.n += 1
	sendHitFx(x, y)
	if hc.n >= hitsNeeded(id) then
		sendSetTile(layer, x, y, 0)
		HitCount[key] = nil
		S.Broken += 1
		S.LastAction = "Break " .. itemName(id) .. " (" .. x .. "," .. y .. ")"
		return "broke"
	end
	S.LastAction = "Pukul " .. itemName(id) .. " " .. hc.n .. "/" .. hitsNeeded(id)
	return "hit"
end

---------------------------------------------------------------------
-- AUTO COLLECT (ambil drop lewat fungsi ambil-drop game)
---------------------------------------------------------------------
local function applyTaken(d, left)
	local list = Drops.list
	if not list or not table.find(list, d) then return end
	if not Drops.update then Drops.findUpdate() end
	if Drops.update then
		local ok = pcall(Drops.update, d, left)
		if ok then
			if left > 0 then
				d.flown = nil
				if typeof(d.frame) == "Instance" then pcall(function() d.frame.Visible = not d.culled end) end
			end
			return
		end
	end
	d.n = left
	if left > 0 then
		d.flown = nil
		if typeof(d.frame) == "Instance" then pcall(function() d.frame.Visible = not d.culled end) end
	else
		local i = table.find(list, d)
		if i then table.remove(list, i) end
		if typeof(d.frame) == "Instance" then pcall(function() d.frame:Destroy() end) end
	end
end

local function takeDrop(d)
	local worldTake = Refs.World and rawget(Refs.World, "takeDrop")
	if type(worldTake) ~= "function" and not TakeDropRemote then return false end
	if d.taking or d.pending or d.display or (d.n or 0) <= 0 then return false end
	if d.armed == false and d.id ~= 112 then return false end
	local now = os.clock()
	if DropFailUntil[d.uid] and now < DropFailUntil[d.uid] then return false end

	local amount = d.n
	if d.id ~= 112 and Refs.Inv then -- 112 = gems, tidak makan slot
		local okr, room = pcall(function() return Refs.Inv:room(d.id) end)
		if okr and type(room) == "number" then amount = math.min(amount, room) end
	end
	if amount <= 0 then DropFailUntil[d.uid] = now + 1 return false end

	d.taking = true
	if typeof(d.frame) == "Instance" then pcall(function() d.frame.Visible = false end) end
	local ok, taken
	if type(worldTake) == "function" then
		ok, taken = pcall(worldTake, d.uid, amount)
	else
		ok, taken = pcall(TakeDropRemote.InvokeServer, TakeDropRemote, d.uid, amount)
	end
	d.taking = false

	if not (ok and type(taken) == "number" and taken > 0) then
		S.CollectFail += 1
		d.refused = os.clock()
		d.failN = (d.failN or 0) + 1
		DropFailUntil[d.uid] = os.clock() + math.min(8, d.failN)
		d.flown = nil
		if typeof(d.frame) == "Instance" then pcall(function() d.frame.Visible = not d.culled end) end
		return false
	end
	DropFailUntil[d.uid] = nil
	if d.id == 112 then
		if Refs.Gems then pcall(Refs.Gems.addGems, taken) end
	elseif Refs.Inv then
		pcall(function() Refs.Inv:add(d.id, taken) end)
	end
	applyTaken(d, math.max(0, (d.n or 0) - taken))
	S.Collected += taken
	S.LastAction = "Collect " .. itemName(d.id) .. " x" .. taken
	return true
end

local function inTile(t, x, y)
	return x >= t.x - 0.15 and x < t.x + 1.15 and y >= t.y - 0.15 and y < t.y + 1.15
end

local function canTry(d, now)
	if type(d) ~= "table" or d.taking or (d.n or 0) <= 0 or type(d.x) ~= "number" then return false end
	if d.armed == false and d.id ~= 112 then return false end
	local fail = DropFailUntil[d.uid]
	return not (fail and now < fail)
end

local nextDropTick, nextDropScan = 0, 0
local function collectTick()
	if not (S.AutoCollect or S.CollectAround) then return end
	local now = os.clock()
	if now < nextDropTick then return end
	nextDropTick = now + 0.1
	local list = Drops.list
	if not list then
		if now >= nextDropScan then
			nextDropScan = now + 5
			findDropList()
		end
		return
	end
	local ok, s = false, nil
	if Refs.State then ok, s = pcall(Refs.State) end
	if not (ok and type(s) == "table" and type(s.x) == "number") then return end
	local px, py = getPlayerTile()
	local tiles = {}
	if S.AutoCollect and px then
		for _, o in ipairs(sortedOffsets()) do tiles[#tiles + 1] = { x = px + o.dx, y = py + o.dy } end
	end
	local cx, cy = s.x, s.y - 0.475
	local R = (S.CollectRadius or 3) + 0.2
	for i = #list, 1, -1 do
		local d = list[i]
		if canTry(d, now) then
			local hit = S.CollectAround and math.abs(d.x - cx) <= R and math.abs(d.y - cy) <= R
			if not hit then
				for _, t in ipairs(tiles) do
					if inTile(t, d.x, d.y) then hit = true break end
				end
			end
			if hit then task.spawn(takeDrop, d) end
		end
	end
end
table.insert(Session.Conns, RunService.Heartbeat:Connect(function()
	if alive() then pcall(collectTick) end
end))

-- tunggu drop di tile ini terambil (supaya tidak tertimpa block baru)
local function waitTileDrops(t, maxSec)
	local list = Drops.list
	if not list then return end
	local t0 = os.clock()
	while os.clock() - t0 < maxSec and alive() and S.Running do
		local now, busy = os.clock(), false
		for _, d in ipairs(list) do
			if type(d) == "table" and type(d.x) == "number" and (d.n or 0) > 0 and inTile(t, d.x, d.y)
				and (d.taking or canTry(d, now)) then
				busy = true
				break
			end
		end
		if not busy then return end
		task.wait()
	end
end

---------------------------------------------------------------------
-- LOOP: place semua tile dulu, lalu break satu per satu
---------------------------------------------------------------------
local updateStatus
local stopFarm

local function waitMs(ms)
	task.wait(math.max(ms or 0, 10) / 1000)
	return S.Running and alive()
end

local function validate()
	if not Refs.World then return "Data world belum ketemu. Tekan 'Hubungkan ulang'" end
	if next(S.Offsets) == nil then return "Pilih tile dulu di Grid" end
	if not getPlayerTile() then return "Kamu belum masuk world" end
	if S.Mode ~= "Break saja" and not S.SelectedId then return "Pilih block dari inventori" end
	return nil
end

local function farmLoop(runId)
	local lastStatus = 0
	while S.Running and alive() and S.RunId == runId do
		local doPlace = S.Mode ~= "Break saja"
		local doBreak = S.Mode ~= "Place saja"

		local px, py = getPlayerTile()
		if not px then stopFarm("Karakter tidak ditemukan (keluar world?)") return end
		local tiles = {}
		for _, o in ipairs(sortedOffsets()) do tiles[#tiles + 1] = { x = px + o.dx, y = py + o.dy } end

		local acted, outOfBlock = false, false

		-- 1) place semua tile kosong
		if doPlace then
			for _, t in ipairs(tiles) do
				if not S.Running then break end
				local r = tryPlace(t.x, t.y)
				if r == "habis" then outOfBlock = true break
				elseif r == "place" then
					acted = true
					if not waitMs(S.PlaceMs) then break end
				end
			end
		end

		-- 2) pukul tiap tile sampai habis (block depan lalu background)
		if doBreak then
			for _, t in ipairs(tiles) do
				local n = 0
				while S.Running and alive() do
					local r = tryBreak(t.x, t.y)
					n += 1
					if r == nil then break end
					acted = true
					task.wait(S.BreakMs / 1000)
					if r == "broke" then
						if S.AfterBreakMs > 0 then task.wait(S.AfterBreakMs / 1000) end
						if not breakableAt(t.x, t.y) then break end
					end
					if n > 80 then break end
				end
				if not S.Running then break end
			end
		end

		if not S.Running or not alive() then break end

		-- 3) tunggu drop di tile grid terambil
		if S.AutoCollect and doBreak then
			for _, t in ipairs(tiles) do waitTileDrops(t, 0.5) end
		end

		if not acted then
			local sel = S.SelectedId
			if outOfBlock or (doPlace and sel and invCount(sel) <= 0) then
				stopFarm("Block " .. itemName(sel) .. " di inventori habis")
				return
			end
			if not waitMs(S.BreakMs) then break end
		end

		if os.clock() - lastStatus > 1 then
			lastStatus = os.clock()
			updateStatus()
		end
	end
	updateStatus()
end

local setRunningVisual
stopFarm = function(reason)
	S.Running = false
	if setRunningVisual then setRunningVisual() end
	if reason then S.LastAction = "Berhenti: " .. reason end
	updateStatus()
end

local function startFarm()
	if S.Running then return end
	local err = validate()
	if err then S.LastAction = err updateStatus() return end
	table.clear(HitCount)
	table.clear(PlacedAt)
	S.Running = true
	S.RunId += 1
	if setRunningVisual then setRunningVisual() end
	updateStatus()
	task.spawn(farmLoop, S.RunId)
end

---------------------------------------------------------------------
-- UI
---------------------------------------------------------------------
step("membuat UI")

local C_BG, C_BTN = Color3.fromRGB(22, 22, 30), Color3.fromRGB(50, 50, 78)
local C_ON, C_OFF, C_ME = Color3.fromRGB(46, 160, 90), Color3.fromRGB(48, 48, 60), Color3.fromRGB(60, 110, 220)

local function corner(i, r) local c = Instance.new("UICorner", i) c.CornerRadius = UDim.new(0, r or 8) return c end

local panel = Instance.new("Frame", gui)
panel.Size = UDim2.fromOffset(268, 520)
panel.Position = UDim2.fromOffset(20, 60)
panel.BackgroundColor3 = C_BG
panel.BorderSizePixel = 0
panel.Active, panel.Draggable = true, true
corner(panel, 10)
Instance.new("UIStroke", panel).Color = Color3.fromRGB(70, 70, 95)

local bar = Instance.new("Frame", panel)
bar.Size = UDim2.new(1, 0, 0, 30)
bar.BackgroundColor3 = Color3.fromRGB(38, 38, 66)
bar.BorderSizePixel = 0
corner(bar, 10)

local title = Instance.new("TextLabel", bar)
title.Size, title.Position, title.BackgroundTransparency = UDim2.new(1, -70, 1, 0), UDim2.fromOffset(10, 0), 1
title.Text, title.TextColor3, title.Font, title.TextSize = "BP Grid + Collect", Color3.new(1, 1, 1), Enum.Font.GothamBold, 14
title.TextXAlignment = Enum.TextXAlignment.Left

local body = Instance.new("ScrollingFrame", panel)
body.Size, body.Position = UDim2.new(1, 0, 1, -30), UDim2.fromOffset(0, 30)
body.BackgroundTransparency, body.BorderSizePixel = 1, 0
body.ScrollBarThickness = 4
body.CanvasSize = UDim2.new()
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
local layout = Instance.new("UIListLayout", body)
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
local pad = Instance.new("UIPadding", body)
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 12)

local order = 0
local function add(inst)
	order += 1
	inst.LayoutOrder = order
	inst.Parent = body
	return inst
end

local function mkLabel(text, size, color)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.BackgroundTransparency = 1
	l.Font, l.TextSize, l.TextWrapped = Enum.Font.Gotham, size or 12, true
	l.TextColor3 = color or Color3.fromRGB(205, 205, 225)
	l.TextXAlignment, l.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
	l.Text = text
	return add(l)
end

local function mkButton(text, cb, h)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, h or 30)
	b.BackgroundColor3 = C_BTN
	b.TextColor3, b.Font, b.TextSize, b.Text = Color3.new(1, 1, 1), Enum.Font.GothamBold, 13, text
	b.TextWrapped = true
	corner(b)
	b.MouseButton1Click:Connect(function() cb(b) end)
	return add(b)
end

local function mkToggle(text, init, cb)
	local row = Instance.new("TextButton")
	row.Size = UDim2.new(1, 0, 0, 30)
	row.BackgroundColor3 = Color3.fromRGB(34, 34, 54)
	row.Text, row.AutoButtonColor = "", false
	corner(row)
	local lbl = Instance.new("TextLabel", row)
	lbl.Size, lbl.Position, lbl.BackgroundTransparency = UDim2.new(1, -60, 1, 0), UDim2.fromOffset(10, 0), 1
	lbl.Text, lbl.TextColor3, lbl.Font, lbl.TextSize = text, Color3.new(1, 1, 1), Enum.Font.GothamBold, 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	local pill = Instance.new("Frame", row)
	pill.Size, pill.Position = UDim2.fromOffset(42, 18), UDim2.new(1, -50, 0.5, -9)
	corner(pill, 9)
	local knob = Instance.new("Frame", pill)
	knob.Size, knob.BackgroundColor3 = UDim2.fromOffset(14, 14), Color3.new(1, 1, 1)
	corner(knob, 7)
	local function paint(v)
		pill.BackgroundColor3 = v and C_ON or Color3.fromRGB(95, 45, 45)
		knob.Position = v and UDim2.new(1, -16, 0, 2) or UDim2.fromOffset(2, 2)
	end
	local val = init
	paint(val)
	row.MouseButton1Click:Connect(function()
		val = not val
		paint(val)
		cb(val)
	end)
	add(row)
	return function(v) val = v paint(v) end
end

-- baris  [label]  [-] [+]  : mengubah angka
local function mkStepper(fmt, get, set, step, lo, hi)
	local row = Instance.new("Frame")
	row.Size, row.BackgroundTransparency = UDim2.new(1, 0, 0, 28), 1
	local lbl = Instance.new("TextLabel", row)
	lbl.Size, lbl.BackgroundTransparency = UDim2.new(1, -66, 1, 0), 1
	lbl.TextColor3, lbl.Font, lbl.TextSize = Color3.fromRGB(215, 215, 235), Enum.Font.Gotham, 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	local function refresh() lbl.Text = string.format(fmt, get()) end
	local function btn(txt, x, d)
		local b = Instance.new("TextButton", row)
		b.Size, b.Position = UDim2.fromOffset(30, 26), UDim2.new(1, x, 0, 1)
		b.BackgroundColor3 = C_BTN
		b.Text, b.TextColor3, b.Font, b.TextSize = txt, Color3.new(1, 1, 1), Enum.Font.GothamBold, 15
		corner(b, 6)
		b.MouseButton1Click:Connect(function()
			set(math.clamp(get() + d * step, lo, hi))
			refresh()
			updateStatus()
		end)
	end
	btn("-", -64, -1)
	btn("+", -32, 1)
	refresh()
	add(row)
	return refresh
end

-- tombol X dan minimize
local minimized = false
local function barBtn(text, xOff, cb)
	local b = Instance.new("TextButton", bar)
	b.Size, b.Position = UDim2.fromOffset(26, 22), UDim2.new(1, xOff, 0, 4)
	b.BackgroundColor3 = Color3.fromRGB(70, 70, 110)
	b.Text, b.TextColor3, b.Font, b.TextSize = text, Color3.new(1, 1, 1), Enum.Font.GothamBold, 14
	corner(b, 6)
	b.MouseButton1Click:Connect(function() cb(b) end)
end
barBtn("-", -58, function(b)
	minimized = not minimized
	body.Visible = not minimized
	panel.Size = minimized and UDim2.fromOffset(268, 30) or UDim2.fromOffset(268, 520)
	b.Text = minimized and "+" or "-"
end)

-- ---- status & start ----
statusLabel = mkLabel("Mencari data game...", 12)
local startBtn
setRunningVisual = function()
	if not startBtn then return end
	startBtn.Text = S.Running and "STOP" or "START"
	startBtn.BackgroundColor3 = S.Running and Color3.fromRGB(200, 60, 60) or C_ON
end
startBtn = mkButton("START", function()
	if S.Running then stopFarm() else startFarm() end
end, 34)
setRunningVisual()

mkButton("Mode: " .. S.Mode, function(b)
	local i = table.find(MODES, S.Mode) or 1
	S.Mode = MODES[i % #MODES + 1]
	b.Text = "Mode: " .. S.Mode
	updateStatus()
end)

-- ---- inventori (dropdown) ----
mkLabel("Block dari inventori", 12, Color3.fromRGB(150, 160, 255))
local ddBtn = mkButton("(pilih block)", function() end)
local ddList = Instance.new("ScrollingFrame")
ddList.Size = UDim2.new(1, 0, 0, 130)
ddList.BackgroundColor3 = Color3.fromRGB(30, 30, 46)
ddList.BorderSizePixel = 0
ddList.ScrollBarThickness = 4
ddList.CanvasSize = UDim2.new()
ddList.AutomaticCanvasSize = Enum.AutomaticSize.Y
ddList.Visible = false
corner(ddList, 6)
local ddLayout = Instance.new("UIListLayout", ddList)
ddLayout.Padding = UDim.new(0, 2)
add(ddList)

local function ddLabel()
	local id = S.SelectedId
	if not id then return "(pilih block)" end
	return string.format("%s  x%d  [%d]", itemName(id), invCount(id), id)
end

local lastInvSig = nil
local function rebuildInv(force)
	local ids = placeableIds()
	local sig = table.concat(ids, ",")
	if not force and sig == lastInvSig then return end
	lastInvSig = sig
	for _, ch in ipairs(ddList:GetChildren()) do
		if ch:IsA("TextButton") or ch:IsA("TextLabel") then ch:Destroy() end
	end
	if #ids == 0 then
		local l = Instance.new("TextLabel", ddList)
		l.Size, l.BackgroundTransparency = UDim2.new(1, 0, 0, 24), 1
		l.Text, l.TextColor3, l.Font, l.TextSize = "(inventori kosong / belum terbaca)", Color3.fromRGB(190, 190, 200), Enum.Font.Gotham, 11
		return
	end
	for _, id in ipairs(ids) do
		local b = Instance.new("TextButton", ddList)
		b.Size = UDim2.new(1, -6, 0, 26)
		b.BackgroundColor3 = (id == S.SelectedId) and C_ON or C_BTN
		b.Text = string.format("%s  x%d  [%d]", itemName(id), invCount(id), id)
		b.TextColor3, b.Font, b.TextSize = Color3.new(1, 1, 1), Enum.Font.Gotham, 12
		corner(b, 6)
		b.MouseButton1Click:Connect(function()
			S.SelectedId = id
			ddBtn.Text = ddLabel()
			ddList.Visible = false
			lastInvSig = nil
			rebuildInv(true)
			updateStatus()
		end)
	end
end

ddBtn.MouseButton1Click:Connect(function()
	ddList.Visible = not ddList.Visible
	if ddList.Visible then rebuildInv(true) end
end)
mkButton("Refresh inventori", function() rebuildInv(true) ddBtn.Text = ddLabel() end, 26)

-- ---- grid ----
mkLabel("Grid Tile (tap untuk pilih, ME = karakter)", 12, Color3.fromRGB(150, 160, 255))
local GRID_R, CELL, GAP = 2, 36, 4
local side = GRID_R * 2 + 1
local gridPx = side * CELL + (side - 1) * GAP
local gridHolder = Instance.new("Frame")
gridHolder.Size, gridHolder.BackgroundTransparency = UDim2.new(1, 0, 0, gridPx), 1
add(gridHolder)
local cells = {}

local function paintCell(key)
	local b = cells[key]
	if b then b.BackgroundColor3 = S.Offsets[key] and C_ON or C_OFF end
end
local function setOffset(dx, dy, on)
	local key = dx .. "," .. dy
	S.Offsets[key] = on or nil
	paintCell(key)
end

for row = 0, side - 1 do
	for col = 0, side - 1 do
		local dx, dy = col - GRID_R, row - GRID_R
		local btn = Instance.new("TextButton", gridHolder)
		btn.Size = UDim2.fromOffset(CELL, CELL)
		btn.Position = UDim2.new(0.5, -gridPx / 2 + col * (CELL + GAP), 0, row * (CELL + GAP))
		btn.Font, btn.TextSize, btn.TextColor3 = Enum.Font.GothamBold, 12, Color3.new(1, 1, 1)
		corner(btn, 6)
		if dx == 0 and dy == 0 then
			btn.Text, btn.BackgroundColor3, btn.AutoButtonColor = "ME", C_ME, false
		else
			local key = dx .. "," .. dy
			btn.Text = ""
			btn.BackgroundColor3 = C_OFF
			cells[key] = btn
			btn.MouseButton1Click:Connect(function()
				setOffset(dx, dy, not S.Offsets[key])
				updateStatus()
			end)
		end
	end
end

local function preset(fn)
	for dy = -GRID_R, GRID_R do
		for dx = -GRID_R, GRID_R do
			if not (dx == 0 and dy == 0) then setOffset(dx, dy, fn(dx, dy)) end
		end
	end
	updateStatus()
end
local presetRow = Instance.new("Frame")
presetRow.Size, presetRow.BackgroundTransparency = UDim2.new(1, 0, 0, 26), 1
add(presetRow)
local pl = Instance.new("UIListLayout", presetRow)
pl.FillDirection, pl.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 4)
local function presetBtn(text, fn)
	local b = Instance.new("TextButton", presetRow)
	b.Size = UDim2.new(0.25, -3, 1, 0)
	b.BackgroundColor3 = C_BTN
	b.Text, b.TextColor3, b.Font, b.TextSize = text, Color3.new(1, 1, 1), Enum.Font.GothamBold, 11
	corner(b, 6)
	b.MouseButton1Click:Connect(function() preset(fn) end)
end
presetBtn("Semua", function() return true end)
presetBtn("Kosong", function() return false end)
presetBtn("Baris", function(dx, dy) return dy == 0 end)
presetBtn("Kolom", function(dx, dy) return dx == 0 end)

-- ---- kalibrasi & jeda ----
mkLabel("Kalibrasi grid (geser kalau tile meleset)", 12, Color3.fromRGB(150, 160, 255))
mkStepper("Kalibrasi X: %d", function() return S.CalibX end, function(v) S.CalibX = v end, 1, -5, 5)
mkStepper("Kalibrasi Y: %d", function() return S.CalibY end, function(v) S.CalibY = v end, 1, -5, 5)
mkLabel("Kecepatan", 12, Color3.fromRGB(150, 160, 255))
mkStepper("Jeda place: %d ms", function() return S.PlaceMs end, function(v) S.PlaceMs = v end, 10, 10, 1000)
mkStepper("Jeda pukul: %d ms", function() return S.BreakMs end, function(v) S.BreakMs = v end, 10, 10, 1000)
mkStepper("Jeda setelah pecah: %d ms", function() return S.AfterBreakMs end, function(v) S.AfterBreakMs = v end, 20, 0, 1500)

-- ---- toggle ----
mkLabel("Opsi", 12, Color3.fromRGB(150, 160, 255))
mkToggle("Auto Collect (tile grid)", S.AutoCollect, function(v) S.AutoCollect = v end)
mkToggle("Collect sekitar karakter", S.CollectAround, function(v) S.CollectAround = v end)
mkStepper("Radius collect: %d tile", function() return S.CollectRadius end, function(v) S.CollectRadius = v end, 1, 1, 6)
mkToggle("Ikut pecah background", S.BreakBg, function(v) S.BreakBg = v end)
mkToggle("Suara pukul dimatikan", S.MutePunch, function(v) S.MutePunch = v end)

local reBtn
reBtn = mkButton("Hubungkan ulang ke game", function()
	reBtn.Text = "Mencari..."
	task.spawn(function()
		local ok, err = findRefs()
		reBtn.Text = "Hubungkan ulang ke game"
		S.LastAction = ok and "Terhubung" or tostring(err)
		rebuildInv(true)
		ddBtn.Text = ddLabel()
		updateStatus()
	end)
end)

---------------------------------------------------------------------
-- STATUS
---------------------------------------------------------------------
local lastText
updateStatus = function()
	if not statusLabel then return end
	local px, py = getPlayerTile()
	local sel = S.SelectedId
	local count = 0
	for _ in pairs(S.Offsets) do count += 1 end
	local txt = "Status : " .. (S.Running and "JALAN" or "BERHENTI")
		.. "\nKarakter : " .. (px and ("(" .. px .. "," .. py .. ")") or "tidak di world")
		.. "\nBlock : " .. (sel and (itemName(sel) .. " x" .. invCount(sel)) or "-")
		.. "\nTile grid : " .. count
		.. "\nPlace/Break/Collect : " .. S.Placed .. " / " .. S.Broken .. " / " .. S.Collected
		.. (S.CollectFail > 0 and (" (ditolak " .. S.CollectFail .. ")") or "")
		.. "\nAksi : " .. S.LastAction
		.. "\n" .. refsText()
	if txt == lastText then return end
	lastText = txt
	statusLabel.Text = txt
end

barBtn("X", -28, function()
	if G.__KzoyzBP == Session and Session.Cleanup then Session.Cleanup() end
end)

Session.OnCleanup = function() S.Running = false end
bootLabel.Visible = false

-- hubungkan ke game, lalu pantau inventori
step("cari data game")
task.spawn(function()
	local ok, err = findRefs()
	if not ok then S.LastAction = tostring(err or "World belum ketemu, tekan Hubungkan ulang") end
	rebuildInv(true)
	ddBtn.Text = ddLabel()
	updateStatus()
	if Refs.Inv and typeof(Refs.Inv.changed) == "Instance" then
		local conn = Refs.Inv.changed.Event:Connect(function()
			if alive() then task.delay(0.3, function() if alive() then rebuildInv(false) ddBtn.Text = ddLabel() end end) end
		end)
		table.insert(Session.Conns, conn)
	end
	-- cadangan: cek perubahan inventori & status tiap 1 detik
	while alive() do
		task.wait(1)
		pcall(function()
			rebuildInv(false)
			ddBtn.Text = ddLabel()
			updateStatus()
		end)
	end
end)

end

local okMain, errMain = xpcall(main, function(e) return debug.traceback(tostring(e), 2) end)
if not okMain then
	bootLabel.Visible = true
	bootLabel.Size = UDim2.fromOffset(460, 220)
	bootLabel.TextColor3 = Color3.fromRGB(255, 130, 130)
	bootLabel.Text = "BP ERROR di tahap: " .. stage .. "\n" .. tostring(errMain)
	warn("[BP] ERROR di tahap " .. stage .. ": " .. tostring(errMain))
end
