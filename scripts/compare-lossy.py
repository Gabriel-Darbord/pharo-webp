#!/usr/bin/env python3
"""Compares lossy files of this library with those of cwebp.

    scripts/compare-lossy.py photos files result.csv

The first folder has the photos, as NAME.png or NAME.webp. The second one has
what this library made of them, as NAME-qQUALITY.webp. Each photo is given to
cwebp in many qualities, with -m 0 and with -m 4. That gives a curve of the size
against the SSIM, and a curve against the PSNR. The size that cwebp needs for
the same SSIM as our file is read between two points of the curve.

A cell is empty when cwebp cannot write the photo in this quality, because the
modes of the blocks take more than the 512 KiB that the format has for them, or
when no quality of cwebp has the same SSIM or PSNR.

It needs cwebp, dwebp and get_disto on the path. get_disto comes with the
source of libwebp, in its folder extras.
"""
import csv
import math
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

QUALITIES = [1, 5, 10, 20, 30, 40, 50, 60, 70, 75, 80, 85, 90, 95, 100]
METHODS = [0, 4]


def output(*command):
    return subprocess.run(command, capture_output=True, text=True, check=True).stdout


def measure(file, photo):
    """The size in bytes, the SSIM and the PSNR in decibels."""
    ssim, psnr = (float(output('get_disto', kind, file, photo).split()[1])
                  for kind in ('-ssim', '-psnr'))
    return os.path.getsize(file), ssim, psnr


def cwebp(photo, method, quality, folder):
    name = os.path.splitext(os.path.basename(photo))[0]
    file = f'{folder}/{name}-{method}-{quality}.webp'
    try:
        output('cwebp', '-quiet', '-m', str(method), '-q', str(quality), photo, '-o', file)
    except subprocess.CalledProcessError as error:
        if 'PARTITION0_OVERFLOW' in error.stderr:
            return None
        raise
    result = measure(file, photo)
    os.remove(file)
    return result


def size_for(curve, column, value):
    """The size on the curve where the column has the value."""
    points = sorted((point[column], math.log(point[0])) for point in curve if point)
    if not points[0][0] <= value <= points[-1][0]:
        return None
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        if value <= x1:
            break
    return round(math.exp(y0 if x0 == x1 else y0 + (y1 - y0) * (value - x0) / (x1 - x0)))


def percent(ratios):
    """The mean of ratios of sizes, as the percents to add."""
    return 100 * (math.exp(sum(map(math.log, ratios)) / (len(ratios) or math.nan)) - 1)


def main(photos, files, result):
    ours = sorted((match.group(1), int(match.group(2)))
                  for match in (re.fullmatch(r'(.+)-q(\d+)\.webp', each) for each in os.listdir(files))
                  if match)
    with tempfile.TemporaryDirectory() as folder, ThreadPoolExecutor(3) as pool:
        originals = {}
        for name in sorted({name for name, _ in ours}):
            originals[name] = f'{photos}/{name}.png'
            if not os.path.exists(originals[name]):
                originals[name] = f'{folder}/{name}.png'
                output('dwebp', '-quiet', f'{photos}/{name}.webp', '-o', originals[name])
        jobs = [(name, method, quality) for name in originals for method in METHODS for quality in QUALITIES]
        points = dict(zip(jobs, pool.map(lambda job: cwebp(originals[job[0]], job[1], job[2], folder), jobs)))
        measured = list(pool.map(lambda job: measure(f'{files}/{job[0]}-q{job[1]}.webp', originals[job[0]]), ours))
    rows = []
    for (name, quality), (size, ssim, psnr) in zip(ours, measured):
        row = {'image': name, 'quality': quality, 'size': size, 'ssim': ssim, 'psnr': psnr}
        for method in METHODS:
            curve = [points[name, method, each] for each in QUALITIES]
            for key, value in zip(('size', 'ssim', 'psnr'), points[name, method, quality] or (None,) * 3):
                row[f'm{method}_{key}'] = value
            row[f'm{method}_size_same_ssim'] = size_for(curve, 1, ssim)
            row[f'm{method}_size_same_psnr'] = size_for(curve, 2, psnr)
        rows.append(row)
    with open(result, 'w', newline='') as stream:
        writer = csv.DictWriter(stream, rows[0], lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)
    for quality in sorted({row['quality'] for row in rows}) + [None]:
        chosen = [row for row in rows if quality in (None, row['quality'])]
        present = lambda key: [row for row in chosen if row[key] is not None]
        mean = lambda key: sum(row[key] for row in present(key)) / (len(present(key)) or math.nan)
        print('all' if quality is None else f'q{quality}', len(chosen), 'files,',
              *(f'{key} {mean(key):.2f},' for key in ('size', 'ssim', 'psnr', 'm0_size', 'm0_ssim', 'm0_psnr', 'm4_size', 'm4_ssim', 'm4_psnr')),
              *(f'{key} {percent([row["size"] / row[key] for row in present(key)]):+.1f}%,'
                for key in ('m0_size_same_ssim', 'm4_size_same_ssim', 'm0_size_same_psnr', 'm4_size_same_psnr')))


if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
