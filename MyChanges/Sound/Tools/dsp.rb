# Shared sound helpers for make_sounds.rb and make_creepy.rb.
OUT = File.expand_path("..", __dir__)
TAU = 2 * Math::PI

def write_wav(name, samples, rate)
  data = samples.map { |s| (s.clamp(-1.0, 1.0) * 32767).round }.pack("s<*")
  File.open(File.join(OUT, "#{name}.wav"), "wb") do |f|
    f << "RIFF" << [36 + data.bytesize].pack("V") << "WAVE"
    f << "fmt " << [16, 1, 1, rate, rate * 2, 2, 16].pack("VvvVVvv")
    f << "data" << [data.bytesize].pack("V") << data
  end
  puts "  #{name}.wav  #{(samples.size.to_f / rate).round(2)} s"
end

def normalize(s, peak)
  m = s.map(&:abs).max
  m = 1e-9 if m < 1e-9
  s.map { |x| x * peak / m }
end

# One-pole low-pass.
def lowpass(s, fc, rate)
  a = 1 - Math.exp(-TAU * fc / rate)
  y = 0.0
  s.map { |x| y += a * (x - y) }
end

def highpass(s, fc, rate)
  lp = lowpass(s, fc, rate)
  s.each_with_index.map { |x, i| x - lp[i] }
end

# RBJ band-pass (constant peak gain). fc may be a number or a lambda(i).
def bandpass(s, fc, q, rate)
  x1 = x2 = y1 = y2 = 0.0
  out = Array.new(s.size)
  s.each_with_index do |x, i|
    f = fc.respond_to?(:call) ? fc.call(i) : fc
    w = TAU * f / rate
    alpha = Math.sin(w) / (2 * q)
    b0 = alpha; b2 = -alpha
    a0 = 1 + alpha; a1 = -2 * Math.cos(w); a2 = 1 - alpha
    y = (b0 * x + b2 * x2 - a1 * y1 - a2 * y2) / a0
    x2 = x1; x1 = x; y2 = y1; y1 = y
    out[i] = y
  end
  out
end

# Small Freeverb-style reverb. room 0..1, damp 0..1, mix 0..1.
def reverb(s, rate, room: 0.8, damp: 0.5, mix: 0.35, tail: 1.5)
  scale = rate / 44100.0
  combs = [1116, 1188, 1277, 1356, 1422, 1491].map { |d| (d * scale).round }
  aps = [556, 441, 341].map { |d| (d * scale).round }
  feedback = 0.7 + 0.28 * room
  input = s + Array.new((tail * rate).round, 0.0)
  wet = Array.new(input.size, 0.0)
  combs.each do |d|
    buf = Array.new(d, 0.0); idx = 0; store = 0.0
    input.each_with_index do |x, i|
      out = buf[idx]
      store = out * (1 - damp) + store * damp
      buf[idx] = x + store * feedback
      idx = (idx + 1) % d
      wet[i] += out
    end
  end
  aps.each do |d|
    buf = Array.new(d, 0.0); idx = 0
    wet = wet.map do |x|
      b = buf[idx]
      buf[idx] = x + b * 0.5
      idx = (idx + 1) % d
      b - x
    end
  end
  input.each_with_index.map { |x, i| x * (1 - mix) + wet[i] * mix * 0.15 }
end

def noise(n)
  Array.new(n) { rand * 2 - 1 }
end

def env(t, attack, decay)
  return t / attack if t < attack
  Math.exp(-(t - attack) / decay)
end

# Joins the end of a loop smoothly onto its start.
def crossfade_loop(s, fade)
  body = s[0...(s.size - fade)]
  fade.times do |i|
    k = i.to_f / fade
    body[i] = body[i] * Math.sqrt(k) + s[s.size - fade + i] * Math.sqrt(1 - k)
  end
  body
end

