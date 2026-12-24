"
I walk through the tree of the tokens, which are how a lossy image writes its coefficients (RFC 6386, section 13.2). For each decision in the tree I send bit:node: or bit:probability:, and my subclasses say what is done with it: one writes the bit, one counts it, and one adds up what it costs.

A coefficient that is divided by its factor is called a level here.

	WebPTokenCoder subclasses
"
Class {
	#name : 'WebPTokenCoder',
	#superclass : 'Object',
	#instVars : [
		'bandOffsets'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'private' }
WebPTokenCoder >> bit: aBit node: aNode [
	"A decision whose probability is at this index in the table of probabilities."

	self subclassResponsibility
]

{ #category : 'private' }
WebPTokenCoder >> bit: aBit probability: probability [
	"A decision whose probability is always the same."

	self subclassResponsibility
]

{ #category : 'coding' }
WebPTokenCoder >> codeBlockAt: aPosition of: aPage [
	"Code a block of a WebPLevelStore. After a level of 0 no block ends, so the first decision is left out there (RFC 6386, section 13.2)."

	| description type index end position level node |
	description := aPage at: aPosition.
	type := (description bitAnd: 3) * 264.
	index := (description bitShift: -4) bitAnd: 1.
	end := (description bitShift: -5) bitAnd: 31.
	position := aPosition + 1 - index.
	node := type + (bandOffsets at: index + 1) + (((description bitShift: -2) bitAnd: 3) * 11).
	[ index < end ] whileTrue: [
			self bit: 1 node: node + 1.
			[ (level := (aPage at: position + index) - WebPLevelStore bias) = 0 ] whileTrue: [
					self bit: 0 node: node + 2.
					index := index + 1.
					node := type + (bandOffsets at: index + 1) ].
			self bit: 1 node: node + 2.
			self codeSize: level abs at: node.
			self
				bit: (level < 0
						 ifTrue: [ 1 ]
						 ifFalse: [ 0 ])
				probability: 128.
			index := index + 1.
			node := type + (bandOffsets at: index + 1) + (level abs = 1
				         ifTrue: [ 11 ]
				         ifFalse: [ 22 ]) ].
	index < 16 ifTrue: [ self bit: 0 node: node + 1 ]
]

{ #category : 'private' }
WebPTokenCoder >> codeLargeSize: aSize at: aNode [
	"The sizes from 11 on. Four categories have 3, 4, 5 and 11 bits that follow, each with its own probability (RFC 6386, section 13.2)."

	| category rest probabilities |
	category := aSize < 19
		            ifTrue: [ 0 ]
		            ifFalse: [
				            aSize < 35
					            ifTrue: [ 1 ]
					            ifFalse: [
							            aSize < 67
								            ifTrue: [ 2 ]
								            ifFalse: [ 3 ] ] ].
	self bit: category // 2 node: aNode + 9.
	self bit: category \\ 2 node: aNode + 10 + (category // 2).
	rest := aSize - 3 - (8 bitShift: category).
	probabilities := WebPLossyTables largeValueProbabilities at: category + 1.
	probabilities withIndexDo: [ :probability :index |
		self bit: ((rest bitShift: index - probabilities size) bitAnd: 1) probability: probability ]
]

{ #category : 'coding' }
WebPTokenCoder >> codeSize: aSize at: aNode [
	"How large a level is, without its sign. The smallest is 1."

	aSize = 1 ifTrue: [ ^ self bit: 0 node: aNode + 3 ].
	self bit: 1 node: aNode + 3.
	aSize < 5 ifTrue: [
			self bit: 0 node: aNode + 4.
			aSize = 2 ifTrue: [ ^ self bit: 0 node: aNode + 5 ].
			self bit: 1 node: aNode + 5.
			^ self bit: aSize - 3 node: aNode + 6 ].
	self bit: 1 node: aNode + 4.
	aSize > 10 ifTrue: [
			self bit: 1 node: aNode + 7.
			^ self codeLargeSize: aSize at: aNode ].
	self bit: 0 node: aNode + 7.
	aSize < 7 ifTrue: [
			self bit: 0 node: aNode + 8.
			^ self bit: aSize - 5 probability: 159 ].
	self bit: 1 node: aNode + 8.
	self bit: aSize - 7 // 2 probability: 165.
	self bit: aSize - 7 \\ 2 probability: 145
]

{ #category : 'initialization' }
WebPTokenCoder >> initialize [

	super initialize.
	bandOffsets := WebPLossyTables bandOffsets
]
