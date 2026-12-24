# pharo-webp

[![Pharo](https://img.shields.io/badge/Pharo-13--15-%23aac9ff.svg)](https://github.com/pharo-project/pharo)
[![CI](https://github.com/Gabriel-Darbord/pharo-webp/actions/workflows/ci.yml/badge.svg?branch=main&event=push)](https://github.com/Gabriel-Darbord/pharo-webp/actions/workflows/ci.yml?query=branch%3Amain+event%3Apush)

WebP images in Pharo, read and written, without any native library.

- **It reads every WebP file**: lossy, lossless, transparent or animated. The
  pixels are the same as those of `libwebp`, the library of Google.
- **It writes lossless files**, still or animated. Every pixel comes back.
- **It writes lossy files**, with a quality or with a size in bytes to keep. For
  the same likeness (SSIM) its files are a little smaller than those of `cwebp`
  with its usual options.
- **It is one more image format of Pharo.** `ImageReadWriter` finds it, so the
  tools that open an image open a WebP file. The inspector and the file browser
  show it too.
- **It does not trust a file.** A broken one ends with a `WebPError` that says
  where, not with an endless loop or a full memory.

```smalltalk
| form |
form := (Form extent: 64 @ 64 depth: 32) fillColor: Color orange.
WebPWriter write: form toFileNamed: 'picture.webp'.
ImageReadWriter formFromFileNamed: 'picture.webp'
```

For a photo, a quality from 0 to 100 makes the file much smaller:

```smalltalk
| form |
form := (Form extent: 64 @ 64 depth: 32) fillColor: Color orange.
WebPWriter write: form quality: 75 toFileNamed: 'photo.webp'
```

## Load it

In Pharo 13 or later:

```smalltalk
Metacello new
	baseline: 'WebP';
	repository: 'github://Gabriel-Darbord/pharo-webp:main/src';
	load
```

This loads the group `default`, without the tests and their data. The other
groups are:

- `Core`: only the reader and the writer, for an image without the tools of
  Pharo.
- `Tests`: `default` and the tests. `all` is the same.

## Documentation

- [Reading](docs/reading.md): pixels, sizes, transparency, metadata, errors and
  limits.
- [Animations](docs/animations.md): frames, and the object that plays them.
- [Writing](docs/writing.md): lossless or lossy, still pictures, animations and
  what the options do.
- [Tools](docs/tools.md): the inspector, the file browser and a morph.
- [How it follows the standards](docs/standards.md): where the documents and
  `libwebp` differ, and what this library does.
- [Checks and measures](docs/measures.md): what was compared with `libwebp`,
  the sizes of the files, and the time a photo takes.
- [Changelog](CHANGELOG.md)

## What it does not do

- It uses one core of the processor. `cwebp` writes a large photo many times
  faster.
- It gives the colour profile of a file as bytes, and does not apply it.
- It reads a file as a whole. It does not show a part of an image while the rest
  is still loading.

## A native library is faster

Two projects for Smalltalk use a native decoder. When you have one of them, it
decodes faster than this library:

- [TelegramClient](https://github.com/hpi-swa-teaching/TelegramClient), for
  Squeak, calls the C library `libwebp` for its stickers.
- [Sparta](https://github.com/feenkcom/sparta) has the image formats of Skia.

## Licence

[MIT](LICENSE). The code was written from
[RFC 9649](https://www.rfc-editor.org/rfc/rfc9649) (WebP) and
[RFC 6386](https://www.rfc-editor.org/rfc/rfc6386) (VP8).
