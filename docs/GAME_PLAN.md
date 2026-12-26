# Game plan

Everything needed to build the game. DIRECTION.md wins if they disagree. **(g)** marks a guess to tune: put it in an exported variable. Nothing here has been felt on a headset.

## 0. The game in short
A closed stone flower sits in the middle of a small farm. Feed the farm and the flower opens over a sleeping cave 83 m deep. Go down, cut plants, carry their seeds up round your wrist, grow them. A full bed sends a pulse of light down into the dark and the next gate opens. Down there you find the layer's heart and hold it. Silence. Then the music drops and light rolls through the whole cave.

- 7 beds, 3 layers, 1 finale, about 50 minutes **(g)**.
- **Every trip gives the hands one new thing to do:** bounce, bridge, swing, snap, light, float, then all of them together.
- The big wave happens four times only. Nothing else in the game may look or sound like it.

### Words used below
| word | meaning |
|---|---|
| spot | one mound in a bed. Wants one kind of plant and 10 seeds of it |
| seed | what you carry. **One cut piece = one seed**, up to the plant's limit |
| gate | 6 stone petals closing the shaft. Hinged at radius 5.5 m, swing down 85 degrees in 2.4 s, then hang as a climbable curtain. Gate 0, the stone flower on the farm, is a smaller one (radius 3.5 m) and opens up and out instead: 150 degrees, so the petals lie like ramps, tips 1.8 m above the grass |
| heart | glowing sphere, 0.6 m, one in each layer. Made in the engine |
| breath | the warm updraft of a layer that is awake (section 2.3) |
| pulse | ball of light that runs from a full bed down to the next gate |
| front | the moving edge of a wake wave |

### Budget rules
- Static scenery of each area shares one material: merge it into one mesh per area at load. Plants, petals and light steps stay separate.
- Show plants and pieces only in the player's area and the ones next to it. Far areas show merged scenery only.
- At most 4 small lights near the player, no shadows, and one shadowed sun on the farm.

## 1. The loop, minute by minute
Times are guesses for a first playthrough. "New" is what the hands learn.

| min | where | what happens | new |
|---|---|---|---|
| 0-3 | farm | Pull the knife out of a mushroom, cut it, the pieces fly into your hand, hold it over the seed bed. A mushroom grows. The pulse runs into the stone flower and it opens | cut, catch, pour, bounce |
| 3-7 | layer 1 asleep | Between the open petals, down the island's stone ledges into quiet, amber dimness. Hold the heart | climb down |
| 7-8 | layer 1 | **Wave 1.** The breath starts | ride the breath |
| 8-13 | trip 1 | Caps and bulbs for bed 1. Towers shoot up as its pulse passes | **bounce** ladder |
| 13-18 | trip 2 | Towers and bulbs for bed 2. Gate 1 opens | **fell** a tower to make a bridge |
| 18-23 | layer 2 asleep | Wide, hanging, silent. Go along the ceiling bars to the heart | hang and traverse |
| 23-24 | layer 2 | **Wave 2** | |
| 24-29 | trip 3 | Vines and puffs for bed 3. Spirals uncurl | **swing**, and puff kicks |
| 29-34 | trip 4 | Spirals and puffs for bed 4. Gate 2 opens | **snap** ride: hold, cut below, fly |
| 34-39 | layer 3 asleep | Dark. Cut the one glowing bulb, the blade shines, crystals slide out where you hold it. Climb up to the heart | **light** in the hand |
| 39-40 | layer 3 | **Wave 3** | |
| 40-45 | trip 5 | Crystalroots for bed 5. Melons swell | fast, hard cuts |
| 45-49 | trip 6 | Melons and crystalroots for bed 6. Gate 3 opens | **float** |
| 49-55 | last trip | Harvest some of each layer on the way down, feed the root's three knots, ride up | everything |

Why trips never repeat: the first trip to a layer uses plants that woke with the wave. Filling its first bed adds a new plant *and route* to the same layer, so the second trip is played differently. Filling its second bed opens the next gate.

## 2. Plants and the moving world

### 2.1 Rules for every plant
- Whole plant on layers 1 and 5. A cut leaves the stump. Pieces go to layer 2. Regrow = the plant swells back from the stump, first 80% of the time hardly visible, last 20% a quick springy pop with a soft note.
- **Asleep:** 35% size, grey, does nothing, cannot be harvested (a cut gives a dull knock). Two things always work: the bulb G6 in layer 3 and the light steps.
- **Knife:** the blade is 0.22 m but counts as 0.45 m long **(g)**, shown by a thin light trail. A stroke cuts the whole part along its plane.
- **Big pieces stay.** A piece with a longest side over 1.2 m does not fly to you. It lands and is solid ground (layer 1) until it is cut smaller. Exception: vine always flies, whatever its length.
- **Hang time.** For the first second after a cut, pieces fall at 35% gravity **(g)**. Cut them again in the air and the second starts over. Inside the breath they do not fall at all.
- **Cut chain:** a clean cut within 1.2 s of the last one raises the cut note one step (scale in section 9). A pause resets it. No score.

### 2.2 The eight plants
Sizes come from the finished models times the scale in the tables. "Hands" is what you can do that you could not before.

| plant | area | most seeds | regrow | cutting it | hands |
|---|---|---|---|---|---|
| mushroom_cap | farm, L1 | 6 | 40 s | Cap comes off as one fat dome: slice it into wedges before it lands. Stump is a flat step | **Bounce.** A hand planted at over 1 m/s, or the body landing: launch straight up at clamp(1.2 x impact, 5, 8) m/s (8 = 3.3 m high) and keep sideways speed. Gentle touch = normal surface. Cut it and the trampoline is gone until it regrows |
| crop_glowbulb | L1, one in L3 | 6 | 35 s | Splashes light. Pieces glow in the air | **Torch.** Cutting one coats the blade: small light, 6 m range, 60 s, last 5 s fades. Moves light steps (2.4) |
| mushroom_tower | L1 | 12 | 60 s | Fell it, then stand on it and chop it up from the end. A 3.1 m trunk with shelves. Falls like a tree in 1.4 s, slow then fast, towards the angle in the table | **Pole and bridge.** Standing: climb the shelves up 3 m. Felled: solid beam to the next ledge. A low cut gives a long beam. It stays until sliced or until the stump is grown back, then shrinks away in 2 s |
| crop_vine | L2 | 6 | 12 s | Hang on it and cut below your hand, piece by piece, bottom to top: each cut shortens the rope under you. The stub grows down again at 0.5 m/s | **Swing.** Straight-rod pendulum (below). Grip the growing tip and it lowers you |
| mushroom_puff | L2 | 6 | 40 s cut, 8 s popped | A slap pops it, so be quick and clean: halves tumble in a cloud | **Kick.** Slap it (hand over 1.5 m/s) from within 1.5 m of the head: it pops and sets your velocity to 9 m/s along (away from puff + up). A cut kicks at 3 m/s |
| crop_spiral | L2, after bed 3 | 6 | 25 s, then sinks back in 4 s | The coil drops in rings: slice through all of them at once. Hangs low, upside down, on a stretched stem | **Snap ride** (below) |
| crop_crystalroot | L3 | 6 | 45 s | Needs a fast stroke, 2.5 m/s or more. Slower = "ting" and a hard buzz. Splits in clean shards that ring | **Light burst.** Cut with a lit blade: every light step within 8 m comes out for 40 s |
| crop_melon | L3, after bed 5 | 12 | 50 s | The juiciest cut: thick rind, bright inside, two rocking halves | **Float** (below) |

**Vine, exact.** Angle and speed only, no rope physics. On grip: angular speed = your speed across the rope / distance from anchor to hand. Each step: `angular_accel = -(9.8 / 6) * sin(angle) - 0.05 * angular_speed`. Pumping: add 0.4 **(g)** x the head's sideways speed relative to the hand, per second. Limit 70 degrees. Let go = fling at the hand's speed. Ungripped it settles.

**Spiral, exact.** The anchor is the point in the table. The coil hangs 5.4 m under it on a stretchy stem: an engine-made tube, 0.08 m thick, solid (layer 1), same colour. The coil's weight holds the stem down. Cut the coil and the stem snaps up 4.6 m in 0.8 s: speeding up for 70%, slowing for 30%. Hold the stem with one hand, cut below it with the other, and you ride. Let go in the middle and you are thrown on upwards. The coil falls as harvest either way, and its pieces find you wherever you fly.

**Melon, exact.** Cut through the body: normal pieces. Cut the stem (less than 15% of the volume stays rooted): the whole melon floats off at 2.2 m/s, drifting in to radius 3 m over the first 3 m, up to 12 m higher (on the farm: straight up). It hovers, bobbing, until you let go, then rises 3 m more and pops softly. It is solid (layer 1), so grip it before cutting. Slice pieces off the bottom while riding if you like: at half volume it only hovers, below that it sinks at 1 m/s.

**In a farm bed** (scale 1.5) every plant stands upright at file size, tower 1.6, melon and puff 1.3. Caps, puffs, towers, bulbs, crystalroots and melons work as above. Vine: three segments up a 3 m swaying pole you can climb. Spiral: a slap on top bounces you like a cap.

### 2.3 The breath: the way back up
The cave breathes. Once a layer is awake, warm air rises through it and out over the farm. **Your arms are the wings.** This is why the climb home never gets boring, and there is no menu and no teleport.

