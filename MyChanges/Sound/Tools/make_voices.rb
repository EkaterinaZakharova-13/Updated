# MyChanges: turns your voice-lines recording into separate, creepy voice lines
# (voice_line_1..N.wav). The game plays one now and then, quietly, from a random side.
#   afconvert -f WAVE -d LEI16@44100 recording.MOV recording.wav
#   ruby MyChanges/Sound/Tools/make_voices.rb recording.wav
#
# Cutting: at the pauses between lines. Stretches without a clear pause are split at their
# quietest moment, so every line is about 2-8 seconds.
# Each line is made horrifying, but the words stay understandable:
#  - cleaned up and compressed (every line equally clear),
#  - lower and a little slower, with a slow, uneasy wobble in the pitch,
#  - a deep, dragging undertone of the same words underneath,
#  - a breathy whisper of the same words on top,
#  - darker (fewer highs),
#  - a reverse-echo swell that rises out of nothing just before the voice,
#  - a long, dark echo after it.
require_relative "dsp"

def read_wav_mono(path)
  d = File.binread(path); pos = 12; rate = 44100; ch = 1; data = nil
  while pos < d.size - 8
    id = d[pos, 4]; len = d[pos + 4, 4].unpack1("V")
    if id == "fmt "
      ch = d[pos + 10, 2].unpack1("v")
      rate = d[pos + 12, 4].unpack1("V")
    end
    data = d[pos + 8, len] if id == "data"
    pos += 8 + len + (len % 2)
  end
  s = data.unpack("s<*")
  mono = ch == 1 ? s.map { |x| x / 32768.0 } : s.each_slice(ch).map { |f| f.sum / (32768.0 * ch) }
  [mono, rate]
end

def db(x)
  20 * Math.log10(x + 1e-9)
end

def gain(d)
  10**(d / 20.0)
end

# Smooth level of the signal (fast attack, slower release), as a linear amplitude.
def follow(s, rate, attack, release)
  a = Math.exp(-1.0 / (attack * rate)); r = Math.exp(-1.0 / (release * rate)); e = 0.0
  s.map do |x|
    v = x.abs
    e = v > e ? a * e + (1 - a) * v : r * e + (1 - r) * v
  end
end

# Pushes the room noise between words down (below `floor` dB it gets quieter, gently).
def expand(s, rate, floor)
  env = follow(s, rate, 0.005, 0.25)
  s.each_with_index.map do |x, i|
    under = floor - db(env[i])
    under > 0 ? x * gain(-[under * 1.5, 24].min) : x
  end
end

# Evens out loud and quiet words: above `threshold` dB the level rises only 1/ratio as fast.
def compress(s, rate, threshold, ratio)
  env = follow(s, rate, 0.008, 0.18)
  s.each_with_index.map do |x, i|
    over = db(env[i]) - threshold
    over > 0 ? x * gain(-over * (1 - 1.0 / ratio)) : x
  end
end

# Plays the sound at a changing speed: speed.(seconds) < 1 is slower and lower.
def resample(s, rate, speed)
  out = []
  p = 0.0
  while p < s.size - 1
    j = p.floor
    out << s[j] + (s[j + 1] - s[j]) * (p - j)
    p += speed.call(out.size.to_f / rate)
  end
  out
end

def rms(s)
  Math.sqrt(s.sum { |x| x * x } / [s.size, 1].max)
end

def fade(s, rate, fade_in, fade_out)
  fi = [(fade_in * rate).round, 1].max
  fo = [(fade_out * rate).round, 1].max
  n = s.size
  s.each_with_index.map { |x, i| x * [i.to_f / fi, 1].min * [(n - 1 - i).to_f / fo, 1].min }
end

src, rate = read_wav_mono(ARGV[0] || abort("usage: ruby make_voices.rb recording.wav"))
clean = highpass(highpass(src, 110, rate), 110, rate)
clean = lowpass(lowpass(clean, 7000, rate), 9000, rate)
clean = expand(clean, rate, -36)
clean = compress(clean, rate, -26, 3.5)

