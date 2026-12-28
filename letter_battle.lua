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

local frame = box("Frame", gui, 0, 0, 270, 398, nil, BG)
frame.Position = UDim2.new(0, 10, 0.38, 0)

local header = box("TextLabel", frame, 8, 8, 180, 36, "หาคำจากตัวอักษร", ACCENT)
header.Active = true
local hide = box("TextButton", frame, 194, 8, 30, 36, "-")
local close = box("TextButton", frame, 232, 8, 30, 36, "X", RED)
local letterLabel = box("TextLabel", frame, 8, 50, 254, 34, "รอตัวอักษร...")
local status = box("TextLabel", frame, 8, 86, 254, 22, "กำลังโหลดคลังคำ...", BG)
status.TextColor3 = MUTED
status.TextSize = 14

local rows = {}
for i = 1, 6 do
	rows[i] = box("TextButton", frame, 8, 112 + (i - 1) * 40, 254, 36, "-")
end
local prev = box("TextButton", frame, 8, 354, 72, 36, "ก่อนหน้า")
local order = box("TextButton", frame, 86, 354, 92, 36, "ยาวก่อน")
local nextPage = box("TextButton", frame, 184, 354, 78, 36, "ถัดไป", ACCENT)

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
		if good then table.insert(words, { text = line, length = length }) end
	end
	return #words > 0
end

---------------- ค้นหา ----------------
local found, used, page, longFirst = {}, {}, 1, true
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
	local pages = math.max(1, math.ceil(#found / 6))
	page = math.clamp(page, 1, pages)
	for i, row in ipairs(rows) do
		local item = found[(page - 1) * 6 + i]
		row.Text = item and item.text or "-"
		row.BackgroundColor3 = (item and used[item.text]) and GREEN or CARD
	end
	status.Text = string.format("พบ %d คำ | หน้า %d/%d", #found, page, pages)
end

local function use(item)
	if not item or not copy then return end
	copy(item.text)
	used[item.text] = true
	show()
end

local function sortFound()
	table.sort(found, function(a, b)
		if a.length ~= b.length then
			if longFirst then return a.length > b.length end
			return a.length < b.length
		end
		return a.text < b.text
	end)
end

local function search()
	found, used, page = {}, {}, 1
	for _, item in ipairs(words) do
		if hasAll(item.text) then table.insert(found, item) end
	end
	sortFound()
	letterLabel.Text = "ตัวอักษร: " .. table.concat(letters, "  ")
	show()
	use(found[1])
end

for i, row in ipairs(rows) do
	row.Activated:Connect(function() use(found[(page - 1) * 6 + i]) end)
end
prev.Activated:Connect(function() page = page - 1 show() end)
nextPage.Activated:Connect(function() page = page + 1 show() end)
order.Activated:Connect(function()
	longFirst = not longFirst
	order.Text = longFirst and "ยาวก่อน" or "สั้นก่อน"
	page = 1
	sortFound()
	show()
end)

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
