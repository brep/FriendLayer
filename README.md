# FriendLayer

![FriendLayer](.github/hero.png)

WoW Forever splits busy zones into layers, and you only see the players on yours. Finding a friend means landing on the same layer, which is easy when you can group with them and impossible when they're on the other faction.

**FriendLayer puts you on a Battle.net friend's layer in one click, whether they're Horde or Alliance.** Questing together, or hunting your Horde friend through Ashenvale.

![The Friend menu in game](.github/screenshot-friend-menu.png)

*In game: the **Friend** button lists your Battle.net friends online in WoW Forever, with their character, faction and zone.*

It's a fork of [Layer Anarchy](https://github.com/srhinos/LayerAnarchy) by srhinos, so everything Layer Anarchy does (one-click swaps through every layer network, hosting, going back to a layer you've been on) is still here.

## How it works

![How FriendLayer gets you there](.github/how-it-works.png)

**Same faction.** Your friend's FriendLayer invites you, yours accepts, and joining the group moves you onto their layer. You leave the group a few seconds later.

**Other faction.** Horde and Alliance can't group, so your friend can't invite you. But anyone your friend can *see* is on your friend's layer, and an invite from any of them would move you there. So:

1. You ask your friend over Battle.net, which reaches across factions.
2. Your friend's FriendLayer reads the nameplates of players of your faction around them.
3. It sends you their names, and FriendLayer asks them for an invite through LayerSwap, VoidNet and Layer Hop. Players running a layer addon with hosting on invite you by themselves.
4. If none of them runs a layer addon, FriendLayer opens **Players near Bob**: one row per player, each with a chat button. Clicking it whispers that player *"[FriendLayer] Hey, do you mind inviting me to your group for a second so I can join your layer?"* (on live realms the game doesn't let addons send chat, so the whisper is filled in and you press Enter). FriendLayer never invites anyone itself. They have to invite you, because whoever joins a group is the one moved to the other's layer. Accept their invite and you're there.

![Players near Bob](.github/players-near.png)

**Knowing it worked.** WoW Forever no longer lets addons read layer IDs, so FriendLayer checks the only way left: after the move, you and your friend look out for each other for a minute. As soon as either of you sees the other, both of you get **"You're on Bob's layer!"** in the middle of the screen, in chat and with the raid warning sound.

## Install

Both you and your friend need FriendLayer.

1. Download the latest `FriendLayer-*.zip` from [Releases](https://github.com/brep/FriendLayer/releases). The green **Code → Download ZIP** button doesn't work: that copy is missing the libraries the release adds.
2. Unzip it into `World of Warcraft\_forever_\Interface\AddOns\`, so you have `AddOns\FriendLayer\FriendLayer.toc`.
3. **Turn off any other layer addon** (LayerSwap, Layer Anarchy, AutoLayer, Bulo Layer Forever and so on). Two layer addons answer the same invites and undo each other's swaps, so FriendLayer stays off while one is loaded, and its box has a button that disables the other one for you.

## Joining a friend

1. **Go to your friend's zone.** Each zone has its own layers, so this only works inside one zone. If you're elsewhere, FriendLayer tells you where they are.
2. **Click Friend** in the FriendLayer box and pick them. The list shows your Battle.net friends online in WoW Forever, with their character, faction and zone. Or type `/fl join Bob#1234`: a BattleTag without the number, or their character's name, works too.
3. **Wait a few seconds.** The box shows what's happening: *Asking Bob…*, *Bob is inviting you*, *Asking 3/7 near Bob*, then *Moved* and *Looking for Bob…*.
4. **Done** when you see *You're on Bob's layer!*

Your friend doesn't have to do anything. Their FriendLayer answers by itself, and tells them in chat when you're on their layer.

### When it doesn't work

| The box says | What to do |
|---|---|
| *No answer from Bob – do they have FriendLayer on?* | Your friend needs FriendLayer installed and on, with no other layer addon loaded. |
| *Bob is in Felwood – go there first* | Travel to their zone and try again. |
| *No Alliance players near Bob – try again soon* | Nobody of your faction is near your friend right now. Try again in a bit, or have them move somewhere busier. |
| *No one near Bob invited you* | Nobody near them runs a layer addon. In **Players near Bob**, click the chat button next to a player (press Enter if the whisper is filled in), and accept their invite if they send one. Closed the list? **Players near Bob** in the box opens it again. |
| *Capped in Ashenvale* | The game moves you about 10 times per zone per hour. Wait, or meet in another zone. |
| *Leave your group first* | You can't be grouped when you start. Your friend can be in a group only if they lead it. |
| *Moved, but couldn't spot Bob* | You may have been moved but be out of sight of each other. Ride closer and look. |

## Options

Open them with the cog in the box.

- **Answer friends' requests** (on): answer Battle.net friends who use FriendLayer and ask to join you. To see players the game would hide, it turns their nameplates on for half a second and then puts your settings back. Also `/fl answer on|off`.
- **Alert when you meet a friend** (on): the message in the middle of the screen and the sound. Off: only the box and chat say so.
- **Leave the host's group automatically** (on): untick it to stay in your friend's group after the move.
- The rest are Layer Anarchy's: hosting, accepting invites, sounds, lock, minimap button.

## Commands

| Command | |
|---|---|
| `/fl` | show or hide the box |
| `/fl join` | open the friend list |
| `/fl join Bob#1234` | join that friend |
| `/fl friends` | list your friends online in WoW Forever |
| `/fl answer on`, `/fl answer off` | answer friends' requests or not |
| `/fl swap` | swap to any other layer, as in Layer Anarchy |
| `/fl diag` | a report to copy into a bug report |

The key bindings (under FriendLayer in the game's Keybindings) cover Swap, show or hide, and controller focus.

## Privacy

FriendLayer only talks to Battle.net friends who ask it something, and only sends them your character name, faction and zone, plus the names of players of their faction near you when they're on the other faction. Turn off **Answer friends' requests** to answer nobody.

## Source

GPL-3.0, like Layer Anarchy. The bundled libraries (LibStub, CallbackHandler, LibDataBroker, LibDBIcon) keep their own licences. The images are rendered from the HTML in [.github/art](.github/art).

Bugs and ideas: [Issues](https://github.com/brep/FriendLayer/issues).
