# ZCommand 5.4.8

Manage your playerbots with buttons instead of typing `.bot` commands. Made for the **Stormgarde** private server (Mists of Pandaria 5.4.8).

**Early version**: the server's playerbots are still in development, and so is this addon.

## Installation

1. Copy the `ZCommand` folder into `Interface\AddOns\`. In a zip downloaded from GitHub it is inside the `ZCommand-Bot-Player-5.4.8-main` folder: copy the folder in it, not the outer one.
2. Restart the game and make sure ZCommand is enabled in the AddOns list.
3. Click the minimap button or type `/zc`.

## The window

One window with four tabs. **Dungeon** is the one to leave open; the window remembers the last tab, and the tabs work in combat too.

### Summon
- **+ Tank**, **+ DPS**, **+ Healer**: left click adds a bot of any class, right click lets you choose the class and the spec. The list comes from the server.
- **Gear**: PvE or PvP gear for the bots you add.
- **Your other characters**: **Call** brings one to you as a bot and invites it into the party, **Send home** logs it out and takes it out of the party. A character gets into the list when you log in with it once while ZCommand is enabled.

### Dungeon
**Everyone**
- **Attack**: every bot attacks your target. **Pull**: the tank pulls your target and the others wait for it, so it needs a tank among the bots.
- **Follow**, **Aggressive**, **Flee**: a switch for all your bots at once. Green: on for everyone, gray: off, or on for some of them only.
- Turning on Aggressive turns off Flee, and the other way round.

**Party members**: one line for each

| Button | Action |
| --- | --- |
| Name | Target it, and read its settings if it is a bot |
| Aggro, Follow, Flee | Green: on, gray: off. Click to change. |
| ... | The server's own window for the bot: talents, attack target, crowd control target |
| X | Remove from the party, after a confirmation. One of your own characters is logged out too. |

A new bot starts with Follow on, Aggressive and Flee off, if you are the party leader. If your other bots all have something else set, the new one gets the same.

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

Played on Stormgarde with a level 10 character, up to 3 bots, and a level 18 character called as a bot. Most of the spells were not tried yet, because they need higher level bots: casting was tested with Blink and Power Word: Shield. PvP gear, Stop combat, Unstuck, and the key binding and the tabs in combat were not tried in the game yet either. Reports are welcome.

## Credits

**Lidless**

## Feedback

Bugs, ideas and questions: please open an **issue** in this repository.
