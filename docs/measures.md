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

## Writing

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

Writing this photo takes about 20 seconds. The file has 7,226,560 bytes.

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

CI runs them for each pull request. `WebPBrokenFilesTest` breaks files with a
fixed seed, and runs everywhere. `WebPBrokenFiles` does the same with as many
files as you want.
