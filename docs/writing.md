# Writing

This library writes lossless files. Every pixel comes back when the file is
read.

## A picture

```smalltalk
WebPWriter
	write: ((Form extent: 4 @ 3 depth: 32) fillColor: Color orange)
	toFileNamed: 'picture.webp'
```

`bytesOf:` answers a `ByteArray` instead. `WebPReadWriter putForm:onFileNamed:`
works too, as for the other formats of Pharo.

The form can have any depth. A form of 32 bits is written with its alpha. The
others are opaque.

## An animation

```smalltalk
WebPWriter new
	addForm: ((Form extent: 4 @ 3 depth: 32) fillColor: Color orange) duration: 100;
	addForm: ((Form extent: 4 @ 3 depth: 32) fillColor: Color blue) duration: 200;
	loopCount: 0;
	writeToFileNamed: 'animation.webp'
```

Each form is the whole picture, and all have the same size. The writer finds the
part that changes, and writes only this part. A `loopCount` of 0 means without
end, which is also what a new writer does.

## Colours that nobody sees

A pixel with an alpha of 0 is not seen, but it still has a colour. The writer
makes these pixels black, because the file is smaller then. When you need their
colours, say so before you give the form:

```smalltalk
WebPWriter new
	keepsTransparentColors: true;
	form: (Form extent: 4 @ 3 depth: 32);
	writeToFileNamed: 'picture.webp'
```

## Metadata

`iccProfile:`, `exif:` and `xmp:` take a `ByteArray`. The bytes are written as
they are.

## How the size is chosen

There are several ways to prepare the pixels: with a list of colours, with
predictions from the neighbours, or with the green taken from the red and the
blue. Which one is best depends on the picture. So the writer tries them and
keeps the smallest result. For a large image it tries them on some of the rows
only, and writes the whole with the best way.

There is no setting for the effort. [Checks and measures](measures.md) compares
the sizes with those of `cwebp` and of PNG.

## Limits

A side has 16384 pixels at most, because the format has no room for more. A
frame stays 16777215 milliseconds at most. The writer signals an error for
anything larger.
