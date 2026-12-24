"
I add to the red a part of the green, and to the blue a part of the green and a part of the red (RFC 9649, section 4.2). The three factors of a block are the red, the green and the blue of its parameter.

	| row |
	row := Bitmap with: 16rFF102030.
	WebPColorTransform new
		invertRow: row from: 1 to: 1 greenToRed: 32 greenToBlue: 0 redToBlue: 0.
	row first printStringHex
"
Class {
	#name : 'WebPColorTransform',
	#superclass : 'WebPBlockTransform',
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'accessing' }
WebPColorTransform class >> type [
	^ 1
]

{ #category : 'inverting' }
WebPColorTransform >> invertRow: aBitmap at: aRowIndex [
	self parametersFrom: 1 at: aRowIndex do: [ :factors :start :stop |
		self
			invertRow: aBitmap
			from: start
			to: stop
			greenToRed: (self signed: (factors bitAnd: 255))
			greenToBlue: (self signed: ((factors bitShift: -8) bitAnd: 255))
			redToBlue: (self signed: ((factors bitShift: -16) bitAnd: 255)) ]
]

{ #category : 'private' }
WebPColorTransform >> invertRow: aBitmap from: start to: stop greenToRed: greenToRed greenToBlue: greenToBlue redToBlue: redToBlue [
	"RFC 9649, section 4.2: ColorTransformDelta. The factors and the components are signed numbers of 8 bits."

	start to: stop do: [ :index |
		| pixel green red blue |
		pixel := aBitmap at: index.
		green := (((pixel bitShift: -8) bitAnd: 255) bitXor: 128) - 128.
		red := (pixel bitShift: -16) + (greenToRed * green bitShift: -5) bitAnd: 255.
		blue := pixel + (greenToBlue * green bitShift: -5)
		        + (redToBlue * ((red bitXor: 128) - 128) bitShift: -5) bitAnd: 255.
		aBitmap at: index put: (pixel bitAnd: 16rFF00FF00) + (red bitShift: 16) + blue ]
]

{ #category : 'private' }
WebPColorTransform >> signed: aByte [
	^ (aByte bitXor: 128) - 128
]
