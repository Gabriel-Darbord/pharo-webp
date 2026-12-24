"
I tell how many bits the tokens of a block cost with some probabilities, without writing them. A price is a number of bits times 256.

I keep the part that depends on the probabilities apart from the bits that always cost the same, which are the sign and the rest of a large level.

	WebPTokenPricer priceOf: 0 probability: 128
"
Class {
	#name : 'WebPTokenPricer',
	#superclass : 'WebPTokenCoder',
	#instVars : [
		'probabilities',
		'price',
		'fixedPrice'
	],
	#classVars : [
		'BitPrices'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'class initialization' }
WebPTokenPricer class >> initialize [
	"The price of an event whose probability is so many parts of 256. An event that is never expected still has a small part of the range."

	BitPrices := (0 to: 256) collect: [ :parts | ((parts max: 0.5) / 256.0 log: 2) * -256 ] as: Array.
	BitPrices := BitPrices collect: [ :each | each rounded ]
]

{ #category : 'prices' }
WebPTokenPricer class >> priceOf: aBit probability: probability [
	"The probability is the one of a 0, out of 256."

	^ BitPrices at: (aBit = 0
			   ifTrue: [ probability ]
			   ifFalse: [ 256 - probability ]) + 1
]

{ #category : 'instance creation' }
WebPTokenPricer class >> probabilities: aByteArray [

	^ self new
		  setProbabilities: aByteArray;
		  yourself
]

{ #category : 'private' }
WebPTokenPricer >> bit: aBit node: aNode [

	price := price + (self class priceOf: aBit probability: (probabilities at: aNode))
]

{ #category : 'private' }
WebPTokenPricer >> bit: aBit probability: probability [

	fixedPrice := fixedPrice + (self class priceOf: aBit probability: probability)
]

{ #category : 'accessing' }
WebPTokenPricer >> fixedPrice [
	"The price of the bits that do not depend on the probabilities."

	^ fixedPrice
]

{ #category : 'initialization' }
WebPTokenPricer >> initialize [

	super initialize.
	self reset
]

{ #category : 'accessing' }
WebPTokenPricer >> price [
	"The price of the decisions since the last reset, without the fixedPrice."

	^ price
]

{ #category : 'initialization' }
WebPTokenPricer >> reset [

	price := 0.
	fixedPrice := 0
]

{ #category : 'initialization' }
WebPTokenPricer >> setProbabilities: aByteArray [

	probabilities := aByteArray
]
