"
I write the tokens of the blocks (RFC 6386, section 13), and WebPTokenDecoder reads them back.

	| store writer |
	store := WebPLevelStore new.
	store addType: 3 context: 0 first: 0 end: 2 levels: #( 5 -1 ) from: 0.
	writer := WebPTokenWriter probabilities: WebPLossyTables coefficientProbabilities.
	store blocksDo: [ :page :position | writer codeBlockAt: position of: page ].
	writer contents
"
Class {
	#name : 'WebPTokenWriter',
	#superclass : 'WebPTokenCoder',
	#instVars : [
		'encoder',
		'probabilities'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'instance creation' }
WebPTokenWriter class >> probabilities: aByteArray [

	^ self new
		  setProbabilities: aByteArray;
		  yourself
]

{ #category : 'private' }
WebPTokenWriter >> bit: aBit node: aNode [

	encoder bit: aBit probability: (probabilities at: aNode)
]

{ #category : 'private' }
WebPTokenWriter >> bit: aBit probability: probability [

	encoder bit: aBit probability: probability
]

{ #category : 'accessing' }
WebPTokenWriter >> contents [

	^ encoder contents
]

{ #category : 'initialization' }
WebPTokenWriter >> initialize [

	super initialize.
	encoder := WebPBooleanEncoder new
]

{ #category : 'initialization' }
WebPTokenWriter >> setProbabilities: aByteArray [

	probabilities := aByteArray
]
