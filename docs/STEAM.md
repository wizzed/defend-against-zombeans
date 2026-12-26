# Steam integration

Everything the game says to Steam goes through `Platform` (`scripts/autoload/platform.gd`). Without the GodotSteam extension it uses `PlatformLocal` (achievements, stats and best times in `user://platform.json`). When the extension is installed **and** the Steam client is running, `PlatformSteam` (`scripts/net/platform_steam.gd`) switches on by itself. No other script changes.

**State today:** the Steam code has never run against a real Steam client. It was written from the GodotSteam documentation and compiles without the extension. Treat the first hookup as a test, not a formality: work through the checklist at the end.

`--nosteam` after `--` on the command line forces the local backend.

## 1. Install

1. Pay the Steam Direct fee, create the app, note the **app id**.
2. Install **GodotSteam GDExtension 4.4+** for Godot 4.7 into `addons/godotsteam/`. The project moved to Codeberg (`codeberg.org/godotsteam/godotsteam`); the Godot asset store carries the same builds. Take the newest release that lists Godot 4.4 or later. The code needs **GodotSteam 4.14 or newer**: from there `steamInitEx(app_id, embed_callbacks)` takes the app id first, and stats load without `requestCurrentStats()`. We found no build tagged for exactly 4.7, so confirm that it loads.
3. Co-op over Steam also needs the class **`SteamMultiplayerPeer`**. Its documentation says "only available in the main GodotSteam branches", so check that your download has it: `print(ClassDB.class_exists("SteamMultiplayerPeer"))`. If it is false, install the separate multiplayer peer extension from the same project. Until then "Host" quietly falls back to ENet.
4. Project Settings, **Steam > Initialization > App ID**: your app id. Leave auto-initialization and embedded callbacks **off**: `PlatformSteam` does both.
5. For runs outside the Steam client during development, put a `steam_appid.txt` holding only the app id next to the Godot executable (some builds want the project root). **Never ship it.** App id `480` (Spacewar) works for lobby tests before you have your own, but not for our achievements.

## 2. Steamworks dashboard

### Achievements

One per entry in `data/achievements.json`, **API name = `id`**, display name = `name`, description = `desc`. Icons are 256 x 256, one color and one gray version each. Add an entry to the JSON and the game picks it up; the condition language is described in `scripts/net/achievement_tracker.gd`.

### Stats (type INT, set by client)

`kills`, `wins`, `runs`, `revives`, `headshots`, `built`, `bosses`. All lifetime totals. INT stops at 2,147,483,647, which is 2,147 full runs.

### Leaderboards

Sort **descending**, display **numeric**: the score of `RunScore`, not the time. The game creates missing boards itself, but create them in the dashboard first so that you can set *Community name* and who may write.

| Name | Meaning |
| --- | --- |
| `score_1000k_1p_v3` .. `score_1000k_4p_v3` | Full run by player count |
| `score_50k_1p_v3` .. `score_50k_4p_v3` | 50,000 |
| `score_300k_1p_v3` .. `score_300k_4p_v3` | 300,000 |
| `score_5000k_1p_v3` .. `score_5000k_4p_v3` | 5,000,000, opened by a win of the million |
| the same sixteen with `_ring` before `_v3` | Surrounded |

The pattern is `score_<goal/1000>k_<players>p[_ring]_v<rules>` (`Platform.board_name`). Every board has a twin ending in `_plain` for wins without talents (`Platform.PLAIN`); such a win is sent to both. `Platform.RULES` goes up by one with every balance change that makes old scores unfair to compare, which starts empty boards. Runs with any other goal are never sent. Neither are continued runs, nor runs on a typed seed (`SeedTwist`): some seeds are kinder than others. Neither are runs in which anybody uses talents (`Talents.used()`). Client-written times can be forged. For launch, set the full-run boards to *trusted writes* only once there is a server to vouch for them; until then plan to moderate by hand. Steam allows 10 uploads per 10 minutes.

Every score carries eight details: kills of tier 1 to 5, how many of all of them fell to players, the seconds the run took, and the most guns that stood at once (`AchievementTracker._details`). They are there to show beside the score. The fastest, toughest-horde and by-players rankings are local (`Records.top`).

### Rich presence

Upload this localization file:

```
"lang"
{
	"language"	"english"
	"tokens"
	{
		"#Status"	"%status%"
	}
}
```

The game sets `status`, `steam_display`, `steam_player_group` (the lobby) and `steam_player_group_size`.

### Cloud (Auto-Cloud, no code)

Godot keeps `user://` in `%APPDATA%/Godot/app_userdata/Defend against Zombeans/` unless *Use Custom User Dir* is on. **Turn that on before launch** (`application/config/use_custom_user_dir=true`, `custom_user_dir_name="OneMillionZombies"`): changing it later loses saves.

The folder keeps the game's first name on purpose, so nobody's records disappear.

