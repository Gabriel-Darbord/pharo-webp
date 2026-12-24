"
I choose how a macroblock is predicted, and compute the levels that correct the prediction. For that I try the modes and compare what they cost: the error that is left, and the bits, which the segment turns into an error.

After that the macroblock is rebuilt in the planes as a decoder does it, since the next ones are predicted from it. The map remembers the modes, and I remember which blocks of the neighbours have coefficients, as WebPMacroblockReader does.

The levels have the same order as the coefficients of a WebPMacroblock: 16 for each block, and the block of the first coefficients is the last one. For each block I also keep its end, which is the place after its last level that is not 0.

	| planes prices segment coder |
	planes := #( 16 8 8 ) collect: [ :size | WebPCodedPlane columns: 1 size: size ].
	planes do: [ :each | each startRow: 0 ].
	prices := WebPTokenPrices probabilities: WebPLossyTables coefficientProbabilities.
	segment := WebPLossySegment index: 40.
	segment prices: prices.
	coder := WebPMacroblockCoder planes: planes map: (WebPMacroblockMap columns: 1 rows: 1).
	coder
		budget: (WebPModeBudget bits: 1000 for: 1);
		startRow: 0;
		codeColumn: 0 segment: segment
"
Class {
	#name : 'WebPMacroblockCoder',
	#superclass : 'Object',
	#instVars : [
		'planes',
		'map',
		'macroblock',
		'segment',
		'column',
		'row',
		'coefficients',
		'levels',
		'ends',
		'trialLevels',
		'trialEnds',
		'blockLevels',
		'bestBlockLevels',
		'aboveFlags',
		'leftFlags',
		'tops',
		'lefts',
		'budget',
		'modesPrice'
	],
	#classVars : [
		'ChromaModePrices',
		'SubblocksPrice',
		'WholeModePrices'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'class initialization' }
WebPMacroblockCoder class >> initialize [
	"The prices of the modes of a whole macroblock, in the order of WebPLossyTables class>>wholeModes, and the price of saying that each subblock has its own. The probabilities are those of RFC 6386, section 11.2."

	| zero one |
	WebPTokenPricer initialize.
	zero := [ :probability | WebPTokenPricer priceOf: 0 probability: probability ].
	one := [ :probability | WebPTokenPricer priceOf: 1 probability: probability ].
	SubblocksPrice := zero value: 145.
	WholeModePrices := {
		                   ((zero value: 156) + (zero value: 163)).
		                   ((one value: 156) + (one value: 128)).
		                   ((zero value: 156) + (one value: 163)).
		                   ((one value: 156) + (zero value: 128)) } collect: [ :each |
		                   each + (one value: 145) ].
	ChromaModePrices := {
		                    (zero value: 142).
		                    ((one value: 142) + (one value: 114) + (one value: 183)).
		                    ((one value: 142) + (zero value: 114)).
		                    ((one value: 142) + (one value: 114) + (zero value: 183)) }
]

