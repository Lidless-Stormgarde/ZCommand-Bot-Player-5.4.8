-- ZCommand: development tools, opened with /zc dev
-- Reads which commands and menu options the server has now, and marks what is new or gone.
-- It never clicks on an option it does not know and never sends a command it found.
-- Everything is saved in ZCommandDB.dev, written to disk at /reload or logout.
local ADDON, Z = ...

local QUIET = 1.2	-- a command is finished when nothing came for this long
local MAX_LOG = 1000

-- What the server had when this version was made (December 2026)
local KNOWN = {
	commands = {
		"altchar", "control", "group", "manageselectedbot", "manageparty", "addRoleBotsToGroup", "group manage",
		"altchar login", "altchar logout", "altchar listInventory", "altchar tradeItem", "altchar autoEquip",
		"control aggressive", "control follow", "control attack", "control help", "control botcast",
		"control setSpellEnabled", "control flee", "control selectedbot",
	},
	party = { "Attack", "Pull", "Flee on", "Flee off", "Follow on", "Follow off", "Aggressive on", "Aggressive off", "Party management" },
	add = { "Add tank", "Add DPS", "Add healer", "PvP Gear", "Tank by spec", "DPS by spec", "Healer by spec", "back" },
	bot = { "Aggressive", "Follow", "Flee", "Talent management", "Set attack target", "Set healing target [NYI]", "Set cc target" },
	tank = { "Warrior Protection", "Paladin Protection", "Death Knight Blood", "Monk Brewmaster", "Druid Guardian", "back" },
	dps = {
		"Mage Arcane", "Mage Fire", "Mage Frost", "Paladin Retribution", "Warrior Arms", "Warrior Fury", "Druid Balance",
		"Druid Feral", "Death Knight Frost", "Death Knight Unholy", "Hunter Beast Mastery", "Hunter Marksmanship",
		"Hunter Survival", "Rogue Assassination", "Rogue Combat", "Rogue Subtlety", "Shaman Elemental", "Shaman Enhancement",
		"Warlock Affliction", "Warlock Demonology", "Warlock Destruction", "Monk Windwalker", "Priest Shadow", "back",
	},
	healer = { "Priest Discipline", "Priest Holy", "Shaman Restoration", "Druid Restoration", "Paladin Holy", "Monk Mistweaver", "back" },
}

local dev = CreateFrame("Frame")
Z.dev = dev
dev:Hide()

local function DB()
	Z.db.dev = Z.db.dev or {}
	local db = Z.db.dev
	db.commands = db.commands or {}
	db.menus = db.menus or {}
	db.log = db.log or {}
	return db
end

local function Say(text)
	if dev.out then
		dev.out:AddMessage(text)
	end
end

