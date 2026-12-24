"
I add to each pixel a prediction made from its neighbours on the left, above, above on the left and above on the right (RFC 9649, section 4.1). The green of the parameter of a block chooses one of 14 predictions.

I compute on two components at a time: a number with 16 bits for each has room for the sum of two of them.

I keep the last row that I made, because the next one needs it. It has one more pixel at its end: the pixel on the right of the last one is the first pixel of the current row.

	(WebPPredictorTransform predictions at: 12) = #addSelectFrom:to:
"
Class {
	#name : 'WebPPredictorTransform',
	#superclass : 'WebPBlockTransform',
	#instVars : [
		'row',
		'above',
		'halves'
	],
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'accessing' }
WebPPredictorTransform class >> predictions [
	"The selectors that undo the predictions 0 to 15. The RFC defines 14 of them, and libwebp takes the two others as the first one."

	^ #( #addBlackFrom:to: #addLeftFrom:to: #addTopFrom:to: #addTopRightFrom:to: #addTopLeftFrom:to:
	     #addAverageOfLeftAndTopRightThenTopFrom:to: #addAverageOfLeftAndTopLeftFrom:to:
	     #addAverageOfLeftAndTopFrom:to: #addAverageOfTopLeftAndTopFrom:to:
	     #addAverageOfTopAndTopRightFrom:to: #addAverageOfFourFrom:to: #addSelectFrom:to:
	     #addClampedSumFrom:to: #addClampedHalfFrom:to: #addBlackFrom:to: #addBlackFrom:to: )
]

