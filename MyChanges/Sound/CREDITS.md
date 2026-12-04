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
- **Voices** (voice_line_1..24.wav): from your voice-lines recording (a .MOV from your phone),
  cut into 24 lines at the pauses and made creepy: cleaned and evened out, lower with a slow
  pitch wobble, a deep dragging undertone and a breathy whisper of the same words, darker, a
  reverse-echo swell before each line and a long dark echo (`Tools/make_voices.rb`). The game
  plays one now and then from a random side. They replace the whispers below, which are no
  longer played while the voice lines are there.
- **Whispers** (voice_whisper_1..4.wav): from your recording `Luutavuorenkatu.m4a`: cut into 4
  whispers at the natural pauses, a little lower, a faint deeper voice along with it, a long
  dark echo (`Tools/make_whispers.rb`). They replace the made-up creepy_whisper sounds.
- **Background whisper** (background_whisper.wav): from your recording
  `ScreenRecording_12-03-2026_09-19-19.mp3`: cut to the whisper, soft fades, a little lower, a
  long dark echo (`Tools/make_background_whisper.rb`). The game plays it faintly and far away
  every 20-45 seconds, drifting slowly around you.
- **The grabbing tree's voice** (tree_voice.wav): from your recording
  `ScreenRecording_12-03-2026_09-22-30.mp3`: silence cut, a little lower and slower, a dark
  echo, the end joined onto the start so it loops (`Tools/make_tree_voice.rb`). The tutorial's
  grabbing tree says it on a loop: loud beside the tree, fading as you walk on, then silent.
- Made with `Tools/make_from_recordings.rb`.

If any of these recordings is not yours (for example downloaded from somewhere), check its
license before you share the game, and credit it here.

## Made from scratch
All other sounds (forest, drone, deep rumble, creepy one-shots, orb sounds, the old made-up dash.wav (only used if dash_1.wav is removed), and the old
made-up crow_caw.wav, which is no longer used) were made with `Tools/make_sounds.rb` and
`Tools/make_creepy.rb`. No recordings.

## Font
Marcellus (Assets/UI/Fonts/Marcellus-Regular.ttf), used for the level hints and tutorial bar,
SIL Open Font License 1.1, see `Assets/UI/Fonts/OFL-Marcellus.txt`.

Cormorant Garamond (MyChanges/Menu/Fonts), SIL Open Font License 1.1, see
`MyChanges/Menu/Fonts/OFL-CormorantGaramond.txt`.

## Chase music (yours to use, you confirmed you have the rights)
- **Chase music** (chase_music.mp3): from the YouTube video `K2PjnS7ToWg`
  (https://www.youtube.com/watch?v=K2PjnS7ToWg). Plays through the chase; its loud part
  (1:04-1:57) loops while the chase lasts.
- **Chase sting** (chase_sting.mp3): from the YouTube video `vfIDFQoxqeY`
  (https://www.youtube.com/watch?v=vfIDFQoxqeY). Plays when the men turn, and again when they
  are right behind you.
- TODO: add each video's title, creator and license here before sharing the game.

## Low sanity
- **Low sanity** (low_sanity.mp3): your file `Low sanity .mp3`. Loops quietly once sanity is
  below 50 % and grows louder down to 0 (`MyChanges/Sanity/low_sanity.gd`).
- TODO: add where it comes from (title, creator, license) if it is not your own.
