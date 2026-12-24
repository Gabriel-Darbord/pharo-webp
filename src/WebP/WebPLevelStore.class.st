"
I keep the levels of all the blocks of an image, until it is known which probabilities are the best to write them.

Each block has one number for its type, its context, its first and its last place, and then one number for each level. The numbers have 16 bits. They are in pages, and a block is never cut by the end of a page.

	WebPLevelStore new
		addType: 3 context: 0 first: 0 end: 2 levels: #( 5 -1 ) from: 0;
		blocksDo: [ :page :position | page at: position ]
"
Class {
	#name : 'WebPLevelStore',
	#superclass : 'Object',
	#instVars : [
		'pages',
		'page',
		'position'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'constants' }
WebPLevelStore class >> bias [
	"What is added to a level, so that it is not negative."

	^ 2048
]

{ #category : 'constants' }
WebPLevelStore class >> pageSize [

	^ 65536
]

{ #category : 'adding' }
WebPLevelStore >> addType: aType context: aContext first: aFirst end: anEnd levels: levels from: aBase [
	"Remember a block. The levels are in the order of the zigzag, and the one with the number 0 is just after the base. The end is the place after the last level that is not 0, or the first place when there is none. Answer the index of the block in my page."

	| start |
	position + 18 > page size ifTrue: [ self startPage ].
	start := position.
	page at: position put: 1024 + (anEnd bitShift: 5) + (aFirst bitShift: 4) + (aContext bitShift: 2) + aType.
	aFirst + 1 to: anEnd do: [ :index |
			position := position + 1.
			page at: position put: (levels at: aBase + index) + 2048 ].
	position := position + 1.
	^ start
]

{ #category : 'enumerating' }
WebPLevelStore >> blocksDo: aBlock [
	"Evaluate the block with a page and the index of a block in it, for each block in the order in which they came."

	pages do: [ :each |
			| index description |
			index := 1.
			[ (description := each at: index) = 0 ] whileFalse: [
					aBlock value: each value: index.
					index := index + 1 + ((description bitShift: -5) bitAnd: 31) - ((description bitShift: -4) bitAnd: 1) ] ]
]

{ #category : 'initialization' }
WebPLevelStore >> initialize [

	super initialize.
	pages := OrderedCollection new.
	self startPage
]

{ #category : 'accessing' }
WebPLevelStore >> page [
	"The page of the last block."

	^ page
]

{ #category : 'private' }
WebPLevelStore >> startPage [
	"A number of 0 ends a page: no block starts with it, see addType:context:first:end:levels:from:."

	page := DoubleByteArray new: self class pageSize.
	pages add: page.
	position := 1
]
