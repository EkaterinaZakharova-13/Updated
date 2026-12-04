# MyChanges: turns your whisper recording (ScreenRecording_12-03-2026_09-19-19.mp3) into the
# faint whisper that drifts around in the background (background_whisper.wav).
#   afconvert -f WAVE -d LEI16@44100 -c 1 ScreenRecording_12-03-2026_09-19-19.mp3 whisper.wav
#   ruby MyChanges/Sound/Tools/make_background_whisper.rb whisper.wav
# Changes: cut to the whisper (the silence before and after removed), soft fades, low rumble
# and the sharpest highs trimmed, a little lower, a long dark forest echo.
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
part = s[(0.65 * rate).round...(6.55 * rate).round]
fi = (0.3 * rate).round
fo = (0.8 * rate).round
part = part.each_with_index.map { |x, i| x * [i.to_f / fi, 1].min * [(part.size - 1 - i).to_f / fo, 1].min }
part = highpass(part, 180, rate)
part = slow_down(part, 0.96)          # just a little lower
part = lowpass(part, 6000, rate)
part = reverb(part, rate, room: 0.95, damp: 0.6, mix: 0.45, tail: 2.5)
write_wav("background_whisper", normalize(part, 0.6), rate)
