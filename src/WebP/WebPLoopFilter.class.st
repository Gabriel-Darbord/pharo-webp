"
I smooth the edges between the blocks of a lossy image, which the compression makes visible (RFC 6386, section 15). I work on a row of macroblocks after it is predicted whole.

The image chooses one of my subclasses. The level of a macroblock says how much is smoothed, and it gives my three limits.

	| header |
	header := WebPLossyHeader on: (WebPImage fromFileNamed: 'photo.webp') frames first imageChunk.
	header readFrameHeader.
	WebPLoopFilter for: header planes: #( 16 8 8 )
"
Class {
	#name : 'WebPLoopFilter',
	#superclass : 'Object',
	#instVars : [
		'planes',
		'sharpness',
		'interior',
		'limit',
		'threshold'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'instance creation' }
WebPLoopFilter class >> for: aLossyHeader planes: aCollection [
	"The filter that the header names."

	^ (aLossyHeader usesSimpleFilter
		   ifTrue: [ WebPSimpleLoopFilter ]
		   ifFalse: [ WebPNormalLoopFilter ]) planes: aCollection sharpness: aLossyHeader sharpness
]

{ #category : 'instance creation' }
WebPLoopFilter class >> planes: aCollection sharpness: anInteger [
	"The planes are the luma and the two chromas."

	^ self new
		  setPlanes: aCollection sharpness: anInteger;
		  yourself
]

{ #category : 'filtering' }
WebPLoopFilter >> filterColumn: aColumn row: aRow level: aLevel inner: hasInnerEdges [
	"RFC 6386, section 15.1: the left edge, the vertical edges inside, the edge above, then the horizontal edges inside. The borders of the image are left alone."

	aLevel = 0 ifTrue: [ ^ self ].
	self setLevel: aLevel.
	aColumn > 0 ifTrue: [
		self planesAt: aColumn do: [ :plane :start |
			self filterMacroblockEdgeOf: plane samples from: start across: 1 along: plane stride count: plane size ] ].
	hasInnerEdges ifTrue: [
		self planesAt: aColumn do: [ :plane :start |
			4 to: plane size - 4 by: 4 do: [ :offset |
				self filterInnerEdgeOf: plane samples from: start + offset across: 1 along: plane stride count: plane size ] ] ].
	aRow > 0 ifTrue: [
		self planesAt: aColumn do: [ :plane :start |
			self filterMacroblockEdgeOf: plane samples from: start across: plane stride along: 1 count: plane size ] ].
	hasInnerEdges ifTrue: [
		self planesAt: aColumn do: [ :plane :start |
			4 to: plane size - 4 by: 4 do: [ :offset |
				self
					filterInnerEdgeOf: plane samples
					from: start + (offset * plane stride)
					across: plane stride
					along: 1
					count: plane size ] ] ]
]

{ #category : 'private' }
WebPLoopFilter >> filterInnerEdgeOf: samples from: start across: across along: along count: count [
	"Smooth an edge between two blocks of a macroblock. Across is the step from one side to the other, and along is the step to the next place of the edge."

	self subclassResponsibility
]

{ #category : 'private' }
WebPLoopFilter >> filterMacroblockEdgeOf: samples from: start across: across along: along count: count [
	"Smooth an edge between two macroblocks."

	self subclassResponsibility
]

{ #category : 'private' }
WebPLoopFilter >> planesAt: aColumn do: aBlock [
	"Evaluate the block for each plane that I change, with the index of the first sample of the macroblock."

	planes do: [ :plane | aBlock value: plane value: (plane startOfLine: 0) + (aColumn * plane size) ]
]

{ #category : 'private' }
WebPLoopFilter >> setLevel: aLevel [
	"RFC 6386, sections 15.2 and 15.3. For the edges of a macroblock, the limit is larger by 4."

	interior := aLevel.
	sharpness > 0 ifTrue: [
		interior := interior bitShift: (sharpness > 4 ifTrue: [ -2 ] ifFalse: [ -1 ]).
		interior := interior min: 9 - sharpness ].
	interior := interior max: 1.
	limit := aLevel * 2 + interior.
	threshold := aLevel >= 40 ifTrue: [ 2 ] ifFalse: [ aLevel >= 15 ifTrue: [ 1 ] ifFalse: [ 0 ] ]
]

{ #category : 'initialization' }
WebPLoopFilter >> setPlanes: aCollection sharpness: anInteger [
	planes := aCollection.
	sharpness := anInteger
]