| Root | Subdirectory | Pattern | OS |
| --- | --- | --- | --- |
| `WinAppDataRoaming` | `OneMillionZombies` | `platform.json` | Windows |
| `LinuxXdgDataHome` | `OneMillionZombies` | `platform.json` | Linux, Deck |

Do not sync `settings.cfg`: graphics options and key binds belong to one machine. Quota: 1 MB, 5 files.

### Depots

| Depot | Content |
| --- | --- |
| `<appid>1` | Windows x86_64: exe, `.pck`, GodotSteam DLL, `steam_api64.dll` |
| `<appid>2` | Linux x86_64: binary, `.pck`, GodotSteam `.so`, `libsteam_api.so` |

Launch options: one per OS. Upload with SteamPipe (`steamcmd +run_app_build`) to a `beta` branch first, then promote. The version check compares `application/config/version`, so **raise it with every build that changes gameplay**; the data files are hashed as well. A separate demo gets its own app id and its own boards (100k goal).

## 3. Co-op over Steam

- `Platform.host_online()` creates a friends-only lobby, then hosts through `SteamMultiplayerPeer`. `Platform.invite()` opens the overlay's invite dialog. Accepting an invite, or "Join game" in the friends list, ends in `Net.join_with()`, including a cold start with `+connect_lobby <id>`.
- From there it is the same code as ENet: roster, version check, snapshot, horde sync. Clients only talk to the host (star), so no mesh peers are added.
- ENet on UDP port 27515 stays available for LAN and direct IP.
- Hosting shows the internet address (`NetDoor`): the router is asked by UPnP, then a public page that returns the caller's address. The port is opened in the router only when the host presses the lobby button, with a two-hour lease that is renewed, and closed when hosting ends. Steam lobbies need none of this.
- To check on real Steam: the four transfer channels (0 to 4), 1,180 byte unreliable packets, and that the host's upload holds about 1 Mbit/s per client.

## 4. Steam Input and Deck

- Controllers work natively: bindings in `Settings.PAD_BINDS`, sticks, rumble and device switching in `scripts/autoload/pad.gd`, menu navigation in `scripts/ui/pad_nav.gd`. In Steamworks pick the plain Gamepad template and opt in to Steam Input only if you want gyro (as mouse). Mouse motion keeps the pad prompts; only a key or a mouse button changes them. Buttons are drawn as Xbox, PlayStation or Nintendo buttons, by the name of the pad or the player's pick (`pad_icons`).
- Text fields call `Steam.showGamepadTextInput` through `Platform.type_text()` and fall back to the game's own keyboard when Steam says no. Untested against real Steam.
- Deck checks: native 1280 x 800, text at least 9 px tall at that size, no launcher, on-screen keyboard for the player name and the address field (`Steam.showGamepadTextInput`), glyphs that match the device, suspend and resume (a co-op client that sleeps longer than 25 s is dropped with a message; solo must survive).
- Performance on Deck: test 7,000 zombies at 40 Hz. A first start with `SteamDeck=1` sets `Settings.DECK`: `shadows` 1, `render_scale` 0.8, 40 frames a second. The same mix is the "Steam Deck" quality preset.
- The overlay pauses solo runs only. In co-op the world goes on. It needs a frame rendered to appear, so keep drawing while paused.

## 5. First hookup checklist

1. Start with the Steam client running: `Platform.backend_name` is `steam`, no warning in the log.
2. Unlock `first_blood`, see the popup. Reset with `Steam.resetAllStats(true)`.
3. Submit a time with a lowered goal, see it in the dashboard, load it back in the records screen.
4. Two machines, two accounts: host, invite, join, late join, leave, host quits.
5. Overlay in solo pauses, in co-op does not.
6. Start **without** Steam: the game runs, `backend_name` is `local`.
7. Play offline, unlock something, start with Steam: the unlock arrives.

## 6. Store checklist

- Capsules: header 920 x 430, small 462 x 174, main 1232 x 706, vertical 748 x 896, library 600 x 900, hero 3840 x 1240, logo 1280 x 720. Sizes change, so check Steamworks before drawing.
- They are drawn: `marketing/steam/`, the group photo with everybody in it. Made from the game's models by `tools/steam/buddies.py` (Blender) and `tools/steam/cut.py` (title and sizes); the big title comes from `bake_splash.tscn --big=3`.
- At least 5 screenshots at 1920 x 1080 (gameplay, no menus), one trailer that shows the horde in the first five seconds.
- Tags: Base Building, Co-op, Horde, FPS, Tower Defense, Action Roguelike, Cute, Speedrun.
- Categories: single-player, online co-op, Steam Achievements, Leaderboards, Cloud, Stats. Tick controller support only when it is real.
- Content survey (cartoon violence, no gore), age ratings, AI content disclosure: art, sound and code were made with AI tools, so the disclosure applies.
- "Coming soon" page live at least two weeks before release; build and page reviews take a few business days each.