- **Column:** centre of the shaft. Radius 2.7 m in layers 1 and 3, 4.5 m in layer 2. Runs from the bottom of the deepest awake layer to y 2. Once gate 3 is open it reaches down to the crown, y -67.5. All layout keeps it clear. Shown by about 60 slow rising specks (one MultiMesh).
- **Control:** `spread = clamp((distance between hands - 0.4) / 0.9, 0, 1)`. Target vertical speed = lerp(-9, 5, spread) m/s, approached at 12 m/s². Arms wide = rise at 5 m/s. Relaxed = sink. Tucked = dive.
- **Steering:** drift up to 1.5 m/s towards wherever your hands are held, relative to your head (0.15 m dead zone).
- **Off when** any hand is planted on or gripping something. Never pushes against the hands.
- **Soft catch:** within 3 m of a surface below, never faster than 3 m/s down.
- **At the top:** above y -0.5 the radius widens to 6.5 m and steering rises to 3 m/s, towards your hands, or where you look if they are still. You float over the petals and are set down on grass on the side you want.
- Full height, 62 m, takes about 12 s. From layer 1, about 4 s.
- The breath is the lazy way. Caps, vines, spirals and melons are quicker and better looking. Keep it at 5 m/s so that stays true.

**Going down:** jump in and tuck. 9 m/s in the breath. Limit all falling, anywhere, to 12 m/s. No damage, no fade, no slowdown.

**Falling off:**
| where | what catches you | way back |
|---|---|---|
| layer 1 asleep | closed gate 1, y -20 | ledge M7 is 1.8 m up, heart on it |
| layer 2 asleep | floor, y -41 | stairs N6 to N1, about 2 m each, end at the heart |
| layer 3 asleep | closed gate 3, y -62 | torch ledge E1, 1.2 m up. This is the normal way in |
| root chamber | floor, y -83 | climb the root, or caps and vines as knots fill |
| any awake layer | nothing, or the closed gate | arms wide |
| off the farm's edge | outside wind: when radius > 20 and y < -4, 6 m/s up; once y > 3, 3 m/s inwards until radius < 17 | about 3 s, set down on grass |

Nothing can trap you: every surface can be gripped and there is no stamina.

### 2.4 Light steps (layer 3)
`cave_crystal` lying in the wall, tip to the centre. Hidden: pushed 1.2 m back into the wall. When a lit blade is within 4.0 m it slides out in 0.8 s with a bell note and stays 25 s after the light leaves. Then it dims and rings low for 3 s, and slides back over 3 s, never fast. If someone is on it, it waits. After wave 3 they stay out 40 s. After bed 5 they stay out for good.

### 2.5 Harvest and beds
Collecting is automatic (`Harvest` in the blueprint). So the fun is in the cut and in getting there.

- **One piece = one seed**, up to the limit in 2.2 (6, or 12 for tower and melon). A plant is a small challenge: how many clean cuts before the pieces fly off? More pieces still fly in, they just carry nothing. Pieces under 0.12 m cannot be cut again.
- **Catch:** 1.0 s after its last cut a piece flies to the nearest hand without the knife, even if that hand is gripping. Flight 0.35 s along a curve, then the next piece 0.06 s later. **Every piece you cut comes, however far it fell** (the blueprint says within about 3 m: on a ledge, pieces fall 1.7 m in the hang second and more after, so use the area as the limit instead).
- **On the wrist:** seeds circle in the plant's colour. Show at most 12 per kind and 36 in all; past that they glow brighter.
- **No carry limit.** Nothing is ever refused, nothing nags. Extra seeds are never wasted: they fill later beds and the root's knots.
- **What ends a trip:** knowing you have enough. When you hold enough of a kind for every open spot, those seeds snap from a loose swirl into one tight, even ring, with a two-note chord and a tick. When all kinds of the open bed are ringed, the rings hum together and the specks of the breath brighten: home is up. You may stay as long as you like. The real pull home is that the next new plant, or the next gate, only comes from planting.
- **Beds:** each spot shows a tiny living seedling (12% size) of the plant it wants, and the rim glows in the layer colour. That is the whole shopping list.
- **Pour:** a hand within 0.6 m over a bed that wants what you carry: seeds stream out, 10 a second, a falling run of notes, the seedling swelling with each one. Two spots of one kind fill in order. Lift the hand and it stops. Seeds nobody wants stay on the wrist.
- The 10th seed makes the plant grow to full size in 2.4 s. A full spot stays full, even when you harvest that plant later.

| bed | wants (one kind per spot, 10 seeds each) | plants needed at 5 pieces each | when full |
|---|---|---|---|
| BED0 seed bed | cap, **only 4 seeds** | 1 or 2, C1 and C2 stand beside it | gate 0 opens, heart 1 glows |
| BED1 | cap, cap, glowbulb | 4 caps, 2 bulbs | towers shoot up in layer 1 |
| BED2 | tower, tower, glowbulb | 2 towers, 2 bulbs | gate 1 opens, heart 2 glows |
| BED3 | vine, vine, puff | 4 vines, 2 puffs | spirals uncurl in layer 2 |
| BED4 | spiral, spiral, puff | 4 spirals, 2 puffs | gate 2 opens, heart 3 glows |
| BED5 | crystalroot x 3 | 6 crystalroots | melons swell, light steps stay out |
| BED6 | melon, melon, crystalroot | 2 melons, 2 crystalroots | gate 3 opens |
| KN1, KN2, KN3 | any plant of layer 1, 2, 3 | 2 each, less with leftovers | the finale |

No bed can be skipped by stocking up, because its new plant (tower, spiral, melon) only appears after the bed before it.

## 3. Sleep and wake

### 3.1 How it looks asleep
Colour drops to grey-blue at 35% brightness, plants are furled and grey, glow is off, no breath, no melody. Only a heartbeat at 50 BPM, far drips and slow air. The heart is lit but dim, and swells with each beat. You can always see the next ledge: layer 1 about 12 m, layer 2 about 10 m, layer 3 about 4 m plus the glow of the bulb on E1. Quiet, never creepy: no growls, no sudden sounds.

### 3.2 One wave system, four different waves
Everything is one number. Each point in the world has a distance `s` from the start, and the front is a number that grows. Awake where `s < front`.

- The gameplay coder already has a round wave (`wake_origin`, `wake_radius`, `wake_layer`, `wake_awake`). Keep it and add `wake_shape`, which swaps the plain distance for: 0 height above a level, 1 depth below a level, 2 angle around the shaft, 3 radius + height above the floor. `wake_radius` is then the front. Layers that are already awake show only the bright rim as it crosses them. The models store glow in vertex colour alpha (0 = glows): multiply that by awake.
- Rim brightness at most 1.6 x the awake colour. Width = max(1.5 m, speed x 0.5 s) (make `WAKE_WIDTH` a value, and widen the grey-to-colour step as well), smooth on both sides, so **any single point takes at least 0.5 s to brighten. One front, once. No flashes, no flicker, no camera shake, no slow motion.**
- Things with behaviour (plants, routes, crystals) are sorted by their `s` once at the start and fire as the front passes.
- The front (`wake_radius`) is read from the music clock, not the frame clock, so light and beat cannot drift.
- 100 BPM: beat = 0.6 s, bar = 2.4 s, music loop = 4 bars = 9.6 s. The heartbeat is one per 2 beats.

### 3.3 After the last pour (beds 0, 2, 4 and 6): hold the music back
| time | what |
|---|---|
| 0.0 s | Last seed sinks. The plant grows, 2.4 s |
| 2.4-7.2 | Music folds away from the top: melody, bells, drums, bass. The windmill slows. The breath in the shaft hushes |
| 7.2 | Only wind and the first heartbeat. The bed lights, and the pulse leaves it with a warm low note |
| 7.2 on | Pulse runs along the root line to the rim at 4 m/s, a pace you can follow, then down at 9 m/s, one tap per beat. It stops 3 m above the gate and waits, tapping with the heartbeat |
| player within 12 m of the gate | The pulse sinks in. Petals open over 2.4 s with one long stone breath. No drop. It is dark and quiet below |

You can chase the pulse and dive after it, or take your time: the gate waits, so it is always seen. The music stays held back until you wake the heart. In layers already awake it comes back at 40%, muffled (low-pass 700 Hz), so a long gap is calm and not dead.

Root line: engine-made tube, 0.12 m radius, from bed to rim (radius 3.6) at the bed's angle, under a petal, down the wall, along the undersides, to its gate. It keeps a faint glow after the pulse, so the way is always marked.

Beds 1, 3 and 5 only send a pulse: each new plant pops up as it passes, one note each. No silence, no front. The big moment stays rare.

### 3.4 Holding the heart
Hand within 0.35 m of the surface for 1.2 s in all. It warms, brightens under the hand and beats in your palm (0.3 strength, 0.08 s). Let go early and it calmly cools. Once full, **T = 0 is the next heartbeat**. From then on you are free: drop, climb or leave, and the wave runs all the same. Nothing ever moves the player. From T = 0 the breath is on in that layer, so a slip becomes a slow glide with a perfect view.

### 3.5 Wave 1, layer 1: "sunrise from below"
One rising level, bottom to top. 1 layer, 20 m, 4.8 s. **Amber to coral to gold.**

