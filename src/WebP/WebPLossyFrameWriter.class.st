"
I write the bytes of a lossy image, which is a key frame of a VP8 video (RFC 6386, sections 9 and 19): the header, the modes of the macroblocks and their coefficients. WebPLossyHeader and WebPMacroblockReader read them back.

WebPLossyEncoder makes one of me when it has chosen everything:

	(WebPLossyEncoder on: (WebPYuvPicture width: 16 height: 16)) contents
"
Class {
	#name : 'WebPLossyFrameWriter',
	#superclass : 'Object',
	#instVars : [
		'width',
		'height',
		'map',
		'segments',
		'probabilities',
		'tokens'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'constants' }
WebPLossyFrameWriter class >> largestFirstPartition [
	"RFC 6386, section 9.1: its size has 19 bits."

	^ 16r7FFFF
]

{ #category : 'instance creation' }
WebPLossyFrameWriter class >> width: aWidth height: aHeight [

	^ self new
		  setWidth: aWidth height: aHeight;
		  yourself
]

{ #category : 'writing' }
WebPLossyFrameWriter >> contents [
	"RFC 6386, section 9.1: ten bytes that are not compressed, then the first partition with the header and the modes, then the coefficients. WebPModeBudget keeps the first partition small enough."

	| modes |
	modes := self firstPartition.
	self assert: modes size <= self class largestFirstPartition.
	^ ByteArray streamContents: [ :stream |
		  stream
			  nextPutAll: (self uint24: (modes size bitShift: 5) + 16);
			  nextPutAll: #[ 16r9D 16r01 16r2A ];
			  nextPutAll: ((self uint24: width) first: 2);
			  nextPutAll: ((self uint24: height) first: 2);
			  nextPutAll: modes;
			  nextPutAll: self secondPartition ]
]

{ #category : 'private' }
WebPLossyFrameWriter >> firstPartition [
	"RFC 6386, sections 9.2 to 9.11 and 19.2. The two first flags are the colour space and the clamping. There is one partition of coefficients, and no factor has an index of its own. After that comes a flag that only a video needs."

	| encoder skipProbability |
	encoder := WebPBooleanEncoder new.
	encoder
		boolean: false;
		boolean: false.
	self writeSegmentsOn: encoder.
	self writeFilterOn: encoder.
	encoder literal: 0 count: 2.
	encoder literal: segments first index count: 7.
	5 timesRepeat: [ encoder boolean: false ].
	encoder boolean: false.
	self writeProbabilitiesOn: encoder.
	skipProbability := map skipProbability.
	encoder boolean: skipProbability isNotNil.
	skipProbability ifNotNil: [ encoder literal: skipProbability count: 8 ].
	map
		writeOn: encoder
		segmentProbabilities: (self usesSegments ifTrue: [ map segmentProbabilities ])
		skipProbability: skipProbability.
	^ encoder contents
]

{ #category : 'initialization' }
WebPLossyFrameWriter >> map: aMacroblockMap segments: aCollection [
	"One segment, or four of them."

	map := aMacroblockMap.
	segments := aCollection
]

{ #category : 'initialization' }
WebPLossyFrameWriter >> probabilities: aByteArray tokens: aLevelStore [

	probabilities := aByteArray.
	tokens := aLevelStore
]

{ #category : 'private' }
WebPLossyFrameWriter >> secondPartition [

	| writer |
	writer := WebPTokenWriter probabilities: probabilities.
	tokens blocksDo: [ :page :position | writer codeBlockAt: position of: page ].
	^ writer contents
]

{ #category : 'initialization' }
WebPLossyFrameWriter >> setWidth: aWidth height: aHeight [

	width := aWidth.
	height := aHeight
]

{ #category : 'private' }
WebPLossyFrameWriter >> uint24: anInteger [

	^ ByteArray
		  with: (anInteger bitAnd: 255)
		  with: ((anInteger bitShift: -8) bitAnd: 255)
		  with: (anInteger bitShift: -16)
]

{ #category : 'testing' }
WebPLossyFrameWriter >> usesSegments [

	^ segments size > 1
]

{ #category : 'private' }
WebPLossyFrameWriter >> writeFilterOn: anEncoder [
	"RFC 6386, section 9.6: the normal filter, its level, its sharpness, and no differences of the level. The level says whether there is a filter at all, also when each segment has its own."

	anEncoder boolean: false.
	anEncoder literal: (segments max: [ :each | each filterLevel ]) count: 6.
	anEncoder literal: 0 count: 3.
	anEncoder boolean: false
]

{ #category : 'private' }
WebPLossyFrameWriter >> writeProbabilitiesOn: anEncoder [
	"RFC 6386, section 13.4: for each probability, whether it changes, and the new one."

	| standard |
	standard := WebPLossyTables coefficientProbabilities.
	WebPLossyTables coefficientUpdateProbabilities withIndexDo: [ :update :index |
		| probability |
		probability := probabilities at: index.
		probability = (standard at: index)
			ifTrue: [ anEncoder bit: 0 probability: update ]
			ifFalse: [
				anEncoder bit: 1 probability: update.
				anEncoder literal: probability count: 8 ] ]
]

{ #category : 'private' }
WebPLossyFrameWriter >> writeSegmentsOn: anEncoder [
	"RFC 6386, section 9.3: the map of the segments and their values both follow, and the values are absolute."

	anEncoder boolean: self usesSegments.
	self usesSegments ifFalse: [ ^ self ].
	anEncoder
		boolean: true;
		boolean: true;
		boolean: true.
	segments do: [ :each | anEncoder optionalSigned: each index count: 7 ].
	segments do: [ :each | anEncoder optionalSigned: each filterLevel count: 6 ].
	map segmentProbabilities do: [ :each |
		anEncoder boolean: each < 255.
		each < 255 ifTrue: [ anEncoder literal: each count: 8 ] ]
]
