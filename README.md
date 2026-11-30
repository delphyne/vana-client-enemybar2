# vana-client-enemybar2

Enemy Bar for [vana-client](https://github.com/lenonk/vana-client): a large HP bar for your target, with more bars for
the sub-target, a focus target of your choice, and the monsters that are after your party. It is a port of the
Windower addon [enemybar2](https://github.com/AkadenTK/enemybar2) by mmckee and akaden, drawn in the look of
[xivbar](https://github.com/Windower/Lua/tree/live/addons/xivbar) by Edeon so it sits with
[vana-client-xivbar](https://github.com/delphyne/vana-client-xivbar): the same themed frames, the same text, and
fills that slide to their value.

## What it does

- **Four kinds of bar.** The target, the sub-target, a focus target, and a stack of "aggro" bars: one for each
  monster that has traded actions with your party or alliance, lowest HP first, with the ones that are asleep,
  petrified or terrorised at the end.
- **XIV Bar's look.** Each bar is one of xivbar's frames, in the `ffxiv`, `ffxi` or `ffxiv-legacy` theme, stretched
  to the bar's width, with the name and the HP beneath it where xivbar puts its numbers. The fill slides to a new
  value rather than jumping, and keeps the bar's own colour.
- **Whose it is, by colour.** A name is white when you or your party hold the claim, pink for the alliance's other
  parties, purple for somebody else, yellow when unclaimed, cyan for party and alliance members and their pets, white
  for other players, green for NPCs, grey when dead.
- **Optional extras on each bar**, all off until you switch them on:
  - the distance to it;
  - the spell, weapon skill, ability or item it is using, until it finishes;
  - who it is after: whoever a monster last acted on (while it still faces them), or a player's own target;
  - a marker when it is your target or sub-target, for picking it out of the aggro stack;
  - an icon while your party's spells have it asleep, petrified, bound or terrorised.
- **Setup mode.** `//eb setup` shows every bar with test values so you can see your settings, and lets you drag each
  one where you want it.

The bars hide during cutscenes and NPC conversations. It asks for no permissions.

> **The sub-target bar needs a client that tells mods what the sub-target cursor is on**: the `<st>` tag of
> `game.entity_by_tag` and the player's `main_target` (the `lua-subtarget-tag` branch of
> [delphyne/vana-client](https://github.com/delphyne/vana-client)). On a client without them the bar only appears in
> setup mode; everything else works.

## Commands

`//enemybar` works everywhere `//eb` does, and so do `/eb` and `/enemybar`.

| Command | What it does |
| --- | --- |
| `//eb setup` | Toggles setup mode: every bar that is switched on shows test values and can be dragged. Hold Ctrl while dragging to snap to a grid of 10 pixels. `//eb setup on` / `off` set it; `demo`, `debug` and `test` are the same word. |
| `//eb focustarget` | Makes your current target the focus target. `ft` and `f` are short for it. |
| `//eb focustarget <name>` | Focuses a player or monster nearby by name: an exact name, else the first that starts with it, else the first that holds it. |
| `//eb focustarget <id>` | Focuses the entity with that server id. |
| `//eb focustarget clear` | Takes the focus target away. |
| `//eb set pos <bar> <x> <y>` | Places a bar, in window pixels from the top left of the screen you are on. `s` is short for `set`. |
| `//eb set <setting> <bar> <value>` | Checks the value and gives you the `/lua set` line that makes the change (see Settings). |
| `//eb help` | Lists the commands. |

`<bar>` is `target` (`t`), `subtarget` (`st`), `focustarget` (`ft`, `f`), `aggro` (`a`) or `all`.

The focus target is forgotten when you log out or reload the mod.

## Settings

In the Mods window (`/lua settings enemybar2`), or with `/lua set enemybar2 <key> <value>`. The Windower addon changed
these with `//eb set`; a vana-client mod cannot change its own settings, so here `//eb set width target 500` answers
with the line to type: `/lua set enemybar2 target_width 500`.

Three settings are shared by every bar:

| Setting | Key | Default | What it does |
| --- | --- | --- | --- |
| Size | `scale` | 1.0 | The bars' size, as a multiple of the interface's own scale. |
| Theme | `theme` | `ffxiv` | The bars' art: `ffxiv`, `ffxi` or `ffxiv-legacy`, as in XIV Bar. |
| Font | `font` | `UI` | `UI` (the interface's own), `Game`, `Regular` or `Bold`. |

Each bar has its own copy of the rest; `<bar>` in a key is `target`, `subtarget`, `focustarget` or `aggro`:

| Setting | Key | Addon's name | What it does |
| --- | --- | --- | --- |
| Bar | `<bar>_show` | `show` | Shows the bar. |
| Width | `<bar>_width` | `width` | The width of the bar's frame; the fill inside is 9 narrower. XIV Bar is 460 wide (410 compact). |
| Colour | `<bar>_colour` | `color` | The colour of the bar's fill, as `[r, g, b, a]`; the alpha fades the whole bar. |
| Font Size | `<bar>_font_size` | `font_size` | The size of the name and the HP; the action and the distance are a little smaller. |
| Distance | `<bar>_show_dist` | `show_dist` | The distance, left of the bar. |
| Its Target | `<bar>_show_target` | `show_target` | Who it is after, right of the bar. |
| Target Marker | `<bar>_show_target_icon` | `show_target_icon` | A red marker on your target's bar, a blue one on your sub-target's. |
| Action | `<bar>_show_action` | `show_action` | What it is using, above the bar. |
| Held By | `<bar>_show_debuff` | `show_debuff` | The sleep, petrify, bind or terror icon, right of the bar. |

| Bar | Shown | Width | Colour | Font size |
| --- | --- | --- | --- | --- |
| Target | yes | 460 | red (255, 0, 0) | 14 |
| Sub-target | yes | 300 | dark blue (12, 50, 101) | 12 |
| Focus target | yes | 250 | violet (93, 0, 255) | 12 |
| Aggro | no | 180 | green (0, 150, 50) | 9 |

The aggro stack has three more:

| Setting | Key | Default | What it does |
| --- | --- | --- | --- |
| Bars | `aggro_count` | 6 | How many monsters it shows at most. |
| Stack | `aggro_stack_dir` | `Down` | Whether the bars stack downwards or upwards from the first. |
| Spacing | `aggro_stack_padding` | 27 | The distance from one bar to the next. |

**Matching XIV Bar.** The frames are the same art, so at the same Size a bar is exactly as tall and as heavy as XIV
Bar's, and the target bar's default width (460) makes it span XIV Bar from its left edge to its right. Until you move
it, the target bar is also centred on the screen, as XIV Bar is. Set both mods' Size to the same number.

Widths and spacing are in the addon's units (Windower's UI pixels), which the client's interface scale and the Size
setting multiply. A place (`set pos`, or a drag) is kept per account in the mod's storage as the distance of the bar's left end from
the middle of the screen and of its top from the bottom, in those same units. So the bars hold their place beside
XIV Bar on another display or at another interface size, and bars with their left ends in line stay in line. Places
kept in window pixels by 0.2.0 are converted the first time the mod loads, taken as pixels of the screen it loads on.

## What the tracking can and cannot know

The aggro stack, the actions and the icons are worked out from the actions the server sends, as the addon did. That
means:

- A monster joins the aggro stack when it acts on someone in your party or alliance (or their pets), or when one of
  you acts on it. It leaves when it dies, despawns, goes idle, or is more than 50 yalms away.
- "Who it is after" is the last one it acted on. If it turns to face someone else for a few seconds, the name is
  dropped until it acts again. It is close to enmity, not the real thing.
- The icons cover effects from spells cast while you were watching. One is cleared when the game says the effect wore
  off, when a sleeping, petrified or terrorised monster acts, or when a bound one moves.

## Install

```sh
make install
```

`make install` runs `make check` (below), then links this folder into vana-client's mods folder as `enemybar2`:
`~/.local/share/vana-client/mods` on Linux (`$XDG_DATA_HOME` if set), `~/Library/Application Support/vana-client/mods`
on macOS (`MODS_DIR=...` overrides). It is a link, so `/lua reload enemybar2` loads an edit. Then in the client:
Config → Settings → Mods, switch on **Enemy Bar**, and `/lua load enemybar2`.

The client's own target window stays as it is, and so does its bundled Target Bar mod if you have that on.

## Differences from the Windower addon

- **A monster you or your party have claimed has a white name**, where the addon's was a light red.
- **The look is xivbar's**, not the addon's flat bar. The frame is the theme's art (with its "HP" label) and is not
  tinted; the bar's colour tints the fill only, which is 8 high inside a frame 12 high. The name and the HP are two
  texts under the bar (the name after the label, in the colour of whose it is; the HP at the right end, in xivbar's
  off-white), where the addon wrote `Name: 79%` on the bar. Texts take the theme's outline. The fill slides to a new
  value at xivbar's speed, and starts at the value when the bar appears or takes another monster.
- **The sub-target bar** needs a newer client (above).
- **Settings** live in the Mods window. `//eb set pos` works as before; for every other setting `//eb set` gives the
  `/lua set` line instead of changing it. A change shows at once.
- **One font for every bar** (the Font setting), from the client's own faces, with no italic. The addon took any
  installed font per bar and drew names in bold italic. Text sizes are matched to the addon's point sizes by eye.
- **Scaling.** Everything is multiplied by the client's interface scale and the Size setting; the addon drew in
  Windower's UI pixels. The default places are the addon's, scaled the same way and kept on the screen, but the
  target bar starts centred and 460 wide (the addon's was 600) to match XIV Bar.
- **Who is in the party** comes from the client's party list and each pet's master, not from packets 0x0DD and 0x067.
  A monster's own pet counts as a monster, and a trust as a party member.
- **Facing.** "Who it is after" is dropped when the monster faces away from them. The addon's test also passed when
  the monster had its back squarely to them.
- **Effects.** The addon looked up each spell's effect, duration and what it overwrites in Windower's resources,
  which the client does not have. The port takes the effect from the game's own "is asleep" style messages, which
  give the same icons, and does not model one sleep overwriting another. It also counts Lullaby as sleep, and a spell
  that had no effect no longer counts as landing.
- **An interrupted cast** clears the action at once.
- **Setup mode** takes `on` / `off` as its first word (the addon read its third).
- **Hiding.** The bars hide during any event the client reports, where the addon watched for status 4.

## Development

| Target | What it does |
| --- | --- |
| `make check` | `luac -p` on every Lua file, `tools/check-globals.sh` (no stray globals; `lib/` may use Lua's own names only), `tools/check.py` on `mod.toml`, then the tests. |
| `make test` | `lua test/run.lua`: every `test/test_*.lua`. `lua test/run.lua tracking` runs one. |
| `make stubs` | LuaLS stubs of the client's API (`vana-client lua-stubs`) into `stubs/`, and a `.luarc.json` for the editor. |
| `make uninstall` | Removes the link. |

| File | What it holds |
| --- | --- |
| `init.lua` | The glue to the client: the events, the HUD elements of each bar, dragging, the settings, `//eb`. |
| `lib/tracking.lua` | Actions, enmity and effects from the server's actions (the addon's `actionTracking.lua`). |
| `lib/look.lua` | The name colours, the icon for what holds a monster, and setup mode's test values. |
| `lib/layout.lua` | The themes' geometry and files, where a bar's pieces go, the default places, the aggro stack, the drag grid. |
| `lib/ease.lua` | How a fill moves towards its value (xivbar's `update_bar`). |
| `lib/args.lua` | The words of `//eb`: bar names, `set`'s values and messages, finding an entity by name. |
| `img/` | The addon's marker, arrow and icons, unchanged. |
| `img/themes/` | xivbar's art, cut up by `tools/themes.py` (below). |

`img/themes/<theme>/` holds four images made from xivbar's `bar_bg.png` and `hp_fg.png`: the frame's left end with its
label (`cap_l.png`), one column of its middle, which the mod stretches (`body.png`), its right end (`cap_r.png`), and
the fill turned grey so a bar's colour tints it (`fill.png`). `tools/themes.py` remakes them from a checkout of
vana-client-xivbar beside this repo; it needs only Python. The columns it cuts at must agree with `THEMES` in
`lib/layout.lua`.

## Licence

BSD 3-clause, as both addons: see [LICENSE](LICENSE). The images in `img/` are enemybar2's, and those in
`img/themes/` are made from Edeon's xivbar art.
