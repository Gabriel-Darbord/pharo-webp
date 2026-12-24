"
I count how often each decision of the tree of the tokens is a 0 and how often it is a 1. From this I answer the probabilities that are the best for the image. An image starts from the probabilities of the standard, and to change one of them costs some bits, so I only change it when this pays (RFC 6386, section 13.4).

	WebPTokenCounter new probabilities = WebPLossyTables coefficientProbabilities
"
Class {
	#name : 'WebPTokenCounter',
	#superclass : 'WebPTokenCoder',
	#instVars : [
		'counts'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'private' }
WebPTokenCounter >> bit: aBit node: aNode [

	| index |
	index := aNode * 2 - 1 + aBit.
	counts at: index put: (counts at: index) + 1
]

{ #category : 'private' }
WebPTokenCounter >> bit: aBit probability: probability [
	"Nothing can be changed here."

	
]

{ #category : 'initialization' }
WebPTokenCounter >> initialize [

	super initialize.
	counts := Array new: WebPLossyTables coefficientProbabilities size * 2 withAll: 0
]

{ #category : 'accessing' }
WebPTokenCounter >> probabilities [
	"The probabilities to write what I counted."

	| result |
	result := WebPLossyTables coefficientProbabilities copy.
	WebPLossyTables coefficientUpdateProbabilities withIndexDo: [ :update :index |
		result at: index put: (self probabilityAt: index insteadOf: (result at: index) update: update) ].
	^ result
]

{ #category : 'private' }
WebPTokenCounter >> probabilityAt: aNode insteadOf: standard update: updateProbability [
	"Take the one that was counted when this saves more than the eight bits that it costs, and the flag before them."

	| zeros ones counted price |
	zeros := counts at: aNode * 2 - 1.
	ones := counts at: aNode * 2.
	zeros + ones = 0 ifTrue: [ ^ standard ].
	counted := (zeros * 256 / (zeros + ones)) rounded.
	counted := (counted max: 1) min: 255.
	price := [ :probability |
	         zeros * (WebPTokenPricer priceOf: 0 probability: probability)
	         + (ones * (WebPTokenPricer priceOf: 1 probability: probability)) ].
	^ (price value: counted) + (WebPTokenPricer priceOf: 1 probability: updateProbability) + (8 * 256)
	  < ((price value: standard) + (WebPTokenPricer priceOf: 0 probability: updateProbability))
		  ifTrue: [ counted ]
		  ifFalse: [ standard ]
]
