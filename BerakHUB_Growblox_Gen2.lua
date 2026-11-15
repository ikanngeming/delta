--[[
  Auto Break & Place 5x5 (Growblox) v2 - UI toggle ON/OFF
  Rekam remote game dengan place/break manual 2x, lalu script mengulanginya
  ke semua tile jangkauan 5x5 (-2..+2 dari karakter).
]]

local Players = game:GetService("Players")
local RANGE = 2

local cfg = { delay = 0.12, place = false, brk = false, flipY = false }
local rec = { place = nil, brk = nil }
local recording, tmp, lastCap = nil, {}, 0
local statusLabel
local switches = {}

local blacklist = { "move", "pos", "ping", "heartbeat", "anim", "chat", "camera", "input", "keepalive", "sync" }

local function setStatus(t)
	print("[AutoBP] " .. t)
	if statusLabel then statusLabel.Text = t end
end

local function isBlacklisted(name)
	name = string.lower(name)
	for _, w in ipairs(blacklist) do
		if string.find(name, w, 1, true) then return true end
	end
	return false
end

local function hasPos(args)
	for i = 1, args.n do
		local t = typeof(args[i])
		if t == "Vector2" or t == "Vector3" or t == "number" then return true end
	end
	return false
end

local function analyze(a, b)
	if a.remote ~= b.remote or a.n ~= b.n then return nil end
	for i = 1, a.n do
		local x, y = a[i], b[i]
		local tx = typeof(x)
		if (tx == "Vector2" or tx == "Vector3") and typeof(y) == tx then
			local d = y - x
			if math.abs(d.X) > 0.001 and math.abs(d.Y) < 0.001 then
				return { remote = a.remote, method = a.method, base = a, n = a.n, kind = "vec", idx = i, step = d.X }
			end
		elseif tx == "number" and typeof(y) == "number" and x ~= y then
			local yoff
			if type(a[i + 1]) == "number" then yoff = 1 elseif i > 1 and type(a[i - 1]) == "number" then yoff = -1 end
			if yoff then
				return { remote = a.remote, method = a.method, base = a, n = a.n, kind = "num", idx = i, yoff = yoff, step = y - x }
			end
		end
	end
	return nil
end

local function onCapture(self, method, ...)
	if not recording then return end
	if typeof(self) ~= "Instance" then return end
	local ok, name = pcall(function() return self.Name end)
	if not ok or isBlacklisted(name) then return end
	local args = table.pack(...)
	if not hasPos(args) then return end
	if os.clock() - lastCap < 0.35 then return end
	lastCap = os.clock()
	args.remote, args.method = self, method
	table.insert(tmp, args)
	print("[AutoBP] tertangkap:", self:GetFullName(), method, ...)
	if #tmp == 1 then
		setStatus("Rekam " .. recording .. " 1/2 OK. Lakukan aksi yang sama di tile 2 kotak di kanan karakter.")
	elseif #tmp >= 2 then
		local tpl = analyze(tmp[1], tmp[2])
		if tpl then
			if recording == "PLACE" then rec.place = tpl else rec.brk = tpl end
			setStatus("Rekam " .. recording .. " BERHASIL (" .. tpl.remote.Name .. ").")
		else
			setStatus("Rekam " .. recording .. " GAGAL. Cek console (F9), coba ulang.")
		end
		recording, tmp = nil, {}
	end
end

local old
old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
	local m = getnamecallmethod()
	if recording and (m == "FireServer" or m == "InvokeServer") and not checkcaller() then
		pcall(onCapture, self, m, ...)
	end
	return old(self, ...)
end))

local function fire(tpl, dx, dy)
	local args = table.clone(tpl.base)
	local ox = tpl.step * (dx - 1)
	local oy = math.abs(tpl.step) * dy * (cfg.flipY and -1 or 1)
	if tpl.kind == "vec" then
		local p = tpl.base[tpl.idx]
		if typeof(p) == "Vector2" then
			args[tpl.idx] = Vector2.new(p.X + ox, p.Y + oy)
		else
			args[tpl.idx] = Vector3.new(p.X + ox, p.Y + oy, p.Z)
		end
	else
		args[tpl.idx] = tpl.base[tpl.idx] + ox
		args[tpl.idx + tpl.yoff] = tpl.base[tpl.idx + tpl.yoff] + oy
	end
	task.spawn(function()
		pcall(function()
			tpl.remote[tpl.method](tpl.remote, table.unpack(args, 1, tpl.n))
		end)
	end)
end

local function sweep(tpl, key)
	for dy = RANGE, -RANGE, -1 do
		for dx = -RANGE, RANGE do
			if not cfg[key] then return end
			if not (dx == 0 and dy == 0) then
				fire(tpl, dx, dy)
				task.wait(cfg.delay)
			end
		end
	end
end

task.spawn(function()
	while true do
		if cfg.place and rec.place then sweep(rec.place, "place") end
		if cfg.brk and rec.brk then sweep(rec.brk, "brk") end
		task.wait(0.05)
	end
end)

---------------------------------------------------------------- UI
local old_gui = (gethui and gethui() or game:GetService("CoreGui")):FindFirstChild("AutoBP5x5")
if old_gui then old_gui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "AutoBP5x5"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end

local frame = Instance.new("Frame", gui)
frame.Size = UDim2.new(0, 240, 0, 330)
frame.Position = UDim2.new(0, 20, 0.25, 0)
frame.BackgroundColor3 = Color3.fromRGB(22, 22, 32)
frame.BorderSizePixel = 0
frame.Active, frame.Draggable = true, true
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

