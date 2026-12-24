"
I test how the container of a file is read, whole or broken.
"
Class {
	#name : 'WebPContainerTest',
	#superclass : 'TestCase',
	#category : 'WebP-Tests-Container',
	#package : 'WebP-Tests',
	#tag : 'Container'
}

{ #category : 'helpers' }
WebPContainerTest >> animationWithFrames: aCollection [
	^ WebPTestFiles fileWithChunks: {
			  (WebPTestFiles extendedHeaderWithFlags: 2 extent: 40 @ 30).
			  (WebPTestFiles animationHeaderWithLoops: 3) } , aCollection
]

{ #category : 'helpers' }
WebPContainerTest >> cutEnds [
	"What can be left of a chunk: a part of its header, or a part of its data."

	^ {
		  'EXI' asByteArray.
		  ('EXIF' asByteArray , #[ 50 0 0 0 1 2 3 4 ]) }
]

{ #category : 'helpers' }
WebPContainerTest >> file: aByteArray withEnd: anotherByteArray [
	"Add bytes that the size in the header of the file counts."

	^ (aByteArray first: 4) , (WebPTestFiles uint32: aByteArray size + anotherByteArray size - 8) , (aByteArray allButFirst: 8)
	  , anotherByteArray
]

{ #category : 'helpers' }
WebPContainerTest >> frameAt: aPoint [
	^ WebPTestFiles
		  frameAt: aPoint
		  extent: 19 @ 17
		  duration: 120
		  flags: 0
		  chunks: { (WebPTestFiles imageChunkOf: WebPTestFiles lossless) }
]

{ #category : 'helpers' }
WebPContainerTest >> should: aByteArray failAt: anInteger [
	"The bytes are refused, and the error says where."

	[ WebPImage fromBytes: aByteArray ]
		on: WebPError
		do: [ :error |
			self assert: error position equals: anInteger.
			self assert: (error messageText includesSubstring: 'byte ' , anInteger asString).
			^ self ].
	self fail: 'The file was accepted'
]

{ #category : 'tests - animation' }
WebPContainerTest >> testAnimation [
	| image frame |
	image := WebPImage fromBytes: (self animationWithFrames: {
				          (self frameAt: 0 @ 0).
				          (WebPTestFiles
					           frameAt: 4 @ 6
					           extent: 19 @ 17
					           duration: 70
					           flags: 3
					           chunks: { (WebPTestFiles imageChunkOf: WebPTestFiles lossless) }) }).
	self assert: image isAnimated.
	self assert: image loopCount equals: 3.
	self assert: image duration equals: 190.
	self assert: image backgroundColor asNontranslucentColor equals: Color red.
	self assert: image frames size equals: 2.
	self assert: image frames first blends.
	self deny: image frames first disposesToBackground.
	frame := image frames last.
	self assert: frame offset equals: 4 @ 6.
	self assert: frame extent equals: 19 @ 17.
	self assert: frame duration equals: 70.
	self deny: frame blends.
	self assert: frame disposesToBackground
]

{ #category : 'tests - animation' }
WebPContainerTest >> testAnimationNeedsFrames [
	self should: (self animationWithFrames: #(  )) failAt: 30
]

{ #category : 'tests - animation' }
WebPContainerTest >> testAnimationNeedsItsParameters [
	self
		should: (WebPTestFiles fileWithChunks: {
					 (WebPTestFiles extendedHeaderWithFlags: 2 extent: 40 @ 30).
					 (self frameAt: 0 @ 0) })
		failAt: 12
]

{ #category : 'tests - simple form' }
WebPContainerTest >> testBytesAfterTheEndAreIgnored [
	self
		assert: (WebPImage fromBytes: WebPTestFiles lossless , #[ 1 2 3 ]) extent
		equals: 19 @ 17
]

{ #category : 'tests - extended form' }
WebPContainerTest >> testCanvasMustBeTheImage [
	self
		should: (WebPTestFiles fileWithChunks: {
					 (WebPTestFiles extendedHeaderWithFlags: 0 extent: 20 @ 17).
					 (WebPTestFiles imageChunkOf: WebPTestFiles lossless) })
		failAt: 30
]

{ #category : 'tests - simple form' }
WebPContainerTest >> testChunkKnowsItsPlace [
	| file chunk |
	file := WebPTestFiles lossless.
	chunk := (WebPImage fromBytes: file) chunks first.
	self assert: chunk offset equals: 12.
	self assert: chunk data equals: (file copyFrom: 21 to: 20 + chunk size)
]

{ #category : 'tests - broken files' }
WebPContainerTest >> testChunkLongerThanTheFile [
	| file |
	file := WebPTestFiles lossless copy.
	file at: 18 put: 1.
	self should: file failAt: 12
]

{ #category : 'tests - broken files' }
WebPContainerTest >> testCutChunkAfterAStillImage [
	"The size in the header of the file is right, but the last chunk is not complete. dwebp shows the image."

	{
		WebPTestFiles lossless.
		WebPTestFiles lossy.
		WebPTestFiles compressedAlpha } do: [ :file |
			self cutEnds do: [ :end |
					| image whole |
					whole := WebPImage fromBytes: file.
					image := WebPImage fromBytes: (self file: file withEnd: end).
					self assert: image chunks size equals: whole chunks size.
					self assert: image exif isNil.
					self assert: image asForm bits equals: whole asForm bits ] ]
]

{ #category : 'tests - broken files' }
WebPContainerTest >> testCutChunkInAnAnimation [
	"The last chunk can be a frame. The decoder of animations of libwebp refuses these files too."

	self cutEnds do: [ :end | self should: (self file: WebPTestFiles animation withEnd: end) failAt: WebPTestFiles animation size ]
]

{ #category : 'tests - broken files' }
WebPContainerTest >> testCutFrameAfterAStrayImage [
	"An image chunk that is in no frame does not make a still image of an animation. Without the end, a frame would be missing."

	| file whole last |
	file := self animationWithFrames: {
			        (WebPTestFiles imageChunkOf: WebPTestFiles lossless).
			        (self frameAt: 0 @ 0) }.
	self assert: (WebPImage fromBytes: file) frames size equals: 1.
	whole := WebPTestFiles chunks: { (self frameAt: 2 @ 2) }.
	self assert: (WebPImage fromBytes: (self file: file withEnd: whole)) frames size equals: 2.
	{ 3. 20. (whole size - 2) } do: [ :size |
		last := whole first: size.
		self should: (self file: file withEnd: last) failAt: file size ]
]

{ #category : 'tests - broken files' }
WebPContainerTest >> testEveryCutIsRefused [
	"No beginning of a file is taken for a file."

	{ WebPTestFiles lossless. WebPTestFiles compressedAlpha } do: [ :file |
		0 to: file size - 1 do: [ :size |
			self should: [ WebPImage fromBytes: (file first: size) ] raise: WebPTruncatedError ] ]
]

{ #category : 'tests - extended form' }
WebPContainerTest >> testExtendedWithAlpha [
	| image |
	image := WebPImage fromBytes: WebPTestFiles compressedAlpha.
	self assert: image extent equals: 33 @ 18.
	self assert: image hasAlpha.
	self
		assert: (image chunks collect: [ :each | each fourCC ])
		equals: #( 'VP8X' 'ALPH' 'VP8 ' ).
	self assert: image frames first alphaChunk fourCC equals: 'ALPH'
]

{ #category : 'tests - size' }
WebPContainerTest >> testExtentNeedsThirtyBytes [
	{ WebPTestFiles lossless. WebPTestFiles lossy. WebPTestFiles compressedAlpha } do: [ :file |
		self
			assert: (WebPImage extentOfStream: (file first: 30) readStream)
			equals: (WebPImage fromBytes: file) extent.
		self
			should: [ WebPImage extentOfStream: (file first: 20) readStream ]
			raise: WebPTruncatedError ]
]

{ #category : 'tests - size' }
WebPContainerTest >> testExtentOfFile [
	| file |
	file := FileSystem memory root / 'image.webp'.
	file binaryWriteStreamDo: [ :stream | stream nextPutAll: WebPTestFiles lossy ].
	self assert: (WebPImage extentOfFileNamed: file) equals: 33 @ 18.
	self assert: (WebPImage fromFileNamed: file) extent equals: 33 @ 18
]

{ #category : 'tests - animation' }
WebPContainerTest >> testFrameMustBeInsideTheCanvas [
	self should: (self animationWithFrames: { (self frameAt: 22 @ 0) }) failAt: 52
]

{ #category : 'tests - animation' }
WebPContainerTest >> testFrameMustHaveTheSizeOfItsImage [
	self
		should: (self animationWithFrames: {
					 (WebPTestFiles
						  frameAt: 0 @ 0
						  extent: 18 @ 17
						  duration: 1
						  flags: 0
						  chunks: { (WebPTestFiles imageChunkOf: WebPTestFiles lossless) }) })
		failAt: 58
]

{ #category : 'tests - extended form' }
WebPContainerTest >> testMetadata [
	| image |
	image := WebPImage fromBytes: (WebPTestFiles fileWithChunks: {
				          (WebPTestFiles extendedHeaderWithFlags: 16r2C extent: 19 @ 17).
				          ('ICCP' -> #[ 1 2 3 ]).
				          ('ABCD' -> #[ 9 ]).
				          (WebPTestFiles imageChunkOf: WebPTestFiles lossless).
				          ('EXIF' -> #[ 4 5 ]).
				          ('XMP ' -> 'x' asByteArray) }).
	self assert: image iccProfile equals: #[ 1 2 3 ].
	self assert: image exif equals: #[ 4 5 ].
	self assert: image xmp equals: #[ 120 ].
	self
		assert: (image chunks collect: [ :each | each fourCC ])
		equals: #( 'VP8X' 'ICCP' 'ABCD' 'VP8L' 'EXIF' 'XMP ' ).
	self assert: (image asForm pixelValueAt: 3 @ 1) equals: (WebPTestFiles losslessPixelAt: 3 @ 1)
]

{ #category : 'tests - broken files' }
WebPContainerTest >> testNoImage [
	self
		should: (WebPTestFiles fileWithChunks: {
					 (WebPTestFiles extendedHeaderWithFlags: 0 extent: 20 @ 17).
					 ('EXIF' -> #[ 1 2 ]) })
		failAt: 12
]

{ #category : 'tests - extended form' }
WebPContainerTest >> testNoMetadata [
	| image |
	image := WebPImage fromBytes: WebPTestFiles lossless.
	self assert: image iccProfile isNil.
	self assert: image exif isNil.
	self assert: image xmp isNil
]

{ #category : 'tests - broken files' }
WebPContainerTest >> testNoWebP [
	self should: #[  ] failAt: 0.
	self should: 'GIF89a and more bytes' asByteArray failAt: 0.
	self should: 'RIFF....WAVE' asByteArray failAt: 8
]

{ #category : 'tests - simple form' }
WebPContainerTest >> testSimpleLossless [
	| image |
	image := WebPImage fromBytes: WebPTestFiles lossless.
	self assert: image extent equals: 19 @ 17.
	self assert: image isLossless.
	self assert: image hasAlpha.
	self deny: image isAnimated.
	self assert: (image chunks collect: [ :each | each fourCC ]) equals: #( 'VP8L' ).
	self assert: image frames size equals: 1
]

{ #category : 'tests - simple form' }
WebPContainerTest >> testSimpleLossy [
	| image |
	image := WebPImage fromBytes: WebPTestFiles lossy.
	self assert: image extent equals: 33 @ 18.
	self deny: image isLossless.
	self deny: image hasAlpha
]

{ #category : 'tests - size' }
WebPContainerTest >> testTooManyPixels [
	| image |
	image := WebPImage fromBytes: WebPTestFiles lossless.
	image maximumPixels: 19 * 17 - 1.
	self should: [ image asForm ] raise: WebPTooLargeError.
	image maximumPixels: 19 * 17.
	self assert: image asForm extent equals: 19 @ 17
]

{ #category : 'tests - broken files' }
WebPContainerTest >> testUnknownFirstChunk [
	self should: (WebPTestFiles fileWithChunks: { ('ABCD' -> #[ 1 2 ]) }) failAt: 12
]
