"
I replace the colours of a raster that has at most 256 of them by their place in a list. When there are few colours, one pixel holds the places of two, four or eight (RFC 9649, section 3.5.4).

	((WebPPaletteWriter on: WebPBitWriter new) apply: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite)) width
"
Class {
	#name : 'WebPPaletteWriter',
	#superclass : 'WebPTransformWriter',
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'testing' }
WebPPaletteWriter class >> canApplyTo: aRaster [
	^ (self colorsOf: aRaster) isNotNil
]

{ #category : 'private' }
WebPPaletteWriter class >> colorsOf: aRaster [
	"The colours of the raster in order, or nil when there are more than 256. Neighbours are often the same, so only the changes are looked at."

	| colors pixels previous |
	colors := Set new.
	pixels := aRaster pixels.
	1 to: aRaster size do: [ :index |
		| pixel |
		pixel := pixels at: index.
		pixel = previous ifFalse: [
			colors add: pixel.
			colors size > 256 ifTrue: [ ^ nil ].
			previous := pixel ] ].
	^ colors asArray sort
]

{ #category : 'transforming' }
WebPPaletteWriter >> apply: aRaster [
	"RFC 9649, section 3.5.4: the list of the colours is an image of one row, where each colour is the difference with the one before."

	| colors places differences |
	colors := self class colorsOf: aRaster.
	self writeType: 3.
	writer bits: colors size - 1 count: 8.
	differences := Bitmap new: colors size.
	places := Dictionary new.
	colors withIndexDo: [ :color :index |
		differences at: index put: (self difference: color with: (index = 1 ifTrue: [ 0 ] ifFalse: [ colors at: index - 1 ])).
		places at: color put: index - 1 ].
	(WebPEntropyCodedWriter
		 on: (WebPRaster pixels: differences width: colors size height: 1)
		 writer: writer) writeSubImage.
	^ self bundle: aRaster places: places
]

{ #category : 'private' }
WebPPaletteWriter >> bundle: aRaster places: places [
	"RFC 9649, section 3.5.4: with 2 colours, 8 pixels go in one. With 4 colours it is 4 pixels, and with 16 it is 2. The places are in the green, the first pixel in the lowest bits."

	| bundle bits width result pixels index |
	bundle := places size <= 2
		          ifTrue: [ 8 ]
		          ifFalse: [ places size <= 4 ifTrue: [ 4 ] ifFalse: [ places size <= 16 ifTrue: [ 2 ] ifFalse: [ 1 ] ] ].
	bits := 8 // bundle.
	width := aRaster width + bundle - 1 // bundle.
	result := Bitmap new: width * aRaster height.
	pixels := aRaster pixels.
	index := 0.
	0 to: aRaster height - 1 do: [ :y |
		| previous place |
		0 to: aRaster width - 1 do: [ :x |
			| pixel target |
			pixel := pixels at: (index := index + 1).
			pixel = previous ifFalse: [
				place := places at: pixel.
				previous := pixel ].
			target := y * width + (x // bundle) + 1.
			result at: target put: (result at: target) + (place bitShift: x \\ bundle * bits + 8) ] ].
	1 to: result size do: [ :each | result at: each put: (result at: each) + 16rFF000000 ].
	^ WebPRaster pixels: result width: width height: aRaster height
]

{ #category : 'private' }
WebPPaletteWriter >> difference: aPixel with: another [
	"Each of the four bytes on its own, modulo 256."

	^ ((aPixel bitAnd: 16rFF00FF00) + 16r1000000000 + 16rFF00FF - (another bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
	  + ((aPixel bitAnd: 16rFF00FF) + 16r1000100 - (another bitAnd: 16rFF00FF) bitAnd: 16rFF00FF)
]