local function Log(kind, text)
	local log = DB().log
	log[#log + 1] = date("%H:%M:%S") .. " " .. kind .. " " .. text
	while #log > MAX_LOG do
		tremove(log, 1)
	end
end

-- the state is not part of the name: "Follow (on)" -> "Follow", "PvP Gear off" -> "PvP Gear"
local function Name(text)
	if Z:ParseState(text) then
		return (text:gsub("%s*%(%a+%)$", ""))
	elseif Z:ParseGear(text) ~= nil then
		return "PvP Gear"
	end
	return text
end

local function Compare(title, found, known)
	Say("|cffffd100" .. title .. "|r (" .. #found .. ")")
	local have, old = {}, {}
	for _, text in ipairs(known or {}) do
		old[strlower(text)] = true
	end
	for _, text in ipairs(found) do
		local name = Name(text)
		have[strlower(name)] = true
		if known and not old[strlower(name)] then
			Say("   |cff33ff33NEW|r  " .. text)
		else
			Say("   " .. text)
		end
	end
	for _, text in ipairs(known or {}) do
		if not have[strlower(text)] then
			Say("   |cffff4040GONE|r  " .. text)
		end
	end
end

---------------------------------------------------------------------------
-- Commands: asks only for the lists (".bot", ".bot control"...) and the help texts

local function Ask(path, kind)
	tinsert(dev.asks, { path = path, kind = kind })
end

local function Next()
	local ask = tremove(dev.asks, 1)
	dev.ask = ask
	if not ask then
		dev:Hide()
		Compare("Commands under .bot", dev.found, KNOWN.commands)
		DB().commands = { found = dev.found, answers = dev.answers, when = date("%Y-%m-%d %H:%M") }
		Say("|cff66ccffDone. Press Save to write it to disk.|r")
		dev.commandsDone = true
		return
	end
	if ask.kind == "help" then
		ask.text = ".help bot " .. ask.path
	elseif ask.kind == "own" then
		ask.text = ".bot " .. ask.path .. " help"
	else
		ask.text = strtrim(".bot " .. ask.path)
	end
	ask.lines = {}
	ask.until_ = GetTime() + QUIET
	SendChatMessage(ask.text, "SAY")
end

local function Answer(msg)
	local ask = dev.ask
	if not ask then
		return
	end
	ask.until_ = GetTime() + QUIET
	for line in tostring(msg):gmatch("[^\r\n]+") do
		ask.lines[#ask.lines + 1] = line
		if ask.kind == "list" then
			local name, more = line:match("^%s%s+(%S+)%s*(%.*)%s*$")
			if name then
				local path = strtrim(ask.path .. " " .. name)
				if not dev.seen[path] then
					dev.seen[path] = true
					dev.found[#dev.found + 1] = path
					if more ~= "" then
						Ask(path, "list")
						if path == "control" then
							Ask(path, "own")	-- the only group known to have a help command
						end
					else
						Ask(path, "help")
					end
				end
			end
		end
	end
end

dev:SetScript("OnUpdate", function()
	local ask = dev.ask
	if ask and GetTime() >= ask.until_ then
		dev.answers[#dev.answers + 1] = { sent = ask.text, lines = ask.lines }
		Next()
	end
end)

function dev:ScanCommands()
	if self.ask then
		return
	end
	self.asks, self.found, self.seen, self.answers = {}, {}, {}, {}
	self.commandsDone = nil
	Say("Asking the server for its commands...")
	Ask("", "list")
	Next()
	self:Show()
end

---------------------------------------------------------------------------
-- Menus: opens the known windows and only those of their submenus that are lists

local function Stop()
	return nil
end

local function ReadMenu(key, title, cmd, option, bot, known)
	Z:Run({
		cmd = cmd, bot = bot, path = option and { option, Stop } or {},
		done = function(options)
			options = options or {}
			DB().menus[key] = { cmd = cmd, option = option, options = options, when = date("%Y-%m-%d %H:%M") }
			Compare(title, options, known)
		end,
		fail = function(err)
			DB().menus[key] = { cmd = cmd, option = option, error = err, when = date("%Y-%m-%d %H:%M") }
			Say("|cffff4040" .. title .. ": " .. err .. "|r")
		end,
	})
end

function dev:ScanMenus()
	Say("Opening the menus of the server (hidden)...")
	ReadMenu("party", "manageparty", Z.CMD_PARTY, nil, nil, KNOWN.party)
	ReadMenu("partymanagement", "manageparty > Party management", Z.CMD_PARTY, "Party management", nil, KNOWN.add)
	ReadMenu("add", "addRoleBotsToGroup", Z.CMD_ADD, nil, nil, KNOWN.add)
	ReadMenu("tank", "Tank by spec", Z.CMD_ADD, "Tank by spec", nil, KNOWN.tank)
	ReadMenu("dps", "DPS by spec", Z.CMD_ADD, "DPS by spec", nil, KNOWN.dps)
	ReadMenu("healer", "Healer by spec", Z.CMD_ADD, "Healer by spec", nil, KNOWN.healer)
	if UnitInParty("target") and not UnitIsUnit("target", "player") then
		local name = UnitName("target")
		ReadMenu("bot", "manageselectedbot", Z.CMD_BOT, nil, name, KNOWN.bot)
		ReadMenu("talent", "Talent management", Z.CMD_BOT, "Talent management", name)
	else
		Say("|cffff9900The window of a bot is left out: target a bot of your party for that.|r")
	end
end

---------------------------------------------------------------------------
-- Recorder: writes down everything between you and the server while it is on

local rec = CreateFrame("Frame")
local EVENTS = { "GOSSIP_SHOW", "GOSSIP_CLOSED", "GOSSIP_CONFIRM", "GOSSIP_ENTER_CODE" }

local function Record(on)
	rec.on = on
	for _, event in ipairs(EVENTS) do
		if on then
			rec:RegisterEvent(event)
		else
			rec:UnregisterEvent(event)
		end
	end
	dev.recButton.label:SetText(on and "Recording: on" or "Recording: off")
	dev.recButton.label:SetTextColor(1, on and 0.3 or 1, on and 0.3 or 1)
end

rec:RegisterEvent("CHAT_MSG_SYSTEM")
rec:RegisterEvent("CHAT_MSG_WHISPER")
rec:SetScript("OnEvent", function(_, event, msg, sender)
	if event == "CHAT_MSG_WHISPER" then
		-- the server sends some help texts as a whisper from yourself; whispers of others are not touched
		if (sender or ""):match("^[^%-]+") ~= UnitName("player") then
			return
		end
	end
	if event == "CHAT_MSG_SYSTEM" or event == "CHAT_MSG_WHISPER" then
		Answer(msg)
		if dev.OnAnswer then
			dev.OnAnswer(msg)
		end
		if rec.on then
			Log("SERVER", msg)
		end
	elseif event == "GOSSIP_SHOW" then
		Log("WINDOW", (GetGossipText() or "") .. " || " .. table.concat(Z:ReadOptions(), " | "))
	else
		Log(event, tostring(msg or "") .. " " .. tostring(sender or ""))
	end
end)

hooksecurefunc("SendChatMessage", function(msg)
	if rec.on and type(msg) == "string" and msg:sub(1, 1) == "." then
		Log("SENT", msg)
	end
end)

hooksecurefunc("SelectGossipOption", function(index)
	if rec.on then
		Log("CLICK", tostring(index))
	end
end)

---------------------------------------------------------------------------

function dev:Open()
	local f = self.win
	if f then
		if f:IsShown() then
			f:Hide()
		else
			f:Show()
		end
		return
	end
	f = CreateFrame("Frame", "ZCommandDevFrame", UIParent)
	self.win = f
	f:SetWidth(440)
	f:SetHeight(380)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	f:SetBackdropColor(0.08, 0.08, 0.1, 0.96)
	f:SetBackdropBorderColor(0, 0, 0, 1)
	local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("TOPLEFT", 8, -8)
	title:SetText("ZCommand - development")
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetWidth(26)
	close:SetHeight(26)
	close:SetPoint("TOPRIGHT", -1, -1)

	local x = 8
	local function Add(text, w, tip, func)
		local b = Z.MakeButton(f, text, w, 22)
		b:SetPoint("TOPLEFT", x, -30)
		b.tip = tip
		b:SetScript("OnClick", func)
		x = x + w + 4
		return b
	end
	Add("Commands", 78, { "Commands", "Asks the server which .bot commands it has and marks the new ones. Does not run them." }, function()
		dev:ScanCommands()
	end)
	Add("Menus", 62, { "Menus", "Reads the server's windows and marks the new options. Does not click on unknown ones.", "Target a bot to read its window too." }, function()
		dev:ScanMenus()
	end)
	self.recButton = Add("Recording: off", 100, { "Recording", "While it is on, writes down the . commands you send, the system messages and the conversation windows." }, function()
		Record(not rec.on)
	end)
	Add("Clear", 56, { "Clear", "Deletes everything saved here." }, function()
		Z.db.dev = nil
		self.out:Clear()
	end)
	Add("Save", 56, { "Save", "Reloads the interface: the game writes the data to disk only then." }, function()
		ReloadUI()
	end)

	local out = CreateFrame("ScrollingMessageFrame", nil, f)
	self.out = out
	out:SetPoint("TOPLEFT", 10, -60)
	out:SetPoint("BOTTOMRIGHT", -10, 10)
	out:SetFontObject(GameFontHighlightSmall)
	out:SetJustifyH("LEFT")
	out:SetFading(false)
	out:SetMaxLines(500)
	out:EnableMouseWheel(true)
	out:SetScript("OnMouseWheel", function(s, delta)
		if delta > 0 then
			s:ScrollUp()
		else
			s:ScrollDown()
		end
	end)
	Record(rec.on or false)
	Say("Mouse wheel: scroll. Saved lines of the recorder: " .. #DB().log)
end
