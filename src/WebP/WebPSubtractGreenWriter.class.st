"
I subtract the green of each pixel from its red and its blue (RFC 9649, section 3.5.3). The three are often alike.

	((WebPSubtractGreenWriter on: WebPBitWriter new) apply: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite)) pixels first printStringHex
"
Class {
	#name : 'WebPSubtractGreenWriter',
	#superclass : 'WebPTransformWriter',
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'transforming' }
WebPSubtractGreenWriter >> apply: aRaster [
	| pixels result |
	self writeType: 2.
	pixels := aRaster pixels.
	result := Bitmap new: aRaster size.
	1 to: aRaster size do: [ :index |
		| pixel green |
		pixel := pixels at: index.
		green := (pixel bitShift: -8) bitAnd: 255.
		result at: index put: (pixel bitAnd: 16rFF00FF00)
			+ ((pixel bitAnd: 16rFF00FF) + 16r1000100 - (green * 16r10001) bitAnd: 16rFF00FF) ].
	^ aRaster withPixels: result
]
