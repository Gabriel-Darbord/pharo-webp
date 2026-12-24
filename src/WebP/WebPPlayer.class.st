"
I play an animation: I compose its frames on a canvas, one after the other (RFC 9649, section 2.7.1.1). A still image is an animation of one frame.

To take the pictures one by one, with the time in milliseconds that each one stays:

	(WebPImage fromFileNamed: 'animation.webp') player
		do: [ :form :milliseconds | form ]

To show what a clock asks for, with the loops of the file:

	(WebPImage fromFileNamed: 'animation.webp') player formAt: 1500

The canvas is transparent at first, and the place of a frame that is disposed of becomes transparent again. The background colour of the file is a hint that I do not use. libwebp does the same, and my pictures are those of its animation decoder, bit for bit.
"
Class {
	#name : 'WebPPlayer',
	#superclass : 'Object',
	#instVars : [
		'image',
		'canvas',
		'position',
		'lastWasWhole',
		'form'
	],
	#category : 'WebP-Core',
	#package : 'WebP',
	#tag : 'Core'
}

{ #category : 'instance creation' }
WebPPlayer class >> on: aWebPImage [
	^ self new
		  setImage: aWebPImage;
		  yourself
]

{ #category : 'testing' }
WebPPlayer >> atEnd [
	^ position >= image frames size
]

{ #category : 'private' }
WebPPlayer >> blend: pixels of: aFrame after: previousFrame [
	"Where the previous frame was cleared, there is nothing to blend with. libwebp copies the pixels there, even the colours of the transparent ones."

	| start source cleared |
	cleared := previousFrame disposesToBackground
		           ifTrue: [ previousFrame offset corner: previousFrame corner ]
		           ifFalse: [ 0 @ 0 corner: 0 @ 0 ].
	start := self startOf: aFrame.
	source := 1.
	aFrame offset y to: aFrame corner y - 1 do: [ :y |
		| hasCleared |
		hasCleared := y >= cleared top and: [ y < cleared bottom ].
		0 to: aFrame width - 1 do: [ :column |
			| pixel x |
			pixel := pixels at: source + column.
			x := aFrame offset x + column.
			(pixel >= 16rFF000000 or: [ hasCleared and: [ x >= cleared left and: [ x < cleared right ] ] ])
				ifFalse: [ pixel := self blend: pixel with: (canvas at: start + column) ].
			canvas at: start + column put: pixel ].
		source := source + aFrame width.
		start := start + image width ]
]

{ #category : 'private' }
WebPPlayer >> blend: aPixel with: aCanvasPixel [
	"The formula of RFC 9649, section 2.7.1.1, in the integers of libwebp, anim_decode.c: BlendPixelNonPremult."

	| alpha canvasAlpha sumAlpha scale |
	alpha := aPixel bitShift: -24.
	alpha = 0 ifTrue: [ ^ aCanvasPixel ].
	canvasAlpha := (aCanvasPixel bitShift: -24) * (256 - alpha) bitShift: -8.
	sumAlpha := alpha + canvasAlpha.
	scale := 16777216 // sumAlpha.
	^ (0 to: 16 by: 8) inject: (sumAlpha bitShift: 24) into: [ :sum :shift |
		  | color canvasColor |
		  color := (aPixel bitShift: 0 - shift) bitAnd: 255.
		  canvasColor := (aCanvasPixel bitShift: 0 - shift) bitAnd: 255.
		  sum + (((color * alpha + (canvasColor * canvasAlpha)) * scale bitShift: -24) bitShift: shift) ]
]

{ #category : 'private' }
WebPPlayer >> clear: aFrame [
	| start |
	start := self startOf: aFrame.
	aFrame height timesRepeat: [
		canvas from: start to: start + aFrame width - 1 put: 0.
		start := start + image width ]
]

{ #category : 'private' }
WebPPlayer >> compose: aFrame after: previousFrame [
	"The canvas of libwebp, anim_decode.c: WebPAnimDecoderGetNext. A frame that hides or clears all what was there starts from an empty canvas, and is not blended."

	| pixels startsAgain |
	pixels := aFrame decode.
	canvas ifNil: [ canvas := self newCanvas ].
	startsAgain := self is: aFrame independentOf: previousFrame.
	startsAgain
		ifTrue: [ canvas atAllPut: 0 ]
		ifFalse: [ previousFrame disposesToBackground ifTrue: [ self clear: previousFrame ] ].
	(startsAgain or: [ aFrame blends not ])
		ifTrue: [ self copy: pixels of: aFrame ]
		ifFalse: [ self blend: pixels of: aFrame after: previousFrame ].
	lastWasWhole := startsAgain
]

{ #category : 'private' }
WebPPlayer >> copy: pixels of: aFrame [
	| start |
	start := self startOf: aFrame.
	1 to: aFrame width * aFrame height by: aFrame width do: [ :source |
		canvas
			replaceFrom: start
			to: start + aFrame width - 1
			with: pixels
			startingAt: source.
		start := start + image width ]
]

{ #category : 'playing' }
WebPPlayer >> do: aBlock [
	"Play the animation once, from its start. Evaluate the block for each frame, with the picture and its time in milliseconds. Each picture is a new Form."

	self reset.
	[ self atEnd ] whileFalse: [ aBlock value: self next value: self frame duration ]
]

{ #category : 'accessing' }
WebPPlayer >> form [
	"The picture that is shown now, or nil before the first one."

	^ form
]

{ #category : 'clock' }
WebPPlayer >> formAt: milliseconds [
	"The picture to show so long after the start. The animation is repeated as often as the file says, and then the last picture stays. The answer is the same object as long as the picture does not change."

	| time index |
	(self isFinishedAt: milliseconds) ifTrue: [ ^ self showFrame: image frames size ].
	time := milliseconds \\ self runTime.
	index := 1.
	[ time >= (image frames at: index) shownTime ] whileTrue: [
		time := time - (image frames at: index) shownTime.
		index := index + 1 ].
	^ self showFrame: index
]

{ #category : 'accessing' }
WebPPlayer >> frame [
	"The frame that was composed last, or nil before the first one."

	^ position = 0 ifTrue: [ nil ] ifFalse: [ image frames at: position ]
]

{ #category : 'accessing' }
WebPPlayer >> image [
	^ image
]

{ #category : 'private' }
WebPPlayer >> is: aFrame independentOf: previousFrame [
	previousFrame ifNil: [ ^ true ].
	((aFrame hasAlpha and: [ aFrame blends ]) not and: [ aFrame extent = image extent ])
		ifTrue: [ ^ true ].
	^ previousFrame disposesToBackground
	  and: [ lastWasWhole or: [ previousFrame extent = image extent ] ]
]

{ #category : 'clock' }
WebPPlayer >> isFinishedAt: milliseconds [
	"Whether all the loops are over. An animation with 0 loops never ends."

	^ image loopCount > 0 and: [ milliseconds >= (self runTime * image loopCount) ]
]

{ #category : 'private' }
WebPPlayer >> newCanvas [
	"The canvas is the only memory whose size comes from the file alone. So its size is checked first, and the first frame is decoded before."

	image checkSize.
	^ Bitmap new: image width * image height
]

{ #category : 'playing' }
WebPPlayer >> next [
	"Compose the next frame. Answer the whole canvas as a new Form of 32 bits, or nil at the end. The colours are not multiplied by the alpha."

	self atEnd ifTrue: [ ^ nil ].
	self compose: (image frames at: position + 1) after: self frame.
	position := position + 1.
	^ form := Form extent: image extent depth: 32 bits: canvas copy
]

{ #category : 'accessing' }
WebPPlayer >> position [
	"The number of the frame that is shown now, 0 before the first one."

	^ position
]

{ #category : 'printing' }
WebPPlayer >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPut: $(;
		print: position;
		nextPutAll: ' of ';
		print: image frames size;
		nextPut: $)
]

{ #category : 'playing' }
WebPPlayer >> reset [
	"Go back to the start. The next picture is the first one."

	position := 0.
	form := nil
]

{ #category : 'clock' }
WebPPlayer >> runTime [
	"How long one run takes."

	^ image frames sum: [ :each | each shownTime ]
]

{ #category : 'initialization' }
WebPPlayer >> setImage: aWebPImage [
	image := aWebPImage.
	self reset
]

{ #category : 'playing' }
WebPPlayer >> showFrame: anInteger [
	"Answer the picture with this number, from 1 to the number of frames. When it is not one of the next ones, the animation is composed again from its start."

	(anInteger between: 1 and: image frames size) ifFalse: [
			WebPError signal: ('There is no frame {1}, the animation has {2}' format: {
						 anInteger.
						 image frames size }) ].
	anInteger < position ifTrue: [ self reset ].
	[ position < anInteger ] whileTrue: [ self next ].
	^ form
]

{ #category : 'private' }
WebPPlayer >> startOf: aFrame [
	"The index on the canvas of the first pixel of the frame."

	^ aFrame offset y * image width + aFrame offset x + 1
]
