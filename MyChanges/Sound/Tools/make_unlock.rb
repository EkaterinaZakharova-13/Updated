# MyChanges: turns your recording into the sound a platform makes when it appears
# (platform_appear.wav).
#   ruby MyChanges/Sound/Tools/make_unlock.rb recording.wav
# Changes: cut to the sound itself (without the noise before it and the bump at the end),
# soft fade in/out, low rumble removed, a little forest echo.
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

s, rate = read_wav(ARGV[0])
s = s[(0.95 * rate).round...(2.95 * rate).round]
s = highpass(s, 110, rate)
fi = (0.03 * rate).round
fo = (0.4 * rate).round
s = s.each_with_index.map { |x, i| x * [i.to_f / fi, 1].min * [(s.size - 1 - i).to_f / fo, 1].min }
s = reverb(s, rate, room: 0.85, damp: 0.55, mix: 0.3, tail: 1.4)
write_wav("platform_appear", normalize(s, 0.6), rate)
