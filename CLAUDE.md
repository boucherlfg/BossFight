# BossFight

A Godot 4.8 game (GDScript, GL Compatibility renderer), published to GitHub Pages:
https://boucherlfg.github.io/BossFight/

## Rules (always follow)

1. **Always push on `main`.** Commit and push directly to `main`; no feature
   branches or pull requests, even if the session suggests another branch.
2. **Test every feature you add.** Add or extend `tests/test_*.gd` in the same
   commit as the feature.
3. **Run tests on CI, never locally.** Do not install or run Godot in the dev
   environment; push and read the CI result.
4. **Publish on Pages.** Every push to `main` that passes tests is exported for
   web and deployed by `.github/workflows/ci.yml`.
5. **Monitor CI as a background task.** After each push, run
   `tools/watch_ci.sh` in the background, then fix any failure and push again.

## Layout

- `scripts/` game code. Keep rules in plain classes or `step()` methods so tests
  can drive them without real input or real time.
- `scenes/main.tscn` entry scene.
- `assets/` pixel art. Never edit the PNGs by hand: change
  `tools/make_sprites.py` (Pillow), run it, and commit both. Sprites are drawn
  at 3x scale with nearest filtering.
- `assets/sounds/` is built by `tools/make_sounds.py` (CC0 packs plus
  synthesis): change the script, run it, and commit both. Rules call
  `Sound.play("name")` (`scripts/sound.gd`).
- `tests/run_tests.gd` headless runner. Test files extend `tests/test_case.gd`;
  each `test_*` method must assert at least once.
- `tests/smoke_render.gd` plays frames so that `_draw` code runs on CI. Extend
  it when adding visuals that only appear in certain states.

## Notes

- Web export uses no threads (Pages cannot send the COOP/COEP headers).
- The Godot version is pinned in the workflow (`GODOT_VERSION`); keep it in line
  with `config/features` in `project.godot`.
