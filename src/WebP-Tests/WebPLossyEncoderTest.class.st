"
I test how the pixels of lossy images are written. A decoder must get exactly the samples that the encoder expects, since the next macroblocks are predicted from them.
"
Class {
	#name : 'WebPLossyEncoderTest',
	#superclass : 'TestCase',
	#instVars : [
		'random'
	],
	#category : 'WebP-Tests-Writing',
	#package : 'WebP-Tests',
	#tag : 'Writing'
}

{ #category : 'helpers' }
WebPLossyEncoderTest >> assertComesBack: aYuvPicture quality: aNumber [

	^ self assertDecoderAgreesWith: ((WebPLossyEncoder on: aYuvPicture)
		   quality: aNumber;
		   yourself)
]

{ #category : 'helpers' }
WebPLossyEncoderTest >> assertDecoderAgreesWith: aLossyEncoder [
	"Answer the bytes of the chunk."

	| bytes picture |
	aLossyEncoder keepReconstruction.
	bytes := aLossyEncoder contents.
	picture := self read: bytes.
	self assert: picture bytes equals: aLossyEncoder reconstruction bytes.
	^ bytes
]

{ #category : 'helpers' }
WebPLossyEncoderTest >> errorOf: aByteArray from: aYuvPicture [
	"The mean square of what the samples lost."

	| bytes sum |
	bytes := (self read: aByteArray) bytes.
	sum := 0.
	bytes with: aYuvPicture bytes do: [ :one :other | sum := sum + (one - other) squared ].
	^ sum / bytes size asFloat
]

{ #category : 'helpers' }
WebPLossyEncoderTest >> noise: anExtent [

	^ self picture: anExtent samples: [ :plane :x :y | (random nextInteger: 256) - 1 ]
]

{ #category : 'helpers' }
WebPLossyEncoderTest >> photo: anExtent [
	"Soft waves with a little noise on the left, and a lot of it on the right."

	^ self picture: anExtent samples: [ :plane :x :y |
		  | noise |
		  noise := x * 2 < anExtent x ifTrue: [ 6 ] ifFalse: [ 60 ].
		  ((x / 9.0) sin + (y / 13.0) cos) * 50 + 120 + (random nextInteger: noise) ]
]

{ #category : 'helpers' }
WebPLossyEncoderTest >> picture: anExtent samples: aBlock [
	"The block takes the number of a plane, x and y from 0 on, and answers a number, which is kept from 0 to 255."

	| picture |
	picture := WebPYuvPicture width: anExtent x height: anExtent y.
	picture planes withIndexDo: [ :plane :index |
		| width |
		width := picture widthOf: index.
		1 to: plane size do: [ :place |
			| sample |
			sample := aBlock value: index value: place - 1 \\ width value: place - 1 // width.
			plane at: place put: ((sample rounded max: 0) min: 255) ] ].
	^ picture
]

{ #category : 'helpers' }
WebPLossyEncoderTest >> randomBlock [
	"The levels of a block, the most of them small, and the place after the last one."

	| levels end |
	end := (random nextInteger: 17) - 1.
	levels := Array new: 16 withAll: 0.
	1 to: end do: [ :index |
		levels at: index put: (#( 1 -1 ) atRandom: random) * ((random nextInteger: (#( 1 3 9 70 2047 ) atRandom: random)) - 1) ].
	(end > 0 and: [ (levels at: end) = 0 ]) ifTrue: [ levels at: end put: 1 ].
	^ levels -> end
]

{ #category : 'helpers' }
WebPLossyEncoderTest >> read: aByteArray [
	"The samples of a chunk VP8, as the decoder makes them."

	^ (WebPImage fromBytes: (WebPTestFiles fileWithChunks: { ('VP8 ' -> aByteArray) })) frames first newDecoder yuvPicture
]

{ #category : 'running' }
WebPLossyEncoderTest >> setUp [

	super setUp.
	random := Random seed: 42
]

{ #category : 'tests - choices' }
WebPLossyEncoderTest >> testActivity [
	"The calm macroblocks on the left are in the first class, and the lively ones on the right are in the last one."

	| picture map |
	picture := self picture: 64 @ 32 samples: [ :plane :x :y |
		           x < 32 ifTrue: [ 90 ] ifFalse: [ (random nextInteger: 256) - 1 ] ].
	map := WebPActivityMap on: picture.
	self assert: map classes asArray equals: #( 0 0 3 3 0 0 3 3 ).
	self assert: map centers first < map mean.
	self assert: map centers last > map mean
]

{ #category : 'tests - bits' }
WebPLossyEncoderTest >> testBooleans [
	"The bytes are those of the encoder of the RFC, also when a carry goes through many of them."

	1 to: 200 do: [ :round |
		| encoder expected bits bytes |
		bits := (1 to: 300) collect: [ :index |
			        | probability |
			        probability := round even ifTrue: [ random nextInteger: 255 ] ifFalse: [ #( 1 255 ) atRandom: random ].
			        ((random nextInteger: 256) > probability ifTrue: [ 1 ] ifFalse: [ 0 ]) -> probability ].
		encoder := WebPBooleanEncoder new.
		expected := MockWebPBooleanEncoder new.
		bits do: [ :each |
			encoder bit: each key probability: each value.
			expected bit: each key probability: each value ].
		bytes := encoder contents.
		self assert: (expected bytes beginsWith: bytes).
		self assert: ((expected bytes allButFirst: bytes size) allSatisfy: [ :each | each = 0 ]) ]
]

{ #category : 'tests - choices' }
WebPLossyEncoderTest >> testBudget [
	"Each spending comes with a new share of seven bits and a half. The modes of a whole macroblock need eight bits."

	| budget |
	budget := WebPModeBudget bits: 1000 for: 100.
	self assert: budget allowsSubblockModes.
	budget spend: 240 * 256.
	self deny: budget allowsSubblockModes.
	self assert: budget allowsAllWholeModes.
	budget spend: 20 * 256.
	self deny: budget allowsAllWholeModes.
	40 timesRepeat: [ budget spend: 0 ].
	self assert: budget allowsSubblockModes
]

{ #category : 'tests - colours' }
WebPLossyEncoderTest >> testColours [
	"ITU-R BT.601: the luma goes from 16 to 235. Without colour both chromas are 128."

	{
		(Color black -> #( 16 128 128 )).
		(Color white -> #( 235 128 128 )).
		(Color red -> #( 81 90 240 )).
		(Color green -> #( 145 54 34 )).
		(Color blue -> #( 41 240 110 )) } do: [ :each |
			| form picture |
			form := Form extent: 3 @ 3 depth: 32.
			form fillColor: each key.
			picture := WebPYuvPicture fromRaster: (WebPRaster fromForm: form).
			self
				assert: picture bytes asArray
				equals: (Array new: 9 withAll: each value first) , (Array new: 4 withAll: each value second)
					, (Array new: 4 withAll: each value third) ]
]

{ #category : 'tests - whole images' }
WebPLossyEncoderTest >> testContentsAgain [
	"The same encoder can be used for another quality."

	| picture encoder first |
	picture := self photo: 80 @ 80.
	encoder := WebPLossyEncoder on: picture.
	encoder quality: 70.
	first := encoder contents.
	encoder quality: 20.
	self assert: encoder contents size < first size.
	encoder quality: 70.
	self assert: encoder contents equals: first
]

{ #category : 'tests - whole images' }
WebPLossyEncoderTest >> testEveryQuality [
	"A higher quality takes more bytes and loses less."

	| picture sizes errors |
	picture := self photo: 90 @ 70.
	sizes := OrderedCollection new.
	errors := OrderedCollection new.
	#( 0 20 40 60 80 100 ) do: [ :quality |
		| bytes |
		bytes := self assertComesBack: picture quality: quality.
		sizes add: bytes size.
		errors add: (self errorOf: bytes from: picture) ].
	self assert: sizes asArray equals: sizes sorted asArray.
	self assert: errors reversed asArray equals: errors sorted asArray.
	self assert: errors last < 1.5
]

{ #category : 'tests - whole images' }
WebPLossyEncoderTest >> testEverySize [
	"The macroblocks at the edges are only partly in the picture."

	#( 1 2 3 7 8 15 16 17 31 32 33 ) do: [ :width |
		#( 1 2 9 16 17 34 ) do: [ :height |
			self assertComesBack: (self photo: width @ height) quality: 60 ] ]
]

{ #category : 'tests - whole images' }
WebPLossyEncoderTest >> testFrameTag [
	"RFC 6386, section 9.1: a key frame that is shown, its start code, and the size of the picture."

	| bytes |
	bytes := (WebPLossyEncoder on: (self photo: 300 @ 7)) contents.
	self assert: (bytes first bitAnd: 31) equals: 16.
	self assert: (bytes copyFrom: 4 to: 10) equals: #[ 16r9D 16r01 16r2A 44 1 7 0 ]
]

{ #category : 'tests - whole images' }
WebPLossyEncoderTest >> testNoise [
	"The largest levels come from samples that go from 0 to 255 and back."

	| stripes |
	stripes := self picture: 50 @ 40 samples: [ :plane :x :y | (x + (y // 3)) even ifTrue: [ 0 ] ifFalse: [ 255 ] ].
	#( 0 50 100 ) do: [ :quality |
		self assertComesBack: (self noise: 50 @ 40) quality: quality.
		self assertComesBack: stripes quality: quality ]
]

{ #category : 'tests - bits' }
WebPLossyEncoderTest >> testNumbers [

	| encoder bytes decoder |
	encoder := WebPBooleanEncoder new.
	encoder
		literal: 11 count: 4;
		optionalSigned: 0 count: 3;
		optionalSigned: -3 count: 3;
		boolean: true.
	bytes := encoder contents , #[ 0 0 ].
	decoder := WebPBooleanDecoder on: bytes from: 1 to: bytes size.
	self assert: (decoder literal: 4) equals: 11.
	self assert: (decoder optionalSigned: 3) isNil.
	self assert: (decoder optionalSigned: 3) equals: -3.
	self assert: decoder flag
]

{ #category : 'tests - whole images' }
WebPLossyEncoderTest >> testOneColour [
	"All macroblocks after the first one are empty. Each one only takes the four bits of its modes."

	| picture bytes |
	picture := self picture: 640 @ 640 samples: [ :plane :x :y | plane * 60 ].
	bytes := self assertComesBack: picture quality: 75.
	self assert: (self errorOf: bytes from: picture) < 1.
	self assert: bytes size < (1600 // 2)
]

{ #category : 'tests - tokens' }
WebPLossyEncoderTest >> testPrices [
	"The table gives the same price as the way through the tree of the tokens."

	| probabilities quantizer pricer |
	probabilities := WebPLossyTables coefficientProbabilities.
	quantizer := WebPQuantizer type: 2 factors: #( 4 4 ) biases: #( 128 128 ).
	quantizer prices: (WebPTokenPrices probabilities: probabilities).
	pricer := WebPTokenPricer probabilities: probabilities.
	300 timesRepeat: [
		| block store place |
		block := self randomBlock.
		store := WebPLevelStore new.
		place := store addType: 2 context: 2 first: 0 end: block value levels: block key from: 0.
		pricer reset.
		pricer codeBlockAt: place of: store page.
		self
			assert: (quantizer rateOf: block key at: 0 end: block value context: 2)
			equals: pricer price + pricer fixedPrice ]
]

{ #category : 'tests - choices' }
WebPLossyEncoderTest >> testQualityOfTheEdges [
	"The best quality has the smallest factors, and the lowest one the largest."

	| encoder |
	encoder := WebPLossyEncoder on: (self photo: 5 @ 5).
	self assert: (encoder quality: 100; quantizerIndex) equals: 0.
	self assert: (encoder quality: 0; quantizerIndex) equals: 127
]

{ #category : 'tests - residue' }
WebPLossyEncoderTest >> testQuantizer [
	"The numbers are divided by 10 for the first one, and by 20 for the others. A half and less becomes 0 with these biases."

	| quantizer levels coefficients back end |
	quantizer := WebPQuantizer type: 3 factors: #( 10 20 ) biases: #( 110 110 ).
	coefficients := Array new: 16 withAll: 0.
	coefficients
		at: 1 put: -34;
		at: 2 put: 61;
		at: 3 put: 10.
	levels := Array new: 16.
	end := quantizer quantize: coefficients at: 0 into: levels at: 0.
	self assert: end equals: 2.
	self assert: (levels first: end) equals: #( -3 3 ).
	self assert: quantizer squaredError equals: 16 + 1 + 100.
	back := Array new: 16 withAll: 0.
	quantizer restore: levels at: 0 end: end into: back at: 0.
	self assert: back equals: #( -30 60 0 0 0 0 0 0 0 0 0 0 0 0 0 0 )
]

{ #category : 'tests - whole images' }
WebPLossyEncoderTest >> testSmallFirstPartition [
	"The size of the first partition is in the 19 highest bits of the frame tag. The modes that take many bits are left out when they do not fit."

	| picture sizes |
	picture := self photo: 320 @ 320.
	sizes := #( 100000 3400 2900 2600 2410 ) collect: [ :limit |
		         | encoder bytes size |
		         encoder := MockWebPLossyEncoder on: picture.
		         encoder largestFirstPartition: limit.
		         bytes := self assertDecoderAgreesWith: encoder.
		         size := bytes first + ((bytes at: 2) bitShift: 8) + ((bytes at: 3) bitShift: 16) bitShift: -5.
		         self assert: size <= limit.
		         size ].
	self assert: sizes asArray equals: sizes sorted reversed asArray
]

{ #category : 'tests - tokens' }
WebPLossyEncoderTest >> testTokens [
	"What is written is read back, with the probabilities that were counted for it."

	| blocks store counter writer decoder coefficients bytes |
	blocks := (1 to: 500) collect: [ :each | self randomBlock ].
	store := WebPLevelStore new.
	counter := WebPTokenCounter new.
	blocks do: [ :each |
		| place |
		place := store addType: 3 context: 1 first: 0 end: each value levels: each key from: 0.
		counter codeBlockAt: place of: store page ].
	writer := WebPTokenWriter probabilities: counter probabilities.
	store blocksDo: [ :page :position | writer codeBlockAt: position of: page ].
	bytes := writer contents.
	coefficients := Array new: 16.
	decoder := (WebPTokenDecoder on: bytes from: 1 to: bytes size)
		           probabilities: counter probabilities coefficients: coefficients;
		           yourself.
	blocks do: [ :each |
		coefficients atAllPut: 0.
		decoder readBlockAt: 0 type: 3 * 264 context: 1 first: 0 factors: #( 1 1 ).
		self
			assert: ((1 to: 16) collect: [ :index | coefficients at: (WebPLossyTables zigzag at: index) + 1 ])
			equals: each key ]
]

{ #category : 'tests - residue' }
WebPLossyEncoderTest >> testTransform [
	"Without a quantizer, the transform and its inverse give the source back."

	| plane source start coefficients |
	source := (1 to: 256) collect: [ :each | (random nextInteger: 256) - 1 ] as: ByteArray.
	plane := WebPCodedPlane columns: 1 size: 16.
	plane startRow: 0.
	plane takeRow: 0 of: source width: 16 height: 16.
	plane predict: #dc column: 0 row: 0.
	start := plane startOfLine: 0.
	coefficients := Array new: 16.
	plane transform: start into: coefficients at: 0.
	plane addBlock: 0 of: coefficients to: start.
	0 to: 3 do: [ :line |
		0 to: 3 do: [ :column |
			| place |
			place := (plane startOfLine: line) + column.
			self assert: ((plane samples at: place) - (plane source at: place)) abs <= 1 ] ]
]
