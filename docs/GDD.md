# Event Horizon Pong: game design document

> Working title. Status: **M4, polish and release** (see `docs/ROADMAP.md`) · Engine: Godot 4.8+ · Target: iOS / Android (portrait), desktop & web for dev builds.

## 1. One-liner

Pong where the paddles are black holes. You never touch the ball. You bend spacetime to sling a comet past your opponent, and your gravity travels at a finite speed, so it lags behind you.

## 2. Design pillars

1. **Real physics is the gameplay.** Every mechanic maps to a real concept (Newtonian gravity, the finite speed of gravity, event horizons, gravitational waves, relativistic jets). We exaggerate scales but never invent rules that contradict the concept.
2. **Readable at a glance.** The spacetime grid *is* the UI. Dents show gravity, ripples show waves and ghost rings show delay. A player should learn the physics by watching it.
3. **Short, skill-based rallies.** A point lasts 5 to 20 seconds. Mastery comes from timing and positioning, not stats or grinding.
4. **Nerdy, not academic.** Tooltips and level intros teach one real idea at a time with a wink ("Gravity isn't instant. Neither is your apology.").

## 3. Target audience & platform

- Players who like physics toys, puzzle-action and "one more round" arcade games (ages 12+).
- Mobile first, with one-thumb control, portrait, sessions of 2 to 5 minutes, playable offline.
- Desktop and web builds come second, for development, trailers and a free browser demo.

## 4. Core loop

```
Serve → steer your black hole → comet curves through both gravity wells
     → (a) comet crosses a goal line → point
     → (b) comet gets close to a hole → captured into its disk → aim → SPIT → rally continues
→ first to N points wins the match → rewards / next level
```

## 5. Mechanics

All numbers are the current tuning in game units (field ≈ 11 × 19 units). They live in `config/default_sim_config.tres` (`SimConfig` resource) and are expected to change during tuning.

### 5.1 Field

- Portrait arena, width `2 × half_width` (11.2), goal lines at `z = ±goal_z` (±9.6).
- Side walls bounce the comet (restitution 0.92).
- Player owns the bottom half, opponent the top. Each black hole is confined to its **zone** (player `z ∈ [3, 8.6]`, AI `z ∈ [-8.6, -1.5]`).

### 5.2 Black holes (paddles)

| Property | Rule | Value |
|---|---|---|
| Gravity | `a = G·M·r / (r² + ε)^1.5` (softened Newtonian) | G = 1.5, ε = 0.03 |
| Base mass | `M₀` | 40 |
| Event horizon | `r_s = k·M` (Schwarzschild radius ∝ mass) | k = 0.009, so 0.36 at base mass |
| Top speed | `v_max · (M₀/M)^0.7` (heavier = slower) | player 8, AI 7 |
| Disk gas loss | excess mass decays toward `M₀`, because leftover gas from captured comets blows out of the disk (disk winds and radiation) | 3 % of excess / s |

The hole follows a target point (finger / mouse / keys) with acceleration limits so movement has weight.

### 5.3 Finite speed of gravity (the core mechanic)

- Changes in a hole's field propagate outward at speed `c` (16 units/s, deliberately slow).
- **Physics lab** (match settings, off by default) lets the player choose `c` from 10 to 30. The slider starts at the game's own value (16). Real gravity travels at light speed, so a higher `c` is closer to Newton's instant pull and the comet feels each hole where it is now. A lower `c` means more lag. The slider stops at 10, because the delayed-position solve needs `c` above the hole speeds (player 8).
- The comet is pulled toward the hole's **retarded position**, which is where it was `distance / c` seconds ago, and feels its retarded mass.
- Each hole's history is stored in a fixed-step ring buffer. Three fixed-point iterations solve the retarded position.
- **Readability:** a ghost ring shows where the comet currently "feels" each hole. The grid dent trails a fast-moving hole.
- **What a skilled player does with it:** fake one way, and the comet still falls toward where you *were*. Pull away right before a close pass, and you fling the comet ("lag sling").
- **Newtonian levels** (`SimConfig.instant_gravity`): Newton's gravity is the limit of infinite `c`, so there is no delay (the retarded position is the current one) and no ghost ring.