{ #category : 'accessing' }
WebPPredictorTransform class >> type [
	^ 0
]

{ #category : 'predictions' }
WebPPredictorTransform >> addAverageOfFourFrom: start to: stop [
	"Prediction 10: Average2(Average2(L, TL), Average2(T, TR))."

	| left |
	left := row at: start - 1.
	start to: stop do: [ :index |
		| pixel prediction corner top right |
		corner := above at: index - 1.
		top := above at: index.
		right := above at: index + 1.
		corner := (((left bitXor: corner) bitAnd: 16rFEFEFEFE) bitShift: -1) + (left bitAnd: corner).
		top := (((top bitXor: right) bitAnd: 16rFEFEFEFE) bitShift: -1) + (top bitAnd: right).
		prediction := (((corner bitXor: top) bitAnd: 16rFEFEFEFE) bitShift: -1) + (corner bitAnd: top).
		pixel := row at: index.
		left := ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF).
		row at: index put: left ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addAverageOfLeftAndTopFrom: start to: stop [
	"Prediction 7: Average2(L, T)."

	| left |
	left := row at: start - 1.
	start to: stop do: [ :index |
		| pixel prediction top |
		top := above at: index.
		prediction := (((left bitXor: top) bitAnd: 16rFEFEFEFE) bitShift: -1) + (left bitAnd: top).
		pixel := row at: index.
		left := ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF).
		row at: index put: left ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addAverageOfLeftAndTopLeftFrom: start to: stop [
	"Prediction 6: Average2(L, TL)."

	| left |
	left := row at: start - 1.
	start to: stop do: [ :index |
		| pixel prediction top |
		top := above at: index - 1.
		prediction := (((left bitXor: top) bitAnd: 16rFEFEFEFE) bitShift: -1) + (left bitAnd: top).
		pixel := row at: index.
		left := ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF).
		row at: index put: left ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addAverageOfLeftAndTopRightThenTopFrom: start to: stop [
	"Prediction 5: Average2(Average2(L, TR), T)."

	| left |
	left := row at: start - 1.
	start to: stop do: [ :index |
		| pixel prediction top right |
		top := above at: index.
		right := above at: index + 1.
		prediction := (((left bitXor: right) bitAnd: 16rFEFEFEFE) bitShift: -1) + (left bitAnd: right).
		prediction := (((prediction bitXor: top) bitAnd: 16rFEFEFEFE) bitShift: -1) + (prediction bitAnd: top).
		pixel := row at: index.
		left := ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF).
		row at: index put: left ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addAverageOfTopAndTopRightFrom: start to: stop [
	"Prediction 9: Average2(T, TR)."

	start to: stop do: [ :index |
		| pixel prediction top right |
		top := above at: index.
		right := above at: index + 1.
		prediction := (((top bitXor: right) bitAnd: 16rFEFEFEFE) bitShift: -1) + (top bitAnd: right).
		pixel := row at: index.
		row at: index put: ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF) ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addAverageOfTopLeftAndTopFrom: start to: stop [
	"Prediction 8: Average2(TL, T)."

	start to: stop do: [ :index |
		| pixel prediction corner top |
		corner := above at: index - 1.
		top := above at: index.
		prediction := (((corner bitXor: top) bitAnd: 16rFEFEFEFE) bitShift: -1) + (corner bitAnd: top).
		pixel := row at: index.
		row at: index put: ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF) ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addBlackFrom: start to: stop [
	"Prediction 0: opaque black. Only the alpha changes."

	start to: stop do: [ :index |
		| pixel |
		pixel := row at: index.
		row at: index put: (pixel + 16rFF000000 bitAnd: 16rFFFFFFFF) ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addClampedHalfFrom: start to: stop [
	"Prediction 13: ClampAddSubtractHalf(Average2(L, T), TL)."

	| left |
	left := row at: start - 1.
	halves ifNil: [ halves := self newHalves ].
	start to: stop do: [ :index |
		| pixel prediction corner top average |
		corner := above at: index - 1.
		top := above at: index.
		average := (((left bitXor: top) bitAnd: 16rFEFEFEFE) bitShift: -1) + (left bitAnd: top).
		prediction := (halves at: ((average bitAnd: 255) bitShift: 8) + (corner bitAnd: 255) + 1)
		              + ((halves at: (average bitAnd: 16rFF00) + ((corner bitShift: -8) bitAnd: 255) + 1) bitShift: 8)
		              + ((halves at: ((average bitShift: -8) bitAnd: 16rFF00) + ((corner bitShift: -16) bitAnd: 255) + 1) bitShift: 16)
		              + ((halves at: ((average bitShift: -16) bitAnd: 16rFF00) + (corner bitShift: -24) + 1) bitShift: 24).
		pixel := row at: index.
		left := ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF).
		row at: index put: left ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addClampedSumFrom: start to: stop [
	"Prediction 12: ClampAddSubtractFull(L, T, TL), which is L + T - TL, kept between 0 and 255. Each half of a number holds a component plus 256, so that it is never negative."

	| left |
	left := row at: start - 1.
	start to: stop do: [ :index |
		| pixel prediction corner top even odd |
		corner := above at: index - 1.
		top := above at: index.
		even := (left bitAnd: 16rFF00FF) + (top bitAnd: 16rFF00FF) - (corner bitAnd: 16rFF00FF) + 16r1000100.
		odd := ((left bitShift: -8) bitAnd: 16rFF00FF) + ((top bitShift: -8) bitAnd: 16rFF00FF)
		       - ((corner bitShift: -8) bitAnd: 16rFF00FF) + 16r1000100.
		(even bitAnd: 16r3000300) = 16r1000100 ifFalse: [ even := self clamped: even ].
		(odd bitAnd: 16r3000300) = 16r1000100 ifFalse: [ odd := self clamped: odd ].
		prediction := ((odd bitAnd: 16rFF00FF) bitShift: 8) + (even bitAnd: 16rFF00FF).
		pixel := row at: index.
		left := ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF).
		row at: index put: left ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addLeftFrom: start to: stop [
	"Prediction 1: L."

	| left |
	start > stop ifTrue: [ ^ self ].
	left := row at: start - 1.
	start to: stop do: [ :index |
		| pixel |
		pixel := row at: index.
		left := ((pixel bitAnd: 16rFF00FF00) + (left bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (left bitAnd: 16rFF00FF) bitAnd: 16rFF00FF).
		row at: index put: left ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addSelectFrom: start to: stop [
	"Prediction 11: Select(L, T, TL). It is the left or the top pixel, the one that is nearer to L + T - TL. The balance is the distance of the top pixel less the distance of the left one.

	The sign of a difference is 0 or -1, and (difference bitXor: sign) - sign is its absolute value. A branch would be slower, because the processor cannot guess it. The alpha is mostly the same everywhere, so it is looked at apart."

	| left |
	left := row at: start - 1.
	start to: stop do: [ :index |
		| pixel prediction corner top component difference sign balance |
		corner := above at: index - 1.
		top := above at: index.
		component := corner bitAnd: 255.
		difference := (left bitAnd: 255) - component.
		sign := difference bitShift: -8.
		balance := (difference bitXor: sign) - sign.
		difference := (top bitAnd: 255) - component.
		sign := difference bitShift: -8.
		balance := balance - (difference bitXor: sign) + sign.
		component := (corner bitShift: -8) bitAnd: 255.
		difference := ((left bitShift: -8) bitAnd: 255) - component.
		sign := difference bitShift: -8.
		balance := balance + (difference bitXor: sign) - sign.
		difference := ((top bitShift: -8) bitAnd: 255) - component.
		sign := difference bitShift: -8.
		balance := balance - (difference bitXor: sign) + sign.
		component := (corner bitShift: -16) bitAnd: 255.
		difference := ((left bitShift: -16) bitAnd: 255) - component.
		sign := difference bitShift: -8.
		balance := balance + (difference bitXor: sign) - sign.
		difference := ((top bitShift: -16) bitAnd: 255) - component.
		sign := difference bitShift: -8.
		balance := balance - (difference bitXor: sign) + sign.
		((left bitAnd: top) bitAnd: corner) >= 16rFF000000 ifFalse: [
			component := corner bitShift: -24.
			difference := (left bitShift: -24) - component.
			sign := difference bitShift: -8.
			balance := balance + (difference bitXor: sign) - sign.
			difference := (top bitShift: -24) - component.
			sign := difference bitShift: -8.
			balance := balance - (difference bitXor: sign) + sign ].
		prediction := balance > 0 ifTrue: [ left ] ifFalse: [ top ].
		pixel := row at: index.
		left := ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF).
		row at: index put: left ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addTopFrom: start to: stop [
	"Prediction 2: T."

	start to: stop do: [ :index |
		| pixel prediction |
		prediction := above at: index.
		pixel := row at: index.
		row at: index put: ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF) ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addTopLeftFrom: start to: stop [
	"Prediction 4: TL."

	start to: stop do: [ :index |
		| pixel prediction |
		prediction := above at: index - 1.
		pixel := row at: index.
		row at: index put: ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF) ]
]

{ #category : 'predictions' }
WebPPredictorTransform >> addTopRightFrom: start to: stop [
	"Prediction 3: TR."

	start to: stop do: [ :index |
		| pixel prediction |
		prediction := above at: index + 1.
		pixel := row at: index.
		row at: index put: ((pixel bitAnd: 16rFF00FF00) + (prediction bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		        + ((pixel bitAnd: 16rFF00FF) + (prediction bitAnd: 16rFF00FF) bitAnd: 16rFF00FF) ]
]

{ #category : 'private' }
WebPPredictorTransform >> clamped: aPair [
	"Each half of the number holds a component plus 256. Bring both between 256 and 511."

	^ (((aPair bitShift: -16) max: 256) min: 511) * 65536 + (((aPair bitAnd: 16rFFFF) max: 256) min: 511)
]

{ #category : 'inverting' }
WebPPredictorTransform >> invertRow: aBitmap at: aRowIndex [
	"RFC 9649, section 4.1. The first pixel of the image is predicted as black, the others of the first row from the left, and the first pixel of each other row from above."

	row := aBitmap.
	aRowIndex = 0
		ifTrue: [
			above := Bitmap new: width + 1.
			self addBlackFrom: 1 to: 1.
			self addLeftFrom: 2 to: width ]
		ifFalse: [
			self addTopFrom: 1 to: 1.
			above at: width + 1 put: row first.
			self parametersFrom: 2 at: aRowIndex do: [ :parameter :start :stop |
				self
					perform: (self class predictions at: ((parameter bitShift: -8) bitAnd: 15) + 1)
					with: start
					with: stop ] ].
	above replaceFrom: 1 to: width with: row startingAt: 1
]

{ #category : 'private' }
WebPPredictorTransform >> newHalves [
	"RFC 9649, section 4.1: a + (a - b) / 2, kept between 0 and 255, for all the components a and b. The division goes toward zero."

	| result |
	result := ByteArray new: 65536.
	0 to: 255 do: [ :a |
		0 to: 255 do: [ :b |
			result at: a * 256 + b + 1 put: ((a + (a - b quo: 2) max: 0) min: 255) ] ].
	^ result
]
