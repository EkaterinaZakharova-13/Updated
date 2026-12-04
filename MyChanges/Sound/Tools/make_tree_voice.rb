# MyChanges: turns your recording (ScreenRecording_12-03-2026_09-22-30.mp3) into the voice of the
# grabbing tree in the tutorial (tree_voice.wav, played on a loop from the tree).
#   afconvert -f WAVE -d LEI16@44100 -c 1 ScreenRecording_12-03-2026_09-22-30.mp3 voice.wav
#   ruby MyChanges/Sound/Tools/make_tree_voice.rb voice.wav
# Changes: the silence at the start and end cut, a little lower and slower, low rumble trimmed,
# a dark forest echo, the end joined smoothly onto the start so it can loop, saved at
# 22050 Hz (plenty for a voice, half the size).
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

# Plays the sound slower and lower (factor < 1), resampling at the same time.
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
last = s.size - 1
last -= 1 while last > 0 && s[last].abs < 0.003
part = s[(0.6 * rate).round..last]
part = highpass(part, 100, rate)
part = lowpass(part, 7000, rate)       # (also keeps the 22050 Hz version clean)
out_rate = rate / 2
part = slow_down(part, 0.95 * 2)       # a little lower and slower, at half the rate
part = reverb(part, out_rate, room: 0.9, damp: 0.6, mix: 0.4, tail: 2.0)
part = crossfade_loop(part, (2.0 * out_rate).round)
write_wav("tree_voice", normalize(part, 0.7), out_rate)
