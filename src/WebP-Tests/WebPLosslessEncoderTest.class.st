"
I test how the pixels of lossless images are written, by reading them back.
"
Class {
	#name : 'WebPLosslessEncoderTest',
	#superclass : 'TestCase',
	#instVars : [
		'random'
	],
	#category : 'WebP-Tests-Writing',
	#package : 'WebP-Tests',
	#tag : 'Writing'
}

{ #category : 'helpers' }
WebPLosslessEncoderTest >> assert: aRaster comesBackWith: transforms [
	| form |
	form := self read: ((WebPLosslessEncoder on: aRaster) write: aRaster with: transforms).
	self assert: form bits equals: aRaster pixels
]

{ #category : 'helpers' }
WebPLosslessEncoderTest >> assertComesBack: aRaster [
	| form |
	form := self read: (WebPLosslessEncoder on: aRaster) contents.
	self assert: form extent equals: aRaster width @ aRaster height.
	self assert: form bits equals: aRaster pixels
]

{ #category : 'helpers' }
WebPLosslessEncoderTest >> firstRowResidualOf: aRow with: aPredictorWriter [
	"The first row is predicted from the left."

	^ (1 to: aRow size)
		  collect: [ :index |
			  aPredictorWriter
				  difference: (aRow at: index)
				  with: (index = 1 ifTrue: [ 16rFF000000 ] ifFalse: [ aRow at: index - 1 ]) ]
		  as: Bitmap
]

{ #category : 'helpers' }
WebPLosslessEncoderTest >> noise: anExtent colors: aCount [
	"Pixels drawn at random from so many colours."

	| colors |
	colors := (1 to: aCount) collect: [ :each | random nextInteger: 16rFFFFFFFF ].
	^ self raster: anExtent pixels: [ :x :y | colors atRandom: random ]
]

{ #category : 'helpers' }
WebPLosslessEncoderTest >> photo: anExtent [
	"Soft waves with a little noise."

	^ self raster: anExtent pixels: [ :x :y |
		  | light |
		  light := ((x / 9.0) sin + (y / 13.0) cos) * 50 + 120.
		  16rFF000000 + ((light + (random nextInteger: 6)) truncated bitShift: 16)
		  + ((light * 0.8 + (random nextInteger: 6)) truncated bitShift: 8) + (light * 0.6 + (random nextInteger: 6)) truncated ]
]

{ #category : 'helpers' }
WebPLosslessEncoderTest >> raster: anExtent pixels: aBlock [
	"The block takes the place of a pixel, x and y from 0 on."

	| pixels |
	pixels := Bitmap new: anExtent x * anExtent y.
	0 to: anExtent y - 1 do: [ :y |
		0 to: anExtent x - 1 do: [ :x |
			pixels at: y * anExtent x + x + 1 put: (aBlock value: x value: y) ] ].
	^ WebPRaster pixels: pixels width: anExtent x height: anExtent y
]

{ #category : 'helpers' }
WebPLosslessEncoderTest >> read: aByteArray [
	"The pixels of a chunk VP8L."

	^ (WebPImage fromBytes: (WebPTestFiles fileWithChunks: { ('VP8L' -> aByteArray) })) asForm
]

{ #category : 'running' }
WebPLosslessEncoderTest >> setUp [
	super setUp.
	random := Random seed: 42
]

{ #category : 'tests - bits' }
WebPLosslessEncoderTest >> testBits [
	| writer reader numbers bytes |
	numbers := (1 to: 500) collect: [ :each |
		           | count |
		           count := random nextInteger: 24.
		           (random nextInteger: (1 bitShift: count)) - 1 -> count ].
	writer := WebPBitWriter new.
	numbers do: [ :each | writer bits: each key count: each value ].
	self assert: writer size equals: (numbers sum: [ :each | each value ]).
	bytes := writer contents.
	self assert: bytes size equals: (writer size / 8) ceiling.
	reader := WebPBitReader on: bytes from: 1 to: bytes size.
	numbers do: [ :each | self assert: (reader bits: each value) equals: each key ]
]

{ #category : 'tests - codes' }
WebPLosslessEncoderTest >> testCodeLengths [
	"The symbols that are used more have shorter codes. All the codes together fill the tree."

	| code |
	code := WebPPrefixCodeWriter forCounts: #( 0 50 10 0 1 1 30 ).
	self assert: code lengths asArray equals: #( 0 1 3 0 4 4 2 )
]

{ #category : 'tests - copies' }
WebPLosslessEncoderTest >> testColourCache [
	| cache |
	cache := WebPColorCacheWriter bits: 4.
	cache lookFor: (Bitmap withAll: #( 7 7 9 7 9 )) size: 5.
	self assert: cache places first equals: 0.
	self assert: cache places second > 0.
	self assert: cache places third equals: 0.
	self assert: cache places fourth equals: cache places second.
	self assert: cache places fifth > 0
]

{ #category : 'tests - copies' }
WebPLosslessEncoderTest >> testCopyFromTheRowAbove [
	"RFC 9649, section 3.5.2.2: the distance code 1 is the pixel above, and 2 is the one on the left."

	| pattern copies found |
	pattern := self noise: 50 @ 1 colors: 1000.
	copies := (WebPCopyFinder on: (WebPRaster pixels: pattern pixels , pattern pixels width: 50 height: 2)) copies.
	found := OrderedCollection new.
	copies do: [ :position :length :distance | found add: { position. length. distance } ].
	self assert: found asArray equals: #( #( 51 50 1 ) )
]

{ #category : 'tests - forms' }
WebPLosslessEncoderTest >> testDepths [
	"Each form gives the colours that it shows."

	#( 1 2 4 8 16 32 ) do: [ :depth |
		| form back |
		form := Form extent: 21 @ 13 depth: depth.
		form bits: ((1 to: form bits size) collect: [ :each | random nextInteger: 16rFFFFFFFF ] as: Bitmap).
		back := (WebPImage fromBytes: (WebPWriter new
				          keepsTransparentColors: true;
				          form: form;
				          contents)) asForm.
		0 to: 12 do: [ :y |
			0 to: 20 do: [ :x |
				self
					assert: (back pixelValueAt: x @ y)
					equals: (depth > 8
							 ifTrue: [ (form asFormOfDepth: 32) pixelValueAt: x @ y ]
							 ifFalse: [ (form colorAt: x @ y) pixelValueForDepth: 32 ]) ] ] ]
]

{ #category : 'tests - pixels' }
WebPLosslessEncoderTest >> testEveryPrediction [
	"The prediction of the writer is the one of the reader, for pixels where the sums leave the range of a byte."

	| raster writer |
	raster := self noise: 9 @ 6 colors: 1000.
	writer := WebPPredictorWriter new.
	writer setUpFor: raster.
	0 to: 13 do: [ :mode |
		| residual transform row |
		residual := Bitmap new: 9.
		writer predict: mode at: 11 count: 8.
		1 to: 8 do: [ :x |
			residual at: x + 1 put: (writer
					 difference: (raster pixels at: 10 + x)
					 with: (writer predicted at: x)) ].
		residual at: 1 put: (writer
				 difference: (raster pixels at: 10)
				 with: raster pixels first).
		transform := WebPPredictorTransform new
			             width: 9 height: 6;
			             readFrom: (MockWebPSubImages new bits: 2 pixels: {
							              (mode bitShift: 8).
							              (mode bitShift: 8).
							              (mode bitShift: 8).
							              (mode bitShift: 8) });
			             yourself.
		row := (raster rowsFrom: 1 count: 1) pixels.
		row := self firstRowResidualOf: row with: writer.
		transform invertRow: row at: 0.
		transform invertRow: residual at: 1.
		self assert: residual equals: (raster rowsFrom: 2 count: 1) pixels ]
]

{ #category : 'tests - forms' }
WebPLosslessEncoderTest >> testListOfColours [
	| form back |
	form := ColorForm extent: 4 @ 1 depth: 2.
	form colors: {
			Color transparent.
			Color red.
			Color white.
			Color blue }.
	0 to: 3 do: [ :x | form pixelValueAt: x @ 0 put: x ].
	back := (WebPImage fromBytes: (WebPWriter bytesOf: form)) asForm.
	self assert: back bits asArray equals: #( 0 16rFFFF0000 16rFFFFFFFF 16rFF0000FF )
]

{ #category : 'tests - codes' }
WebPLosslessEncoderTest >> testLongestCode [
	"With these counts, the algorithm of Huffman alone gives a code of 23 bits to the rarest symbol."

	| counts code |
	counts := OrderedCollection with: 1 with: 1.
	22 timesRepeat: [ counts add: (counts last: 2) sum ].
	code := WebPPrefixCodeWriter forCounts: counts.
	self assert: code lengths max <= 15.
	self assert: (code lengths sum: [ :each | 1 / (1 bitShift: each) ]) equals: 1
]

{ #category : 'tests - pixels' }
WebPLosslessEncoderTest >> testNumbersOfColours [
	"The number of colours decides how many pixels share one."

	#( 1 2 3 4 5 16 17 255 256 257 1000 ) do: [ :count |
		self assertComesBack: (self noise: 23 @ 19 colors: count) ]
]

{ #category : 'tests - copies' }
WebPLosslessEncoderTest >> testOneColour [
	| raster |
	raster := self raster: 1000 @ 600 pixels: [ :x :y | 16rFF336699 ].
	self assertComesBack: raster.
	self assert: (WebPLosslessEncoder on: raster) contents size < 40
]

{ #category : 'tests - copies' }
WebPLosslessEncoderTest >> testRepeatedPartsAreCopied [
	"The second half is the first one again. So it costs a few bytes only."

	| noise raster |
	noise := self noise: 64 @ 32 colors: 5000.
	raster := WebPRaster pixels: noise pixels , noise pixels width: 64 height: 64.
	self assertComesBack: raster.
	self
		assert: (WebPLosslessEncoder on: raster) contents size
		< ((WebPLosslessEncoder on: noise) contents size * 1.05)
]

{ #category : 'tests - pixels' }
WebPLosslessEncoderTest >> testSizes [
	{ (1 @ 1). (1 @ 2). (2 @ 1). (1 @ 300). (300 @ 1). (3 @ 5). (16 @ 16). (17 @ 33). (257 @ 3) } do: [ :extent |
		self assertComesBack: (self noise: extent colors: 7).
		self assertComesBack: (self photo: extent) ]
]

{ #category : 'tests - codes' }
WebPLosslessEncoderTest >> testSymbolsOfLengths [
	"RFC 9649, section 3.5.2.2: the symbol and the extra bits of a number."

	#( #( 1 0 0 ) #( 4 3 0 ) #( 5 4 1 ) #( 7 5 1 ) #( 9 6 2 ) #( 3072 22 10 ) #( 3073 23 10 ) #( 4096 23 10 ) )
		do: [ :each |
			self assert: (WebPSymbolCounts prefixOf: each first) equals: each allButFirst ]
]

{ #category : 'tests - codes' }
WebPLosslessEncoderTest >> testTilesThatDifferHaveTheirOwnCodes [
	"The left half uses other colours than the right half."

	| tiles grouper |
	tiles := (1 to: 16) collect: [ :index |
		         | counts |
		         counts := WebPSymbolCounts cacheSize: 0.
		         counts
			         addPixels: ((1 to: 4000) collect: [ :each |
						          16rFF000000 + ((random nextInteger: 60) + (index odd ifTrue: [ 0 ] ifFalse: [ 100 ]) bitShift: 8) ])
			         from: 1
			         to: 4000.
		         counts ].
	grouper := WebPTileGrouper on: tiles.
	grouper group.
	self assert: grouper groups size equals: 2.
	self assert: grouper groupOfTile first equals: grouper groupOfTile third.
	self deny: grouper groupOfTile first equals: grouper groupOfTile second
]

{ #category : 'tests - pixels' }
WebPLosslessEncoderTest >> testTransforms [
	"Each list of transforms is used for a picture that would not choose it."

	{ (self photo: 70 @ 40). (self noise: 70 @ 40 colors: 200). (self raster: 70 @ 40 pixels: [ :x :y | x * y * 65793 ]) } do: [ :raster |
		WebPLosslessEncoder transforms do: [ :transforms |
			(transforms allSatisfy: [ :each | each canApplyTo: raster ]) ifTrue: [
				self assert: raster comesBackWith: transforms ] ] ]
]
