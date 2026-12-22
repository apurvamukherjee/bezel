"""Composes the film: film.py KEYS WORKDIR score.wav out.mp4 [--width 1920] [--jobs 4] [--from s] [--to s]

Frames are written in lossless chunks that are skipped when already there, so
it can be stopped and resumed. Delete a chunk to redo it.
"""
from __future__ import annotations

import os
import subprocess
import sys
import time
from concurrent.futures import ProcessPoolExecutor, as_completed
from multiprocessing import get_context

import timeline as T

CHUNK = 30


def compose(args):
    keys, work, k, W = args
    import cv2
    import comp
    import renderkeys
    cv2.setNumThreads(1)
    path = f"{work}/{k:04d}.mkv"
    if os.path.exists(path):
        return k, 0.0
    t0 = time.time()
    H = W * 9 // 16
    src = renderkeys.Keys(keys)
    part = f"{work}/{k:04d}.part.mkv"
    enc = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(T.FPS), "-i", "-",
                            "-c:v", "libx264rgb", "-crf", "0", "-preset", "ultrafast", "-g", "1", "-threads", "1", part], stdin=subprocess.PIPE)
    for f in range(k * CHUNK, min((k + 1) * CHUNK, T.FRAMES)):
        enc.stdin.write(comp.assemble((f + 0.5) / T.FPS, W, H, keys=src, frame_no=f).tobytes())
    enc.stdin.close()
    if enc.wait():
        raise RuntimeError(f"ffmpeg failed on chunk {k}")
    os.replace(part, path)
    return k, time.time() - t0


def main():
    keys, work, score, out = sys.argv[1:5]
    opt = lambda k, d: type(d)(sys.argv[sys.argv.index(k) + 1]) if k in sys.argv else d
    W, a, b = opt("--width", 1920), opt("--from", 0.0), opt("--to", T.DURATION)
    os.makedirs(work, exist_ok=True)
    k0, k1 = int(a * T.FPS // CHUNK), min(int(-(-b * T.FPS // CHUNK)), -(-T.FRAMES // CHUNK))
    todo = [(keys, work, k, W) for k in range(k0, k1)]
    with ProcessPoolExecutor(opt("--jobs", 4), mp_context=get_context("spawn")) as pool:
        for n, f in enumerate(as_completed([pool.submit(compose, x) for x in todo]), 1):
            k, s = f.result()
            if s:
                print(f"chunk {k} {s:.0f}s  {n}/{len(todo)}", flush=True)
    names = f"{work}/list.txt"
    with open(names, "w") as f:
        f.writelines(f"file '{k:04d}.mkv'\n" for k in range(k0, k1))
    start = k0 * CHUNK / T.FPS
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", names, "-ss", f"{start}", "-i", score,
                    "-map", "0:v", "-map", "1:a", "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p",
                    "-c:v", "libx264", "-profile:v", "high", "-preset", "slow", "-crf", "17", "-maxrate", "24M", "-bufsize", "40M", "-g", str(T.FPS * 2),
                    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
                    "-c:a", "aac", "-b:a", "320k", "-ar", "48000", "-shortest", "-movflags", "+faststart",
                    "-metadata", "title=bezel", "-metadata", "artist=Apurva", out], check=True)
    print("wrote", out)


if __name__ == "__main__":
    main()
