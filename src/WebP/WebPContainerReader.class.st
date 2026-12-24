"
I read the container of a WebP file, which is RIFF with a few rules of its own (RFC 9649, section 2), and answer a WebPImage. I decode no pixel.

I trust nothing: each size is compared with the bytes that are there before it is used. I skip the chunks that I do not know, as the RFC asks, and they stay in the list of the chunks of the image.

	(WebPContainerReader on: (FileSystem workingDirectory / 'photo.webp') binaryReadStream upToEnd) read
"
Class {
	#name : 'WebPContainerReader',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'stop',
		'chunks',
		'image'
	],
	#category : 'WebP-Container',
	#package : 'WebP',
	#tag : 'Container'
}

{ #category : 'instance creation' }
WebPContainerReader class >> on: aByteArray [
	^ self new
		  setBytes: aByteArray;
		  yourself
]

{ #category : 'private - reading' }
WebPContainerReader >> animationFrameIn: aChunk [
	"RFC 9649, section 2.7.1.1, figure 9."

	| start flags extent frame |
	start := aChunk start.
	aChunk size < 16 ifTrue: [ self signal: 'The ANMF chunk is too small' at: aChunk offset + 4 ].
	flags := bytes at: start + 15.
	frame := self frameWithChunks: (self chunksFrom: start + 16 to: aChunk stop) in: aChunk.
	extent := (self uint24At: start + 6) + 1 @ ((self uint24At: start + 9) + 1).
	extent = frame extent ifFalse: [
		self
			signal: ('The frame announces {1}, but its image is {2}' format: { extent. frame extent })
			at: start + 5 ].
	frame
		offset: (self uint24At: start) * 2 @ ((self uint24At: start + 3) * 2);
		duration: (self uint24At: start + 12);
		blends: (flags noMask: 2r10);
		disposesToBackground: (flags anyMask: 2r01).
	(frame corner <= image extent) ifFalse: [
		self signal: 'The frame goes past the canvas' at: start - 1 ].
	^ frame
]

{ #category : 'private - chunks' }
WebPContainerReader >> announcesAnimation: aChunk [
	"RFC 9649, section 2.7, figure 7: a flag of the chunk VP8X."

	^ (aChunk isNamed: 'VP8X') and: [ (bytes at: aChunk start) anyMask: 16r02 ]
]

{ #category : 'private - reading' }
WebPContainerReader >> canvasExtentOf: aChunk [
	"RFC 9649, section 2.7, figure 7."

	| extent |
	aChunk size < 10 ifTrue: [ self signal: 'The VP8X chunk is too small' at: aChunk offset + 4 ].
	self require: aChunk start + 9.
	extent := (self uint24At: aChunk start + 4) + 1 @ ((self uint24At: aChunk start + 7) + 1).
	extent x * extent y > 16rFFFFFFFF ifTrue: [
		self signal: 'The canvas is larger than the format allows' at: aChunk start + 3 ].
	^ extent
]

{ #category : 'private - chunks' }
WebPContainerReader >> chunkAt: anIndex [
	self require: anIndex + 7.
	^ WebPChunk
		  on: bytes
		  fourCC: (self nameAt: anIndex)
		  offset: anIndex - 1
		  size: (bytes uint32AtOffset: anIndex + 3)
]

{ #category : 'private - chunks' }
WebPContainerReader >> chunksFrom: start to: end [
	"RFC 9649, section 2.3. A payload of odd size is followed by one byte of padding. Some files lack it at their end, and libwebp reads them, so it is no error here."

	^ self chunksFrom: start to: end until: [ :index :found | false ]
]

{ #category : 'private - chunks' }
WebPContainerReader >> chunksFrom: start to: end until: aBlock [
	"The block takes the index of the next chunk and the chunks before it, and answers whether to stop there."

	| index found |
	index := start.
	found := OrderedCollection new.
	[ index > end or: [ aBlock value: index value: found ] ] whileFalse: [
			| chunk |
			index + 7 > end ifTrue: [ self signalTruncated: 'The header of a chunk is not complete' at: index - 1 ].
			chunk := self chunkAt: index.
			chunk stop > end ifTrue: [
					self
						signalTruncated: ('The chunk {1} announces {2} bytes, but {3} are left' format: {
									 chunk fourCC printString.
									 chunk size.
									 (end - chunk start + 1) })
						at: index - 1 ].
			found add: chunk.
			index := chunk stop + 1 + (chunk size bitAnd: 1) ].
	^ found asArray
]

{ #category : 'private - chunks' }
WebPContainerReader >> chunksOfFile [
	"A still image needs nothing that comes after it. So a chunk that is not complete there is left out with all that follows it, as dwebp does. An animation needs all its frames, and an image chunk that is in none of them says nothing."

	^ self
		  chunksFrom: 13
		  to: stop
		  until: [ :index :found |
			  (self isCutAt: index) and: [
				  (found anySatisfy: [ :each | self isImageChunk: each ]) and: [ (self announcesAnimation: found first) not ] ] ]
]

{ #category : 'private - bytes' }
WebPContainerReader >> colorAt: anIndex [
	"The bytes are blue, green, red and alpha (RFC 9649, section 2.7.1.1, figure 8)."

	^ (Color
		   r: (bytes at: anIndex + 2)
		   g: (bytes at: anIndex + 1)
		   b: (bytes at: anIndex)
		   range: 255) alpha: (bytes at: anIndex + 3) / 255.0
]

{ #category : 'private - reading' }
WebPContainerReader >> frameWithChunks: aCollection in: aChunk [
	"The first image is the one that counts. The transparency of a lossy image comes before it (RFC 9649, section 2.7.1.2)."

	| imageChunk |
	imageChunk := aCollection
		              detect: [ :each | self isImageChunk: each ]
		              ifNone: [ self signal: 'There is no image in the chunk' at: aChunk offset ].
	^ WebPFrame new
		  chunks: aCollection;
		  imageChunk: imageChunk;
		  alphaChunk: (aCollection
				   detect: [ :each | (each isNamed: 'ALPH') and: [ each offset < imageChunk offset ] ]
				   ifNone: [ nil ]);
		  readExtent;
		  yourself
]

{ #category : 'private - chunks' }
WebPContainerReader >> isCutAt: anIndex [
	"Whether the chunk goes past the end that the header of the file announces."

	^ anIndex + 7 > stop or: [ (self chunkAt: anIndex) stop > stop ]
]

{ #category : 'private - chunks' }
WebPContainerReader >> isImageChunk: aChunk [
	^ (aChunk isNamed: 'VP8L') or: [ aChunk isNamed: 'VP8 ' ]
]

{ #category : 'private - bytes' }
WebPContainerReader >> nameAt: anIndex [
	self require: anIndex + 3.
	^ (bytes copyFrom: anIndex to: anIndex + 3) asString
]

{ #category : 'reading' }
WebPContainerReader >> read [
	"RFC 9649, section 2.4: the header of the file. Section 2.5: the simple form, whose first chunk is the image. Section 2.7: the extended form, whose first chunk is VP8X."

	self readSignature.
	self readFileSize.
	image := WebPImage new.
	chunks := self chunksOfFile.
	chunks ifEmpty: [ self signal: 'The file has no chunk' at: 12 ].
	image chunks: chunks.
	(chunks first isNamed: 'VP8X')
		ifTrue: [ self readExtended ]
		ifFalse: [ self readSimple ].
	^ image
]

{ #category : 'private - reading' }
WebPContainerReader >> readAnimation [
	"RFC 9649, section 2.7.1.1. The global parameters come before the first frame."

	| parameters |
	parameters := chunks
		              detect: [ :each | each isNamed: 'ANIM' ]
		              ifNone: [ self signal: 'The animation has no ANIM chunk' at: chunks first offset ].
	parameters size < 6 ifTrue: [
		self signal: 'The ANIM chunk is too small' at: parameters offset + 4 ].
	image
		backgroundColor: (self colorAt: parameters start);
		loopCount: (self uint16At: parameters start + 4);
		frames: (chunks
				 select: [ :each | each isNamed: 'ANMF' ]
				 thenCollect: [ :each | self animationFrameIn: each ]).
	image frames ifEmpty: [ self signal: 'The animation has no frame' at: parameters offset ].
	image frames first imageChunk offset < parameters offset ifTrue: [
		self signal: 'The ANIM chunk comes after the first frame' at: parameters offset ]
]

{ #category : 'private - reading' }
WebPContainerReader >> readExtended [
	"RFC 9649, section 2.7."

	| header flags |
	header := chunks first.
	image extent: (self canvasExtentOf: header).
	flags := bytes at: header start.
	image
		hasAlpha: (flags anyMask: 16r10);
		isAnimated: (flags anyMask: 16r02).
	image isAnimated
		ifTrue: [ self readAnimation ]
		ifFalse: [ self readStill ]
]

{ #category : 'reading' }
WebPContainerReader >> readExtent [
	"Only the first 30 bytes of the file have to be there."

	| chunk |
	self readSignature.
	chunk := self chunkAt: 13.
	(chunk isNamed: 'VP8X') ifTrue: [ ^ self canvasExtentOf: chunk ].
	^ (WebPFrame new
		   imageChunk: chunk;
		   readExtent;
		   yourself) extent
]

{ #category : 'private - reading' }
WebPContainerReader >> readFileSize [
	"What follows the size that the header gives is not part of the image, and a reader may ignore it."

	| end |
	end := 8 + (bytes uint32AtOffset: 4).
	end < 12 ifTrue: [ self signal: 'The size in the header is too small' at: 4 ].
	end > bytes size ifTrue: [
		self signalTruncated:
			('The header announces {1} bytes, but the file has {2}' format: { end. bytes size }) ].
	stop := end
]

{ #category : 'private - reading' }
WebPContainerReader >> readSignature [
	(self nameAt: 1) = 'RIFF' ifFalse: [
		self signal: 'This is no WebP file, it does not start with RIFF' at: 0 ].
	(self nameAt: 9) = 'WEBP' ifFalse: [
		self signal: 'This is no WebP file, WEBP does not follow the size' at: 8 ]
]

{ #category : 'private - reading' }
WebPContainerReader >> readSimple [
	| frame |
	(self isImageChunk: chunks first) ifFalse: [
		self
			signal: ('The first chunk is {1}, but it must be VP8, VP8L or VP8X' format: { chunks first fourCC printString })
			at: chunks first offset ].
	frame := WebPFrame new
		         chunks: { chunks first };
		         imageChunk: chunks first;
		         readExtent;
		         yourself.
	image
		extent: frame extent;
		hasAlpha: frame hasAlpha;
		frames: { frame }
]

{ #category : 'private - reading' }
WebPContainerReader >> readStill [
	"The size of the canvas must be the size of the image (RFC 9649, section 2.7)."

	| frame |
	frame := self frameWithChunks: chunks in: chunks first.
	frame extent = image extent ifFalse: [
		self
			signal: ('The canvas is {1}, but the image is {2}' format: { image extent. frame extent })
			at: frame imageChunk offset ].
	image frames: { frame }
]

{ #category : 'private - bytes' }
WebPContainerReader >> require: anIndex [
	anIndex > bytes size ifTrue: [
		self signalTruncated: ('The file has only {1} bytes' format: { bytes size }) ]
]

{ #category : 'initialization' }
WebPContainerReader >> setBytes: aByteArray [
	bytes := aByteArray.
	stop := aByteArray size
]

{ #category : 'private - errors' }
WebPContainerReader >> signal: aString at: anOffset [
	WebPError signal: aString at: anOffset
]

{ #category : 'private - errors' }
WebPContainerReader >> signalTruncated: aString [
	self signalTruncated: aString at: bytes size
]

{ #category : 'private - errors' }
WebPContainerReader >> signalTruncated: aString at: anOffset [
	WebPTruncatedError signal: aString at: anOffset
]

{ #category : 'private - bytes' }
WebPContainerReader >> uint16At: anIndex [
	^ (bytes at: anIndex) + ((bytes at: anIndex + 1) bitShift: 8)
]

{ #category : 'private - bytes' }
WebPContainerReader >> uint24At: anIndex [
	^ (self uint16At: anIndex) + ((bytes at: anIndex + 2) bitShift: 16)
]
