"
I remember what the encoder chose for each macroblock: its modes, its segment, and whether it has no coefficient. All this is written before the coefficients, so it has to wait until the whole image is encoded.

The modes of the subblocks have a border of one mode above and on the left. The modes outside of the image are DC, which is 0 (RFC 6386, section 11.3).

	(WebPMacroblockMap columns: 2 rows: 1) count
"
Class {
	#name : 'WebPMacroblockMap',
	#superclass : 'Object',
	#instVars : [
		'columns',
		'rows',
		'stride',
		'lumaModes',
		'chromaModes',
		'subblockModes',
		'segments',
		'skips',
		'usesSkips'
	],
	#classVars : [
		'ModePaths',
		'ModePrices'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'instance creation' }
WebPMacroblockMap class >> columns: aColumnCount rows: aRowCount [

	^ self new
		  setColumns: aColumnCount rows: aRowCount;
		  yourself
]

{ #category : 'class initialization' }
WebPMacroblockMap class >> initialize [

	WebPTokenPricer initialize.
	ModePaths := (0 to: 9) collect: [ :mode | self pathTo: mode ].
	ModePrices := Array new: 1000.
	0 to: 99 do: [ :context |
		ModePaths withIndexDo: [ :path :index |
			ModePrices at: context * 10 + index put: (path inject: 0 into: [ :sum :step |
					 sum + (WebPTokenPricer
						  priceOf: step second
						  probability: (WebPLossyTables subblockModeProbabilities at: context * 9 + step first)) ]) ] ]
]

{ #category : 'accessing' }
WebPMacroblockMap class >> modePrices [
	"What it costs to write the mode of a subblock, in bits times 256: ten prices for each mode of the block above and each mode of the block on the left."

	^ ModePrices
]

{ #category : 'private' }
WebPMacroblockMap class >> pathTo: aMode [
	"The decisions that lead to a mode in the tree of RFC 6386, section 11.2, each with the place of its probability and its bit."

	| tree place path |
	tree := WebPLossyTables subblockModeTree.
	path := OrderedCollection new.
	place := tree allButFirst indexOf: aMode negated.
	[
		path addFirst: {
				(place // 2 + 1).
				(place \\ 2) }.
		place > 1 ] whileTrue: [ place := (tree indexOf: place // 2 * 2) - 1 ].
	^ path asArray
]

{ #category : 'accessing' }
WebPMacroblockMap >> columns [

	^ columns
]

{ #category : 'accessing' }
WebPMacroblockMap >> count [

	^ columns * rows
]

{ #category : 'adding' }
WebPMacroblockMap >> note: aMacroblock column: aColumn row: aRow skips: aBoolean [
	"Remember the modes of a macroblock. When it is predicted whole, its neighbours suppose the same mode for all its subblocks."

	| index start |
	index := aRow * columns + aColumn + 1.
	skips at: index put: (aBoolean ifTrue: [ 1 ] ifFalse: [ 0 ]).
	chromaModes at: index put: (WebPLossyTables wholeModes indexOf: aMacroblock chromaMode) - 1.
	start := self startOfColumn: aColumn row: aRow.
	aMacroblock hasSubblockModes
		ifTrue: [
			lumaModes at: index put: 4.
			0 to: 3 do: [ :y |
				subblockModes
					replaceFrom: start + (y * stride)
					to: start + (y * stride) + 3
					with: aMacroblock subblockModes
					startingAt: y * 4 + 1 ] ]
		ifFalse: [
			| mode |
			mode := (WebPLossyTables wholeModes indexOf: aMacroblock lumaMode) - 1.
			lumaModes at: index put: mode.
			0 to: 3 do: [ :y |
				subblockModes from: start + (y * stride) to: start + (y * stride) + 3 put: mode ] ]
]

{ #category : 'private' }
WebPMacroblockMap >> probabilityOf: aPart of: aCount [

	aCount = 0 ifTrue: [ ^ 255 ].
	^ ((aPart * 256 / aCount) rounded max: 1) min: 255
]

{ #category : 'accessing' }
WebPMacroblockMap >> rows [

	^ rows
]

{ #category : 'accessing' }
WebPMacroblockMap >> segmentAt: anIndex [
	"The segment of a macroblock, from 0 to 3. The macroblocks are numbered from 1 on, row by row."

	^ segments at: anIndex
]

{ #category : 'accessing' }
WebPMacroblockMap >> segmentProbabilities [
	"RFC 6386, section 9.3: whether the segment is 0 or 1, then which one it is of these two, then which one of the other two."

	| counts |
	counts := Array new: 4 withAll: 0.
	segments do: [ :each | counts at: each + 1 put: (counts at: each + 1) + 1 ].
	^ {
		  (self probabilityOf: counts first + counts second of: self count).
		  (self probabilityOf: counts first of: counts first + counts second).
		  (self probabilityOf: counts third of: counts third + counts fourth) }
]

{ #category : 'accessing' }
WebPMacroblockMap >> segments: aByteArray [

	segments := aByteArray
]

{ #category : 'initialization' }
WebPMacroblockMap >> setColumns: aColumnCount rows: aRowCount [

	columns := aColumnCount.
	rows := aRowCount.
	stride := columns * 4 + 1.
	usesSkips := true.
	lumaModes := ByteArray new: columns * rows.
	chromaModes := ByteArray new: columns * rows.
	segments := ByteArray new: columns * rows.
	skips := ByteArray new: columns * rows.
	subblockModes := ByteArray new: (rows * 4 + 1) * stride
]

{ #category : 'accessing' }
WebPMacroblockMap >> skipProbability [
	"The probability that a macroblock has coefficients, out of 256, or nil when the image does not tell the empty ones."

	^ usesSkips ifTrue: [ self probabilityOf: self count - (skips occurrencesOf: 1) of: self count ]
]

{ #category : 'accessing' }
WebPMacroblockMap >> startOfColumn: aColumn row: aRow [
	"The index of the mode of the first subblock of a macroblock."

	^ (aRow * 4 + 1) * stride + (aColumn * 4) + 2
]

{ #category : 'accessing' }
WebPMacroblockMap >> stride [
	"The distance from the mode of a subblock to the one below it."

	^ stride
]

{ #category : 'accessing' }
WebPMacroblockMap >> subblockModes [
	"The modes of all the subblocks. See startOfColumn:row:."

	^ subblockModes
]

{ #category : 'testing' }
WebPMacroblockMap >> usesSkips [

	^ usesSkips
]

{ #category : 'accessing' }
WebPMacroblockMap >> usesSkips: aBoolean [
	"Whether the image says for each macroblock that it is empty."

	usesSkips := aBoolean
]

{ #category : 'private' }
WebPMacroblockMap >> writeChromaMode: aMode on: anEncoder [
	"RFC 6386, section 11.2."

	aMode = 0 ifTrue: [ ^ anEncoder bit: 0 probability: 142 ].
	anEncoder bit: 1 probability: 142.
	aMode = 2 ifTrue: [ ^ anEncoder bit: 0 probability: 114 ].
	anEncoder bit: 1 probability: 114.
	anEncoder bit: (aMode = 1 ifTrue: [ 1 ] ifFalse: [ 0 ]) probability: 183
]

{ #category : 'private' }
WebPMacroblockMap >> writeLumaModeAt: anIndex on: anEncoder [
	"RFC 6386, section 11.2."

	| mode |
	mode := lumaModes at: anIndex.
	mode = 4 ifTrue: [
		anEncoder bit: 0 probability: 145.
		^ self writeSubblockModesAt: anIndex on: anEncoder ].
	anEncoder bit: 1 probability: 145.
	anEncoder bit: (mode odd ifTrue: [ 1 ] ifFalse: [ 0 ]) probability: 156.
	mode odd
		ifTrue: [ anEncoder bit: (mode = 1 ifTrue: [ 1 ] ifFalse: [ 0 ]) probability: 128 ]
		ifFalse: [ anEncoder bit: mode // 2 probability: 163 ]
]

{ #category : 'writing' }
WebPMacroblockMap >> writeOn: anEncoder segmentProbabilities: anArray skipProbability: aProbability [
	"RFC 6386, sections 10, 11 and 19.3. There are no segmentProbabilities when all macroblocks are in the same segment."

	1 to: self count do: [ :index |
		anArray ifNotNil: [ self writeSegment: (segments at: index) with: anArray on: anEncoder ].
		aProbability ifNotNil: [ anEncoder bit: (skips at: index) probability: aProbability ].
		self writeLumaModeAt: index on: anEncoder.
		self writeChromaMode: (chromaModes at: index) on: anEncoder ]
]

{ #category : 'private' }
WebPMacroblockMap >> writeSegment: aNumber with: anArray on: anEncoder [

	anEncoder bit: aNumber // 2 probability: anArray first.
	anEncoder bit: aNumber \\ 2 probability: (anArray at: aNumber // 2 + 2)
]

{ #category : 'private' }
WebPMacroblockMap >> writeSubblockModesAt: anIndex on: anEncoder [
	"RFC 6386, section 11.3."

	| start probabilities |
	probabilities := WebPLossyTables subblockModeProbabilities.
	start := self startOfColumn: anIndex - 1 \\ columns row: anIndex - 1 // columns.
	0 to: 15 do: [ :block |
		| place context |
		place := start + ((block bitShift: -2) * stride) + (block bitAnd: 3).
		context := (subblockModes at: place - stride) * 10 + (subblockModes at: place - 1).
		(ModePaths at: (subblockModes at: place) + 1) do: [ :step |
			anEncoder bit: step second probability: (probabilities at: context * 9 + step first) ] ]
]