| time | what you see | what you hear and feel |
|---|---|---|
| T 0.0-2.4 | The layer's last light drains down the walls into the heart in your hand | Heartbeat gets softer. Slow rumble in the palm, 0.1 to 0.4 |
| 2.4-4.8 | Only the heart is lit. Specks drift down towards it | Heartbeat stops. 1.2 s of air breathing in, then 1.2 s of near silence |
| **4.8 the drop** | A flat, glowing ring leaves the heart and climbs the shaft. `s` = height above -18.8, **4 m/s** = 2.4 m a beat | Bass, kick and the plucked tune land together. One firm thump, 0.8 for 0.12 s, both hands |
| beats 1-5 | The five caps of the ladder stand above you in one column. **Exactly one bursts open per beat**, at -16.4, -14, -11.6, -9.2, -6.8 | One plucked note each, climbing |
| on the way | Bulbs light, wall crystals fill with amber, tower buds twitch | Quiet pop for each |
| beat 8 (9.6 s) | The ring leaves through the flower. Light spills over the grass and sun falls back down the shaft | Tune starts its second phrase. The specks turn and rise: the breath |

**Where you are:** on ledge M7, 1.8 m above the closed gate, facing the open shaft. The ring starts at your hands and leaves upwards, so you look up through all of it. Nothing hangs between M7 and the centre.

### 3.6 Wave 2, layer 2: "once around"
A curtain of light sweeps around the round hall like a clock hand and comes back to you. 2 layers, 18 m wide, 12 s. **Deep teal to lime, magenta where puffs pop.**

| time | what you see | what you hear and feel |
|---|---|---|
| T 0.0-7.2 | The heart draws a thin teal thread of light up to the ceiling. Every furled vine starts to tremble, the nearest first | Heartbeat goes from 50 to 100 BPM. Two low notes lean on each other. Rumble grows, both hands |
| 7.2-8.4 | All trembling stops | One last soft beat |
| 8.4-9.6 | Still. Only the heart is lit | Near silence |
| **9.6 the drop** | The curtain, full height of the hall, leaves to the left of the player (facing the centre). `s` = angle from 290 degrees, going up. **22.5 degrees a beat** = 5.9 m/s at the wall | Full half-time groove with the steel-pan part. Thump 1.0 for 0.15 s |
| beats 4, 6, 8, 10, 12, 14 | **One vine unrolls to full length on each**, V1 to V6, all the way round | Deep string note each, a scale going up |
| beat 9 | The six puffs swell from floor to ceiling in 0.6 s, a magenta run up the pillar | Quick run of six pops |
| between | Coloured wall crystals, bars and spiral buds turn on as it passes. Behind it the hall is fully lit, ahead still grey: you see both at once | Panned sound travels round your head |
| **beat 16 (19.2 s)** | It comes back from the right and passes **through you**, then the ring closes | Second hit: snare and top part join. Wide swell in both hands, 0.5 fading over 0.6 s |
| beats 16-20 | The closed ring pours up through gate 1 and layer 1 to the farm, -21 to 0 at 8.75 m/s. Caps in layer 1 all bob | Rising whoosh, then the groove rolls on |

**Where you are:** on H2, a ledge 4.3 m wide and 2.9 m deep, halfway up the wall, looking across the whole hall. The heart is at the wall behind you, so turning away from it gives the view. The hanging petals of gate 1 end 2.3 m above the ledge.
It leaves on your left and returns on your right.

### 3.7 Wave 3, layer 3: "down, nothing, then up through everything"
The trick is a false drop. 3 layers and the farm, 62 m, about 14 s. **Ice violet going down; coming up it is white-violet and turns teal, then amber, as it crosses the older layers.**

| time | what you see | what you hear and feel |
|---|---|---|
| T 0.0-2.4 | Every light step slides out, dark. The heart shrinks to a bright point | Heartbeat stops at once. One very high, thin note |
| 2.4-4.8 (4 beats) | The light falls from your hands down the black well, -50 to -62 at 5 m/s. Each light step and crystalroot it passes catches and stays lit, like stars. The bottom fills with violet | **No drop.** Only glass bells, one per crystal, falling in pitch. Light ticks in the hands |
| 4.8-6.0 (2 beats) | It hits the closed gate and lies there, a still glowing pool | Bells ring out. **True silence for the last 0.6 s** |
| **6.0 the drop** | The pool leaps up. `s` = height above -62, **10 m/s** = 6 m a beat. Full colour behind it | The biggest bass of the three, sliding up an octave, fast shaker, all bells. Thump 1.0 for 0.2 s |
| beat 2 (7.2 s) | It passes you on H3 and goes on over your head | Swell in both hands, 0.6 |
| beats 3-10 | Look up: gates 2, 1 and 0 stand open in line, and each layer takes a second, richer bloom as the ring crosses it, all the way to a small disc of daylight 50 m above | Layer 2's part joins at beat 4, layer 1's at beat 7, the farm's bright pad at beat 10 |
| beats 10-14 | Up on the farm it crosses the grass at 10 m/s to the edge. From below you see the sky disc turn gold | Everything plays. The breath now carries you 62 m in one go |

**Where you are:** on H3, 11.6 m above the closed gate, at the edge of the dark. Down first, then up: the whole height is in view from one place.

### 3.8 The waves compared
| | shape and direction | speed | travels | lasts after the drop | what is special |
|---|---|---|---|---|---|
| 1 | level ring, up | 4 m/s | 20 m | 4.8 s | one mushroom opens per beat |
| 2 | curtain, around | 5.9 m/s | 57 m round, then 21 m up | 12 s | leaves you and comes back through you |
| 3 | falls, stops, shoots up | 5, then 10 m/s | 12 m down, 62 m up | 8 s, plus 3.6 s of false drop | false drop and true silence |
| 4 | gathers in, floods out, rises, opens over the sky | 8, then 4.4, then 7.5 m/s | everything, 83 m and the sky | 26 s | you can ride up right behind it |

## 4. Layout

### 4.1 How to read the tables
- Metres. Origin = centre of the farm hole at ground level. Down is -Y.
- `turn` = `rotation_degrees.y`. The model's -Z then points that way. For things on a wall it points at the centre of the shaft. "Angle" in notes is measured from +X towards +Z.
- `y` is: the surface you stand on for ledges, floors, collar and petals; the foot of standing things; the top of hanging things; the bottom edge of shaft rings. If a model's origin is somewhere else, shift it so this holds.
- `x, z`: ledges are where they meet the wall. Plants are at their root. Bars B1 to B6 are at their middle, lying along the turn. Light steps are the crystal's middle when out.
- Plant scales are measured against the finished models. Scenery scales assume the sizes below. **If a scenery model comes out another size, scale it to this size.**
- "to 24 m wide" in the scale column: scale it to that size. "3 x 0.85": three copies end to end, each at 0.85.

| model | size the layout needs |
|---|---|
| farm pieces | as the artist made them: island 39 m across, 6 m thick, hole radius 3.5 at the top and 5.8 at the underside, with stone ledges inside. Bed 1.6 x 1.0 m, mounds at x -0.45, 0, 0.45. Farm heights in 4.3 follow the island's ground formula |
| cave_shaft | 12 m inside width, 10 m high |
| cave_floor / cave_collar | 12 m disc / ring, hole 11 m, outside 26 m, 1 m thick |
| cave_petal | wedge: 6.3 m wide at the hinge, 5.5 m to its point, 0.3 m thick |
| cave_ledge_a / b | 2.4 wide x 1.6 deep / 1.6 wide x 1.0 deep |
| cave_arch / pillar / stalactite | 5 wide x 4 high / 5 high, 0.8 radius / 2 m long |
| cave_root / cave_crystal | 4 m long, 0.35 m thick / 1.5 m long |
| cave_giant_root | 14 m high, radius 3 at the foot, 1.6 at the top |

### 4.2 Movement check
Guesses about arm movement: an easy hop is 2.0 m across; up to 0.9 m rise is a push; 0.9 to 2.4 m rise is a jump and grab; a cap launch gives 3.3 m.

| route | step up or down | gap, edge to edge |
|---|---|---|
| island ledges, rim to y -5 | 0.6 to 0.9 m | about 1 to 3 m, not checked: look at it in the build |
| layer 1 path to the heart (M1 to M7) | 1.5 to 2.1 m | 1.3 to 1.9 m |
| cap ladder (O1 to O5) | 2.4 m, 1.2 s in the air = 2 beats | 0.6 m |
| layer 2 stairs (H2 to N6) | 2.0 to 2.1 m | 1.3 to 2.1 m |
| vine to vine | same height | 5.4 m between anchors, 0.5 to 1 m of flight at 45 degrees |
| light steps (E1 to H3) | 1.7 m | 0.8 to 2.2 m |

Checked with a script: no two ledges overlap, every plant has head room below the next ledge, and nothing static stands in the breath.

### 4.3 Farm

