"
I receive the rows of the transparency of a lossy image and put them in its pixels. A row comes as a Bitmap, and the value of a pixel is in its green, where the lossless format keeps it.

A value can be stored as the difference with a prediction from its neighbours (RFC 9649, section 2.7.1.2). I add the prediction: the filter 1 takes the value on the left, 2 the one above, and 3 both of them less the one between. The filter 0 takes nothing.

	| store |
	store := WebPPixelStore width: 2 height: 1 startingWith: 100.
	store nextRow: (Bitmap with: 16rFF0000 with: 16r00FF00).
	(WebPAlphaMerger on: store filter: 0) nextRow: (Bitmap with: 16r8000 with: 16rFF00).
	store bits
"
Class {
	#name : 'WebPAlphaMerger',
	#superclass : 'Object',
	#instVars : [
		'bits',
		'width',
		'filter',
		'current',
		'previous',
		'rowStart'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'instance creation' }
WebPAlphaMerger class >> on: aStore filter: anInteger [
	^ self new
		  setStore: aStore filter: anInteger;
		  yourself
]

{ #category : 'private' }
WebPAlphaMerger >> addAbove [
	1 to: width do: [ :column |
		current at: column put: ((current at: column) + (previous at: column) bitAnd: 255) ]
]

{ #category : 'private' }
WebPAlphaMerger >> addGradient [
	| left corner |
	corner := previous first.
	left := current first + corner bitAnd: 255.
	current at: 1 put: left.
	2 to: width do: [ :column |
		| above prediction |
		above := previous at: column.
		prediction := left + above - corner.
		prediction := prediction < 0 ifTrue: [ 0 ] ifFalse: [ prediction > 255 ifTrue: [ 255 ] ifFalse: [ prediction ] ].
		left := (current at: column) + prediction bitAnd: 255.
		current at: column put: left.
		corner := above ]
]

{ #category : 'private' }
WebPAlphaMerger >> addLeft [
	| left |
	left := current first.
	2 to: width do: [ :column |
		left := (current at: column) + left bitAnd: 255.
		current at: column put: left ]
]

{ #category : 'private' }
WebPAlphaMerger >> addPrediction [
	"The first value of the image is predicted as 0. The others of the first row are predicted from the left, and the first value of each other row from above, whatever the filter is."

	filter = 0 ifTrue: [ ^ self ].
	rowStart = 0 ifTrue: [ ^ self addLeft ].
	filter = 1 ifTrue: [
		current at: 1 put: (current first + previous first bitAnd: 255).
		^ self addLeft ].
	filter = 2 ifTrue: [ ^ self addAbove ].
	self addGradient
]

{ #category : 'adding' }
WebPAlphaMerger >> nextRow: aBitmap [
	| swap |
	1 to: width do: [ :column |
		current at: column put: (((aBitmap at: column) bitShift: -8) bitAnd: 255) ].
	self addPrediction.
	1 to: width do: [ :column |
		bits
			at: rowStart + column
			put: ((bits at: rowStart + column) bitAnd: 16rFFFFFF) + ((current at: column) bitShift: 24) ].
	rowStart := rowStart + width.
	swap := previous.
	previous := current.
	current := swap
]

{ #category : 'initialization' }
WebPAlphaMerger >> setStore: aStore filter: anInteger [
	bits := aStore bits.
	width := aStore width.
	filter := anInteger.
	rowStart := 0.
	current := ByteArray new: width.
	previous := ByteArray new: width
]