### 5.4 Accretion disk, capture and spit

Nothing comes back out of an event horizon, so the comet never crosses one. It is caught just outside, circling in the hole's accretion disk, and leaves along a jet. (Code and config still call the capture "swallow".) With `SimConfig.horizons` off there is no horizon and no capture. Each hole is a Newtonian body like a star, its mass spread over `body_radius` (0.25 by default), and the comet flies through it (Plummer softening). The view drops the photon ring and the disk and draws the core in the hole's colour at its usual size.

Without a horizon the speed cap becomes an energy cap. Far from every mass the comet moves at most `max_speed`. It speeds up as it falls into a well and slows as it climbs out, as energy conservation says. A plain speed cap threw that energy away deep in the well, so the comet could never climb back out and stayed bound to the hole (found in playtest).

Realistic flybys bend a fast comet only a little (deflection ∝ G·M / (b·v²)), so chapters 1 and 2 use slightly stronger gravity (`g_constant` 1.75, default 1.5) and slower comets (`max_speed` 8, default 15). They also use a wider body (`body_radius` 0.35), so a close pass bends the comet without trapping it, and a player zone that starts nearer the centre (z from 1.5 instead of 3). With a close pass a still hole can turn a full-speed comet by more than 45° (checked by `tests/unit/test_newton.gd`). The wells in these chapters have mass 15.

- If the comet comes closer than `1.1 · r_s` to a hole's *current* position (local, no delay), it is **captured**. It circles in the disk, drawn at its outer rim (3.1 `r_s`). It starts from the side it came in on and keeps the direction it was already going round the hole (conservation of angular momentum), so it can circle with or against the disk.
- A capture scores no point. The hole gains 10 mass (max 110) and emits a strong gravitational wave. Real physics: a mass orbiting close to a hole pulls along with it, so from outside the pair acts as one heavier mass (stronger pull, bigger horizon).
- While the hole holds the comet, the accretion disk spins up and an aim line shows the jet direction. Aim by moving sideways (`angle = clamp(v_x · 0.1, ±0.75 rad)`).
- **Spit** (release touch, click or Space, or automatically after 2.5 s): the comet is flung out along the jet at 11 units/s from `1.2 + 0.022·(M−M₀)` units out, so it always escapes. The hole sheds 6 mass, keeping 4 per capture, and cannot recapture the comet for 0.4 s. Real physics: jets are launched from the disk, never from inside the horizon, and a body caught that close is torn by tidal forces. In real tidal disruptions about half the debris stays bound to the hole, which is the 4 left in the disk.
- That heavier holes are slower is a game rule (a real hole's speed doesn't depend on its mass). It makes mass a cost.
- Capturing is meant as a risky choice. It gives control at the cost of mass (slower, bigger horizon). The spit (11 units/s) is slower than a good slingshot (up to 15) on purpose. A spit is the safe, easy-to-return shot and a sling the scoring one, so capturing every comet does not win. In AI-vs-AI duels on 2026-12-14, an AI that always captures played Normal. Its share of points fell from 21 % to 9 % when the spit speed went from 13 to 11. A spit speed of 9 took it to 1 % but made rallies twice as long.

### 5.5 Gravitational waves

