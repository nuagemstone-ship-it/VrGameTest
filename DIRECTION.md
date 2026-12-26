# DIRECTION

What the owner wants. This file wins over anyone's taste, including the director's.
When the owner corrects something, it goes in the log at the bottom and the rule above it is fixed.

## The game
- Solo VR game for Meta Quest 3, made in Godot. A personal project.
- A small farm sits on top of a huge cave. You climb down, harvest strange plants, haul them up and grow them. What you grow takes you deeper.
- **Pull deeper:** the cave is asleep. Plants from each layer, grown on the farm, wake the next one with light, colour, music and new routes. At the bottom is the giant root that feeds everything. The farm changes as the cave wakes. It is told without words.
- **The wake moment is the big payoff:** the whole cave lights up in a wave spreading from where you woke it, and the music drops as it goes.

## Movement (matters most)
- Gilla-style arm movement: hands plant on surfaces and push the body, and swing speed becomes the jump. It should end up better than Gorilla Tag's.
- **No sliding.** A planted hand stays planted, with no jitter.
- No slippery surfaces, anywhere.
- Vertical walls can be climbed a little by pushing, without grip.
- The grip button holds on to ceilings, walls and objects so you can hang and climb. Letting go mid-swing flings you.
- No stamina.
- No thumbstick walking in the real game. (The test room may use it.)
- Speed, jump and weight can be tuned live in the headset, because only the owner can judge the feel.
- Another Axiom's GorillaLocomotion (MIT) may be used as the base. Keep its licence notice in the repo.

## Hands and body
- No visible body for now, only hands.
- Hands have 3 fingers in total: two fingers and a thumb, set close together. Our own design, not a copy of Gilla's model.
- Shape follows the owner's reference: forearm and wrist visible, slim palm, two short slim fingers in a slight V, thumb out to the side.
- Colour: orange left hand, blue right hand. Not brown or skin-coloured.
- Each hand is one connected mesh bent by a skeleton. Fingers never look like separate pieces stuck on.

## Farming
- A knife with **real mesh slicing**: crops and mushrooms split exactly where the blade passes, and pieces can be cut again. It must feel very satisfying.
- Plants regrow from the stump that is left.
- **No bag.** Cut pieces collect themselves: they tumble for a moment, then fly into your hand in a quick, satisfying stream. What you carry floats as small glowing seeds round your wrist. Hold your hand over a planting bed to pour them out.
- The limit on loose pieces is found by testing on Quest, not guessed low.

## Look
- Vibrant and toony: cel shading with outlines. Outlines go on the models, not a full-screen effect.
- Models are made in Blender.
- The first cave look (walls of repeated oval boulders, the same tunnel recoloured per layer) is rejected. The owner picks the new look from pictures before it is built.

## Mood
- Cozy, cool, chill. Never boring.
- No danger, no enemies, no dying, no fall damage. You can still drop after a jump.

## Must never happen
- "E for everyone" style: over-explaining, tutorials that talk, jokey childish dialogue.
- NPCs or dialogue.
- Bad movement or lag.
- Procedural generation. Everything is handmade.
- Multiplayer or servers.
- Anything taken from the owner's earlier repos or chats.

## How we work
- The owner talks only to the director.
- Up to 4 workers at once. The director decides when. Never two on the same file.
- Show a plan before big jobs.
- Nothing is done until the APK builds.
- Build the full game first; the owner tests it on the Quest afterwards. No small releases along the way.
- Workers save progress pictures often. The director sends them when the owner asks.
- Finished work is committed and pushed to main.

## Corrections log
- 2026-12-26: worker limit raised from 3 to 4.
- 2026-12-26: hands must be one connected mesh with skeleton animation, not separate finger shapes.
- 2026-12-26: hand shape should look like the Gilla screenshot (forearm, slim fingers, brown skin).
- 2026-12-26: owner is away from home, so make the full game before asking for a headset test, and make no small releases.
- 2026-12-26: brown hands were ugly; back to the original orange and blue, with smaller fingers.
- 2026-12-26: the owner hates how the caves look ("ugly"). New cave look needed; the farm was not part of this.
