# VR Action Wheel

Room-scale action menu for Home: Equestria 0.3.3.5-maredev. Click the left stick, tilt toward a wedge, and let the stick return to centre to select. Click again to dismiss. If you open it while walking, centre the stick once to arm selection.

The seven wedges open the briefcase, five quick slots, wardrobe, pony actions, map, saved games, and actions registered by other mods. The centre shows the weekday, day and clock. The five numbered slots share the briefcase inventory. Choose a filled slot to equip or swap an item in your right hand. Choose an empty slot to store the item held there. Tab, Left/Right and Enter can also operate the wheel in room-scale play.

The wheel takes over the left stick click and wrist menu gestures. The controller menu button still opens Settings. Installing **VR Interaction Fixes** adds Pick up, Bridal carry and Put down to the Ponies menu when its grabber is available. The optional Vinyl Party mod supplies its own DJ actions.

## Install or upgrade

1. Download **vr_action_wheel.pck** from the [latest wheel release](https://github.com/ponywizard/vr-action-wheel/releases/latest).
2. In the game, open **Settings → Mods → Open mods folder** and put the pack there. If you have the combined 0.4.0 playtest, replace its pack.
3. Restart the game. Click the left stick to open the wheel.

For **Pick up**, **Bridal carry**, and **Put down** on the Ponies menu, also install [VR Interaction Fixes](https://github.com/ponywizard/vr-interaction-fixes/releases/latest). The wheel works on its own, and you can switch each mod independently in **Settings → Mods**.

## Add an action

Register the `vr_action_wheel.actions` filter with the game's Mods autoload. The wheel asks for the list whenever **Mod actions** opens and passes the current world as `context.game`. This also works when the provider starts before the wheel. An entry-only provider can register conditionally to keep supporting older game versions.

```gdscript
func _ready() -> void:
	if get_parent().has_method("add_filter"):
		get_parent().add_filter("my_mod", "vr_action_wheel.actions", _actions)

func _actions(rows: Array, context: Dictionary) -> Array:
	if context.game == game:
		rows.append({"id": "my_mod.place", "label": "Place booth", "run": _request_placement})
	return rows
```

Use a unique, namespaced string ID, a short label and a zero-argument Callable. Omit unavailable actions. The wheel skips duplicate IDs, malformed rows and dead callbacks, and paginates lists over six items. It closes before invoking an action. The provider should recheck availability and queue physics work on its own physics tick. Mods removes a switched-off provider's filter.

## Build and check

The standalone wheel comes from the 0.4.0 playtest at game commit `ceeeb442`. Version 0.5.1 moves its wrist gesture overrides onto the wrist script so VR Interaction Fixes can handle item grabs while the briefcase is open. Run these commands from this repository, with the matching game source checkout and Linux export selected in your shell.

```sh
python3 tools/build_pack.py --game-source "$GAME_SOURCE" --godot "$GAME_EXPORT/HomeEquestria.x86_64"
python3 tools/check_pack.py "$GAME_EXPORT" --worlds
python3 tools/check_pack.py "$GAME_EXPORT" --companion "$FIXES_PACK" --worlds
```

The builder writes the wheel into the local dist directory. The checks use a temporary user profile. Add `--dj "$DJ_PACK"` to exercise booth placement and pack-up with the optional provider. For a packaging check only, use `--load-only` in place of `--worlds`.

For headset testing, open the wheel while walking, then select after re-centring. Equip and swap briefcase items. Open the map and return to play. With both mods enabled, pick up a pony, change carry pose, hand the hold back to a physical grip, and put the pony down.
