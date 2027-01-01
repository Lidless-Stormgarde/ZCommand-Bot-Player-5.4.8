-- ZCommand: your other characters as bots
-- .bot altchar login <name>        the character comes into the world and to you, but not into the party
-- .bot altchar logout <name>
-- .bot altchar listInventory       of the target; the answer is a whisper for every item
-- .bot altchar tradeItem <bag> <slot>, autoEquip <bag> <slot>      of the target
local ADDON, Z = ...

local WIDTH = 397
local ROWS = 8				-- characters
local COLS, LINES = 12, 5	-- items
local MakeButton = Z.MakeButton

Z.calls = {}		-- [name] = { start, next }: called, not here yet
Z.homes = {}		-- [name] = until when to show that it is leaving

---------------------------------------------------------------------------
-- The characters

function Z:Alt(name)
	name = (name or ""):match("^[^%-]+")
	local list = self.db.chars and self.db.chars[GetRealmName()]
	return name and name ~= UnitName("player") and list and list[name] or nil
end

function Z:AltList()
	local list = {}
	for name, c in pairs(self.db.chars and self.db.chars[GetRealmName()] or {}) do
		if name ~= UnitName("player") then
			list[#list + 1] = { name = name, class = c.class, level = c.level or 0, faction = c.faction, away = c.away }
		end
	end
	sort(list, function(a, b)
		if a.level ~= b.level then
			return a.level > b.level
		end
		return a.name < b.name
	end)
	return list
end

function Z:AltHere(name)
	return UnitInParty(name) and UnitIsConnected(name) and true or false
end

local ticker = CreateFrame("Frame")
ticker:Hide()

function Z:CallAlt(name)
	if self.calls[name] or self:AltHere(name) then
		return
	end
	local num = GetNumGroupMembers()
	if num > 0 and not UnitIsGroupLeader("player") then
		self:Print("Only the party leader can call a character into the party.")
		return
	end
	if num >= 5 and not UnitInParty(name) then
		self:Print("The party is full.")
		return
	end
	self.homes[name] = nil
	self.calls[name] = { start = GetTime(), next = GetTime() + 4 }
	SendChatMessage(".bot altchar login " .. name, "SAY")
	ticker:Show()
	self:Refresh()
end

function Z:SendHome(name)
	self.calls[name] = nil
	self.homes[name] = GetTime() + 2
	SendChatMessage(".bot altchar logout " .. name, "SAY")
	if TradeFrame and TradeFrame:IsShown() then
		CloseTrade()
	end
	-- it stays in the party otherwise; the game allows this only right in the click, not later
	if UnitInParty(name) and UnitIsGroupLeader("player") then
		UninviteUnit(name)
	end
	ticker:Show()
	self:Refresh()
end

---------------------------------------------------------------------------
-- The bags

local ITEM = "^bag (%d+) slot (%d+) (%d+) (%d+)x"
local ears = CreateFrame("Frame")

-- a whisper of our listing: keep it out of the chat
local function Ours(msg, sender)
	return Z.listing and (sender or ""):match("^[^%-]+") == Z.listing.name and tostring(msg):find(ITEM) and true or false
end

ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", function(_, _, msg, sender)
	return Ours(msg, sender)
end)

-- the game may open a new chat tab for a whisper, and the filter does not stop that
local function MuteTabs(mute)
	local m = FloatingChatFrameManager
	if m then
		if mute then
			m:UnregisterEvent("CHAT_MSG_WHISPER")
		else
			m:RegisterEvent("CHAT_MSG_WHISPER")
		end
	end
end

Z.equips = {}

function Z:ListBags(name)
	if self.listing then
		return
	end
	if UnitName("target") ~= name then
		self:Print(name .. " has to be your target.")
		return
	end
	self.listing = { name = name, items = {}, start = GetTime(), till = GetTime() + 4 }
	MuteTabs(true)
	ears:RegisterEvent("CHAT_MSG_WHISPER")
	SendChatMessage(".bot altchar listInventory", "SAY")
	ticker:Show()
end

