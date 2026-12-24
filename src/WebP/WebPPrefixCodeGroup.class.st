"
I am the five prefix codes that a block of pixels uses (RFC 9649, section 3.7.1). The green one also holds the lengths of the back references and the places in the colour cache.

I am made by WebPEntropyCodedImage.

	| code |
	code := WebPPrefixCode withSymbol: 7 shift: 0.
	(WebPPrefixCodeGroup withCodes: { code. code. code. code. code }) green
"
Class {
	#name : 'WebPPrefixCodeGroup',
	#superclass : 'Object',
	#instVars : [
		'green',
		'red',
		'blue',
		'alpha',
		'distance'
	],
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'instance creation' }
WebPPrefixCodeGroup class >> withCodes: anArray [
	"The codes are in the order of the file: green, red, blue, alpha and distance."

	^ self new
		  setCodes: anArray;
		  yourself
]

{ #category : 'accessing' }
WebPPrefixCodeGroup >> alpha [
	^ alpha
]

{ #category : 'accessing' }
WebPPrefixCodeGroup >> blue [
	^ blue
]

{ #category : 'accessing' }
WebPPrefixCodeGroup >> constantColors [
	"The red, blue and alpha of all the pixels, when each has only one value. Otherwise nil."

	| entries |
	entries := { red singleEntry. blue singleEntry. alpha singleEntry }.
	^ (entries includes: nil) ifTrue: [ nil ] ifFalse: [ entries sum bitShift: -5 ]
]

{ #category : 'accessing' }
WebPPrefixCodeGroup >> constantPixel [
	"The value of all the pixels, when they take no bit. Otherwise nil."

	| entry |
	entry := green singleEntry ifNil: [ ^ nil ].
	entry >= (65536 bitShift: 5) ifTrue: [ ^ nil ].
	^ self constantColors ifNotNil: [ :colors | colors + (entry bitShift: -5) ]
]

{ #category : 'accessing' }
WebPPrefixCodeGroup >> distance [
	^ distance
]

{ #category : 'accessing' }
WebPPrefixCodeGroup >> green [
	^ green
]

{ #category : 'accessing' }
WebPPrefixCodeGroup >> red [
	^ red
]

{ #category : 'initialization' }
WebPPrefixCodeGroup >> setCodes: anArray [
	green := anArray first.
	red := anArray at: 2.
	blue := anArray at: 3.
	alpha := anArray at: 4.
	distance := anArray at: 5
]
