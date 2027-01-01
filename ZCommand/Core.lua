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
			local symbol = strlower(text):match("^symbol: (%a+)%s*%(active%)$")
			if symbol then
				self.states[job.bot] = self.states[job.bot] or {}
				self.states[job.bot].symbol = symbol ~= "none" and symbol or nil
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
	if job.bot and not job.sent and UnitName("target") ~= job.bot then
		Z:Print("The target changed, nothing was sent. " .. job.bot .. " has to be your target.")
		return
	end
	Z.job = job
	job.step = 1
	job.deadline = GetTime() + ANSWER_TIME
	HideGossip(true)
	runner:RegisterEvent("GOSSIP_SHOW")
	runner:RegisterEvent("GOSSIP_CLOSED")
	if not job.sent then
		SendChatMessage(job.cmd, "SAY")
	end
end

-- a job whose command was sent already
function Z:RunSent(job)
	if self.job then
		self:Print("Busy, click again in a second.")
		return
	end
	job.sent = true
	Start(job)
	runner:Show()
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

-- The server lets only the tank pull, the others wait for it. So there has to be one with the
-- tank role (you can set it for your own characters: right click on the portrait), alive and online.
function Z:HasTank()
	for i = 0, 4 do
		local unit = i == 0 and "player" or "party" .. i
		if GetNumGroupMembers() > 0 and UnitExists(unit) and UnitGroupRolesAssigned(unit) == "TANK"
			and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit) then
			return true
		end
	end
	return false
end

function Z:Pull()
	if not self:HasTank() then
		self:Print("There is no living tank in your party, so nobody would pull. A role can be set with a right click on the portrait.")
	elseif self:NeedEnemy() then
		self:Run({ key = "pull", cmd = self.CMD_PARTY, path = { "Pull" } })
	end
end

-- For the whole party: what = "Follow", "Flee" or "Aggressive"
-- auto: not asked by the player
function Z:PartySet(what, on, auto)
	if not auto then
		for i = #self.queue, 1, -1 do
			if self.queue[i].auto and self.queue[i].key == what then
				tremove(self.queue, i)
			end
		end
	end
	if what == "Follow" and not auto then
		self:FollowSettled()
	end
	self:Run({
		auto = auto, silent = auto, key = what, cmd = self.CMD_PARTY, path = { what .. (on and " on" or " off") },
		done = function()
			for i = 1, 4 do
				local name = UnitName("party" .. i)
				-- one that has just come may not have got it
				if name and not (auto and self:JustCame(name)) then
					self.states[name] = self.states[name] or {}
					self.states[name][strlower(what)] = on
				end
			end
		end,
	})
end

-- true: every member has it on, false: nobody, nil: some of them. Second value: is anyone there
function Z:PartyState(what)
	local on, off
	for i = 1, 4 do
		local name = UnitName("party" .. i)
		if name then
			if self.states[name] and self.states[name][strlower(what)] then
				on = true
			else
				off = true
			end
		end
	end
	if on and off then
		return nil, true
	end
	return on or false, on or off or false
end

-- These make no sense together: turning on one turns off the other
local EXCLUDES = { Aggressive = "Flee", Flee = "Aggressive" }

function Z:PartyToggle(what)
	local now, any = self:PartyState(what)
	if not any then
		self:Print("Nobody is in your party.")
		return
	end
	local other = not now and EXCLUDES[what]
	if other and self:PartyState(other) ~= false then
		self:PartySet(other, false)
	end
	self:PartySet(what, not now)
end

-- A new bot starts like this. The server can set it without a target only for the whole party,
-- so if the others have something else, the new one gets the same as they have. Follow is always
-- turned on, and again until the new one says "following": one that has just come may miss it.
local DEFAULTS = { { "Follow", true }, { "Aggressive", false }, { "Flee", false } }
local tries = {}
local came = {}		-- [name] = { at, sent }: new, and has not said yet that it follows
local READY, AGAIN, MAX = 3, 6, 3
local later = CreateFrame("Frame")
later:Hide()

function Z:JustCame(name)
	return came[name] and GetTime() - came[name].at < READY - 0.5
end

function Z:FollowSettled(name)
	if name then
		came[name] = nil
	else
		wipe(came)
	end
end

local function Unset(what)
	if what == "Follow" then
		for i = 1, 4 do
			local c = came[UnitName("party" .. i) or ""]
			if c and c.sent < MAX then
				return true, true
			end
		end
		return false
	end
	local new, value, mixed
	for i = 1, 4 do
		local name = UnitName("party" .. i)
		if name and name ~= UNKNOWN then
			local on = Z.states[name] and Z.states[name][strlower(what)]
			if on == nil then
				new = new or (tries[name] or 0) < 3
			elseif value == nil then
				value = on
			elseif value ~= on then
				mixed = true
			end
		end
	end
	return new and not mixed, value
end

