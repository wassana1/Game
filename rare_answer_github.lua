-- ตัวช่วยหาคำตอบหายาก: อ่านคำถาม -> ค้น -> คัดลอก (คุณกดวางและส่งเอง)
-- ใส่คีย์ครั้งแรกครั้งเดียว แล้วเก็บไว้ในเครื่อง (ไม่อยู่ใน GitHub)
local API_KEY = getgenv and getgenv().GEMINI_KEY
if API_KEY and writefile then
	writefile("rare_key.txt", API_KEY)
elseif not API_KEY and isfile and isfile("rare_key.txt") then
	API_KEY = readfile("rare_key.txt")
end
API_KEY = API_KEY or ""
local MODEL = "gemini-flash-latest"        -- รุ่นหลัก รู้คำหายากกว่า
local BACKUP = "gemini-flash-lite-latest"  -- รุ่นสำรอง ตอบเร็ว
local used = {}                            -- คำที่เคยเสนอของแต่ละโจทย์

local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local httpRequest = request or http_request or (syn and syn.request) or (http and http.request)
local copy = setclipboard or toclipboard

---------------- หน้าต่าง ----------------
local UIS = game:GetService("UserInputService")
local parent = (gethui and gethui()) or playerGui
local old = parent:FindFirstChild("RareAnswer")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "RareAnswer"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = parent

local rgb = Color3.fromRGB
local BG, CARD, WHITE, MUTED = rgb(17, 20, 33), rgb(33, 39, 62), rgb(255, 255, 255), rgb(150, 162, 200)
local ACCENT, GREEN, RED = rgb(108, 99, 255), rgb(34, 160, 107), rgb(232, 78, 98)

local function new(class, props, to)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = to
	return o
end
local function round(o, r) new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, o) end
local function font(o, weight) -- Kanit รองรับภาษาไทย
	local ok = pcall(function()
		o.FontFace = Font.new("rbxasset://fonts/families/Kanit.json", weight or Enum.FontWeight.Medium)
	end)
	if not ok then o.Font = Enum.Font.SourceSansSemibold end
end
local function box(class, to, x, y, w, h, text, color)
	local o = new(class, {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color or CARD, BorderSizePixel = 0,
	}, to)
	if class ~= "Frame" then
		o.Text = text
		o.TextColor3 = WHITE
		o.TextSize = 17
		o.TextWrapped = true
		font(o)
	end
	round(o)
	return o
end

local frame = box("Frame", gui, 0, 0, 286, 390, nil, BG)
frame.Position = UDim2.new(0, 10, 0.4, 0)
new("UIStroke", { Color = ACCENT, Thickness = 1.5, Transparency = 0.2 }, frame)

local header = box("Frame", frame, 8, 8, 270, 42, nil, WHITE)
header.Active = true
new("UIGradient", { Color = ColorSequence.new(ACCENT, rgb(56, 152, 236)) }, header)
local title = box("TextLabel", header, 14, 0, 170, 42, "คำตอบหายาก")
title.BackgroundTransparency = 1
title.Active = true
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextSize = 20
font(title, Enum.FontWeight.Bold)
local hide = box("TextButton", header, 196, 6, 30, 30, "-", BG)
local close = box("TextButton", header, 232, 6, 30, 30, "X", RED)

local questionLabel = box("TextLabel", frame, 8, 58, 270, 52, "รอคำถาม...")
questionLabel.TextScaled = true
new("UITextSizeConstraint", { MaxTextSize = 18 }, questionLabel)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, questionLabel)
local status = box("TextLabel", frame, 8, 114, 270, 22, "พร้อม", BG)
status.TextColor3 = MUTED
status.TextScaled = true
new("UITextSizeConstraint", { MaxTextSize = 14 }, status)

local buttons, badges, answers = {}, {}, {}
local function mark(chosen)
	for i, b in ipairs(buttons) do
		b.BackgroundColor3 = (i == chosen) and GREEN or CARD
		badges[i].BackgroundColor3 = (i == chosen) and BG or ACCENT
	end
end
for i = 1, 5 do
	local b = box("TextButton", frame, 8, 140 + (i - 1) * 40, 270, 36, "-")
	b.TextXAlignment = Enum.TextXAlignment.Left
	new("UIPadding", { PaddingLeft = UDim.new(0, 44), PaddingRight = UDim.new(0, 8) }, b)
	local badge = box("TextLabel", b, -36, 6, 24, 24, tostring(i), ACCENT)
	badge.TextSize = 14
	buttons[i], badges[i] = b, badge
	b.Activated:Connect(function()
		if answers[i] and copy then
			copy(answers[i])
			mark(i)
			status.Text = "คัดลอกแล้ว: " .. answers[i]
		end
	end)
