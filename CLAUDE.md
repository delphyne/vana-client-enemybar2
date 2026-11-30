# Working in this repo

- The repo root is the mod folder (`mod.toml`, `init.lua`, `img/`). `make install` links it into the client's mods
  folder (`~/.local/share/vana-client/mods/enemybar2` on Linux,
  `~/Library/Application Support/vana-client/mods/enemybar2` on macOS), so an edit is live after
  `/lua reload enemybar2` in game; tell the user when one is needed.
- `make check` before handing over: Lua syntax and stray globals on every Lua file, `tools/check.py` on `mod.toml`
  (setting `values` / `options` lengths, at most 201 values in an `int` / `number` row, no command named `lua` or
  `mods`), then the tests. The host's Lua may be 5.5; the client runs 5.4: avoid 5.5-only syntax.
- Keep logic that does not need the client in `lib/` (Lua's own names only; check-globals enforces it) with tests in
  `test/test_*.lua`; `init.lua` is the glue to the client's API, and `test/test_init.lua` runs it against stand-ins
  (`test/world.lua` is the small zone the tests share).
- The API is vana-client's: `../vana-client/docs/modding/reference/` (our fork, delphyne/vana-client; upstream
  lenonk/vana-client). Settings are read-only from Lua (`settings.get`), which is why `//eb set` only places bars.
- The per-bar settings in `mod.toml` are four copies of one block (target, subtarget, focustarget, aggro): change
  all four together.
- The Windower addon (github.com/AkadenTK/enemybar2; a checkout is at `../windower-Lua/addons/enemybar2`) is the model
  for behaviour and its messages; the README lists where the port differs. The marker, arrow and icons in `img/` are the
  addon's, unchanged, and `LICENSE` carries its notice: keep both.
- The look is xivbar's (`../vana-client-xivbar`; the user asked for enemybar2 to "look and feel like xivbar" while
  keeping what it does). `img/themes/` is made by `tools/themes.py` from that repo's `themes/`: do not edit those
  images by hand, and keep the tool's columns and `THEMES` in `lib/layout.lua` in step. `lib/ease.lua` is xivbar's
  with `target` clamped; `LICENSE` carries xivbar's notice too.
- A bar's place is kept in `storage.account.pos` as `{ dx, dy }`: its left end from the middle of the screen and its
  top from the bottom, in UI units times Size (`layout.anchor`), so it holds on any display (the user plays on two
  and wants the bars' left ends in line, not each bar centred). `{ x, y }` entries are 0.2.0's window pixels, converted
  on load. The place (`//eb set pos` takes window pixels) is the top left corner of an ffxiv frame; the fill starts 4
  in and 2 down in every theme, so changing the theme does not move the fills. A Width setting is the frame's
  (fill + 9); `init.lua` turns it into the fill's width, which is what `lib/layout.lua` works in. The target bar
  defaults to 460 wide and centred because the user wants it to span xivbar (frames at 11 to 470 of its 472) at the
  same Size.
- The sub-target bar needs a client with `game.entity_by_tag("<st>")` and `game.player().main_target`: our fork's
  `lua-subtarget-tag` branch (not upstream yet). Without them `subtarget()` in `init.lua` gives nil and the bar only
  shows in setup mode. While the 3D sub-target prompt is up, the client's `game.target()` is the prompt's pick, so
  the target bar reads `main_target` then.
- Nothing here has been seen in the game yet: the text sizes and places were worked out from the addons' numbers, not
  from a screenshot. The first things to check on screen are the name and HP texts against the label and the bar.
- The sibling ports (`../vana-client-xivbar`, `../vana-client-pop`, `../vana-client-randommount`,
  `../vana-client-ahbuddy`) share this layout: keep the Makefile, `tools/` and `test/run.lua` in step.
- The client logs to `vana-client.log` in its data folder (Lua errors included).