function Z:CheckNew()
	for i = 1, 4 do
		local name = UnitName("party" .. i)
		if name and name ~= UNKNOWN and not tries[name] then
			tries[name] = 0
			if not (self.states[name] and self.states[name].follow ~= nil) then
				came[name] = { at = GetTime(), sent = 0 }
				if later:IsShown() then
					later.at = max(later.at, GetTime() + READY)
				end
			end
		end
	end
	for _, d in ipairs(DEFAULTS) do
		if Unset(d[1]) then
			if not later:IsShown() then
				later.at = GetTime() + READY	-- several may come together
				later:Show()
			end
			return
		end
	end
end

later:SetScript("OnUpdate", function(self)
	if GetTime() < self.at or Z.job or Z.queue[1] or GossipFrame:IsShown() then
		return
	end
	self:Hide()
	if not UnitIsGroupLeader("player") then
		return
	end
	local sent
	for _, d in ipairs(DEFAULTS) do
		local new, value = Unset(d[1])
		if new then
			sent = true
			if value == nil then
				value = d[2]
			end
			Z:PartySet(d[1], value, true)
		end
	end
	if sent then
		for i = 1, 4 do
			local name = UnitName("party" .. i)
			if name and not Z:JustCame(name) then
				tries[name] = (tries[name] or 0) + 1
				if came[name] then
					came[name].sent = came[name].sent + 1
				end
			end
		end
		self.at = GetTime() + AGAIN		-- once more, if the server did not answer
		self:Show()
	end
end)

-- The states are kept over a /reload
function Z:SaveStates()
	self.db.states = { who = GetRealmName() .. UnitName("player"), at = time(), list = self.states }
end

function Z:LoadStates()
	local s = self.db.states
	if s and s.who == GetRealmName() .. UnitName("player") and time() - s.at < 300 then
		self.states = s.list
	end
	self.db.states = nil
end

function Z:ReadBot(name)
	self:Run({ key = "bot" .. name, bot = name, cmd = self.CMD_BOT, path = {} })
end

-- One bot. Not known yet is shown as off, so then the click turns it on.
function Z:BotToggle(name, what)
	local now = self.states[name] and self.states[name][strlower(what)]
	local other = not now and EXCLUDES[what]
	if other and self.states[name] and self.states[name][strlower(other)] then
		self:BotSet(name, other, false)
	end
	self:BotSet(name, what, not now)
end

function Z:BotSet(name, what, want)
	local key = strlower(what)
	if what == "Follow" then
		self:FollowSettled(name)
	end
	self:Run({
		key = "bot" .. name .. what, bot = name, cmd = self.CMD_BOT, what = what,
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

-- The raid mark a bot goes for (Marks.lua). The menu was asked for already, by a secure macro.
function Z:SetSymbol(name, symbol)
	self:RunSent({
		bot = name, cmd = self.CMD_BOT, what = "Symbol: " .. symbol,
		path = { "Set attack target", function(options)
			if self:FindOption(options, "Symbol: " .. symbol .. " (active)") then
				return nil
			end
			return self:FindOption(options, "Symbol: " .. symbol) or -1
		end },
		done = function()
			self.states[name] = self.states[name] or {}
			self.states[name].symbol = symbol ~= "none" and symbol or nil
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
			if said[1] == "follow" and said[2] then
				self:FollowSettled(sender)
			end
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
		Z:LoadStates()
		Z:CreateWindow()
		Z:CreateMinimapButton()
		self:RegisterEvent("GROUP_ROSTER_UPDATE")
		self:RegisterEvent("CHAT_MSG_SAY")
		self:RegisterEvent("UNIT_NAME_UPDATE")
		self:RegisterEvent("PLAYER_ROLES_ASSIGNED")
		self:RegisterEvent("UNIT_HEALTH")
		self:RegisterEvent("UNIT_CONNECTION")
		self:RegisterEvent("PLAYER_ENTERING_WORLD")
		self:RegisterEvent("PLAYER_LOGOUT")
		self:RegisterEvent("PLAYER_XP_UPDATE")
		return
	end
	if event == "UNIT_HEALTH" or event == "UNIT_CONNECTION" then
		-- the tank died or came back: only the Pull button changes
		if Z:HasTank() ~= Z.tankThere then
			Z:Refresh()
		end
		return
	end
	if event == "PLAYER_ENTERING_WORLD" then
		Z.remembered = Z:RememberMe(not Z.remembered) or Z.remembered
	elseif event == "PLAYER_LOGOUT" or event == "PLAYER_XP_UPDATE" then
		Z:RememberMe()
		if event == "PLAYER_LOGOUT" then
			Z:SaveStates()
		end
		return
	elseif event == "GROUP_ROSTER_UPDATE" then
		-- who left loses its states: when it comes back, it starts again
		local here, count = {}, 0
		for i = 1, 4 do
			local n = UnitName("party" .. i)
			if n and n ~= UNKNOWN then
				here[n] = true
				count = count + 1
			end
		end
		if count >= min(GetNumGroupMembers() - 1, 4) then	-- after a loading screen the names may come later
			for _, t in ipairs({ Z.states, tries, came }) do
				for n in pairs(t) do
					if not here[n] then
						t[n] = nil
					end
				end
			end
		end
		Z:CheckNew()
	elseif event == "UNIT_NAME_UPDATE" then
		Z:CheckNew()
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
