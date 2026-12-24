"
I read the coefficients of the blocks from one partition of the data (RFC 6386, section 13). I multiply them by their factors at once, and put them in the macroblock.

	| coefficients |
	coefficients := Array new: 16 withAll: 0.
	(WebPTokenDecoder on: #[ 16rFF 16r00 16r12 16r34 ] from: 1 to: 4)
		probabilities: WebPLossyTables coefficientProbabilities coefficients: coefficients;
		readBlockAt: 0 type: 0 context: 0 first: 0 factors: #( 4 4 ).
	coefficients
"
Class {
	#name : 'WebPTokenDecoder',
	#superclass : 'WebPBooleanDecoder',
	#instVars : [
		'probabilities',
		'coefficients',
		'zigzag',
		'bandOffsets'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'converting' }
WebPTokenDecoder class >> wordFrom: anInteger [
	"libwebp keeps a coefficient in 16 bits, with its sign. Only a broken file, or one that was made for it, has larger ones."

	^ (anInteger + 32768 bitAnd: 65535) - 32768
]

{ #category : 'private' }
WebPTokenDecoder >> largeValueAt: node [
	"The rest of the tree of the tokens, for the numbers from 2 on (RFC 6386, section 13.2)."

	| category number |
	(self bit: (probabilities at: node + 4)) = 0 ifTrue: [
		(self bit: (probabilities at: node + 5)) = 0 ifTrue: [ ^ 2 ].
		^ 3 + (self bit: (probabilities at: node + 6)) ].
	(self bit: (probabilities at: node + 7)) = 0 ifTrue: [
		(self bit: (probabilities at: node + 8)) = 0 ifTrue: [ ^ 5 + (self bit: 159) ].
		number := 7 + (2 * (self bit: 165)).
		^ number + (self bit: 145) ].
	category := self bit: (probabilities at: node + 9).
	category := category * 2 + (self bit: (probabilities at: node + 10 + category)).
	number := 0.
	(WebPLossyTables largeValueProbabilities at: category + 1) do: [ :probability |
		number := number * 2 + (self bit: probability) ].
	^ number + 3 + (8 bitShift: category)
]

{ #category : 'initialization' }
WebPTokenDecoder >> probabilities: aByteArray coefficients: anArray [
	probabilities := aByteArray.
	coefficients := anArray.
	zigzag := WebPLossyTables zigzag.
	bandOffsets := WebPLossyTables bandOffsets
]

{ #category : 'reading' }
WebPTokenDecoder >> readBlockAt: base type: aTypeOffset context: aContext first: aFirstIndex factors: anArray [
	"Read the coefficients of one block. Answer the place after the last one, counted from 0. The tree of the tokens is in RFC 6386, section 13.2. It is written out here: most of the time of a lossy image goes in this method.

	The type offset is the place of the type of the block in the probabilities. The context says how many of the blocks above and on the left had coefficients (section 13.3)."

	| index node next number |
	index := aFirstIndex.
	node := aTypeOffset + (bandOffsets at: index + 1) + (aContext * 11).
	[ index < 16 ] whileTrue: [
		(self bit: (probabilities at: node + 1)) = 0 ifTrue: [ ^ index ].
		[ (self bit: (probabilities at: node + 2)) = 0 ] whileTrue: [
			index := index + 1.
			index = 16 ifTrue: [ ^ 16 ].
			node := aTypeOffset + (bandOffsets at: index + 1) ].
		next := aTypeOffset + (bandOffsets at: index + 2).
		number := anArray at: (index = 0 ifTrue: [ 1 ] ifFalse: [ 2 ]).
		(self bit: (probabilities at: node + 3)) = 0
			ifTrue: [ node := next + 11 ]
			ifFalse: [
				number := number * (self largeValueAt: node).
				node := next + 22 ].
		(self bit: 128) = 1 ifTrue: [ number := 0 - number ].
		(number > 32767 or: [ number < -32768 ]) ifTrue: [ number := self class wordFrom: number ].
		coefficients at: base + (zigzag at: index + 1) + 1 put: number.
		index := index + 1 ].
	^ 16
]