| id | model | x | y | z | turn | scale | note |
|---|---|---|---|---|---|---|---|
| F1 | farm_island | 0 | 0 | 0 | 0 | 1 | grass near the hole at y 0 |
| F2 | farm_house | -10.5 | 0.5 | 8 | -53 | 1 | door faces the hole |
| F3 | farm_windmill | -7.5 | 0.9 | -11 | -162 | 1 | its sails face the start |
| F13 | farm_windmill_blades | -7 | 6 | -9.6 | -162 | 1 | on the hub, still until bed 1 |
| F4 | farm_tree | 9 | 0.1 | 10 | 42 | 1.2 | moth tree, 7 buds |
| F5 | farm_tree | -13.6 | -0.6 | -5 | -110 | 1 |  |
| F6 | farm_tree | 12.1 | 0.2 | -7 | 120 | 0.9 |  |
| F7 | farm_rock_a | -15.2 | 0.3 | 3.2 | -78 | 1 |  |
| F8 | farm_rock_b | 13.6 | 0.1 | 5 | 70 | 1.3 |  |
| F9 | farm_rock_b | -1.1 | -0.5 | -13 | -175 | 1 |  |
| F10 | farm_rock_a | 7.8 | -0.7 | -13.4 | 150 | 1.5 |  |
| F11 | farm_rock_a | 4.3 | -0.6 | 13.3 | 18 | 0.8 |  |
| F14 | farm_fence | 2.2 | -0.3 | 15.8 | 8 | 1 | along the edge |
| F15 | farm_fence | 0 | -0.1 | 16 | 0 | 1 |  |
| F16 | farm_fence | -2.2 | 0.1 | 15.8 | -8 | 1 |  |
| F17 | farm_fence | -15.8 | 0.3 | 2.2 | -82 | 1 |  |
| F18 | farm_fence | -16 | 0.2 | 0 | -90 | 1 |  |
| F19 | farm_fence | -15.8 | -0.1 | -2.2 | -98 | 1 |  |
| F20 | farm_fence | 15.8 | -0.7 | -2.2 | 98 | 1 |  |
| F21 | farm_fence | 16 | -0.9 | 0 | 90 | 1 |  |
| F22 | farm_fence | 15.8 | -0.6 | 2.2 | 82 | 1 |  |
| F23 | farm_fence | -5.5 | 0.7 | -15 | -160 | 1 |  |
| F24 | farm_fence | 4.1 | -1 | -15.5 | 165 | 1 |  |
| F25 | farm_fence | 11.3 | -0 | -11.3 | 135 | 1 |  |
| F26 | farm_rock_a | 5.8 | 12 | -10 | 150 | 3 | floating rock, moth 6 on top at y 15.2 |
| P1 | cave_petal | 3 | 0.1 | 1.7 | 60 | 0.64 | gate 0, the stone flower; opens up and out |
| P2 | cave_petal | 0 | 0.1 | 3.5 | 0 | 0.64 |  |
| P3 | cave_petal | -3 | 0.1 | 1.7 | -60 | 0.64 |  |
| P4 | cave_petal | -3 | 0.1 | -1.8 | -120 | 0.64 |  |
| P5 | cave_petal | 0 | 0.1 | -3.5 | -180 | 0.64 |  |
| P6 | cave_petal | 3 | 0.1 | -1.8 | 120 | 0.64 |  |
| BED0 | farm_bed | 0 | -0.6 | 8.2 | 0 | 1 | seed bed, middle mound only, there at the start |
| BED1 | farm_bed | -5 | 0.3 | 7.2 | -35 | 1.5 | rises when gate 0 opens |
| BED2 | farm_bed | 5 | 0.1 | 7.2 | 35 | 1.5 | rises when bed 1 is full |
| BED3 | farm_bed | -8.8 | -0.4 | 0 | -90 | 1.5 | rises when bed 2 is full |
| BED4 | farm_bed | 8.8 | 0.2 | 0 | 90 | 1.5 | rises when bed 3 is full |
| BED5 | farm_bed | -4.4 | 0.3 | -7.6 | -150 | 1.5 | rises when bed 4 is full |
| BED6 | farm_bed | 4.4 | 0.3 | -7.6 | 150 | 1.5 | rises when bed 5 is full |
| C1 | mushroom_cap | -1.9 | -0.4 | 9.8 | -11 | 1.3 | the knife stands in it at the start |
| C2 | mushroom_cap | 1.9 | -0.8 | 9.8 | 11 | 1.3 | ready to cut |
| START | (player) | 0 | -0.6 | 12.3 | 0 | 1 | faces -Z: bed and flower ahead, windmill behind them on the left |
| HO1 | farm_bed | 10.8 | 0.1 | 3.9 | 70 | 1 | hollow, after the finale |
| HO2 | farm_bed | 11.1 | 0.2 | -3 | 105 | 1 | hollow, after the finale |

The sails (F13) are one moving body on layer 1, 6 turns a minute **(g)** once awake. Grip one and it takes you round. The beds sit level: sink them until the low side touches the grass.

### 4.4 Layer 1, "Shelves": warm, close, mushrooms. y 0 to -20
Main path: rim > the ledges built into the island (y -1 to -5) > M1 > M2 > ... > M7. Optional: the cap ladder O1-O5, side shelf O6.

| id | model | x | y | z | turn | scale | note |
|---|---|---|---|---|---|---|---|
| R1 | cave_shaft | 0 | -13 | 0 | 0 | 1, 0.7, 1 | ring, y -6 (underside of the island) to -13 |
| R2 | cave_shaft | 0 | -20 | 0 | 90 | 1, 0.7, 1 | ring, y -13 to -20 |
| M1 | cave_ledge_a | 3.9 | -6.4 | 4.6 | 40 | 1.2 | first step below the island |
| M2 | cave_ledge_a | 6 | -8.5 | 0.2 | 88 | 1 |  |
| M3 | cave_ledge_a | 4.2 | -10.6 | -4.3 | 136 | 1 | moth 1 hangs under it |
| M4 | cave_ledge_a | -0.4 | -12.7 | -6 | -176 | 1 |  |
| M5 | cave_ledge_a | -4.7 | -14.8 | -3.7 | -128 | 1 |  |
| M6 | cave_ledge_a | -5.9 | -16.7 | 1 | -80 | 1 |  |
| M7 | cave_ledge_a | -3.2 | -18.2 | 5.1 | -32 | 1.4 | heart ledge |
| HEART1 | (glow sphere 0.6) | -3.6 | -17.5 | 4 | -42 | 1 | on M7 |
| G1 | crop_glowbulb | 3.9 | -6.4 | 3.5 | 48 | 1 | on M1 |
| G2 | crop_glowbulb | 5.1 | -8.5 | 0.9 | 80 | 1 | on M2 |
| G3 | crop_glowbulb | 3.1 | -10.6 | -4.2 | 144 | 1 | on M3 |
| G4 | crop_glowbulb | -3.6 | -14.8 | -3.7 | -136 | 1 | on M5 |
| G5 | crop_glowbulb | -1.8 | -18.2 | 4.9 | -20 | 1 | on M7 |
| O1 | cave_ledge_b | 0.6 | -16.4 | 6 | 6 | 1.2 | cap step |
| C3 | mushroom_cap | 0.6 | -16.4 | 5.3 | 6 | 1.8 | on O1 |
| O2 | cave_ledge_b | -2.2 | -14 | 5.6 | -22 | 1.2 |  |
| C4 | mushroom_cap | -2 | -14 | 4.9 | -22 | 1.8 | on O2 |
| O3 | cave_ledge_b | 0.6 | -11.6 | 6 | 6 | 1.2 |  |
| C5 | mushroom_cap | 0.6 | -11.6 | 5.3 | 6 | 1.8 | on O3 |
| O4 | cave_ledge_b | -2.2 | -9.2 | 5.6 | -22 | 1.2 |  |
| C6 | mushroom_cap | -2 | -9.2 | 4.9 | -22 | 1.8 | on O4 |
| O5 | cave_ledge_b | 0.6 | -6.8 | 6 | 6 | 1.2 |  |
| C7 | mushroom_cap | 0.6 | -6.8 | 5.3 | 6 | 1.8 | on O5 |
| O6 | cave_ledge_b | 4.2 | -12.7 | -4.3 | 136 | 1.2 | side shelf, moth 2; T2 falls onto it |
| T1 | mushroom_tower | 5.3 | -8.5 | -0.6 | 96 | 3 | on M2; falls towards smaller angle; button until bed 1 |
| T2 | mushroom_tower | 0.4 | -12.7 | -5.3 | 176 | 3 | on M4; falls towards larger angle; button until bed 1 |
| T3 | mushroom_tower | -5 | -16.7 | 1.6 | -72 | 3 | on M6; falls towards smaller angle; button until bed 1 |
| D1 | cave_root | -4.9 | -11 | 2.8 | -60 | 1.2 | hangs down the wall, a hold |
| D2 | cave_crystal | 4.8 | -14 | 3.3 | 55 | 0.7 | amber glow accent |
| D3 | cave_stalactite | -4.6 | -9 | -3.2 | -125 | 0.7 | on the wall |

### 4.5 Layer 2, "Hanging hall": wide, open, teal. y -20 to -41
Main path asleep: gate 1 petals > bars B1-B6 under the ceiling > H2. If you drop: floor > N6 up to N1 > H2. Awake: vines V1-V6 circle the hall; wind chimney U1-U6 (kick wall to pillar to wall, floor to ceiling); spiral express S1 > Q1 > S2 > Q2 > S4 (floor to ceiling in three snaps).
Coils: y in the table is the anchor.

