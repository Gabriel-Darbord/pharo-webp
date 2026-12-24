# Checks and measures

The checks compare this library with the programs of `libwebp` 1.6.0. They were
made in December 2026, before the first release.

## Reading

| Files | Compared with | Result |
| --- | --- | --- |
| The 131 [official files](https://github.com/webmproject/libwebp-test-data) | the checksums that come with 96 of them, and `dwebp` for the other 35 | the same pixels |
| 2,000 files of `cwebp`, from photos, drawings and random pixels, with random options | `dwebp` | the same pixels and alpha |
| 240 animations of `gif2webp` and `img2webp`, 1,259 frames | `anim_dump` | the same pictures |
| 20,000 files with bytes changed, cut or added | no other program | 4,985 images, 15,015 times a `WebPError`, no other error |
| 14,000 other files broken in this way | the C code of `libwebp` | 4,023 times the same pixels, 9,684 times refused by both, 293 times another result |

`anim_dump` makes a pixel black when its alpha is 0. So the pictures of
animations were compared without the colours of such pixels.

For the broken files, the longest time was 164 nanoseconds for each byte of the
file or pixel of the image.

These are the 293 broken files with another result:

- 289 are refused only by this library. Their image data goes on after the end of
  its chunk.
- 1 is refused only by `libwebp`. It has reserved bits that are not 0.
- 3 have other pixels. They have a partition that starts with the byte 255.

[How it follows the standards](standards.md) explains these cases.

## Writing lossless files

The images above were written again by this library, with
`keepsTransparentColors: true`. `webpinfo` accepts each file, and `dwebp` or
`anim_dump` reads the same pixels back:

| Images | Pixels | This library | `cwebp -lossless -exact` | PNG |
| --- | --- | --- | --- | --- |
| 131 official images | 36,222,251 | 46,324,918 bytes | 45,659,760 bytes | 66,043,909 bytes |
| 2,000 images of `cwebp` | 32,955,044 | 28,785,078 bytes | 27,985,438 bytes | 37,259,815 bytes |

- [sizes.csv](sizes.csv) has the sizes for each of the official images.
- `cwebp` ran with its other options as they are by default. `dwebp` made the
  PNG files.
- 88 of the official images come from lossy files. A lossless file of such an
  image is much larger than the lossy one.
- The 240 animations were written again too, with every picture the same.
- 300 images with an alpha channel were written without
  `keepsTransparentColors:`. Every pixel that can be seen is the same.

## Writing lossy files

### Every file is right

The encoder predicts each block from the pixels that the decoder will have. So it
must know them to the last bit. The check compares three things: the samples that
the encoder believes in, those of `dwebp -yuv`, and those of the reader of this
library.

| Files | Compared with | Result |
| --- | --- | --- |
| 8,192 pictures: every size from 1 by 1 to 64 by 64, once opaque and once with an alpha | `dwebp`, `webpinfo` | the same samples and alpha, no error and no warning |
| 11 larger ones with an alpha, up to 16383 by 1 and 3001 by 257 | the same | the same |
| 1 picture of 16383 by 16383 | the same | the same |
| 200 animations, 1,192 frames, of which 722 are lossy | `anim_dump`, `webpinfo` | the same pictures, no error and no warning |

The small pictures are parts of photos, random pixels, stripes and single colours,
in the qualities 0, 5, 30, 50, 75, 90 and 100.

### Their size and their likeness

SSIM and PSNR say how close a picture is to its original. Both are in decibels
here, from `get_disto` of `libwebp`, and more is better. SSIM is nearer to what
the eye sees. This is the mean of the 24 photos of Kodak:

| Quality | This library | | | `cwebp -m 0` | | | `cwebp -m 4` | | |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| | Bytes | SSIM | PSNR | Bytes | SSIM | PSNR | Bytes | SSIM | PSNR |
| 30 | 24,310 | 10.45 | 32.44 | 33,597 | 10.54 | 32.95 | 25,201 | 10.41 | 32.69 |
| 50 | 32,378 | 11.60 | 33.89 | 44,412 | 11.66 | 34.57 | 35,479 | 11.75 | 34.49 |
| 75 | 44,872 | 13.05 | 35.72 | 59,948 | 13.08 | 36.47 | 49,073 | 13.23 | 36.35 |
| 90 | 92,200 | 16.70 | 40.07 | 107,035 | 16.56 | 40.78 | 98,813 | 16.93 | 40.81 |

`-m 4` is what `cwebp` does by default. The files do not have quite the same
quality. So this is the size of a file of this library, beside a file of `cwebp`
with the same SSIM or the same PSNR:

| Photos | Quality | Same SSIM, `-m 0` | Same SSIM, `-m 4` | Same PSNR, `-m 0` | Same PSNR, `-m 4` |
| --- | --- | --- | --- | --- | --- |
| 24 of Kodak | 30 | -28.6% | -5.8% | -23.0% | +0.6% |
| | 50 | -28.9% | -6.3% | -21.8% | +0.8% |
| | 75 | -27.0% | -5.9% | -18.7% | +1.0% |
| | 90 | -16.9% | -3.0% | -7.0% | +5.5% |
| 17 official ones | 30 | -31.6% | -7.1% | -25.8% | -1.8% |
| | 50 | -31.2% | -8.2% | -25.3% | -3.0% |
| | 75 | -31.8% | -6.7% | -25.0% | -1.1% |
| | 90 | -21.2% | -5.1% | -14.4% | +0.6% |

- Less than zero means that the file of this library is smaller. The PSNR is worse
  than the SSIM because the segments give more bits to the smooth parts, which
  helps the eye and not the PSNR.
- The official ones are one picture of each scene that is a photo. All but one
  were lossy before, which makes them easier to encode.
- `cwebp -m 0` cannot write the largest of them, with 24 million pixels, in the
  quality 90. This one is not in the means for `-m 0`.
- [lossy-kodak.csv](lossy-kodak.csv) and [lossy-official.csv](lossy-official.csv)
  have the numbers of each photo.

## The time for a photo

The photo has 4000 by 3000 pixels. It is
[Nymphaea sp (flowers) 01](https://commons.wikimedia.org/wiki/File:Nymphaea_sp_(flowers)_01.jpg)
from Wikimedia Commons, under CC0. The time is the best of seven, in
milliseconds, for `ImageReadWriter formFromFileNamed:` in Pharo 14 on an Apple M5
Max. *Before* is the first version that read every file. *After* is the version
that was made with the profiler.

| File | Size in bytes | Before | After |
| --- | --- | --- | --- |
| WebP lossless | 7,045,440 | 1,250 | 1,089 |
| WebP lossy | 332,684 | 1,241 | 1,089 |
| PNG, read by Pharo | 11,084,042 | 1,934 | 1,858 |
| JPEG, read by Pharo | 6,192,051 | 277 | 275 |

The code for PNG and JPEG did not change, so their two columns show how much the
time varies from one run to the other. Pharo reads JPEG with a plugin in C. It
reads PNG in Smalltalk, with a plugin for a part of the work. `dwebp` needs about
120 milliseconds for the lossless file and 34 for the lossy one.

These are the times for writing. The second picture has as many pixels, but much
more detail: it is made of the photos of Kodak, side by side. The time is the best
of three for the lossy files, and of one for the lossless ones.

| File | Flower: seconds | Bytes | Kodak: seconds | Bytes |
| --- | --- | --- | --- | --- |
| Lossless | 20.5 | 7,226,582 | 23.4 | 14,201,182 |
| Quality 90 | 7.9 | 835,206 | 12.0 | 2,473,902 |
| Quality 75 | 4.4 | 207,384 | 9.0 | 1,147,556 |
| Quality 30 | 3.5 | 117,554 | 8.1 | 613,788 |

`cwebp` writes the flower in the quality 75 in 0.5 seconds, and in 0.15 with
`-m 0`.

`WebPImage extentOfFileNamed:` answers the size of this photo about 28,000 times
in a second.

## Do it again

The official files are not in this repository. They come without a licence file
of their own, so a script fetches them at a fixed commit:

```sh
scripts/fetch-official-files.sh
```

The tests in `WebPOfficialFilesTest` need the folder in the variable
`WEBP_TEST_DATA`. Without it, they are skipped:

```sh
WEBP_TEST_DATA="$PWD/test-data/libwebp" ./pharo Pharo.image test "WebP-Tests"
```

The comparison of the lossy files needs the photos of Kodak, which Kodak released
for unrestricted usage, and `get_disto`, which comes with the source of `libwebp`
in its folder `extras`. A second script fetches the photos and checks them:

```sh
scripts/fetch-kodak-photos.sh
```

This writes them in four qualities:

```smalltalk
| photos files |
photos := 'test-data/kodak' asFileReference.
files := 'test-data/kodak-lossy' asFileReference ensureCreateDirectory.
photos files do: [ :photo |
	| form |
	form := ImageReadWriter formFromFileNamed: photo.
	#( 30 50 75 90 ) do: [ :quality |
		WebPWriter
			write: form
			quality: quality
			toFileNamed: files / ('{1}-q{2}.webp' format: {
				photo basenameWithoutExtension.
				quality }) ] ]
```

And this compares them with `cwebp`:

```sh
scripts/compare-lossy.py test-data/kodak test-data/kodak-lossy result.csv
```

CI runs the tests with the official files for each pull request.
`WebPBrokenFilesTest` breaks files with a fixed seed, and runs everywhere.
`WebPBrokenFiles` does the same with as many files as you want.
