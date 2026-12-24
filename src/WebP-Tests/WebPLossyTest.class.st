"
I test the parts of the decoder of lossy images. WebPOfficialFilesTest compares whole images with libwebp.
"
Class {
	#name : 'WebPLossyTest',
	#superclass : 'TestCase',
	#category : 'WebP-Tests-Lossy',
	#package : 'WebP-Tests',
	#tag : 'Lossy'
}

{ #category : 'helpers' }
WebPLossyTest >> filter: aFilterClass samples: anArray level: aLevel with: aSelector [
	"Smooth one place of an edge in the middle of the samples."

	| filter samples |
	samples := anArray asByteArray.
	filter := aFilterClass new
		          setPlanes: #( nil ) sharpness: 0;
		          setLevel: aLevel;
		          yourself.
	filter perform: aSelector withArguments: { samples. (anArray size // 2 + 1). 1. anArray size. 1 }.
	^ samples asArray
]

{ #category : 'helpers' }
WebPLossyTest >> plane [
	"A plane of one macroblock at the start of an image."

	^ (WebPSamplePlane columns: 1 size: 16)
		  startRow: 0;
		  yourself
]

{ #category : 'helpers' }
WebPLossyTest >> samplesOf: aPlane [
	"The first subblock."

	^ (0 to: 3) flatCollect: [ :line |
		  | start |
		  start := aPlane startOfLine: line.
		  (aPlane samples copyFrom: start to: start + 3) asArray ]
]

{ #category : 'tests - bits' }
WebPLossyTest >> testBitsPastTheEnd [
	| decoder |
	decoder := WebPBooleanDecoder on: #[ 16r55 16rAA ] from: 1 to: 2.
	decoder literal: 8.
	self deny: decoder isPastEnd.
	decoder literal: 16.
	self assert: decoder isPastEnd.
	self should: [ decoder checkEnd ] raise: WebPTruncatedError
]

{ #category : 'tests - bits' }
WebPLossyTest >> testBooleans [
	"What the encoder of the RFC writes is read back, for every probability."

	| random encoder decoder bits |
	random := Random seed: 7.
	bits := (1 to: 5000) collect: [ :index |
		        | probability |
		        probability := random nextInteger: 255.
		        ((random nextInteger: 256) > probability ifTrue: [ 1 ] ifFalse: [ 0 ]) -> probability ].
	encoder := MockWebPBooleanEncoder new.
	bits do: [ :each | encoder bit: each key probability: each value ].
	decoder := WebPBooleanDecoder on: encoder bytes from: 1 to: encoder bytes size.
	bits do: [ :each | self assert: (decoder bit: each value) equals: each key ]
]

{ #category : 'tests - whole images' }
WebPLossyTest >> testCutData [
	"The chunk is whole, but its last bytes are missing. Most cuts leave too few bits. Nothing else than an image or an error of this package comes out."

	| chunk refused |
	chunk := WebPTestFiles imageChunkOf: WebPTestFiles lossy.
	refused := 0.
	0 to: chunk value size - 1 do: [ :size |
		[
			| form |
			form := (WebPImage fromBytes:
				         (WebPTestFiles fileWithChunks: { ('VP8 ' -> (chunk value first: size)) })) asForm.
			self assert: form extent equals: 33 @ 18 ]
			on: WebPError
			do: [ :error | refused := refused + 1 ] ].
	self assert: refused > (chunk value size * 3 // 4)
]

{ #category : 'tests - residue' }
WebPLossyTest >> testFirstCoefficient [
	"One coefficient changes all the samples by an eighth of it, with both ways to add it."

	| one all coefficients |
	one := self plane.
	one predict: #dc column: 0 row: 0.
	one addFirst: 80 to: (one startOfLine: 0).
	all := self plane.
	all predict: #dc column: 0 row: 0.
	coefficients := Array new: 400 withAll: 0.
	coefficients at: 1 put: 80.
	all addBlock: 0 of: coefficients to: (all startOfLine: 0).
	self assert: (self samplesOf: one) equals: (Array new: 16 withAll: 138).
	self assert: (self samplesOf: all) equals: (self samplesOf: one).
	self assert: coefficients asSet equals: (Set with: 0)
]

{ #category : 'tests - whole images' }
WebPLossyTest >> testFrameThatIsNoKeyFrame [
	| chunk |
	chunk := WebPTestFiles imageChunkOf: WebPTestFiles lossy.
	chunk value at: 1 put: (chunk value first bitOr: 1).
	self
		should: [ (WebPImage fromBytes: (WebPTestFiles fileWithChunks: { chunk })) asForm ]
		raise: WebPError
]

{ #category : 'tests - colours' }
WebPLossyTest >> testGrey [
	"Without colour, the luma 16 is black and 235 is white (libwebp, yuv.h)."

	#( 16 16rFF000000 235 16rFFFFFFFF ) pairsDo: [ :luma :expected |
		| planes converter |
		planes := #( 16 8 8 ) collect: [ :size | WebPFilteredPlane columns: 1 size: size ].
		planes first samples atAllPut: luma.
		planes allButFirst do: [ :each | each samples atAllPut: 128 ].
		converter := WebPRowConverter width: 5 height: 3 planes: planes.
		self
			assert: (converter rowAt: 2 firstLine: 0) asArray
			equals: (Array new: 5 withAll: expected) ]
]

{ #category : 'tests - bits' }
WebPLossyTest >> testLargestCoefficient [
	"The largest number of a token is 2114 (RFC 6386, section 13.2). With a factor of 157 it does not fit in 16 bits: libwebp keeps the lower 16 bits, with their sign."

	| probabilities encoder coefficients |
	probabilities := WebPLossyTables coefficientProbabilities.
	encoder := MockWebPBooleanEncoder new.
	#( 1 2 3 4 7 9 11 ) do: [ :index | encoder bit: 1 probability: (probabilities at: index) ].
	WebPLossyTables largeValueProbabilities last do: [ :each | encoder bit: 1 probability: each ].
	encoder
		bit: 0 probability: 128;
		bit: 0 probability: (probabilities at: (WebPLossyTables bandOffsets at: 2) + 23).
	{
		(4 -> 8456).
		(157 -> 4218) } do: [ :each |
			coefficients := Array new: 16 withAll: 0.
			(WebPTokenDecoder on: encoder bytes from: 1 to: encoder bytes size)
				probabilities: probabilities coefficients: coefficients;
				readBlockAt: 0
				type: 0
				context: 0
				first: 0
				factors: {
						each key.
						each key }.
			self assert: coefficients first equals: each value ]
]

{ #category : 'tests - prediction' }
WebPLossyTest >> testMacroblockAtTheCorner [
	"RFC 6386, section 12.2: outside of the image the samples are 127 above and 129 on the left."

	#( #dc 128 #vertical 127 #horizontal 129 #trueMotion 129 ) pairsDo: [ :mode :expected |
		| plane start |
		plane := self plane.
		plane predict: mode column: 0 row: 0.
		start := plane startOfLine: 15.
		self
			assert: (plane samples copyFrom: start to: start + 15) asSet
			equals: (Set with: expected) ]
]

{ #category : 'tests - filters' }
WebPLossyTest >> testNoFilterWithLevelZero [
	| plane before |
	plane := WebPFilteredPlane columns: 2 size: 16.
	plane samples at: (plane startOfLine: 0) + 15 put: 9.
	before := plane samples copy.
	(WebPNormalLoopFilter new
		 setPlanes: { plane } sharpness: 0;
		 yourself) filterColumn: 1 row: 0 level: 0 inner: true.
	self assert: plane samples equals: before
]

{ #category : 'tests - filters' }
WebPLossyTest >> testNormalFilterOfMacroblocks [
	"RFC 6386, section 15.3: MBfilter. The difference w is -8 + 3 * 8 = 16, and (27 * w + 63) >> 7, (18 * w + 63) >> 7 and (9 * w + 63) >> 7 are 3, 2 and 1."

	self
		assert: (self
				 filter: WebPNormalLoopFilter
				 samples: #( 100 100 100 100 108 108 108 108 )
				 level: 20
				 with: #filterMacroblockEdgeOf:from:across:along:count:)
		equals: #( 100 101 102 103 105 106 107 108 )
]

{ #category : 'tests - bits' }
WebPLossyTest >> testNumbers [
	| encoder decoder |
	encoder := MockWebPBooleanEncoder new.
	#( 1 0 1 1 "11" 0 "no number" 1 0 1 1 1 "-3" ) do: [ :bit | encoder bit: bit probability: 128 ].
	decoder := WebPBooleanDecoder on: encoder bytes , #[ 0 0 ] from: 1 to: encoder bytes size + 2.
	self assert: (decoder literal: 4) equals: 11.
	self assert: (decoder optionalSigned: 3) isNil.
	self assert: (decoder optionalSigned: 3) equals: -3
]

{ #category : 'tests - whole images' }
WebPLossyTest >> testPixelsAreThoseOfLibwebp [
	self
		assert: (WebPTestFiles md5Of: (WebPImage fromBytes: WebPTestFiles lossy) asForm)
		equals: 'c2a7225e5c29918f3687cde77eae9a9f'
]

{ #category : 'tests - residue' }
WebPLossyTest >> testSamplesStayInTheirRange [
	| plane |
	plane := self plane.
	plane predict: #dc column: 0 row: 0.
	plane addFirst: 2000 to: (plane startOfLine: 0).
	self assert: (self samplesOf: plane) equals: (Array new: 16 withAll: 255).
	plane addFirst: -4000 to: (plane startOfLine: 0).
	self assert: (self samplesOf: plane) equals: (Array new: 16 withAll: 0)
]

{ #category : 'tests - filters' }
WebPLossyTest >> testSimpleFilter [
	"The step of 4 becomes a step of 2. A step that is larger than the limit is an edge of the picture, and stays."

	self
		assert: (self
				 filter: WebPSimpleLoopFilter
				 samples: #( 100 100 104 104 )
				 level: 10
				 with: #filterInnerEdgeOf:from:across:along:count:)
		equals: #( 100 101 103 104 ).
	self
		assert: (self
				 filter: WebPSimpleLoopFilter
				 samples: #( 100 100 200 200 )
				 level: 10
				 with: #filterInnerEdgeOf:from:across:along:count:)
		equals: #( 100 100 200 200 )
]

{ #category : 'tests - prediction' }
WebPLossyTest >> testSubblockFromAbove [
	"B_VE_PRED takes the average of three samples: (10 + 2 * 20 + 30 + 2) // 4 is 20."

	| plane start |
	plane := self plane.
	start := plane startOfLine: -1.
	plane samples
		replaceFrom: start - 1
		to: start + 4
		with: #[ 10 20 30 40 50 60 ]
		startingAt: 1.
	plane predictVertical: (plane startOfLine: 0).
	self
		assert: (self samplesOf: plane)
		equals: #( 20 30 40 50 20 30 40 50 20 30 40 50 20 30 40 50 )
]

{ #category : 'tests - prediction' }
WebPLossyTest >> testSubblocksOfOneColour [
	"Between neighbours that are all the same, each prediction gives the same again."

	WebPSamplePlane subblockPredictions do: [ :selector |
		| plane |
		plane := self plane.
		plane samples atAllPut: 77.
		plane startOfLine: 0.
		0 to: 3 do: [ :line |
			plane samples
				from: (plane startOfLine: line)
				to: (plane startOfLine: line) + 3
				put: 0 ].
		plane perform: selector with: (plane startOfLine: 0).
		self assert: (self samplesOf: plane) equals: (Array new: 16 withAll: 77) ]
]

{ #category : 'tests - bits' }
WebPLossyTest >> testValueStaysSmall [
	"No encoder writes data that starts with 255. The value must not grow with each byte that is read."

	| reader |
	reader := WebPBooleanDecoder on: (ByteArray new: 1000 withAll: 255) from: 1 to: 1000.
	7000 timesRepeat: [
		reader flag.
		self assert: (reader instVarNamed: 'value') < (1 bitShift: 40) ]
]
