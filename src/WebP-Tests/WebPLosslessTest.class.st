"
I test the parts of the decoder of lossless images. WebPOfficialFilesTest compares whole images with libwebp.
"
Class {
	#name : 'WebPLosslessTest',
	#superclass : 'TestCase',
	#category : 'WebP-Tests-Lossless',
	#package : 'WebP-Tests',
	#tag : 'Lossless'
}

{ #category : 'helpers' }
WebPLosslessTest >> formulasOfPredictions [
	"RFC 9649, section 4.1. The arguments are the left, top, top right and top left components, and the shift of the component."

	| average clamp |
	average := [ :a :b | a + b // 2 ].
	clamp := [ :a | (a max: 0) min: 255 ].
	^ {
		  [ :l :t :tr :tl :shift | shift = 24 ifTrue: [ 255 ] ifFalse: [ 0 ] ].
		  [ :l :t :tr :tl :shift | l ].
		  [ :l :t :tr :tl :shift | t ].
		  [ :l :t :tr :tl :shift | tr ].
		  [ :l :t :tr :tl :shift | tl ].
		  [ :l :t :tr :tl :shift | average value: (average value: l value: tr) value: t ].
		  [ :l :t :tr :tl :shift | average value: l value: tl ].
		  [ :l :t :tr :tl :shift | average value: l value: t ].
		  [ :l :t :tr :tl :shift | average value: tl value: t ].
		  [ :l :t :tr :tl :shift | average value: t value: tr ].
		  [ :l :t :tr :tl :shift |
		  average value: (average value: l value: tl) value: (average value: t value: tr) ].
		  [ :l :t :tr :tl :shift | 0 ].
		  [ :l :t :tr :tl :shift | clamp value: l + t - tl ].
		  [ :l :t :tr :tl :shift |
		  | half |
		  half := average value: l value: t.
		  clamp value: half + (half - tl quo: 2) ] }
]

{ #category : 'helpers' }
WebPLosslessTest >> from: aPixel to: anotherPixel [
	"The difference of two pixels, for each component."

	^ (0 to: 24 by: 8) inject: 0 into: [ :sum :shift |
		  sum + ((((anotherPixel bitShift: 0 - shift) bitAnd: 255)
			    - ((aPixel bitShift: 0 - shift) bitAnd: 255) bitAnd: 255) bitShift: shift) ]
]

{ #category : 'helpers' }
WebPLosslessTest >> invert: aTransform rows: aCollection [
	"Undo the transform on rows of pixels, given as arrays."

	^ aCollection withIndexCollect: [ :pixels :index |
		  | row |
		  row := Bitmap withAll: pixels.
		  aTransform invertRow: row at: index - 1.
		  row asArray ]
]

{ #category : 'helpers' }
WebPLosslessTest >> predictor: aNumber [
	"A transform for a small image, with one block that uses this prediction."

	| decoder |
	decoder := MockWebPSubImages new bits: 0 pixels: { (aNumber bitShift: 8) }.
	^ WebPPredictorTransform new
		  width: 3 height: 2;
		  readFrom: decoder;
		  yourself
]

{ #category : 'helpers' }
WebPLosslessTest >> selectLeft: left top: top corner: corner [
	"RFC 9649, section 4.1: Select."

	| toLeft toTop |
	toLeft := 0.
	toTop := 0.
	0 to: 24 by: 8 do: [ :shift |
		| l t c |
		l := (left bitShift: 0 - shift) bitAnd: 255.
		t := (top bitShift: 0 - shift) bitAnd: 255.
		c := (corner bitShift: 0 - shift) bitAnd: 255.
		toLeft := toLeft + (l + t - c - l) abs.
		toTop := toTop + (l + t - c - t) abs ].
	^ toLeft < toTop ifTrue: [ left ] ifFalse: [ top ]
]

{ #category : 'tests - bits' }
WebPLosslessTest >> testBits [
	| reader |
	reader := WebPBitReader on: #[ 2r10110101 2r00000011 ] from: 1 to: 2.
	self assert: reader bit equals: 1.
	self assert: (reader bits: 3) equals: 2r010.
	self assert: (reader bits: 6) equals: 2r111011.
	self assert: reader offset equals: 1.
	reader checkEnd
]

{ #category : 'tests - bits' }
WebPLosslessTest >> testBitsAfterTheEnd [
	| reader |
	reader := WebPBitReader on: #[ 1 2 3 ] from: 1 to: 2.
	self assert: (reader bits: 24) equals: 16r0201.
	self should: [ reader checkEnd ] raise: WebPTruncatedError.
	self should: [ 20 timesRepeat: [ reader bits: 24 ] ] raise: WebPTruncatedError
]

{ #category : 'tests - prefix codes' }
WebPLosslessTest >> testCanonicalOrder [
	"The codes are 0 for the symbol 1, 10 for 0 and 11 for 2."

	| code reader |
	code := WebPPrefixCode fromLengths: #[ 2 1 2 ] shift: 0.
	reader := WebPBitReader on: #[ 2r11010 ] from: 1 to: 1.
	self assert: ((1 to: 3) collect: [ :each | code nextFrom: reader ]) equals: #( 1 0 2 )
]

{ #category : 'tests - prefix codes' }
WebPLosslessTest >> testCodeOfOneSymbolTakesNoBit [
	| code reader |
	code := WebPPrefixCode fromLengths: #[ 0 0 5 ] shift: 0.
	reader := WebPBitReader on: #[ 255 ] from: 1 to: 1.
	self assert: (code nextFrom: reader) equals: 2.
	self assert: (reader bits: 8) equals: 255
]

{ #category : 'tests - broken files' }
WebPLosslessTest >> testCutData [
	"The chunk is whole, but its last bytes are missing."

	| chunk |
	chunk := WebPTestFiles imageChunkOf: WebPTestFiles lossless.
	5 to: chunk value size - 2 do: [ :size |
		| image |
		image := WebPImage fromBytes: (WebPTestFiles fileWithChunks: { ('VP8L' -> (chunk value first: size)) }).
		self should: [ image asForm ] raise: WebPError ]
]

{ #category : 'tests - pixels' }
WebPLosslessTest >> testEmptyPlaceOfTheColourCache [
	"RFC 9649, section 5.2.3: every pixel goes into the colour cache, also one that comes from it. A cache of 2 places: the first pixel goes into the place 0. The second one is what is in the place 1, where nothing was written. It is 0, and goes into the place 0. The third one is what is in the place 0. dwebp gives these pixels."

	| data image |
	data := #[ 47 2 0 0 16 6 129 64 146 191 59 192 23 160 1 253 47 128 3 ].
	image := WebPImage fromBytes: (WebPTestFiles fileWithChunks: { ('VP8L' -> data) }).
	self assert: image asForm bits asArray equals: #( 16rFF000001 0 0 )
]

{ #category : 'tests - pixels' }
WebPLosslessTest >> testEveryPixel [
	| form |
	form := (WebPImage fromBytes: WebPTestFiles lossless) asForm.
	0 to: form height - 1 do: [ :y |
		0 to: form width - 1 do: [ :x |
			self
				assert: (form pixelValueAt: x @ y)
				equals: (WebPTestFiles losslessPixelAt: x @ y) ] ]
]

{ #category : 'tests - transforms' }
WebPLosslessTest >> testEveryPrediction [
	"The expected values are computed for each component, from the formulas of the RFC."

	| above left formulas |
	above := #( 16r10FA8003 16rF0057F90 16r33AA01FF ).
	left := 16r7F10FE41.
	formulas := self formulasOfPredictions.
	0 to: 13 do: [ :number |
		| rows expected |
		rows := self invert: (self predictor: number) rows: {
				        { (above first - 16rFF000000 bitAnd: 16rFFFFFFFF). (self from: above first to: (above at: 2)).
				        (self from: (above at: 2) to: (above at: 3)) }.
				        { (self from: above first to: left). 0. 0 } }.
		self assert: rows first equals: above.
		expected := 0.
		0 to: 24 by: 8 do: [ :shift |
			| components |
			components := { left. (above at: 2). (above at: 3). above first } collect: [ :pixel |
				              (pixel bitShift: 0 - shift) bitAnd: 255 ].
			expected := expected + (((formulas at: number + 1)
				             valueWithArguments: (components copyWith: shift)) bitShift: shift) ].
		number = 11 ifTrue: [ expected := self selectLeft: left top: (above at: 2) corner: above first ].
		self assert: (rows last at: 2) equals: expected ]
]

{ #category : 'tests - prefix codes' }
WebPLosslessTest >> testIncompleteCodes [
	self assert: (WebPPrefixCode fromLengths: #[ 0 0 0 ] shift: 0) isNil.
	self assert: (WebPPrefixCode fromLengths: #[ 1 2 0 ] shift: 0) isNil.
	self assert: (WebPPrefixCode fromLengths: #[ 1 1 1 ] shift: 0) isNil
]

{ #category : 'tests - broken files' }
WebPLosslessTest >> testLargeSizeWithoutData [
	"The header announces 16384 by 16384 pixels, and no data follows."

	| image |
	image := WebPImage fromBytes:
		         (WebPTestFiles fileWithChunks: { ('VP8L' -> #[ 16r2F 255 255 255 15 ]) }).
	self assert: image extent equals: 16384 @ 16384.
	self should: [ image asForm ] raise: WebPError
]

{ #category : 'tests - prefix codes' }
WebPLosslessTest >> testLongCodes [
	"The code of the symbol n is n times 1 and a 0, but the last one has no 0. So the longest need the second tables."

	| code |
	code := WebPPrefixCode fromLengths: ((1 to: 15) asArray copyWith: 15) shift: 0.
	0 to: 15 do: [ :symbol |
		| value reader |
		value := (1 bitShift: symbol) - 1.
		reader := WebPBitReader on: (WebPTestFiles uint32: value) from: 1 to: 4.
		self assert: (code nextFrom: reader) equals: symbol.
		self assert: 32 - reader bitCount equals: (symbol + 1 min: 15) ]
]

{ #category : 'tests - pixels' }
WebPLosslessTest >> testPalette [
	| form colors |
	form := (WebPImage fromBytes: WebPTestFiles palette) asForm.
	colors := #( 16rFFFF0000 16rFF008000 0 ).
	0 to: form height - 1 do: [ :y |
		0 to: form width - 1 do: [ :x |
			self
				assert: (form pixelValueAt: x @ y)
				equals: (colors at: x // 3 + (y // 2) \\ 3 + 1) ] ]
]

{ #category : 'tests - transforms' }
WebPLosslessTest >> testPredictionsOfTheBorders [
	"Black, then the left pixel in the first row. The first pixel of the next rows is predicted from above."

	self
		assert: (self
				 invert: (self predictor: 0)
				 rows: #( #( 16r01020304 16r01010101 16r0 ) #( 16r00000001 16r5 16rFF000006 ) ))
		equals: #( #( 16r00020304 16r01030405 16r01030405 ) #( 16r00020305 16rFF000005 16rFE000006 ) )
]

{ #category : 'tests - transforms' }
WebPLosslessTest >> testSubtractGreen [
	self
		assert: (self
				 invert: (WebPSubtractGreenTransform new width: 1 height: 1)
				 rows: #( #( 16r80F020E5 ) ))
		equals: #( #( 16r80102005 ) )
]

{ #category : 'tests - broken files' }
WebPLosslessTest >> testWrongSignature [
	self
		should: [ WebPImage fromBytes: (WebPTestFiles fileWithChunks: { ('VP8L' -> #[ 16r2E 0 0 0 0 0 0 0 ]) }) ]
		raise: WebPError
]
