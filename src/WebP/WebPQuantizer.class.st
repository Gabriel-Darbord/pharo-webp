"
I divide the coefficients of the blocks of one type by their factors and round them, which is where a lossy image loses something (RFC 6386, section 14.1). The numbers that are left are the levels. After each block I tell the error that I made. I also tell how many bits the levels take, times 256.

A larger bias keeps more of the levels. It is a part of 256: 128 rounds to the nearest level.

	| quantizer levels end |
	quantizer := WebPQuantizer type: 3 factors: #( 10 12 ) biases: #( 110 110 ).
	quantizer prices: (WebPTokenPrices probabilities: WebPLossyTables coefficientProbabilities).
	levels := Array new: 16.
	end := quantizer quantize: (Array new: 16 withAll: 25) at: 0 into: levels at: 0.
	(quantizer rateOf: levels at: 0 end: end context: 0) / 256.0
"
Class {
	#name : 'WebPQuantizer',
	#superclass : 'Object',
	#instVars : [
		'type',
		'first',
		'dcFactor',
		'acFactor',
		'dcInverse',
		'acInverse',
		'dcBias',
		'acBias',
		'zigzag',
		'prices',
		'fixedPrices',
		'rows',
		'acSmallest',
		'squaredError'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'constants' }
WebPQuantizer class >> largestLevel [
	"RFC 6386, section 13.2: 67 and the eleven bits of the last category make 2114, but a level has at most 11 bits."

	^ 2047
]

{ #category : 'instance creation' }
WebPQuantizer class >> type: aType factors: aPair biases: anotherPair [
	"The types of blocks are: 0 for luma without its first coefficient, 1 for the block of first coefficients, 2 for chroma, and 3 for whole luma. Both pairs are for the first coefficient and for the others."

	^ self new
		  setType: aType factors: aPair biases: anotherPair;
		  yourself
]

{ #category : 'accessing' }
WebPQuantizer >> first [
	"The first place in a block that is mine: 1 when the first coefficients are in another block, otherwise 0."

	^ first
]

{ #category : 'accessing' }
WebPQuantizer >> prices: aTokenPrices [

	prices := aTokenPrices prices
]

{ #category : 'quantizing' }
WebPQuantizer >> quantize: coefficients at: aBase into: levels at: aStart [
	"Compute the levels of a block, in the order of the zigzag. Answer the place after the last level that is not 0, or my first place when there is none."

	| end place number size level difference sum |
	sum := 0.
	end := first.
	place := 16.
	[ place > 1 ] whileTrue: [
		number := coefficients at: aBase + (zigzag at: place) + 1.
		size := number < 0 ifTrue: [ 0 - number ] ifFalse: [ number ].
		size < acSmallest
			ifTrue: [
				levels at: aStart + place put: 0.
				sum := sum + (size * size) ]
			ifFalse: [
				level := size * acInverse + acBias bitShift: -17.
				level > 2047 ifTrue: [ level := 2047 ].
				difference := size - (level * acFactor).
				sum := sum + (difference * difference).
				end = first ifTrue: [ end := place ].
				levels at: aStart + place put: (number < 0 ifTrue: [ 0 - level ] ifFalse: [ level ]) ].
		place := place - 1 ].
	first = 0 ifTrue: [
		number := coefficients at: aBase + 1.
		size := number < 0 ifTrue: [ 0 - number ] ifFalse: [ number ].
		level := size * dcInverse + dcBias bitShift: -17.
		level > 2047 ifTrue: [ level := 2047 ].
		difference := size - (level * dcFactor).
		sum := sum + (difference * difference).
		(level > 0 and: [ end = 0 ]) ifTrue: [ end := 1 ].
		levels at: aStart + 1 put: (number < 0 ifTrue: [ 0 - level ] ifFalse: [ level ]) ].
	squaredError := sum.
	^ end
]

{ #category : 'pricing' }
WebPQuantizer >> rateOf: levels at: aStart end: anEnd context: aContext [
	"The price of the levels of a block, in bits times 256. See WebPTokenPrices for the rows of the table."

	| place row sum size |
	place := first.
	row := (rows at: place + 1) + (aContext * 70).
	anEnd = place ifTrue: [ ^ prices at: row + 69 ].
	sum := aContext = 0 ifTrue: [ prices at: row + 70 ] ifFalse: [ 0 ].
	[ place < anEnd ] whileTrue: [
		place := place + 1.
		size := levels at: aStart + place.
		size = 0
			ifTrue: [
				sum := sum + (prices at: row + 1).
				row := rows at: place + 1 ]
			ifFalse: [
				size < 0 ifTrue: [ size := 0 - size ].
				sum := sum + (prices at: row + (size > 67 ifTrue: [ 67 ] ifFalse: [ size ]) + 1) + (fixedPrices at: size + 1).
				row := (rows at: place + 1) + (size = 1 ifTrue: [ 70 ] ifFalse: [ 140 ]) ] ].
	^ sum + (prices at: row + 69)
]

{ #category : 'quantizing' }
WebPQuantizer >> restore: levels at: aStart end: anEnd into: coefficients at: aBase [
	"Multiply the levels by their factors, as a decoder does it. The coefficients are 0 before."

	first + 1 to: anEnd do: [ :index |
		coefficients
			at: aBase + (zigzag at: index) + 1
			put: (levels at: aStart + index) * (index = 1 ifTrue: [ dcFactor ] ifFalse: [ acFactor ]) ]
]

{ #category : 'initialization' }
WebPQuantizer >> setType: aType factors: aPair biases: anotherPair [
	"The inverses have 17 bits after the point."

	type := aType.
	first := type = 0 ifTrue: [ 1 ] ifFalse: [ 0 ].
	dcFactor := aPair first.
	acFactor := aPair second.
	dcInverse := 131072 // dcFactor.
	acInverse := 131072 // acFactor.
	dcBias := anotherPair first * 512.
	acBias := anotherPair second * 512.
	acSmallest := (131072 - acBias / acInverse) ceiling.
	zigzag := WebPLossyTables zigzag.
	rows := WebPTokenPrices rowsOfType: type.
	fixedPrices := WebPTokenPrices fixedPrices
]

{ #category : 'accessing' }
WebPQuantizer >> squaredError [
	"The sum of the squares of what the last block lost."

	^ squaredError
]

{ #category : 'accessing' }
WebPQuantizer >> type [

	^ type
]
