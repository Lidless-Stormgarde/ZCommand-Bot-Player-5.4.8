-- ZCommand: the window
local ADDON, Z = ...

local WIDTH = 397
-- the window is one tab at a time; Command is the one to leave open
local TABS = { "Summon", "Command", "Trade", "Player", "Help" }
local COMMAND = 2
Z.pages = {}
local STATES = { "Aggressive", "Follow", "Flee" }
local HINT = {
	Aggressive = "Attacks nearby enemies on its own.",
	Follow = "Follows the party leader.",
	Flee = "The server's Flee setting.",
}

local function Tooltip(self)
	if not self.tip then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local lines = type(self.tip) == "function" and self.tip(self) or self.tip
	GameTooltip:AddLine(lines[1], 1, 1, 1)
	for i = 2, #lines do
		GameTooltip:AddLine(lines[i], 1, 0.82, 0, true)
	end
	GameTooltip:Show()
end

-- A flat button; template: a secure one if it has to set the target
local function MakeButton(parent, text, w, h, template, name)
	local b = CreateFrame("Button", name, parent, template)
	b:SetWidth(w)
	b:SetHeight(h or 20)
	b.edge = b:CreateTexture(nil, "BACKGROUND")
	b.edge:SetAllPoints()
	b.edge:SetTexture(0, 0, 0, 0.9)
	b.bg = b:CreateTexture(nil, "BORDER")
	b.bg:SetPoint("TOPLEFT", 1, -1)
	b.bg:SetPoint("BOTTOMRIGHT", -1, 1)
	b.bg:SetTexture(0.22, 0.22, 0.25, 1)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints(b.bg)
	hl:SetTexture(1, 1, 1, 0.15)
	b.label = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	b.label:SetPoint("CENTER")
	b.label:SetText(text)
	b:SetScript("OnEnter", Tooltip)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	return b
end

Z.MakeButton = MakeButton
Z.Tooltip = Tooltip

local function Title(parent, text, x, y)
	local f = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	f:SetPoint("TOPLEFT", x, y)
	f:SetText(text)
	return f
end

---------------------------------------------------------------------------
-- Spec list

