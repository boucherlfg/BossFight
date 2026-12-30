# BossFight

Play: https://boucherlfg.github.io/BossFight/

You are an explorer facing guardians you are not meant to beat at first. Every
point of damage you deal becomes relics; spend them in the skill tree and go
back stronger.

You start at the camp outside, where a training dummy lets you try your attacks,
dashes and power. Click or tap the old man (or press 1 near him, or K) to spend
your relics, and walk through the entrance to fight. Beat a boss and go through
the door that opens. There is no way back.

1. **The Slime King's cave.** A dead slime splits into three smaller ones, three
   times over: 1 king, 3 large, 9 medium, 27 tiny. The king leaps on you and
   leaves a pool of slime that slows you; the large ones flop, spit acid and
   roll; the medium ones hop and leave trails of the same slime; and the tiny ones lunge. Only four attack at once. They hunt
   like maze ghosts: some chase, some head you off, some come from the far side
   and some circle. Walk over the core it leaves, and spend it in the skill
   tree on one power, for good: Ember, Gale or Spirit (use it with 1 or its
   button).
2. **The stone guardian of the jungle temple.** It always attacks in the same
   order: yellow charge, red slam, purple boulders. Below half health it speeds up
   and switches to a second pattern. It drops a second core, and with it you
   choose a second power (2 or its button).
3. **The Ember Tyrant's volcano.** A horned warlord on a platform over lava,
   fought from among five stone pillars. Its chain drags you to its feet and it
   bursts into flame, leaving the ground burning; its eruption spares only the
   shadow behind a pillar, which it breaks; its three imps ring you and dart
   through one at a time. Then it gathers energy from the pillars: break every
   one still standing to stagger it, or part of the floor falls for good, and
   the fifth fall leaves none. Below half health it sprouts wings, moves faster
   and dives at you from above, crushing pillars, with a cleave to follow. It
   drops a third core, for the last of the three powers (3 or its button).
4. **The Hollow Mother's haunted forest.** She drops a core too.
5. **The drowned moon temple.** A sea serpent with three heads of 60,000 health
   each. The heads take turns: a lunge, a tail slam that stays as a wall, a tidal
   wave that carries you off unless you slip through its gap, and a maelstrom
   that drags you in. A head is up only while it attacks. Every head you destroy
   brings the tide in, shrinking the floor for good, and makes the others faster
   and harder hitting.

- Skill tree: K to open it; drag or use WASD / arrows to move around, scroll or
  pinch to zoom, Space to buy
- Move: WASD / ZQSD (physical keys) or arrows
- Attack: press Space near the boss to crack your whip, once per press
- Dash: Shift (once unlocked)
- Menu: the icon in the top right, or Esc. It holds Give up (also R), Key
  bindings, Effects, Stats, Export / Import, Cheats, Sound volume and Reset
  progression
- Full screen: F8 or the icon in the bottom right corner (on iPhone, use Share,
  then "Add to Home Screen")

A controller works too: left stick or D-pad to move, A to attack, talk and
confirm, right trigger to dash, X, B and Y for the powers (B also goes back in
menus), Start for the menu, Back for the skill tree at camp and the bumpers to
zoom it.

On a phone or tablet, hold the device sideways. Drag on the left half to move,
and tap the Attack, Dash and Power buttons.

Every boss attack has a warning sound of its own, so that it can be dodged by
ear. The sounds are CC0 (see `assets/sounds/CREDITS.md`) and are built by
`tools/make_sounds.py`; there is no music yet.

The screen darkens as instant death nears: after 60 seconds (more with
upgrades) your health drains, faster and faster. Progress is saved in your
browser.
