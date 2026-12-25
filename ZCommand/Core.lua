-- ZCommand: talks to the server's .bot menus (Stormgarde, 5.4.8)
-- The server answers most .bot commands with a gossip window. The addon opens it hidden,
-- picks the option by its text, reads the states from it and closes it.
local ADDON, Z = ...

BINDING_HEADER_ZCOMMAND = "ZCommand"
_G["BINDING_NAME_CLICK ZCommandToggle:LeftButton"] = "Open / close ZCommand"

Z.CMD_PARTY = ".bot manageparty"
Z.CMD_BOT = ".bot manageselectedbot"
Z.CMD_ADD = ".bot addRoleBotsToGroup"
Z.CMD_ATTACK = ".bot control attack"

Z.states = {}	-- [bot name] = { aggressive = true/false, follow = , flee = }
Z.queue = {}

local ANSWER_TIME = 4		-- how long to wait for a window of the server
local LAST_TIME = 1.2		-- after the last click the server may not answer at all

function Z:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffZCommand:|r " .. msg)
end

local function Clean(text)
	text = tostring(text or "")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
	return strtrim(text)
end

-- The texts of the options in the open gossip window
function Z:ReadOptions()
	local list = {}
	local t = { GetGossipOptions() }
	for i = 1, #t, 2 do
		list[#list + 1] = Clean(t[i])
	end
	return list
end

function Z:FindOption(options, label)
	label = strlower(label)
	for i, text in ipairs(options) do
		if strlower(text) == label then
			return i
		end
	end
end

-- "Aggressive (on)" -> "aggressive", true
function Z:ParseState(text)
	local name, state = strlower(text):match("^(%a+)%s*%((o%a+)%)$")
	if name and (state == "on" or state == "off") then
		return name, state == "on"
	end
end

-- "PvP Gear off" -> false
function Z:ParseGear(text)
	local state = strlower(text):match("^pvp gear%s*%(?(o%a+)%)?$")
	if state == "on" or state == "off" then
		return state == "on"
	end
end

function Z:LearnFrom(options, job)
	for _, text in ipairs(options) do
		local gear = self:ParseGear(text)
		if gear ~= nil then
			self.pvpGear = gear
		end
		if job.bot then
			local name, on = self:ParseState(text)
			if name then
				self.states[job.bot] = self.states[job.bot] or {}
				self.states[job.bot][name] = on
			end
		end
	end
end

---------------------------------------------------------------------------
-- Jobs
-- cmd:    the server command
-- path:   what to click, in order: texts, or functions (options) -> index, or nil = nothing to click
-- bot:    name of the bot, if the command needs it as the target
-- done:   function (options of the last window)
-- fail:   function (error), instead of the message
-- silent: no message if it fails

local runner = CreateFrame("Frame")
Z.runner = runner

local function HideGossip(hide)
	if hide then
		GossipFrame:UnregisterEvent("GOSSIP_SHOW")
		GossipFrame:UnregisterEvent("GOSSIP_CLOSED")
	else
		GossipFrame:RegisterEvent("GOSSIP_SHOW")
		GossipFrame:RegisterEvent("GOSSIP_CLOSED")
	end
end

function Z:Run(job)
	for _, other in ipairs(self.queue) do
		if job.key and other.key == job.key then
			return	-- double click
		end
	end
	job.startAt = GetTime() + (job.bot and 0.15 or 0)	-- let the new target reach the server
	tinsert(self.queue, job)
	runner:Show()
end

local function Finish(job, err)
	runner:UnregisterEvent("GOSSIP_SHOW")
	runner:UnregisterEvent("GOSSIP_CLOSED")
	Z.job = nil
	CloseGossip()
	HideGossip(false)
	if err then
		if job.fail then
			job.fail(err)
		elseif not job.silent then
			Z:Print(err)
		end
	elseif job.done then
		job.done(job.options)
	end
	if Z.Refresh then
		Z:Refresh()
	end
end

local function Start(job)
	if GossipFrame:IsShown() then
		local err = "Close the open conversation window first."
		if job.fail then
			job.fail(err)
		elseif not job.silent then
			Z:Print(err)
		end
		return
	end
	if job.bot and UnitName("target") ~= job.bot then
		Z:Print("The target changed, nothing was sent. " .. job.bot .. " has to be your target.")
		return
	end
	Z.job = job
	job.step = 1
	job.deadline = GetTime() + ANSWER_TIME
	HideGossip(true)
	runner:RegisterEvent("GOSSIP_SHOW")
	runner:RegisterEvent("GOSSIP_CLOSED")
	SendChatMessage(job.cmd, "SAY")
end

runner:Hide()
runner:SetScript("OnUpdate", function()
	local now = GetTime()
	local job = Z.job
	if job then
		if now >= job.deadline then
			if job.step > #job.path and job.clicked then
				Finish(job)
			else
				Finish(job, "No answer from the server to " .. job.cmd)
			end
		end
	elseif Z.queue[1] then
		if now >= Z.queue[1].startAt then
			Start(tremove(Z.queue, 1))
		end
	else
		runner:Hide()
	end
end)

runner:SetScript("OnEvent", function(_, event)
	local job = Z.job
	if not job then
		return
	end
	if event == "GOSSIP_CLOSED" then
		if job.step > #job.path and job.clicked then
			job.deadline = min(job.deadline, GetTime() + 0.3)
		end
		return
	end
	local options = Z:ReadOptions()
	job.options = options
	Z:LearnFrom(options, job)
	local want = job.path[job.step]
	if not want then
		Finish(job)
		return
	end
	local index
	if type(want) == "function" then
		index = want(options)
		if not index then	-- already as wanted
			Finish(job)
			return
		end
	else
		index = Z:FindOption(options, want)
	end
	if not index or index < 1 then
		Finish(job, "The server's menu has no \"" .. tostring(type(want) == "string" and want or job.what) .. "\" option (" .. job.cmd .. ").")
		return
	end
	job.step = job.step + 1
	job.clicked = true
	job.deadline = GetTime() + (job.step > #job.path and LAST_TIME or ANSWER_TIME)
	SelectGossipOption(index)
end)

---------------------------------------------------------------------------
-- What the buttons do

function Z:NeedEnemy()
	if UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target") then
		return true
	end
	self:Print("Target an enemy first.")
end

function Z:Attack()
	if self:NeedEnemy() then
		SendChatMessage(self.CMD_ATTACK, "SAY")
	end
end

function Z:Pull()
	if self:NeedEnemy() then
		self:Run({ key = "pull", cmd = self.CMD_PARTY, path = { "Pull" } })
	end
end

-- For the whole party: what = "Follow", "Flee" or "Aggressive"
function Z:PartySet(what, on)
	self:Run({
		key = what, cmd = self.CMD_PARTY, path = { what .. (on and " on" or " off") },
		done = function()
			for i = 1, 4 do
				local name = UnitName("party" .. i)
				if name then
					self.states[name] = self.states[name] or {}
					self.states[name][strlower(what)] = on
				end
			end
		end,
	})
end

function Z:ReadBot(name)
	self:Run({ key = "bot" .. name, bot = name, cmd = self.CMD_BOT, path = {} })
end

-- One bot. The first click only reads the states, so nothing is switched blindly.
function Z:BotToggle(name, what)
	local key = strlower(what)
	local now = self.states[name] and self.states[name][key]
	if now == nil then
		self:ReadBot(name)
		return
	end
	local want = not now
	self:Run({
		key = "bot" .. name, bot = name, cmd = self.CMD_BOT, what = what,
		path = { function(options)
			for i, text in ipairs(options) do
				local n, on = self:ParseState(text)
				if n == key then
					return on ~= want and i or nil
				end
			end
			return -1
		end },
		done = function()
			self.states[name] = self.states[name] or {}
			self.states[name][key] = want
		end,
	})
end

-- The server's own window for the bot, visible
function Z:BotMenu(name)
	if UnitName("target") == name then
		SendChatMessage(self.CMD_BOT, "SAY")
	end
end

function Z:Add(role)
	self:Run({ cmd = self.CMD_ADD, path = { "Add " .. role } })
end

function Z:AddSpec(role, spec)
	self:Run({ cmd = self.CMD_ADD, path = { role .. " by spec", spec } })
end

Z.specs = {}
function Z:GetSpecs(role, func)
	if self.specs[role] then
		func(self.specs[role])
		return
	end
	self:Run({
		key = "specs" .. role, cmd = self.CMD_ADD, path = { role .. " by spec", function() return nil end },
		done = function(options)
			local list = {}
			for _, text in ipairs(options or {}) do
				if strlower(text) ~= "back" then
					list[#list + 1] = text
				end
			end
			if #list > 0 then
				self.specs[role] = list
				func(list)
			end
		end,
	})
end

function Z:ReadGear(silent)
	self:Run({ key = "gear", cmd = self.CMD_ADD, path = {}, silent = silent })
end

function Z:ToggleGear()
	if self.pvpGear == nil then
		self:ReadGear()
		return
	end
	local want = not self.pvpGear
	self:Run({
		key = "gear", cmd = self.CMD_ADD, what = "PvP Gear",
		path = { function(options)
			for i, text in ipairs(options) do
				local on = self:ParseGear(text)
				if on ~= nil then
					return on ~= want and i or nil
				end
			end
			return -1
		end },
		done = function()
			self.pvpGear = want
		end,
	})
end

local function FullName(unit)
	local name, realm = UnitName(unit)
	if name and realm and realm ~= "" then
		name = name .. "-" .. realm
	end
	return name
end

StaticPopupDialogs["ZCOMMAND_REMOVE"] = {
	text = "Remove %s from the party?",
	button1 = YES,
	button2 = NO,
	OnAccept = function(self, name)
		if Z:Alt(name) then
			Z:SendHome(name:match("^[^%-]+"))	-- it would stay in the world without a party
		else
			UninviteUnit(name)
		end
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	preferredIndex = 3,
}

function Z:Remove(unit)
	if not UnitIsGroupLeader("player") then
		self:Print("Only the party leader can remove someone.")
		return
	end
	local name = FullName(unit)
	if name then
		StaticPopup_Show("ZCOMMAND_REMOVE", name, nil, name)
	end
end

---------------------------------------------------------------------------
-- The bots say it when a setting of theirs changes, whoever changed it
local SAID = {
	["following"] = { "follow", true }, ["stop following"] = { "follow", false },
	["aggressive"] = { "aggressive", true }, ["not aggressive"] = { "aggressive", false },
	["flee on"] = { "flee", true }, ["flee off"] = { "flee", false },	-- one bot
	["fleeing"] = { "flee", true }, ["stop fleeing"] = { "flee", false },	-- the whole party
}

function Z:Heard(msg, sender)
	local said = SAID[strlower(strtrim(msg or ""))]
	if not said then
		return
	end
	sender = (sender or ""):match("^[^%-]+")
	for i = 1, 4 do
		if sender and UnitName("party" .. i) == sender then
			self.states[sender] = self.states[sender] or {}
			self.states[sender][said[1]] = said[2]
			return true
		end
	end
end

-- Your characters, collected as you log in with them; the Alts tab is built on this
function Z:RememberMe(login)
	if (UnitXPMax("player") or 0) == 0 and UnitLevel("player") < 90 then
		return	-- the game does not know it now (at logout it says 0)
	end
	local realm = GetRealmName()
	self.db.chars = self.db.chars or {}
	self.db.chars[realm] = self.db.chars[realm] or {}
	local _, class = UnitClass("player")
	local name = UnitName("player")
	local old = self.db.chars[realm][name]
	local now = {
		class = class, faction = UnitFactionGroup("player"),
		level = UnitLevel("player"), xp = UnitXP("player"), xpMax = UnitXPMax("player"),
		away = old and old.away,
	}
	-- did it get experience while it was not played by hand, as a bot?
	if login and old and (old.xpMax or 0) > 0 and (old.level ~= now.level or old.xp ~= now.xp) then
		now.away = { fromLevel = old.level, fromXP = old.xp, toLevel = now.level, toXP = now.xp, when = date("%Y-%m-%d %H:%M") }
	end
	self.db.chars[realm][name] = now
	return true
end

---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, name, sender)
	if event == "CHAT_MSG_SAY" then
		if Z:Heard(name, sender) then
			Z:Refresh()
		end
		return
	end
	if event == "ADDON_LOADED" then
		if name ~= ADDON then
			return
		end
		self:UnregisterEvent("ADDON_LOADED")
		ZCommandDB = ZCommandDB or {}
		Z.db = ZCommandDB
		Z.db.angle = Z.db.angle or 200
		Z:CreateWindow()
		Z:CreateAltPanel()
		Z:CreateMinimapButton()
		self:RegisterEvent("GROUP_ROSTER_UPDATE")
		self:RegisterEvent("CHAT_MSG_SAY")
		self:RegisterEvent("UNIT_NAME_UPDATE")
		self:RegisterEvent("PLAYER_ENTERING_WORLD")
		self:RegisterEvent("PLAYER_LOGOUT")
		self:RegisterEvent("PLAYER_XP_UPDATE")
		return
	end
	if event == "PLAYER_ENTERING_WORLD" then
		Z.remembered = Z:RememberMe(not Z.remembered) or Z.remembered
	elseif event == "PLAYER_LOGOUT" or event == "PLAYER_XP_UPDATE" then
		Z:RememberMe()
		return
	elseif event == "GROUP_ROSTER_UPDATE" then
		-- who left loses its states: when it comes back, it starts again
		local here = {}
		for i = 1, 4 do
			local n = UnitName("party" .. i)
			if n then
				here[n] = true
			end
		end
		for n in pairs(Z.states) do
			if not here[n] then
				Z.states[n] = nil
			end
		end
	end
	Z:Refresh()
end)

function Z:Toggle()
	if InCombatLockdown() then
		self:Print("In combat the window can be opened only with a key: Key Bindings, ZCommand. You can also leave it open.")
	elseif self.win:IsShown() then
		self.win:Hide()
	else
		self.win:Show()
	end
end

SLASH_ZCOMMAND1 = "/zc"
SLASH_ZCOMMAND2 = "/zcommand"
SlashCmdList["ZCOMMAND"] = function(msg)
	msg = strlower(strtrim(msg or ""))
	if msg == "dev run" then
		Z.dev:StartTasks()
		return
	end
	if msg == "dev" then
		Z.dev:Open()
		return
	end
	if msg == "reset" and not InCombatLockdown() then
		Z.db.pos = nil
		Z.db.angle = 200
		Z:PlaceWindow()
		Z:PlaceMinimapButton()
		Z.win:Show()
		return
	end
	Z:Toggle()
end
