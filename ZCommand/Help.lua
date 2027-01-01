-- ZCommand: the Help tab
local ADDON, Z = ...

local TEXT = {
	{ "Quick start",
		"1. Summon tab: add a tank, a healer and DPS, or call your own characters.",
		"2. Command tab: put your DPS in a group with the small button in their row.",
		"3. Leave the Command tab open, everything you need in a fight is there, in dungeons, scenarios and out in the world." },
	{ "In a fight",
		"Attack: every bot attacks your target.",
		"Pull: the tank pulls your target, the others wait for it. It needs a living member with the tank role. You can set a role with a right click on the portrait.",
		"Call back: calls every bot back from the fight. A right click on the name of a bot calls back only that one. Follow has to be on, and sometimes you have to walk farther away before they come.",
		"Follow, Aggressive, Flee: green is on, gray is off. The top row is for everyone, the row of a bot only for that bot. Aggressive and Flee turn each other off." },
	{ "Sending the DPS to the adds",
		"Before the fight: click the group button of each DPS, the small one before the \"...\" button. The first click puts it in the cross group, the next one in the triangle group. Your target does not change.",
		"One group is enough if they should always go together. The tank and the healer need none.",
		"When an add appears: target it, and press Cross, Triangle or Both. That group goes there and stays on it, the others stay where they are.",
		"With a key you do not have to change your target: Key Bindings, ZCommand. It sends them to the enemy under the mouse.",
		"Both sends one group after the other, so it takes a few seconds.",
		"Back to the boss: target the boss, and press the same button. Attack is not enough for a bot that has a living enemy already.",
		"Auto next: when that enemy dies, the group goes to the next one with the same name. It can find an enemy only if it is under your mouse or somebody in the party has it as a target. Move the mouse over the adds to help." },
	{ "Spells",
		"The icons at the bottom are spells you may want to ask for: Soulstone, food, portals, Time Warp, resurrection. Only those are there that your bots have already.",
		"Left click: on the one it is meant for, for example Soulstone on the healer. Right click: on your target." },
	{ "Your own characters",
		"Log in once with each of them while ZCommand is enabled, then they are on the Summon tab.",
		"Call brings one to you as a bot, Send home logs it out. It must not be logged in, and you have to be the party leader.",
		"Where it is when you log in with it: after Send home, where you called it. If you just log out without Send home, it is back where it was before.",
		"Trade tab, Bags: what it has. Right click an item: equip it, the chat tells the result. Left click: put it into a trade." },
	{ "New bots",
		"They start with Follow on, Aggressive and Flee off, if you are the leader. Follow is turned on for everyone when a new one comes. If the others all have Aggressive or Flee on, the new one gets that too." },
	{ "What the server does not let",
		"The bots do not accept trades yet.",
		"Cross, Triangle and Both work only in a fight, they do not start one. Use Attack or Pull for that.",
		"Settings of one bot, Bags and Trade target that bot. The top rows and the group buttons leave your target alone." },
	{ "The window",
		"In combat it can be opened and closed only with a key: Key Bindings, ZCommand. The tabs work in combat.",
		"/zc opens and closes it, /zc reset puts it back to its place.",
		"X at the end of a row removes the member, after a question." },
}

function Z:CreateHelpPanel(page)
	local scroll = CreateFrame("ScrollFrame", "ZCommandHelpScroll", page, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -32)
	scroll:SetPoint("BOTTOMRIGHT", -30, 8)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetWidth(357)
	child:SetHeight(10)
	scroll:SetScrollChild(child)

	local lines, last = {}, nil
	for _, part in ipairs(TEXT) do
		for i, text in ipairs(part) do
			local f = child:CreateFontString(nil, "ARTWORK", i == 1 and "GameFontNormal" or "GameFontHighlightSmall")
			f:SetWidth(355)
			f:SetJustifyH("LEFT")
			f:SetText(text)
			if last then
				f:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -12 or -5)
			else
				f:SetPoint("TOPLEFT", 0, 0)
			end
			last = f
			lines[#lines + 1] = f
		end
	end
	-- the height of the text is known only when it is there
	scroll:HookScript("OnShow", function()
		local h = 10
		for _, f in ipairs(lines) do
			h = h + (f:GetStringHeight() or 12) + 6
		end
		child:SetHeight(h + #TEXT * 8)
	end)
	self.helpLines = lines
	self:SetPageHeight("Help", 340)
end
