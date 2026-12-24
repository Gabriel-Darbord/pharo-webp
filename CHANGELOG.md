# Changelog

## Unreleased

### Added

- Read lossy, lossless, transparent and animated WebP files into a `Form`.
- Read only the size of an image, without decoding it.
- Give the colour profile, EXIF and XMP of a file as bytes.
- Play an animation, frame by frame or with a clock.
- Write lossless files, still or animated.
- Write lossy files, with a quality from 0 to 100 or with a size in bytes that the
  file must keep. The alpha stays lossless.
- Write animations where each frame is lossy or lossless, whichever is smaller.
- Make WebP one of the formats of `ImageReadWriter`.
- Show the picture, the frames and the chunks of a WebP file in the inspector,
  and its picture in the file browser.

### Fixed

- An animation with a stray `VP8L` chunk and a last frame that is cut is an error.
  Before, it was read without this frame.
