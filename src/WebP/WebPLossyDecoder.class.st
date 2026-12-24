"
I decode a lossy image, which is a key frame of a VP8 video (RFC 6386). Each row of macroblocks is read, predicted, smoothed and turned into pixels before the next one, so that the memory I need is a few rows.

	| image store |
	image := WebPImage fromFileNamed: 'photo.webp'.
	store := WebPPixelStore width: image width height: image height startingWith: 0.
	(WebPLossyDecoder on: image frames first imageChunk) decodeInto: store.
	store bits
"
Class {
	#name : 'WebPLossyDecoder',
	#superclass : 'Object',
	#instVars : [
		'header',
		'planes',
		'filteredPlanes'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'instance creation' }
WebPLossyDecoder class >> on: aChunk [
	"Read the size. The pixels are read by decodeInto:."

	^ self new
		  setHeader: (WebPLossyHeader on: aChunk);
		  yourself
]

{ #category : 'decoding' }
WebPLossyDecoder >> decodeInto: aStore [
	"Send nextRow: to the store for each row of pixels, with a Bitmap that I use again for the next row."

	| columns rows reader filter converter levels inner done |
	header readFrameHeader.
	columns := header width + 15 // 16.
	rows := header height + 15 // 16.
	planes := #( 16 8 8 ) collect: [ :size | WebPSamplePlane columns: columns size: size ].
	filteredPlanes := #( 16 8 8 ) collect: [ :size | WebPFilteredPlane columns: columns size: size ].
	reader := WebPMacroblockReader on: header.
	filter := WebPLoopFilter for: header planes: filteredPlanes.
	converter := WebPRowConverter width: header width height: header height planes: filteredPlanes.
	levels := ByteArray new: columns.
	inner := Array new: columns.
	done := 0.
	0 to: rows - 1 do: [ :row |
		| end |
		self startRow: row.
		reader startRow.
		0 to: columns - 1 do: [ :column |
			| macroblock |
			macroblock := reader readColumn: column row: row.
			self rebuild: macroblock column: column row: row.
			levels at: column + 1 put: (header
					 filterLevelOf: macroblock segment
					 withSubblocks: macroblock hasSubblockModes).
			inner at: column + 1 put: (macroblock hasSubblockModes or: [ macroblock hasCoefficients ]) ].
		header modes checkEnd.
		planes with: filteredPlanes do: [ :plane :filtered | filtered takeRowFrom: plane ].
		header usesFilter ifTrue: [
			0 to: columns - 1 do: [ :column |
				filter
					filterColumn: column
					row: row
					level: (levels at: column + 1)
					inner: (inner at: column + 1) ] ].
		end := self lastLineAfterRow: row of: rows.
		done to: end do: [ :line |
			aStore nextRow: (converter rowAt: line firstLine: row * 16) ].
		done := end + 1 ]
]

{ #category : 'testing' }
WebPLossyDecoder >> hasAlpha [
	"The transparency of a lossy image is in another chunk."

	^ false
]

{ #category : 'accessing' }
WebPLossyDecoder >> height [
	^ header height
]

{ #category : 'private' }
WebPLossyDecoder >> lastLineAfterRow: aRow of: aCount [
	"The filter of the next row still changes three lines of samples. For the chroma, these are the lines of six pixels, and the line of pixels before them needs the chroma below it. So eight lines wait, less the one that only looks up."

	^ aRow = (aCount - 1)
		  ifTrue: [ header height - 1 ]
		  ifFalse: [ aRow * 16 + 8 ]
]

{ #category : 'private' }
WebPLossyDecoder >> rebuild: aMacroblock column: aColumn row: aRow [
	"Predict the samples and correct them."

	| luma |
	luma := planes first.
	aMacroblock hasSubblockModes
		ifTrue: [ luma predictSubblocksOf: aMacroblock column: aColumn ]
		ifFalse: [
			luma predict: aMacroblock lumaMode column: aColumn row: aRow.
			luma addCoefficientsOf: aMacroblock from: 0 column: aColumn ].
	2 to: 3 do: [ :index |
		| chroma |
		chroma := planes at: index.
		chroma predict: aMacroblock chromaMode column: aColumn row: aRow.
		chroma addCoefficientsOf: aMacroblock from: index * 4 + 8 column: aColumn ]
]

{ #category : 'initialization' }
WebPLossyDecoder >> setHeader: aLossyHeader [
	header := aLossyHeader
]

{ #category : 'private' }
WebPLossyDecoder >> startRow: aRow [
	planes do: [ :each | each startRow: aRow ]
]

{ #category : 'accessing' }
WebPLossyDecoder >> width [
	^ header width
]
