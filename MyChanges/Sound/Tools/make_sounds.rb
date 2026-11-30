# MyChanges: makes all the game's sounds from scratch (no recordings, nothing downloaded).
# Run from the project folder:   ruby MyChanges/Sound/Tools/make_sounds.rb
# It writes the .wav files into MyChanges/Sound/. You can replace any of them with a real
# recording of the same name and the game will play that instead.
#
#  footstep_1..4   very soft steps, like walking on grass and cotton
#  forest_loop     quiet night forest: wind, leaves, a far creak, a distant owl (loops)
#  drone_loop      creepy, very quiet music: low beating drone and dissonant swells (loops)
#  crow_caw        a harsh crow, far away in the forest, with a long dark echo
#  dash            soft angelic shimmer for the dash
#  orb_summon      soft choir "aah" when you call the orb
#  orb_dismiss     soft falling chime when you put the orb away
#  orb_place       warm bell when the orb goes into a holder / box
#  orb_recall      soft rising shimmer when the orb comes back

require_relative "dsp"
srand(7)

puts "Making sounds in #{OUT}"

# ---------------------------------------------------------------- footsteps
R = 44100
4.times do |n|
  len = (0.2 * R).round
  grass = bandpass(noise(len), 1500 + rand * 900, 0.8, R)
  s = Array.new(len) do |i|
    t = i.to_f / R
    grass[i] * env(t, 0.012, 0.03 + rand * 0.004)
  end
  # A few tiny blades of grass bending.
  (3 + rand(3)).times do
    at = (rand * 0.06 * R).round
    blip = bandpass(noise(600), 3000 + rand * 1500, 2.0, R)
    blip.each_with_index { |b, j| s[at + j] += b * 0.35 * Math.exp(-j / 120.0) if at + j < len }
  end
  # Soft cotton thump underneath.
  len.times { |i| t = i.to_f / R; s[i] += Math.sin(TAU * (75 + n * 6) * t) * 0.5 * env(t, 0.006, 0.03) }
  s = lowpass(s, 3800, R)
  write_wav("footstep_#{n + 1}", normalize(s, 0.6), R)
end

# ---------------------------------------------------------------- forest ambience
AR = 22050
alen = 44 * AR
brown = 0.0
wind = Array.new(alen) { brown = (brown + (rand * 2 - 1) * 0.02) * 0.998 }
wind = lowpass(wind, 500, AR)
gust = ->(t) { 0.55 + 0.25 * Math.sin(TAU * 0.043 * t) + 0.2 * Math.sin(TAU * 0.11 * t + 1.3) }
whistle = bandpass(noise(alen), ->(i) { 520 + 160 * Math.sin(TAU * 0.031 * i / AR) }, 6.0, AR)
leaves = highpass(noise(alen), 2500, AR)
forest = Array.new(alen) do |i|
  t = i.to_f / AR
  g = gust.call(t)
  wind[i] * 9.0 * g + whistle[i] * 0.05 * g**3 + leaves[i] * 0.02 * [g - 0.55, 0].max**2 * 4
end
# Far wooden creaks.
[9.5, 31.0].each do |at|
  clen = (1.1 * AR).round
  phase = 0.0
  creak = Array.new(clen) do |i|
    t = i.to_f / AR
    f = 70 + 25 * Math.sin(TAU * 1.3 * t) + rand * 15
    phase += f / AR
    saw = 2 * (phase % 1) - 1
    saw * Math.sin(Math::PI * t / 1.1)**2
  end
  creak = bandpass(creak, 900, 1.5, AR)
  creak.each_with_index { |c, j| forest[(at * AR).round + j] += c * 0.08 }
end
# A distant owl (two soft hoots).
[[19.0, 1.0], [19.7, 0.8]].each do |at, amp|
  hlen = (0.55 * AR).round
  hlen.times do |j|
    t = j.to_f / AR
    f = 390 - 40 * t
    forest[(at * AR).round + j] += Math.sin(TAU * f * t) * 0.035 * amp * Math.sin(Math::PI * t / 0.55)**3
  end
end
forest = reverb(forest, AR, room: 0.85, damp: 0.6, mix: 0.3, tail: 0.0)
forest = crossfade_loop(forest, 3 * AR)
write_wav("forest_loop", normalize(forest, 0.7), AR)

# ---------------------------------------------------------------- creepy drone music
dlen = 48 * AR
f = ->(n) { n / 48.0 } # every frequency fits a whole number of times in the loop
voices = [
  [f.(2640), 0.30, f.(2), 0.0],   # A1 55 Hz
  [f.(2670), 0.26, f.(3), 1.0],   # slightly off: slow beating
  [f.(1320), 0.18, f.(1), 2.0],   # sub
  [f.(5280), 0.10, f.(5), 0.5],   # A2
  [f.(6279), 0.07, f.(4), 2.5],   # C3
  [f.(7467), 0.06, f.(3), 4.0],   # Eb3: diminished, uneasy
  [f.(5592), 0.05, f.(7), 1.7],   # Bb2: a semitone rub
]
drone = Array.new(dlen * 2) do |i|
  t = i.to_f / AR
  v = 0.0
  voices.each do |freq, amp, lfo, ph|
    swell = 0.5 + 0.5 * Math.sin(TAU * lfo * t + ph)
    v += Math.sin(TAU * freq * t) * amp * swell**2
  end
  # A thin, far-away whistle that comes and goes.
  w = Math.sin(TAU * f.(3) * t + 0.7)
  v += Math.sin(TAU * f.(84480) * t + 3 * Math.sin(TAU * f.(240) * t)) * 0.025 * [w, 0].max**6
  v
