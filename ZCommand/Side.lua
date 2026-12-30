-- ZCommand: the Player tab, and the spells of the bots on the Command tab
local ADDON, Z = ...

local WIDTH = 330
local MakeButton = Z.MakeButton

---------------------------------------------------------------------------
-- Player: commands for yourself

StaticPopupDialogs["ZCOMMAND_UNSTUCK"] = {
	text = "This takes you to the starting place of your race. Go?",
	button1 = YES,
	button2 = NO,
	OnAccept = function()
		SendChatMessage(".unstuck", "SAY")
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	preferredIndex = 3,
}

function Z:CreatePlayerPanel(page)
	self.playerButtons = {}
	for i, c in ipairs({
		{ "Save", "Saves your character now.", ".save" },
		{ "Stop combat", "Takes you out of combat, if you are stuck in it.", ".combatstop" },
		{ "Unstuck", "Takes you to the starting place of your race. It asks first.", nil },
	}) do
		local b = MakeButton(page, c[1], 90, 22)
		b:SetPoint("TOPLEFT", 8, -34 - (i - 1) * 34)
		b.tip = { c[1], c[2] }
		b:SetScript("OnClick", function()
			if c[3] then
				SendChatMessage(c[3], "SAY")
			else
				StaticPopup_Show("ZCOMMAND_UNSTUCK")
			end
		end)
		local text = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		text:SetPoint("LEFT", b, "RIGHT", 8, 0)
		text:SetWidth(WIDTH - 118)
		text:SetJustifyH("LEFT")
		text:SetText(c[2])
		self.playerButtons[i] = b
	end
	self:SetPageHeight("Player", 138)
end

---------------------------------------------------------------------------
-- Spells: ask a bot for one spell
-- .bot control botcast <bot> <spell id>      on your target
-- The macro sets the target, says the command and gives your target back.

-- how: "self", "healer", "dead" (the first dead one of the party), "me"
-- a table instead of a number: { Horde, Alliance }
-- true at the end: these come first
-- Only what the player decides about; the rest is up to the bots.
local SPELLS = {
	WARLOCK = { { 20707, "healer", true }, { 29893, "self", true }, { 698, "self" } },		-- Soulstone, Soulwell, Summoning
	MAGE = {
		{ 42955, "self", true }, { 43987, "self", true }, { 80353, "self", true },	-- Conjure Refreshment, Refreshment Table, Time Warp
		{ { 11417, 10059 }, "self" }, { { 11418, 11416 }, "self" }, { { 11420, 11419 }, "self" }, { { 32267, 32266 }, "self" },
		{ { 35717, 33691 }, "self" }, { 53142, "self" }, { { 88346, 88345 }, "self" }, { { 132626, 132620 }, "self" },
	},
	SHAMAN = { { { 2825, 32182 }, "self", true }, { 2008, "dead", true } },					-- Bloodlust / Heroism, Ancestral Spirit
	DRUID = { { 20484, "dead", true }, { 50769, "dead", true } },							-- Rebirth, Revive
	DEATHKNIGHT = { { 61999, "dead", true } },										-- Raise Ally
	PRIEST = { { 2006, "dead", true } },
	PALADIN = { { 7328, "dead", true } },
	MONK = { { 115178, "dead", true } },
}
Z.SPELLS = SPELLS
local ICONS, COLS = 20, 10

local WHO = {
	self = "Left click: casts it.",
	healer = "Left click: on the healer of the party.",
	dead = "Left click: on the first dead member of the party.",
	me = "Left click: on you.",
}

local function Healer()
	for _, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
		if UnitExists(unit) and UnitGroupRolesAssigned(unit) == "HEALER" then
			return (UnitName(unit))
		end
	end
end

local function Macro(bot, id, how, healer)
	local say = "/s .bot control botcast " .. bot .. " " .. id
	local target
	if how == "self" then
		target = "/targetexact " .. bot
	elseif how == "healer" then
		target = healer and "/targetexact " .. healer
	elseif how == "me" then
		target = "/target [@player]"
	elseif how == "dead" then
		target = "/target [@party1,help,dead] party1; [@party2,help,dead] party2; [@party3,help,dead] party3; [@party4,help,dead] party4"
	end
	if target then
		return target .. "\n" .. say .. "\n/targetlasttarget"
	end
	return say
end

