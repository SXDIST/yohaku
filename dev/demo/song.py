#!/usr/bin/env python3
"""Amazing Grace (John Newton 1779, tune "New Britain", both public domain), synthesised: a soft piano-ish
melody, a bass, a pad and a light shaker, so the player's spectrum has music to show on the demo stand.
Nobody hears it: dev/nested.sh demo pipes it into cava (YOHAKU_CAVA_FIFO), not into PipeWire.

  song.py OUT.wav        92 s, 44.1 kHz, 16-bit stereo
"""
import sys, wave
import numpy as np

SR = 44100
BEAT = 0.62                      # seconds per beat, 3/4
# (midi note, beats) of the melody, one verse; 0 is a rest
VERSE = [(62, 1), (67, 2), (71, .5), (67, .5), (71, 2), (69, 1), (67, 2), (64, 1), (62, 2), (0, 1),
         (62, 1), (67, 2), (71, .5), (67, .5), (71, 2), (69, 1), (74, 3), (0, 2),
         (71, 1), (74, 1.5), (71, .5), (74, .5), (71, .5), (67, 2), (62, 1), (64, 1.5), (67, .5), (67, .5), (64, .5), (62, 2), (0, 1),
         (62, 1), (67, 2), (71, .5), (67, .5), (71, 2), (69, 1), (67, 3), (0, 3)]
CHORDS = [43, 43, 48, 43, 40, 38, 43, 38, 43, 43, 48, 43, 47, 50, 50, 50, 43, 40, 48, 43, 40, 38, 43, 43]   # bass, a bar each


def hz(m): return 440.0 * 2 ** ((m - 69) / 12)


def tone(f, dur, partials=(1, .6, .45, .3, .22, .15, .1, .07, .05), decay=2.2):
    t = np.arange(int(dur * SR)) / SR
    s = sum(a * np.sin(2 * np.pi * f * (k + 1) * t) * np.exp(-t * decay * (1 + k * .6)) for k, a in enumerate(partials))
    a = np.minimum(1, t / .012)
    return s * a


def render(length):
    n = int(length * SR)
    out = np.zeros(n)
    t0, v = 0.0, 0
    while t0 < length:
        for m, b in VERSE:
            d = b * BEAT
            if m and t0 < length:
                x = tone(hz(m), min(d + .8, 4)) * .22
                i = int(t0 * SR); out[i:i + len(x)] += x[:max(0, n - i)]
            t0 += d
        v += 1
    bar = 3 * BEAT
    for k in range(int(length / bar) + 1):
        m = CHORDS[k % len(CHORDS)]
        for sub, amp in ((0, .7), (2, .4)):
            i = int((k * bar + sub * BEAT) * SR)
            if i >= n: break
            x = tone(hz(m - 12), BEAT * 1.6, (1, .8, .5, .3, .15), 3.0) * amp
            out[i:i + len(x)] += x[:max(0, n - i)]
        # strings: the chord (root, third, fifth, octave) as detuned saws, swelling over the bar
        i = int(k * bar * SR)
        if i < n:
            t = np.arange(int(bar * SR)) / SR
            third = 4 if m in (43, 48, 50) else 3
            pad = np.zeros(len(t))
            for iv in (0, 12, 12 + third, 19, 24, 28 if third == 4 else 27, 31, 36):
                for det in (-0.12, 0.12):
                    f = hz(m + iv + det)
                    pad += sum(np.sin(2 * np.pi * f * h * t) / h for h in range(1, 18))
            pad *= .07 * np.sin(np.pi * t / bar) ** .6
            out[i:i + len(pad)] += pad[:max(0, n - i)]
    # a soft kick on the first beat of each bar
    for k in range(int(length / (3 * BEAT)) + 1):
        i = int(k * 3 * BEAT * SR)
        if i >= n: break
        t = np.arange(int(.35 * SR)) / SR
        kick = np.sin(2 * np.pi * (45 * t + 90 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t * 9) * .55
        out[i:i + len(kick)] += kick[:max(0, n - i)]
    # shaker on every half beat: filtered noise bursts
    rng = np.random.default_rng(7)
    for k in range(int(length / (BEAT / 2))):
        i = int(k * BEAT / 2 * SR)
        if i >= n: break
        L = int(.06 * SR)
        burst = np.diff(rng.standard_normal(L + 1)) * np.exp(-np.arange(L) / SR * 45) * (.06 if k % 2 else .09)
        out[i:i + L] += burst[:max(0, n - i)]
    # a room under it all: soft pink noise, so the spectrum has a floor to move on
    white = rng.standard_normal(n)
    pink = np.fft.irfft(np.fft.rfft(white) / np.sqrt(np.maximum(1, np.arange(n // 2 + 1))), n)
    out += pink / np.max(np.abs(pink)) * .03 * (1 + .5 * np.sin(2 * np.pi * np.arange(n) / SR / (BEAT * 3)))
    out /= np.max(np.abs(out))
    out = np.tanh(out * 1.6) / np.tanh(1.6) * .9          # loud, like a mastered record: cava scales to the loudness
    return out


if __name__ == "__main__":
    mono = render(92.0)
    st = np.stack([mono, np.roll(mono, 90)], axis=1)
    with wave.open(sys.argv[1], "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((st * 32767).astype("<i2").tobytes())
