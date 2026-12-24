"
I choose which tiles of an image share a group of prefix codes (RFC 9649, section 3.7.2.2).

I start with groups of tiles that have about the same number of bits. Then each tile goes to the group whose codes suit it best, a few times. At last I join two groups as long as this makes the file smaller.

	| dark light |
	dark := WebPSymbolCounts cacheSize: 0.
	dark addPixels: (Bitmap new: 100) from: 1 to: 100.
	light := WebPSymbolCounts cacheSize: 0.
	light addPixels: ((Bitmap new: 100) atAllPut: 16rFFFFFFFF; yourself) from: 1 to: 100.
	(WebPTileGrouper on: { dark. light. dark })
		group;
		groupOfTile
"
Class {
	#name : 'WebPTileGrouper',
	#superclass : 'Object',
	#instVars : [
		'tiles',
		'groups',
		'owners'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'constants' }
WebPTileGrouper class >> mostGroups [
	^ 32
]

{ #category : 'instance creation' }
WebPTileGrouper class >> on: anArray [
	"Each tile is a WebPSymbolCounts."

	^ self new
		  setTiles: anArray;
		  yourself
]

{ #category : 'private' }
WebPTileGrouper >> assign: numbers [
	"Each tile has the number of its group. Add up the tiles of a group. A number without tiles has no group."

	| groupOfNumber |
	groupOfNumber := Dictionary new.
	owners := numbers collect: [ :each |
		          groupOfNumber at: each ifAbsentPut: [ tiles first copyEmpty ] ].
	owners with: tiles do: [ :group :tile | group add: tile ].
	groups := groupOfNumber values asOrderedCollection
]

{ #category : 'grouping' }
WebPTileGrouper >> group [
	self startGroups.
	3 timesRepeat: [ self moveTiles ].
	self joinGroups
]

{ #category : 'accessing' }
WebPTileGrouper >> groupOfTile [
	"For each tile the index of its group."

	^ owners collect: [ :each | groups identityIndexOf: each ]
]

{ #category : 'accessing' }
WebPTileGrouper >> groups [
	"The groups are a WebPSymbolCounts each."

	^ groups
]

{ #category : 'private' }
WebPTileGrouper >> joinGroups [
	"Join the two groups that save the most, again and again. A pair is an array of the saved bits and the two groups."

	| pairs best |
	pairs := OrderedCollection new.
	groups doWithIndex: [ :each :index |
		pairs addAll: (self pairsOf: each with: (groups first: index - 1)) ].
	[
	pairs isNotEmpty and: [
		best := pairs detectMax: [ :each | each first ].
		best first > 0 ] ] whileTrue: [
		| kept gone |
		kept := best second.
		gone := best third.
		kept add: gone.
		groups removeAllSuchThat: [ :each | each == gone ].
		owners := owners collect: [ :each | each == gone ifTrue: [ kept ] ifFalse: [ each ] ].
		pairs removeAllSuchThat: [ :each |
			(each last: 2) anySatisfy: [ :group | group == kept or: [ group == gone ] ] ].
		pairs addAll: (self pairsOf: kept with: (groups reject: [ :each | each == kept ])) ]
]

{ #category : 'private' }
WebPTileGrouper >> moveTiles [
	"Give each tile to the group whose codes write it with the fewest bits."

	| costs |
	costs := groups collect: [ :each | each costs ].
	self assign: (tiles collect: [ :tile |
			 | bits |
			 bits := costs collect: [ :each | tile bitsWithCosts: each ].
			 bits indexOf: bits min ])
]

{ #category : 'private' }
WebPTileGrouper >> pairsOf: aGroup with: aCollection [
	"Pairs that save nothing are left out."

	| bits |
	bits := aGroup bits.
	^ aCollection
		  collect: [ :each | { (bits + each bits - (aGroup bitsWith: each)). aGroup. each } ]
		  thenSelect: [ :each | each first > 0 ]
]

{ #category : 'initialization' }
WebPTileGrouper >> setTiles: anArray [
	tiles := anArray
]

{ #category : 'private' }
WebPTileGrouper >> startGroups [
	| size bits numbers |
	size := (tiles size // 8 min: self class mostGroups) max: 1.
	bits := tiles collect: [ :each | each bits ].
	numbers := Array new: tiles size.
	((1 to: tiles size) asArray sort: [ :a :b | (bits at: a) <= (bits at: b) ]) withIndexDo: [ :tile :index |
		numbers at: tile put: (index - 1) * size // tiles size + 1 ].
	self assign: numbers
]
