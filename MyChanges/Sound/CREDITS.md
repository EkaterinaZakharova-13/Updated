# Sound credits

## Your own recordings
- **Footsteps** (footstep_1..7.wav): from your `Footstep.mp3`, made softer (gentler start, fewer highs).
- **Jump** (jump_1..5.wav): from your `Jump.mp3`, made softer.
- **Crows** (crow_call_1..4.wav, crow_behind_1..2.wav): from your recording
  `Luutavuorenkatu 4.m4a`, made creepy: a bit lower and slower, darker, a long deep echo and
  far crows answering. The crow_behind files are the same calls far away and muffled; the game
  plays them from the other side of you.
- **Dash** (dash_1.wav): from your recording `Luutavuorenkatu 13.m4a`: soft fade in, full while
  the dash lasts then a quicker fade, rumble and the end bump removed, a light airy echo
  (`Tools/make_dash.rb`).
- **Platform appears** (platform_appear.wav): from your recording `Luutavuorenkatu 8.m4a`: cut to
  the sound itself, soft fade, low rumble removed, a little forest echo (`Tools/make_unlock.rb`).
- **Whispers** (voice_whisper_1..4.wav): from your recording `Luutavuorenkatu.m4a`: cut into 4
  whispers at the natural pauses, a little lower, a faint deeper voice along with it, a long
  dark echo (`Tools/make_whispers.rb`). They replace the made-up creepy_whisper sounds.
- Made with `Tools/make_from_recordings.rb`.

If any of these recordings is not yours (for example downloaded from somewhere), check its
license before you share the game, and credit it here.

## Made from scratch
All other sounds (forest, drone, deep rumble, creepy one-shots, orb sounds, the old made-up dash.wav (only used if dash_1.wav is removed), and the old
made-up crow_caw.wav, which is no longer used) were made with `Tools/make_sounds.rb` and
`Tools/make_creepy.rb`. No recordings.

## Font
Cormorant Garamond (MyChanges/Menu/Fonts), SIL Open Font License 1.1, see
`MyChanges/Menu/Fonts/OFL-CormorantGaramond.txt`.
