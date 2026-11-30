# MyChanges: the deeper, creepy forest layer (run after make_sounds.rb, or on its own):
#   ruby MyChanges/Sound/Tools/make_creepy.rb
#  deep_loop        very low rumble under the forest (loops)
#  creepy_twig_1..3 a twig snapping somewhere in the dark
#  creepy_groan_1..2 an old tree groaning
#  creepy_whisper_1..2 a faint breathy whisper, far away
#  creepy_howl      the wind howling through the trees
#  creepy_bell      a far, slow, out-of-tune bell
# They play now and then from a random side (see sound.gd).

require_relative "dsp"
srand(13)
puts "Making creepy sounds in #{OUT}"

AR = 22050
R = 44100

# ---- deep rumble bed
len = 42 * AR
b = 0.0
rumble = Array.new(len) { b = (b + (rand * 2 - 1) * 0.02) * 0.999 }
rumble = lowpass(lowpass(rumble, 90, AR), 120, AR)
rumble = rumble.each_with_index.map do |x, i|
  t = i.to_f / AR
  x * (0.6 + 0.4 * Math.sin(TAU * 0.037 * t)) + Math.sin(TAU * 41.0 * t) * 0.012 * (0.5 + 0.5 * Math.sin(TAU * 0.021 * t))**2
end
rumble = crossfade_loop(rumble, 3 * AR)
write_wav("deep_loop", normalize(rumble, 0.7), AR)

# ---- twig snaps
3.times do |n|
  l = (0.5 * R).round
  s = Array.new(l, 0.0)
  (2 + rand(3)).times do |k|
    at = (k * (0.03 + rand * 0.05) * R).round
    click = highpass(noise(900), 1200, R)
    click.each_with_index { |c, j| s[at + j] += c * Math.exp(-j / (80.0 + rand * 60)) * (k == 0 ? 1.0 : 0.5) if at + j < l }
  end
  s = bandpass(s, 2200 + rand * 800, 0.9, R)
  s = reverb(s, R, room: 0.9, damp: 0.6, mix: 0.45, tail: 1.6)
  write_wav("creepy_twig_#{n + 1}", normalize(s, 0.7), R)
end

# ---- tree groans
2.times do |n|
  l = ((2.2 + n * 0.8) * AR).round
  phase = 0.0
  s = Array.new(l) do |i|
    t = i.to_f / AR
    f = 48 + n * 9 + 14 * Math.sin(TAU * (0.35 + n * 0.1) * t) + rand * 6
    phase += f / AR
    ((phase % 1) < 0.5 ? 1.0 : -1.0) * Math.sin(Math::PI * t / (l.to_f / AR))**1.5
  end
  s = bandpass(s, 420 + n * 120, 2.5, AR).zip(bandpass(s, 900, 4.0, AR)).map { |a, c| a + c * 0.4 }
  s = reverb(s, AR, room: 0.9, damp: 0.7, mix: 0.4, tail: 2.0)
  write_wav("creepy_groan_#{n + 1}", normalize(s, 0.7), AR)
end

# ---- whispers: breath through moving vowel shapes, words you can't make out
2.times do |n|
  l = ((1.8 + n * 0.6) * R).round
  src = noise(l)
  sylls = 4 + n * 2
  shape = ->(i) { t = i.to_f / R; 0.5 + 0.5 * Math.sin(TAU * (sylls / (l.to_f / R)) * t + n) }
  f1 = bandpass(src, ->(i) { 600 + 500 * shape.call(i) }, 6.0, R)
  f2 = bandpass(src, ->(i) { 1700 + 900 * shape.call(i) }, 7.0, R)
  hiss = highpass(src, 4500, R)
  s = Array.new(l) do |i|
    t = i.to_f / R
    e = Math.sin(Math::PI * t / (l.to_f / R))**2 * (0.4 + 0.6 * shape.call(i)**2)
    (f1[i] + f2[i] * 0.7 + hiss[i] * 0.12) * e
  end
  s = reverb(s, R, room: 0.95, damp: 0.5, mix: 0.6, tail: 2.5)
  write_wav("creepy_whisper_#{n + 1}", normalize(s, 0.6), R)
end

# ---- howl
l = 6 * AR
s = bandpass(noise(l), ->(i) { t = i.to_f / AR; 330 + 140 * Math.sin(TAU * 0.13 * t) + 60 * Math.sin(TAU * 0.41 * t) }, 14.0, AR)
s = s.each_with_index.map { |x, i| t = i.to_f / AR; x * Math.sin(Math::PI * t / 6.0)**2 }
s = reverb(s, AR, room: 0.9, damp: 0.6, mix: 0.4, tail: 1.5)
write_wav("creepy_howl", normalize(s, 0.6), AR)

# ---- far bell: inharmonic partials, slightly out of tune
l = (6 * AR).round
s = Array.new(l) do |i|
  t = i.to_f / AR
  [[110.0, 1.0, 2.5], [132.7, 0.5, 2.0], [219.0, 0.6, 1.6], [297.5, 0.35, 1.2], [418.0, 0.2, 0.8]].sum do |f, a, d|
    Math.sin(TAU * f * t) * a * Math.exp(-t / d) * [t / 0.01, 1].min
  end
end
s = lowpass(s, 900, AR)
s = reverb(s, AR, room: 0.95, damp: 0.7, mix: 0.55, tail: 2.0)
write_wav("creepy_bell", normalize(s, 0.6), AR)
puts "Done."
