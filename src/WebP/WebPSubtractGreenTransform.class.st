"
I add the green of each pixel to its red and its blue (RFC 9649, section 4.3).

	| row |
	row := Bitmap with: 16rFF102030.
	WebPSubtractGreenTransform new
		width: 1 height: 1;
		invertRow: row at: 0.
	row first printStringHex
"
Class {
	#name : 'WebPSubtractGreenTransform',
	#superclass : 'WebPTransform',
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'accessing' }
WebPSubtractGreenTransform class >> type [
	^ 2
]

{ #category : 'inverting' }
WebPSubtractGreenTransform >> invertRow: aBitmap at: aRowIndex [
	1 to: width do: [ :index |
		| pixel |
		pixel := aBitmap at: index.
		aBitmap at: index put: (pixel bitAnd: 16rFF00FF00)
			+ ((pixel bitAnd: 16rFF00FF) + (((pixel bitShift: -8) bitAnd: 255) * 16r10001) bitAnd: 16rFF00FF) ]
]
