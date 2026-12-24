"
I write WebP files: a still picture, or an animation. Without any other wish nothing is lost.

	WebPWriter write: (Form extent: 4 @ 3 depth: 32) fillWhite toFileNamed: 'picture.webp'

A photo is much smaller when it may lose what the eye hardly sees. A quality from 0 to 100 says how much. The transparency is never changed.

	WebPWriter write: (Form extent: 4 @ 3 depth: 32) fillWhite quality: 75 toFileNamed: 'photo.webp'

I can also look for the best quality that fits in a number of bytes.

	WebPWriter new
		targetSize: 2000;
		form: (Form extent: 4 @ 3 depth: 32) fillWhite;
		writeToFileNamed: 'photo.webp'

Each form of an animation is the whole picture. I only write the part that changes. With a quality, each part is lossy or lossless, whichever is smaller.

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
		'xmp',
		'quality',
		'targetSize',
		'picture'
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

{ #category : 'writing' }
WebPWriter class >> bytesOf: aForm quality: aNumber [
	"The bytes of a lossy file with this picture. See quality:."

	^ self new
		  quality: aNumber;
		  form: aForm;
		  contents
]

{ #category : 'constants' }
WebPWriter class >> longestDuration [
	"RFC 9649, section 2.7.1.1: 24 bits."

	^ 16r1000000 - 1
]

{ #category : 'constants' }
WebPWriter class >> longestLossySide [
	"RFC 6386, section 9.1: 14 bits for each side, which hold the side itself. The lossless format writes one less than the side."

	^ 16383
]

{ #category : 'constants' }
WebPWriter class >> longestSide [
	"RFC 9649, section 3.4: 14 bits for each side of an image."

	^ 16384
]

{ #category : 'writing' }
WebPWriter class >> write: aForm quality: aNumber toFileNamed: aFileReferenceOrString [
	"Write a lossy file. See quality:."

	self new
		quality: aNumber;
		form: aForm;
		writeToFileNamed: aFileReferenceOrString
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

	| raster difference |
	self checkDuration: milliseconds.
	(extent isNil or: [ extent = aForm extent ]) ifFalse: [
		WebPError signal: 'The pictures of an animation must have the same size' at: 0 ].
	targetSize ifNotNil: [ WebPError signal: 'Only a still picture can have a target size' at: 0 ].
	raster := self rasterOf: aForm.
	extent := aForm extent.
	canvas
		ifNil: [ self addFrameAt: (0 @ 0 extent: extent) duration: milliseconds raster: raster blended: nil ]
		ifNotNil: [
			difference := WebPFrameDifference from: canvas to: raster.
			self
				addFrameAt: difference rectangle
				duration: milliseconds
				raster: difference changedPart
				blended: (difference canBlend ifTrue: [ difference blendedPart ]) ].
	canvas := raster
]

{ #category : 'private - pictures' }
WebPWriter >> addFrameAt: aRectangle duration: milliseconds raster: aRaster blended: anotherRaster [
	"The first raster replaces what is there, and the second one, when there is one, is blended with it. Keep the smallest way to write one of them. The transparent pixels of the second one stand for what did not change. Nobody gave them a colour, so there is none to keep."

	| chunks isBlended |
	chunks := self smallestChunksOf: aRaster keepsTransparentColors: keepsTransparentColors.
	isBlended := false.
	anotherRaster ifNotNil: [
		| others |
		others := self smallestChunksOf: anotherRaster keepsTransparentColors: false.
		(self sizeOf: others) < (self sizeOf: chunks) ifTrue: [
			isBlended := true.
			chunks := others ] ].
	hasAlpha := hasAlpha or: [ (isBlended ifTrue: [ anotherRaster ] ifFalse: [ aRaster ]) hasAlpha ].
	frames add: (self
			 frameAt: aRectangle
			 duration: milliseconds asInteger
			 blended: isBlended
			 chunks: chunks)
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
WebPWriter >> checkDuration: milliseconds [

	(milliseconds between: 0 and: self class longestDuration) ifFalse: [
		WebPError signal: ('A frame cannot stay {1} milliseconds' format: { milliseconds }) at: 0 ]
]

{ #category : 'private - pictures' }
WebPWriter >> checkLossySize [

	(extent x max: extent y) > self class longestLossySide ifTrue: [
		WebPTooLargeError signal: 'A lossy picture must have from 1 to 16383 pixels on each side' at: 0 ]
]

{ #category : 'private - chunks' }
WebPWriter >> chunks [
	"All the chunks of the file. Each one is an association from its name to its bytes."

	frames ifNotEmpty: [ ^ self chunksAround: { self animationHeader } , frames ].
	picture ifNotNil: [
		^ self chunksAround: (picture chunksBesides: (self sizeOfFileWith: (self chunksAround: picture emptyChunks))) ].
	image ifNil: [ WebPError signal: 'There is no picture to write' at: 0 ].
	^ self chunksAround: image
]

{ #category : 'private - chunks' }
WebPWriter >> chunksAround: aCollection [
	"RFC 9649, section 2.5: a file with one chunk for its image needs nothing else. Section 2.7: everything more needs the chunk VP8X before it, and the chunks have an order."

	| chunks |
	(aCollection size = 1 and: [ { iccProfile. exif. xmp } allSatisfy: [ :each | each isNil ] ]) ifTrue: [ ^ aCollection ].
	chunks := OrderedCollection with: self extendedHeader.
	iccProfile ifNotNil: [ chunks add: 'ICCP' -> iccProfile ].
	chunks addAll: aCollection.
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
	hasAlpha := hasAlpha or: [ raster hasAlpha ].
	picture := nil.
	targetSize ifNotNil: [
		self checkLossySize.
		picture := self lossyPictureOf: raster keepsTransparentColors: keepsTransparentColors.
		picture targetSize: targetSize.
		^ self ].
	image := quality
		         ifNil: [ self losslessChunksOf: raster ]
		         ifNotNil: [ self lossyChunksOf: raster keepsTransparentColors: keepsTransparentColors ]
]

{ #category : 'private - chunks' }
WebPWriter >> frameAt: aRectangle duration: milliseconds blended: isBlended chunks: aCollection [
	"RFC 9649, section 2.7.1.1, figure 9. The place is written as its half. Nothing is cleared after a frame."

	^ 'ANMF' -> (ByteArray streamContents: [ :stream |
		   stream
			   nextPutAll: (self uint: aRectangle left // 2 size: 3);
			   nextPutAll: (self uint: aRectangle top // 2 size: 3);
			   nextPutAll: (self uint: aRectangle width - 1 size: 3);
			   nextPutAll: (self uint: aRectangle height - 1 size: 3);
			   nextPutAll: (self uint: milliseconds size: 3);
			   nextPut: (isBlended ifTrue: [ 0 ] ifFalse: [ 2 ]).
		   aCollection do: [ :each | self write: each on: stream ] ])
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
WebPWriter >> losslessChunksOf: aRaster [

	^ { ('VP8L' -> (WebPLosslessEncoder on: aRaster) contents) }
]

{ #category : 'private - pictures' }
WebPWriter >> lossyChunksOf: aRaster keepsTransparentColors: aBoolean [

	self checkLossySize.
	^ (self lossyPictureOf: aRaster keepsTransparentColors: aBoolean) chunksOfQuality: quality
]

{ #category : 'private - pictures' }
WebPWriter >> lossyPictureOf: aRaster keepsTransparentColors: aBoolean [

	^ WebPLossyPicture on: ((aBoolean or: [ aRaster hasAlpha not ])
			   ifTrue: [ aRaster ]
			   ifFalse: [ aRaster withTransparentPixelsFilled ])
]

{ #category : 'accessing' }
WebPWriter >> quality: aNumber [
	"Write the pictures that come after with a loss. The number goes from 0, for a small file, to 100, for a good picture. It means about what it means for cwebp, where 75 is usual. With nil, which is what a new writer has, nothing is lost."

	(aNumber isNil or: [ aNumber between: 0 and: 100 ]) ifFalse: [
		WebPError signal: 'A quality goes from 0 to 100' at: 0 ].
	quality := aNumber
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
WebPWriter >> sizeOf: aCollection [
	"The bytes that the chunks take."

	^ aCollection sum: [ :each | 8 + (each value size roundUpTo: 2) ]
]

{ #category : 'private - chunks' }
WebPWriter >> sizeOfFileWith: aCollection [
	"RFC 9649, section 2.4: twelve bytes come before the chunks."

	^ 12 + (self sizeOf: aCollection)
]

{ #category : 'private - pictures' }
WebPWriter >> smallestChunksOf: aRaster keepsTransparentColors: aBoolean [
	"A frame can be lossless although a quality was given: a part with few colours is often smaller this way."

	| lossless lossy |
	lossless := self losslessChunksOf: aRaster.
	quality ifNil: [ ^ lossless ].
	lossy := self lossyChunksOf: aRaster keepsTransparentColors: aBoolean.
	^ (self sizeOf: lossy) < (self sizeOf: lossless) ifTrue: [ lossy ] ifFalse: [ lossless ]
]

{ #category : 'accessing' }
WebPWriter >> targetSize: anInteger [
	"Write the still picture that comes after with a loss, in the best quality whose file has at most so many bytes, with its metadata. There is no need to give a quality. When even the lowest quality needs more bytes, writing the file signals an error that tells how many. With nil, which is what a new writer has, there is no such size, and quality: decides."

	targetSize := anInteger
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
		nextPutAll: (self uint: (self sizeOfFileWith: chunks) - 8 size: 4);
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
