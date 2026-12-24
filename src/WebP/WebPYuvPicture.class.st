"
I am a picture as the lossy format keeps it: a plane of luma, and two planes of chroma with one sample for four pixels. Each plane is a ByteArray with one line after the other.

The encoder starts from me. The decoder can give me back too, so that both can be compared before the colours are computed.

	(WebPYuvPicture fromRaster: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite)) bytes
"
Class {
	#name : 'WebPYuvPicture',
	#superclass : 'Object',
	#instVars : [
		'width',
		'height',
		'planes'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'constants' }
WebPYuvPicture class >> colorTables [
	"For each value of the red, of the green and of the blue, what it adds to the luma and to the two chromas. ITU-R BT.601 gives the weights of the three colours in the luma: 0.299, 0.587 and 0.114. The luma goes from 16 to 235 and the chroma from 16 to 240, which WebPRowConverter undoes.

	The three sums are in one number, to add them together: U in the lowest 20 bits, then V, then the luma. Each has 10 bits after the point, and there is room to add the U and the V of four pixels. A sum must not become negative in between, so the constants of U and V are shared out over the tables."

	| red green blue lumaScale chromaScale uOfRed uOfGreen vOfGreen vOfBlue |
	red := 0.299.
	green := 0.587.
	blue := 0.114.
	lumaScale := 219 / 255.0 * 1024.
	chromaScale := 112 / 255.0 * 1024.
	uOfRed := red / (1 - blue) * chromaScale.
	uOfGreen := green / (1 - blue) * chromaScale.
	vOfGreen := green / (1 - red) * chromaScale.
	vOfBlue := blue / (1 - red) * chromaScale.
	^ {
		  (self tableOfLuma: [ :r | r * red * lumaScale ] u: [ :r | (255 - r) * uOfRed ] v: [ :r | r * chromaScale ]).
		  (self tableOfLuma: [ :g | g * green * lumaScale ] u: [ :g | (255 - g) * uOfGreen ] v: [ :g | (255 - g) * vOfGreen ]).
		  (self
			   tableOfLuma: [ :b | b * blue * lumaScale + (16 * 1024) + 512 ]
			   u: [ :b | b * chromaScale + (16 * 1024) ]
			   v: [ :b | (255 - b) * vOfBlue + (16 * 1024) ]) }
]

