-- ตัวช่วยเกมต่อสู้ตัวอักษรไทย: อ่านตัวอักษร -> หาคำที่มีครบทุกตัว -> คัดลอก (กดวางและส่งเอง)
-- ไม่ต้องใช้ API key
local DICT_URL = "https://raw.githubusercontent.com/PyThaiNLP/pythainlp/dev/pythainlp/corpus/words_th.txt"

local UIS = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local copy = setclipboard or toclipboard

---------------- หน้าต่าง ----------------
local parent = (gethui and gethui()) or playerGui
local old = parent:FindFirstChild("LetterBattle")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "LetterBattle"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = parent

local rgb = Color3.fromRGB
local BG, CARD, WHITE, MUTED = rgb(17, 20, 33), rgb(33, 39, 62), rgb(255, 255, 255), rgb(150, 162, 200)
local ACCENT, GREEN, RED = rgb(108, 99, 255), rgb(34, 160, 107), rgb(232, 78, 98)

local function box(class, to, x, y, w, h, text, color)
	local o = Instance.new(class)
	o.Position = UDim2.fromOffset(x, y)
	o.Size = UDim2.fromOffset(w, h)
	o.BackgroundColor3 = color or CARD
	o.BorderSizePixel = 0
	if class ~= "Frame" then
		o.Text = text
		o.TextColor3 = WHITE
		o.TextSize = 17
		o.TextWrapped = true
		local ok = pcall(function()
			o.FontFace = Font.new("rbxasset://fonts/families/Kanit.json", Enum.FontWeight.Medium)
		end)
		if not ok then o.Font = Enum.Font.SourceSansSemibold end
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = o
	o.Parent = to
	return o
end

local frame = box("Frame", gui, 0, 0, 270, 338, nil, BG)
frame.Position = UDim2.new(0, 10, 0.38, 0)

local header = box("TextLabel", frame, 8, 8, 180, 36, "หาคำจากตัวอักษร", ACCENT)
header.Active = true
local hide = box("TextButton", frame, 194, 8, 30, 36, "-")
local close = box("TextButton", frame, 232, 8, 30, 36, "X", RED)
local letterLabel = box("TextLabel", frame, 8, 50, 254, 34, "รอตัวอักษร...")
local status = box("TextLabel", frame, 8, 86, 254, 22, "กำลังโหลดคลังคำ...", BG)
status.TextColor3 = MUTED
status.TextSize = 14

-- ช่องแยกตามจำนวนพยางค์ 3-7 (คำที่สั้นหรือยาวกว่านี้ไม่แสดง)
local SIZES = { 3, 4, 5, 6, 7 }
local rows = {}
for i, n in ipairs(SIZES) do
	local y = 112 + (i - 1) * 44
	rows[n] = {
		label = box("TextLabel", frame, 8, y, 66, 40, n .. " พยางค์", ACCENT),
		prev = box("TextButton", frame, 78, y, 30, 40, "<"),
		word = box("TextButton", frame, 112, y, 112, 40, "-"),
		next = box("TextButton", frame, 228, y, 34, 40, ">"),
	}
	rows[n].label.TextSize = 13
	rows[n].word.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 17
	limit.Parent = rows[n].word
end

local bubble = box("TextButton", gui, 0, 0, 56, 56, "คำ", ACCENT)
bubble.Visible = false

local connections = {}
local dragged = false
local function draggable(handle, target)
	handle.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then return end
		local start, origin = input.Position, target.Position
		dragged = false
		local move, stop
		move = UIS.InputChanged:Connect(function(i)
			if i == input or (kind == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement) then
				local d = i.Position - start
				if d.Magnitude > 6 then dragged = true end
				target.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
			end
		end)
		stop = UIS.InputEnded:Connect(function(i)
			if i == input or i.UserInputType == kind then
				move:Disconnect()
				stop:Disconnect()
			end
		end)
		table.insert(connections, move)
		table.insert(connections, stop)
	end)
end
draggable(header, frame)
draggable(bubble, bubble)

