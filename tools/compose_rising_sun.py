#!/usr/bin/env python3
"""Render the original Crackshot instrumental of the traditional Rising Sun ballad.

No sound recordings, samples, or third-party performance data are used.
The traditional song is documented by the Library of Congress American
Folklife Center: https://www.loc.gov/item/afc9999005.4460/.
This arrangement is a loose four-beat G-minor porch ballad, not an
adaptation of any commercial arrangement. Requires NumPy and local FFmpeg.
"""
from pathlib import Path
import subprocess
import tempfile
import wave

import numpy as np

RATE = 44100
BEAT = 60.0 / 79.0
RNG = np.random.default_rng(172019)
OUTPUT = Path(__file__).resolve().parents[1] / "audio/frontier_score/house_of_the_rising_sun.ogg"
CHORDS = {
    "Gm": (43, (55, 58, 62, 67)),
    "Bb": (46, (53, 58, 62, 65)),
    "F": (41, (53, 57, 60, 65)),
    "Eb": (39, (51, 55, 58, 63)),
    "Cm": (48, (55, 60, 63, 67)),
    "D": (38, (54, 57, 60, 64)),
}
VERSE = ("Gm", "Bb", "F", "Gm", "Gm", "Bb", "Eb", "D",
         "Gm", "Bb", "F", "Eb", "Gm", "D", "Gm", "Gm")
MIDDLE = ("Eb", "Bb", "Cm", "Gm", "Eb", "Cm", "D", "D")
BARS = ("Gm", "Eb", "Gm", "D") + VERSE + MIDDLE + VERSE + ("Eb", "Cm", "Gm", "Gm")
# Ballad-line contour: the upper voice breathes between phrases rather than
# running a repeated picking pattern. Positions are measured in musical beats.
LINE = [
    (0.76, 62, .62), (1.5, 67, .58), (2.24, 70, 1.27),
    (4.03, 72, .62), (4.76, 74, .87), (5.79, 72, .45), (6.38, 70, 1.41),
    (8.22, 69, .61), (8.95, 72, .55), (9.66, 70, .65), (10.45, 67, 1.42),
    (13.28, 67, .52), (13.91, 70, .64), (14.61, 74, 1.28),
    (17.05, 74, .80), (18.10, 75, .63), (18.88, 74, .63), (19.68, 70, 1.14),
    (21.24, 72, .67), (22.03, 70, .57), (22.72, 67, 1.1),
    (24.18, 67, .75), (25.06, 70, .52), (25.70, 74, .54), (26.36, 72, 1.31),
    (28.31, 69, .74), (29.19, 66, .68), (30.01, 69, 1.08),
    (32.31, 67, .62), (33.06, 70, .58), (33.81, 74, 1.19),
    (35.26, 75, .66), (36.30, 77, .90), (37.41, 75, .59), (38.15, 74, 1.48),
    (40.0, 72, .75), (40.91, 74, .77), (41.81, 72, .68), (42.61, 69, .97),
    (44.12, 67, .74), (45.0, 70, .72), (45.86, 67, 1.52),
    (48.56, 67, .55), (49.23, 70, .55), (49.92, 74, 1.30),
    (52.21, 72, .59), (52.92, 69, .58), (53.62, 66, 1.26),
    (56.0, 67, 3.18),
]


def tuning(note):
    return 440.0 * 2 ** ((note - 69.0) / 12.0)


def curve(t, attack, end, release):
    a = np.minimum(t / attack, 1)
    b = np.clip((end + release - t) / release, 0, 1)
    return (a * a * (3 - 2 * a)) * (b * b * (3 - 2 * b))


def string(note, sustain, color, duration=None):
    """Modal string/body model, with original fingernail and fret transients."""
    end = duration or sustain + .44
    t = np.arange(int(RATE * end)) / RATE
    f = tuning(note) * (1 + RNG.normal(0, .0005))
    wave_out = np.zeros(t.size)
    harmonics = 19 if color == "lead" else 12
    damp = .75 if color == "lead" else 1.08 if color == "nylon" else .92
    for h in range(1, harmonics + 1):
        if f * h > RATE * .38:
            break
        # A pluck position creates fixed nulls; high partials are shorter.
        amplitude = np.sin(np.pi * h * (.19 if color == "lead" else .232)) / h**1.23
        partial = f * h * (1 + .000015 * h * h)
        wave_out += amplitude * np.sin(2 * np.pi * partial * t + .10 * np.sin(h * 1.37)) * np.exp(-t * damp * (1.5 + h**.88))
    if color == "bass":
        wave_out += .35 * np.sin(2 * np.pi * f * t) * np.exp(-t * .95)
    else:
        # Narrow body resonance plus a very short, bright finger release.
        wave_out *= 1.0 + .13 * np.exp(-((f - 196) / 100) ** 2)
        nail = RNG.normal(0, 1, t.size)
        wave_out += .030 * (nail - .89 * np.r_[0, nail[:-1]]) * np.exp(-t * 152)
    return wave_out * curve(t, .009, sustain, max(.13, end - sustain))


def bowed(note, sustain):
    """Single bowed string with slow hand vibrato, no looping sample."""
    t = np.arange(int((sustain + .42) * RATE)) / RATE
    f = tuning(note)
    vibrato = np.sin(t * 2 * np.pi * 4.6) * .58 * np.minimum(t * 2.6, 1)
    phase = 2 * np.pi * f * t + vibrato
    raw = .58 * np.sin(phase) + .16 * np.sin(phase * 2) + .14 * np.sin(phase * 3) + .07 * np.sin(phase * 5)
    raw *= .85 + .15 * np.sin(2 * np.pi * 1.1 * t)
    return raw * curve(t, .14, sustain, .42)