function Z:SpellList()
	local list = {}
	for i = 1, 4 do
		local unit = "party" .. i
		local name = UnitName(unit)
		local _, class = UnitClass(unit)
		if name and class and UnitIsConnected(unit) then
			local horde = UnitFactionGroup(unit) ~= "Alliance"
			for _, set in ipairs({ SPELLS[class] or {}, self.extraSpells and self.extraSpells[class] or {} }) do
				for _, s in ipairs(set) do
					local id = type(s[1]) == "table" and s[1][horde and 1 or 2] or s[1]
					local spell, _, icon = GetSpellInfo(id)
					local need = GetSpellLevelLearned and GetSpellLevelLearned(id) or 0
					local level = UnitLevel(unit) or 0
					if spell and (level <= 0 or need <= level) then		-- only what it has already
						list[#list + 1] = { bot = name, class = class, id = id, how = s[2], name = spell, icon = icon,
							main = s[3], n = #list }
					end
				end
			end
		end
	end
	-- the important ones before the portals
	sort(list, function(a, b)
		if (a.main or false) ~= (b.main or false) then
			return a.main or false
		end
		return a.n < b.n
	end)
	-- a portal from one mage is enough
	local seen = {}
	for i = #list, 1, -1 do
		seen[list[i].id] = (seen[list[i].id] or 0) + 1
	end
	for i = #list, 1, -1 do
		local s = list[i]
		if not s.main and seen[s.id] > 1 then
			seen[s.id] = seen[s.id] - 1
			tremove(list, i)
		end
	end
	return list
end

local function SpellTip(b)
	local s = b.spell
	if not s then
		return { "" }
	end
	local t = { s.name, "Cast by " .. s.bot .. "." }
	t[#t + 1] = s.how == "healer" and not b.healer and "The party has no healer role: it goes on your target." or WHO[s.how]
	if s.how ~= "self" then
		t[#t + 1] = "Right click: on your target."
	end
	return t
end

local function SpellButton(parent, w, h)
	local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
	b:SetWidth(w)
	b:SetHeight(h)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetAttribute("type1", "macro")
	b:SetAttribute("type2", "macro")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture(1, 1, 1, 0.15)
	b.tip = SpellTip
	b:SetScript("OnEnter", Z.Tooltip)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	b:Hide()
	return b
end

local function SetSpell(b, s, healer)
	b.spell = s
	b.healer = healer
	if not s then
		b:Hide()
		return
	end
	b:SetAttribute("macrotext1", Macro(s.bot, s.id, s.how, healer))
	b:SetAttribute("macrotext2", Macro(s.bot, s.id, s.how == "self" and "self" or "target"))
	b.icon:SetTexture(s.icon)
	b:Show()
end

function Z:CreateSpellIcons(page)
	self.spellTitle = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	self.spellTitle:SetText("Spells")
	self.spellIcons = {}
	for i = 1, ICONS do
		local b = SpellButton(page, 28, 28)
		b.edge = b:CreateTexture(nil, "BACKGROUND")
		b.edge:SetAllPoints()
		b.icon:SetPoint("TOPLEFT", 1, -1)
		b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		self.spellIcons[i] = b
	end
	for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "UNIT_LEVEL", "UNIT_CONNECTION" }) do
		page:RegisterEvent(e)
	end
	page:SetScript("OnEvent", function()
		Z:RefreshSpells()
	end)
end

function Z:RefreshSpells()
	if not self.spellIcons or InCombatLockdown() then
		return
	end
	local list = self:SpellList()
	local healer = Healer()
	local members = 0
	for i = 1, 4 do
		if UnitExists("party" .. i) then
			members = members + 1
		end
	end
	local y = 136 + max(members, 1) * 26 + 4
	self.spellTitle:SetPoint("TOPLEFT", 8, -y)
	for i, b in ipairs(self.spellIcons) do
		local s = list[i]
		SetSpell(b, s, healer)
		if s then
			b:SetPoint("TOPLEFT", 8 + ((i - 1) % COLS) * 31.6, -y - 15 - floor((i - 1) / COLS) * 31)
			local c = RAID_CLASS_COLORS[s.class] or NORMAL_FONT_COLOR
			b.edge:SetTexture(c.r, c.g, c.b, 1)
		end
	end
	local lines = ceil(min(#list, ICONS) / COLS)
	if lines > 0 then
		self.spellTitle:Show()
		self:SetPageHeight("Command", y + 15 + lines * 31 + 5)
	else
		self.spellTitle:Hide()
		self:SetPageHeight("Command", y + 2)
	end
end