local titleBar = Instance.new("Frame", frame)
titleBar.Size = UDim2.new(1, 0, 0, 32)
titleBar.BackgroundColor3 = Color3.fromRGB(40, 40, 70)
titleBar.BorderSizePixel = 0
Instance.new("UICorner", titleBar).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel", titleBar)
title.Size, title.Position, title.BackgroundTransparency = UDim2.new(1, -70, 1, 0), UDim2.new(0, 10, 0, 0), 1
title.Text, title.TextColor3, title.Font, title.TextSize = "Auto Break/Place 5x5", Color3.new(1, 1, 1), Enum.Font.GothamBold, 14
title.TextXAlignment = Enum.TextXAlignment.Left

local body = Instance.new("Frame", frame)
body.Size, body.Position, body.BackgroundTransparency = UDim2.new(1, 0, 1, -32), UDim2.new(0, 0, 0, 32), 1

local function smallBtn(text, xOff, cb)
	local b = Instance.new("TextButton", titleBar)
	b.Size, b.Position = UDim2.new(0, 26, 0, 22), UDim2.new(1, xOff, 0, 5)
	b.BackgroundColor3 = Color3.fromRGB(70, 70, 110)
	b.TextColor3, b.Font, b.TextSize, b.Text = Color3.new(1, 1, 1), Enum.Font.GothamBold, 14, text
	Instance.new("UICorner", b)
	b.MouseButton1Click:Connect(function() cb(b) end)
end

local minimized = false
smallBtn("-", -60, function(b)
	minimized = not minimized
	body.Visible = not minimized
	frame.Size = minimized and UDim2.new(0, 240, 0, 32) or UDim2.new(0, 240, 0, 330)
	b.Text = minimized and "+" or "-"
end)
smallBtn("X", -30, function() cfg.place, cfg.brk = false, false gui:Destroy() end)

local function mkButton(text, y, cb)
	local b = Instance.new("TextButton", body)
	b.Size, b.Position = UDim2.new(1, -20, 0, 30), UDim2.new(0, 10, 0, y)
	b.BackgroundColor3 = Color3.fromRGB(55, 55, 90)
	b.TextColor3, b.Font, b.TextSize, b.Text = Color3.new(1, 1, 1), Enum.Font.GothamBold, 13, text
	Instance.new("UICorner", b)
	b.MouseButton1Click:Connect(function() cb(b) end)
	return b
end

-- toggle switch ON/OFF
local function mkToggle(name, y, key, canEnable)
	local row = Instance.new("TextButton", body)
	row.Size, row.Position = UDim2.new(1, -20, 0, 34), UDim2.new(0, 10, 0, y)
	row.BackgroundColor3 = Color3.fromRGB(35, 35, 55)
	row.Text = ""
	row.AutoButtonColor = false
	Instance.new("UICorner", row)

	local lbl = Instance.new("TextLabel", row)
	lbl.Size, lbl.Position, lbl.BackgroundTransparency = UDim2.new(1, -70, 1, 0), UDim2.new(0, 10, 0, 0), 1
	lbl.Text, lbl.TextColor3, lbl.Font, lbl.TextSize = name, Color3.new(1, 1, 1), Enum.Font.GothamBold, 13
	lbl.TextXAlignment = Enum.TextXAlignment.Left

	local pill = Instance.new("Frame", row)
	pill.Size, pill.Position = UDim2.new(0, 46, 0, 20), UDim2.new(1, -56, 0.5, -10)
	pill.BackgroundColor3 = Color3.fromRGB(90, 40, 40)
	Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame", pill)
	knob.Size, knob.Position = UDim2.new(0, 16, 0, 16), UDim2.new(0, 2, 0, 2)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local function set(v)
		cfg[key] = v
		pill.BackgroundColor3 = v and Color3.fromRGB(40, 160, 80) or Color3.fromRGB(90, 40, 40)
		knob.Position = v and UDim2.new(1, -18, 0, 2) or UDim2.new(0, 2, 0, 2)
	end
	switches[key] = set

	row.MouseButton1Click:Connect(function()
		local v = not cfg[key]
		if v and not canEnable() then
			setStatus("Rekam " .. name .. " dulu (tombol rekam di atas).")
			return
		end
		set(v)
		setStatus(name .. (v and ": ON" or ": OFF"))
	end)
end

mkButton("1. Rekam PLACE (2x)", 8, function()
	recording, tmp = "PLACE", {}
	setStatus("Rekam PLACE: pasang block di tile tepat di KANAN karakter.")
end)
mkButton("2. Rekam BREAK (2x)", 44, function()
	recording, tmp = "BREAK", {}
	setStatus("Rekam BREAK: hancurkan block di tile tepat di KANAN karakter.")
end)

mkToggle("Auto Place", 84, "place", function() return rec.place ~= nil end)
mkToggle("Auto Break", 124, "brk", function() return rec.brk ~= nil end)
mkToggle("Flip Y", 164, "flipY", function() return true end)

mkButton("Delay: 0.12s  (klik = +0.03)", 206, function(b)
	cfg.delay = cfg.delay + 0.03
	if cfg.delay > 0.5 then cfg.delay = 0.03 end
	b.Text = string.format("Delay: %.2fs  (klik = +0.03)", cfg.delay)
end)

statusLabel = Instance.new("TextLabel", body)
statusLabel.Size, statusLabel.Position = UDim2.new(1, -20, 0, 60), UDim2.new(0, 10, 0, 244)
statusLabel.BackgroundTransparency = 1
statusLabel.TextWrapped, statusLabel.TextSize, statusLabel.Font = true, 11, Enum.Font.Gotham
statusLabel.TextXAlignment, statusLabel.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
statusLabel.TextColor3 = Color3.fromRGB(200, 200, 220)
statusLabel.Text = "Siap. Rekam PLACE & BREAK dulu, lalu nyalakan toggle."
