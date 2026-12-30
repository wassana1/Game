-- ตัวช่วยเกมดวลคิดเลข: คิดคำตอบจากโจทย์แล้วแสดงทันที คุณกดตอบเอง (โจทย์ข้อความใช้คีย์ Gemini)

---------------- ตัวคิดคำตอบ ----------------
local OPS = { ["+"] = "+", ["-"] = "-", ["−"] = "-", ["–"] = "-", ["×"] = "*", ["x"] = "*",
	["X"] = "*", ["*"] = "*", ["·"] = "*", ["÷"] = "/", ["/"] = "/", ["("] = "(", [")"] = ")" }

-- คิดนิพจน์จากรายการโทเคน (ตัวเลขและเครื่องหมาย) คูณหารก่อนบวกลบ
local function calc(t)
	local i = 1
	local expr
	local function factor()
		local v = t[i]
		i = i + 1
		if v == "(" then
			local r = expr()
			i = i + 1
			return r
		elseif v == "-" then
			local r = factor()
			return r and -r
		end
		return type(v) == "number" and v or nil
	end
	local function term()
		local r = factor()
		while r and (t[i] == "*" or t[i] == "/") do
			local op = t[i]
			i = i + 1
			local b = factor()
			if not b then return nil end
			if op == "*" then r = r * b else r = r / b end
		end
		return r
	end
	function expr()
		local r = term()
		while r and (t[i] == "+" or t[i] == "-") do
			local op = t[i]
			i = i + 1
			local b = term()
			if not b then return nil end
			if op == "+" then r = r + b else r = r - b end
		end
		return r
	end
	local r = expr()
	if i <= #t then return nil end
	return r
end

