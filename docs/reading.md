# Reading

## Pixels

`ImageReadWriter` reads a WebP file like any other image:

```smalltalk
ImageReadWriter formFromFileNamed: 'photo.webp'
```

`WebPImage` knows more. It reads the structure of the file at once, and decodes
the pixels only when you ask for them:

```smalltalk
| image |
image := WebPImage fromFileNamed: 'photo.webp'.
image extent.
image hasAlpha.
image isLossless.
image asForm
```

`fromBytes:` takes a `ByteArray`, and `fromStream:` takes a binary stream.

The answer of `asForm` is a `Form` of 32 bits. For an animation it is the first
picture. See [Animations](animations.md) for the others.

## Only the size

The first 30 bytes of a file are enough to know the size of the image:

```smalltalk
WebPImage extentOfFileNamed: 'photo.webp'
```

`extentOfStream:` does the same with a binary stream. Nothing is decoded.

## Transparency

There are two ways to keep a transparent colour, and each one has its rule to
draw it.

| Message | Colours | Draw it with |
| --- | --- | --- |
| `asForm` | as they are in the file | `Form blend` (rule 24), which `translucentImage:at:` of a canvas uses |
| `asPremultipliedForm` | multiplied by the alpha | `Form blendAlpha` (rule 34) |

`PNGReadWriter` answers the first kind too. So a WebP file and a PNG file with
the same picture give the same form.

## Metadata

```smalltalk
| image |
image := WebPImage fromFileNamed: 'photo.webp'.
image iccProfile.
image exif.
image xmp
```

Each answer is a `ByteArray`, or `nil` when the file has none. The library does
not read these bytes, and it does not change the pixels with the colour profile.

`chunks` answers all the parts of the file, with those that this library does
not know. Each one has a name (`fourCC`), a place (`offset`), a `size` and its
`data`.

## Errors

A file that is broken, or that is no WebP file, signals a `WebPError`:

- `WebPTruncatedError`: the file ends too early.
- `WebPTooLargeError`: the image has more pixels than you accept.
- `WebPError` itself: anything else that is wrong.

The error says where the reading stopped. `position` answers it as a number of
bytes from the start of the file:

```smalltalk
[ WebPImage fromBytes: #[ 1 2 3 ] ]
	on: WebPError
	do: [ :error | error position -> error messageText ]
```

An error can come from the creation of the `WebPImage`, when the structure is
wrong. It can also come later from `asForm`, when the pixels are.

## Limits

A file of a few bytes can announce an image of 16384 by 16384 pixels. The
library does not reserve memory for it: the memory grows with the rows that are
decoded. But a few bytes can also *be* such an image, when it has one colour.

For files that you do not trust, set your own limit:

```smalltalk
[ (WebPImage fromFileNamed: 'photo.webp')
	maximumPixels: 20000000;
	asForm ]
		on: WebPTooLargeError
		do: [ :error | nil ]
```

Without this message, a still image can have all the pixels that the format
allows. The canvas of an animation is limited to 8192 by 8192 pixels, because it
is there as a whole from the first frame on.

## Memory

An image is decoded row by row. Beside the form that you get, the decoder of
lossy images keeps a few rows. The decoder of lossless images keeps up to three
million pixels, because a copy can reach back one million.