hide.Activated:Connect(function()
	bubble.Position = frame.Position
	frame.Visible = false
	bubble.Visible = true
end)
bubble.Activated:Connect(function()
	if dragged then return end
	frame.Position = bubble.Position
	bubble.Visible = false
	frame.Visible = true
end)
close.Activated:Connect(function()
	for _, c in ipairs(connections) do c:Disconnect() end
	gui:Destroy()
end)

---------------- นับพยางค์ (ประมาณจากรูปเขียน) ----------------
local function set(text)
	local t = {}
	for _, c in utf8.codes(text) do t[utf8.char(c)] = true end
	return t
end
local LEAD, AFTER = set("เแโใไ"), set("ะาำิีึืุูัฤ")
local MARK, CLOSED = set("่้๊๋็ฺ"), set("ะำ")
local CLUSTER = {}
for pair in ("กร กล กว ทร ขร ขล ขว คร คล คว ตร ปร ปล พร พล ผล บร บล หง หญ หน หม หย หร หล หว อย"):gmatch("%S+") do
	CLUSTER[pair] = true
end

local function syllables(word)
	-- ตัดตัวการันต์และวรรณยุกต์ก่อน
	for _, p in ipairs({ "ทร์", "ตร์" }) do word = word:gsub(p, "") end
	local chars = {}
	for _, c in utf8.codes(word) do
		local ch = utf8.char(c)
		if ch == "์" then
			local last = table.remove(chars)
			if last and AFTER[last] then table.remove(chars) end
		elseif ch == "ๆ" or ch == "ฯ" then
			-- ข้าม
		elseif not MARK[ch] then
			table.insert(chars, ch)
		end
	end

	-- จัดเป็นหน่วย: พยัญชนะ + สระของมัน
	local units, i = {}, 1
	while i <= #chars do
		local ch = chars[i]
		if LEAD[ch] then
			local c, d = chars[i + 1], chars[i + 2]
			if not c then break end
			local u = { c = c, lead = ch, closed = (ch == "ใ" or ch == "ไ") }
			i = i + 2
			if d and CLUSTER[c .. d] then u.c = d i = i + 1 end
			table.insert(units, u)
		elseif AFTER[ch] then
			local u = units[#units]
			if ch == "ฤ" or not u then
				table.insert(units, { c = ch, vowel = ch })
			else
				u.vowel = ch
				if CLOSED[ch] then u.closed = true end
			end
			i = i + 1
		else
			table.insert(units, { c = ch })
			i = i + 1
		end
	end

	-- รวมรูปสระที่ใช้พยัญชนะ (อ ว ย รร) และอักษรควบ/นำ
	local k = 1
	while k <= #units do
		local u, v, w = units[k], units[k + 1], units[k + 2]
		local open = not (u.vowel or u.lead)
		if v and not (v.vowel or v.lead) and
			((v.c == "อ" and (open or u.vowel == "ื" or u.lead == "เ"))
			or (v.c == "ว" and u.vowel == "ั")
			or (v.c == "ย" and u.lead == "เ" and u.vowel == "ี")) then
			u.vowel = u.vowel or v.c
			table.remove(units, k + 1)
		elseif open and v and w and v.c == "ร" and w.c == "ร" and not (v.vowel or v.lead or w.vowel or w.lead) then
			u.vowel = "รร"
			table.remove(units, k + 2)
			table.remove(units, k + 1)
		elseif open and v and w and v.c == "ว" and not (v.vowel or v.lead or w.vowel or w.lead) then
			u.vowel = "ว"
			table.remove(units, k + 1)
		elseif open and v and v.vowel and not v.lead and CLUSTER[u.c .. v.c] then
			table.remove(units, k)
		else
			k = k + 1
		end
	end

	-- นับ: สระ 1 ตัว = 1 พยางค์, พยัญชนะเปล่าที่เหลือจับคู่กัน
	local count, bare, canClose = 0, 0, false
	for _, u in ipairs(units) do
		if u.vowel or u.lead then
			count = count + math.ceil(bare / 2) + 1
			bare = 0
			canClose = not u.closed
		elseif canClose then
			canClose = false -- ตัวสะกด
		else
			bare = bare + 1
		end
	end
	return count + math.ceil(bare / 2)
end

---------------- คลังคำ ----------------
local words = {}

local function isThaiWord(word)
	local count = 0
	local ok = pcall(function()
		for _, c in utf8.codes(word) do
			if not ((c >= 3585 and c <= 3642) or (c >= 3648 and c <= 3662)) then error("x") end
			count = count + 1
		end
	end)
	return ok and count >= 2, count
end

local function loadWords()
	local ok, text = pcall(function() return game:HttpGet(DICT_URL, true) end)
	if not ok then return false end
	for line in text:gmatch("[^\r\n]+") do
		local good, length = isThaiWord(line)
		if good then table.insert(words, { text = line, length = length, syllables = syllables(line) }) end
	end
	return #words > 0
end

---------------- ค้นหา ----------------
local found, page, used = {}, {}, {}
local letters = {}

local function hasAll(word)
	local need = {}
	for _, l in ipairs(letters) do need[l] = (need[l] or 0) + 1 end
	for l, n in pairs(need) do
		local _, times = word:gsub(l, "")
		if times < n then return false end
	end
	return true
end

local function show()
	for _, n in ipairs(SIZES) do
		local row, list = rows[n], found[n]
		local item = list[page[n]]
		row.word.Text = item and item.text or "-"
		row.word.BackgroundColor3 = (item and used[item.text]) and GREEN or CARD
		row.label.Text = string.format("%d พยางค์\n%d/%d", n, item and page[n] or 0, #list)
	end
end

local function use(item)
	if not item or not copy then return end
	copy(item.text)
	used[item.text] = true
	status.Text = "คัดลอกแล้ว: " .. item.text
	show()
end

local function search()
	used = {}
	for _, n in ipairs(SIZES) do found[n], page[n] = {}, 1 end
	local total = 0
	for _, item in ipairs(words) do
		if found[item.syllables] and hasAll(item.text) then
			table.insert(found[item.syllables], item)
			total = total + 1
		end
	end
	for _, n in ipairs(SIZES) do
		table.sort(found[n], function(a, b)
			if a.length ~= b.length then return a.length < b.length end
			return a.text < b.text
		end)
	end
	letterLabel.Text = "ตัวอักษร: " .. table.concat(letters, "  ")
	status.Text = "พบ " .. total .. " คำ"
	show()
end

for _, n in ipairs(SIZES) do
	found[n], page[n] = {}, 1
	local function step(d)
		if #found[n] == 0 then return end
		page[n] = (page[n] - 1 + d) % #found[n] + 1
		show()
	end
	rows[n].prev.Activated:Connect(function() step(-1) end)
	rows[n].next.Activated:Connect(function() step(1) end)
	rows[n].word.Activated:Connect(function() use(found[n][page[n]]) end)
end

---------------- อ่านตัวอักษรจากจอ ----------------
local function visible(o)
	while o and o ~= playerGui do
		if o:IsA("GuiObject") and not o.Visible then return false end
		if o:IsA("ScreenGui") and not o.Enabled then return false end
		o = o.Parent
	end
	return true
end

local function readLetters()
	local tiles = {}
	for _, o in ipairs(playerGui:GetDescendants()) do
		local index = tonumber(o.Name:match("^Tile(%d+)$"))
		if index and o:IsA("GuiObject") and visible(o.Parent) then
			for _, child in ipairs(o:GetDescendants()) do
				if child:IsA("TextLabel") then
					local ok, n = pcall(utf8.len, child.Text)
					if ok and n == 1 and utf8.codepoint(child.Text) >= 3585 and utf8.codepoint(child.Text) <= 3662 then
						tiles[index] = child.Text
						break
					end
				end
			end
		end
	end
	local list = {}
	local i = 1
	while tiles[i] do
		table.insert(list, tiles[i])
		i = i + 1
	end
	return list
end

task.spawn(function()
	if not loadWords() then
		status.Text = "โหลดคลังคำไม่สำเร็จ ลองรันใหม่"
		return
	end
	status.Text = "พร้อม (" .. #words .. " คำ)"
	local seen, last = "", ""
	while gui.Parent do
		local list = readLetters()
		local key = table.concat(list)
		-- รอให้ตัวอักษรนิ่งสองรอบก่อนค้น
		if #list > 0 and key == last and key ~= seen then
			seen = key
			letters = list
			search()
		end
		last = key
		task.wait(0.4)
	end
end)
