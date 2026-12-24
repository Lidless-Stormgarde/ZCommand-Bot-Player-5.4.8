# ZCommand 5.4.8

Manage your playerbots with buttons instead of typing `.bot` commands. Made for the **Stormgarde** private server (Mists of Pandaria 5.4.8).

**Early version**: the server's playerbots are still in development, and so is this addon. Alternative characters are not in it yet, they come next.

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
| X | Remove from the party, after a confirmation |

## Good to know

- Changing the settings of one bot **targets that bot**, because the server works on your target. The buttons for everyone do not change your target.
- **In combat** the window can only be opened and closed with a key: set it in Key Bindings → ZCommand. You can also leave the window open.
- If a conversation window is open, close it first: the addon uses the same kind of window in the background.
- It handles a party of 5; raid groups are not supported yet.

## Chat commands

| Command | Action |
| --- | --- |
| `/zc` or `/zcommand` | Open / close the window |
| `/zc reset` | Put the window and the minimap button back to their place |

## Tested

Played on Stormgarde with a level 10 character and up to 3 bots. PvP gear and the key binding in combat were not tried in the game yet; reports are welcome.

## Credits

**Lidless**

## Feedback

Bugs, ideas and questions: please open an **issue** in this repository.
