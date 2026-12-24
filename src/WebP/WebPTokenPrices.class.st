"
I hold the prices of all the levels in all the places, for some probabilities, so that a block can be priced fast. WebPTokenPricer computes them.

My table has a row for each type of block, each band and each context. A row has the prices of the levels from 0 to 67, where all the larger ones cost the same, then the price of the end of the block, and the price of the decision that the block goes on. After a level of 0 this last decision is not written. So the levels of the context 0 come without it, and those of the other contexts with it.

	WebPTokenPrices probabilities: WebPLossyTables coefficientProbabilities
"
Class {
	#name : 'WebPTokenPrices',
	#superclass : 'Object',
	#instVars : [
		'prices'
	],
	#classVars : [
		'FixedPrices'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'accessing' }
WebPTokenPrices class >> fixedPrices [
	"For each level without its sign, starting from 0."

	^ FixedPrices
]

{ #category : 'class initialization' }
WebPTokenPrices class >> initialize [
	"What a level costs in any place: its sign, and the bits that say where it is in its category."

	| pricer |
	WebPTokenPricer initialize.
	pricer := WebPTokenPricer probabilities: WebPLossyTables coefficientProbabilities.
	FixedPrices := (0 to: WebPQuantizer largestLevel) collect: [ :level |
		               pricer reset.
		               level = 0
			               ifTrue: [ 0 ]
			               ifFalse: [
				               pricer codeSize: level at: 1.
				               pricer fixedPrice + 256 ] ]
]

{ #category : 'instance creation' }
WebPTokenPrices class >> probabilities: aByteArray [

	^ self new
		  setProbabilities: aByteArray;
		  yourself
]

{ #category : 'constants' }
WebPTokenPrices class >> rowSize [

	^ 70
]

{ #category : 'constants' }
WebPTokenPrices class >> rowsOfType: aType [
	"For each of the 16 places in a block, and for the place after them, how many prices come before those of its context 0. A type has eight bands, and a band has three contexts. After the last place there is nothing to say, so its row has only zeros."

	| bands |
	bands := WebPLossyTables bandOffsets.
	^ (1 to: 17) collect: [ :index |
		  | band |
		  band := (aType * 8) + ((bands at: index) // 33).
		  index = 17
			  ifTrue: [ 96 * self rowSize ]
			  ifFalse: [ band * 3 * self rowSize ] ]
]

{ #category : 'private' }
WebPTokenPrices >> fillRowAt: aBase node: aNode context: aContext with: aPricer probabilities: aByteArray [
	"The three first decisions of a node are: whether the block goes on, whether the level is not 0, and whether it is larger than 1. The others say how large it is. Levels that differ only in the bits with a fixed price cost the same here."

	| goesOn start notZero |
	goesOn := WebPTokenPricer priceOf: 1 probability: (aByteArray at: aNode).
	start := aContext = 0 ifTrue: [ 0 ] ifFalse: [ goesOn ].
	notZero := start + (WebPTokenPricer priceOf: 1 probability: (aByteArray at: aNode + 1)).
	prices at: aBase + 1 put: start + (WebPTokenPricer priceOf: 0 probability: (aByteArray at: aNode + 1)).
	#( 1 2 3 4 5 7 11 19 35 67 68 ) overlappingPairsDo: [ :level :next |
		aPricer reset.
		aPricer codeSize: level at: aNode - 1.
		prices from: aBase + level + 1 to: aBase + next put: notZero + aPricer price ].
	prices at: aBase + 69 put: (WebPTokenPricer priceOf: 0 probability: (aByteArray at: aNode)).
	prices at: aBase + 70 put: goesOn
]

{ #category : 'accessing' }
WebPTokenPrices >> prices [

	^ prices
]

{ #category : 'initialization' }
WebPTokenPrices >> setProbabilities: aByteArray [

	| pricer rowSize |
	pricer := WebPTokenPricer probabilities: aByteArray.
	rowSize := self class rowSize.
	prices := Array new: 99 * rowSize withAll: 0.
	0 to: 95 do: [ :row |
		self fillRowAt: row * rowSize node: row * 11 + 1 context: row \\ 3 with: pricer probabilities: aByteArray ]
]
