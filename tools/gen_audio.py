"""Synthesizes all game sounds + an ambient Persian-flavoured music loop.

No external/paid assets: everything is generated from math.
Run:  python3 tools/gen_audio.py   (needs numpy; ffmpeg optional for .ogg music)
"""
import numpy as np, wave, os, subprocess, shutil

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)


def write_wav(name, x, sr=SR):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * 0.89
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())


def env(n, a=0.005, d=0.1, curve=4.0):
    t = np.arange(n) / SR
    e = np.minimum(1.0, t / max(a, 1e-4)) * np.exp(-curve * np.maximum(0, t - a) / max(d, 1e-4))
    return e


def lowpass(x, alpha):
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += alpha * (v - acc)
        y[i] = acc
    return y


def bandnoise(n, lo_alpha, hi_alpha):
    w = rng.standard_normal(n)
    return lowpass(w, lo_alpha) - lowpass(w, hi_alpha)


def swish(dur=0.22, bright=0.35):
    n = int(SR * dur)
    t = np.arange(n) / SR
    # sweeping filtered noise: card sliding through air / over felt
    w = rng.standard_normal(n)
    out = np.zeros(n)
    acc = 0.0
    for i in range(n):
        a = 0.05 + bright * (i / n)
        acc += a * (w[i] - acc)
        out[i] = acc
    out = out - lowpass(out, 0.01)
    e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.5
    return out * e


def thud(dur=0.16, f=150):
    n = int(SR * dur)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * f * t * (1 - 0.3 * t / dur)) * env(n, 0.001, 0.035, 3)
    click = bandnoise(n, 0.6, 0.08) * env(n, 0.0005, 0.012, 3)
    return body * 0.9 + click * 0.6


def tone(f, dur, harm=(1, .5, .25), decay=1.2, a=0.005):
    n = int(SR * dur)
    t = np.arange(n) / SR
    x = sum(h * np.sin(2 * np.pi * f * (k + 1) * t) for k, h in enumerate(harm))
    return x * env(n, a, dur / decay, 3)


def pluck(f, dur, bright=0.5, damp=0.996):
    """Karplus-Strong plucked string (santur / tar-like)."""
    n = int(SR * dur)
    p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p) * 0.8
    buf = lowpass(buf, bright)
    out = np.zeros(n)
    idx = 0
    for i in range(n):
        out[i] = buf[idx]
        nxt = (idx + 1) % p
        buf[idx] = damp * 0.5 * (buf[idx] + buf[nxt])
        idx = nxt
    out *= env(n, 0.001, dur, 1.2)
    return out


def reverb(x, mix=0.3, delays=(0.029, 0.037, 0.041, 0.053, 0.067, 0.079), fb=0.55):
    y = x.copy()
    for d in delays:
        k = int(d * SR)
        buf = np.zeros(len(x) + k * 8)
        buf[:len(x)] += x
        for r in range(1, 8):
            buf[k * r:k * r + len(x)] += x * (fb ** r)
        y = y + mix / len(delays) * buf[:len(x)]
    return y


def place(total, parts):
    out = np.zeros(int(total * SR))
    for start, sig in parts:
        s = int(start * SR)
        e = min(len(out), s + len(sig))
        out[s:e] += sig[:e - s]
    return out


# ---------------- SFX ----------------
write_wav('card_swish.wav', swish(0.20))
write_wav('card_place.wav', place(0.22, [(0, swish(0.08, 0.5) * 0.5), (0.05, thud(0.16))]))
write_wav('card_flip.wav', place(0.15, [(0, swish(0.06, 0.7)), (0.04, bandnoise(int(0.05 * SR), 0.7, 0.2) * env(int(0.05 * SR), 0.001, 0.01))]))
write_wav('deal.wav', place(0.18, [(0, swish(0.14, 0.45)), (0.11, thud(0.07, 220) * 0.4)]))
shuf = [(i * 0.045 + rng.uniform(0, 0.012), swish(0.06, 0.6) * rng.uniform(0.5, 1)) for i in range(22)]
write_wav('shuffle.wav', place(1.2, shuf))
write_wav('collect.wav', place(0.45, [(0, swish(0.3, 0.3)), (0.05, swish(0.3, 0.25) * 0.7), (0.32, thud(0.1, 120) * 0.5)]))
# chime: trick won by us
ch = place(1.0, [(0, tone(1046.5, 0.9, (1, .3, .1), 1.5)), (0.08, tone(1318.5, 0.8, (1, .3, .1), 1.5) * 0.8),
                 (0.16, tone(1568, 0.8, (1, .2), 1.5) * 0.7)])
