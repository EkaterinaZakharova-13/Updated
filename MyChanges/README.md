# MyChanges

Everything I added lives in this folder. The only original file touched is
`project.godot` (one line: `run/main_scene` points to `main_with_forest.tscn`).
**To undo everything:** set Main Scene back to `Scenes/Levels/main.tscn`
(Project Settings → Application → Run), then delete this folder.

## How to play with it
Just press **F5** – the project now starts with `MyChanges/main_with_forest.tscn`.
It loads the normal level (`Scenes/Levels/main.tscn`) and adds my stuff on top.

## What's inside
| File | What it does |
|---|---|
| `main_with_forest.tscn` | The level + forest background + deep floor + water together |
| `Background/forest_background.tscn` | 5 parallax layers (sky, far trees, mid trees, near trees, ground) plus 2 firefly swarms. They repeat forever, so the background never ends |
| `Background/firefly_swarm.gd` | Fireflies that glide slowly on their own random paths and glow in and out |
| `Background/Images/` | The background pictures, full resolution (7680x1080) so they stay sharp |
| `Background/crisp_edges.gdshader` | Tightens the soft painted tree edges so they look sharp on screen |
| `Water/water.gd` + `Water/Frames/` | Animated water in the pit (replaces the old teal blocks), 10 looping frames, fading to black in the deep |
| `Water/water_reflection.gdshader` | Rippling reflection of the forest on the water |
| `Effects/glow_and_shadows.gd` | Glow around the character and the orb, soft shadows under the character, orb and hunters. Also makes the orb smaller (`Orb Scale`, 0.66 = two thirds) |
| `Platforms/platforms.gd` | Painted islands for the platforms. The copies of a platform in the 3 lanes are merged into one, which is solid in every lane (no lane switching needed) and always fully bright. The original lane bodies stop colliding but still drive the on/off switches. All platforms stay where the level puts them, with a few small nudges so every jump works (`Moved Platforms` / `Removed Platforms` in the Inspector, every jump tested in Godot). Orb holders work with F from every lane. The first water stone stays hidden until your orb has been in the first box (`Appear After Orb`); platforms that appear rise out of the water with a sound (`platform_appear.wav`, your recording; `Appear Sound Db`). Falling in the water hides that stone again and puts the box back, so you put the orb in again every life. Crates, plates, orb holders and hunters move along with their platform. Settings: `Platforms` node → Inspector |
| `Tutorial/tutorial.gd` | The tutorial at the start (you start at x -2000). One line at the bottom middle of the screen says what to do next, and once you have done it, it fades away for good: walk, jump, then two gates you must clear: THE THORNS (dash through them) and THE SEALED SHRINE (R to call your orb, F to give it to the shrine, then F to call it back). In the level: the first hunter (lanes), the first box and the first orb holder. After you reach the first box, falling in the water respawns you just before the water (`Checkpoint X`), not at the tutorial start. Font: Cormorant Garamond (`Menu/Fonts`, free OFL licence). Settings: `Tutorial` node -> Inspector |
| `Sound/sound.gd` + `Sound/*.wav` | All sounds, made from scratch by `Sound/Tools/make_sounds.rb` (no recordings, nothing downloaded): her footsteps and jump (your own recordings, made softer), a quiet night forest (wind, leaves, a far creak, an owl), a very quiet creepy drone, crows that call every time they fly into view (your own recording, made creepy and deep) while other crows answer from behind you, and soft angelic sounds for the dash and the orb. Under the forest a very low rumble, and every 10-25 s a creepy sound from a random side (twig snaps, tree groans, whispers, howling wind, a far bell; made by `Sound/Tools/make_creepy.rb`), and every 15-35 s a whisper that slowly drifts around behind you, sometimes answered from the other side (your recording, `Whisper Db`). Your own background music: put `music.ogg` (or .mp3/.wav) in `MyChanges/Sound` and it plays instead of the drone. Replace any .wav with a recording of the same name to change it. Volumes: `Sound` node -> Inspector |
| `Floor/deep_floor.gd` | Dark floor colours, deep earth under the floor, endless floor with real collision, grass edge, a different tone per lane and a moonlit edge on the lane you stand on, hides the placeholder sky and white boxes |

## Tweaking
Click the `DeepFloor` node in `main_with_forest.tscn`: all colours, depth, grass
and on/off switches are in the Inspector.
Layer speeds are each layer's `Scroll Scale` (x) in `forest_background.tscn`.