end
drone = reverb(drone, AR, room: 0.95, damp: 0.7, mix: 0.45, tail: 0.0)
drone = drone[dlen, dlen] # the second pass already has the echo of the first: seamless
write_wav("drone_loop", normalize(drone, 0.7), AR)

# ---------------------------------------------------------------- crow
caw = []
[[0.0, 1.0, 560], [0.5, 0.85, 520], [1.05, 0.7, 500]].each do |start, amp, pitch|
  clen = (0.36 * R).round
  phase = 0.0
  src = Array.new(clen) do |i|
    t = i.to_f / R
    fr = pitch - 120 * t + rand * 25
    phase += fr / R
    pulse = (phase % 1) < 0.3 ? 1.0 : -0.43
    rough = 0.75 + 0.25 * Math.sin(TAU * 68 * t)
    (pulse * 0.7 + (rand * 2 - 1) * 0.3) * rough
  end
  voiced = [[1150, 4.0, 1.0], [1750, 5.0, 0.7], [2600, 6.0, 0.4]].map { |fc, q, g| bandpass(src, fc, q, R).map { |x| x * g } }
  part = Array.new(clen) do |i|
    t = i.to_f / R
    e = [t / 0.02, 1].min * (t > 0.26 ? Math.exp(-(t - 0.26) / 0.04) : 1)
    voiced.sum { |v| v[i] } * e * amp
  end
  at = (start * R).round
  caw.fill(0.0, caw.size, at + clen - caw.size) if caw.size < at + clen
  part.each_with_index { |x, j| caw[at + j] += x }
end
caw = lowpass(caw, 3500, R)
caw = reverb(caw, R, room: 0.92, damp: 0.65, mix: 0.5, tail: 2.2)
write_wav("crow_caw", normalize(caw, 0.8), R)

# ---------------------------------------------------------------- angelic sounds
def bell(len, rate, notes, decay: 0.6, attack: 0.012, detune: 1.5)
  Array.new(len) do |i|
    t = i.to_f / rate
    notes.sum do |freq, amp|
      e = env(t, attack, decay * (440.0 / freq)**0.3)
      (Math.sin(TAU * freq * t) + 0.5 * Math.sin(TAU * (freq + detune) * t)) * amp * e
    end
  end
end

# Dash: a soft airy breath and a gentle shimmer.
dlen2 = (0.9 * R).round
air = bandpass(noise(dlen2), ->(i) { 700 + 2600 * (i.to_f / dlen2) }, 1.2, R)
dash = bell(dlen2, R, [[1318.5, 0.35], [1975.5, 0.25], [2637.0, 0.18], [3322.4, 0.1]], decay: 0.35, attack: 0.03)
dash = dash.each_with_index.map { |x, i| t = i.to_f / R; x + air[i] * 0.5 * Math.sin(Math::PI * [t / 0.5, 1].min)**2 }
dash = reverb(dash, R, room: 0.85, damp: 0.4, mix: 0.45, tail: 1.2)
write_wav("dash", normalize(dash, 0.55), R)

# Orb summon: a soft choir "aah".
slen = (1.6 * R).round
summon = Array.new(slen) do |i|
  t = i.to_f / R
  e = [t / 0.35, 1].min * (t > 0.9 ? Math.exp(-(t - 0.9) / 0.25) : 1)
  vib = 1 + 0.004 * Math.sin(TAU * 5.2 * t)
  [440.0, 554.4, 659.3, 880.0].sum do |freq|
    [-0.6, 0.0, 0.7].sum { |d| s = (freq + d) * vib * t; (2 * (s % 1) - 1) }
  end * e
end
summon = lowpass(lowpass(summon, 1400, R), 1800, R)
summon = reverb(summon, R, room: 0.9, damp: 0.5, mix: 0.45, tail: 1.5)
write_wav("orb_summon", normalize(summon, 0.5), R)

# Orb dismiss: two soft falling notes.
dm = bell((0.5 * R).round, R, [[1318.5, 0.4], [2637.0, 0.1]], decay: 0.25) +
     bell((0.8 * R).round, R, [[987.8, 0.4], [1975.5, 0.1]], decay: 0.35)
dm = reverb(dm, R, room: 0.85, damp: 0.5, mix: 0.4, tail: 1.2)
write_wav("orb_dismiss", normalize(dm, 0.45), R)

# Orb place: a warm bell with a little sparkle.
place = bell((1.4 * R).round, R, [[440.0, 0.5], [659.3, 0.3], [880.0, 0.2], [1318.5, 0.12], [2217.5, 0.06]], decay: 0.7, attack: 0.008)
place = reverb(place, R, room: 0.9, damp: 0.45, mix: 0.4, tail: 1.5)
write_wav("orb_place", normalize(place, 0.5), R)

# Orb recall: a soft rising shimmer.
rlen = (0.8 * R).round
phase = 0.0
recall = Array.new(rlen) do |i|
  t = i.to_f / R
  fr = 660 * (1.5**(t / 0.8))
  phase += fr / R
  (Math.sin(TAU * phase) + 0.4 * Math.sin(TAU * phase * 2)) * Math.sin(Math::PI * t / 0.8)**2 * 0.5
end
recall = reverb(recall, R, room: 0.85, damp: 0.45, mix: 0.4, tail: 1.0)
write_wav("orb_recall", normalize(recall, 0.45), R)

puts "Done."
