"
I say how a part of the macroblocks is compressed: with which quantizers, how much their edges are smoothed, and how many bits are worth how much error. An image has up to four segments (RFC 6386, section 9.3).

	(WebPLossySegment index: 40 filterLevel: 10) quantizers size
"
Class {
	#name : 'WebPLossySegment',
	#superclass : 'Object',
	#instVars : [
		'index',
		'filterLevel',
		'quantizers',
		'lumaLambda',
		'chromaLambda'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'instance creation' }
WebPLossySegment class >> index: anInteger [
	"Coarser factors make the blocks more visible, so the loop filter gets a higher level. A quarter of the factor was found by trying it on photos. The level 1 would change next to nothing, and the filter takes time."

	| level |
	level := ((WebPLossyTables acFactors at: anInteger + 1) / 4) rounded min: 63.
	^ self index: anInteger filterLevel: (level < 2 ifTrue: [ 0 ] ifFalse: [ level ])
]

{ #category : 'instance creation' }
WebPLossySegment class >> index: anInteger filterLevel: aLevel [

	^ self new
		  setIndex: anInteger filterLevel: aLevel;
		  yourself
]

{ #category : 'accessing' }
WebPLossySegment >> chromaLambda [
	"What a bit of the chroma is worth."

	^ chromaLambda
]

{ #category : 'accessing' }
WebPLossySegment >> filterLevel [

	^ filterLevel
]

{ #category : 'accessing' }
WebPLossySegment >> index [
	"The place in the tables of the factors, from 0 to 127. A larger one gives larger factors."

	^ index
]

{ #category : 'private' }
WebPLossySegment >> lambdaFor: aFactor [
	"The error that a bit is worth. It grows with the square of the factor, as the error of a rounded coefficient does. The constant was found by trying it on photos."

	^ (aFactor * aFactor * 1.25) rounded
]

{ #category : 'accessing' }
WebPLossySegment >> lumaLambda [
	"What a bit of the luma is worth. See WebPMacroblockCoder."

	^ lumaLambda
]

{ #category : 'accessing' }
WebPLossySegment >> prices: aTokenPrices [

	quantizers do: [ :each | each prices: aTokenPrices ]
]

{ #category : 'accessing' }
WebPLossySegment >> quantizers [
	"One for each type of block. See WebPQuantizer class>>type:factors:biases:."

	^ quantizers
]

{ #category : 'initialization' }
WebPLossySegment >> setIndex: anInteger filterLevel: aLevel [

	| factors |
	index := anInteger.
	filterLevel := aLevel.
	factors := WebPLossyTables factorsFor: index differences: #( 0 0 0 0 0 ).
	self setQuantizers: factors.
	lumaLambda := self lambdaFor: factors first second.
	chromaLambda := self lambdaFor: factors third second
]

{ #category : 'initialization' }
WebPLossySegment >> setQuantizers: aCollection [
	"The factors are those of the luma, of the first coefficients and of the chroma. The biases were found by trying them on photos. They are lower than 128, since a smaller level often takes fewer bits, which is worth more than the error."

	quantizers := {
		              (WebPQuantizer type: 0 factors: aCollection first biases: #( 115 107 )).
		              (WebPQuantizer type: 1 factors: aCollection second biases: #( 96 108 )).
		              (WebPQuantizer type: 2 factors: aCollection third biases: #( 110 105 )).
		              (WebPQuantizer type: 3 factors: aCollection first biases: #( 115 107 )) }
]
