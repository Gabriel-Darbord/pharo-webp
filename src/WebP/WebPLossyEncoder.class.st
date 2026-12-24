"
I compress a picture into a lossy image, which is a key frame of a VP8 video (RFC 6386). I go once over the macroblocks. For each one WebPMacroblockCoder chooses the prediction and the levels, which I keep in a WebPLevelStore, since the best probabilities for the tokens are only known at the end. Then WebPLossyFrameWriter writes the bytes.

A quality goes from 0 to 100, and means about what it means for cwebp, the tool of libwebp.

	(WebPLossyEncoder on: (WebPYuvPicture width: 20 height: 10))
		quality: 60;
		contents
"
Class {
	#name : 'WebPLossyEncoder',
	#superclass : 'Object',
	#instVars : [
		'picture',
		'segments',
		'map',
		'store',
		'planes',
		'counter',
		'reconstruction',
		'activity',
		'quantizerIndex'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'instance creation' }
WebPLossyEncoder class >> on: aYuvPicture [

	^ self new
		  setPicture: aYuvPicture;
		  yourself
]

{ #category : 'private' }
WebPLossyEncoder >> bitsForMacroblock [
	"How many bits of the first partition there are for a macroblock."

	^ self largestFirstPartition * 8 // map count
]

{ #category : 'private' }
WebPLossyEncoder >> chooseSegments [
	"Four segments take some bytes, which a small picture does not win back."

	| indexes |
	segments := { (WebPLossySegment index: self quantizerIndex) }.
	(map count < 16 or: [ self bitsForMacroblock < 12 ]) ifTrue: [ ^ self ].
	activity ifNil: [ activity := WebPActivityMap on: picture ].
	indexes := self segmentIndexes.
	indexes asSet size = 1 ifTrue: [ ^ self ].
	segments := indexes collect: [ :each | WebPLossySegment index: each ].
	map segments: activity classes
]

{ #category : 'encoding' }
WebPLossyEncoder >> contents [
	"The bytes of a VP8 chunk."

	self startMap.
	self chooseSegments.
	self encodeMacroblocks.
	^ (WebPLossyFrameWriter width: picture width height: picture height)
		  map: map segments: segments;
		  probabilities: counter probabilities tokens: store;
		  contents
]

{ #category : 'private' }
WebPLossyEncoder >> encodeMacroblocks [
	"The prices follow the picture: they are computed again when twice as many macroblocks are done, and then after each 1,024."

	| coder filter next done |
	store := WebPLevelStore new.
	counter := WebPTokenCounter new.
	planes := #( 16 8 8 ) collect: [ :size | WebPCodedPlane columns: map columns size: size ].
	coder := WebPMacroblockCoder planes: planes map: map.
	coder budget: self newBudget.
	reconstruction ifNotNil: [ filter := self newFilter ].
	self updatePrices: WebPLossyTables coefficientProbabilities.
	next := 32.
	0 to: map rows - 1 do: [ :row |
		self encodeRow: row with: coder filter: filter.
		done := (row + 1) * map columns.
		done >= next ifTrue: [
			self updatePrices: counter probabilities.
			next := done + (next min: 1024) ].
		filter ifNotNil: [
			filter finishRow: row linesDo: [ :line |
				reconstruction takeLine: line firstLine: row * 16 from: filter filteredPlanes ] ] ]
]

{ #category : 'private' }
WebPLossyEncoder >> encodeRow: aRow with: aMacroblockCoder filter: aRowFilter [

	picture putRow: aRow into: planes.
	planes do: [ :each | each startRow: aRow ].
	aMacroblockCoder startRow: aRow.
	0 to: map columns - 1 do: [ :column |
		| segment macroblock |
		segment := segments at: (map segmentAt: aRow * map columns + column + 1) + 1.
		macroblock := aMacroblockCoder codeColumn: column segment: segment.
		aMacroblockCoder addLevelsTo: store counter: counter.
		aRowFilter ifNotNil: [
			aRowFilter
				column: column
				level: segment filterLevel
				inner: macroblock hasInnerEdges ] ]
]

{ #category : 'private' }
WebPLossyEncoder >> indexFor: aFactor [
	"The first index whose factor is not smaller."

	| place |
	place := WebPLossyTables acFactors findFirst: [ :each | each >= aFactor ].
	^ place = 0 ifTrue: [ 127 ] ifFalse: [ place - 1 ]
]

{ #category : 'initialization' }
WebPLossyEncoder >> keepReconstruction [

	reconstruction := WebPYuvPicture width: picture width height: picture height
]

{ #category : 'private' }
WebPLossyEncoder >> largestFirstPartition [

	^ WebPLossyFrameWriter largestFirstPartition
]

{ #category : 'private' }
WebPLossyEncoder >> newBudget [
	"What the modes can have of the first partition. The header takes at most 2,200 bytes, when all the 1,056 probabilities change. For a macroblock, the number of its segment takes up to two bits, and whether it is empty up to one."

	| others |
	others := (map usesSkips ifTrue: [ 1 ] ifFalse: [ 0 ]) + (segments size > 1 ifTrue: [ 2 ] ifFalse: [ 0 ]).
	^ WebPModeBudget
		  bits: (self largestFirstPartition - 2200) * 8 - (others * map count)
		  for: map count
]

{ #category : 'private' }
WebPLossyEncoder >> newFilter [

	| filter |
	filter := WebPRowFilter height: picture height planes: planes.
	^ filter
		  filter: (WebPNormalLoopFilter planes: filter filteredPlanes sharpness: 0);
		  yourself
]

{ #category : 'accessing' }
WebPLossyEncoder >> quality: aNumber [
	"From 0 to 100. The straight parts are those of libwebp, where a quality of 75 stands for a half. The exponent is a little smaller than the third of libwebp, so that the same number gives about the same likeness to the picture."

	| part |
	part := aNumber / 100.0.
	part := part < 0.75
		        ifTrue: [ part * 2 / 3 ]
		        ifFalse: [ 2 * part - 1 ].
	self quantizerIndex: ((1 - (part raisedTo: 0.31)) * 127) rounded
]

{ #category : 'accessing' }
WebPLossyEncoder >> quantizerIndex [

	^ quantizerIndex
]

{ #category : 'accessing' }
WebPLossyEncoder >> quantizerIndex: anInteger [
	"From 0, which loses the least, to 127. I can be asked for the contents again with another one."

	quantizerIndex := anInteger
]

{ #category : 'accessing' }
WebPLossyEncoder >> reconstruction [
	"The picture that a decoder gets back. I only keep it when somebody sent me keepReconstruction."

	^ reconstruction
]

{ #category : 'private' }
WebPLossyEncoder >> segmentIndexes [
	"A calm part of the picture gets smaller factors than a lively one, where the eye sees errors less. The factor grows with the logarithm of the activity: when the variance doubles, it grows by a fifth of an octave. This strength gives the best SSIM on photos."

	| factor mean |
	factor := WebPLossyTables acFactors at: self quantizerIndex + 1.
	mean := activity mean.
	^ activity centers collect: [ :center |
		  self indexFor: factor * (2 raisedTo: center - mean / 8 * 0.2) ]
]

{ #category : 'initialization' }
WebPLossyEncoder >> setPicture: aYuvPicture [

	picture := aYuvPicture.
	self quality: 75
]

{ #category : 'private' }
WebPLossyEncoder >> startMap [
	"To say that a macroblock is empty takes up to a bit. A picture that is nearly as large as the format allows has only four bits for each macroblock, and the modes need them."

	map := WebPMacroblockMap columns: picture width + 15 // 16 rows: picture height + 15 // 16.
	map usesSkips: self bitsForMacroblock >= 6
]

{ #category : 'private' }
WebPLossyEncoder >> updatePrices: aByteArray [

	| prices |
	prices := WebPTokenPrices probabilities: aByteArray.
	segments do: [ :each | each prices: prices ]
]