| id | model | x | y | z | turn | scale | note |
|---|---|---|---|---|---|---|---|
| K1 | cave_collar | 0 | -20 | 0 | 0 | 1 | top face -20, underside -21 |
| P7 | cave_petal | 4.8 | -20 | 2.7 | 60 | 1 | gate 1; open it hangs to -25.5 |
| P8 | cave_petal | 0 | -20 | 5.5 | 0 | 1 |  |
| P9 | cave_petal | -4.8 | -20 | 2.7 | -60 | 1 |  |
| P10 | cave_petal | -4.8 | -20 | -2.8 | -120 | 1 |  |
| P11 | cave_petal | 0 | -20 | -5.5 | -180 | 1 |  |
| P12 | cave_petal | 4.8 | -20 | -2.8 | 120 | 1 |  |
| R3 | cave_shaft | 0 | -31 | 0 | 0 | 1.5, 1, 1.5 | ring, -21 to -31 |
| R4 | cave_shaft | 0 | -41 | 0 | 90 | 1.5, 1, 1.5 | ring, -31 to -41 |
| K2 | cave_collar | 0 | -41 | 0 | 30 | 1 | floor of layer 2 |
| V1 | crop_vine | 6.6 | -21 | 2.4 | 70 | 3 x 0.85 | 3 copies end to end = 6 m; 1.2 m while asleep |
| V2 | crop_vine | 3 | -21 | 6.3 | 25 | 3 x 0.85 |  |
| V3 | crop_vine | -2.4 | -21 | 6.6 | -20 | 3 x 0.85 |  |
| V4 | crop_vine | -6.3 | -21 | 3 | -65 | 3 x 0.85 |  |
| V5 | crop_vine | -6.6 | -21 | -2.4 | -110 | 3 x 0.85 |  |
| V6 | crop_vine | -3 | -21 | -6.3 | -155 | 3 x 0.85 |  |
| B1 | cave_root | 4.8 | -23 | 4.4 | 138 | 1.3 | level bar, monkey-bar route |
| B2 | cave_root | 0.3 | -23 | 6.5 | 93 | 1.3 |  |
| B3 | cave_root | -4.4 | -23 | 4.8 | 48 | 1.3 |  |
| B4 | cave_root | -6.5 | -23 | 0.3 | 2 | 1.3 |  |
| B5 | cave_root | -4.8 | -23 | -4.4 | -42 | 1.3 |  |
| B6 | cave_root | -0.4 | -24.8 | -6.7 | -87 | 1.3 | same, tilted 40 deg down towards H2 |
| H2 | cave_ledge_a | 3.1 | -27.8 | -8.5 | 160 | 1.8 | heart ledge, 4.3 m wide, 2.9 m deep |
| HEART2 | (glow sphere 0.6) | 1.9 | -27.1 | -7.7 | 166 | 1 | on H2, against the wall so the view stays open |
| N1 | cave_ledge_a | 7.6 | -29.9 | -4.8 | 122 | 1.3 | stairs, heart to floor |
| N2 | cave_ledge_a | 9 | -31.9 | 0.9 | 84 | 1.3 |  |
| N3 | cave_ledge_a | 6.5 | -34 | 6.3 | 46 | 1.3 |  |
| N4 | cave_ledge_a | 1.3 | -36 | 8.9 | 8 | 1.3 |  |
| N5 | cave_ledge_a | -4.5 | -38 | 7.8 | -30 | 1.3 |  |
| N6 | cave_ledge_a | -8.3 | -40.1 | 3.4 | -68 | 1.3 |  |
| W1 | cave_pillar | -3.5 | -41 | 3.9 | -42 | 0.9 | stacked, 13.5 m in all |
| W2 | cave_pillar | -3.5 | -36.5 | 3.9 | -42 | 0.9 |  |
| W3 | cave_pillar | -3.5 | -32 | 3.9 | -42 | 0.9 |  |
| U1 | mushroom_puff | -5.9 | -39.2 | 6.5 | -42 | 2 | base on the wall, points inwards |
| U2 | mushroom_puff | -4 | -37.1 | 4.5 | 138 | 2 | base on the pillar, points at the wall |
| U3 | mushroom_puff | -5.9 | -35 | 6.5 | -42 | 2 | base on the wall, points inwards |
| U4 | mushroom_puff | -4 | -32.9 | 4.5 | 138 | 2 | base on the pillar, points at the wall |
| U5 | mushroom_puff | -5.9 | -30.8 | 6.5 | -42 | 2 | base on the wall, points inwards |
| U6 | mushroom_puff | -4 | -28.7 | 4.5 | 138 | 2 | base on the pillar, points at the wall |
| Q1 | cave_ledge_b | -8.5 | -34 | -3.1 | -110 | 1.5 | S1 hangs from its tip |
| Q2 | cave_ledge_b | -7 | -28 | -5.7 | -129 | 1.5 | S2 hangs from its tip |
| Q3 | cave_ledge_b | 3.9 | -30 | 8.1 | 26 | 1.5 | S3 hangs from its tip |
| S1 | crop_spiral | -7.1 | -34.4 | -2.6 | -110 | 2 | coil bottom at -40.4, 0.6 m off the floor; bud until bed 3 |
| S2 | crop_spiral | -5.9 | -28.4 | -4.8 | -129 | 2 | coil bottom at -34.4, beside Q1; bud until bed 3 |
| S3 | crop_spiral | 3.3 | -30.4 | 6.8 | 26 | 2 | coil bottom at -36.4, beside N4; bud until bed 3 |
| S4 | crop_spiral | -4 | -21 | -6.4 | -148 | 2 | from the ceiling; coil bottom at -27, beside Q2; bud until bed 3 |
| S5 | crop_spiral | 6.7 | -21 | -2.7 | 112 | 2 | from the ceiling, next to moth 3; bud until bed 3 |
| D4 | cave_arch | 0.6 | -41 | 6.8 | 5 | 1 | hold and dressing |
| D5 | cave_stalactite | 7.8 | -21 | 0.7 | 85 | 1.2 |  |
| D6 | cave_crystal | -8.4 | -36 | 2.3 | -75 | 0.8 | cyan glow accent |

### 4.6 Layer 3, "Night well": narrow, black, then stars. y -41 to -62
Main path: drop to gate 3 > E1 (bulb) > light steps X1-X5 > H3. Up from there: X6, X7, then the petals of gate 2. After the wave: crystalroots on Y1-Y7, melons on Z1-Z4.

| id | model | x | y | z | turn | scale | note |
|---|---|---|---|---|---|---|---|
| P13 | cave_petal | 4.8 | -41 | 2.7 | 60 | 1 | gate 2; open it lines the wall to -46.5 |
| P14 | cave_petal | 0 | -41 | 5.5 | 0 | 1 |  |
| P15 | cave_petal | -4.8 | -41 | 2.7 | -60 | 1 |  |
| P16 | cave_petal | -4.8 | -41 | -2.8 | -120 | 1 |  |
| P17 | cave_petal | 0 | -41 | -5.5 | -180 | 1 |  |
| P18 | cave_petal | 4.8 | -41 | -2.8 | 120 | 1 |  |
| R5 | cave_shaft | 0 | -52 | 0 | 45 | 1 | ring, -42 to -52 |
| R6 | cave_shaft | 0 | -62 | 0 | 135 | 1 | ring, -52 to -62 |
| E1 | cave_ledge_a | 0 | -60.8 | 6 | 0 | 1.2 | torch ledge |
| G6 | crop_glowbulb | 0.7 | -60.8 | 5 | 8 | 1 | on E1, the only bright thing down here |
| X1 | cave_crystal | -3.6 | -59.1 | 5.3 | -34 | 1.3 | light step, lying down, tip to the centre |
| X2 | cave_crystal | -5.9 | -57.3 | 2.4 | -68 | 1.3 |  |
| X3 | cave_crystal | -6.3 | -55.6 | -1.3 | -102 | 1.3 |  |
| X4 | cave_crystal | -4.4 | -53.9 | -4.6 | -136 | 1.3 |  |
| X5 | cave_crystal | -1.1 | -52.1 | -6.3 | -170 | 1.3 |  |
| H3 | cave_ledge_a | 2.4 | -50.4 | -5.5 | 156 | 1.4 | heart ledge |
| HEART3 | (glow sphere 0.6) | 1.1 | -49.7 | -5.3 | 168 | 1 | on H3 |
| X6 | cave_crystal | 5.4 | -48.7 | -3.4 | 122 | 1.3 | light step up to the petals |
| X7 | cave_crystal | 6.4 | -47 | 0.2 | 88 | 1.3 |  |
| Y1 | cave_ledge_b | 5.2 | -59 | 3 | 60 | 1.1 |  |
| J1 | crop_crystalroot | 4.6 | -59 | 2.6 | 60 | 1.6 | on Y1 |
| Y2 | cave_ledge_b | -4.8 | -54.4 | 3.6 | -53 | 1.1 |  |
| J2 | crop_crystalroot | -4.2 | -54.4 | 3.2 | -53 | 1.6 | on Y2 |
| Y3 | cave_ledge_b | -5.8 | -60 | -1.6 | -105 | 1.1 |  |
| J3 | crop_crystalroot | -5.1 | -60 | -1.4 | -105 | 1.6 | on Y3 |
| Y4 | cave_ledge_b | -3.9 | -49.8 | -4.6 | -140 | 1.1 |  |
| J4 | crop_crystalroot | -3.4 | -49.8 | -4.1 | -140 | 1.6 | on Y4 |
| Y5 | cave_ledge_b | 2.2 | -55.6 | -5.6 | 158 | 1.1 |  |
| J5 | crop_crystalroot | 2 | -55.6 | -4.9 | 158 | 1.6 | on Y5 |
| Y6 | cave_ledge_b | -0.5 | -55.6 | 6 | -5 | 1.1 |  |
| J6 | crop_crystalroot | -0.5 | -55.6 | 5.3 | -5 | 1.6 | on Y6 |
| Y7 | cave_ledge_b | -6 | -51 | 0.5 | -85 | 1.1 |  |
| J7 | crop_crystalroot | -5.3 | -51 | 0.5 | -85 | 1.6 | on Y7 |
| Z1 | cave_ledge_b | 5.4 | -60.8 | -2.5 | 115 | 1.3 |  |
| I1 | crop_melon | 4.7 | -60.8 | -2.2 | 115 | 2 | on Z1; fist-sized until bed 5 |
| Z2 | cave_ledge_b | -2.5 | -60.4 | -5.4 | -155 | 1.3 |  |
| I2 | crop_melon | -2.2 | -60.4 | -4.7 | -155 | 2 | on Z2; fist-sized until bed 5 |
| Z3 | cave_ledge_b | 4.2 | -54 | 4.2 | 45 | 1.3 |  |
| I3 | crop_melon | 3.7 | -54 | 3.7 | 45 | 2 | on Z3; fist-sized until bed 5 |
| Z4 | cave_ledge_b | -3.4 | -50.6 | 4.9 | -35 | 1.3 |  |
| I4 | crop_melon | -3 | -50.6 | 4.3 | -35 | 2 | on Z4; fist-sized until bed 5 |
| D7 | cave_root | 5.7 | -54 | 0.5 | 85 | 1.2 | hangs down the wall, a hold |
| D8 | cave_stalactite | 1.4 | -50.5 | 5.4 | 15 | 0.7 | on the wall |

