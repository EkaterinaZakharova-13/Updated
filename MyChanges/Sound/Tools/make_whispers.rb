# MyChanges: turns your whisper recording into quiet, creepy background whispers
# (voice_whisper_1..4.wav).
#   ruby MyChanges/Sound/Tools/make_whispers.rb recording.wav
# Changes: cut into 4 whispers at the natural pauses, a little lower, a faint deeper second
# voice whispering along just behind, low and sharp ends trimmed, a long dark echo.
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

# Plays the sound slower and lower (factor < 1).
def slow_down(s, factor)
  n = (s.size / factor).floor
  Array.new(n) do |i|
    p = i * factor
    j = p.floor
    a = s[j] || 0.0; b = s[j + 1] || a
    a + (b - a) * (p - j)
  end
end

s, rate = read_wav(ARGV[0])
[[0.2, 4.2], [4.25, 8.1], [8.15, 11.25], [11.3, 15.6]].each_with_index do |(a, b), n|
  part = s[(a * rate).round...(b * rate).round]
  fi = (0.25 * rate).round
  fo = (0.5 * rate).round
  part = part.each_with_index.map { |x, i| x * [i.to_f / fi, 1].min * [(part.size - 1 - i).to_f / fo, 1].min }
  part = highpass(part, 220, rate)
  voice = slow_down(part, 0.93)                     # a little lower
  ghost = lowpass(slow_down(part, 0.84), 2200, rate) # a deeper voice along with it
  delay = (0.09 * rate).round
  mixed = Array.new([voice.size, ghost.size + delay].max, 0.0)
  voice.each_with_index { |x, i| mixed[i] += x }
  ghost.each_with_index { |x, i| mixed[i + delay] += x * 0.35 }
  mixed = lowpass(mixed, 5000, rate)
  mixed = reverb(mixed, rate, room: 0.95, damp: 0.6, mix: 0.5, tail: 2.5)
  write_wav("voice_whisper_#{n + 1}", normalize(mixed, 0.6), rate)
end
