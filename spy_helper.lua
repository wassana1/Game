-- ตัวช่วยเกมสายลับ: คิดคำใบ้จากคำของคุณ และดูคำใบ้ที่ฟังแปลกจากคำที่ทุกคนเห็น
local Http = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local httpRequest = request or http_request or (syn and syn.request) or (http and http.request)
local copy = setclipboard or toclipboard

local API_KEY = getgenv and getgenv().GEMINI_KEY
if not API_KEY and isfile and isfile("rare_key.txt") then API_KEY = readfile("rare_key.txt") end

---------------- หน้าต่าง ----------------
local env = (getgenv and getgenv()) or _G
if env.SpyHelperStop then env.SpyHelperStop() end

local gui = Instance.new("ScreenGui")
gui.Name = "SpyHelper"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = (gethui and gethui()) or playerGui

local rgb = Color3.fromRGB
local BG, CARD, ACCENT, GREEN, RED = rgb(17, 20, 33), rgb(33, 39, 62), rgb(108, 99, 255), rgb(34, 160, 107), rgb(232, 78, 98)

local function box(class, to, x, y, w, h, text, color)
	local o = Instance.new(class)
	o.Position = UDim2.fromOffset(x, y)
	o.Size = UDim2.fromOffset(w, h)
	o.BackgroundColor3 = color or CARD
	o.BorderSizePixel = 0
	if class ~= "Frame" then
		o.Text = text
		o.TextColor3 = Color3.new(1, 1, 1)
		o.TextScaled = true
		o.TextWrapped = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 18
		limit.Parent = o
		pcall(function()
			o.FontFace = Font.new("rbxasset://fonts/families/Kanit.json", Enum.FontWeight.Medium)
		end)
	end
	Instance.new("UICorner").Parent = o
	o.Parent = to
	return o
end

local frame = box("Frame", gui, 0, 0, 260, 374, nil, BG)
frame.Position = UDim2.new(0, 10, 0.36, 0)
local header = box("TextLabel", frame, 8, 8, 168, 32, "ตัวช่วยสายลับ", ACCENT)
header.Active = true
local hide = box("TextButton", frame, 182, 8, 32, 32, "-")
local close = box("TextButton", frame, 220, 8, 32, 32, "X", RED)
local wordBox = box("TextBox", frame, 8, 46, 244, 34, "")
wordBox.PlaceholderText = "คำของคุณ (อ่านให้เอง)"
wordBox.ClearTextOnFocus = false
local buttons = {}
for i = 1, 4 do
	buttons[i] = box("TextButton", frame, 8, 86 + (i - 1) * 38, 244, 34, "-")
end
local again = box("TextButton", frame, 8, 240, 119, 32, "คำใบ้ใหม่", ACCENT)
local check = box("TextButton", frame, 133, 240, 119, 32, "จับพิรุธ", ACCENT)
local info = box("TextLabel", frame, 8, 278, 244, 88, "รอคำลับ...")

local bubble = box("TextButton", gui, 0, 0, 56, 56, "ลับ", ACCENT)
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

---------------- อ่านจากจอ ----------------
local function usedHints()
	local list = {}
	for _, o in ipairs(playerGui:GetDescendants()) do
		if o.Name == "UsedHints" then
			for _, chip in ipairs(o:GetChildren()) do
				if chip.Name == "Word" and chip:IsA("TextLabel") then table.insert(list, chip.Text) end
			end
		end
	end
	return list
end

local function screenWord()
	local screen = playerGui:FindFirstChild("SecretWord")
	local label = screen and screen:FindFirstChild("Word", true)
	return label and label:IsA("TextLabel") and label.Text or ""
end

---------------- AI ----------------
local function ask(prompt)
	if not API_KEY or not httpRequest then error("ไม่มีคีย์ AI หรือตัวรันส่ง request ไม่ได้", 0) end
	local res = httpRequest({
		Url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-lite-latest:generateContent",
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json", ["x-goog-api-key"] = API_KEY },
		Body = Http:JSONEncode({ contents = { { parts = { { text = prompt } } } } }),
	})
	if res.StatusCode ~= 200 then error("HTTP " .. tostring(res.StatusCode), 0) end
	return Http:JSONDecode(res.Body).candidates[1].content.parts[1].text
