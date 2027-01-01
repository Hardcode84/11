# SPDX-License-Identifier: Apache-2.0
"""Synthesize the trailer music at 120 BPM from the shot list."""

import numpy as np

RATE = 48000
BEAT = RATE // 2
BAR = 4 * BEAT
# Four bars: D minor, B flat, F, C. Values are MIDI notes.
CHORDS = ((50, 57, 62, 65), (46, 53, 62, 65), (53, 57, 60, 65), (48, 55, 64, 67))
ARPEGGIO = (0, 2, 3, 2, 1, 2, 3, 1)
MELODY = (74, 72, 69, 72, 77, 76, 72, 69)


def pitch(note):
    return 440.0 * 2.0 ** ((note - 69) / 12)


def clock(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def saw(note, seconds, bright, detune=0.0):
    """Sum harmonics below the Nyquist limit. A low cutoff softens the tone."""
    t = clock(seconds)
    base = pitch(note) * 2.0 ** (detune / 1200)
    out = np.zeros_like(t)
    for k in range(1, int(min(18000 / base, 60)) + 1):
        level = np.exp(-k * base / bright) / k
        if level < 1e-4:
            break
        out += level * np.sin(2 * np.pi * k * base * t + k)
    return out


def envelope(n, attack, release):
    out = np.ones(n)
    a, r = int(attack * RATE), int(release * RATE)
    out[:a] = np.linspace(0, 1, a)
    out[n - r :] *= np.linspace(1, 0, r) ** 2
    return out


def band(noise, low, high):
    spectrum = np.fft.rfft(noise)
    f = np.fft.rfftfreq(len(noise), 1 / RATE)
    spectrum *= 1 / (1 + (f / high) ** 4) * (f / low) ** 2 / (1 + (f / low) ** 2)
    return np.fft.irfft(spectrum, len(noise))


def reverb(dry, seconds, seed):
    rng = np.random.default_rng(seed)
    t = clock(seconds)
    wet = np.empty_like(dry)
    for side in range(2):
        tail = band(rng.standard_normal(len(t)), 200, 6000) * np.exp(-5.5 * t / seconds)
        tail /= np.sqrt(np.sum(tail**2))
        size = dry.shape[1] + len(tail)
        mixed = np.fft.irfft(np.fft.rfft(dry[side], size) * np.fft.rfft(tail, size), size)
        wet[side] = mixed[: dry.shape[1]]
    return wet


class Score:
    def __init__(self, shots):
        """Accept (name, first sample, end sample) for each shot."""
        self.at = {name: (first, end) for name, first, end in shots}
        self.length = shots[-1][2]
        shape = (2, self.length)
        self.drums, self.synth, self.space = np.zeros(shape), np.zeros(shape), np.zeros(shape)
        self.duck = np.ones(self.length)
        self.rng = np.random.default_rng(11)
        self.hat = band(self.rng.standard_normal(RATE // 12), 7000, 15000)
        self.hat *= np.exp(-np.arange(len(self.hat)) / RATE * 70)
        t = clock(0.24)
        body = np.sin(2 * np.pi * 190 * t) * np.exp(-28 * t)
        self.snare = body * 0.6 + band(self.rng.standard_normal(len(t)), 900, 9000) * np.exp(-17 * t)
        t = clock(0.32)
        self.kick = np.sin(2 * np.pi * (46 * t + 5.2 * (1 - np.exp(-28 * t)))) * np.exp(-9 * t)

    def place(self, bus, start, sound, gain, pan=0.0):
        end = min(start + len(sound), self.length)
        if end <= start:
            return
        angle = (pan + 1) * np.pi / 4
        bus[0, start:end] += sound[: end - start] * gain * np.cos(angle) * 1.414
        bus[1, start:end] += sound[: end - start] * gain * np.sin(angle) * 1.414

    def beats(self, name, step=BEAT):
        first, end = self.at[name]
        return enumerate(range(first, end, step))

    def chord(self, at):
        return CHORDS[(at // BAR) % 4]

    def hit_kick(self, at, gain=0.85):
        self.place(self.drums, at, self.kick, gain)
        end = min(at + RATE // 4, self.length)
        dip = 1 - 0.6 * np.exp(-np.arange(end - at) / RATE * 14)
        self.duck[at:end] = np.minimum(self.duck[at:end], dip)

    def pad(self, name, gain, bright):
        first, end = self.at[name]
        at = first
        while at < end:
            stop = min(end, (at // BAR + 1) * BAR)
            seconds = (stop - at) / RATE + 0.35
            for i, note in enumerate(self.chord(at)):
                for side in (-1, 1):
                    tone = saw(note, seconds, bright, side * 7)
                    tone *= envelope(len(tone), 0.18, 0.34)
                    self.place(self.synth, at, tone, gain, side * (0.35 + 0.12 * i))
                    self.place(self.space, at, tone, gain * 0.5, -side * 0.5)
            at = stop

    def pluck(self, name, gain, bright, step=BEAT // 2):
        for i, at in self.beats(name, step):
            note = self.chord(at)[ARPEGGIO[i % 8]] + 12
            tone = saw(note, 0.34, bright) * np.exp(-9 * clock(0.34))
            self.place(self.synth, at, tone, gain, 0.45 * (-1) ** i)
            self.place(self.space, at, tone, gain * 0.8, -0.45 * (-1) ** i)

    def groove(self, name, gain=1.0, half=False):
        for i, at in self.beats(name, BEAT // 2):
            if i % (4 if half else 2) == 0:
                self.hit_kick(at, 0.85 * gain)
            if i % (8 if half else 4) == (4 if half else 2):
                self.place(self.drums, at, self.snare, 0.34 * gain)
                self.place(self.space, at, self.snare, 0.12 * gain)
            if i % 2:
                self.place(self.drums, at, self.hat, 0.5 * gain, 0.2)

    def bass(self, name, gain, bright=420):
        for i, at in self.beats(name, BEAT // 4):
            if i % 4 == 0:
                continue
            tone = saw(self.chord(at)[0] - 12, 0.13, bright)
            self.place(self.synth, at, tone * envelope(len(tone), 0.004, 0.05), gain)

    def melody(self, name, gain):
        for i, at in self.beats(name, BEAT):
            tone = saw(MELODY[(at // BEAT) % 8], 0.75, 2600, 4) * np.exp(-2.6 * clock(0.75))
            tone *= envelope(len(tone), 0.01, 0.2)
            self.place(self.synth, at, tone, gain, 0.1)
            self.place(self.space, at, tone, gain, -0.2)

    def boom(self, at, gain=1.0):
        t = clock(2.6)
        low = np.sin(2 * np.pi * (33 * t + 9 * (1 - np.exp(-7 * t)))) * np.exp(-2.1 * t)
        wash = band(self.rng.standard_normal(len(t)), 300, 9000) * np.exp(-3.2 * t)
        self.place(self.drums, at, low, gain)
        self.place(self.space, at, wash, 0.35 * gain)

    def riser(self, until, seconds, gain):
        n = int(seconds * RATE)
        ramp = np.linspace(0, 1, n)
        noise = band(self.rng.standard_normal(n), 1500, 12000) * ramp**2.5
        sweep = np.sin(2 * np.pi * np.cumsum(180 * 2 ** (2.5 * ramp)) / RATE) * ramp**2
        self.place(self.space, until - n, noise, gain)
        self.place(self.synth, until - n, sweep, gain * 0.16)

    def roll(self, until, beats):
        for i in range(beats * 4):
            self.place(self.drums, until - (beats * 4 - i) * BEAT // 4, self.snare, 0.05 + 0.2 * i / (beats * 4))

    def compose(self):
        start = {name: first for name, (first, _) in self.at.items()}
        # Open quietly. Stop dead for the crash.
        self.pad("dawn", 0.05, 900)
        self.pluck("dawn", 0.07, 1500, BEAT)
        self.boom(start["title"] + BEAT, 1.0)
        self.pad("title", 0.055, 1400)
        # Build with the vehicle.
        self.pluck("bay", 0.11, 2400)
        self.pad("bay", 0.03, 1100)
        for i, at in self.beats("bay"):
            if i >= 4:
                self.hit_kick(at, 0.6)
        self.riser(start["pad"], 4, 0.5)
        self.roll(start["pad"], 4)
        # First drop at ignition.
        for name in ("pad", "stage"):
            self.groove(name)
            self.bass(name, 0.2)
            self.pad(name, 0.05, 2200)
            self.pluck(name, 0.09, 3400)
        self.pluck("code", 0.11, 1700)
        self.pad("code", 0.03, 800)
        self.pluck("map", 0.11, 2400)
        self.pad("map", 0.045, 1300)
        self.riser(start["rings"], 4, 0.5)
        self.roll(start["rings"], 4)
        # Worlds: give the rings room, then move on.
        self.groove("rings", 0.9, half=True)
        self.pad("rings", 0.075, 2600)
        self.melody("rings", 0.1)
        for name in ("rover", "landing", "dock", "nuclear"):
            self.groove(name, 0.85)
            self.bass(name, 0.18)
            self.pad(name, 0.045, 1900)
            self.melody(name, 0.09)
        self.riser(start["entry"], 2, 0.5)
        self.groove("entry", 1.05)
        self.bass("entry", 0.24, 700)
        self.pad("entry", 0.075, 3200)
        self.pluck("entry", 0.1, 4200, BEAT // 4)
        self.pad("chute", 0.055, 1100)
        self.pluck("chute", 0.1, 1800)
        self.riser(start["fails"], 2, 0.5)
        self.groove("fails", 1.05)
        self.bass("fails", 0.22, 600)
        self.pluck("fails", 0.1, 3600)
        for name in ("pad", "rings", "entry", "fails", "end"):
            self.boom(start[name], 0.9)
        self.pad("end", 0.06, 1500)
        self.pluck("end", 0.08, 2000, BEAT)

    def render(self):
        self.compose()
        music = (self.synth + 0.55 * reverb(self.space, 2.4, 7)) * self.duck + self.drums
        # Let the last joke play without music.
        first, _ = self.at["sting"]
        fade = np.ones(self.length)
        fade[first - BEAT : first] = np.linspace(1, 0, BEAT)
        fade[first:] = 0
        crash, title = self.at["crash"][0], self.at["title"][0]
        fade[crash:title] = 0
        return np.tanh(music * fade * 0.9)
