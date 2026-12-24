"
I guess the red from the green, and the blue from the green and the red, and keep the difference (RFC 9649, section 3.5.2). The three factors of a tile come from the method of least squares.

	((WebPColorWriter on: WebPBitWriter new) apply: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite)) pixels second printStringHex
"
Class {
	#name : 'WebPColorWriter',
	#superclass : 'WebPTileTransformWriter',
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'private' }
WebPColorWriter >> cost: factors forRows: firstRow to: lastRow columns: firstColumn to: lastColumn [
	"The green and the alpha do not change, so they are not counted."

	| sum |
	sum := 0.
	firstRow to: lastRow do: [ :row |
		| start stop |
		start := row * width + firstColumn + 1.
		stop := row * width + lastColumn + 1.
		self transform: factors from: start to: stop.
		start to: stop do: [ :index |
			| pixel |
			pixel := result at: index.
			sum := sum + (costs at: (pixel bitAnd: 255) + 1) + (costs at: ((pixel bitShift: -16) bitAnd: 255) + 1) ] ].
	^ sum
]

{ #category : 'private' }
WebPColorWriter >> factor: anInteger over: another [
	another = 0 ifTrue: [ ^ 0 ].
	^ ((anInteger * 32 / another) rounded max: -128) min: 127
]

{ #category : 'private' }
WebPColorWriter >> factorsForRows: firstRow to: lastRow columns: firstColumn to: lastColumn [
	"The factors from green to red, green to blue, and red to blue. The sums are those of the method of least squares: one equation for the red, two for the blue."

	| gg gr gb rr rb determinant |
	gg := gr := gb := rr := rb := 0.
	firstRow to: lastRow do: [ :row |
		row * width + firstColumn + 1 to: row * width + lastColumn + 1 do: [ :index |
			| pixel red green blue |
			pixel := pixels at: index.
			red := ((pixel bitShift: -16) + 128 bitAnd: 255) - 128.
			green := ((pixel bitShift: -8) + 128 bitAnd: 255) - 128.
			blue := (pixel + 128 bitAnd: 255) - 128.
			gg := green * green + gg.
			gr := green * red + gr.
			gb := green * blue + gb.
			rr := red * red + rr.
			rb := red * blue + rb ] ].
	gg = 0 ifTrue: [ ^ { 0. 0. (self factor: rb over: rr) } ].
	determinant := gg * rr - (gr * gr).
	determinant = 0 ifTrue: [ ^ { (self factor: gr over: gg). (self factor: gb over: gg). 0 } ].
	^ {
		  (self factor: gr over: gg).
		  (self factor: gb * rr - (rb * gr) over: determinant).
		  (self factor: rb * gg - (gb * gr) over: determinant) }
]

{ #category : 'private' }
WebPColorWriter >> transform: factors from: start to: stop [
	| greenToRed greenToBlue redToBlue |
	greenToRed := factors first.
	greenToBlue := factors second.
	redToBlue := factors third.
	start to: stop do: [ :index |
		| pixel red green blue |
		pixel := pixels at: index.
		red := (pixel bitShift: -16) bitAnd: 255.
		green := ((pixel bitShift: -8) + 128 bitAnd: 255) - 128.
		blue := (pixel bitAnd: 255) - (green * greenToBlue bitShift: -5)
		        - (((red + 128 bitAnd: 255) - 128) * redToBlue bitShift: -5).
		result at: index put: (pixel bitAnd: 16rFF00FF00)
			+ ((red - (green * greenToRed bitShift: -5) bitAnd: 255) bitShift: 16) + (blue bitAnd: 255) ]
]

{ #category : 'private' }
WebPColorWriter >> transformRows: firstRow to: lastRow columns: firstColumn to: lastColumn [
	"RFC 9649, section 3.5.2: a factor is a signed byte, in parts of 32."

	| factors |
	factors := self factorsForRows: firstRow to: lastRow columns: firstColumn to: lastColumn.
	(factors allSatisfy: [ :each | each = 0 ]) ifFalse: [
		(self cost: factors forRows: firstRow to: lastRow columns: firstColumn to: lastColumn)
		< (self cost: #( 0 0 0 ) forRows: firstRow to: lastRow columns: firstColumn to: lastColumn)
			ifFalse: [ factors := #( 0 0 0 ) ] ].
	firstRow to: lastRow do: [ :row |
		self transform: factors from: row * width + firstColumn + 1 to: row * width + lastColumn + 1 ].
	^ 16rFF000000 + ((factors third bitAnd: 255) bitShift: 16) + ((factors second bitAnd: 255) bitShift: 8)
	  + (factors first bitAnd: 255)
]

{ #category : 'private' }
WebPColorWriter >> type [
	^ 1
]
