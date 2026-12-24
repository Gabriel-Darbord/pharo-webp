"
I am a WebP file that was read, but whose pixels are not decoded yet. So my size, my chunks and my frames cost nothing.

	| image |
	image := WebPImage fromFileNamed: 'photo.webp'.
	image extent.
	image asForm

An animated file has several frames, and a player composes them:

	(WebPImage fromFileNamed: 'animation.webp') player
		do: [ :form :milliseconds | form ]

The colour profile, EXIF and XMP are given as bytes, or nil when the file has none:

	(WebPImage fromFileNamed: 'photo.webp') iccProfile

To know only the size of an image, its first 30 bytes are enough:

	WebPImage extentOfFileNamed: 'photo.webp'
"
Class {
	#name : 'WebPImage',
	#superclass : 'Object',
	#instVars : [
		'width',
		'height',
		'hasAlpha',
		'isAnimated',
		'chunks',
		'frames',
		'loopCount',
		'backgroundColor',
		'maximumPixels'
	],
	#category : 'WebP-Core',
	#package : 'WebP',
	#tag : 'Core'
}

{ #category : 'settings' }
WebPImage class >> defaultMaximumCanvasPixels [
	"The canvas of an animation is there as a whole from the first frame on, and a file of a few bytes can ask for four thousand million pixels. So its limit is lower: 8192 by 8192."

	^ 8192 * 8192
]

{ #category : 'settings' }
WebPImage class >> defaultMaximumPixels [
	"The largest still image that the format can hold, 16384 by 16384. Its memory grows with the pixels that are decoded, so there is no need for a lower limit."

	^ 16384 * 16384
]

{ #category : 'size' }
WebPImage class >> extentOfFileNamed: aFileOrString [
	"Read 30 bytes of the file and decode nothing."

	^ aFileOrString asFileReference binaryReadStreamDo: [ :stream | self extentOfStream: stream ]
]

{ #category : 'size' }
WebPImage class >> extentOfStream: aBinaryStream [
	"Read 30 bytes of the stream and decode nothing."

	^ (WebPContainerReader on: (aBinaryStream next: 30) asByteArray) readExtent
]

{ #category : 'instance creation' }
WebPImage class >> fromBytes: aByteArray [
	"Signal a WebPError when the bytes are no WebP file, or a broken one."

	^ (WebPContainerReader on: aByteArray) read
]

{ #category : 'instance creation' }
WebPImage class >> fromFileNamed: aFileOrString [
	^ aFileOrString asFileReference binaryReadStreamDo: [ :stream | self fromStream: stream ]
]

{ #category : 'instance creation' }
WebPImage class >> fromStream: aBinaryStream [
	"The stream is read to its end."

	^ self fromBytes: aBinaryStream upToEnd asByteArray
]

{ #category : 'converting' }
WebPImage >> asForm [
	"A Form of 32 bits. It holds the first picture of an animation. The colours are not multiplied by the alpha, as in the forms that PNGReadWriter answers. Form blend, which is rule 24 of BitBlt, draws such a form. The rule 34 needs the other one, asPremultipliedForm."

	isAnimated ifFalse: [ ^ frames first asForm ].
	^ self player next
]

{ #category : 'converting' }
WebPImage >> asPremultipliedForm [
	"The same picture as asForm, but each colour is multiplied by the alpha of its pixel. Form blendAlpha, which is rule 34 of BitBlt, wants its forms like this."

	^ self asForm
		  preMultiplyAlpha;
		  yourself
]

{ #category : 'accessing' }
WebPImage >> backgroundColor [
	"The colour that the file proposes for the canvas of an animation. It is a hint, and WebPPlayer uses a transparent canvas, as libwebp does."

	^ backgroundColor
]

{ #category : 'initialization' }
WebPImage >> backgroundColor: aColor [
	backgroundColor := aColor
]

{ #category : 'limits' }
WebPImage >> checkSize [
	width * height > self maximumPixels ifTrue: [
		WebPTooLargeError
			signal: ('The canvas has {1} pixels, and {2} are accepted' format: {
						 (width * height).
						 self maximumPixels })
			at: 0 ]
]

{ #category : 'accessing' }
WebPImage >> chunks [
	"All the chunks of the file in their order, with those that this library does not know. The chunks of an animated frame are in the frame."

	^ chunks
]

{ #category : 'initialization' }
WebPImage >> chunks: aCollection [
	chunks := aCollection
]

{ #category : 'private' }
WebPImage >> dataOfChunkNamed: aString [
	^ chunks
		  detect: [ :each | each isNamed: aString ]
		  ifFound: [ :each | each data ]
		  ifNone: [ nil ]
]

{ #category : 'accessing' }
WebPImage >> duration [
	"The time in milliseconds of one run of the animation. It is 0 for a still image."

	^ frames sum: [ :each | each duration ]
]

{ #category : 'metadata' }
WebPImage >> exif [
	"The bytes of the EXIF metadata, or nil."

	^ self dataOfChunkNamed: 'EXIF'
]

{ #category : 'accessing' }
WebPImage >> extent [
	"The size of the canvas. Nothing is decoded."

	^ width @ height
]

{ #category : 'initialization' }
WebPImage >> extent: aPoint [
	width := aPoint x.
	height := aPoint y
]

{ #category : 'accessing' }
WebPImage >> frames [
	"The frames in their order. A still image has one."

	^ frames
]

{ #category : 'initialization' }
WebPImage >> frames: aCollection [
	frames := aCollection
]

{ #category : 'testing' }
WebPImage >> hasAlpha [
	"Whether the file says that some pixels are transparent."

	^ hasAlpha
]

{ #category : 'initialization' }
WebPImage >> hasAlpha: aBoolean [
	hasAlpha := aBoolean
]

{ #category : 'accessing' }
WebPImage >> height [
	^ height
]

{ #category : 'metadata' }
WebPImage >> iccProfile [
	"The bytes of the colour profile, or nil. The pixels are not changed by it."

	^ self dataOfChunkNamed: 'ICCP'
]

{ #category : 'initialization' }
WebPImage >> initialize [
	super initialize.
	hasAlpha := false.
	isAnimated := false.
	loopCount := 1.
	backgroundColor := Color transparent
]

{ #category : 'testing' }
WebPImage >> isAnimated [
	^ isAnimated
]

{ #category : 'initialization' }
WebPImage >> isAnimated: aBoolean [
	isAnimated := aBoolean
]

{ #category : 'testing' }
WebPImage >> isLossless [
	"Whether no frame uses the lossy format."

	^ frames allSatisfy: [ :each | each isLossless ]
]

{ #category : 'accessing' }
WebPImage >> loopCount [
	"How many times the animation runs. 0 means without end."

	^ loopCount
]

{ #category : 'initialization' }
WebPImage >> loopCount: anInteger [
	loopCount := anInteger
]

{ #category : 'limits' }
WebPImage >> maximumPixels [
	^ maximumPixels ifNil: [
		  isAnimated
			  ifTrue: [ self class defaultMaximumCanvasPixels ]
			  ifFalse: [ self class defaultMaximumPixels ] ]
]

{ #category : 'limits' }
WebPImage >> maximumPixels: anInteger [
	"An image or a canvas with more pixels signals a WebPTooLargeError when it is decoded. Set it lower for files that you do not trust, and higher for a very large animation."

	maximumPixels := anInteger.
	frames do: [ :each | each maximumPixels: anInteger ]
]

{ #category : 'animation' }
WebPImage >> player [
	"A new object that composes the frames of the animation one after the other."

	^ WebPPlayer on: self
]

{ #category : 'printing' }
WebPImage >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPut: $(;
		print: width;
		nextPut: $x;
		print: height.
	isAnimated ifTrue: [
		aStream
			nextPutAll: ', ';
			print: frames size;
			nextPutAll: ' frames' ].
	aStream nextPut: $)
]

{ #category : 'accessing' }
WebPImage >> width [
	^ width
]

{ #category : 'metadata' }
WebPImage >> xmp [
	"The bytes of the XMP metadata, or nil."

	^ self dataOfChunkNamed: 'XMP '
]