local function ClassOf(label)
	local low = strlower(label)
	for token, name in pairs(LOCALIZED_CLASS_NAMES_MALE) do
		name = strlower(name)
		if low:sub(1, #name + 1) == name .. " " then
			return token, strtrim(label:sub(#name + 2))
		end
	end
end

-- death knight red and shaman blue are hard to read on the dark background
local function Light(color)
	return 0.35 + color.r * 0.65, 0.35 + color.g * 0.65, 0.35 + color.b * 0.65
end

Z.Light = Light

local function SpecIcon(token, spec)
	for classID = 1, GetNumClasses() do
		local _, t = GetClassInfo(classID)
		if t == token then
			for i = 1, GetNumSpecializationsForClassID(classID) do
				local _, name, _, icon = GetSpecializationInfoForClassID(classID, i)
				if name and strlower(name) == strlower(spec) then
					return icon
				end
			end
		end
	end
end

function Z:ShowSpecs(anchor, role, list)
	local m = self.menu
	if not m then
		m = CreateFrame("Frame", nil, UIParent)
		m:SetFrameStrata("DIALOG")
		m:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		m:SetBackdropColor(0.08, 0.08, 0.1, 0.97)
		m:SetBackdropBorderColor(0, 0, 0, 1)
		m:EnableMouse(true)
		m.buttons = {}
		m:SetScript("OnUpdate", function(self, elapsed)
			if self:IsMouseOver(8, -8, -8, 8) then
				self.away = 0
			else
				self.away = self.away + elapsed
				if self.away > 2 then
					self:Hide()
				end
			end
		end)
		self.menu = m
	end
	m.away = 0
	-- same classes together; a long list goes into two columns
	local sorted = {}
	for i, label in ipairs(list) do
		sorted[i] = label
	end
	sort(sorted)
	list = sorted
	local perColumn = #list > 12 and ceil(#list / 2) or #list
	for i, label in ipairs(list) do
		local b = m.buttons[i]
		if not b then
			b = MakeButton(m, "", 160, 20)
			b.icon = b:CreateTexture(nil, "ARTWORK")
			b.icon:SetPoint("LEFT", 2, 0)
			b.icon:SetWidth(16)
			b.icon:SetHeight(16)
			b.label:ClearAllPoints()
			b.label:SetPoint("LEFT", 22, 0)
			b:SetScript("OnClick", function(self)
				m:Hide()
				Z:AddSpec(self.role, self.spec)
			end)
			m.buttons[i] = b
		end
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 4 + floor((i - 1) / perColumn) * 162, -4 - ((i - 1) % perColumn) * 21)
		b.role, b.spec = role, label
		b.label:SetText(label)
		local token, spec = ClassOf(label)
		local color = token and RAID_CLASS_COLORS[token]
		if color then
			b.label:SetTextColor(Light(color))
			b.icon:SetTexture(SpecIcon(token, spec))
		else
			b.label:SetTextColor(1, 1, 1)
			b.icon:SetTexture(nil)
		end
		b:Show()
	end
	for i = #list + 1, #m.buttons do
		m.buttons[i]:Hide()
	end
	m:SetWidth(#list > perColumn and 330 or 168)
	m:SetHeight(perColumn * 21 + 7)
	m:ClearAllPoints()
	m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
	m:Show()
end

---------------------------------------------------------------------------
-- Calling the bots back from a fight: .combatstop works on the target, so a macro
-- targets the bot, says it, and gives the target back.

local function BackMacro(unit)
	return "/target " .. unit .. "\n/s .combatstop\n/targetlasttarget"
end

-- There is no command for the whole party. One hidden button for each member, and the macro of the
-- visible one presses those that are there: the party can change in combat, a macro can not.
_G["BINDING_NAME_CLICK ZCommandBack:LeftButton"] = "Call every bot back from the fight"
local function CreateBackButton(page)
	local text = {}
	for i = 1, 4 do
		local one = CreateFrame("Button", "ZCommandBack" .. i, page, "SecureActionButtonTemplate")
		one:SetAttribute("type", "macro")
		one:SetAttribute("macrotext", BackMacro("party" .. i))
		text[i] = "/click [@party" .. i .. ",help,nodead] ZCommandBack" .. i
	end
	local b = MakeButton(page, "Call back", 64, 22, "SecureActionButtonTemplate", "ZCommandBack")
	b:RegisterForClicks("LeftButtonUp")
	b:SetAttribute("type1", "macro")
	b:SetAttribute("macrotext1", table.concat(text, "\n"))
	b.tip = function()
		local t = { "Call back", "Calls every bot back from the fight. Walk away from the enemy too, sometimes it works only from farther." }
		if not Z:PartyState("Follow") then
			t[#t + 1] = "Turn on Follow, so they come after you."
		end
		if Z:PartyState("Aggressive") ~= false then
			t[#t + 1] = "Turn off Aggressive, or they may attack again on their own."
		end
		return t
	end
	return b
end

---------------------------------------------------------------------------
-- One party member

local function CreateRow(win, i)
	local unit = "party" .. i
	-- the row itself: click = target
	local row = CreateFrame("Button", "ZCommandRow" .. i, win, "SecureUnitButtonTemplate")
	row.unit = unit
	row:SetWidth(WIDTH - 16)
	row:SetHeight(24)
	row:SetPoint("TOPLEFT", 8, -136 - (i - 1) * 26)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetAttribute("unit", unit)
	row:SetAttribute("type1", "target")
	row:SetAttribute("type2", "macro")
	row:SetAttribute("macrotext2", BackMacro(unit))
	local bg = row:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetTexture(1, 1, 1, 0.05)
	row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.role = row:CreateTexture(nil, "ARTWORK")
	row.role:SetPoint("LEFT", 2, 0)
	row.role:SetWidth(15)
	row.role:SetHeight(15)
	row.role:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
	row.name:SetPoint("LEFT", 19, 0)
	row.name:SetWidth(142)
	row.name:SetHeight(12)
	row.name:SetJustifyH("LEFT")
	row.tip = { "Left click: target", "If it is a bot, its settings are read too.", "Right click: call this bot back from the fight. Your target does not change." }
	row:SetScript("OnEnter", Tooltip)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	row:SetScript("PostClick", function(_, button)
		if button == "RightButton" then
			return
		end
		local name = UnitName(unit)
		if name and UnitIsUnit("target", unit) then
			Z:ReadBot(name)
		end
	end)

	row.states = {}
	for n, what in ipairs(STATES) do
		local b = MakeButton(row, what == "Aggressive" and "Aggro" or what, 44, 18, "SecureActionButtonTemplate")
		b:SetPoint("LEFT", 163 + (n - 1) * 46, 0)
		b:RegisterForClicks("LeftButtonUp")
		b:SetAttribute("type1", "target")
		b:SetAttribute("unit", unit)
		b.what = what
		b.tip = function(self)
			local name = UnitName(unit) or ""
			local on = Z.states[name] and Z.states[name][strlower(what)]
			if on == nil then
				return { what .. ": not known yet", HINT[what], "Click: turn it on. This targets the bot." }
			end
			return { what .. ": " .. (on and "on" or "off"), HINT[what], "Click: turn it " .. (on and "off" or "on") .. ". This targets the bot." }
		end
		b:SetScript("PostClick", function()
			local name = UnitName(unit)
			if name and UnitIsUnit("target", unit) then
				Z:BotToggle(name, what)
			end
		end)
		row.states[what] = b
	end

	row.group = Z:CreateGroupButton(row, unit)
	row.group:SetPoint("LEFT", 302, 0)

	local more = MakeButton(row, "...", 24, 18, "SecureActionButtonTemplate")
	more:SetPoint("LEFT", 327, 0)
	more:RegisterForClicks("LeftButtonUp")
	more:SetAttribute("type1", "target")
	more:SetAttribute("unit", unit)
	more.tip = { "More...", "Opens the server's window for this bot: talents, attack target, crowd control target.", "This targets the bot." }
	more:SetScript("PostClick", function()
		local name = UnitName(unit)
		if name and UnitIsUnit("target", unit) then
			Z:BotMenu(name)
		end
	end)

	local x = MakeButton(row, "X", 24, 18)
	x:SetPoint("LEFT", 354, 0)
	x.label:SetTextColor(1, 0.3, 0.3)
	x.tip = { "Remove from the party", "Asks before it does it." }
	x:SetScript("OnClick", function()
		Z:Remove(unit)
	end)

	RegisterUnitWatch(row)	-- shows and hides the row, in combat too
	return row
end

---------------------------------------------------------------------------

function Z:PlaceWindow()
	local p = self.db.pos
	self.win:ClearAllPoints()
	if p then
		self.win:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		self.win:SetPoint("LEFT", UIParent, "LEFT", 380, 60)	-- beside the game's own windows, not under them
	end
end

-- Held by its top left corner: the height changes with the tabs and the party
function Z:AnchorWindow()
	local win = self.win
	local x, y = win:GetLeft(), win:GetTop()
	if x and y and not InCombatLockdown() then
		win:ClearAllPoints()
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
		self.db.pos = { "TOPLEFT", "BOTTOMLEFT", x, y }
	end
end

function Z:SetPageHeight(name, h)
	local page = self.pages[name]
	if InCombatLockdown() or page:GetAttribute("h") == h then
		return
	end
	page:SetAttribute("h", h)
	if page:IsShown() then
		self.win:SetHeight(h)
	end
end

function Z:CreateTabs()
	local win = self.win
	for i, name in ipairs(TABS) do
		local page = CreateFrame("Frame", nil, win, "SecureHandlerBaseTemplate")
		page:SetAllPoints(win)
		page:SetAttribute("h", 200)
		page:Hide()
		self.pages[i] = page
		self.pages[name] = page
	end
	self.tabs = {}
	for i, name in ipairs(TABS) do
		-- secure, so the tabs work in combat too
		local tab = MakeButton(win, name, 68, 20, "SecureHandlerClickTemplate")
		tab:SetPoint("TOPLEFT", 8 + (i - 1) * 70, -5)
		SecureHandlerSetFrameRef(tab, "win", win)
		for n in ipairs(TABS) do
			SecureHandlerSetFrameRef(tab, "page" .. n, self.pages[n])
		end
		tab:SetAttribute("tab", i)
		tab:SetAttribute("_onclick", [[
			local mine = self:GetAttribute("tab")
			for i = 1, 5 do
				local page = self:GetFrameRef("page" .. i)
				if i == mine then
					page:Show()
					self:GetFrameRef("win"):SetHeight(page:GetAttribute("h"))
				else
					page:Hide()
				end
			end
		]])
		self.tabs[i] = tab
		self.pages[i]:SetScript("OnShow", function()
			Z.db.page = i
			for n, t in ipairs(Z.tabs) do
				local on = n == i
				t.bg:SetTexture(on and 0.12 or 0.22, on and 0.3 or 0.22, on and 0.45 or 0.25, 1)
			end
			if Z.menu then
				Z.menu:Hide()
			end
			Z:Refresh()
		end)
	end
end

function Z:CreateWindow()
	-- a secure frame, so the key binding can open and close it in combat
	local win = CreateFrame("Frame", "ZCommandFrame", UIParent, "SecureHandlerBaseTemplate")
	self.win = win
	win:Hide()
	win:SetWidth(WIDTH)
	win:SetHeight(200)
	win:SetFrameStrata("MEDIUM")
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", function(f)
		if not InCombatLockdown() then
			f:StartMoving()
			f.moving = true
		end
	end)
	local function Stop(f)
		if f.moving and not InCombatLockdown() then
			f.moving = nil
			f:StopMovingOrSizing()
			Z:AnchorWindow()
		end
	end
	win:SetScript("OnDragStop", Stop)
	-- combat starts while it is being dragged: let it go before the frame gets locked
	win:RegisterEvent("PLAYER_REGEN_DISABLED")
	win:SetScript("OnEvent", Stop)
	win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	win:SetBackdropColor(0.08, 0.08, 0.1, 0.92)
	win:SetBackdropBorderColor(0, 0, 0, 1)
	self:PlaceWindow()

	local close = CreateFrame("Button", nil, win, "SecureHandlerClickTemplate")
	close:SetWidth(24)
	close:SetHeight(24)
	close:SetPoint("TOPRIGHT", -2, -2)
	close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
	close:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
	close:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
	SecureHandlerSetFrameRef(close, "win", win)
	close:SetAttribute("_onclick", [[ self:GetFrameRef("win"):Hide() ]])

	self:CreateTabs()

	-- Summon: adding bots, and below that the player's other characters (Alts.lua)
	local page = self.pages.Summon
	Title(page, "Add a bot", 8, -32)
	self.addButtons = {}
	for i, role in ipairs({ "Tank", "DPS", "Healer" }) do
		local b = MakeButton(page, "+ " .. role, 96, 22)
		b:SetPoint("TOPLEFT", 8 + (i - 1) * 100, -46)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b.tip = { "Add a " .. role .. " bot", "Left click: any class.", "Right click: choose the class and the spec." }
		b:SetScript("OnClick", function(f, button)
			if button == "RightButton" then
				if Z.menu and Z.menu:IsShown() and Z.menu.anchor == f then
					Z.menu:Hide()
					return
				end
				Z:GetSpecs(role, function(list)
					Z:ShowSpecs(f, role, list)
					Z.menu.anchor = f
				end)
			else
				Z:Add(role)
			end
		end)
		self.addButtons[role] = b
	end
	local gear = MakeButton(page, "Gear: ?", 80, 22)
	gear:SetPoint("TOPLEFT", 309, -46)
	gear.tip = function()
		return { "Gear of the bots you add", "Now: " .. (Z.pvpGear == nil and "not known yet" or Z.pvpGear and "PvP" or "PvE") .. ".", "Click: change between PvE and PvP." }
	end
	gear:SetScript("OnClick", function()
		Z:ToggleGear()
	end)
	self.gearButton = gear

	-- Command: the whole party, the members, and their spells (Side.lua)
	page = self.pages.Command
	Title(page, "Everyone", 8, -32)
	local attack = MakeButton(page, "Attack", 60, 22)
	attack:SetPoint("TOPLEFT", 8, -46)
	attack.tip = { "Attack", "Every bot attacks your target." }
	attack:SetScript("OnClick", function()
		Z:Attack()
	end)
	local pull = MakeButton(page, "Pull", 48, 22)
	pull:SetPoint("TOPLEFT", 71, -46)
	pull.tip = function()
		local t = { "Pull", "The tank pulls your target, the others wait for it." }
		if not Z:HasTank() then
			t[3] = "There is no living member with the tank role now. A role can be set with a right click on the portrait."
		end
		return t
	end
	pull:SetScript("OnClick", function()
		Z:Pull()
	end)
	local back = CreateBackButton(page)
	back:SetPoint("TOPLEFT", 122, -46)
	self.partyButtons = { Attack = attack, Pull = pull, Back = back }
	-- green: on for every member, gray: off
	for i, t in ipairs({ { "Follow", 189, 62 }, { "Aggressive", 254, 76 }, { "Flee", 333, 56 } }) do
		local what = t[1]
		local b = MakeButton(page, what, t[3], 22)
		b:SetPoint("TOPLEFT", t[2], -46)
		b.tip = function()
			local on = Z:PartyState(what)
			return { what .. " for everyone: " .. (on and "on" or on == nil and "on for some" or "off"), HINT[what],
				"Click: turn it " .. (on and "off" or "on") .. " for every bot." .. (not on and what ~= "Follow" and " It turns off " .. (what == "Flee" and "Aggressive" or "Flee") .. "." or "") }
		end
		b:SetScript("OnClick", function()
			Z:PartyToggle(what)
		end)
		self.partyButtons[what] = b
	end

	Title(page, "Send the DPS to your target", 8, -76)
	self:CreateSendButtons(page, -90)

	Title(page, "Party members", 8, -120)
	self.empty = Title(page, "Nobody is in your party.", 12, -142)
	self.empty:SetTextColor(0.6, 0.6, 0.6)
	self.rows = {}
	for i = 1, 4 do
		self.rows[i] = CreateRow(page, i)
	end

	self:CreateAltPanel(self.pages.Summon)
	self:CreateTradePanel(self.pages.Trade)
	self:CreateSpellIcons(self.pages.Command)
	self:CreatePlayerPanel(self.pages.Player)
	self:CreateHelpPanel(self.pages.Help)
	self.pages[self.pages[self.db.page] and self.db.page or COMMAND]:Show()

	win:SetScript("OnShow", function()
		Z:AnchorWindow()
		Z:Refresh()
		if Z.pvpGear == nil and not Z.gearAsked then
			Z.gearAsked = true
			Z:ReadGear(true)
		end
	end)
	win:SetScript("OnHide", function()
		if Z.menu then
			Z.menu:Hide()
		end
	end)
end

-- Only texts and colors: allowed in combat too
local function ShowState(b, on)
	if on then
		b.bg:SetTexture(0.1, 0.4, 0.1, 1)
		b.label:SetTextColor(0.6, 1, 0.6)
	else
		b.bg:SetTexture(0.22, 0.22, 0.25, 1)
		b.label:SetTextColor(0.6, 0.6, 0.6)
	end
end

function Z:Refresh()
	if not self.rows then
		return
	end
	if self.pvpGear == nil then
		self.gearButton.label:SetText("Gear: ?")
	else
		self.gearButton.label:SetText(self.pvpGear and "Gear: PvP" or "Gear: PvE")
	end
	local any
	for _, row in ipairs(self.rows) do
		local name = UnitName(row.unit)
		if name then
			any = true
			local _, class = UnitClass(row.unit)
			local c = class and RAID_CLASS_COLORS[class] or NORMAL_FONT_COLOR
			local level = UnitLevel(row.unit) or 0
			row.name:SetText((level > 0 and level .. " " or "") .. name)
			row.name:SetTextColor(Light(c))
			local role = UnitGroupRolesAssigned(row.unit)
			if role == "TANK" or role == "HEALER" or role == "DAMAGER" then
				row.role:SetTexCoord(GetTexCoordsForRoleSmallCircle(role))
				row.role:Show()
			else
				row.role:Hide()
			end
			self:RefreshGroupButton(row)
			for what, b in pairs(row.states) do
				local on = self.states[name] and self.states[name][strlower(what)]
				ShowState(b, on)
			end
		end
	end
	self.tankThere = self:HasTank()
	local bright = self.tankThere and 1 or 0.45
	self.partyButtons.Pull.label:SetTextColor(bright, bright, bright)
	ShowState(self.autoButton, self.db.autoMark ~= false)
	for what in pairs(HINT) do
		ShowState(self.partyButtons[what], self:PartyState(what))
	end
	if any then
		self.empty:Hide()
	else
		self.empty:Show()
	end
	self:RefreshAlts()
	self:RefreshTrade()
	self:RefreshSpells()
end
