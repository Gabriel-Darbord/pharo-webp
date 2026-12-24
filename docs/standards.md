# How it follows the standards

The code is written from two documents:

- [RFC 9649](https://www.rfc-editor.org/rfc/rfc9649) describes the file, the
  lossless format, the transparency and the animations.
- [RFC 6386](https://www.rfc-editor.org/rfc/rfc6386) describes VP8. A lossy
  image is one key frame of a VP8 video.

The comment of a method names the section that it follows.

Some things are not in these documents, or `libwebp` does them in another way.
Then the test files decide, and this library does what `libwebp` does. These are
the places:

| Subject | What this library does |
| --- | --- |
| Colours of a lossy image | RFC 9649 leaves open how the chroma is spread over the pixels. It is the smooth way of `libwebp` (*fancy upsampling*), with its numbers for the change from YUV to RGB. |
| Last chunk with an odd size | One byte should follow it. The file is read without it too. |
| Bytes after the size in the header of the file | They are ignored. A file that is shorter than this size is refused. |
| Last chunk that is not complete, inside this size | It is left out when it comes after a still image, as `dwebp` does. In an animation it is an error, as in the decoder of animations of `libwebp`. |
| Image data that goes on after the end of its chunk | It is an error. `dwebp` accepts many of these files, because it reads the bytes after the chunk. |
| Partition of a lossy image that is too long | It is cut at the end of the data. |
| Filter level of 0 in the header | The filter is off, also for the segments that have a level of their own. |
| Samples on the right of the last macroblock | The last sample above is repeated. |
| Lossless predictions 14 and 15 | The standard does not define them. They are the same as 0. |
| Background colour of an animation | It is not used. The canvas is transparent. |
| Blending of two transparent pixels | It uses the whole numbers of `libwebp`, so the last bit is the same. |
| Alpha with fewer values than 256 | A file can say that its alpha was reduced to a few values. They are kept as they are. `dwebp` does the same by default, and can smooth them with an option. |
| Reserved bits in the header of the alpha | They are ignored, as RFC 9649 says. `libwebp` refuses a file where they are not 0. |

## What a lossless file from this library uses

All four transforms, back references, the colour cache, and several groups of
prefix codes. A file has the simple form when it has no metadata and one frame,
and the extended form otherwise.

## Broken files without one right picture

`libwebp` itself reads some broken lossy files in more than one way. No encoder
writes such files. This library reads them too, with these choices:

- Coefficients that are too large: this library does what the C code of `libwebp`
  does. The code for ARM processors gives other pixels.
- A partition that starts with the byte 255: the pixels of `libwebp` depend on how
  many bits it loads at once, 24 or 56. This library loads 32, so its pixels can
  be different from both.
