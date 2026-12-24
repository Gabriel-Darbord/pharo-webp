"
I replace the green of each pixel by a colour of a table (RFC 9649, section 4.4). When the table has 16 colours or fewer, one pixel of the file holds 2, 4 or 8 pixels of the image, and the rows get longer when I undo them.

	| row |
	row := Bitmap with: 2r10 << 8 with: 0.
	WebPColorIndexingTransform new
		width: 2 height: 1;
		setColors: (Bitmap with: 16rFF000000 with: 16r00FFFFFF);
		invertRow: row at: 0.
	row second printStringHex
"
Class {
	#name : 'WebPColorIndexingTransform',
	#superclass : 'WebPTransform',
	#instVars : [
		'colors',
		'indexBits'
	],
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'accessing' }
WebPColorIndexingTransform class >> type [
	^ 3
]

{ #category : 'private' }
WebPColorIndexingTransform >> invertPackedRow: aBitmap [
	"The first pixel is in the lowest bits. The row gets longer in place, so the work starts at its end, where nothing is overwritten that is still needed."

	| pixelsPerWord mask |
	pixelsPerWord := 8 // indexBits.
	mask := (1 bitShift: indexBits) - 1.
	width - 1 // pixelsPerWord to: 0 by: -1 do: [ :packedIndex |
		| packed first |
		packed := (aBitmap at: packedIndex + 1) bitShift: -8.
		first := packedIndex * pixelsPerWord.
		0 to: (pixelsPerWord min: width - first) - 1 do: [ :index |
			aBitmap
				at: first + index + 1
				put: (colors at: ((packed bitShift: 0 - (index * indexBits)) bitAnd: mask) + 1) ] ]
]

{ #category : 'private' }
WebPColorIndexingTransform >> invertRow: aBitmap [
	1 to: width do: [ :index |
		aBitmap at: index put: (colors at: (((aBitmap at: index) bitShift: -8) bitAnd: 255) + 1) ]
]

{ #category : 'inverting' }
WebPColorIndexingTransform >> invertRow: aBitmap at: aRowIndex [
	indexBits = 8 ifTrue: [ ^ self invertRow: aBitmap ].
	self invertPackedRow: aBitmap
]

{ #category : 'reading' }
WebPColorIndexingTransform >> readFrom: aLosslessDecoder [
	| size table |
	size := (aLosslessDecoder reader bits: 8) + 1.
	table := aLosslessDecoder readSubImageOfWidth: size height: 1.
	self setColors: table
]

{ #category : 'initialization' }
WebPColorIndexingTransform >> setColors: aBitmap [
	"Each colour is stored as the difference with the one before it. An index that is not in the table gives a transparent black pixel, so the table always has as many colours as there are indexes."

	| size color |
	size := aBitmap size.
	indexBits := size <= 2 ifTrue: [ 1 ] ifFalse: [
		             size <= 4 ifTrue: [ 2 ] ifFalse: [ size <= 16 ifTrue: [ 4 ] ifFalse: [ 8 ] ] ].
	colors := Bitmap new: (1 bitShift: indexBits).
	color := 0.
	1 to: size do: [ :index |
		| difference |
		difference := aBitmap at: index.
		color := ((color bitAnd: 16rFF00FF00) + (difference bitAnd: 16rFF00FF00) bitAnd: 16rFF00FF00)
		         + ((color bitAnd: 16rFF00FF) + (difference bitAnd: 16rFF00FF) bitAnd: 16rFF00FF).
		colors at: index put: color ]
]

{ #category : 'accessing' }
WebPColorIndexingTransform >> storedWidth [
	"RFC 9649, section 4.4: DIV_ROUND_UP."

	^ width * indexBits + 7 // 8
]