# ---- Where the lines are: loudness every 20 ms.
win = rate / 50
levels = clean.each_slice(win).map { |w| db(rms(w)) }
median = levels.sort[levels.size / 2]
quiet = median - 9
cuts = [0]
run = nil
levels.each_with_index do |v, i|
  if v < quiet
    run ||= i
  else
    cuts << (run + i) / 2 if run && i - run >= 12 # a pause of a quarter second or more
    run = nil
  end
end
cuts << levels.size
# Long stretches: split at their quietest 100 ms, keeping lines at least 3 s long.
split = lambda do |a, b|
  next [a, b] if (b - a) * 0.02 <= 8.0
  best = nil
  ((a + 150)..(b - 150)).each do |i|
    v = levels[i - 2..i + 2].sum
    best = [v, i] if best.nil? || v < best[0]
  end
  split.call(a, best[1])[0...-1] + split.call(best[1], b)
end
bounds = cuts.each_cons(2).flat_map { |a, b| split.call(a, b)[0...-1] } + [levels.size]
segments = bounds.each_cons(2).to_a
# Very short bits join the line before them.
segments = segments.each_with_object([]) do |(a, b), out|
  if out.any? && (b - a) * 0.02 < 2.0
    out[-1][1] = b
  else
    out << [a, b]
  end
end

# ---- Make each line creepy.
segments.each_with_index do |(a, b), n|
  # Trim the quiet edges, then soft fades.
  first = (a...b).find { |i| levels[i] > quiet } || a
  last = (a...b).to_a.reverse.find { |i| levels[i] > quiet } || b - 1
  part = clean[[(first - 3) * win, 0].max...[(last + 4) * win, clean.size].min]
  part = fade(part, rate, 0.04, 0.12)

  phase = rand * TAU
  voice = resample(part, rate, ->(t) { 0.86 + 0.018 * Math.sin(TAU * 0.33 * t + phase) })
  voice = lowpass(lowpass(voice, 3800, rate), 5200, rate)
  under = resample(part, rate, ->(_t) { 0.72 })
  under = lowpass(lowpass(under, 650, rate), 650, rate)
  under = fade(under[0...[under.size, voice.size + rate].min], rate, 0.1, 0.8)
  breath = highpass(highpass(voice, 2800, rate), 2800, rate)

  k = rms(voice) + 1e-9
  dry = Array.new([voice.size, under.size].max + (0.08 * rate).round, 0.0)
  voice.each_with_index { |x, i| dry[i] += x }
  ku = 0.32 * k / (rms(under) + 1e-9)
  under.each_with_index { |x, i| dry[i] += x * ku }
  kb = 0.22 * k / (rms(breath) + 1e-9)
  off = (0.07 * rate).round
  breath.each_with_index { |x, i| dry[i + off] += x * kb }

  # Reverse-echo swell: the echo of the line, played backwards, rising into the first word.
  pre = (1.1 * rate).round
  swell = reverb(dry.reverse, rate, room: 0.9, damp: 0.5, mix: 1.0, tail: 1.1).reverse
  swell = swell[0...pre] # the part before the voice starts
  ks = 0.5 * k / (rms(swell) + 1e-9)
  swell = swell.each_with_index.map { |x, i| x * ks * (i.to_f / pre)**2 }

  wet = reverb(dry, rate, room: 0.93, damp: 0.6, mix: 1.0, tail: 3.0)
  kw = 0.55 * k / (rms(wet[0...dry.size]) + 1e-9)
  line = swell + Array.new(wet.size, 0.0)
  wet.each_with_index { |x, i| line[pre + i] += x * kw + (dry[i] || 0.0) * 0.85 }
  line = fade(line, rate, 0.3, 1.5)
  # Same loudness for every line (they are already compressed), never too hot.
  g = gain(-20) / (rms(line[pre...(pre + dry.size)]) + 1e-9)
  peak = line.map(&:abs).max * g
  g *= 0.85 / peak if peak > 0.85
  write_wav("voice_line_#{n + 1}", line.map { |x| x * g }, rate)
end
puts "#{segments.size} lines"