-- แยกสมการเป็นสองข้าง แล้วคืนผลต่าง (0 = จริง)
local function diff(row, vars)
	local L, R, side = {}, {}, nil
	side = L
	for _, v in ipairs(row) do
		if v == "=" then side = R
		else side[#side + 1] = vars[v] or OPS[v] or tonumber(v) or v end
	end
	local a, b = calc(L), calc(R)
	if a and b then return a - b end
end

-- หาค่าตัวแปร: สมการที่เหลือตัวไม่รู้ตัวเดียวก่อน ถ้าไม่มีจึงลองค่า
local function solve(rows, vars, depth)
	local pick, fewest
	for _, row in ipairs(rows) do
		local seen, list = {}, {}
		for _, v in ipairs(row) do
			if v ~= "=" and not OPS[v] and not tonumber(v) and not vars[v] and not seen[v] then
				seen[v] = true
				list[#list + 1] = v
			end
		end
		if #list == 0 then
			local d = diff(row, vars)
			if not d or math.abs(d) > 1e-6 then return nil end
		elseif not fewest or #list < fewest then
			pick, fewest = list[1], #list
		end
	end
	if not pick then return vars end
	if depth > 5 then return nil end
	-- เหลือตัวไม่รู้ตัวเดียว: แก้สมการเชิงเส้นตรงๆ (ได้ทั้งค่าติดลบและค่าเกิน 2000)
	if fewest == 1 then
		for _, row in ipairs(rows) do
			local uses = false
			for _, v in ipairs(row) do if v == pick then uses = true end end
			if uses then
				vars[pick] = 0
				local f0 = diff(row, vars)
				vars[pick] = 1
				local f1 = diff(row, vars)
				vars[pick] = nil
				if f0 and f1 and f1 ~= f0 then
					local x = -f0 / (f1 - f0)
					if math.abs(x - math.floor(x + 0.5)) < 1e-6 then x = math.floor(x + 0.5) end
					vars[pick] = x
					local d = diff(row, vars)
					if d and math.abs(d) <= 1e-6 then
						local r = solve(rows, vars, depth + 1)
						if r then return r end
					end
					vars[pick] = nil
				end
			end
		end
	end
	for n = 0, (fewest == 1 and 2000 or 100) do
		vars[pick] = n
		local r = solve(rows, vars, depth + 1)
		if r then return r end
		vars[pick] = nil
	end
end

-- จำนวนขา ใช้เมื่อโจทย์มีรูปสัตว์บรรทัดเดียว เช่น แมว + 4 = ?
local LEGS = { cat = 4, dog = 4, cow = 4, pig = 4, horse = 4, rabbit = 4, frog = 4, duck = 2,
	chicken = 2, bird = 2, penguin = 2, ant = 6, bee = 6, spider = 8, octopus = 8, fish = 0, snake = 0 }

local function solveEq(eq)
	local rows = {}
	for i = 1, #eq - 1 do rows[#rows + 1] = eq[i] end
	local last = {}
	for _, v in ipairs(eq[#eq]) do last[#last + 1] = v end
	local hasEq, hasQ = false, false
	for _, v in ipairs(last) do
		if v == "=" then hasEq = true end
		if v == "?" then hasQ = true end
	end
	if not hasEq then last[#last + 1] = "=" end
	if not hasQ then last[#last + 1] = "?" end
	rows[#rows + 1] = last
	local known = {}
	if #eq == 1 then
		for _, v in ipairs(last) do
			if type(v) == "string" then known[v] = LEGS[v:lower()] end
		end
	end
	local vars = solve(rows, known, 0)
	return vars and vars["?"]
end

-- โจทย์ข้อความ เช่น "12 + 3 × 4" หรือ "5 + ? = 12"
local function solveRaw(s)
	s = s:gsub("²", " ^2 "):gsub(",", "")
	local t, i = {}, 1
	while i <= #s do
		local num = s:match("^%d+%.?%d*", i)
		if num then
			t[#t + 1] = tonumber(num)
			i = i + #num
		elseif s:sub(i, i + 1) == "^2" then
			local n = t[#t]
			if type(n) ~= "number" then return nil end
			t[#t] = n * n
			i = i + 2
		else
			local found
			for sym in pairs(OPS) do
				if s:sub(i, i + #sym - 1) == sym then found = sym break end
			end
			if found then
				t[#t + 1] = OPS[found]
				i = i + #found
			else
				local c = s:sub(i, i)
				if c == "=" or c == "?" then t[#t + 1] = c
				elseif not c:match("%s") then return nil end
				i = i + 1
			end
		end
	end
	if t[#t] == "?" and t[#t - 1] == "=" then
		t[#t], t[#t - 1] = nil, nil
	elseif t[#t] == "=" then
		t[#t] = nil
	end
	local hasQ = false
	for _, v in ipairs(t) do if v == "?" then hasQ = true end end
	if hasQ then return solveEq({ t }) end
	return calc(t)
end

-- ชื่อ/อีโมจิสัตว์ในโจทย์ข้อความ
local ANIMALS = { ["🐈"] = "cat", ["🐱"] = "cat", ["แมว"] = "cat", ["🐕"] = "dog", ["🐶"] = "dog", ["หมา"] = "dog",
	["สุนัข"] = "dog", ["🐄"] = "cow", ["🐮"] = "cow", ["วัว"] = "cow", ["🐖"] = "pig", ["🐷"] = "pig", ["หมู"] = "pig",
	["🐎"] = "horse", ["🐴"] = "horse", ["ม้า"] = "horse", ["🐇"] = "rabbit", ["🐰"] = "rabbit", ["กระต่าย"] = "rabbit",
	["🐸"] = "frog", ["กบ"] = "frog", ["🦆"] = "duck", ["เป็ด"] = "duck", ["🐔"] = "chicken", ["ไก่"] = "chicken",
	["🐦"] = "bird", ["นก"] = "bird", ["🐧"] = "penguin", ["เพนกวิน"] = "penguin", ["🐜"] = "ant", ["มด"] = "ant",
	["🐝"] = "bee", ["ผึ้ง"] = "bee", ["🕷️"] = "spider", ["🕷"] = "spider", ["แมงมุม"] = "spider",
	["🐙"] = "octopus", ["ปลาหมึก"] = "octopus", ["🐟"] = "fish", ["ปลา"] = "fish", ["🐍"] = "snake", ["งู"] = "snake" }
for word, name in pairs(ANIMALS) do LEGS[word] = LEGS[name] end

-- โจทย์ภาษาไทยแบบง่าย ที่เหลือให้ AI
local function solveText(s)
	-- "🐈มีกี่ขา+4 =?" เปลี่ยนสัตว์เป็นจำนวนขา (ชื่อยาวก่อน เช่น ปลาหมึก ก่อน ปลา)
	local words = {}
	for word in pairs(ANIMALS) do words[#words + 1] = word end
	table.sort(words, function(a, b) return #a > #b end)
	local expr = s:gsub("\n", " ")
	for _, word in ipairs(words) do
		expr = expr:gsub(word .. "%s*มีกี่ขา", tostring(LEGS[word]))
		expr = expr:gsub(word, tostring(LEGS[word]))
	end
	local r = solveRaw(expr)
	if r then return r end
	-- "วันละ 4 หน้า เป็นเวลา 4 วัน"
	local a, b = s:match("วันละ%s*(%d+).-เป็นเวลา%s*(%d+)%s*วัน")
	if a and not s:find("เหลือ") and not s:find("อีก") then return a * b end
end

local function nums(v)
	if type(v) == "table" then v = table.concat(v, " ") end
	local out = {}
	for n in tostring(v):gmatch("%-?%d+%.?%d*") do out[#out + 1] = tonumber(n) end
	return out
end

local function nextNumber(s)
	local n = #s
	if n < 3 then return nil end
	local d = {}
	for i = 2, n do d[#d + 1] = s[i] - s[i - 1] end
	local function all(from, f)
		for i = from, n do if not f(i) then return false end end
		return true
	end
	if all(3, function(i) return d[i - 1] == d[1] end) then return s[n] + d[1] end
	if s[1] ~= 0 then
		local r = s[2] / s[1]
		if all(3, function(i) return s[i] == s[i - 1] * r end) then return s[n] * r end
	end
	if n >= 4 and all(3, function(i) return s[i] == s[i - 1] + s[i - 2] end) then return s[n] + s[n - 1] end
	if n >= 4 and all(4, function(i) return d[i - 1] - d[i - 2] == d[2] - d[1] end) then
		return s[n] + d[n - 1] + (d[2] - d[1])
	end
	if n >= 5 and all(4, function(i) return d[i - 1] == d[i - 3] end) then return s[n] + d[n - 2] end
	if n >= 5 and all(5, function(i) return s[i] - s[i - 2] == s[i - 2] - s[i - 4] end) then
		return s[n - 1] + (s[n - 1] - s[n - 3])
	end
end

local KINDS = {
	next = function(a) return nextNumber(nums(a[1])) end,
	biggest = function(a) return math.max((table.unpack or unpack)(nums(a[1]))) end,
	smallest = function(a) return math.min((table.unpack or unpack)(nums(a[1]))) end,
	odd = function(a) for _, v in ipairs(nums(a[1])) do if v % 2 == 1 then return v end end end,
	average = function(a)
		local s, sum = nums(a[1]), 0
		for _, v in ipairs(s) do sum = sum + v end
		return sum / #s
	end,
	digits = function(a)
		local sum = 0
		for c in tostring(a[1]):gmatch("%d") do sum = sum + tonumber(c) end
		return sum
	end,
	double = function(a) return a[1] * 2 end,
	half = function(a) return a[1] / 2 end,
	legs = function(a) return a[1] * a[2] end,
	minutes = function(a) return a[1] * 60 end,
	money = function(a) return a[1] - a[2] end,
	percent = function(a) return a[1] * a[2] / 100 end,
	remainder = function(a) return a[1] % a[2] end,
	outfits = function(a) return a[1] * a[2] end,
	shakes = function(a) return a[1] * (a[1] - 1) / 2 end,
}

local function answer(q)
	if q.icons then
		local c = 0
		for _, v in ipairs(q.icons) do if v == q.a[1] then c = c + 1 end end
		return c
	elseif q.eq then
		return solveEq(q.eq)
	elseif q.raw then
		return solveRaw(q.raw)
	elseif q.k and KINDS[q.k] then
		return KINDS[q.k](q.a)
	end
end

---------------- หน้าต่าง ----------------
local Http = game:GetService("HttpService")
local httpRequest = request or http_request or (syn and syn.request) or (http and http.request)
local API_KEY = getgenv and getgenv().GEMINI_KEY
if not API_KEY and isfile and isfile("rare_key.txt") then API_KEY = readfile("rare_key.txt") end

local function askAI(q, screen)
	local text = screen or (q.riddle and (q.riddle[1] or q.riddle["1"]))
	local res = httpRequest({
		Url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-lite-latest:generateContent",
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json", ["x-goog-api-key"] = API_KEY },
		Body = Http:JSONEncode({
			contents = { { parts = { { text = "Solve this game puzzle. Words such as animal names may stand for icons "
				.. "(for example a cat counts as its number of legs when asked about legs). "
				.. "Reply with only the final whole number.\n" .. (text or Http:JSONEncode(q)) } } } },
			generationConfig = { temperature = 0 },
		}),
	})
	assert(res.StatusCode == 200, "HTTP " .. tostring(res.StatusCode))
	local out = Http:JSONDecode(res.Body).candidates[1].content.parts[1].text
	return tonumber((out:gsub(",", ""):match("%-?%d+%.?%d*")))
end

local UIS = game:GetService("UserInputService")
local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local down = game:GetService("ReplicatedStorage"):WaitForChild("Net"):WaitForChild("Down")

local env = (getgenv and getgenv()) or _G
if env.SpeedMathStop then env.SpeedMathStop() end

local gui = Instance.new("ScreenGui")
gui.Name = "SpeedMath"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = (gethui and gethui()) or playerGui

local function make(class, to, x, y, w, h, text, size, color)
	local o = Instance.new(class)
	o.Position = UDim2.fromOffset(x, y)
	o.Size = UDim2.fromOffset(w, h)
	o.BackgroundColor3 = color
	o.BorderSizePixel = 0
	if class ~= "Frame" then
		o.Text = text
		o.TextSize = size
		o.TextColor3 = Color3.new(1, 1, 1)
		pcall(function() o.FontFace = Font.new("rbxasset://fonts/families/Kanit.json", Enum.FontWeight.Bold) end)
	end
	Instance.new("UICorner").Parent = o
	o.Parent = to
	return o
end

local BG = Color3.fromRGB(17, 20, 33)
local frame = make("Frame", gui, 0, 0, 180, 120, nil, nil, BG)
frame.Position = UDim2.new(0, 8, 0.25, 0)
frame.Active = true
make("TextLabel", frame, 8, 4, 130, 24, "คำตอบ", 16, BG)
local close = make("TextButton", frame, 146, 4, 28, 24, "X", 16, Color3.fromRGB(232, 78, 98))
local out = make("TextLabel", frame, 8, 34, 164, 78, "รอโจทย์", 26, Color3.fromRGB(33, 39, 62))

local conns = {}
local current -- โจทย์ที่แสดงอยู่ (กันเรียก AI ซ้ำ และกันคำตอบข้อเก่ามาทับ)

local function show(text, size)
	out.Text, out.TextSize = text, size
end

local function valid(r)
	return type(r) == "number" and r == r and r % 1 == 0
end

-- หาข้อความโจทย์ที่มองเห็นอยู่บนจอ
local function screenText()
	local best
	for _, o in ipairs(playerGui:GetDescendants()) do
		if o:IsA("TextLabel") and not o:IsDescendantOf(gui) then
			local t = o.ContentText
			if t:find("กี่") or t:find("เท่าไ") or t:find("=%s*%?") then
				local p, seen = o, true
				while p and p ~= playerGui do
					if p:IsA("GuiObject") and not p.Visible then seen = false end
					if p:IsA("LayerCollector") and not p.Enabled then seen = false end
					p = p.Parent
				end
				if seen and (not best or #t > #best) then best = t end
			end
		end
	end
	return best
end

conns[#conns + 1] = down.OnClientEvent:Connect(function(name, state)
	if name ~= "duel" then return end
	if not state or state.phase ~= "question" or not state.q then
		current = nil
		show("รอโจทย์", 26)
		return
	end
	local id = tostring(state.round) .. Http:JSONEncode(state.q)
	if id == current then return end
	current = id
	local q = state.q
	local ok, r = pcall(answer, q)
	-- ปัดเศษทศนิยมคลาดเคลื่อน เช่น 6.999999999 เป็น 7
	if ok and type(r) == "number" and math.abs(r - math.floor(r + 0.5)) < 1e-6 then r = math.floor(r + 0.5) end
	if ok and valid(r) then
		show(string.format("%d", r), 54)
		return
	end
	show("กำลังคิด", 26)
	task.spawn(function()
		task.wait(0.3) -- รอให้เกมแสดงโจทย์บนจอก่อน
		if current ~= id then return end
		local screen = screenText()
		local fine, v = pcall(solveText, screen or "")
		if fine and valid(v) then
			show(string.format("%d", v), 54)
			return
		end
		local why = "ไม่มีคีย์"
		if not httpRequest then
			why = "ตัวรันส่งเว็บไม่ได้"
		elseif API_KEY then
			local good, a = pcall(askAI, q, screen)
			if current ~= id then return end
			if good and valid(a) then
				show("AI: " .. string.format("%d", a), 44)
				return
			end
			why = good and "AI ตอบไม่ได้" or (tostring(a):match("HTTP %d+") or "AI ผิดพลาด")
			warn("[SpeedMath] AI:", a)
		end
		show("คิดเอง\n" .. why, 20)
		-- คัดลอกข้อมูลโจทย์ไว้ส่งให้แก้ต่อ
		if setclipboard then
			setclipboard(Http:JSONEncode(q) .. "\n" .. tostring(screen) .. "\n" .. why)
		end
	end)
end)

local drag, start, origin
conns[#conns + 1] = frame.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		drag, start, origin = i, i.Position, frame.Position
	end
end)
conns[#conns + 1] = UIS.InputChanged:Connect(function(i)
	if drag and (i == drag or i.UserInputType == Enum.UserInputType.MouseMovement) then
		local d = i.Position - start
		frame.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
	end
end)
conns[#conns + 1] = UIS.InputEnded:Connect(function(i)
	if i == drag or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = nil end
end)

env.SpeedMathStop = function()
	for _, c in ipairs(conns) do c:Disconnect() end
	gui:Destroy()
end
close.Activated:Connect(env.SpeedMathStop)
