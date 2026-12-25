-- ZCommand development: runs the test list of DevTasks.lua once after a /reload
-- and saves the results in ZCommandDB.run. Without a list in DevTasks.lua it does nothing.
local ADDON, Z = ...
local STOPPED = "stopped by the player"
local dev = Z.dev

local T = {}		-- what a test can use
local bar, co, results
local wake, waitFor, expect

local function Write(kind, text)
	if results then
		local e = results.entries
		e[#e + 1] = date("%H:%M:%S") .. " " .. kind .. ": " .. tostring(text)
	end
end

-- Errors are kept even when no test is running
local function KeepError(text)
	if Z.db then
		Z.db.errors = Z.db.errors or {}
		local list = Z.db.errors
		if #list < 50 then
			list[#list + 1] = date("%Y-%m-%d %H:%M:%S") .. " " .. tostring(text)
		end
	end
	Write("ERROR", text)
end

---------------------------------------------------------------------------
-- The bar on the top of the screen

local function Bar()
	if bar then
		return bar
	end
	bar = CreateFrame("Frame", "ZCommandDevBar", UIParent)
	bar:SetWidth(460)
	bar:SetHeight(64)
	bar:SetPoint("TOP", 0, -120)
	bar:SetFrameStrata("HIGH")
	bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	bar:SetBackdropColor(0.08, 0.08, 0.1, 0.96)
	bar:SetBackdropBorderColor(0.4, 0.8, 1, 1)
	bar.text = bar:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	bar.text:SetPoint("TOPLEFT", 8, -6)
	bar.text:SetPoint("TOPRIGHT", -8, -6)
	bar.text:SetHeight(30)
	bar.next = Z.MakeButton(bar, "Next", 90, 20)
	bar.next:SetPoint("BOTTOMLEFT", 8, 6)
	bar.next:SetScript("OnClick", function()
		bar.clicked = "next"
	end)
	bar.skip = Z.MakeButton(bar, "Skip", 90, 20)
	bar.skip:SetPoint("BOTTOM", 0, 6)
	bar.skip:SetScript("OnClick", function()
		bar.clicked = "skip"
	end)
	bar.stop = Z.MakeButton(bar, "Stop", 90, 20)
	bar.stop:SetPoint("BOTTOMRIGHT", -8, 6)
	bar.stop:SetScript("OnClick", function()
		if co then
			dev:StopTasks(STOPPED)
		else
			bar:Hide()
		end
	end)
	return bar
end

local function Show(text, question)
	Bar()
	bar.text:SetText(text)
	if question then
		bar.next:Show()
		bar.skip:Show()
	else
		bar.next:Hide()
		bar.skip:Hide()
	end
	bar.stop.label:SetText("Stop")
	bar:Show()
end

---------------------------------------------------------------------------
-- Tools of the tests. The ones that wait must be called from the test itself.

function T.log(text)
	Write("LOG", text)
end

function T.wait(seconds)
	wake = GetTime() + seconds
	waitFor = nil
	coroutine.yield()
end

-- waits until func() is true; false if the time is over
function T.till(func, seconds)
	wake = GetTime() + seconds
	waitFor = func
	return coroutine.yield()
end

-- asks the player for something; goes on by itself when check() is true
function T.ask(text, check)
	Show(text, true)
	bar.clicked = nil
	local ok = T.till(function()
		return bar.clicked or (check and check())
	end, 600)
	local how = bar.clicked or (ok and "done") or "no answer"
	Write("ASK", text .. " -> " .. how)
	Show("Testing...")
	return how == "done" or how == "next"
end

-- sends a command and writes down every answer
function T.send(text)
	Write("SEND", text)
	local last = GetTime()
	dev.OnAnswer = function(msg)
		last = GetTime()
		Write("ANSWER", msg)
	end
	SendChatMessage(text, "SAY")
	T.till(function()
		return GetTime() - last > 1.5
	end, 10)
	dev.OnAnswer = nil
end

-- opens a window of the server hidden, clicks along the path and returns the options of the last one
function T.menu(cmd, path, bot)
	local out, err, over
	path = path or {}
	path[#path + 1] = function()
		return nil
	end
	Z:Run({
		cmd = cmd, path = path, bot = bot,
		done = function(options)
			out, over = options, true
		end,
		fail = function(e)
			err, over = e, true
		end,
	})
	T.till(function()
		return over
	end, 20)
	Write("MENU", cmd .. " -> " .. (out and table.concat(out, " | ") or ("no: " .. tostring(err))))
	return out
end

-- writes down what the bots say while func runs, and for some seconds after it
local ears = CreateFrame("Frame")
ears:SetScript("OnEvent", function(_, event, msg, who)
	if event == "CHAT_MSG_WHISPER" and (who or ""):match("^[^%-]+") ~= ears.from then
		return
	end
	Write("HEARD", event:gsub("^CHAT_MSG_", "") .. " " .. tostring(who) .. ": " .. tostring(msg))
end)
function T.listen(seconds, func, from)
	ears.from = from	-- whispers are written down only from this character
	if from then
		ears:RegisterEvent("CHAT_MSG_WHISPER")
		ears:RegisterEvent("CHAT_MSG_SYSTEM")
		ears:RegisterEvent("UI_ERROR_MESSAGE")
	end
	ears:RegisterEvent("CHAT_MSG_SAY")
	ears:RegisterEvent("CHAT_MSG_PARTY")
	func()
	T.wait(seconds)
	ears:UnregisterAllEvents()
end

-- waits until the addon has nothing to do
function T.idle()
	T.till(function()
		return not Z.job and not Z.queue[1]
	end, 20)
end

-- a screenshot of the whole screen, into the Screenshots folder of the game
function T.shot(name)
	if bar then
		bar:Hide()
	end
	T.wait(0.3)
	Screenshot()
	Write("SHOT", name .. " " .. date("%m%d%y_%H%M%S"))
	Z.db.shots = Z.db.shots or {}	-- so the development pictures can be told from the player's own
	tinsert(Z.db.shots, date("%m%d%y_%H%M%S"))
	T.wait(1)
	Show("Testing...")
end

function T.states(name)
	local s = {}
	for k, v in pairs(Z.states[name] or {}) do
		s[#s + 1] = k .. "=" .. tostring(v)
	end
	sort(s)
	Write("STATES", tostring(name) .. " " .. table.concat(s, " "))
end

---------------------------------------------------------------------------

local driver = CreateFrame("Frame")
driver:Hide()

local function Over(why)
	driver:Hide()
	co = nil
	dev.OnAnswer = nil
	results.finished = date("%Y-%m-%d %H:%M:%S")
	results.result = why
	results = nil
	if why == STOPPED then		-- not done: it starts again from the beginning after a reload
		Show("Test stopped. Press Restart, it reloads the interface, and the test starts from the beginning.", true)
		bar.next.label:SetText("Restart")
	else
		Z.db.runDone = Z.tasks.id
		Show("Test over (" .. why .. "). Press Save, it reloads the interface.", true)
		bar.next.label:SetText("Save")
	end
	bar.skip:Hide()
	bar.next:SetScript("OnClick", function()
		ReloadUI()
	end)
	bar.stop.label:SetText("Close")
end

function dev:StopTasks(why)
	if co then
		Over(why)
	end
end

local function Step(value)
	wake, waitFor = nil, nil
	local ok, err = coroutine.resume(co, value)
	if not ok then
		KeepError("test: " .. tostring(err) .. "\n" .. tostring(debugstack(co)))
		Over("error")
	elseif coroutine.status(co) == "dead" then
		Over("complete")
	end
end

driver:SetScript("OnUpdate", function()
	if not co then
		driver:Hide()
		return
	end
	if waitFor then
		local got = waitFor()
		if got then
			Step(got)
			return
		end
	end
	if not wake or GetTime() >= wake then
		Step(false)
	end
end)

function dev:StartTasks()
	if co or not (Z.tasks and Z.tasks.run) then
		return
	end
	results = { id = Z.tasks.id, started = date("%Y-%m-%d %H:%M:%S"), entries = {} }
	Z.db.run = results
	Bar()
	bar.next.label:SetText("Next")
	bar.next:SetScript("OnClick", function()
		bar.clicked = "next"
	end)
	Show("Testing...")
	co = coroutine.create(function()
		Z.tasks.run(T)
	end)
	driver:Show()
end

local start = CreateFrame("Frame")
start:RegisterEvent("PLAYER_LOGIN")
start:RegisterEvent("ADDON_ACTION_BLOCKED")
start:RegisterEvent("ADDON_ACTION_FORBIDDEN")
start:SetScript("OnEvent", function(self, event, who, what)
	if event ~= "PLAYER_LOGIN" then
		if who == ADDON then
			KeepError(event .. " " .. tostring(what))
		end
		return
	end
	local old = geterrorhandler()
	seterrorhandler(function(err, ...)
		if tostring(err):find(ADDON, 1, true) then
			KeepError(tostring(err) .. "\n" .. tostring(debugstack(2, 8, 0)))
		end
		return old(err, ...)
	end)
	if not (Z.tasks and Z.tasks.run) or Z.db.runDone == Z.tasks.id then
		return
	end
	if Z.tasks.ready then
		local why = Z.tasks.ready()
		if why then
			Z:Print("Test " .. Z.tasks.id .. " is waiting: " .. why)
			return
		end
	end
	local at = GetTime() + 5
	self:SetScript("OnUpdate", function()
		if GetTime() >= at and not InCombatLockdown() and not GossipFrame:IsShown() then
			self:SetScript("OnUpdate", nil)
			dev:StartTasks()
		end
	end)
end)
