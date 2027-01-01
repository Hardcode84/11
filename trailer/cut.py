# SPDX-License-Identifier: Apache-2.0
"""Record every shot, synthesize the score and encode the trailer."""

import argparse
import json
import os
import re
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from score import BEAT, RATE, Score

# Each pair holds a shot name and the level of its game audio.
SHOTS = (
    ("dawn", 0.5),
    ("crash", 1.0),
    ("title", 0.0),
    ("bay", 3.0),
    ("pad", 0.75),
    ("stage", 0.5),
    ("code", 2.0),
    ("map", 0.3),
    ("rings", 0.3),
    ("rover", 0.5),
    ("landing", 0.45),
    ("dock", 0.6),
    ("nuclear", 0.5),
    ("entry", 0.6),
    ("chute", 0.6),
    ("fails", 0.85),
    ("end", 0.0),
    ("sting", 1.0),
)
SIZE = "3840x2160"
FRAME_SAMPLES = RATE // 60
LOUDNESS = -14.0
PEAK_DB = -2.0
COLOR = "-color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv".split()


def ffmpeg(*args, **options):
    return subprocess.run(["ffmpeg", "-nostdin", "-y", "-v", "error", *map(str, args)], check=True, **options)


def start_display(folder):
    """Let the server choose a free display number."""
    source, sink = os.pipe()
    server = subprocess.Popen(
        ["Xvfb", "-displayfd", str(sink), "-screen", "0", f"{SIZE}x24", "-nolisten", "tcp"],
        pass_fds=(sink,),
        stderr=(folder / "display.log").open("w"),
    )
    os.close(sink)
    with os.fdopen(source) as reply:
        number = reply.readline().strip()
    if not number:
        server.wait()
        raise RuntimeError((folder / "display.log").read_text())
    return server, f":{number}"


def record(name, recorder, output, workers):
    """Write one lossless 1080p clip and its float PCM track."""
    clip, track = output / f"{name}.mkv", output / f"{name}.f32"
    with tempfile.TemporaryDirectory(prefix="apsides-shot-") as scratch:
        folder = Path(scratch)
        pipe = folder / "video"
        os.mkfifo(pipe)
        server, display = start_display(folder)
        command = ["ffmpeg", "-nostdin", "-y", "-v", "error", "-f", "rawvideo", "-pixel_format", "bgr0"]
        command += ["-video_size", SIZE, "-framerate", "60", "-i", pipe]
        command += ["-vf", "scale=1920:1080:flags=lanczos:out_color_matrix=bt709:out_range=tv,format=yuv444p"]
        command += ["-c:v", "libx264", "-qp", "0", "-preset", "ultrafast", *COLOR, clip]
        encoder = subprocess.Popen(command)
        try:
            env = os.environ | {"DISPLAY": display, "SDL_VIDEO_DRIVER": "x11", "XDG_DATA_HOME": str(folder / "data")}
            subprocess.run([recorder, "--workers", str(workers), name, pipe, track, "1"], env=env, check=True)
            if encoder.wait() != 0:
                raise RuntimeError(f"Cannot encode {name}")
        finally:
            encoder.kill()
            encoder.wait()
            server.terminate()
            server.wait()
    return clip


def frame_count(clip):
    probe = ["ffprobe", "-v", "error", "-count_packets", "-select_streams", "v", "-of", "json"]
    found = subprocess.run([*probe, "-show_entries", "stream=nb_read_packets", clip], check=True, capture_output=True)
    return int(json.loads(found.stdout)["streams"][0]["nb_read_packets"])


def load_track(name, output):
    """Return stereo samples. Check them against the picture and the beat."""
    sound = np.fromfile(output / f"{name}.f32", dtype="<f4").reshape(-1, 2).T.astype(float)
    frames = frame_count(output / f"{name}.mkv")
    if sound.shape[1] != frames * FRAME_SAMPLES:
        raise RuntimeError(f"{name}: {frames} frames do not match {sound.shape[1]} samples")
    if sound.shape[1] % BEAT:
        raise RuntimeError(f"{name}: {frames} frames do not end on a beat")
    return sound


