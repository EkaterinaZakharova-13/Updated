# MyChanges: turns your dash recording into the dash sound (dash_1.wav).
#   ruby MyChanges/Sound/Tools/make_dash.rb dash_recording.wav
# Changes: soft fade in, full sound while the dash lasts (0.5 s) then a quicker fade,
# low rumble and the bump at the end removed, highs a little softer, a light airy echo.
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
s = s[(0.08 * rate).round...(2.2 * rate).round]          # the swoosh, without the end bump
s = highpass(s, 140, rate)                                # no handling rumble
s = lowpass(s, 6500, rate)                                # a little softer on top
s = s.each_with_index.map do |x, i|
  t = i.to_f / rate
  attack = [t / 0.05, 1].min                              # soft start
  release = t < 0.55 ? 1.0 : Math.exp(-(t - 0.55) / 0.35)  # full while dashing, then fades
  x * attack * release
end
s = reverb(s, rate, room: 0.8, damp: 0.45, mix: 0.3, tail: 1.0)
write_wav("dash_1", normalize(s, 0.6), rate)
