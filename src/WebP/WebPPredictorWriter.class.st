"
I predict each pixel from its neighbours, and keep the difference (RFC 9649, section 3.5.1). Each tile takes the one of the 14 predictions that leaves the smallest differences.

	((WebPPredictorWriter on: WebPBitWriter new) apply: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite)) pixels second
"
Class {
	#name : 'WebPPredictorWriter',
	#superclass : 'WebPTileTransformWriter',
	#instVars : [
		'predicted'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'private - predictions' }
WebPPredictorWriter >> averageOf: first and: second count: count [
	"The average of each byte, rounded down."

	0 to: count - 1 do: [ :index |
		| a b |
		a := pixels at: first + index.
		b := pixels at: second + index.
		predicted at: index + 1 put: (((a bitXor: b) bitAnd: 16rFEFEFEFE) bitShift: -1) + (a bitAnd: b) ]
]

{ #category : 'private - predictions' }
WebPPredictorWriter >> averageOfFourAt: start count: count [
	"The average of the averages of L and TL, and of T and TR."

	0 to: count - 1 do: [ :index |
		| a b left right |
		a := pixels at: start + index - 1.
		b := pixels at: start + index - width - 1.
		left := (((a bitXor: b) bitAnd: 16rFEFEFEFE) bitShift: -1) + (a bitAnd: b).
		a := pixels at: start + index - width.
		b := pixels at: start + index - width + 1.
		right := (((a bitXor: b) bitAnd: 16rFEFEFEFE) bitShift: -1) + (a bitAnd: b).
		predicted at: index + 1 put:
			(((left bitXor: right) bitAnd: 16rFEFEFEFE) bitShift: -1) + (left bitAnd: right) ]
]

{ #category : 'private - predictions' }
WebPPredictorWriter >> averageWith: start count: count [
	0 to: count - 1 do: [ :index |
		| a b |
		a := predicted at: index + 1.
		b := pixels at: start + index.
		predicted at: index + 1 put: (((a bitXor: b) bitAnd: 16rFEFEFEFE) bitShift: -1) + (a bitAnd: b) ]
]

{ #category : 'private' }
WebPPredictorWriter >> chooseParameters [
	"RFC 9649, section 3.5.1: the first pixel is predicted as an opaque black, the rest of the first row from the left, and the first column from above."

	| parameters |
	parameters := super chooseParameters.
	result at: 1 put: (self difference: pixels first with: 16rFF000000).
	2 to: width do: [ :index |
		result at: index put: (self difference: (pixels at: index) with: (pixels at: index - 1)) ].
	1 to: height - 1 do: [ :row |
		| index |
		index := row * width + 1.
		result at: index put: (self difference: (pixels at: index) with: (pixels at: index - width)) ].
	^ parameters
]

{ #category : 'private - predictions' }
WebPPredictorWriter >> copyFrom: start count: count [
	predicted replaceFrom: 1 to: count with: pixels startingAt: start
]

{ #category : 'private' }
WebPPredictorWriter >> costAt: start count: count [
	"What the differences with the predicted pixels cost."

	| sum |
	sum := 0.
	0 to: count - 1 do: [ :index |
		| difference |
		difference := self difference: (pixels at: start + index) with: (predicted at: index + 1).
		sum := sum + (costs at: (difference bitAnd: 255) + 1)
		       + (costs at: ((difference bitShift: -8) bitAnd: 255) + 1)
		       + (costs at: ((difference bitShift: -16) bitAnd: 255) + 1)
		       + (costs at: (difference bitShift: -24) + 1) ].
	^ sum
]

{ #category : 'private' }
WebPPredictorWriter >> difference: aPixel with: another [
	"Each of the four bytes on its own, modulo 256."

	^ ((aPixel bitAnd: 16rFF00FF00) + 16r100FF00FF - (another bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
	  + ((aPixel bitAnd: 16rFF00FF) + 16r1000100 - (another bitAnd: 16rFF00FF) bitAnd: 16rFF00FF)
]

{ #category : 'private - predictions' }
WebPPredictorWriter >> gradientAt: start count: count [
	"L + T - TL, each byte kept between 0 and 255."

	0 to: count - 1 do: [ :index |
		| left top corner |
		left := pixels at: start + index - 1.
		top := pixels at: start + index - width.
		corner := pixels at: start + index - width - 1.
		top = corner
			ifTrue: [ predicted at: index + 1 put: left ]
			ifFalse: [
				| sum byte |
				sum := (left bitAnd: 255) + (top bitAnd: 255) - (corner bitAnd: 255).
				byte := sum < 0 ifTrue: [ 0 ] ifFalse: [ sum > 255 ifTrue: [ 255 ] ifFalse: [ sum ] ].
				sum := ((left bitShift: -8) bitAnd: 255) + ((top bitShift: -8) bitAnd: 255) - ((corner bitShift: -8) bitAnd: 255).
				sum := sum < 0 ifTrue: [ 0 ] ifFalse: [ sum > 255 ifTrue: [ 255 ] ifFalse: [ sum ] ].
				byte := (sum bitShift: 8) + byte.
				sum := ((left bitShift: -16) bitAnd: 255) + ((top bitShift: -16) bitAnd: 255) - ((corner bitShift: -16) bitAnd: 255).
				sum := sum < 0 ifTrue: [ 0 ] ifFalse: [ sum > 255 ifTrue: [ 255 ] ifFalse: [ sum ] ].
				byte := (sum bitShift: 16) + byte.
				sum := (left bitShift: -24) + (top bitShift: -24) - (corner bitShift: -24).
				sum := sum < 0 ifTrue: [ 0 ] ifFalse: [ sum > 255 ifTrue: [ 255 ] ifFalse: [ sum ] ].
				predicted at: index + 1 put: (sum bitShift: 24) + byte ] ]
]

{ #category : 'private - predictions' }
WebPPredictorWriter >> halfGradientAt: start count: count [
	"The average A of L and T, plus half of its difference with TL, each byte kept between 0 and 255. The half is rounded to zero."

	self averageOf: start - 1 and: start - width count: count.
	0 to: count - 1 do: [ :index |
		| average corner |
		average := predicted at: index + 1.
		corner := pixels at: start + index - width - 1.
		average = corner ifFalse: [
			| sum byte |
			sum := average bitAnd: 255.
			sum := sum + ((sum - (corner bitAnd: 255)) quo: 2).
			byte := sum < 0 ifTrue: [ 0 ] ifFalse: [ sum > 255 ifTrue: [ 255 ] ifFalse: [ sum ] ].
			sum := (average bitShift: -8) bitAnd: 255.
			sum := sum + ((sum - ((corner bitShift: -8) bitAnd: 255)) quo: 2).
			sum := sum < 0 ifTrue: [ 0 ] ifFalse: [ sum > 255 ifTrue: [ 255 ] ifFalse: [ sum ] ].
			byte := (sum bitShift: 8) + byte.
			sum := (average bitShift: -16) bitAnd: 255.
			sum := sum + ((sum - ((corner bitShift: -16) bitAnd: 255)) quo: 2).
			sum := sum < 0 ifTrue: [ 0 ] ifFalse: [ sum > 255 ifTrue: [ 255 ] ifFalse: [ sum ] ].
			byte := (sum bitShift: 16) + byte.
			sum := average bitShift: -24.
			sum := sum + ((sum - (corner bitShift: -24)) quo: 2).
			sum := sum < 0 ifTrue: [ 0 ] ifFalse: [ sum > 255 ifTrue: [ 255 ] ifFalse: [ sum ] ].
			predicted at: index + 1 put: (sum bitShift: 24) + byte ] ]
]

{ #category : 'private - predictions' }
WebPPredictorWriter >> predict: aMode at: start count: count [
	"RFC 9649, section 3.5.1: the 14 predictions. L is the pixel on the left, T above, TL and TR above on the left and on the right. The pixel above on the right of the last column is the first one of the same row, which comes next in the bitmap."

	| left top |
	left := start - 1.
	top := start - width.
	aMode = 0 ifTrue: [ ^ predicted from: 1 to: count put: 16rFF000000 ].
	aMode = 1 ifTrue: [ ^ self copyFrom: left count: count ].
	aMode = 2 ifTrue: [ ^ self copyFrom: top count: count ].
	aMode = 3 ifTrue: [ ^ self copyFrom: top + 1 count: count ].
	aMode = 4 ifTrue: [ ^ self copyFrom: top - 1 count: count ].
	aMode = 5 ifTrue: [
		self averageOf: left and: top + 1 count: count.
		^ self averageWith: top count: count ].
	aMode = 6 ifTrue: [ ^ self averageOf: left and: top - 1 count: count ].
	aMode = 7 ifTrue: [ ^ self averageOf: left and: top count: count ].
	aMode = 8 ifTrue: [ ^ self averageOf: top - 1 and: top count: count ].
	aMode = 9 ifTrue: [ ^ self averageOf: top and: top + 1 count: count ].
	aMode = 10 ifTrue: [ ^ self averageOfFourAt: start count: count ].
	aMode = 11 ifTrue: [ ^ self selectAt: start count: count ].
	aMode = 12 ifTrue: [ ^ self gradientAt: start count: count ].
	self halfGradientAt: start count: count
]

{ #category : 'accessing' }
WebPPredictorWriter >> predicted [
	"The pixels of the last prediction."

	^ predicted
]

{ #category : 'private - predictions' }
WebPPredictorWriter >> selectAt: start count: count [
	"L or T, the one that is nearer to L + T - TL."

	0 to: count - 1 do: [ :index |
		| left top corner toLeft toTop |
		left := pixels at: start + index - 1.
		top := pixels at: start + index - width.
		corner := pixels at: start + index - width - 1.
		left = top
			ifTrue: [ predicted at: index + 1 put: left ]
			ifFalse: [
				toLeft := ((top bitAnd: 255) - (corner bitAnd: 255)) abs
				          + (((top bitShift: -8) bitAnd: 255) - ((corner bitShift: -8) bitAnd: 255)) abs
				          + (((top bitShift: -16) bitAnd: 255) - ((corner bitShift: -16) bitAnd: 255)) abs
				          + ((top bitShift: -24) - (corner bitShift: -24)) abs.
				toTop := ((left bitAnd: 255) - (corner bitAnd: 255)) abs
				         + (((left bitShift: -8) bitAnd: 255) - ((corner bitShift: -8) bitAnd: 255)) abs
				         + (((left bitShift: -16) bitAnd: 255) - ((corner bitShift: -16) bitAnd: 255)) abs
				         + ((left bitShift: -24) - (corner bitShift: -24)) abs.
				predicted at: index + 1 put: (toLeft < toTop ifTrue: [ left ] ifFalse: [ top ]) ] ]
]

{ #category : 'private' }
WebPPredictorWriter >> setUpFor: aRaster [
	super setUpFor: aRaster.
	predicted := Bitmap new: (1 bitShift: tileBits)
]

{ #category : 'private' }
WebPPredictorWriter >> transformRows: firstRow to: lastRow columns: firstColumn to: lastColumn [
	"The pixels on the border of the image are done apart, so they are left out here."

	| best bestCost top left count |
	top := firstRow max: 1.
	left := firstColumn max: 1.
	count := lastColumn - left + 1.
	best := 11.
	(top <= lastRow and: [ count > 0 ]) ifTrue: [
		0 to: 13 do: [ :mode |
			| cost |
			cost := 0.
			top to: lastRow do: [ :row |
				(bestCost isNil or: [ cost < bestCost ]) ifTrue: [
					| start |
					start := row * width + left + 1.
					self predict: mode at: start count: count.
					cost := cost + (self costAt: start count: count) ] ].
			(bestCost isNil or: [ cost < bestCost ]) ifTrue: [
				best := mode.
				bestCost := cost ] ].
		top to: lastRow do: [ :row |
			| start |
			start := row * width + left + 1.
			self predict: best at: start count: count.
			0 to: count - 1 do: [ :index |
				result
					at: start + index
					put: (self difference: (pixels at: start + index) with: (predicted at: index + 1)) ] ] ].
	^ 16rFF000000 + (best bitShift: 8)
]

{ #category : 'private' }
WebPPredictorWriter >> type [
	^ 0
]