end
local manual = box("TextBox", frame, 8, 344, 196, 36, "")
manual.PlaceholderText = "พิมพ์หัวข้อเอง"
manual.PlaceholderColor3 = MUTED
manual.ClearTextOnFocus = false
local again = box("TextButton", frame, 210, 344, 68, 36, "ชุดใหม่", ACCENT)
frame.Size = UDim2.fromOffset(286, 388)

local bubble = box("TextButton", gui, 0, 0, 56, 56, "ตอบ", ACCENT)
bubble.Position = frame.Position
bubble.Visible = false
round(bubble, 28)
new("UIStroke", { Color = WHITE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bubble)

-- ลากย้ายได้ทั้งนิ้วและเมาส์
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
draggable(title, frame)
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

-- เก็บเฉพาะคำภาษาไทย (ตัวเลข เว้นวรรค จุด ขีด ได้) ตัดภาษาอื่นทิ้ง
local function thaiOnly(line)
	local hasThai = false
	local ok = pcall(function()
		for _, c in utf8.codes(line) do
			if c >= 0x0E01 and c <= 0x0E5B then
				hasThai = true
			elseif not (c == 32 or c == 45 or c == 46 or (c >= 48 and c <= 57)) then
				error("other")
			end
		end
	end)
	return ok and hasThai
end

---------------- ค้นคำตอบ ----------------
local function ask(question, hint, useSearch, limit, model)
	local avoid = table.concat(used[question] or {}, ", ")
	local prompt = "เกมตอบคำถามภาษาไทย ได้คะแนนสูงเมื่อคนตอบคำนั้นน้อยมาก (ต่ำกว่า 1%)\n"
		.. "หัวข้อ: " .. question .. "\n" .. hint .. "\n"
		.. "ตีความตามบริบทไทยก่อน ยกเว้นหัวข้อระดับโลกชัดเจน\n"
		.. "ขั้นตอน (คิดในใจ): 1) นึกคำที่คนส่วนใหญ่จะตอบ 30 อันดับแรก แล้วห้ามใช้ทั้งหมด "
		.. "รวมถึงสิ่งที่เด็กประถมรู้จัก 2) เลือกของหายาก คำเก่า คำเฉพาะถิ่น ชื่อที่ไม่ค่อยมีใครใช้ "
		.. "แต่ต้องมีจริง ตรงหัวข้อ และมีในพจนานุกรมหรือสารานุกรมไทย ห้ามแต่งคำ\n"
		.. "ระดับความหายากที่ต้องการ: สัตว์สี่ขาให้ตอบแบบ สมเสร็จ เลียงผา กูปรี โอคาพี อาร์ดวาร์ก "
		.. "ไม่ใช่ เสือดาว ม้าลาย ยีราฟ\n"
		.. (avoid ~= "" and ("ห้ามซ้ำกับ: " .. avoid .. "\n") or "")
		.. "ให้ 5 คำ เรียงจากหายากที่สุดที่เกมน่าจะยังรับ บรรทัดละ 1 คำ ภาษาไทย "
		.. "ไม่มีเลขข้อ ไม่มีวงเล็บ ไม่มีคำอธิบาย ห้ามมีตัวอักษรภาษาอังกฤษ จีน หรือภาษาอื่นเด็ดขาด"
	local body = {
		contents = { { parts = { { text = prompt } } } },
	}
	if useSearch then
		body.tools = { { google_search = {} } }
	end
	local json = Http:JSONEncode(body):gsub('"google_search":%[%]', '"google_search":{}')

	local done, ok, res = false, false, nil
	task.spawn(function()
		ok, res = pcall(httpRequest, {
			Url = "https://generativelanguage.googleapis.com/v1beta/models/" .. model .. ":generateContent",
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json", ["x-goog-api-key"] = API_KEY },
			Body = json,
		})
		done = true
	end)
	local started = os.clock()
	while not done and os.clock() - started < limit do task.wait(0.1) end
	if not done then error("หมดเวลา " .. limit .. " วิ", 0) end
	if not ok then error(tostring(res), 0) end
	if res.StatusCode ~= 200 then
		local good, err = pcall(function() return Http:JSONDecode(res.Body).error.message end)
		error("HTTP " .. tostring(res.StatusCode) .. " " .. (good and tostring(err) or ""), 0)
	end
	local data = Http:JSONDecode(res.Body)
	local text = ""
	for _, part in ipairs(data.candidates[1].content.parts) do
		text = text .. (part.text or "")
	end
	local list = {}
	for line in text:gmatch("[^\r\n]+") do
		line = line:gsub("%*", ""):gsub("%[[%d, ]+%]", "")
		line = line:gsub("^%s*%-%s*", ""):gsub("^%s*•%s*", ""):gsub("^%s*%d+[%.%)]%s*", "")
		line = line:gsub("%s*%b()", ""):gsub("\226\128\139", "")
		line = line:match("^%s*(.-)%s*$")
		if thaiOnly(line) and #line <= 120 and #list < 5 then table.insert(list, line) end
	end
	if #list == 0 then error("ไม่ได้คำตอบ", 0) end
	return list
end

local current, lastQuestion, lastHint = 0, "", ""
local searchOff = false -- ถ้าค้น Google ใช้ไม่ได้ ข้อต่อไปจะไม่เสียเวลาลองอีก
local function search(question, hint)
	if not httpRequest then status.Text = "ตัวรันนี้ส่ง request ไม่ได้" return end
	lastQuestion, lastHint = question, hint
	current = current + 1
	local id = current
	answers = {}
	mark(nil)
	for _, b in ipairs(buttons) do b.Text = "-" end
	questionLabel.Text = question
	if copy then copy(question) end

	local started, finished = os.clock(), false
	task.spawn(function()
		while not finished and id == current and gui.Parent do
			status.Text = string.format("กำลังค้น... %d วินาที", math.floor(os.clock() - started))
			task.wait(0.5)
		end
	end)

	task.spawn(function()
		local searched, ok, result = false, false, nil
		if not searchOff then
			ok, result = pcall(ask, question, hint, true, 7, MODEL)
			searched = ok
		end
		if id ~= current then return end
		if not ok then
			local tried = not searchOff
			ok, result = pcall(ask, question, hint, false, 9, MODEL)
			if ok and tried then searchOff = true end
		end
		if id ~= current then return end
		if not ok then
			ok, result = pcall(ask, question, hint, false, 8, BACKUP)
		end
		if id ~= current or not gui.Parent then return end -- มีคำถามใหม่แล้ว หรือปิดหน้าต่าง
		finished = true
		if not ok then status.Text = "ผิดพลาด: " .. tostring(result):sub(1, 120) return end
		answers = result
		used[question] = used[question] or {}
		for _, word in ipairs(result) do table.insert(used[question], word) end
		for i, b in ipairs(buttons) do b.Text = result[i] or "-" end
		if copy then
			copy(result[1])
			mark(1)
		end
		status.Text = (searched and "ค้น Google แล้ว" or "AI ตอบเอง (ไม่ได้ค้น)")
			.. (copy and " | คัดลอกข้อแรกแล้ว" or " | คัดลอกไม่ได้")
	end)
end

---------------- อ่านคำถามจากจอ ----------------
local function visible(o)
	while o and o ~= playerGui do
		if o:IsA("GuiObject") and not o.Visible then return false end
		if o:IsA("ScreenGui") and not o.Enabled then return false end
		o = o.Parent
	end
	return true
end

local function clean(s)
	return (s:gsub("<[^>]->", ""))
end

local function readQuestion()
	for _, h in ipairs(playerGui:GetDescendants()) do
		if h:IsA("TextLabel") and clean(h.Text):find("^เช่น ") and visible(h) then
			local box = h.Parent
			for _ = 1, 2 do
				local best = ""
				for _, o in ipairs(box:GetDescendants()) do
					if o:IsA("TextLabel") and o ~= h and visible(o) then
						local t = clean(o.Text)
						if #t > #best and not t:find("คำถามใหม่") and not t:find("^เช่น ") then
							best = t
						end
					end
				end
				if #best > 20 then return best, clean(h.Text) end
				box = box.Parent
				if not box or box == playerGui then break end
			end
		end
	end
end

manual.FocusLost:Connect(function(enter)
	if enter and manual.Text ~= "" then search(manual.Text, "") end
end)
again.Activated:Connect(function()
	if lastQuestion ~= "" then search(lastQuestion, lastHint) end
end)

task.spawn(function()
	local seen = ""
	while gui.Parent do
		local q, hint = readQuestion()
		if q and q ~= seen then
			seen = q
			search(q, hint)
		end
		task.wait(0.5)
	end
end)