ears:SetScript("OnEvent", function(_, event, msg, sender, ...)
	if event == "CHAT_MSG_WHISPER" then
		if Ours(msg, sender) then
			local bag, slot, id, count = msg:match(ITEM)
			local l = Z.listing
			l.items[#l.items + 1] = { bag = tonumber(bag), slot = tonumber(slot), id = tonumber(id), count = tonumber(count) }
			l.till = GetTime() + 1
		elseif FloatingChatFrameManager and FloatingChatFrameManager_OnEvent then
			-- somebody else whispered meanwhile
			FloatingChatFrameManager_OnEvent(FloatingChatFrameManager, event, msg, sender, ...)
		end
	elseif event == "PLAYER_TARGET_CHANGED" then
		local name = #Z.equips > 0 and UnitName("target")
		for i = #Z.equips, 1, -1 do
			local e = Z.equips[i]
			if not Z:AltHere(e.name) then
				tremove(Z.equips, i)		-- it went home, there is nothing to check
			elseif e.told and e.name == name then
				Z.relist = GetTime() + 0.3
				ticker:Show()
			end
		end
	elseif event == "TRADE_SHOW" then
		if Z.give then
			Z.give.at = GetTime() + 0.5
			ticker:Show()
		end
	elseif event == "TRADE_CLOSED" then
		Z.give = nil
		if Z.bags then
			Z.relist = GetTime() + 1
			ticker:Show()
		end
	end
end)
ears:RegisterEvent("PLAYER_TARGET_CHANGED")
ears:RegisterEvent("TRADE_SHOW")
ears:RegisterEvent("TRADE_CLOSED")

local function Targeted()
	if Z.bags and UnitName("target") == Z.bags.name then
		return true
	end
	Z:Print("Target " .. (Z.bags and Z.bags.name or "your character") .. " first: click its Bags button.")
end

local function Link(item)
	local _, link = GetItemInfo(item.id)
	return (link or "item " .. item.id) .. (item.count > 1 and " x" .. item.count or "")
end

local function SendGive(item)
	Z:Print((Z.bags and Z.bags.name or "Your character") .. " puts " .. Link(item) .. " into the trade.")
	SendChatMessage(".bot altchar tradeItem " .. item.bag .. " " .. item.slot, "SAY")
end

function Z:GiveItem(item)
	if not Targeted() then
		return
	end
	if TradeFrame and TradeFrame:IsShown() then
		SendGive(item)
	else
		self:OpenTrade(self.bags.name, item)
	end
end

-- With the target. item: what the alt puts in, if anything
function Z:OpenTrade(name, item)
	if TradeFrame and TradeFrame:IsShown() then
		return
	end
	-- your own character does not answer, a stranger may need some time
	self.give = { item = item, till = GetTime() + 8, answer = GetTime() + (self:Alt(name) and 1 or 3) }
	InitiateTrade("target")
	ticker:Show()
end

function Z:EquipItem(item)
	if Targeted() then
		SendChatMessage(".bot altchar autoEquip " .. item.bag .. " " .. item.slot, "SAY")
		self.equips[#self.equips + 1] = { name = self.bags.name, item = item, at = GetTime() }
		self.relist = GetTime() + 1.5
		ticker:Show()
	end
end

-- The server does not say what happened, but the new list of the bags shows it.
-- start: when that list was asked for. Without a list: it is checked when the alt is the target again
local function TellEquips(name, items, start)
	for i = #Z.equips, 1, -1 do
		local e = Z.equips[i]
		if not items then
			if not e.told then
				e.told = true
				Z:Print("Asked " .. e.name .. " to equip " .. Link(e.item) .. ", but can't check if it did. Target " .. e.name .. " again to see the result.")
			end
		elseif e.name == name and e.at < start then
			local now
			for _, item in ipairs(items) do
				if item.bag == e.item.bag and item.slot == e.item.slot then
					now = item
				end
			end
			if now and now.id == e.item.id then
				Z:Print(name .. " did not equip " .. Link(e.item) .. ".")
			else
				Z:Print(name .. " equipped " .. Link(e.item) .. (now and ", and took off " .. Link(now) or "") .. ".")
			end
			tremove(Z.equips, i)
		end
	end
end

local function Pending(name)
	for _, e in ipairs(Z.equips) do
		if e.name == name then
			return true
		end
	end
end

---------------------------------------------------------------------------
-- Everything that needs time

ticker:SetScript("OnUpdate", function(self)
	local now = GetTime()
	local busy, changed

	for name, c in pairs(Z.calls) do
		if Z:AltHere(name) then
			Z.calls[name] = nil
			changed = true
		elseif now - c.start > 25 then
			Z.calls[name] = nil
			changed = true
			Z:Print(name .. " did not come. It must not be logged in, and it may be in a closed starting zone.")
		else
			busy = true
			if now >= c.next and not UnitInParty(name) then
				c.next = now + 5
				InviteUnit(name)
			end
		end
	end

	for name, at in pairs(Z.homes) do
		if now < at then
			busy = true
		else
			Z.homes[name] = nil
			changed = true
		end
	end

	local l = Z.listing
	if l then
		busy = true
		if now >= l.till then
			Z.listing = nil
			ears:UnregisterEvent("CHAT_MSG_WHISPER")
			MuteTabs(false)
			if #l.items > 0 or (Z.bags and Z.bags.name == l.name and l.quiet and #Z.bags.items < 2) then
				Z.bags = { name = l.name, items = l.items }
				TellEquips(l.name, l.items, l.start)
			else
				Z:Print(l.name .. " did not list its bags. It has to be in your party, near you.")
			end
			changed = true
		end
	end

	local g = Z.give
	if g then
		busy = true
		if g.answer and now >= g.answer and not g.at then
			-- the alt does not answer the request, so its window would never open: answer it here
			g.answer = nil
			BeginTrade()
		end
		if g.at and now >= g.at then
			Z.give = nil
			if g.item then
				SendGive(g.item)
			end
		elseif now >= g.till then
			Z.give = nil
			Z:Print("The trade window did not open. Go closer.")
		end
	end

	if Z.relist then
		busy = true
		if now >= Z.relist and not Z.listing then
			Z.relist = nil
			local name = UnitName("target")
			if name and (Z.bags and Z.bags.name == name or Pending(name)) then
				Z:ListBags(name)
				Z.listing.quiet = true
			else
				TellEquips()
			end
		end
	end

	if changed then
		Z:Refresh()
	end
	if not busy then
		self:Hide()
	end
end)

---------------------------------------------------------------------------
-- Summon tab: your other characters, below the bots

local function RowTip(row)
	local a = row.alt
	if not a then
		return { "" }
	end
	local t = { a.name }
	if a.other then
		t[#t + 1] = "It is of the other faction."
	end
	if Z:AltHere(a.name) then
		t[#t + 1] = "In your party. It is in the Party list too, with its settings."
	else
		t[#t + 1] = "Call: brings it to you as a bot. It must not be logged in."
	end
	return t
end

local function CreateRow(panel, i)
	local row = CreateFrame("Frame", nil, panel)
	row:SetWidth(WIDTH - 16)
	row:SetHeight(24)
	row:SetPoint("TOPLEFT", 8, -94 - (i - 1) * 26)
	row:EnableMouse(true)
	local bg = row:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetTexture(1, 1, 1, 0.05)
	row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.name:SetPoint("LEFT", 4, 0)
	row.name:SetWidth(287)
	row.name:SetHeight(12)
	row.name:SetJustifyH("LEFT")
	row.tip = RowTip
	row:SetScript("OnEnter", Z.Tooltip)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	row.call = MakeButton(row, "Call", 80, 18)
	row.call:SetPoint("LEFT", 297, 0)
	row.call.tip = function()
		local name = row.alt and row.alt.name or ""
		if Z:AltHere(name) then
			return { "Send home", "Logs it out and takes it out of the party." }
		end
		return { "Call", "Brings " .. name .. " to you and into the party, as a bot.", "After Send home it stays where you called it. If you just log out instead, it is back where it was." }
	end
	row.call:SetScript("OnClick", function()
		local a = row.alt
		if UnitInParty(a.name) and Z:AltHere(a.name) then
			Z:SendHome(a.name)
		else
			Z:CallAlt(a.name)
		end
	end)
	return row
end

function Z:CreateAltPanel(panel)
	self.altPanel = panel
	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	title:SetPoint("TOPLEFT", 8, -78)
	title:SetText("Your other characters")

	panel.empty = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	panel.empty:SetPoint("TOPLEFT", 12, -96)
	panel.empty:SetWidth(WIDTH - 24)
	panel.empty:SetJustifyH("LEFT")
	panel.empty:SetTextColor(0.6, 0.6, 0.6)
	panel.empty:SetText("None known yet on this realm. Log in once with each of them while ZCommand is enabled, and they will be here.")

	panel.rows = {}
	for i = 1, ROWS do
		panel.rows[i] = CreateRow(panel, i)
	end
end

function Z:RefreshAlts()
	local panel = self.altPanel
	if not panel or not panel:IsVisible() then
		return
	end
	local list = self:AltList()
	local n = min(#list, ROWS)
	for i, row in ipairs(panel.rows) do
		local a = list[i]
		row.alt = a
		if a then
			a.other = a.faction and a.faction ~= UnitFactionGroup("player")
			local c = a.class and RAID_CLASS_COLORS[a.class] or NORMAL_FONT_COLOR
			row.name:SetText(a.level .. " " .. a.name)
			row.name:SetTextColor(Z.Light(c))
			local here = self:AltHere(a.name)
			row.call.label:SetText(self.calls[a.name] and "Coming..." or self.homes[a.name] and "Leaving..." or here and "Send home" or "Call")
			row:Show()
		else
			row:Hide()
		end
	end
	if n == 0 then
		panel.empty:Show()
	else
		panel.empty:Hide()
	end
	self:SetPageHeight("Summon", 94 + (n == 0 and 34 or n * 26) + 6)
end

---------------------------------------------------------------------------
-- Trade tab: the party members, and what your own character has

local function CreateTradeRow(panel, i)
	local unit = "party" .. i
	local row = CreateFrame("Frame", nil, panel, "SecureHandlerBaseTemplate")
	row.unit = unit
	row:SetAttribute("unit", unit)
	row:SetWidth(WIDTH - 16)
	row:SetHeight(24)
	row:SetPoint("TOPLEFT", 8, -32 - (i - 1) * 26)
	local bg = row:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetTexture(1, 1, 1, 0.05)
	row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.name:SetPoint("LEFT", 4, 0)
	row.name:SetWidth(217)
	row.name:SetHeight(12)
	row.name:SetJustifyH("LEFT")

	local function Button(text, x, tip, func)
		local b = MakeButton(row, text, 70, 18, "SecureActionButtonTemplate")
		b:SetPoint("LEFT", x, 0)
		b:RegisterForClicks("LeftButtonUp")
		b:SetAttribute("type1", "target")
		b:SetAttribute("unit", unit)
		b.tip = tip
		b:SetScript("PostClick", function()
			local name = UnitName(unit)
			if name and UnitIsUnit("target", unit) then
				func(name)
			end
		end)
		return b
	end
	row.bags = Button("Bags", 233, { "Bags", "Shows what your character has.", "This targets it." }, function(name)
		Z:ListBags(name)
	end)
	row.trade = Button("Trade", 307, { "Trade", "Opens a trade, to give something.", "This targets it." }, function(name)
		Z:OpenTrade(name)
	end)
	RegisterUnitWatch(row)
	return row
end

local function CreateSlot(panel, i)
	local b = CreateFrame("Button", nil, panel)
	b:SetWidth(29)
	b:SetHeight(29)
	b.edge = b:CreateTexture(nil, "BACKGROUND")
	b.edge:SetAllPoints()
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture(1, 1, 1, 0.2)
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.count:SetPoint("BOTTOMRIGHT", -1, 1)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink("item:" .. self.item.id)
		GameTooltip:AddLine("Left click: put it into a trade with you, the whole stack", 0.4, 0.8, 1)
		GameTooltip:AddLine("Right click: equip it", 0.4, 0.8, 1)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			Z:EquipItem(self.item)
		else
			Z:GiveItem(self.item)
		end
	end)
	return b
end

function Z:CreateTradePanel(panel)
	self.tradePanel = panel
	panel.empty = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	panel.empty:SetPoint("TOPLEFT", 12, -38)
	panel.empty:SetTextColor(0.6, 0.6, 0.6)
	panel.empty:SetText("Nobody is in your party.")
	panel.rows = {}
	for i = 1, 4 do
		panel.rows[i] = CreateTradeRow(panel, i)
	end
	panel.note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	panel.note:SetWidth(WIDTH - 20)
	panel.note:SetJustifyH("LEFT")
	panel.note:SetTextColor(1, 0.5, 0.3)
	panel.note:SetText("The server's bots do not accept trades yet.")
	panel.bagTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	panel.slots = {}
	for i = 1, COLS * LINES do
		panel.slots[i] = CreateSlot(panel, i)
	end
	panel.offset = 0
	panel:EnableMouseWheel(true)
	panel:SetScript("OnMouseWheel", function(_, delta)
		local n = Z.bags and #Z.bags.items or 0
		local last = max(0, ceil(n / COLS) - LINES)
		panel.offset = min(last, max(0, panel.offset - delta))
		Z:RefreshTrade()
	end)
	panel:RegisterEvent("PLAYER_REGEN_ENABLED")
	panel:RegisterEvent("GET_ITEM_INFO_RECEIVED")
	panel:SetScript("OnEvent", function()
		if panel:IsVisible() then
			Z:RefreshTrade()
		end
	end)
end

function Z:RefreshTrade()
	local panel = self.tradePanel
	if not panel or not panel:IsVisible() then
		return
	end
	if self.bags and not self:AltHere(self.bags.name) then
		self.bags = nil
	end
	local bags = self.bags
	local items = bags and bags.items or {}
	local lock = InCombatLockdown()

	local n = 0
	for _, row in ipairs(panel.rows) do
		local name = UnitName(row.unit)
		if name then
			n = n + 1
			local _, class = UnitClass(row.unit)
			row.name:SetText(name)
			row.name:SetTextColor(Z.Light(class and RAID_CLASS_COLORS[class] or NORMAL_FONT_COLOR))
			if not lock then
				if self:Alt(name) then
					row.bags:Show()
				else
					row.bags:Hide()		-- only your own character shows its bags
				end
			end
		end
	end
	if n == 0 then
		panel.empty:Show()
		panel.note:Hide()
	else
		panel.empty:Hide()
		panel.note:Show()
	end

	if not lock then
		local y = 32 + max(n, 1) * 26 + 4
		panel.note:SetPoint("TOPLEFT", 10, -y)
		y = y + 18
		panel.bagTitle:SetPoint("TOPLEFT", 8, -y)
		for i, b in ipairs(panel.slots) do
			b:SetPoint("TOPLEFT", 8 + ((i - 1) % COLS) * 31, -y - 16 - floor((i - 1) / COLS) * 31)
		end
		self:SetPageHeight("Trade", bags and y + 16 + max(1, min(LINES, ceil(#items / COLS))) * 31 + 6 or y + 4)
	end

	panel.offset = min(panel.offset, max(0, ceil(#items / COLS) - LINES))
	if bags then
		panel.bagTitle:SetText("Bags of " .. bags.name .. " (" .. #items .. ")" .. (#items > COLS * LINES and " - scroll with the wheel" or ""))
	else
		panel.bagTitle:SetText("")
	end
	for i, b in ipairs(panel.slots) do
		local item = items[i + panel.offset * COLS]
		b.item = item
		if item then
			b.icon:SetTexture(GetItemIcon(item.id))
			b.count:SetText(item.count > 1 and item.count or "")
			local _, _, quality = GetItemInfo(item.id)
			local q = quality and quality > 1 and ITEM_QUALITY_COLORS[quality]
			if q then
				b.edge:SetTexture(q.r, q.g, q.b, 1)
			else
				b.edge:SetTexture(0, 0, 0, 1)
			end
			b:Show()
		else
			b:Hide()
		end
	end
end