def foot():
    t = np.arange(int(.30 * RATE)) / RATE
    r = RNG.normal(0, .18, t.size)
    return (.49 * np.sin((2 * np.pi * 84 * t) + 3.8 * (1 - np.exp(-t * 81))) * np.exp(-t * 23)
            + (r - np.r_[0, r[:-1]]) * np.exp(-t * 92)) * curve(t,.007,.17,.12)


def render():
    full = int((len(BARS) * 4 * BEAT + 3.6) * RATE)
    output = np.zeros((full, 2), dtype=np.float64)

    def note(at, monaural, gain, pan):
        jitter = float(RNG.normal(0, .006))
        start = max(0, int((at * BEAT + .17 + jitter) * RATE))
        end = min(full, start + monaural.size)
        mono = monaural[:end - start] * gain
        output[start:end, 0] += mono * np.sqrt((1 - pan) / 2)
        output[start:end, 1] += mono * np.sqrt((1 + pan) / 2)

    for n, chord in enumerate(BARS):
        bass, voicing = CHORDS[chord]
        at = n * 4
        elevation = .88 if n < 4 else 1.0 if n < 28 else 1.15
        if n >= 45:
            elevation *= .84
        note(at, string(bass - 12, 1.36 * BEAT, "bass"), .17 * elevation, .01)
        if 4 <= n < 45:
            next_root = CHORDS[BARS[n + 1]][0] - 12
            note(at + 2.05, string(bass - 5, .90 * BEAT, "bass"), .105 * elevation, .06)
            if n % 4 == 3:
                note(at + 3.48, string(next_root + (1 if chord in ["D", "F"] else -1),
                                       .39 * BEAT, "bass"), .065, .03)
        fingers = ((0.19, 0), (.47, 1), (1.18, 2), (1.55, 3), (2.54, 1), (3.12, 2), (3.35, 0))
        if n % 4 == 1:
            fingers = ((.15, 2), (.22, 1), (.33, 0), (1.42, 3), (2.25, 2), (3.29, 1))
        if n >= 46:
            fingers = ((.14, 0), (.28, 1), (.48, 2), (.82, 3))
        for order, (gap, string_index) in enumerate(fingers):
            note(at + gap, string(voicing[string_index], .70 * BEAT if n < 46 else 1.9, "nylon"),
                 (.12 if order == 0 else .084) * elevation, -.42)
        if 22 <= n < 44 and n % 4 != 3:
            note(at + 1.04, foot(), .055 * elevation, .20)
            if n >= 28:
                note(at + 3.04, foot(), .041, .21)
        if 14 <= n < 27 and n % 2 == 0:
            note(at + 2.5, bowed(voicing[1] + 12, 1.02), .039, .35)

    for number, verse_start in enumerate((4 * 4, 28 * 4)):
        for k, (at, tone, hold) in enumerate(LINE):
            gain = (.241 if number == 0 else .277) * (.87 + .16 * np.sin(k * .71))
            note(verse_start + at, string(tone, hold * BEAT + .10, "lead"), gain, .17)
            if number and k % 4 == 1 and hold > .68:
                note(verse_start + at + .14, bowed(tone - 12, .68 * hold * BEAT), .058, .53)
    for at, tone, hold in ((1.45, 70, 1.24), (3.14, 67, .63), (5.68, 63, 1.10),
                           (9.04, 65, 1.56), (12.71, 66, 1.96)):
        note(at, string(tone, hold * BEAT, "lead"), .14, .14)
    for gap, note_num, duration in ((1.0, 70, 1.72), (3.52, 74, .96), (5.04, 77, 1.19),
            (7.0, 75, .91), (9.63, 70, 1.9), (13.38, 67, 1.08), (15.10, 70, 1.14),
            (17.0, 72, 1.56), (19.65, 67, 1.18), (22.77, 63, 1.98), (26.25, 66, 3.18)):
        note(20 * 4 + gap, bowed(note_num, duration * BEAT), .115, .31)
    for at, tone, hold in ((176.4, 75, .94), (177.7, 70, 1.6), (181.15, 67, 1.88),
                           (185.0, 62, 1.86), (188.36, 67, 4.22)):
        note(at, string(tone, hold * BEAT, "lead"), .16, .17)

    # A tiny dark wooden room, asymmetrical early reflections and a soft
    # tail. Use only the same dry signal, never downloaded convolution data.
    dry = output.copy()
    for delay, gain in ((.037,.11),(.061,.086),(.097,.071),(.146,.052),(.209,.038),
                        (.273,.029),(.351,.021),(.421,.015)):
        lag = int(delay * RATE)
        output[lag:] += dry[:-lag, ::-1] * gain
    fade = int(RATE * 2.1)
    output[-fade:] *= np.linspace(1,0,fade)[:,None]
    output *= .87 / np.max(np.abs(output))
    return np.int16(np.rint(np.clip(output, -1, 1) * 32767))


if __name__ == "__main__":
    audio = render()
    with tempfile.TemporaryDirectory(prefix="crackshot_rising_sun_") as root:
        wav = Path(root) / "porch.wav"
        with wave.open(str(wav), "wb") as writer:
            writer.setparams((2, 2, RATE, len(audio), "NONE", "not compressed"))
            writer.writeframes(audio.astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", str(wav),
                        "-af", "highpass=f=38,loudnorm=I=-18:TP=-2:LRA=10,aresample=44100",
                        "-map_metadata", "-1", "-metadata", "title=House of the Rising Sun (Instrumental)",
                        "-metadata", "artist=Crackshot - original arrangement",
                        "-c:a", "libvorbis", "-q:a", "3.2", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(OUTPUT)], check=True)
