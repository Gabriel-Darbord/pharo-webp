# Writing

This library writes lossless files, where every pixel comes back, and lossy
files, which are much smaller.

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

## A photo

```smalltalk
WebPWriter
	write: ((Form extent: 4 @ 3 depth: 32) fillColor: Color orange)
	quality: 75
	toFileNamed: 'photo.webp'
```

The quality goes from 0, for a small file, to 100, for a good picture. A number
means about what it means for `cwebp`: 75 is usual, and 90 is for a picture that
must look very good. `bytesOf:quality:` answers a `ByteArray`.

The alpha is never lossy. It is written beside the colours, and comes back as it
was.

When the file must not be larger than a number of bytes, give this number
instead of a quality:

```smalltalk
WebPWriter new
	targetSize: 2000;
	form: ((Form extent: 4 @ 3 depth: 32) fillColor: Color orange);
	writeToFileNamed: 'photo.webp'
```

The writer looks for the best quality that fits. The number is for the whole
file, with its alpha and its metadata. When the lowest quality is still too
large, the writer signals a `WebPError` that says how many bytes the smallest
file has. The search encodes the picture about five times, and never more than
twelve times, so it takes longer than a quality.

`targetSize:` counts for the form that comes after it. With `nil` the next form has
no such limit.

## Lossless or lossy

| Picture | Choose |
| --- | --- |
| A photo to look at | lossy, with a quality of 75 |
| A photo to change again later | lossless |
| A drawing with few colours, a screenshot, a text | lossless. It is often smaller too, and the edges stay sharp. |
| A drawing with soft shades of colour | lossy, with a quality of 90 or more |

A lossy file keeps one colour value for each four pixels, and the brightness for
each pixel. So a thin red line on black becomes less sharp, also with a quality
of 100. Only a lossless file gives the pixels back.

These are the sizes and the times for one photo of 768 by 512 pixels, as the mean
of the [24 photos of Kodak](https://r0k.us/graphics/kodak/):

| | Bytes | Milliseconds |
| --- | --- | --- |
| lossless | 479,004 | 3,131 |
| quality 90 | 92,199 | 326 |
| quality 75 | 44,872 | 259 |
| quality 50 | 32,377 | 241 |
| quality 30 | 24,309 | 221 |

And these are drawings from the official test files:

| Picture | Lossless | Quality 75 |
| --- | --- | --- |
| `lossless4.webp`, white lines on black | 3,816 | 7,058 |
| `lossless1.webp`, a logo with alpha | 14,708 | 12,098 |
| `lossless_color_transform.webp`, shapes with soft shades | 120,836 | 7,182 |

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

With a quality, a part can be lossy. The writer makes each part in both ways and
keeps the smaller one. So a film becomes lossy, and a drawing that moves mostly
stays lossless. Give the quality before the forms:

```smalltalk
WebPWriter new
	quality: 75;
	addForm: ((Form extent: 4 @ 3 depth: 32) fillColor: Color orange) duration: 100;
	addForm: ((Form extent: 4 @ 3 depth: 32) fillColor: Color blue) duration: 200;
	writeToFileNamed: 'animation.webp'
```

`quality:` counts for the forms that come after it. With `nil` the next ones are
lossless. An animation cannot have a `targetSize:`.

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

In a lossy file these pixels take the colours around them instead of black, which
needs fewer bytes. A reader gives them some colour that means nothing.

## Metadata

`iccProfile:`, `exif:` and `xmp:` take a `ByteArray`. The bytes are written as
they are.

## How the size is chosen

For a lossless file there are several ways to prepare the pixels: with a list of colours, with
predictions from the neighbours, or with the green taken from the red and the
blue. Which one is best depends on the picture. So the writer tries them and
keeps the smallest result. For a large image it tries them on some of the rows
only, and writes the whole with the best way.

For a lossy file the writer tries all the predictions of the format for each
block of 16 by 16 pixels, and takes the one that costs least in bits and in
error. [How it follows the standards](standards.md) says which parts of the
format it uses.

There is no setting for the effort. A faster way was tried for the lossy files:
fewer predictions gave larger files and saved little time.
[Checks and measures](measures.md) compares the sizes with those of `cwebp` and
of PNG.

## Limits

A side has 16384 pixels at most, and 16383 in a lossy file, because the format has
no room for more. A frame stays 16777215 milliseconds at most. The writer signals an error for
anything larger.
