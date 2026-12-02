# FriendLayer

Join a Battle.net friend's layer on WoW Forever – including a friend on the other faction, so you can find them and fight them.

FriendLayer is a fork of [Layer Anarchy](https://github.com/srhinos/LayerAnarchy) by srhinos. It keeps all of Layer Anarchy's layer swapping and hosting, and adds joining a specific friend.

**You and your friend both need FriendLayer.** Turn off other layer addons first (LayerSwap, Layer Anarchy, AutoLayer and so on): FriendLayer stays off while one of them is loaded, because two layer addons undo each other's swaps.

## Joining a friend

1. Go to the zone your friend is in. Each zone has its own layers, so a swap only works within one zone.
2. Click **Friend** and pick them from the list of friends online in WoW Forever, or type `/fl join Name#1234`. A BattleTag without the number, or the name of the character they're playing, works too.

What happens next depends on your factions.

**Same faction:** your friend's FriendLayer invites you, FriendLayer accepts, the game moves you onto their layer, and you leave the group a few seconds later. (Untick **Leave the host's group automatically** to stay grouped.)

**Other faction:** Horde and Alliance can't group, so your friend can't invite you. Instead:

1. Your friend's FriendLayer looks for players of *your* faction near them. Anyone they can see is on their layer.
2. It sends you those names over Battle.net, which reaches across factions.
3. FriendLayer asks those players for an invite through the layer networks (LayerSwap, VoidNet, Layer Hop). Any of them running a layer addon with hosting on invites you automatically, and joining their group moves you onto your friend's layer.
4. If none of them invites you, the box offers **Whisper Name (1/7)**: it fills in a polite whisper asking for an invite, and you press Enter to send it. Accept the invite when it comes.

**Checking it worked:** after a move, both of you look out for each other for a minute. When either of you sees the other's character, both boxes say *On Bob's layer* / *Bob is on your layer*. That's the only check left: since patch 1.60.1, addons can no longer read layer IDs on WoW Forever.

## What can stop it

- **The other-faction route needs players of your faction near your friend.** If none are around, FriendLayer says so; try again later or have your friend move somewhere busier.
- **Nobody might invite.** Strangers without a layer addon only invite if they want to.
- **The swap limit.** The game moves you about 10 times per zone per hour. Once a zone is used up, FriendLayer won't start a swap there.
- **Being in a group or an instance.** Leave your group first. Your friend has to be in the open world and, if they're in a group, its leader.

## Answering your friends

With **Answer friends' requests** on (the default), FriendLayer answers any Battle.net friend who runs FriendLayer and asks to join you: it invites friends on your faction, and sends friends on the other faction the names of players of their faction near you. To read nameplates of players the game would hide, it turns the matching nameplates on for half a second and then puts your settings back. Turn the option off in the options, or with `/fl answer off`.

## Commands

- `/fl` shows or hides the window
- `/fl join` opens the friend list; `/fl join Name#1234` joins that friend
- `/fl friends` lists your friends online in WoW Forever
- `/fl answer on`, `/fl answer off`
- `/fl swap` swaps to any other layer, as in Layer Anarchy
- `/fl diag` opens a report to copy into bug reports

Everything else (the networks, hosting, the layer list, the swap limit) works as in Layer Anarchy; see [its README](https://github.com/srhinos/LayerAnarchy#readme).

## Source

GPL-3.0, like Layer Anarchy. The bundled libraries (LibStub, CallbackHandler, LibDataBroker, LibDBIcon) keep their own licences.
