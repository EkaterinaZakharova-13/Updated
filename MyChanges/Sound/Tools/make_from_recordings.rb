# MyChanges: turns your own recordings into the game's sounds.
#   ruby MyChanges/Sound/Tools/make_from_recordings.rb footstep.wav jump.wav crow.wav
# (decode mp3/m4a to wav first, for example:  afconvert -f WAVE -d LEI16@44100 -c 1 in.mp3 out.wav)
#
#  footstep_1..7  each step of the footstep recording, softer (gentler start, fewer highs)
#  jump_1..5      each jump of the jump recording, softer
#  crow_call_1..4 each call of the crow recording, made creepy: a bit lower and slower, darker,
#                 a long deep forest echo and a far crow answering
#  crow_behind_1..2  the same calls far away and muffled: the game plays them from the other
#                 side of you, so it feels like there are crows behind you
require_relative "dsp"

def read_wav(path)
  d = File.binread(path); pos = 12; rate = 44100; data = nil
  while pos < d.size - 8
    id = d[pos, 4]; len = d[pos + 4, 4].unpack1("V")
    rate = d[pos + 12, 4].unpack1("V") if id == "fmt "
    data = d[pos + 8, len] if id == "data"
    pos += 8 + len + (len % 2)
  end
  [data.unpack("s<*").map { |x| x / 32768.0 }, rate]
end

def cut(s, rate, a, b)
  s[(a * rate).round...(b * rate).round]
end

def fade(s, rate, fade_in, fade_out)
  fi = [(fade_in * rate).round, 1].max
  fo = [(fade_out * rate).round, 1].max
  s.each_with_index.map { |x, i| x * [i.to_f / fi, 1].min * [(s.size - 1 - i).to_f / fo, 1].min }
end

# Plays the sound slower and lower (factor < 1), like a tape slowed down.
def slow_down(s, factor)
  n = (s.size / factor).floor
  Array.new(n) do |i|
    p = i * factor
    j = p.floor
    a = s[j] || 0.0; b = s[j + 1] || a
    a + (b - a) * (p - j)
  end
end

# Quieter copies of the sound further back in time, each one darker.
def echoes(s, rate, taps)
  out = s + Array.new((taps.map(&:first).max * rate).round, 0.0)
  taps.each do |delay, gain, cutoff|
    copy = lowpass(lowpass(s, cutoff, rate), cutoff, rate)
    at = (delay * rate).round
    copy.each_with_index { |x, i| out[at + i] += x * gain }
  end
  out
end

foot, fr = read_wav(ARGV[0])
jump, jr = read_wav(ARGV[1])
crow, cr = read_wav(ARGV[2])

# ---- footsteps: softer
[[1.70, 2.30], [2.64, 3.24], [3.62, 4.20], [4.64, 5.24], [5.70, 6.30], [6.84, 7.44], [7.80, 8.40]].each_with_index do |(a, b), n|
  s = cut(foot, fr, a, b)
  s = fade(s, fr, 0.004, 0.06)                     # no hard click at the start
  s = lowpass(lowpass(s, 2600, fr), 3200, fr)      # fewer highs: soft, like grass and cotton
  write_wav("footstep_#{n + 1}", normalize(s, 0.5), fr)
end

# ---- jumps: softer
[[1.84, 2.74], [3.04, 3.92], [4.04, 4.94], [5.34, 6.22], [6.52, 7.42]].each_with_index do |(a, b), n|
  s = cut(jump, jr, a, b)
  s = fade(s, jr, 0.006, 0.12)
  s = lowpass(lowpass(s, 3000, jr), 3800, jr)
  write_wav("jump_#{n + 1}", normalize(s, 0.5), jr)
end

# ---- crow: creepy, with depth
calls = [[2.45, 3.20], [3.85, 4.88], [5.87, 7.20], [7.50, crow.size.to_f / cr]]
calls.each_with_index do |(a, b), n|
  s = fade(cut(crow, cr, a, b), cr, 0.02, 0.08)
  s = highpass(s, 120, cr)
  s = slow_down(s, 0.88)                          # a bit lower and slower: less natural, eerier
  s = lowpass(s, 3400, cr)                         # darker
  # Another crow answers from deeper in the forest.
  s = echoes(s, cr, [[0.33, 0.32, 2200], [0.71, 0.2, 1500], [1.25, 0.12, 1000]])
  s = reverb(s, cr, room: 0.94, damp: 0.62, mix: 0.42, tail: 3.0)
  write_wav("crow_call_#{n + 1}", normalize(s, 0.8), cr)
end

# ---- crows far behind you: muffled, mostly echo
[[3.85, 4.88], [5.87, 7.20]].each_with_index do |(a, b), n|
  s = fade(cut(crow, cr, a, b), cr, 0.03, 0.1)
  s = highpass(s, 150, cr)
  s = slow_down(s, 0.82 + n * 0.05)
  s = lowpass(lowpass(s, 1300, cr), 1600, cr)      # far away: the highs are lost in the trees
  s = echoes(s, cr, [[0.45, 0.35, 900], [1.1, 0.2, 700]])
  s = reverb(s, cr, room: 0.97, damp: 0.7, mix: 0.65, tail: 3.5)
  write_wav("crow_behind_#{n + 1}", normalize(s, 0.7), cr)
end