write_wav('chime.wav', reverb(ch, 0.4))
# soft "lose" tone
write_wav('lose.wav', reverb(place(0.9, [(0, tone(392, 0.5, (1, .4), 1.4)), (0.18, tone(349.2, 0.6, (1, .4), 1.4)), (0.36, tone(293.7, 0.6, (1, .4), 1.2))]), 0.3))
# trump cut: zap + thunder-ish
n = int(0.7 * SR)
t = np.arange(n) / SR
zap = np.sin(2 * np.pi * (1800 * np.exp(-t * 9) + 120) * t) * env(n, 0.001, 0.18, 3)
rumble = lowpass(rng.standard_normal(n), 0.02) * env(n, 0.02, 0.5, 2) * 6
write_wav('trump_cut.wav', zap * 0.7 + rumble + bandnoise(n, 0.9, 0.3) * env(n, 0.001, 0.04, 3) * 0.6)
# trump announce: shimmering rising arpeggio
arp = [(i * 0.07, tone(f, 0.9, (1, .25, .1), 1.4) * (0.9 - i * 0.08)) for i, f in enumerate([523.3, 659.3, 784, 1046.5, 1318.5, 1568])]
write_wav('trump_reveal.wav', reverb(place(1.4, arp), 0.5))
# ace reveal: deep gong
n = int(1.8 * SR)
t = np.arange(n) / SR
gong = sum(a * np.sin(2 * np.pi * f * t + 0.3 * np.sin(2 * np.pi * 3 * t)) for f, a in [(110, 1), (220.7, .6), (331.2, .35), (497, .2), (741, .12)])
write_wav('ace.wav', reverb(gong * env(n, 0.003, 1.2, 2.2), 0.4))
# kot fanfare (brassy saw-ish stack) + impact
def brass(f, dur):
    n = int(SR * dur)
    t = np.arange(n) / SR
    x = sum((1 / k) * np.sin(2 * np.pi * f * k * t) for k in range(1, 9))
    return x * np.minimum(1, t / 0.03) * np.exp(-1.2 * t / dur)
fan = place(2.4, [(0.0, thud(0.3, 70) * 2), (0.05, brass(392, 0.25)), (0.3, brass(392, 0.18)), (0.5, brass(523.3, 0.25)),
                  (0.78, brass(659.3, 0.3)), (1.1, brass(784, 1.2) + brass(523.3, 1.2) * 0.6 + brass(659.3, 1.2) * 0.5)])
write_wav('kot.wav', reverb(fan, 0.35))
# round win (short fanfare)
write_wav('win.wav', reverb(place(1.4, [(0, brass(523.3, 0.18)), (0.18, brass(659.3, 0.18)), (0.36, brass(784, 0.9) + brass(1046.5, 0.9) * 0.5)]), 0.35))
# coin
write_wav('coin.wav', reverb(place(0.6, [(0, tone(1975.5, 0.18, (1, .3), 1.2)), (0.07, tone(2637, 0.5, (1, .3), 1.5))]), 0.25))
# UI click / pop
write_wav('click.wav', tone(880, 0.06, (1, .2), 1.5) * 0.6 + bandnoise(int(0.06 * SR), 0.8, 0.3) * env(int(0.06 * SR), 0.0005, 0.008) * 0.3)
write_wav('pop.wav', np.sin(2 * np.pi * (300 + 900 * np.exp(-np.arange(int(0.12 * SR)) / SR * 40)) * np.arange(int(0.12 * SR)) / SR) * env(int(0.12 * SR), 0.002, 0.05))
write_wav('tick.wav', tone(1400, 0.04, (1,), 1.5) * 0.5)

# ---------------- MUSIC ----------------
# Ambient loop in dastgah-e Shur flavour on D: D, Ekoron (quarter-flat E), F, G, A, Bb, C, D
SRM = 32000
def m_pluck(f, dur, bright=0.45, damp=0.9975):
    global SR
    old = SR; SR = SRM
    x = pluck(f, dur, bright, damp)
    SR = old
    return x