def measure(track):
    """Return integrated loudness in LUFS and the true peak in dB."""
    command = ["ffmpeg", "-nostdin", "-i", track, "-af", "ebur128=peak=true", "-f", "null", "-"]
    text = subprocess.run(command, check=True, capture_output=True, text=True).stderr
    summary = text[text.rindex("Summary:") :]
    return tuple(float(re.search(rf"{key}:\s+(-?[\d.]+)", summary)[1]) for key in ("I", "Peak"))


def mix(output):
    tracks = [(name, gain, load_track(name, output)) for name, gain in SHOTS]
    shots, game, at = [], [], 0
    edge = np.linspace(0, 1, RATE // 200)
    for name, gain, sound in tracks:
        shots.append((name, at, at + sound.shape[1]))
        at += sound.shape[1]
        sound[:, : len(edge)] *= edge
        sound[:, -len(edge) :] *= edge[::-1]
        game.append(sound * gain)
    music = Score(shots).render()
    raw = output / "mix.f32"
    (0.62 * music + np.concatenate(game, axis=1)).T.astype("<f4").tofile(raw)
    source = ["-f", "f32le", "-ar", RATE, "-ac", 2, "-i", raw]
    draft, final = output / "draft.wav", output / "mix.wav"
    ffmpeg(*source, "-c:a", "pcm_f32le", draft)
    limit = 10 ** (PEAK_DB / 20)
    gain = LOUDNESS - measure(draft)[0]
    # The limiter lowers the loudness. Correct the gain from a second reading.
    for _ in range(3):
        chain = f"volume={gain}dB,aresample=192000,alimiter=limit={limit}:level=0:attack=2:release=60,aresample={RATE}"
        ffmpeg("-i", draft, "-af", chain, "-c:a", "pcm_s24le", final)
        loudness, peak = measure(final)
        gain += LOUDNESS - loudness
    print(f"Mix: {loudness} LUFS, {peak} dB true peak, {at / RATE} s")
    return final


def assemble(output, track, target):
    playlist = output / "clips.txt"
    playlist.write_text("".join(f"file '{(output / name).resolve()}.mkv'\n" for name, _ in SHOTS))
    video = ["-c:v", "libx264", "-preset", "slow", "-crf", 16, "-pix_fmt", "yuv420p", *COLOR]
    audio = ["-c:a", "aac", "-b:a", "320k", "-movflags", "+faststart"]
    draft = output / "trailer.mp4"
    ffmpeg("-f", "concat", "-safe", 0, "-i", playlist, "-i", track, "-map", "0:v", "-map", "1:a", *video, *audio, draft)
    draft.replace(target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("recorder", type=Path)
    parser.add_argument("target", type=Path)
    parser.add_argument("--output", type=Path, default=Path("build/trailer"))
    parser.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 8) // 10))
    parser.add_argument("--shots", nargs="*", default=[name for name, _ in SHOTS], help="Record only these shots")
    args = parser.parse_args()
    driver = os.environ.get("VK_DRIVER_FILES", "")
    if not Path(driver).is_file():
        parser.error(f"Set VK_DRIVER_FILES to the lavapipe ICD file. Cannot find '{driver}'")
    args.output.mkdir(parents=True, exist_ok=True)
    workers = max(1, (os.cpu_count() or 8) // args.jobs)
    with ThreadPoolExecutor(args.jobs) as pool:
        takes = [pool.submit(record, name, args.recorder.resolve(), args.output, workers) for name in args.shots]
        for take in takes:
            print(f"Recorded {take.result()}")
    assemble(args.output, mix(args.output), args.target)
    print(f"Wrote {args.target}")


if __name__ == "__main__":
    main()