- Emitted on capture (amp 0.9), spit (0.55), goal (0.6) and sharp jerks (0.12, 0.3 s cooldown).
- Travel at `c`, rendered as ripples on the grid. By default they are **only visual**: they distort what they hit (below) but change no path. They push the comet only when `wave_kick` is above 0 (below).
- A wave is felt when it **arrives**, not when it is emitted. The view shakes when the front passes the player's hole, weaker the farther it travelled, so a capture at the far end shakes the screen about a second later. LIGO's detectors also register the strain when it reaches them.
- A passing wave **distorts** the holes, the comet's head and the wells. Each one is stretched sideways (across the wave's travel) while it is squeezed vertically, then the other way round, and the swing dies away in about half a second. Nothing changes along the direction of travel, and the hole that sent the wave is not distorted by it. The pull and the capture radius stay the same. Tuned with `wave_strain`, `strain_frequency` and `strain_decay`. Real physics: gravitational waves are transverse, and the + polarization stretches one axis across the travel by the same share as it squeezes the other. Free particles come to rest once the wave has passed, but a solid body keeps ringing (the idea behind Weber's bar detectors) and so does a black hole (its ringdown). This is hugely exaggerated, because the waves LIGO measures change lengths by about one part in 10²¹, and slowed down so that it can be seen.
- With instant gravity (Newtonian levels) there are no waves, because Newtonian gravity carries no radiation.
- With `wave_kick` above 0 (off by default, on in the daily Wave storm, planned for the Waves chapter) a passing wave pushes the comet down the ripple's slope. Real physics: a gravitational wave stretches and squeezes space, and the comet rides that strain. This is exaggerated, because real strain moves test masses relative to each other, not a single free mass.
- Planned: × polarization (the same pattern turned by 45°), and the quadrupole rule (only accelerating, asymmetric mass radiates).

### 5.5b Gravity wells

A **well** is a fixed mass on the field (a planet, a star, a dead black hole). It pulls the comet with the same softened Newtonian law as a hole (softening = its radius²) and dents the grid like a hole does. The holes steer around it and are not pulled. It has no horizon, so the comet is never captured by it. Campaign levels place up to four of them in the neutral band between the two hole zones, away from the serve point.

Real physics: a mass that never moves has a static field, so the delayed position is its current one. Finite `c` only matters for moving masses. In a Speed-limit level the planet's dent never lags, but the holes' dents do. The AI plans around wells with the same pull. Orbiting wells (which would lag) and wells that capture are later ideas.

### 5.6 Comet

- Speed clamp `[3, 15]` units/s (slow comets get a gentle boost so rallies never stall).
- Serves from the centre at 6 units/s toward the player who conceded, 0.8 s into the match and 1 s after each goal. With `auto_serve` off (the tutorial) the comet waits until a controller asks for a serve toward a given hole.
- A short, widening tail shows its recent path; the comet rides the spacetime sheet visually.

### 5.7 Opponent AI

- **Planner AI:** every 0.12 s (Hard) to 0.45 s (Easy) it simulates the next 1.4 to 1.6 s for ~66 candidate target points (grid over its zone + ring around the comet), using the same retarded-gravity physics, assuming the opponent stays still. The candidates are scored a slice per physics tick, so the new target applies up to one think interval later.
- Conceding carries a big penalty. Capturing the comet is scored per difficulty (`capture_score`): Easy avoids captures, Normal and Hard take them when that beats a risky deflection. Comet velocity and position toward the opponent's goal earn a reward, and travel distance has a small cost.
- Difficulty knobs: planning interval, horizon length, candidate count, max speed, aim noise, reaction delay, capture score.
- Prototype benchmark: returns ~95 % of balls against a skilled opponent, so the game needs difficulty tiers.

## 6. Game modes

| Mode | Description | Milestone |
|---|---|---|
| Tutorial | 3 short lessons (steer, slingshot, spit), each ending in a physics fact card, then a "Heavier holes" card with no task. It says that a captured comet adds mass, which means a stronger pull and a bigger horizon but a slower hole, and that the leftover gas in the disk slowly blows away. The comet comes only when a lesson asks for it, and in the slingshot lesson it waits until the instruction can be read and then flies past beside the hole. The opponent hole stays parked. The steering lesson confirms the first movement and counts any dragging. Goals are announced but not counted, and the score and masses are hidden. Catching the comet in the slingshot lesson says so and how to let it go. Starts by itself the first time the game opens (marked seen on launch, so quitting it does not bring it back). The Tutorial button on the main menu replays it. | M2 |
| Quick match | vs AI, first to 7 (3, 5, 7 or 11 in the match settings) | M1 |
| Physics lab | match setting to pick the speed of gravity `c` (10 to 30) | M2 |
| Campaign ("Curriculum") | ~30 levels introducing one concept at a time | M3 |
| Local versus | 2 players, one phone, top/bottom halves. Both holes are identical (same speed, zone depth, mass rules), so the match is the symmetric two-body problem and only skill differs. P1 sits at the bottom, P2 at the top. | M2 |
| Daily anomaly | one curated anomaly per UTC day (below), vs the Normal AI, first to 5, three star goals; the serves are seeded from the day so scores compare. The best stars per day are kept. The result panel has Retry and no Next. | M4 |
| Online versus | rollback netcode (network delay suits the theme) | stretch |

### Daily anomaly pool

Nine anomalies, each one modifier on the default rules and each with its physics line on the intro card. The day picks one (a shuffled order per cycle, never the same twice in a row). Every anomaly has the goals win, win by 2 and win by 3.

| Anomaly | Change | Real idea |
|---|---|---|
| Slow light | `c` = 10 | Gravitational changes spread at the speed of light, so a slower gravity would make every pull arrive even later. |
| Fast light | `c` = 30 | Newton imagined gravity acting instantly, and the faster it travels, the closer the game gets to his picture. |
| Heavyweights | base mass 60, cap 140 | A more massive body bends spacetime more, so it pulls harder, and it takes more force to move it. |
| Featherweights | base mass 25 | A light body bends spacetime only a little, so it is quick to move but barely bends the path of the comet. |
| Strong coupling | `G` = 3.0 (twice the default) | Newton's constant G sets how strongly mass pulls on mass, so in a universe with twice the G every pull would be twice as strong. |
| Wave storm | wave kick 1.0 | Gravitational waves are ripples of strain in spacetime that stretch and squeeze whatever they pass through. |
| Hungry holes | capture factor 2.0 | A thick accretion disk reaches far beyond the horizon, so the hole catches the comet from farther out. |
| Binary wells | two masses of 25 at (±3, 0) | Two masses close together bend spacetime into a double well, as in a binary star system. |
| Newton's day | instant gravity | In Newton's gravity the pull acts instantly across any distance, so there is no delay and no gravitational waves. |

The values are a starting point for playtest. Every one is checked by `tests/unit/test_daily.gd` against the physics limits (c above the hole speeds and `c_min`, delay inside `history_seconds`, base mass below the cap).

### Campaign outline (one concept per chapter)

1. **Newton.** Instant gravity, no horizon. Learn slingshots.
2. **Speed limit.** Finite `c` turned on, ghost rings introduced.
3. **Horizons.** Capture and spit, the disk outside the horizon, jets.
4. **Disk gas.** Mass management, small vs. big holes.
5. **Waves.** Waves push the comet. Bait opponents into ripples.
6. **Binaries.** Orbit a companion mass to emit waves on purpose (quadrupole weapon).
7. **Spin.** Kerr black holes drag space around them (frame dragging curves shots).

Each level has a short intro card with the real physics fact, one modifier and 3 star goals (win, win by 3+, win without capturing).

M3 ships chapters 1 to 3 with four levels each. Wells appear in three of them:

| Level | Wells |
|---|---|
| 1.3 A moon | one, mass 15, at (2.5, 0) |
| 2.3 Still planet | one, mass 15, at (−2.8, 0.8). Its dent never lags while the holes' do |
| 3.3 Binary field | two, mass 25, at (±3, 0) |

The main menu's Campaign button opens level select, one section per chapter with a button per level (`1.2  Narrow tube  ★★☆`, a filled star for each goal met). A level opens once the one before it, in campaign order across chapters, has at least one star. The first is always open. Starting a level shows a card (the chapter's intro first, on the chapter's first level only, then the level's physics fact with a Play button) and the game waits behind it. A retry skips the cards. When the match ends the result panel lists the three goals lit or dim for this match, with Next (when the following level is open), Retry and Menu. Menu returns to level select.

