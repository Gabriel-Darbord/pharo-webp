"
I am a square of 16 by 16 pixels: how it is predicted, and the coefficients that correct the prediction. One object is used for all the squares of an image, one after the other.

I have 24 blocks of 4 by 4 samples: 16 of luma, then 4 of each chroma. My contents say for each of them whether it has no coefficient (0), only the first one (1), or more (2). After them, the coefficients have a last block, which holds the first coefficients of the luma blocks (RFC 6386, section 13.1).

	WebPMacroblock new coefficients size = (25 * 16)
"
Class {
	#name : 'WebPMacroblock',
	#superclass : 'Object',
	#instVars : [
		'lumaMode',
		'chromaMode',
		'subblockModes',
		'segment',
		'coefficients',
		'contents',
		'hasCoefficients'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'accessing' }
WebPMacroblock >> chromaMode [
	^ chromaMode
]

{ #category : 'accessing' }
WebPMacroblock >> chromaMode: aSymbol [
	chromaMode := aSymbol
]

{ #category : 'accessing' }
WebPMacroblock >> coefficients [
	"16 numbers for each block, already multiplied by their factors. Who uses the coefficients of a block sets them to 0 again."

	^ coefficients
]

{ #category : 'accessing' }
WebPMacroblock >> contents [
	^ contents
]

{ #category : 'testing' }
WebPMacroblock >> hasCoefficients [
	"Whether a block has something that changes the prediction. If not, the loop filter leaves the inner edges alone."

	^ hasCoefficients
]

{ #category : 'testing' }
WebPMacroblock >> hasCoefficients: aBoolean [
	hasCoefficients := aBoolean
]

{ #category : 'testing' }
WebPMacroblock >> hasInnerEdges [
	"Whether the loop filter smooths the edges between my blocks. A whole prediction without coefficients has none."

	^ self hasSubblockModes or: [ hasCoefficients ]
]

{ #category : 'testing' }
WebPMacroblock >> hasSubblockModes [
	^ lumaMode isNil
]

{ #category : 'initialization' }
WebPMacroblock >> initialize [
	super initialize.
	coefficients := Array new: 25 * 16 withAll: 0.
	contents := ByteArray new: 24.
	subblockModes := ByteArray new: 16.
	segment := 0.
	hasCoefficients := false
]

{ #category : 'accessing' }
WebPMacroblock >> lumaMode [
	"One of the four modes of a whole macroblock, or nil when each subblock has its own mode."

	^ lumaMode
]

{ #category : 'accessing' }
WebPMacroblock >> lumaMode: aSymbol [
	lumaMode := aSymbol
]

{ #category : 'accessing' }
WebPMacroblock >> noteContentOf: aBlock end: anEnd [
	"The end is the place after the last coefficient of the block that is not 0. Answer whether the block changes the prediction."

	| content |
	content := anEnd > 1
		           ifTrue: [ 2 ]
		           ifFalse: [ (coefficients at: aBlock * 16 + 1) = 0 ifTrue: [ 0 ] ifFalse: [ 1 ] ].
	contents at: aBlock + 1 put: content.
	^ content > 0
]

{ #category : 'rebuilding' }
WebPMacroblock >> rebuildChromaIn: planes column: aColumn row: aRow [

	2 to: 3 do: [ :index |
		| chroma |
		chroma := planes at: index.
		chroma predict: chromaMode column: aColumn row: aRow.
		chroma addCoefficientsOf: self from: index * 4 + 8 column: aColumn ]
]

{ #category : 'rebuilding' }
WebPMacroblock >> rebuildIn: planes column: aColumn row: aRow [
	"Predict my samples in the luma and the two chromas, and correct them."

	self rebuildLumaIn: planes column: aColumn row: aRow.
	self rebuildChromaIn: planes column: aColumn row: aRow
]

{ #category : 'rebuilding' }
WebPMacroblock >> rebuildLumaIn: planes column: aColumn row: aRow [

	| luma |
	luma := planes first.
	self hasSubblockModes ifTrue: [ ^ luma predictSubblocksOf: self column: aColumn ].
	luma predict: lumaMode column: aColumn row: aRow.
	luma addCoefficientsOf: self from: 0 column: aColumn
]

{ #category : 'accessing' }
WebPMacroblock >> segment [
	"A number from 0 to 3."

	^ segment
]

{ #category : 'accessing' }
WebPMacroblock >> segment: anInteger [
	segment := anInteger
]

{ #category : 'rebuilding' }
WebPMacroblock >> spreadFirstCoefficients [
	"RFC 6386, section 14.3: the inverse of the Walsh-Hadamard transform. The results are coefficients, so they are kept in 16 bits too."

	385 to: 388 do: [ :index |
		| a b c d |
		a := (coefficients at: index) + (coefficients at: index + 12).
		b := (coefficients at: index + 4) + (coefficients at: index + 8).
		c := (coefficients at: index + 4) - (coefficients at: index + 8).
		d := (coefficients at: index) - (coefficients at: index + 12).
		coefficients at: index put: a + b.
		coefficients at: index + 4 put: d + c.
		coefficients at: index + 8 put: a - b.
		coefficients at: index + 12 put: d - c ].
	0 to: 3 do: [ :row |
		| a b c d index |
		index := 385 + (row * 4).
		a := (coefficients at: index) + 3 + (coefficients at: index + 3).
		b := (coefficients at: index + 1) + (coefficients at: index + 2).
		c := (coefficients at: index + 1) - (coefficients at: index + 2).
		d := (coefficients at: index) + 3 - (coefficients at: index + 3).
		index := row * 64 + 1.
		coefficients at: index put: (WebPTokenDecoder wordFrom: (a + b bitShift: -3)).
		coefficients at: index + 16 put: (WebPTokenDecoder wordFrom: (d + c bitShift: -3)).
		coefficients at: index + 32 put: (WebPTokenDecoder wordFrom: (a - b bitShift: -3)).
		coefficients at: index + 48 put: (WebPTokenDecoder wordFrom: (d - c bitShift: -3)) ].
	coefficients from: 385 to: 400 put: 0
]

{ #category : 'accessing' }
WebPMacroblock >> subblockModes [
	"The numbers of the modes of the 16 blocks of luma."

	^ subblockModes
]
