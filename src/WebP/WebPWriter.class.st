"
I write WebP files without any loss: a still picture, or an animation.

	WebPWriter write: (Form extent: 4 @ 3 depth: 32) fillWhite toFileNamed: 'picture.webp'

Each form of an animation is the whole picture. I only write the part that changes.

	WebPWriter new
		addForm: (Form extent: 4 @ 3 depth: 32) fillWhite duration: 100;
		addForm: (Form extent: 4 @ 3 depth: 32) fillBlack duration: 100;
		loopCount: 0;
		writeToFileNamed: 'animation.webp'

A pixel with an alpha of 0 is not seen, and its colour becomes black, which makes the file smaller. To have these colours back too, send keepsTransparentColors: true before the first form.

The colour profile, EXIF and XMP are given as bytes.
"
Class {
	#name : 'WebPWriter',
	#superclass : 'Object',
	#instVars : [
		'extent',
		'hasAlpha',
		'image',
		'frames',
		'canvas',
		'loopCount',
		'backgroundColor',
		'keepsTransparentColors',
		'iccProfile',
		'exif',
		'xmp'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'writing' }
WebPWriter class >> bytesOf: aForm [
	"The bytes of a WebP file with this picture."

	^ self new
		  form: aForm;
		  contents
]

{ #category : 'constants' }
WebPWriter class >> longestDuration [
	"RFC 9649, section 2.7.1.1: 24 bits."

	^ 16r1000000 - 1
]

{ #category : 'constants' }
WebPWriter class >> longestSide [
	"RFC 9649, section 3.4: 14 bits for each side of an image."

	^ 16384
]

{ #category : 'writing' }
WebPWriter class >> write: aForm toFileNamed: aFileReferenceOrString [
	self new
		form: aForm;
		writeToFileNamed: aFileReferenceOrString
]

{ #category : 'accessing' }
WebPWriter >> addForm: aForm duration: milliseconds [
	"Add a picture to an animation, and the time that it stays. The form is read at once, so it can be changed afterwards."

	| raster rectangle blended chunk other |
	(milliseconds between: 0 and: self class longestDuration) ifFalse: [
		WebPError signal: ('A frame cannot stay {1} milliseconds' format: { milliseconds }) at: 0 ].
	(extent isNil or: [ extent = aForm extent ]) ifFalse: [
		WebPError signal: 'The pictures of an animation must have the same size' at: 0 ].
	raster := self rasterOf: aForm.
	extent := aForm extent.
	canvas
		ifNil: [
			rectangle := 0 @ 0 extent: extent.
			blended := false.
			chunk := self chunkOf: raster ]
		ifNotNil: [
			| difference |
			difference := WebPFrameDifference from: canvas to: raster.
			rectangle := difference rectangle.
			blended := false.
			chunk := self chunkOf: difference changedPart.
			difference canBlend ifTrue: [
				other := self chunkOf: difference blendedPart.
				other value size < chunk value size ifTrue: [
					blended := true.
					chunk := other ] ] ].
	canvas := raster.
	frames add: (self
			 frameAt: rectangle
			 duration: milliseconds asInteger
			 blended: blended
			 chunk: chunk)
]

{ #category : 'private - chunks' }
WebPWriter >> animationHeader [
	"RFC 9649, section 2.7.1.1, figure 8: the background as blue, green, red and alpha, which is a pixel word with its lowest byte first."

	^ 'ANIM' -> ((self uint: (backgroundColor pixelValueForDepth: 32) size: 4) , (self uint: loopCount size: 2))
]

{ #category : 'accessing' }
WebPWriter >> backgroundColor: aColor [
	"A hint for the programs that show the animation. Most of them do not use it."

	backgroundColor := aColor
]

{ #category : 'private - pictures' }
WebPWriter >> chunkOf: aRaster [
	hasAlpha := hasAlpha or: [ aRaster hasAlpha ].
	^ 'VP8L' -> (WebPLosslessEncoder on: aRaster) contents
]

{ #category : 'private - chunks' }
WebPWriter >> chunks [
	"RFC 9649, section 2.5: a file with one image needs nothing else. Section 2.7: everything more needs the chunk VP8X before it, and the chunks have an order. Each chunk is an association from its name to its bytes."

	| chunks |
	(image isNil and: [ frames isEmpty ]) ifTrue: [
		WebPError signal: 'There is no picture to write' at: 0 ].
	(frames isEmpty and: [ { iccProfile. exif. xmp } allSatisfy: [ :each | each isNil ] ]) ifTrue: [ ^ { image } ].
	chunks := OrderedCollection with: self extendedHeader.
	iccProfile ifNotNil: [ chunks add: 'ICCP' -> iccProfile ].
	frames
		ifEmpty: [ chunks add: image ]
		ifNotEmpty: [
			chunks add: self animationHeader.
			chunks addAll: frames ].
	exif ifNotNil: [ chunks add: 'EXIF' -> exif ].
	xmp ifNotNil: [ chunks add: 'XMP ' -> xmp ].
	^ chunks
]

{ #category : 'writing' }
WebPWriter >> contents [
	"The bytes of the file. RFC 9649, section 2.4: the size counts all that comes after it."

	^ ByteArray streamContents: [ :stream | self writeOn: stream ]
]

{ #category : 'metadata' }
WebPWriter >> exif: aByteArray [
	exif := aByteArray
]

{ #category : 'private - chunks' }
WebPWriter >> extendedHeader [
	"RFC 9649, section 2.7, figure 7."

	| flags |
	flags := 0.
	iccProfile ifNotNil: [ flags := flags + 2r100000 ].
	hasAlpha ifTrue: [ flags := flags + 2r10000 ].
	exif ifNotNil: [ flags := flags + 2r1000 ].
	xmp ifNotNil: [ flags := flags + 2r100 ].
	frames ifNotEmpty: [ flags := flags + 2r10 ].
	^ 'VP8X' -> ((self uint: flags size: 4) , (self uint: extent x - 1 size: 3) , (self uint: extent y - 1 size: 3))
]

{ #category : 'accessing' }
WebPWriter >> form: aForm [
	"The picture of a still image."

	| raster |
	raster := self rasterOf: aForm.
	extent := aForm extent.
	image := self chunkOf: raster
]

{ #category : 'private - chunks' }
WebPWriter >> frameAt: aRectangle duration: milliseconds blended: isBlended chunk: anAssociation [
	"RFC 9649, section 2.7.1.1, figure 9. The place is written as its half. Nothing is cleared after a frame."

	^ 'ANMF' -> (ByteArray streamContents: [ :stream |
		   stream
			   nextPutAll: (self uint: aRectangle left // 2 size: 3);
			   nextPutAll: (self uint: aRectangle top // 2 size: 3);
			   nextPutAll: (self uint: aRectangle width - 1 size: 3);
			   nextPutAll: (self uint: aRectangle height - 1 size: 3);
			   nextPutAll: (self uint: milliseconds size: 3);
			   nextPut: (isBlended ifTrue: [ 0 ] ifFalse: [ 2 ]).
		   self write: anAssociation on: stream ])
]

{ #category : 'metadata' }
WebPWriter >> iccProfile: aByteArray [
	iccProfile := aByteArray
]

{ #category : 'initialization' }
WebPWriter >> initialize [
	super initialize.
	hasAlpha := false.
	keepsTransparentColors := false.
	loopCount := 0.
	backgroundColor := Color transparent.
	frames := OrderedCollection new
]

{ #category : 'accessing' }
WebPWriter >> keepsTransparentColors: aBoolean [
	"Whether the colours of pixels with an alpha of 0 are written. This is for the pictures that come after."

	keepsTransparentColors := aBoolean
]

{ #category : 'accessing' }
WebPWriter >> loopCount: anInteger [
	"How often an animation is played. 0 is for ever."

	(anInteger between: 0 and: 65535) ifFalse: [
		WebPError signal: 'An animation has at most 65535 loops' at: 0 ].
	loopCount := anInteger
]

{ #category : 'private - pictures' }
WebPWriter >> rasterOf: aForm [
	| raster |
	((aForm width between: 1 and: self class longestSide) and: [
		 aForm height between: 1 and: self class longestSide ]) ifFalse: [
		WebPTooLargeError signal: 'A picture must have from 1 to 16384 pixels on each side' at: 0 ].
	raster := WebPRaster fromForm: aForm.
	keepsTransparentColors ifFalse: [ raster clearTransparentPixels ].
	^ raster
]

{ #category : 'private - chunks' }
WebPWriter >> uint: anInteger size: aCount [
	"The bytes of a number, the lowest first."

	^ (1 to: aCount) collect: [ :index | (anInteger bitShift: (1 - index) * 8) bitAnd: 255 ] as: ByteArray
]

{ #category : 'private - chunks' }
WebPWriter >> write: anAssociation on: aStream [
	"RFC 9649, section 2.3: the name, the size and the bytes, with a zero to make them even."

	aStream
		nextPutAll: anAssociation key asByteArray;
		nextPutAll: (self uint: anAssociation value size size: 4);
		nextPutAll: anAssociation value.
	anAssociation value size odd ifTrue: [ aStream nextPut: 0 ]
]

{ #category : 'writing' }
WebPWriter >> writeOn: aStream [
	"Write the file on a binary stream."

	| chunks |
	chunks := self chunks.
	aStream
		nextPutAll: 'RIFF' asByteArray;
		nextPutAll: (self uint: (chunks sum: [ :each | 8 + (each value size roundUpTo: 2) ]) + 4 size: 4);
		nextPutAll: 'WEBP' asByteArray.
	chunks do: [ :each | self write: each on: aStream ]
]

{ #category : 'writing' }
WebPWriter >> writeToFileNamed: aFileReferenceOrString [
	"The bytes are made first, so an error leaves no broken file."

	| bytes |
	bytes := self contents.
	aFileReferenceOrString asFileReference
		ensureDelete;
		binaryWriteStreamDo: [ :stream | stream nextPutAll: bytes ]
]

{ #category : 'metadata' }
WebPWriter >> xmp: aByteArray [
	xmp := aByteArray
]
