"
I read the macroblocks of a lossy image in their order (RFC 6386, sections 10, 11, 13 and 19.3).

What I read depends on the neighbours above and on the left. For them I keep the modes of the subblocks, and for each block whether it had coefficients: four flags for the luma, two for each chroma, and one for the block of the first coefficients.

	| header |
	header := WebPLossyHeader on: (WebPImage fromFileNamed: 'photo.webp') frames first imageChunk.
	header readFrameHeader.
	(WebPMacroblockReader on: header)
		startRow;
		readColumn: 0 row: 0
"
Class {
	#name : 'WebPMacroblockReader',
	#superclass : 'Object',
	#instVars : [
		'header',
		'modes',
		'partitions',
		'macroblock',
		'columns',
		'aboveModes',
		'leftModes',
		'aboveFlags',
		'leftFlags'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'constants' }
WebPMacroblockReader class >> chromaBlocks [
	"For each block of chroma, its number, and the places of its flags among those of the column above and of the row on the left."

	^ #( #( 16 5 5 ) #( 17 6 5 ) #( 18 5 6 ) #( 19 6 6 ) #( 20 7 7 ) #( 21 8 7 ) #( 22 7 8 ) #( 23 8 8 ) )
]

{ #category : 'instance creation' }
WebPMacroblockReader class >> on: aLossyHeader [
	^ self new
		  setHeader: aLossyHeader;
		  yourself
]

{ #category : 'private - coefficients' }
WebPMacroblockReader >> readBlock: aBlock type: aTypeOffset first: aFirstIndex factors: anArray above: aboveIndex left: leftIndex from: aTokenDecoder [
	"Answer whether the block has something that changes the prediction."

	| base end flag content |
	base := aBlock * 16.
	end := aTokenDecoder
		       readBlockAt: base
		       type: aTypeOffset
		       context: (aboveFlags at: aboveIndex) + (leftFlags at: leftIndex)
		       first: aFirstIndex
		       factors: anArray.
	flag := end > aFirstIndex ifTrue: [ 1 ] ifFalse: [ 0 ].
	aboveFlags at: aboveIndex put: flag.
	leftFlags at: leftIndex put: flag.
	content := end > 1
		           ifTrue: [ 2 ]
		           ifFalse: [ (macroblock coefficients at: base + 1) = 0 ifTrue: [ 0 ] ifFalse: [ 1 ] ].
	macroblock contents at: aBlock + 1 put: content.
	^ content > 0
]

{ #category : 'private - coefficients' }
WebPMacroblockReader >> readCoefficientsAt: aColumn from: aTokenDecoder [
	"RFC 6386, section 13. The types of blocks are: 0 for luma without its first coefficient, 1 for the block of first coefficients, 2 for chroma, and 3 for whole luma."

	| quantizer offset first type hasSome |
	quantizer := header quantizerOf: macroblock segment.
	offset := aColumn * 9.
	macroblock hasSubblockModes
		ifTrue: [
			first := 0.
			type := 3 * 264 ]
		ifFalse: [
			first := 1.
			type := 0.
			self readFirstCoefficientsAt: offset from: aTokenDecoder factors: (quantizer at: 2) ].
	hasSome := false.
	0 to: 15 do: [ :block |
		(self
			 readBlock: block
			 type: type
			 first: first
			 factors: quantizer first
			 above: offset + (block bitAnd: 3) + 1
			 left: (block bitShift: -2) + 1
			 from: aTokenDecoder) ifTrue: [ hasSome := true ] ].
	self class chromaBlocks do: [ :each |
		(self
			 readBlock: each first
			 type: 2 * 264
			 first: 0
			 factors: (quantizer at: 3)
			 above: offset + (each at: 2)
			 left: (each at: 3)
			 from: aTokenDecoder) ifTrue: [ hasSome := true ] ].
	macroblock hasCoefficients: hasSome
]

{ #category : 'reading' }
WebPMacroblockReader >> readColumn: aColumn row: aRow [
	"Answer the macroblock. It is the same object each time."

	| skips partition |
	header segmentProbabilities ifNotNil: [ :probabilities |
		macroblock segment: (self readSegmentWith: probabilities) ].
	skips := header skipProbability
		         ifNil: [ false ]
		         ifNotNil: [ :probability | (modes bit: probability) = 1 ].
	self readModesAt: aColumn.
	partition := partitions at: (aRow bitAnd: partitions size - 1) + 1.
	skips
		ifTrue: [ self skipCoefficientsAt: aColumn ]
		ifFalse: [ self readCoefficientsAt: aColumn from: partition ].
	partition checkEnd.
	^ macroblock
]

{ #category : 'private - coefficients' }
WebPMacroblockReader >> readFirstCoefficientsAt: anOffset from: aTokenDecoder factors: anArray [
	"RFC 6386, sections 13.1 and 14.3: the block after the others holds the first coefficients of the 16 blocks of luma."

	| end |
	end := aTokenDecoder
		       readBlockAt: 384
		       type: 264
		       context: (aboveFlags at: anOffset + 9) + (leftFlags at: 9)
		       first: 0
		       factors: anArray.
	aboveFlags at: anOffset + 9 put: (end min: 1).
	leftFlags at: 9 put: (end min: 1).
	end > 0 ifTrue: [ self spreadFirstCoefficients ]
]

{ #category : 'private - modes' }
WebPMacroblockReader >> readModesAt: aColumn [
	"RFC 6386, section 11.2: the trees and the probabilities of a key frame."

	(modes bit: 145) = 0
		ifTrue: [
			macroblock lumaMode: nil.
			self readSubblockModesAt: aColumn ]
		ifFalse: [
			macroblock lumaMode: ((modes bit: 156) = 0
					 ifTrue: [ (modes bit: 163) = 0 ifTrue: [ #dc ] ifFalse: [ #vertical ] ]
					 ifFalse: [ (modes bit: 128) = 0 ifTrue: [ #horizontal ] ifFalse: [ #trueMotion ] ]).
			self rememberMode: macroblock lumaMode at: aColumn ].
	macroblock chromaMode: ((modes bit: 142) = 0
			 ifTrue: [ #dc ]
			 ifFalse: [
				 (modes bit: 114) = 0
					 ifTrue: [ #vertical ]
					 ifFalse: [ (modes bit: 183) = 0 ifTrue: [ #horizontal ] ifFalse: [ #trueMotion ] ] ])
]

{ #category : 'private - modes' }
WebPMacroblockReader >> readSegmentWith: anArray [
	"RFC 6386, section 10."

	^ (modes bit: anArray first) = 0
		  ifTrue: [ modes bit: anArray second ]
		  ifFalse: [ 2 + (modes bit: anArray third) ]
]

{ #category : 'private - modes' }
WebPMacroblockReader >> readSubblockModesAt: aColumn [
	"RFC 6386, section 11.3. The probabilities depend on the modes of the subblocks above and on the left."

	| tree probabilities offset |
	tree := WebPLossyTables subblockModeTree.
	probabilities := WebPLossyTables subblockModeProbabilities.
	offset := aColumn * 4.
	0 to: 3 do: [ :y |
		| mode |
		mode := leftModes at: y + 1.
		0 to: 3 do: [ :x |
			| base node |
			base := ((aboveModes at: offset + x + 1) * 10 + mode) * 9.
			node := 0.
			[
			node := tree at: node + (modes bit: (probabilities at: base + (node bitShift: -1) + 1)) + 1.
			node > 0 ] whileTrue.
			mode := 0 - node.
			aboveModes at: offset + x + 1 put: mode.
			macroblock subblockModes at: y * 4 + x + 1 put: mode ].
		leftModes at: y + 1 put: mode ]
]

{ #category : 'private - modes' }
WebPMacroblockReader >> rememberMode: aSymbol at: aColumn [
	"RFC 6386, section 11.3: the mode that the neighbours suppose for the subblocks of a macroblock that is predicted whole."

	| mode |
	mode := #( #dc #trueMotion #vertical #horizontal ) indexOf: aSymbol.
	mode := mode - 1.
	leftModes atAllPut: mode.
	aboveModes from: aColumn * 4 + 1 to: aColumn * 4 + 4 put: mode
]

{ #category : 'initialization' }
WebPMacroblockReader >> setHeader: aLossyHeader [
	header := aLossyHeader.
	modes := header modes.
	columns := header width + 15 // 16.
	macroblock := WebPMacroblock new.
	partitions := header partitions.
	partitions do: [ :each |
		each
			probabilities: header coefficientProbabilities
			coefficients: macroblock coefficients ].
	aboveModes := ByteArray new: columns * 4.
	aboveFlags := ByteArray new: columns * 9
]

{ #category : 'private - coefficients' }
WebPMacroblockReader >> skipCoefficientsAt: aColumn [
	"The flag of the block of first coefficients stays as it is when the macroblock has no such block (RFC 6386, section 13.3)."

	| offset last |
	offset := aColumn * 9.
	last := macroblock hasSubblockModes ifTrue: [ 8 ] ifFalse: [ 9 ].
	aboveFlags from: offset + 1 to: offset + last put: 0.
	leftFlags from: 1 to: last put: 0.
	macroblock contents atAllPut: 0.
	macroblock hasCoefficients: false
]

{ #category : 'private - coefficients' }
WebPMacroblockReader >> spreadFirstCoefficients [
	"RFC 6386, section 14.3: the inverse of the Walsh-Hadamard transform. The results are coefficients, so they are kept in 16 bits too."

	| numbers |
	numbers := macroblock coefficients.
	385 to: 388 do: [ :index |
		| a b c d |
		a := (numbers at: index) + (numbers at: index + 12).
		b := (numbers at: index + 4) + (numbers at: index + 8).
		c := (numbers at: index + 4) - (numbers at: index + 8).
		d := (numbers at: index) - (numbers at: index + 12).
		numbers at: index put: a + b.
		numbers at: index + 4 put: d + c.
		numbers at: index + 8 put: a - b.
		numbers at: index + 12 put: d - c ].
	0 to: 3 do: [ :row |
		| a b c d index |
		index := 385 + (row * 4).
		a := (numbers at: index) + 3 + (numbers at: index + 3).
		b := (numbers at: index + 1) + (numbers at: index + 2).
		c := (numbers at: index + 1) - (numbers at: index + 2).
		d := (numbers at: index) + 3 - (numbers at: index + 3).
		index := row * 64 + 1.
		numbers at: index put: (WebPTokenDecoder wordFrom: (a + b bitShift: -3)).
		numbers at: index + 16 put: (WebPTokenDecoder wordFrom: (d + c bitShift: -3)).
		numbers at: index + 32 put: (WebPTokenDecoder wordFrom: (a - b bitShift: -3)).
		numbers at: index + 48 put: (WebPTokenDecoder wordFrom: (d - c bitShift: -3)) ].
	numbers from: 385 to: 400 put: 0
]

{ #category : 'reading' }
WebPMacroblockReader >> startRow [
	"The neighbours on the left of a row are outside of the image. Their mode is DC, which is 0, and they have no coefficient."

	leftModes := ByteArray new: 4.
	leftFlags := ByteArray new: 9
]