{ #category : 'instance creation' }
WebPYuvPicture class >> fromRaster: aRaster [
	"The transparency is left out."

	^ (self width: aRaster width height: aRaster height)
		  readPixels: aRaster pixels;
		  yourself
]

{ #category : 'private' }
WebPYuvPicture class >> tableOfLuma: lumaBlock u: uBlock v: vBlock [

	^ (0 to: 255) collect: [ :value |
		  ((lumaBlock value: value) rounded bitShift: 40) + ((vBlock value: value) rounded bitShift: 20) + (uBlock value: value) rounded ]
]

{ #category : 'instance creation' }
WebPYuvPicture class >> width: aWidth height: aHeight [

	^ self new
		  setWidth: aWidth height: aHeight;
		  yourself
]

{ #category : 'accessing' }
WebPYuvPicture >> bytes [
	"The three planes one after the other, as dwebp -yuv writes them."

	^ planes first , planes second , planes third
]

{ #category : 'accessing' }
WebPYuvPicture >> height [

	^ height
]

{ #category : 'accessing' }
WebPYuvPicture >> heightOf: anIndex [

	^ anIndex = 1
		  ifTrue: [ height ]
		  ifFalse: [ height + 1 // 2 ]
]

{ #category : 'accessing' }
WebPYuvPicture >> planes [
	"The luma, then the two chromas."

	^ planes
]

{ #category : 'converting' }
WebPYuvPicture >> putRow: aRow into: aCollection [
	"Give a row of macroblocks to three WebPCodedPlanes."

	aCollection withIndexDo: [ :plane :index |
			plane
				takeRow: aRow
				of: (planes at: index)
				width: (self widthOf: index)
				height: (self heightOf: index) ]
]

{ #category : 'private' }
WebPYuvPicture >> readLine: line and: nextLine of: pixels reds: reds greens: greens blues: blues [

	| luma us vs above below chroma sum pixel numbers |
	luma := planes first.
	us := planes second.
	vs := planes third.
	above := line * width.
	below := nextLine * width.
	chroma := line // 2 * (width + 1 // 2).
	1 to: width by: 2 do: [ :left |
			| right |
			right := left < width
				         ifTrue: [ left + 1 ]
				         ifFalse: [ left ].
			pixel := pixels at: above + left.
			numbers := (reds at: ((pixel bitShift: -16) bitAnd: 255) + 1) + (greens at: ((pixel bitShift: -8) bitAnd: 255) + 1)
			           + (blues at: (pixel bitAnd: 255) + 1).
			luma at: above + left put: (numbers bitShift: -50).
			sum := numbers.
			pixel := pixels at: above + right.
			numbers := (reds at: ((pixel bitShift: -16) bitAnd: 255) + 1) + (greens at: ((pixel bitShift: -8) bitAnd: 255) + 1)
			           + (blues at: (pixel bitAnd: 255) + 1).
			luma at: above + right put: (numbers bitShift: -50).
			sum := sum + numbers.
			pixel := pixels at: below + left.
			numbers := (reds at: ((pixel bitShift: -16) bitAnd: 255) + 1) + (greens at: ((pixel bitShift: -8) bitAnd: 255) + 1)
			           + (blues at: (pixel bitAnd: 255) + 1).
			luma at: below + left put: (numbers bitShift: -50).
			sum := sum + numbers.
			pixel := pixels at: below + right.
			numbers := (reds at: ((pixel bitShift: -16) bitAnd: 255) + 1) + (greens at: ((pixel bitShift: -8) bitAnd: 255) + 1)
			           + (blues at: (pixel bitAnd: 255) + 1).
			luma at: below + right put: (numbers bitShift: -50).
			sum := sum + numbers.
			chroma := chroma + 1.
			us at: chroma put: ((sum bitAnd: 16rFFFFF) + 2048 bitShift: -12).
			vs at: chroma put: (((sum bitShift: -20) bitAnd: 16rFFFFF) + 2048 bitShift: -12) ]
]

{ #category : 'converting' }
WebPYuvPicture >> readPixels: aBitmap [
	"Two lines at a time, as they share their chroma. An odd line or column at the end is used twice."

	| tables |
	tables := self class colorTables.
	0 to: height - 1 by: 2 do: [ :line |
			self
				readLine: line
				and: (line + 1 min: height - 1)
				of: aBitmap
				reds: tables first
				greens: tables second
				blues: tables third ]
]

{ #category : 'initialization' }
WebPYuvPicture >> setWidth: aWidth height: aHeight [

	| chromaSize |
	width := aWidth.
	height := aHeight.
	chromaSize := aWidth + 1 // 2 * (aHeight + 1 // 2).
	planes := {
		          (ByteArray new: aWidth * aHeight).
		          (ByteArray new: chromaSize).
		          (ByteArray new: chromaSize) }
]

{ #category : 'converting' }
WebPYuvPicture >> takeLine: aLine firstLine: aFirstLine from: aCollection [
	"Copy a line of pixels from three WebPFilteredPlanes, whose first line is given. An even line brings its chroma too."

	aCollection withIndexDo: [ :plane :index |
			(index = 1 or: [ aLine even ]) ifTrue: [
					| scale start count |
					scale := index = 1
						         ifTrue: [ 1 ]
						         ifFalse: [ 2 ].
					count := self widthOf: index.
					start := aLine // scale * count + 1.
					(planes at: index)
						replaceFrom: start
						to: start + count - 1
						with: plane samples
						startingAt: (plane startOfLine: aLine - aFirstLine // scale) ] ]
]

{ #category : 'accessing' }
WebPYuvPicture >> width [

	^ width
]

{ #category : 'accessing' }
WebPYuvPicture >> widthOf: anIndex [
	"The samples in a line of the plane with this number: 1 for the luma, 2 and 3 for the chroma."

	^ anIndex = 1
		  ifTrue: [ width ]
		  ifFalse: [ width + 1 // 2 ]
]
