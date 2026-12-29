-- ตัวช่วยแบบทดสอบโรงเรียนไทย: บอกข้อที่น่าจะถูก คุณแตะตอบเอง
local Http = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local quizEvent = game:GetService("ReplicatedStorage"):WaitForChild("QuizShared"):WaitForChild("QuizEvent")
local httpRequest = request or http_request or (syn and syn.request) or (http and http.request)
local LETTERS = { "ก", "ข", "ค", "ง" }
local FILE = "quiz_answers.json"

-- ใช้คีย์เดียวกับสคริปต์คำตอบหายาก (ถ้าเคยบันทึกไว้)
local API_KEY = getgenv and getgenv().GEMINI_KEY
if not API_KEY and isfile and isfile("rare_key.txt") then API_KEY = readfile("rare_key.txt") end

-- เฉลยที่เคยเห็น
local memory = {}
pcall(function()
	if isfile and isfile(FILE) then memory = Http:JSONDecode(readfile(FILE)) end
end)

---------------- หน้าต่าง ----------------
local env = (getgenv and getgenv()) or _G
if env.QuizHelperStop then env.QuizHelperStop() end

local gui = Instance.new("ScreenGui")
gui.Name = "QuizHelper"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = (gethui and gethui()) or playerGui

local function box(class, to, x, y, w, h, text, color)
	local o = Instance.new(class)
	o.Position = UDim2.fromOffset(x, y)
	o.Size = UDim2.fromOffset(w, h)
	o.BackgroundColor3 = color
	o.BorderSizePixel = 0
	if class ~= "Frame" then
		o.Text = text
		o.TextColor3 = Color3.new(1, 1, 1)
		o.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 20
		limit.Parent = o
		pcall(function()
			o.FontFace = Font.new("rbxasset://fonts/families/Kanit.json", Enum.FontWeight.Medium)
		end)
	end
	Instance.new("UICorner").Parent = o
	o.Parent = to
	return o
end

local DARK, ACCENT = Color3.fromRGB(17, 20, 33), Color3.fromRGB(108, 99, 255)
local GREEN, ORANGE = Color3.fromRGB(34, 160, 107), Color3.fromRGB(230, 135, 30)
local frame = box("Frame", gui, 0, 0, 270, 116, "", DARK)
frame.Position = UDim2.new(0, 10, 0.42, 0)
local header = box("TextLabel", frame, 8, 8, 214, 30, "ตัวช่วยแบบทดสอบ", ACCENT)
header.Active = true
local close = box("TextButton", frame, 230, 8, 32, 30, "X", Color3.fromRGB(232, 78, 98))
local answerLabel = box("TextLabel", frame, 8, 46, 254, 62, "รอคำถาม...", Color3.fromRGB(33, 39, 62))

-- ลากหัวหน้าต่างเพื่อย้าย
local dragInput, dragStart, origin
header.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
		dragInput, dragStart, origin = i, i.Position, frame.Position
	end
end)
local moved = UIS.InputChanged:Connect(function(i)
	if dragInput and (i == dragInput or i.UserInputType == Enum.UserInputType.MouseMovement) then
		local d = i.Position - dragStart
		frame.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
	end
end)
local ended = UIS.InputEnded:Connect(function(i)
	if i == dragInput or i.UserInputType == Enum.UserInputType.MouseButton1 then dragInput = nil end
end)

---------------- เน้นปุ่มคำตอบ ----------------
local stroke
local function clearMark()
	if stroke then stroke:Destroy() stroke = nil end
end

local function show(index, choices, known)
	clearMark()
	local color = known and GREEN or ORANGE
	answerLabel.BackgroundColor3 = color
	answerLabel.Text = (known and "เฉลยจำไว้: " or "AI เดา: ") .. LETTERS[index] .. ". " .. choices[index]
	local hud = playerGui:FindFirstChild("QuizHUD")
	local button = hud and hud:FindFirstChild("Choice" .. index, true)
	if button then
		stroke = Instance.new("UIStroke")
		stroke.Color = color
		stroke.Thickness = 7
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = button
	end
end

---------------- ถาม AI ----------------
local function askAI(q, choices)
	local prompt = "ข้อสอบความรู้ทั่วไปภาษาไทย ระวังข้อที่คนมักเข้าใจผิด\nคำถาม: " .. q
	for i, c in ipairs(choices) do prompt = prompt .. "\n" .. i .. ") " .. c end
	prompt = prompt .. "\nตอบเป็นตัวเลขข้อที่ถูกตัวเดียว ห้ามมีข้อความอื่น"
	local res = httpRequest({
		Url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-lite-latest:generateContent",
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json", ["x-goog-api-key"] = API_KEY },
		Body = Http:JSONEncode({ contents = { { parts = { { text = prompt } } } } }),
	})
	if res.StatusCode ~= 200 then error("HTTP " .. tostring(res.StatusCode), 0) end
	local text = Http:JSONDecode(res.Body).candidates[1].content.parts[1].text
	return tonumber(text:match("[1-4]"))
end

---------------- ฟังคำถามจากเกม ----------------
local current, choicesNow, serial = nil, nil, 0

local events = quizEvent.OnClientEvent:Connect(function(data)
	if data.t == "Question" then
		serial = serial + 1
		local id = serial
		current, choicesNow = data.q, data.choices
		clearMark()
		answerLabel.BackgroundColor3 = Color3.fromRGB(33, 39, 62)
		if not current or not choicesNow then return end
		local q, choices = current, choicesNow
		task.defer(function()
			for i, c in ipairs(choices) do
				if memory[q] == c then show(i, choices, true) return end
			end
			if not API_KEY or not httpRequest then
				answerLabel.Text = "ยังไม่เคยเจอข้อนี้ (ไม่มีคีย์ AI)"
				return
			end
			answerLabel.Text = "กำลังคิด..."
			local ok, index = pcall(askAI, q, choices)
			if id ~= serial or not gui.Parent then return end
			if ok and index and choices[index] then
				show(index, choices, false)
			else
				answerLabel.Text = "AI ตอบไม่ได้: " .. tostring(index)
			end
		end)
	elseif data.t == "Result" then
		serial = serial + 1
		clearMark()
		local right = choicesNow and data.correctIndex and choicesNow[data.correctIndex]
		if current and right then
			memory[current] = right
			if writefile then pcall(function() writefile(FILE, Http:JSONEncode(memory)) end) end
			answerLabel.BackgroundColor3 = GREEN
			answerLabel.Text = "จำเฉลยแล้ว: " .. right
		end
	end
end)

local function stop()
	events:Disconnect()
	moved:Disconnect()
	ended:Disconnect()
	clearMark()
	gui:Destroy()
end
env.QuizHelperStop = stop
close.Activated:Connect(stop)
