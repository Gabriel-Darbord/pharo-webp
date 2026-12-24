"
I decode a lossless image (RFC 9649, section 3). I give its pixels row by row to the object that collects them, so that a large image is never in memory twice.

	| image store |
	image := WebPImage fromFileNamed: 'drawing.webp'.
	store := WebPPixelStore width: image width height: image height startingWith: 0.
	(WebPLosslessDecoder on: image frames first imageChunk) decodeInto: store.
	store bits
"
Class {
	#name : 'WebPLosslessDecoder',
	#superclass : 'Object',
	#instVars : [
		'reader',
		'width',
		'height',
		'hasAlpha'
	],
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'instance creation' }
WebPLosslessDecoder class >> on: aChunk [
	"Read the size. The pixels are read by decodeInto:."

	^ self new
		  readHeaderOf: aChunk;
		  yourself
]

{ #category : 'instance creation' }
WebPLosslessDecoder class >> on: aBitReader width: aWidth height: aHeight [
	"The image has no header. Compressed transparency is stored so."

	^ self new
		  setReader: aBitReader width: aWidth height: aHeight;
		  yourself
]

{ #category : 'decoding' }
WebPLosslessDecoder >> decodeInto: aStore [
	"Send nextRow: to the store for each row, with a Bitmap that I use again for the next row."

	| transforms image row y |
	transforms := self readTransforms.
	image := WebPEntropyCodedImage
		         on: reader
		         width: (transforms ifEmpty: [ width ] ifNotEmpty: [ transforms last storedWidth ])
		         height: height.
	image readCodes.
	row := Bitmap new: width.
	y := 0.
	image rowsDo: [ :pixels :start |
		row replaceFrom: 1 to: image width with: pixels startingAt: start.
		transforms reverseDo: [ :each | each invertRow: row at: y ].
		aStore nextRow: row.
		y := y + 1 ]
]

{ #category : 'testing' }
WebPLosslessDecoder >> hasAlpha [
	"The file says whether the alpha is used. This is a hint: the pixels are decoded in the same way (RFC 9649, section 3.4)."

	^ hasAlpha
]

{ #category : 'accessing' }
WebPLosslessDecoder >> height [
	^ height
]

{ #category : 'initialization' }
WebPLosslessDecoder >> readHeaderOf: aChunk [
	"RFC 9649, section 3.4: a signature, 14 bits for the width, 14 for the height, one that says whether the alpha is used, and a version."

	| start |
	start := aChunk start.
	reader := WebPBitReader on: aChunk fileBytes from: start to: (aChunk stop min: aChunk fileBytes size).
	aChunk size < 5 | (reader limit < (start + 4)) ifTrue: [ reader signalTruncated ].
	(reader bits: 8) = 16r2F ifFalse: [
		WebPError signal: 'The signature of a lossless image is missing' at: start - 1 ].
	width := (reader bits: 14) + 1.
	height := (reader bits: 14) + 1.
	hasAlpha := reader flag.
	(reader bits: 3) = 0 ifFalse: [
		WebPError signal: 'The version of the lossless image is unknown' at: start + 3 ]
]

{ #category : 'reading' }
WebPLosslessDecoder >> readSubImageOfWidth: aWidth height: aHeight [
	"The parameters of a transform are the pixels of a small image."

	^ (WebPEntropyCodedImage on: reader width: aWidth height: aHeight)
		  readSubImageCodes;
		  allPixels
]

{ #category : 'private' }
WebPLosslessDecoder >> readTransforms [
	"RFC 9649, section 4. The transform that packs pixels makes the rows shorter for those that come after it."

	| transforms currentWidth |
	transforms := OrderedCollection new.
	currentWidth := width.
	[ reader flag ] whileTrue: [
		| transform |
		transform := (WebPTransform classForType: (reader bits: 2)) new.
		(transforms anySatisfy: [ :each | each class = transform class ]) ifTrue: [
			reader signal: 'The same transform is used twice' ].
		transform
			width: currentWidth height: height;
			readFrom: self.
		currentWidth := transform storedWidth.
		transforms add: transform ].
	^ transforms
]

{ #category : 'accessing' }
WebPLosslessDecoder >> reader [
	^ reader
]

{ #category : 'initialization' }
WebPLosslessDecoder >> setReader: aBitReader width: aWidth height: aHeight [
	reader := aBitReader.
	width := aWidth.
	height := aHeight.
	hasAlpha := true
]

{ #category : 'accessing' }
WebPLosslessDecoder >> width [
	^ width
]
