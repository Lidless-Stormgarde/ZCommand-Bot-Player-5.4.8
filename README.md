# ZCommand 5.4.8

Manage your playerbots with buttons instead of typing `.bot` commands. Made for the **Stormgarde** private server (Mists of Pandaria 5.4.8).

**Early version**: the server's playerbots are still in development, and so is this addon.

## Installation

1. Copy the `ZCommand` folder into `Interface\AddOns\`. In a zip downloaded from GitHub it is inside the `ZCommand-Bot-Player-5.4.8-main` folder: copy the folder in it, not the outer one.
2. Restart the game and make sure ZCommand is enabled in the AddOns list.
3. Click the minimap button or type `/zc`.

## The window

One window with five tabs, the last one is **Help** with all of this in short. **Command** is the one to leave open, in dungeons, scenarios and out in the world; the window remembers the last tab, and the tabs work in combat too.

### Summon
- **+ Tank**, **+ DPS**, **+ Healer**: left click adds a bot of any class, right click lets you choose the class and the spec. The list comes from the server.
- **Gear**: PvE or PvP gear for the bots you add.
- **Your other characters**: **Call** brings one to you as a bot and invites it into the party, **Send home** logs it out and takes it out of the party. After **Send home** the character stays where you called it; if you just log out instead, it is back where it was before. A character gets into the list when you log in with it once while ZCommand is enabled.

### Command
**Everyone**
- **Attack**: every bot attacks your target. **Pull**: the tank pulls your target and the others wait for it, so it needs a living member with the tank role. You can set a role with a right click on the portrait.
- **Call back**: calls every bot back from the fight with one click. Follow has to be on, and sometimes you have to walk farther away before they come. Your target does not change. It can be put on a key too: Key Bindings → ZCommand.
- **Follow**, **Aggressive**, **Flee**: a switch for all your bots at once. Green: on for everyone, gray: off, or on for some of them only.
- Turning on Aggressive turns off Flee, and the other way round.

**Send the DPS to your target**: for bosses with adds

Put each DPS in a group with the small button in its row, before the fight. Then in the fight:
- **Cross**, **Triangle**: that group goes to your target and stays on it, the others stay where they are.
- **Both**: both groups go to your target, one after the other. It takes a few seconds, and the enemy gets a skull at the end.
- **Auto next**: when the enemy a group was sent to dies, the group goes to the next one with the same name. The addon sees an enemy only if it is under your mouse or somebody in the party has it as a target, so move the mouse over the adds.
- **Back to the boss**: target it and press the same button. Attack is not enough for a bot that has a living enemy already.
- **With a key** the bots go to the enemy under your mouse, and your target does not change: Key Bindings → ZCommand.

It uses the raid marks: the bots go for their own mark in a fight. They do not start a fight because of a mark, for that use Attack or Pull.

**Party members**: one line for each, with the role before the name

| Button | Action |
| --- | --- |
| Name | Left click: target it, and read its settings if it is a bot. Right click: call only this bot back from the fight. |
| Aggro, Follow, Flee | Green: on, gray: off. Click to change. |
| Cross / triangle | The group of a DPS. Left click changes it, right click takes the bot out of the groups. Your target stays. |
| ... | The server's own window for the bot: talents, attack target, crowd control target |
| X | Remove from the party, after a confirmation. One of your own characters is logged out too. |

A new bot starts with Follow on, Aggressive and Flee off, if you are the party leader. Follow is turned on for everyone when a new one comes. If your other bots all have Aggressive or Flee on, the new one gets that too.

**Spells**: what you may want to ask from a bot, and it does not decide on its own. Only those are shown that the bots in your party already have at their level.
- Warlock: Soulstone (on the healer), Soulwell, Ritual of Summoning
- Mage: Conjure Refreshment, Refreshment Table, Time Warp, portals
- Shaman: Bloodlust / Heroism
- Resurrections of every class: on a dead party member

Right click casts on your target instead, where the spell needs one. Your target comes back after the click.

### Trade
- **Trade**: opens a trade with the party member.
- **Bags** (your own characters only): shows what it has. Left click on an item: put it into a trade with you, the whole stack. Right click: equip it. The chat tells you the result.

**Known server problem (December 2026):** the bots do not accept trades. The trade window opens and the item gets into it, but the bot never accepts, so nothing changes hands, in either direction.

### Player
- **Save**: saves your character now.
- **Stop combat**: takes you out of combat if you are stuck in it.
- **Unstuck**: takes you to the starting place of your race, after a confirmation.

## Good to know

- **Calling the bots back** uses `.combatstop` on each of them, because the server has no command for the whole party. It works most of the time; if somebody stays there, walk farther away and press it again.
- Changing the settings of one bot, Bags and Trade **target that bot**, because the server works on your target. The buttons for everyone do not change your target.
- **In combat** the window can only be opened and closed with a key: set it in Key Bindings → ZCommand. You can also leave the window open.
- If a conversation window is open, close it first: the addon uses the same kind of window in the background.
- A character can be called only if it is not logged in. The closed starting zones (Kezan, for example) did not let us call anyone.
- It handles a party of 5; raid groups are not supported yet.

## Chat commands

| Command | Action |
| --- | --- |
| `/zc` or `/zcommand` | Open / close the window |
| `/zc reset` | Put the window and the minimap button back to their place |

## Tested

Played on Stormgarde with low level characters, up to 3 bots, and a character called as a bot. That a bot goes for its mark and stays there was tested on training dummies; the Both and Auto next buttons were tested in simulation only. Most of the spells were not tried yet, because they need higher level bots: casting was tested with Blink and Power Word: Shield. PvP gear, Stop combat, Unstuck, and the key binding and the tabs in combat were not tried in the game yet either. Reports are welcome.

## Credits

**Lidless**

## Feedback

Bugs, ideas and questions: please open an **issue** in this repository.
