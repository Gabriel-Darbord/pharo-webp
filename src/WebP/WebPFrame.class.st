"
I am one image inside a WebP file. A still image has one frame. Each frame of an animation has a place on the canvas and a time in milliseconds (RFC 9649, section 2.7.1.1).

I answer my own pixels, not those of the canvas. WebPPlayer composes the frames of an animation.

	(WebPImage fromFileNamed: 'photo.webp') frames first asForm
"
Class {
	#name : 'WebPFrame',
	#superclass : 'Object',
	#instVars : [
		'offset',
		'width',
		'height',
		'duration',
		'blends',
		'disposesToBackground',
		'chunks',
		'imageChunk',
		'alphaChunk',
		'maximumPixels'
	],
	#category : 'WebP-Core',
	#package : 'WebP',
	#tag : 'Core'
}

{ #category : 'accessing' }
WebPFrame >> alphaChunk [
	"The chunk with the transparency of a lossy image, or nil."

	^ alphaChunk
]

{ #category : 'accessing' }
WebPFrame >> alphaChunk: aChunk [
	alphaChunk := aChunk
]

{ #category : 'converting' }
WebPFrame >> asForm [
	"The pixels of this frame alone, in a Form of 32 bits. The colours are not multiplied by the alpha."

	^ Form extent: self extent depth: 32 bits: self decode
]

{ #category : 'testing' }
WebPFrame >> blends [
	"Whether the frame is blended with the canvas. Otherwise it replaces what is there."

	^ blends
]

{ #category : 'testing' }
WebPFrame >> blends: aBoolean [
	blends := aBoolean
]

{ #category : 'accessing' }
WebPFrame >> chunks [
	"The chunks of this frame in their order."

	^ chunks
]

{ #category : 'accessing' }
WebPFrame >> chunks: aCollection [
	chunks := aCollection
]

{ #category : 'accessing' }
WebPFrame >> corner [
	^ offset + self extent
]

{ #category : 'converting' }
WebPFrame >> decode [
	"Answer a Bitmap with one word of alpha, red, green and blue for each pixel."

	| store |
	width * height > maximumPixels ifTrue: [
		WebPTooLargeError
			signal: ('The image has {1} pixels, and {2} are accepted' format: { (width * height). maximumPixels })
			at: imageChunk offset ].
	store := WebPPixelStore width: width height: height startingWith: imageChunk size * 64.
	self newDecoder decodeInto: store.
	alphaChunk ifNotNil: [
		self isLossless ifFalse: [ (WebPAlphaDecoder on: alphaChunk) decodeInto: store ] ].
	^ store bits
]

{ #category : 'testing' }
WebPFrame >> disposesToBackground [
	"Whether the place of the frame is cleared before the next frame."

	^ disposesToBackground
]

{ #category : 'testing' }
WebPFrame >> disposesToBackground: aBoolean [
	disposesToBackground := aBoolean
]

{ #category : 'accessing' }
WebPFrame >> duration [
	"How long the canvas shows this frame, in milliseconds."

	^ duration
]

{ #category : 'accessing' }
WebPFrame >> duration: anInteger [
	duration := anInteger
]

{ #category : 'accessing' }
WebPFrame >> extent [
	^ width @ height
]

{ #category : 'testing' }
WebPFrame >> hasAlpha [
	"Whether the frame can have transparent pixels."

	^ alphaChunk isNotNil or: [ self newDecoder hasAlpha ]
]

{ #category : 'accessing' }
WebPFrame >> height [
	^ height
]

{ #category : 'accessing' }
WebPFrame >> imageChunk [
	^ imageChunk
]

{ #category : 'accessing' }
WebPFrame >> imageChunk: aChunk [
	imageChunk := aChunk
]

{ #category : 'initialization' }
WebPFrame >> initialize [
	super initialize.
	offset := 0 @ 0.
	duration := 0.
	blends := true.
	disposesToBackground := false.
	chunks := #(  ).
	maximumPixels := WebPImage defaultMaximumPixels
]

{ #category : 'testing' }
WebPFrame >> isLossless [
	^ imageChunk isNamed: 'VP8L'
]

{ #category : 'accessing' }
WebPFrame >> maximumPixels: anInteger [
	maximumPixels := anInteger
]

{ #category : 'private' }
WebPFrame >> newDecoder [
	^ (self isLossless
		   ifTrue: [ WebPLosslessDecoder ]
		   ifFalse: [ WebPLossyDecoder ]) on: imageChunk
]

{ #category : 'accessing' }
WebPFrame >> offset [
	"The place of the top left corner on the canvas."

	^ offset
]

{ #category : 'accessing' }
WebPFrame >> offset: aPoint [
	offset := aPoint
]

{ #category : 'printing' }
WebPFrame >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPut: $(;
		print: width;
		nextPut: $x;
		print: height;
		nextPutAll: ' at ';
		print: offset;
		nextPutAll: ', ';
		print: duration;
		nextPutAll: ' ms)'
]

{ #category : 'initialization' }
WebPFrame >> readExtent [
	| decoder |
	decoder := self newDecoder.
	width := decoder width.
	height := decoder height
]

{ #category : 'accessing' }
WebPFrame >> shownTime [
	"The milliseconds that a player gives to the frame. A time of 10 or less becomes 100, as in the browsers (RFC 9649, section 2.7.1.1, leaves it to the program)."

	^ duration > 10 ifTrue: [ duration ] ifFalse: [ 100 ]
]

{ #category : 'accessing' }
WebPFrame >> width [
	^ width
]