Goal 1 is always a win, every goal needs a win (a loss earns no stars), and the best result per goal is kept across attempts. Goal kinds are a win, a winning margin (e.g. "Win 5-0"), and a cap on how many times the player captured the comet (only in chapter 3, where a capture is possible).

## 7. Controls

- **Touch (primary):** drag anywhere to set the hole's target. The hole sits a little above the finger and slightly to its left, so the thumb doesn't hide it; the **Left-handed** setting mirrors that to the right. Lift finger = spit when holding.
- **Mouse:** move = target, click/release = spit (mouse is mapped to touch emulation).
- **Keyboard:** WASD / arrows move, Space = spit. In local versus the bottom player (P1) uses the arrows and Enter, the top player (P2) WASD and Space.
- **Local versus touch:** each player drags in their own half of the screen. A finger only steers the hole whose half it touched down in. The top player's hole sits ahead of their finger, toward the bottom, as if the screen were turned around. Haptics treat both holes as the holder's, so every goal buzzes as a goal for.
- Haptics (felt from the player's side, off in the Settings screen): a faint tick when the comet escapes a close pass by your hole (a near miss of the capture radius), heavy on your capture, short and crisp on your spit, a firm buzz for your goal, a long dull one for a goal against, and a strong or long-faint pulse when the match is won or lost. AI captures and spits don't vibrate. With no event horizon (the Newton and Speed-limit chapters) nothing can be captured, so the capture radius is 0 and there is no near-miss tick, which is intended. Pulses live in `config/haptics/default_haptics.tres`.

## 8. Presentation

- **Visual style:** dark space, neon line-art spacetime grid, additive glow (bloom). The grid goes from purple to gold with depth. Its lines are drawn anti-aliased in the fragment shader and fade to an average glow where cells get smaller than a few pixels. Orange = player, cyan = opponent.
  The Settings screen has a "Colour-blind safe colours" option. Orange against cyan is already
  safe under protan, deutan and tritan vision, so the holes keep their colours. The option fixes the two
  pairs that were not safe. The grid's deep end goes from gold to pale violet and the comet's
  coma from pale green to cream, so a well, the comet and either hole stay apart.
  `tests/unit/test_palette.gd` simulates the three kinds of colour blindness (Machado 2009) and
  fails if any of those pairs drops under a CIE76 difference of 40.
- **Black holes:** black core, white photon ring, spinning coloured accretion disk, scale ∝ mass. The disk shader models a thin disk. Its temperature is ∝ r^-3/4, so it is brighter and whiter towards the inner edge and the colour of the hole towards the outer one. Spiral streaks wind round and turn (faster while holding the comet). Doppler beaming makes the side moving towards the camera brighter and the receding side dimmer.
- **Lensing hint:** a soft, faint glow ring just outside each disk (the Einstein ring), strongest at its middle and fading out on both sides so it never reads as a boundary or a grid line. Real physics: a mass bends the light of what lies behind it, and the light from directly behind it forms a ring.
- **Comet:** a captured comet stays visible, circling small in the holder's disk. White nucleus in a pale green coma (real comas glow green from diatomic carbon) with a short dust tail that widens and fades behind it. A long thin trail read as a squiggle, so the tail is short and broad.
- **Camera:** fixed, tilted ~60°, auto-fits the field to any aspect ratio and keeps it below the HUD text at the top. It shakes briefly when a gravitational wave reaches the player's hole (§5.5). Touches ignore the shake. The Settings screen has a "Screen shake" toggle (reduce motion) that turns it off.
- **Audio:** cinematic and slow, not chiptune. Sounds are designed in code and rendered offline (`just sounds`, ADR 0005).
  - **Score.** A 96 s organ score in the style of *Interstellar* loops under the match. It has three 32 s phrases in A minor at 60 BPM. "Dust" is sparse (soft pipe organ, a slow piano melody, glass bell accents). "Docking" adds a pulsing organ ostinato, a ticking clock and a strings countermelody. "Horizon" is the climax (16th-note ostinato, full organ, a low brass swell, strings carrying the theme an octave up) and thins out before the loop restarts. A quiet A1 sub pedal holds the tonal centre throughout.
  - **Hum.** Each hole adds a soft hum, a 4 s loop on A2 made of the ringdown's tone with a sub, slow beating partials, faint quasi-normal overtones and a faint accretion-disk shimmer. Its pitch is ∝ 1/M like a black-hole ringdown. At base mass the player's hum is the score's tonal centre (A) and the opponent's its fifth (E). As a hole grows, its hum sinks below the music (a softened exponent keeps it audible on phone speakers).
  - **Capture** plays a gravitational-wave chirp from the real inspiral law (f ∝ (t_c − t)^(−3/8), amplitude ∝ f^(2/3)) layered with a sub and harmonics. It merges in a thump and a burst of noise into a phase-continuous ringdown whose quasi-normal overtones die faster than the fundamental, with a shimmering reverberant tail. A pre-capture chirp as the comet spirals in is a later idea.
  - **Spit** is the comet leaving in the accretion-disk jet, a soft falling "ptoo" with a bright noise burst sweeping down (the jet), a small sub kick and a few glints in the tail.
  - **Goal** is a sub-bass impact with a closing brass swell.
  - **Menu theme.** The menu has its own 76.8 s theme (50 BPM, A minor, four 16-beat sections: Arrival, Tide, The wave, Receding). A distant clock ticks on every beat and never stops, under a low drone that builds into organ, cello pulse, strings and a wave-like noise swell, then recedes. The piece is about gravitational time dilation, since near a black hole one tick costs much more time far away.
  - **Waves** play a dark noise whoosh with a swept low tone, whose loudness is ∝ wave amplitude (gravitational-wave strain). The + polarization alternately stretches and squeezes space, heard as an amplitude wobble that alternates between two tones.
- **Menu:** three pages, one visible at a time. Root: Play, Campaign, Tutorial, Settings. Play: vs AI, Local versus, Daily anomaly (shows today's title and its stars, and starts the match at once), Match settings, Back. vs AI: Easy, Normal, Hard, Back. Back and the Android back button go up one page. On the root page they quit. Campaign opens its own level-select screen, which Back returns from to the root page.
- **UI:** minimal HUD (score, points to win, the chosen difficulty vs the AI, masses) with no permanent control instructions, since the tutorial teaches them. Physics fact cards appear in menus and after each tutorial lesson.
  - **Tutorial cards.** A card is a looping diagram with a short text. There are four diagrams:
    - The hole moves while its pull spreads in rings and the comet feels its old position, with the ghost ring named (finite speed of gravity).
    - A path bends past the hole next to the straight path it would take (gravitational slingshot).
    - The comet is captured, circles and is spat out (jets from the disk).
    - A light hole sits next to a heavy one (what mass does).
  - **Settings.** The Settings screen holds volume (Master bus), haptics, the left-handed offset, the colour-blind safe palette and screen-shake toggles, and Licenses and Privacy buttons. The Privacy screen says in short that the game collects nothing and links the full policy. The Licenses screen scrolls through this game's credits, Godot's license and every bundled component.

## 9. Monetisation (proposal, undecided)

Either premium (one-time purchase), or a free demo with a purchase that unlocks the campaign. No ads during matches and no pay-to-win. Cosmetic disk and comet skins are optional.

## 10. Technical design (summary)

See `docs/ARCHITECTURE.md`. Key points:
- Deterministic, fixed-timestep simulation (60 Hz) in pure GDScript classes with no Node dependencies, so its unit tests run headless and replays or rollback can build on it.
- Rendering reads simulation state only. Grid displacement runs in a vertex shader that samples each hole's history texture (retarded potential on the GPU).
- Tunables in `SimConfig` resources; difficulty in `AIProfile` (planned).

## 11. Risks & open questions

| Risk / question | Mitigation |
|---|---|
| Delay mechanic feels like input lag | Ghost rings, tutorial chapter, tunable `c`, early playtests |
| Planner AI too strong / too expensive on low-end phones | Difficulty tiers, fewer candidates or a shorter horizon, planner on its own thread |
| Capture loop frustrates beginners | Larger spit speed, aim assist on easy |
| Is first-to-7 the right match length? | Playtest 5 / 7 / timed |
| Portrait vs. landscape | Portrait first, revisit for tablets |

## 12. Success metrics (soft launch)

- Tutorial completion > 80 %, D1 retention > 35 %, median session > 4 min.
- Playtest: ≥ 70 % of testers can explain "gravity has a speed" after 5 minutes.

## 13. Glossary

- **Retarded position:** where a source was when the influence now arriving left it.
- **Event horizon / Schwarzschild radius:** boundary beyond which nothing escapes. It grows linearly with mass.
- **Accretion disk:** hot gas orbiting just outside the horizon. The captured comet circles here.
- **Tidal disruption:** a body passing close to a hole is torn apart. Roughly half the debris stays bound.
- **Quadrupole radiation:** gravitational waves need an accelerating, non-spherical mass distribution.
- **Relativistic jet:** real black holes launch matter from the disk in jets. This is our "spit".
