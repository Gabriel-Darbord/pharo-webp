# Tools

The package `WebP-UI` is in the default group. It adds the following to Pharo.

## Inspector

Inspect a file or a `WebPImage`:

```smalltalk
'photo.webp' asFileReference inspect
```

There are three more tabs:

- **Picture**: the image. An animation moves.
- **Frames**: the place, the size, the time, the format, the blending and the
  disposal of each frame.
- **Chunks**: the parts of the file with their place and their size. The parts of
  a frame follow the frame.

The first bytes of the file decide whether the tabs are there, not its name. For
a broken file they show what is wrong.

## File browser

The file browser shows the picture of a WebP file in its preview.

## Other tools

A tool that opens images through `ImageReadWriter` also opens WebP files, and
`ImageReadWriter allTypicalFileExtensions` has `webp`. Nothing changes for the
other formats: `WebPReadWriter` only takes a file that starts like a WebP file.
