"
I count how often each symbol is used in a part of an image, for the five alphabets of RFC 9649, section 3.7.1. From this I tell how many bits the part takes, without writing it.

The green alphabet also has the lengths of the copies, and the colours of the cache.

	(WebPSymbolCounts cacheSize: 0)
		addPixels: (Bitmap with: 16rFF000000 with: 16rFFFFFFFF) from: 1 to: 2;
		bits
"
Class {
	#name : 'WebPSymbolCounts',
	#superclass : 'Object',
	#instVars : [
		'green',
		'red',
		'blue',
		'alpha',
		'distance'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
WebPSymbolCounts class >> cacheSize: anInteger [
	"The number of colours in the cache."

	^ self new
		  setCacheSize: anInteger;
		  yourself
]

{ #category : 'prefix coding' }
WebPSymbolCounts class >> prefixOf: anInteger [
	"RFC 9649, section 3.5.2.2: a length or a distance is written as a symbol and some extra bits. Answer the symbol, and the number of extra bits."

	| bits |
	anInteger < 5 ifTrue: [ ^ { (anInteger - 1). 0 } ].
	bits := (anInteger - 1) highBit - 2.
	^ { ((bits + 1) * 2 + (((anInteger - 1) bitShift: 0 - bits) bitAnd: 1)). bits }
]

{ #category : 'counting' }
WebPSymbolCounts >> add: aWebPSymbolCounts [
	self alphabets with: aWebPSymbolCounts alphabets do: [ :mine :other |
		1 to: mine size do: [ :index | mine at: index put: (mine at: index) + (other at: index) ] ]
]

{ #category : 'counting' }
WebPSymbolCounts >> addCopyOfLength: aLength distance: aDistanceCode [
	| index |
	index := (self class prefixOf: aLength) first + 257.
	green at: index put: (green at: index) + 1.
	index := (self class prefixOf: aDistanceCode) first + 1.
	distance at: index put: (distance at: index) + 1
]

{ #category : 'counting' }
WebPSymbolCounts >> addPixels: pixels cached: places from: start to: stop [
	"The places tell which pixels are in the colour cache."

	start to: stop do: [ :position |
		| place |
		place := places at: position.
		place = 0
			ifTrue: [ self addPixels: pixels from: position to: position ]
			ifFalse: [ green at: 280 + place put: (green at: 280 + place) + 1 ] ]
]

{ #category : 'counting' }
WebPSymbolCounts >> addPixels: pixels from: start to: stop [
	start to: stop do: [ :position |
		| pixel index |
		pixel := pixels at: position.
		index := ((pixel bitShift: -8) bitAnd: 255) + 1.
		green at: index put: (green at: index) + 1.
		index := ((pixel bitShift: -16) bitAnd: 255) + 1.
		red at: index put: (red at: index) + 1.
		index := (pixel bitAnd: 255) + 1.
		blue at: index put: (blue at: index) + 1.
		index := (pixel bitShift: -24) + 1.
		alpha at: index put: (alpha at: index) + 1 ]
]

{ #category : 'accessing' }
WebPSymbolCounts >> alphabets [
	"In the order of the file."

	^ { green. red. blue. alpha. distance }
]

{ #category : 'measuring' }
WebPSymbolCounts >> bits [
	"About how many bits the codes and the symbols take. The extra bits of the copies are left out, because they are the same whatever the codes are."

	^ self alphabets sum: [ :each | self bitsOf: each ]
]

{ #category : 'private' }
WebPSymbolCounts >> bitsOf: counts [
	"The entropy, and what the code itself takes: about three bits for each symbol in use."

	| sum total used |
	sum := 0.0.
	total := 0.
	used := 0.
	1 to: counts size do: [ :index |
		| count |
		count := counts at: index.
		count = 0 ifFalse: [
			used := used + 1.
			total := total + count.
			sum := count * count ln + sum ] ].
	used < 2 ifTrue: [ ^ 12 ].
	^ (total * total ln - sum) * 1.4426950408889634 + (used * 3.5) + 40
]

{ #category : 'private' }
WebPSymbolCounts >> bitsOf: counts and: others [
	| sum total used |
	sum := 0.0.
	total := 0.
	used := 0.
	1 to: counts size do: [ :index |
		| count |
		count := (counts at: index) + (others at: index).
		count = 0 ifFalse: [
			used := used + 1.
			total := total + count.
			sum := count * count ln + sum ] ].
	used < 2 ifTrue: [ ^ 12 ].
	^ (total * total ln - sum) * 1.4426950408889634 + (used * 3.5) + 40
]

{ #category : 'measuring' }
WebPSymbolCounts >> bitsWith: aWebPSymbolCounts [
	"The bits for both parts together."

	| total |
	total := 0.
	self alphabets with: aWebPSymbolCounts alphabets do: [ :mine :other |
		total := total + (self bitsOf: mine and: other) ].
	^ total
]

{ #category : 'measuring' }
WebPSymbolCounts >> bitsWithCosts: anArray [
	"The bits of the symbols, when the codes are given: an array of bits for each alphabet."

	| total |
	total := 0.
	self alphabets with: anArray do: [ :counts :costs |
		1 to: counts size do: [ :index |
			| count |
			count := counts at: index.
			count = 0 ifFalse: [ total := count * (costs at: index) + total ] ] ].
	^ total
]

{ #category : 'copying' }
WebPSymbolCounts >> copyEmpty [
	"The same alphabets, without any count."

	^ self class cacheSize: green size - 280
]

{ #category : 'measuring' }
WebPSymbolCounts >> costs [
	"For each alphabet, the bits that each symbol takes. A symbol that is not used yet would take a few more than the rarest one."

	^ self alphabets collect: [ :counts |
		  | all |
		  all := (counts sum max: 1) log: 2.
		  counts collect: [ :count | count = 0 ifTrue: [ all + 2 ] ifFalse: [ all - (count log: 2) ] ] ]
]

{ #category : 'initialization' }
WebPSymbolCounts >> setCacheSize: anInteger [
	green := Array new: 256 + 24 + anInteger withAll: 0.
	red := Array new: 256 withAll: 0.
	blue := Array new: 256 withAll: 0.
	alpha := Array new: 256 withAll: 0.
	distance := Array new: 40 withAll: 0
]