{ #category : 'instance creation' }
WebPMacroblockCoder class >> planes: aCollection map: aMacroblockMap [
	"The planes are three WebPCodedPlanes: the luma and the two chromas."

	^ self new
		  setPlanes: aCollection map: aMacroblockMap;
		  yourself
]

{ #category : 'storing' }
WebPMacroblockCoder >> addBlock: aBlock type: aType above: aboveIndex left: leftIndex to: aStore counter: aTokenCounter [

	| above end first position |
	above := column * 9 + aboveIndex.
	end := ends at: aBlock + 1.
	first := aType = 0 ifTrue: [ 1 ] ifFalse: [ 0 ].
	position := aStore
		            addType: aType
		            context: (aboveFlags at: above) + (leftFlags at: leftIndex)
		            first: first
		            end: end
		            levels: levels
		            from: aBlock * 16.
	aTokenCounter codeBlockAt: position of: aStore page.
	aboveFlags at: above put: (leftFlags at: leftIndex put: (end > first ifTrue: [ 1 ] ifFalse: [ 0 ]))
]

{ #category : 'storing' }
WebPMacroblockCoder >> addLevelsTo: aStore counter: aTokenCounter [
	"Give the blocks of the last macroblock to the store, in the order of RFC 6386, section 13, and count their tokens. When the image can say that a macroblock is empty, such a one has no tokens."

	| type skips |
	skips := map usesSkips and: [ self hasNoLevels ].
	map note: macroblock column: column row: row skips: skips.
	skips ifTrue: [ ^ self clearFlags ].
	type := 3.
	macroblock hasSubblockModes ifFalse: [
		type := 0.
		self addBlock: 24 type: 1 above: 9 left: 9 to: aStore counter: aTokenCounter ].
	0 to: 15 do: [ :block |
		self
			addBlock: block
			type: type
			above: (block bitAnd: 3) + 1
			left: (block bitShift: -2) + 1
			to: aStore
			counter: aTokenCounter ].
	WebPMacroblockReader chromaBlocks do: [ :each |
		self
			addBlock: each first
			type: 2
			above: each second
			left: each third
			to: aStore
			counter: aTokenCounter ]
]

{ #category : 'initialization' }
WebPMacroblockCoder >> budget: aModeBudget [

	budget := aModeBudget
]

{ #category : 'private - chroma' }
WebPMacroblockCoder >> chooseChroma [
	"Find the best of the four modes that predict both chromas."

	| best price |
	best := SmallInteger maxVal.
	self wholeModes withIndexDo: [ :mode :index |
		| cost |
		cost := self costOfChroma: mode price: (ChromaModePrices at: index) below: best.
		cost < best ifTrue: [
			best := cost.
			price := ChromaModePrices at: index.
			macroblock chromaMode: mode.
			levels replaceFrom: 257 to: 384 with: trialLevels startingAt: 257.
			ends replaceFrom: 17 to: 24 with: trialEnds startingAt: 17 ] ].
	modesPrice := modesPrice + price
]

{ #category : 'private' }
WebPMacroblockCoder >> chooseLuma [
	"Both ways start from the same neighbours. The second one rebuilds the luma as it goes, but the first one does not. The search among the modes of the sixteen blocks takes most of the time, and it wins next to nothing when the whole prediction leaves nothing to correct inside the blocks."

	| cost |
	cost := self chooseWholeLuma.
	((budget allowsSubblockModes and: [ self hasLumaLevels ]) and: [ self chooseSubblocksBelow: cost ])
		ifTrue: [ self exchangeTrial ]
		ifFalse: [ self rebuildWholeLuma ]
]

{ #category : 'private - subblocks' }
WebPMacroblockCoder >> chooseSubblock: aBlock at: anIndex place: aPlace [
	"Try the ten modes for a block of luma, which starts at the index in its plane. The place is the one of its mode in the map. Answer the cost of the best mode."

	| luma quantizer lambda modes prices firstPrice flags best bestMode bestEnd |
	luma := planes first.
	quantizer := segment quantizers at: 4.
	lambda := segment lumaLambda.
	modes := map subblockModes.
	prices := WebPMacroblockMap modePrices.
	firstPrice := ((modes at: aPlace - map stride) * 100) + ((modes at: aPlace - 1) * 10) + 1.
	flags := (tops at: (aBlock bitAnd: 3) + 1) + (lefts at: (aBlock bitShift: -2) + 1).
	best := SmallInteger maxVal.
	0 to: 9 do: [ :mode |
		| end cost |
		luma predictSubblock: mode at: anIndex.
		luma transform: anIndex into: coefficients at: 0.
		end := quantizer quantize: coefficients at: 0 into: blockLevels at: 0.
		cost := (quantizer squaredError bitShift: 12) + ((prices at: firstPrice + mode) * lambda).
		cost < best ifTrue: [
			cost := (quantizer rateOf: blockLevels at: 0 end: end context: flags) * lambda + cost.
			cost < best ifTrue: [
				best := cost.
				bestMode := mode.
				bestEnd := end.
				self exchangeBlockLevels ] ] ].
	modesPrice := modesPrice + (prices at: firstPrice + bestMode).
	modes at: aPlace put: bestMode.
	self rebuildSubblock: aBlock mode: bestMode end: bestEnd at: anIndex.
	^ best
]

{ #category : 'private - subblocks' }
WebPMacroblockCoder >> chooseSubblocksBelow: aLimit [
	"Find a mode for each block of luma, and rebuild it at once, since the next one is predicted from it. Answer whether this costs less than the limit."

	| luma start place cost wholePrice |
	luma := planes first.
	start := (luma startOfLine: 0) + (column * 16).
	luma copyAboveRightAt: start.
	self resetFlags.
	place := map startOfColumn: column row: row.
	wholePrice := modesPrice.
	modesPrice := SubblocksPrice.
	cost := segment lumaLambda * SubblocksPrice.
	0 to: 15 do: [ :block |
		cost := cost + (self
			         chooseSubblock: block
			         at: start + ((block bitShift: -2) * 4 * luma stride) + ((block bitAnd: 3) * 4)
			         place: place + ((block bitShift: -2) * map stride) + (block bitAnd: 3)).
		cost >= aLimit ifTrue: [
			modesPrice := wholePrice.
			^ false ] ].
	trialEnds at: 25 put: 0.
	macroblock lumaMode: nil.
	macroblock hasCoefficients: (macroblock contents anySatisfy: [ :each | each > 0 ]).
	^ true
]

{ #category : 'private - whole luma' }
WebPMacroblockCoder >> chooseWholeLuma [
	"Find the best of the four modes that predict the luma at once. Answer its cost."

	| best |
	best := SmallInteger maxVal.
	self wholeModes withIndexDo: [ :mode :index |
		| cost |
		cost := self costOfWholeLuma: mode price: (WholeModePrices at: index) below: best.
		cost < best ifTrue: [
			best := cost.
			modesPrice := WholeModePrices at: index.
			macroblock lumaMode: mode.
			self exchangeTrial ] ].
	^ best
]

{ #category : 'storing' }
WebPMacroblockCoder >> clearFlags [
	"As WebPMacroblockReader>>skipCoefficientsAt: does it."

	| offset last |
	offset := column * 9.
	last := macroblock hasSubblockModes ifTrue: [ 8 ] ifFalse: [ 9 ].
	aboveFlags from: offset + 1 to: offset + last put: 0.
	leftFlags from: 1 to: last put: 0
]

{ #category : 'coding' }
WebPMacroblockCoder >> codeColumn: aColumn segment: aSegment [
	"Choose the modes of a macroblock and rebuild it. Answer the macroblock."

	column := aColumn.
	segment := aSegment.
	self chooseLuma.
	self chooseChroma.
	self rebuildChroma.
	budget spend: modesPrice.
	^ macroblock
]

{ #category : 'private - chroma' }
WebPMacroblockCoder >> costOfChroma: aMode price: aPrice below: aLimit [

	| quantizer lambda cost |
	quantizer := segment quantizers at: 3.
	lambda := segment chromaLambda.
	cost := aPrice * lambda.
	self resetFlags.
	2 to: 3 do: [ :index | (planes at: index) predict: aMode column: column row: row ].
	WebPMacroblockReader chromaBlocks do: [ :each |
		| block plane end |
		block := each first.
		plane := planes at: (block < 20 ifTrue: [ 2 ] ifFalse: [ 3 ]).
		plane
			transform: (plane startOfLine: (block bitAnd: 2) * 2) + (column * 8) + ((block bitAnd: 1) * 4)
			into: coefficients
			at: 0.
		end := quantizer quantize: coefficients at: 0 into: trialLevels at: block * 16.
		trialEnds at: block + 1 put: end.
		cost := (quantizer squaredError bitShift: 12) + cost.
		cost >= aLimit ifTrue: [ ^ cost ].
		cost := (quantizer
			         rateOf: trialLevels
			         at: block * 16
			         end: end
			         context: (tops at: (each at: 2)) + (lefts at: (each at: 3))) * lambda + cost.
		tops at: (each at: 2) put: (lefts at: (each at: 3) put: (end min: 1)) ].
	^ cost
]

{ #category : 'private - whole luma' }
WebPMacroblockCoder >> costOfWholeLuma: aMode price: aPrice below: aLimit [
	"Predict the luma and compute the levels. I stop when the cost is not below the limit. An error in the block of the first coefficients counts for a quarter, as it is spread over the 16 blocks."

	| quantizer lambda cost end |
	self transformWholeLuma: aMode.
	self resetFlags.
	lambda := segment lumaLambda.
	quantizer := segment quantizers at: 2.
	end := quantizer quantize: coefficients at: 384 into: trialLevels at: 384.
	trialEnds at: 25 put: end.
	cost := (quantizer rateOf: trialLevels at: 384 end: end context: (tops at: 9) + (lefts at: 9)) + aPrice.
	cost := (quantizer squaredError bitShift: 10) + (cost * lambda).
	quantizer := segment quantizers first.
	0 to: 15 do: [ :block |
		| x y |
		end := quantizer quantize: coefficients at: block * 16 into: trialLevels at: block * 16.
		trialEnds at: block + 1 put: end.
		cost := (quantizer squaredError bitShift: 12) + cost.
		cost >= aLimit ifTrue: [ ^ cost ].
		x := (block bitAnd: 3) + 1.
		y := (block bitShift: -2) + 1.
		cost := (quantizer
			         rateOf: trialLevels
			         at: block * 16
			         end: end
			         context: (tops at: x) + (lefts at: y)) * lambda + cost.
		tops at: x put: (lefts at: y put: (end > 1 ifTrue: [ 1 ] ifFalse: [ 0 ])) ].
	^ cost
]

{ #category : 'private - subblocks' }
WebPMacroblockCoder >> exchangeBlockLevels [
	"The last trial becomes the best one."

	| before |
	before := bestBlockLevels.
	bestBlockLevels := blockLevels.
	blockLevels := before
]

{ #category : 'private' }
WebPMacroblockCoder >> exchangeTrial [
	"The last trial becomes the best one."

	| levelsBefore endsBefore |
	levelsBefore := levels.
	endsBefore := ends.
	levels := trialLevels.
	ends := trialEnds.
	trialLevels := levelsBefore.
	trialEnds := endsBefore
]

{ #category : 'private - whole luma' }
WebPMacroblockCoder >> gatherFirstCoefficients [
	"The way back of WebPMacroblock>>spreadFirstCoefficients. The Walsh-Hadamard transform is its own inverse but for the scale: here it divides by 2, and there by 8."

	0 to: 3 do: [ :x |
		| a b c d index |
		index := x * 16 + 1.
		a := (coefficients at: index) + (coefficients at: index + 192).
		b := (coefficients at: index + 64) + (coefficients at: index + 128).
		c := (coefficients at: index + 64) - (coefficients at: index + 128).
		d := (coefficients at: index) - (coefficients at: index + 192).
		index := 385 + x.
		coefficients at: index put: a + b.
		coefficients at: index + 4 put: d + c.
		coefficients at: index + 8 put: a - b.
		coefficients at: index + 12 put: d - c ].
	385 to: 397 by: 4 do: [ :index |
		| a b c d |
		a := (coefficients at: index) + (coefficients at: index + 3).
		b := (coefficients at: index + 1) + (coefficients at: index + 2).
		c := (coefficients at: index + 1) - (coefficients at: index + 2).
		d := (coefficients at: index) - (coefficients at: index + 3).
		coefficients at: index put: (a + b bitShift: -1).
		coefficients at: index + 1 put: (d + c bitShift: -1).
		coefficients at: index + 2 put: (a - b bitShift: -1).
		coefficients at: index + 3 put: (d - c bitShift: -1) ]
]

{ #category : 'private' }
WebPMacroblockCoder >> hasLumaLevels [
	"Whether one of the sixteen blocks has a level beside its first one, which is in the block of the averages."

	1 to: 16 do: [ :index | (ends at: index) > 1 ifTrue: [ ^ true ] ].
	^ false
]

{ #category : 'testing' }
WebPMacroblockCoder >> hasNoLevels [
	"Whether all the blocks of the last macroblock are empty."

	| first |
	first := macroblock hasSubblockModes ifTrue: [ 0 ] ifFalse: [ 1 ].
	1 to: 16 do: [ :index | (ends at: index) > first ifTrue: [ ^ false ] ].
	17 to: 25 do: [ :index | (ends at: index) > 0 ifTrue: [ ^ false ] ].
	^ true
]

{ #category : 'private - chroma' }
WebPMacroblockCoder >> rebuildChroma [

	| quantizer |
	quantizer := segment quantizers at: 3.
	16 to: 23 do: [ :block |
		quantizer
			restore: levels
			at: block * 16
			end: (ends at: block + 1)
			into: macroblock coefficients
			at: block * 16.
		(macroblock noteContentOf: block end: (ends at: block + 1)) ifTrue: [
			macroblock hasCoefficients: true ] ].
	macroblock rebuildChromaIn: planes column: column row: row
]

{ #category : 'private - subblocks' }
WebPMacroblockCoder >> rebuildSubblock: aBlock mode: aMode end: anEnd at: anIndex [
	"Keep the best levels, and make the samples that a decoder gets from them."

	| luma quantizer |
	luma := planes first.
	quantizer := segment quantizers at: 4.
	tops at: (aBlock bitAnd: 3) + 1 put: (lefts at: (aBlock bitShift: -2) + 1 put: (anEnd min: 1)).
	trialLevels replaceFrom: aBlock * 16 + 1 to: aBlock * 16 + 16 with: bestBlockLevels startingAt: 1.
	trialEnds at: aBlock + 1 put: anEnd.
	macroblock subblockModes at: aBlock + 1 put: aMode.
	quantizer restore: bestBlockLevels at: 0 end: anEnd into: macroblock coefficients at: aBlock * 16.
	macroblock noteContentOf: aBlock end: anEnd.
	luma predictSubblock: aMode at: anIndex.
	luma addCoefficientsOf: macroblock block: aBlock at: anIndex
]

{ #category : 'private - whole luma' }
WebPMacroblockCoder >> rebuildWholeLuma [

	| quantizer |
	macroblock hasCoefficients: false.
	quantizer := segment quantizers first.
	0 to: 15 do: [ :block |
		quantizer
			restore: levels
			at: block * 16
			end: (ends at: block + 1)
			into: macroblock coefficients
			at: block * 16 ].
	(ends at: 25) > 0 ifTrue: [
		segment quantizers second
			restore: levels
			at: 384
			end: (ends at: 25)
			into: macroblock coefficients
			at: 384.
		macroblock spreadFirstCoefficients ].
	0 to: 15 do: [ :block |
		(macroblock noteContentOf: block end: (ends at: block + 1)) ifTrue: [
			macroblock hasCoefficients: true ] ].
	macroblock rebuildLumaIn: planes column: column row: row
]

{ #category : 'private' }
WebPMacroblockCoder >> resetFlags [
	"The flags of the neighbours, which change while the blocks of a macroblock are tried."

	tops replaceFrom: 1 to: 9 with: aboveFlags startingAt: column * 9 + 1.
	lefts replaceFrom: 1 to: 9 with: leftFlags startingAt: 1
]

{ #category : 'initialization' }
WebPMacroblockCoder >> setPlanes: aCollection map: aMacroblockMap [

	planes := aCollection.
	map := aMacroblockMap.
	macroblock := WebPMacroblock new.
	coefficients := Array new: 400 withAll: 0.
	levels := Array new: 400 withAll: 0.
	trialLevels := Array new: 400 withAll: 0.
	ends := ByteArray new: 25.
	trialEnds := ByteArray new: 25.
	blockLevels := Array new: 16.
	bestBlockLevels := Array new: 16.
	aboveFlags := ByteArray new: map columns * 9.
	tops := ByteArray new: 9.
	lefts := ByteArray new: 9
]

{ #category : 'coding' }
WebPMacroblockCoder >> startRow: aRow [

	row := aRow.
	leftFlags := ByteArray new: 9
]

{ #category : 'private - whole luma' }
WebPMacroblockCoder >> transformWholeLuma: aMode [
	"Predict the luma and compute the coefficients of the 17 blocks."

	| luma start |
	luma := planes first.
	luma predict: aMode column: column row: row.
	start := (luma startOfLine: 0) + (column * 16).
	0 to: 15 do: [ :block |
		luma
			transform: start + ((block bitShift: -2) * 4 * luma stride) + ((block bitAnd: 3) * 4)
			into: coefficients
			at: block * 16 ].
	self gatherFirstCoefficients
]

{ #category : 'private' }
WebPMacroblockCoder >> wholeModes [
	"The mode DC is the first one, and it has the lowest price."

	^ budget allowsAllWholeModes
		  ifTrue: [ WebPLossyTables wholeModes ]
		  ifFalse: [ #( #dc ) ]
]
