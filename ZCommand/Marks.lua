-- ZCommand: two groups of DPS, and where they are sent
-- A bot goes for the enemy with its own raid mark, and stays on it even if that mark is replaced.
-- Group 1 has the cross, group 2 the triangle. To send both to the same enemy, it gets the two
-- marks after each other, and a skull at the end, only to show it.
local ADDON, Z = ...

local GROUPS = { { symbol = "cross", mark = 7 }, { symbol = "triangle", mark = 4 } }
local SKULL = 8
local PATIENCE = 4	-- seconds for a group to turn to the enemy
Z.GROUPS = GROUPS

-- the game lets us mark only an enemy that somebody has as a target or that is under the mouse
local UNITS = { "mouseover", "target", "party1target", "party2target", "party3target", "party4target",
	"partypet1target", "partypet2target", "partypet3target", "partypet4target", "pettarget", "focus",
	"boss1", "boss2", "boss3", "boss4", "boss5" }

local marked = {}	-- [mark] = guid, as far as we have seen
local pending = {}	-- [mark] = { name, dead }: this died, the next one with the same name gets the mark
local fresh = {}	-- [guid] = when it got a mark from us; the game needs a moment to show it
local together		-- { guid, step, at }: both groups are being sent, or are, to this one

local function Enemy(unit)
	return UnitExists(unit) and UnitCanAttack("player", unit) and not UnitIsDead(unit)
end

local function Find(check)
	for _, unit in ipairs(UNITS) do
		if Enemy(unit) and check(unit) then
			return unit
		end
	end
end

function Z:GroupOf(name)
	local symbol = name and self.states[name] and self.states[name].symbol
	for i, g in ipairs(GROUPS) do
		if g.symbol == symbol then
			return i
		end
	end
end