### 4.7 Root chamber: huge, warm, 24 m wide. y -62 to -83
You drop out of gate 3 onto the crown of the root, 6 m below. The root lights only under your hands until it wakes: each planted hand leaves a 1 m glow that fades over 4 s.

| id | model | x | y | z | turn | scale | note |
|---|---|---|---|---|---|---|---|
| K3 | cave_collar | 0 | -62 | 0 | 60 | 1 | top -62, underside -63 |
| P19 | cave_petal | 4.8 | -62 | 2.7 | 60 | 1 | gate 3; open it hangs to -67.5 |
| P20 | cave_petal | 0 | -62 | 5.5 | 0 | 1 |  |
| P21 | cave_petal | -4.8 | -62 | 2.7 | -60 | 1 |  |
| P22 | cave_petal | -4.8 | -62 | -2.8 | -120 | 1 |  |
| P23 | cave_petal | 0 | -62 | -5.5 | -180 | 1 |  |
| P24 | cave_petal | 4.8 | -62 | -2.8 | 120 | 1 |  |
| R7 | cave_shaft | 0 | -73 | 0 | 0 | 2, 1, 2 | ring, -63 to -73 |
| R8 | cave_shaft | 0 | -83 | 0 | 90 | 2, 1, 2 | ring, -73 to -83 |
| R9 | cave_floor | 0 | -83 | 0 | 0 | to 24 m wide | top face at -83 |
| BIG | cave_giant_root | 0 | -83 | 0 | 0 | to 14 m tall | crown at -69, right under gate 3 |
| KN1 | farm_bed | 0 | -81 | 3.6 | -180 | 1 | knot 1, amber, middle mound only |
| KN2 | farm_bed | -2.5 | -76.5 | -1.5 | 60 | 1 | knot 2, teal, middle mound only |
| KN3 | farm_bed | 2 | -72 | -1.2 | -60 | 1 | knot 3, violet, middle mound only |
| C8 | mushroom_cap | -2.1 | -83 | 5.6 | -20 | 3 | sprouts when knot 1 fills |
| C9 | mushroom_cap | -4.7 | -83 | 1.7 | -70 | 3 |  |
| C10 | mushroom_cap | -4.5 | -83 | -2.1 | -115 | 3 |  |
| C11 | mushroom_cap | -2.1 | -83 | -5.6 | -160 | 3 |  |
| V7 | crop_vine | -3.8 | -63 | -2.2 | -120 | 4 x 0.95 | 9 m long; drops when knot 2 fills |
| V8 | crop_vine | -1.1 | -63 | -4.3 | -165 | 4 x 0.95 |  |
| V9 | crop_vine | 2.2 | -63 | -3.8 | 150 | 4 x 0.95 |  |
| V10 | crop_vine | 4.3 | -63 | -1.1 | 105 | 4 x 0.95 |  |
| U7 | mushroom_puff | -1 | -75.4 | -2.7 | 20 | 2 | on the root; swells when knot 2 fills |
| U8 | mushroom_puff | 0.9 | -73.8 | -2.4 | -20 | 2 | on the root; swells when knot 2 fills |
| CROWN | mushroom_cap | 0 | -69 | 0 | 0 | 7, 2.5, 7 | the lift; a closed bud until knot 3 fills |
| D9 | cave_pillar | 9.9 | -83 | 3.6 | 70 | 1.4 | dressing at the wall |
| D10 | cave_pillar | -0.4 | -83 | 10.5 | -2 | 1.4 |  |
| D11 | cave_pillar | -10.1 | -83 | 2.9 | -74 | 1.4 |  |
| D12 | cave_pillar | -5.9 | -83 | -8.7 | -146 | 1.4 |  |
| D13 | cave_pillar | 6.5 | -83 | -8.3 | 142 | 1.4 |  |
| D14 | cave_crystal | 7.3 | -79 | 8.7 | 40 | 1.2 | glow accent |
| D15 | cave_crystal | -11.2 | -79 | -2 | -100 | 1.2 |  |
| D16 | cave_crystal | 5.7 | -79 | -9.9 | 150 | 1.2 |  |

### 4.8 Lights and colours
Small lights have no shadows. Asleep = 0.2 x energy and colour #5a6b8c. They fade up as the front reaches them.

| area | light at (x, y, z), range, energy | awake colour | walls | accents |
|---|---|---|---|---|
| farm | sun, 50 degrees high, from the +X +Z side, shadows | see section 5 | | |
| layer 1 | (0, -7, 0) 13 m, 1.0; (0, -16, 0) 12 m, 1.2 | #ffb45a, #ff7e5f | #b5654a | gold #ffd45e |
| layer 2 | (0, -26, 0) 15 m, 1.2; (0, -37, 0) 14 m, 1.0 | #35e0c8, #a6f25a | #1f7f86 | magenta #ff4fb0 |
| layer 3 | (0, -49, 0) 11 m, 0.9; (0, -59, 0) 11 m, 0.9 | #9a7bff, #d9e6ff | #3a2f78 | ice #bff4ff |
| root chamber | (0, -66, 0) 12 m, 1.0; (5, -79, 5) 16 m, 1.4 | #ffe3a0, #ff9f6b | #6b3b52 | all three layer colours |
| hearts, pulse, blade | on the object, 5 m, 4 m, 6 m | layer colour, white-gold, #fff27a | | |

## 5. The farm changes
The farm is the progress bar. Changes happen in front of you when you pour, never while you are away.

| after | sky and light | land and sound |
|---|---|---|
| start | pale haze, top #a9b9c4, horizon #d9d4c7, sun energy 0.6 | dry yellow-green grass, sails still, only wind |
| seed bed | | the stone flower opens, warm air shimmers over the hole |
| wave 1 | haze lifts, top #7fc4e8 | grass near the hole turns fresh green (radius 9 m) |
| bed 1 | | windmill turns, its creak keeps the beat |
| bed 2 | top #4fb4f0, horizon #ffe9b8, energy 0.9 | green reaches the fence, beds 1 and 2 are a bounce and climb spot |
| wave 2, bed 3 | | teal veins glow along the root lines, bed 3's vines sway |
| bed 4 | top #3f9cf0, energy 1.0 | trees fill out (scale 1.0 to 1.15) |
| wave 3, bed 5 | light turns golden, horizon #ffc98a | crystalroots chime in the wind on the beat |
| bed 6 | top #3b6fd6, horizon #ff9f6b | melons tug at their stems: the way to the floating rock |
| finale | dusk: top #2a2f7a, horizon #ff8a5c, sun low, energy 0.8, large stars | every plant, root line and window glows |

Grass colour is one shader value (radius of green). No extra models.

## 6. Learning without words
| thing | how the space teaches it |
|---|---|
| take the knife | It stands in a mushroom, handle towards you, about 3 m away, the brightest thing in view. Pulling the knife out leaves a cut that pops the cap half open |
| holsters | Let go and the knife flies to your chest in 0.3 s with a click and a buzz on that side. It glints once when a hand comes within 0.25 m |
| catch | It happens by itself: pieces tumble, then stream into your free hand and circle the wrist as seeds |
| more cuts, more seeds | Each piece pops into the hand with its own rising note. Two pieces, two notes. Six pieces, a little tune |
| pour | The seed bed is 2 m away with a tiny cap in it. When a hand with matching seeds comes within 1.5 m, the seeds lean towards the soil like filings to a magnet |
| enough | The seeds of that kind snap into a tight, even ring round the wrist |
| where to go | The pulse runs there. The heart is the only thing beating |
| which plant | The seedling in the spot, and the rim in the layer colour |
| bounce | A cap squashes 15% under a slow hand, so a fast one is an obvious idea. C1 and C2 are at the start |
| the breath | After wave 1 the specks rise past you and cut pieces float. Any wide-armed hop from M7 lifts you |
| fell a tower | T3 stands over the path to M7: cut it for the harvest and it lands as a bridge |
| swing | Vines unroll straight into your view, one after another |
| snap ride | S1's coil hangs at hand height by the floor. Cutting it sends the stem whistling up without you. Next time you hold on |
| lit blade | One bulb in total darkness. Cutting it lights the blade, and X1 slides out right next to you |
| crystalroot | A slow cut rings and bounces off. Everyone swings harder |
| float | A melon stem cut on the farm: it lifts off and drifts away. Bed 6 shows it, layer 3 repeats it |
| finale | The knots are beds, with seedlings, in the three layer colours |

