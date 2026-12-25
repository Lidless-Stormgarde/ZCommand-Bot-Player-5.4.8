# ZCommand 5.4.8

Manage your playerbots with buttons instead of typing `.bot` commands. Made for the **Stormgarde** private server (Mists of Pandaria 5.4.8).

**Early version**: the server's playerbots are still in development, and so is this addon.

## Installation

1. Copy the `ZCommand` folder into `Interface\AddOns\`. In a zip downloaded from GitHub it is inside the `ZCommand-Bot-Player-5.4.8-main` folder: copy the folder in it, not the outer one.
2. Restart the game and make sure ZCommand is enabled in the AddOns list.
3. Click the minimap button or type `/zc`.

## The window

### Add a bot
- **+ Tank**, **+ DPS**, **+ Healer**: left click adds one of any class, right click lets you choose the class and the spec. The list comes from the server.
- **Gear**: PvE or PvP gear for the bots you add.

### Everyone
- **Attack**: every bot attacks your target. **Pull**: the bots pull your target.
- **Follow**, **Aggressive**, **Flee**: On / Off for all your bots at once.

### Party members
One line for each party member:

| Button | Action |
| --- | --- |
| Name | Target it, and read its settings if it is a bot |
| Aggro, Follow, Flee | Green: on, red: off, gray: not known yet. Click to change (a gray one is only read first). |
| ... | The server's own window for the bot: talents, attack target, crowd control target |
| X | Remove from the party, after a confirmation. One of your own characters is logged out too. |

### Alts
The **Alts** button opens a panel with your other characters on the realm. A character gets into the list when you log in with it once while ZCommand is enabled.

| Button | Action |
| --- | --- |
| Call | Brings the character to you as a bot and invites it into the party |
| Send home | Logs it out and takes it out of the party |
| Bags | Shows what it has (this targets it). Left click on an item: put it into a trade with you, the whole stack. Right click: equip it. |

**Known server problem (December 2026):** the bots do not accept trades. The trade window opens and the item gets into it, but the bot never accepts, so nothing changes hands, in either direction.

## Good to know

- Changing the settings of one bot **targets that bot**, because the server works on your target. The buttons for everyone do not change your target.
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

Played on Stormgarde with a level 10 character, up to 3 bots, and a level 18 character called as a bot. PvP gear, the key binding in combat and equipping an item on your other character were not tried in the game yet; reports are welcome.

## Credits

**Lidless**

## Feedback

Bugs, ideas and questions: please open an **issue** in this repository.