-- the units of the living bots in a group
local function Members(n)
	local list = {}
	for i = 1, 4 do
		local unit = "party" .. i
		if UnitExists(unit) and Z:GroupOf(UnitName(unit)) == n and not UnitIsDeadOrGhost(unit) then
			list[#list + 1] = unit
		end
	end
	return list
end

local function Put(unit, mark)
	SetRaidTarget(unit, mark)
	marked[mark] = UnitGUID(unit)
	fresh[UnitGUID(unit)] = GetTime()
end

local work = CreateFrame("Frame")
work:Hide()
work.next = 0

local function Forget()
	together = nil
	wipe(pending)
	wipe(fresh)
end

-- n: 1 or 2 = that group, 3 = both
function Z:SendGroup(n, unit)
	unit = unit or "target"
	if not Enemy(unit) then
		self:Print("Target an enemy first.")
		return
	end
	local some = n == 3 and (#Members(1) + #Members(2) > 0) or n < 3 and #Members(n) > 0
	if not some then
		self:Print((n == 3 and "None of the bots is in a group yet." or "Nobody is in the " .. GROUPS[n].symbol .. " group.")
			.. " Click the group button in the row of a DPS.")
		return
	end
	if n == 3 then
		wipe(pending)
		together = { guid = UnitGUID(unit), step = 0 }
		work.next = 0
		work:Show()
	else
		if together then
			marked[GROUPS[3 - n].mark] = together.guid	-- the other group stays there
			together = nil
		end
		pending[SKULL], pending[GROUPS[n].mark] = nil, nil
		Put(unit, GROUPS[n].mark)
	end
end

-- The keys: the enemy under the mouse, or your target
BINDING_NAME_ZCOMMAND_MARK1 = "Cross group: to the enemy under the mouse"
BINDING_NAME_ZCOMMAND_MARK2 = "Triangle group: to the enemy under the mouse"
BINDING_NAME_ZCOMMAND_MARK3 = "Both groups: to the enemy under the mouse"
function ZCommand_Mark(n)
	Z:SendGroup(n, Enemy("mouseover") and "mouseover" or "target")
end

-- both groups: the next mark, when the group before is there
local function Together(now)
	local t = together
	if t.done then
		return
	end
	if t.step > 0 and now - t.at < PATIENCE then
		if now - t.at < 0.4 then
			return
		end
		for _, unit in ipairs(Members(t.step)) do
			if UnitGUID(unit .. "target") ~= t.guid then
				return
			end
		end
	end
	local unit = Find(function(u)
		return UnitGUID(u) == t.guid
	end)
	if not unit then
		t.lost = t.lost or now
		if now - t.lost > 5 then
			together = nil
		end
		return
	end
	t.lost = nil
	repeat
		t.step = t.step + 1
	until t.step > #GROUPS or #Members(t.step) > 0
	t.at = now
	if t.step > #GROUPS then
		t.done = true
		for _, g in ipairs(GROUPS) do
			marked[g.mark] = nil
		end
		Put(unit, SKULL)
	else
		Put(unit, GROUPS[t.step].mark)
	end
end

local function Fighting()
	if UnitAffectingCombat("player") then
		return true
	end
	for i = 1, 4 do
		if UnitAffectingCombat("party" .. i) then
			return true
		end
	end
end

work:SetScript("OnUpdate", function(self)
	local now = GetTime()
	if now < self.next then
		return
	end
	self.next = now + 0.2
	if together then
		Together(now)
	end
	for mark, p in pairs(pending) do
		-- only one that fights already, so no other group of enemies is pulled
		local unit = Find(function(u)
			local guid = UnitGUID(u)
			return UnitAffectingCombat(u) and UnitName(u) == p.name and guid ~= p.dead
				and not GetRaidTargetIndex(u) and now - (fresh[guid] or 0) > 1
		end)
		if unit then
			if mark == SKULL then
				Z:SendGroup(3, unit)
				return
			end
			pending[mark] = nil
			Put(unit, mark)
		end
	end
	if Fighting() then
		self.calm = nil
	else
		self.calm = self.calm or now
		if now - self.calm > 6 then
			Forget()
			self.calm = nil
		end
	end
	if not next(pending) and (not together or together.done) then
		self:Hide()
	end
end)

local function Died(guid, name, flags)
	if together and together.guid == guid then
		together = nil
		wipe(pending)
		pending[SKULL] = { name = name, dead = guid }
		work:Show()
		return
	end
	for i, g in ipairs(GROUPS) do
		if #Members(i) > 0 and (marked[g.mark] == guid or bit.band(flags or 0, 2 ^ (g.mark - 1)) > 0) then
			pending[g.mark] = { name = name, dead = guid }
			marked[g.mark] = nil
			work:Show()
		end
	end
end

local ears = CreateFrame("Frame")
ears:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
ears:RegisterEvent("RAID_TARGET_UPDATE")
ears:SetScript("OnEvent", function(_, event, _, what, _, _, _, _, _, guid, name, _, flags)
	if event == "RAID_TARGET_UPDATE" then
		-- somebody else may have put it there, with a macro for example
		for _, unit in ipairs(UNITS) do
			local mark = UnitExists(unit) and GetRaidTargetIndex(unit)
			if mark then
				marked[mark] = UnitGUID(unit)
				if mark ~= SKULL then
					pending[mark] = nil
				end
			end
		end
	elseif what == "UNIT_DIED" and Z.db and Z.db.autoMark ~= false then
		Died(guid, name, flags)
	end
end)

---------------------------------------------------------------------------

local function Icon(b, mark, x)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetWidth(14)
	b.icon:SetHeight(14)
	b.icon:SetPoint(x and "LEFT" or "CENTER", x or 0, 0)
	if mark then
		b.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. mark)
	end
end

function Z:CreateSendButtons(page, y)
	self.sendButtons = {}
	for i, t in ipairs({
		{ "Cross", 7, "The cross group goes to your target." },
		{ "Triangle", 4, "The triangle group goes to your target." },
		{ "Both", SKULL, "Both groups go to your target, one after the other. It gets the skull at the end." },
	}) do
		local b = Z.MakeButton(page, t[1], 74, 22)
		b:SetPoint("TOPLEFT", 8 + (i - 1) * 77, y)
		Icon(b, t[2], 4)
		b.label:ClearAllPoints()
		b.label:SetPoint("LEFT", 21, 0)
		b.tip = { t[1], t[3], "With a key it is the enemy under your mouse: Key Bindings, ZCommand.", "It works in a fight; to start one use Attack or Pull." }
		b:SetScript("OnClick", function()
			Z:SendGroup(i)
		end)
		self.sendButtons[i] = b
	end
	local b = Z.MakeButton(page, "Auto next", 83, 22)
	b:SetPoint("TOPLEFT", 239, y)
	b.tip = function()
		return { "Auto next: " .. (Z.db.autoMark ~= false and "on" or "off"),
			"When the enemy a group was sent to dies, the group goes to the next one with the same name.",
			"It sees an enemy only if it is under your mouse, or somebody in the party has it as a target. Move the mouse over the adds to help." }
	end
	b:SetScript("OnClick", function()
		Z.db.autoMark = Z.db.autoMark == false
		if not Z.db.autoMark then
			wipe(pending)
		end
		Z:Refresh()
	end)
	self.autoButton = b
end

-- The group of one bot. A secure macro targets the bot, asks for its menu, and gives your target back;
-- the server remembers which bot the menu is about.
function Z:CreateGroupButton(row, unit)
	local b = Z.MakeButton(row, "", 22, 18, "SecureActionButtonTemplate")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "/target " .. unit .. "\n/s " .. self.CMD_BOT .. "\n/targetlasttarget")
	Icon(b)
	b.tip = function()
		local g = Z:GroupOf(UnitName(unit))
		return { g and "In the " .. GROUPS[g].symbol .. " group" or "Not in a group yet",
			"Left click: " .. GROUPS[g == 1 and 2 or 1].symbol .. " group.", "Right click: out of the groups." }
	end
	b:SetScript("PostClick", function(_, button)
		local name = UnitName(unit)
		if name then
			Z:SetSymbol(name, button == "RightButton" and "none" or GROUPS[Z:GroupOf(name) == 1 and 2 or 1].symbol)
		end
	end)
	return b
end

-- only the DPS, and those without a role, need a group
function Z:RefreshGroupButton(row)
	local b = row.group
	if not InCombatLockdown() then
		local role = UnitGroupRolesAssigned(row.unit)
		if role == "TANK" or role == "HEALER" then
			b:Hide()
		else
			b:Show()
		end
	end
	local g = self:GroupOf(UnitName(row.unit))
	b.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. GROUPS[g or 1].mark)
	b.icon:SetAlpha(g and 1 or 0.25)
end