If a player does nothing for 60 s **(g)**, the thing to do next pulses once, softly. Nothing else.

## 7. Secrets and mastery

**Seven light moths.** A dim, folded speck (engine-made: small glowing sphere, two flapping quads). Touch it: it wakes, circles you once and flies off to the farm. One of the 7 buds on tree F4 lights. That tree is the counter. All 7: the tree blooms and **touching its trunk turns day into night and back**, for good. Moth 6 needs a melon or a great throw. Moth 7 needs the sails.
| moth | area | where | x, y, z |
|---|---|---|---|
| 1 | Layer 1 | under ledge M3 | (3.6, -11.3, -3.7) |
| 2 | Layer 1 | side shelf O6 | (3.8, -12.3, -3.9) |
| 3 | Layer 2 | on the ceiling, beside S5 | (6.9, -21.4, -4) |
| 4 | Layer 3 | high on the wall, seen only by blade light | (2.8, -47.6, 4.8) |
| 5 | Root chamber | floor, behind the root | (0, -82.4, -10.8) |
| 6 | Farm | top of the floating rock F26 | (5.8, 15.6, -10) |
| 7 | Farm | nose of the windmill | (-6.8, 6, -9.2) |

**Four note runs.** A floating dot hums. Touch it with hand or head (0.4 m) and the next lights, for 5 s **(g)**. Eight dots play a rising scale. Miss one and the first dot hums again, no fail sound. Finish: the eight notes play back as a tune over the groove, the route keeps a faint ribbon, and a chime crystal hangs under the eaves of the house: slap it for that tune. They appear once their layer is awake (the farm's after bed 1).
| run | dots 1 to 8 (x, y, z) |
|---|---|
| Layer 1, cap ladder | (0.5, -13.8, 4.8) (-1.8, -11.4, 4.5) (0.5, -9, 4.8) (-1.8, -6.6, 4.5) (0.5, -4.2, 4.8) (0.9, -3.6, 3.5) (1, -1.2, 2.6) (0.5, 1.4, 3) |
| Layer 2, vine necklace | (6.2, -25.2, 2.3) (2.8, -25.2, 6) (-2.3, -25.2, 6.2) (-6, -25.2, 2.8) (-6.2, -25.2, -2.3) (-2.8, -25.2, -6) (-0.2, -25.2, -6.6) (2.2, -26.4, -6.7) |
| Layer 3, crystal climb | (-2.7, -57.9, 4.1) (-4.5, -56.1, 1.8) (-4.8, -54.4, -1) (-3.4, -52.7, -3.5) (-0.9, -50.9, -4.8) (2, -49, -4.4) (4.1, -47.4, -2.5) (4.8, -45.7, 0.2) |
| Farm, over the roofs | (0, 1.4, 10) (-1.9, 2.8, 9.8) (-5.8, 3.4, 9.3) (-10.5, 6.3, 8) (-13, 3, 0.5) (-13.6, 6.6, -5) (-10.4, 5, -8.7) (-7.5, 8.9, -11) |

**Skills with their own reward, no marker needed:** cut chains, six cuts on one cap before it lands, cutting plants in passing on a dive, floor to farm without the breath, felling T2 onto O6, a dive from the top that ends on the crown.

## 8. The finale

**8.1 The last trip.** Gate 3 opens after bed 6. On the way down you see the knots' three colours from the gate. Each wants 10 seeds of any plants from its layer. Leftovers count. Otherwise harvest on the way down with everything you have learned, or let the breath, which now reaches down to the crown, take you back up.

**8.2 The knots.** Any order works. Lowest first is easiest.
- **KN1, amber:** four big caps sprout on the chamber floor and launch at 10 m/s (5 m high), up to KN2's height.
- **KN2, teal:** four 9 m vines drop from the ceiling around the root, and two puffs swell on its side: swing or kick to KN3.
- **KN3, violet:** the crown bud on top loosens and glows.
- Each also lights a third of the root's veins and adds one part to the quiet music.

**8.3 The breath in.** At the third knot, wherever you are: a front runs *inwards*, from the farm down to the crown, 69 m in 12 beats (7.2 s, 9.6 m/s). Behind it every layer goes quiet and dims to 35%. The cave gathers all its light in the crown. Music folds away with it, layer by layer. Then only the heartbeat, for as long as you like.

**8.4 Wave 4, "the whole world".** Hold the crown bud (same as a heart).

| time | what you see | what you hear and feel |
|---|---|---|
| T 0.0-3.6 | Light climbs the root's veins from the floor up to your hands | Low voices rise with it. Rumble 0.1 to 0.6 |
| 3.6-4.8 | The bud opens into a wide mushroom under you. Dark all round | Near silence, one breath |
| **4.8 the drop** (beat 0) | Light floods down the root, out over the floor, up the walls and across the ceiling, closing in on the gate above you. `s` = radius + height above the floor (on the ceiling: 32 + 12 - radius), **8 m/s**. Caps, vines, pillars bloom | Everything plays, voices and all, melody still held back. Thump 1.0 for 0.25 s |
| **beat 8** | It meets above you and shoots into the shaft as one ring | The melody starts. The crown lifts off |
| beats 8-32 | The ring climbs from -63 to 0 at **4.4 m/s**. If a hand or your body is on the crown, it rises at the same speed 7 m behind, so **each layer bursts open just ahead of you**. Layer 3 at beats 8-16, layer 2 at 16-24, layer 1 at 24-32 | Each layer's own part takes the lead for its 8 beats. A swell in the hands at -41 and -20 |
| **beat 32** (24 s) | The ring breaks out of the ground and runs over the farm to the edge, 7.5 m/s, 4 beats | Second hit, the loudest moment of the game |
| beats 36-44 | It reaches the horizon and closes over the sky from all sides into dusk and stars. You come up through the flower at beat 35 and slow to a stop at y 12 by beat 41, the whole farm under you | The full tune, once through. Then it settles into the calm full mix |

**Always free:** no locked view, no fixed hands. Hop off and the breath holds you. Stay below and you see it from the ground: the ring leaves without the crown, and the crown takes you up later whenever you hold it. The crown starts with 1.2 s of easing and stops the same way.

**8.5 Afterwards.** Credits: none in the world.
- The crown stays at y 12: a lookout in reach of the breath (its top rises to y 11) and a 80 m dive back down to the root, with a soft catch.
- Breath everywhere, including radius 8 m in the root chamber.
- **Hollows:** 6 small beds take *any* plant and can be cleared by cutting the stump at soil level (it does not regrow there). 2 on the farm (HO1, HO2), 4 on ledges: M3, N2, N5, H3 (0.8 m from the ledge's open edge, `farm_bed` scale 0.6). Bounce caps, vines and melons where you want them: build your own route. This is what free play is about.
- Moths and note runs still to find. Everything regrows. Day and night from the tree.
- Honest limit: this is a place to relax and play for another 15 to 30 minutes **(g)**, not endless content.

## 9. Sound and music
All made in code at load on a worker thread, 22,050 Hz, 16-bit mono, kept as `AudioStreamWAV` loops. 9.6 s = 211,680 samples = 0.4 MB each. Cache them in `user://`.

**Key:** D major pentatonic (D E F# A B). **100 BPM**, half-time feel (backbeat on beat 3). Loop of 4 bars, roots D, G, B, A (MIDI 38, 31, 35, 33). Warm, low, spacious. Nothing sweet or toy-like: the bass and the space make it cool.

| part | sound (all simple synthesis) | notes |
|---|---|---|
| Air | filtered noise plus two soft triangle waves, D3 and A3, slow swell | whole loop |
| Pluck | thumb piano: sine plus 5.4 x overtone, 0.5 s decay | 8ths, MIDI, - is rest: `62 - 69 - 71 69 - 66 / 62 - 71 - 69 66 - 64 / 66 - 71 - 74 71 - 69 / 64 - 69 - 71 69 - 64` |
| Bass | sine with slight drive, 60 ms pitch drop at the start | roots: beat 1 long, "and" of 2 short, beat 4 short |
| Kit 1 | soft kick (sine 110 to 45 Hz), shaker | kick 1 and the "and" of 3, shaker 8ths |
| Kit 2 | brushed snare, open hat | snare 3, hat on off-beats |
| Kit 3 | shaker 16ths, two low toms | toms last half of bar 4 |
| Pan | steel pan: sine plus 2 x and 3 x overtones, 0.4 s | off-beat pairs, roots plus 24 and 31 |
| Glass | bell: sine plus 2.76 x and 5.4 x, 3 s decay, echo 0.45 s | 78 / 76 / 74 / 71, one per bar, plus a high answer on beat 3.5 |
| Voice | saw through two vowel filters (700 and 1100 Hz), slow attack, 4 detuned | root, fifth and tenth, whole bars |
| Lead | soft square, slight glide | beats: `74 74 74 78 / 76 76 74 74 / 71 71 71 74 / 76 (hold)` |

**What plays when**
| moment | parts |
|---|---|
| start | Air |
| seed bed poured | held back: heartbeat (two sine thumps, 50 Hz, 50 BPM), drips |
| **drop 1** | Pluck, Bass, Kit 1 all at once, over Air |
| bed 1 | Pluck gains an echo |
| bed 2 full, layer 2 asleep | held back: heartbeat |
| **drop 2** | drop 1's parts + Pan at beat 0, Kit 2 at beat 16 |
| bed 3 | off-beat hat a little louder |
| bed 4 full, layer 3 asleep | held back: heartbeat |
| **drop 3** | Glass alone on the false drop; then Bass an octave lower with a slide, Kit 3, Glass. Pan, Pluck, Air join at beats 4, 7, 10 |
| knots 1, 2, 3 | quiet: Air + Pluck / + Pan / + Glass, no drums |
| **drop 4** | all + Voice; Lead from beat 8 |
| after | all parts, mixed by place |

**Mix by place:** Air is loudest on the farm, Pluck in layer 1, Pan in layer 2, Glass in layer 3, Voice in the root chamber: own area 100%, next one 60%, further 30%. Fades 1.5 s. Bass and drums are even everywhere.

**Landing on the beat.** While music is held back all parts are stopped, only the heartbeat runs. At the drop start all parts together from sample 0 (`AudioStreamSynchronized`, volumes per part). Clock = playback position + time since last mix - output latency. Drop hits land with the light within 30 ms **(g)**.

**Effects, all pitched to the scale:** cut (short noise swish + wet click, pitch by cut chain), piece lands (soft tick, quieter if many), seed into the hand (soft pop, one scale step up each within a stream), seeds pouring (the same notes running down), ring closes (two-note chord), cap bounce (low, soft "doomp", a falling sine), puff, stem snap, bell on light steps, "ting", stone petals, breath wind (louder with speed, both ears), hand on stone / wood / plant (three quiet taps). Mix at most 24 voices.

## 10. Saving
One JSON file, `user://save.json`, written to a temporary file and then renamed.
- version, seeds and kind in each spot, gates open, hearts awake, bed 1/3/5 effects, knots, finale done
- seeds carried, per kind; knife taken or not
- moths (7 yes/no), note runs (4 yes/no), hollows (kind or empty), day or night

Save after each spot, heart, gate, moth and run, every 20 s if the seeds changed, and when the app is paused or closed. Not saved: loose pieces, regrow timers, position. You always start at START on the farm: the breath makes any place 10 s away. If the game closes between a full bed and its gate, or during a wave, load with the gate open and the heart ready, so no wave is ever lost unseen.

## 11. Build order
Build in this order. Boxes stand in for missing models. Each step works in the main scene before the next.

| # | who | build | done when |
|---|---|---|---|
| 1 | movement | player, grip, holdables, feel panel, the calls in 11.1 | its own tests pass |
| 2 | gameplay | slicing, plant, piece, regrow; knife; harvest | test: a cap cut into 4 pieces gives 4 seeds, into 9 gives 6; a piece dropped 15 m still arrives; seeds pour into a spot and are counted |
| 3 | gameplay | beds, spots, seedlings | test: right seeds flow, wrong ones stay on the wrist, the 10th completes a spot |
| 4 | gameplay | layout loader: read section 4 as data (one table per area), merged scenery | a picture of each area; counts match the tables; under 150 draw calls and 300k triangles per view |
| 5 | gameplay | breath, dive, soft catch, edge wind, floating pieces | test: arms wide from -62 reaches y 0 in 11 to 14 s; a fall from the farm never lands faster than 3 m/s |
| 6 | gameplay | gates, pulse, hearts, held-back state, save | scripted run from new game to gate 3 with no player, save and load at every step |
| 7 | gameplay | front shader and wave 1, music clock, synth parts | **wave 1 pictures every 0.6 s: one cap opens per beat, front height right within 0.3 m; brightest rise at any point takes 0.5 s or more** |
| 8 | gameplay | cap, bulb, tower, then vine, puff, spiral, then light steps, crystalroot, melon | one test each: launch height, beam lands on its ledge, swing time about 4.9 s, 4.6 m snap, 12 m float |
| 9 | gameplay | waves 2 and 3, farm changes | picture strips as in 7: vines on beats 4 to 14, silence before drop 3 |
| 10 | gameplay | root chamber, knots, wave 4, crown | picture strip; crown stays 6 to 8 m behind the front; stepping off never breaks it |
| 11 | gameplay | moths, note runs, hollows, all effects | each saved and shown once |
| 12 | all | full scripted playthrough, then APK | no errors, APK builds. Then the owner's headset test |

Steps 1 to 7 are the heart of the game. If they are great, the rest is more of a good thing.

### 11.1 Calls the gameplay coder needs from the player
1. `Player.velocity` can be **set** in a physics step (bounce, puff, breath, soft catch).
2. `PlayerHand.release()`: drop a plant or grip at once (bounce).
3. `Player.is_supported() -> bool`: any hand planted or gripping (breath off).
4. A gripping hand follows a moving body, and its speed counts in the fling (vine, stem, melon, crown, sails).
5. `Feel.max_fall_speed`, 12 m/s.

### 11.2 Models
**Extra models, only two:** `cave_collar` and `cave_petal` (sizes in 4.1). Until they exist use an engine cylinder ring and a wedge.
The windmill's sails are already their own model. Knots and hollows reuse `farm_bed`. The cave pieces are not made yet: 4.1 has the sizes to make them in.
Hearts, pulse, root lines, spiral stems, moths, dots and specks are engine-made.

### 11.3 Cut first if it runs over
1. Hollows (keep the lookout and dive). 2. Note runs. 3. Kit 3 and part mix by place. 4. Trembling vines and thread in wave 2's build-up. 5. Melon slicing mid-ride. 6. Moths 3, 4, 5. 7. Growing-tip vine ride. 8. Farm bed versions of vine and spiral (stand still, only harvest).

**Never cut:** the breath, the silence before each drop, four different waves, hang time on cut pieces.

**Not worth building, on purpose:** shop, money, tools to upgrade, crafting, watering, weather, day timer, map, inventory screen, carry limit, creatures that act, more plants, more layers, hand-held pieces.

## 12. Boredom review
Played in my head as someone who has seen it all twice. Not tested: only play will tell.

| dull part | what the plan does about it | still a worry? |
|---|---|---|
| Climbing home, seven times | The breath, controlled by your arms, 4 to 12 s | Rising may feel passive. Keep it quick, never slower than 5 m/s |
| The breath makes climbing pointless | It only fills the middle. All plants, hearts and secrets are at the walls, and plant routes are faster | Yes. Watch whether players still climb by choice |
| Seven rounds of the same errand | Each trip has a new verb, the same layer is never harvested the same way twice, and extra seeds always count later | A bit in trips 5 and 6. If it drags, lower a spot from 10 to 7 seeds |
| Going back for a piece that fell away | Every piece you cut reaches you, from any distance in the area | No |
| Collecting plays itself, so harvesting could turn mindless | The skill moved into the cut: one piece = one seed, hang time and the 1 s window reward slicing the same cap four times in the air. Every plant wants another kind of cut (2.2), and every one of them is also a tool for moving | **The biggest open question.** If players just chop once and leave, raise the hang time first, then the seeds per plant |
| Waiting for plants | Supply is above need at 5 pieces a plant: 5 caps for 4, 5 bulbs for 2, 3 towers for 2, 6 vines for 4, 6 puffs for 2, 5 spirals for 4, 7 crystalroots for 6, 4 melons for 2. One cut per plant needs regrowth, 12 to 60 s | A little for players who cut once per plant | No |
| Waiting at a bed | 2.4 s growth, then a pulse to chase | No |
| Falling past old layers late in the game | 5 to 7 s dive you steer, with dots and plants to cut in passing | No |
| The quiet gap is too long | It lasts as long as the way to the heart, 1 to 4 minutes, music half on in awake layers | If players get lost, make the heart brighter, do not shorten the silence |
| Second wave feels like the first | Different shape, direction, length, colour and musical trick. One goes round you, one lies to you, one carries you | No |
| Layer 3 dark = annoying | You carry the light within seconds, and after bed 5 steps stay out | Check black levels on the headset |
| Finale is a fetch quest | All of it is on the way down, lets you use every route, and leftover seeds count: careful cutters walk straight in | No |
| The farm is only a drop-off | Caps, tower, puffs, melons work there; sails to ride; two moths and a run | Weakest before bed 1. That is 3 minutes |
| Nothing after the end | Lookout dive, hollows, night, secrets | It does end. That is right for this project |

### For the headset test, in this order
1. Breath and 80 m dives: comfortable? Arm width natural? 2. Hop sizes in 4.2. 3. Wave 1: goosebumps, or tweak speed. 4. Lights and dark on the real screen, no flicker. 5. Frame rate during wave 3, when three layers are in view.