D = 146.83
cents = [0, 150, 300, 500, 700, 800, 1000, 1200, 1350, 1500, 1700]
scale = [D * 2 ** (c / 1200) for c in cents]
bpm_beat = 0.6
phrase = [  # (degree, beats) - slow, ornamented, santur tremolo on long notes
    (4, 1), (3, .5), (2, .5), (1, 2), (2, 1), (0, 3),
    (2, 1), (3, 1), (4, 1.5), (5, .5), (4, 1), (3, 1), (2, 2),
    (7, 1), (6, 1), (5, .5), (4, .5), (3, 1), (4, 2),
    (2, .5), (3, .5), (2, .5), (1, .5), (0, 4),
    (4, 1), (5, 1), (7, 2), (8, .5), (7, .5), (5, 1), (4, 2),
    (3, 1), (2, 1), (1, 1), (2, .5), (1, .5), (0, 4),
]
# second half: same phrase answered a step higher (owj), then resolving home (forud)
phrase = phrase + [(min(d + 2, 10), b) for d, b in phrase[:13]] + phrase[19:]
total_beats = sum(b for _, b in phrase)
L = total_beats * bpm_beat + 2.0
nM = int(L * SRM)
mel = np.zeros(nM)
pos = 0.0
for deg, b in phrase:
    f = scale[deg] * 2
    dur = b * bpm_beat
    if b >= 2:  # tremolo strikes like santur
        k = int(dur / 0.11)
        for j in range(k):
            sig = m_pluck(f, 0.9, 0.55) * (0.55 + 0.35 * np.sin(j / k * np.pi)) * 0.8
            s = int((pos + j * 0.11) * SRM)
            e = min(nM, s + len(sig)); mel[s:e] += sig[:e - s]
    else:
        sig = m_pluck(f, max(1.2, dur * 2), 0.5)
        s = int(pos * SRM)
        e = min(nM, s + len(sig)); mel[s:e] += sig[:e - s]
        # grace note ornament (tahrir-like)
        if rng.random() < 0.35:
            g = m_pluck(scale[min(deg + 1, len(scale) - 1)] * 2, 0.25, 0.5) * 0.4
            s2 = max(0, s - int(0.06 * SRM)); e2 = min(nM, s2 + len(g)); mel[s2:e2] += g[:e2 - s2]
    pos += dur
# drone: tonic + fifth, soft tanpura-like with slow beating
t = np.arange(nM) / SRM
drone = np.zeros(nM)
for f, a in [(D / 2, 1.0), (D / 2 * 1.5, 0.5), (D, 0.45), (D * 1.003, 0.3)]:
    for k, h in enumerate([1, .5, .3, .2, .12]):
        drone += a * h * np.sin(2 * np.pi * f * (k + 1) * t + k)
drone *= 0.5 + 0.15 * np.sin(2 * np.pi * t / 7.0)
drone = lowpass(drone, 0.15)
# soft daf-like frame drum pulse every 4 beats
drum = np.zeros(nM)
b = 0.0
while b < L - 1:
    nn = int(0.4 * SRM)
    tt = np.arange(nn) / SRM
    hit = np.sin(2 * np.pi * 70 * tt) * np.exp(-tt * 14) + lowpass(rng.standard_normal(nn), 0.3) * np.exp(-tt * 30) * 0.3
    s = int(b * SRM); e = min(nM, s + nn); drum[s:e] += hit[:e - s] * 0.5
    b += bpm_beat * 4
mix = mel / (np.max(np.abs(mel)) + 1e-9) * 0.65 + drone / (np.max(np.abs(drone)) + 1e-9) * 0.3 + drum * 0.25
old = SR; SR = SRM
mix = reverb(mix, 0.45, fb=0.6)
SR = old
# crossfade loop edges for seamless looping
fade = int(1.5 * SRM)
head = mix[:fade].copy()
mix = mix[:-fade] if len(mix) > 2 * fade else mix
mix[-fade:] = mix[-fade:] * np.linspace(1, 0, fade) + head * np.linspace(0, 1, fade)
mix = mix[fade // 2:] if False else mix
write_wav('music_tmp.wav', mix, SRM)
src = os.path.join(OUT, 'music_tmp.wav')
if shutil.which('ffmpeg'):
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', src, '-c:a', 'libvorbis', '-q:a', '4',
                    os.path.join(OUT, 'music.ogg')], check=True)
    os.remove(src)
else:
    os.replace(src, os.path.join(OUT, 'music.wav'))
print('audio generated in', OUT)