end

local RULES = "เกมหาสายลับ: ทุกคนได้คำลับคำเดียวกัน ยกเว้นสายลับที่ได้คำใกล้เคียง ผู้เล่นผลัดกันให้คำใบ้สั้นๆ แล้วโหวต\n"
local hints = {}
local serial = 0

local function suggest()
	serial = serial + 1
	local id = serial
	local word = wordBox.Text
	if word == "" then return end
	local used = table.concat(usedHints(), ", ")
	local prompt = RULES
	if word == "?" then
		prompt = prompt .. "ฉันไม่ได้คำ (Blank) คำใบ้ที่คนอื่นให้แล้ว: " .. used
			.. "\nให้คำใบ้กว้างๆ ที่กลมกลืน 4 คำ"
	else
		prompt = prompt .. "คำของฉัน: " .. word .. "\nคำใบ้ที่ถูกใช้แล้ว ห้ามซ้ำ: " .. used
			.. "\nให้คำใบ้ 4 คำ แนบเนียน ไม่ชัดจนคนเดาคำได้ และห้ามมีคำลับอยู่ในคำใบ้"
	end
	prompt = prompt .. "\nใช้ภาษาเดียวกับคำลับ (ปกติภาษาไทย) บรรทัดละ 1 คำ ไม่มีเลขข้อหรือคำอธิบาย"
	info.Text = "กำลังคิดคำใบ้..."
	local ok, text = pcall(ask, prompt)
	if id ~= serial or not gui.Parent then return end
	if not ok then info.Text = "ผิดพลาด: " .. tostring(text) return end
	hints = {}
	for line in text:gmatch("[^\r\n]+") do
		line = line:gsub("%*", ""):gsub("^%s*%-%s*", ""):gsub("^%s*%d+[%.%)]%s*", "")
		line = line:match("^%s*(.-)%s*$")
		if line ~= "" and #hints < 4 then table.insert(hints, line) end
	end
	for i, b in ipairs(buttons) do
		b.Text = hints[i] or "-"
		b.BackgroundColor3 = CARD
	end
	info.Text = "แตะคำใบ้เพื่อคัดลอก แล้ววางส่งเอง"
end

for i, b in ipairs(buttons) do
	b.Activated:Connect(function()
		if not hints[i] or not copy then return end
		copy(hints[i])
		b.BackgroundColor3 = GREEN
	end)
end
again.Activated:Connect(suggest)
wordBox.FocusLost:Connect(function(enter)
	if enter then suggest() end
end)
check.Activated:Connect(function()
	local used = usedHints()
	if #used == 0 then info.Text = "ยังไม่มีคำใบ้บนจอ" return end
	info.Text = "กำลังวิเคราะห์..."
	local ok, text = pcall(ask, RULES .. "คำของฉัน: " .. wordBox.Text .. "\nคำใบ้ที่ให้แล้ว: " .. table.concat(used, ", ")
		.. "\nคำใบ้ไหนฟังแปลกจากคำของฉันที่สุด (ฉันอาจเป็นสายลับเองก็ได้) ตอบภาษาไทยไม่เกิน 2 บรรทัด")
	if gui.Parent then info.Text = ok and text:gsub("%*", "") or ("ผิดพลาด: " .. tostring(text)) end
end)

---------------- จับคำลับเมื่อสุ่มเสร็จ ----------------
task.spawn(function()
	local last, stable, done = "", 0, ""
	while gui.Parent do
		local word = screenWord()
		if word == last then stable = stable + 1 else stable = 0 end
		last = word
		-- ตอนสุ่ม คำจะเปลี่ยนเร็ว จึงรอให้นิ่งราว 2 วินาที
		if stable == 5 and word ~= "" and word ~= done then
			done = word
			wordBox.Text = word
			task.spawn(suggest)
		end
		task.wait(0.4)
	end
end)

local function stop()
	for _, c in ipairs(connections) do c:Disconnect() end
	gui:Destroy()
end
env.SpyHelperStop = stop
close.Activated:Connect(stop)
