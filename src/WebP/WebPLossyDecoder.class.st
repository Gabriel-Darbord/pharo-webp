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
		'rowFilter'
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

	| converter |
	self start.
	converter := WebPRowConverter width: header width height: header height planes: rowFilter filteredPlanes.
	self linesDo: [ :line :firstLine | aStore nextRow: (converter rowAt: line firstLine: firstLine) ]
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
WebPLossyDecoder >> linesDo: aBlock [
	"Evaluate the block for each line of the image, with its number and with the number of the line that is the first one of the row of macroblocks."

	| reader |
	reader := WebPMacroblockReader on: header.
	0 to: header height - 1 // 16 do: [ :row |
		planes do: [ :each | each startRow: row ].
		reader startRow.
		0 to: header width - 1 // 16 do: [ :column |
			| macroblock |
			macroblock := reader readColumn: column row: row.
			macroblock rebuildIn: planes column: column row: row.
			rowFilter
				column: column
				level: (header filterLevelOf: macroblock segment withSubblocks: macroblock hasSubblockModes)
				inner: macroblock hasInnerEdges ].
		header modes checkEnd.
		rowFilter finishRow: row linesDo: [ :line | aBlock value: line value: row * 16 ] ]
]

{ #category : 'initialization' }
WebPLossyDecoder >> setHeader: aLossyHeader [
	header := aLossyHeader
]

{ #category : 'private' }
WebPLossyDecoder >> start [

	| columns |
	header readFrameHeader.
	columns := header width + 15 // 16.
	planes := #( 16 8 8 ) collect: [ :size | WebPSamplePlane columns: columns size: size ].
	rowFilter := WebPRowFilter height: header height planes: planes.
	header usesFilter ifTrue: [
		rowFilter filter: (WebPLoopFilter for: header planes: rowFilter filteredPlanes) ]
]

{ #category : 'accessing' }
WebPLossyDecoder >> width [
	^ header width
]

{ #category : 'decoding' }
WebPLossyDecoder >> yuvPicture [
	"The luma and the chroma, before they are turned into pixels."

	| picture |
	self start.
	picture := WebPYuvPicture width: header width height: header height.
	self linesDo: [ :line :firstLine |
		picture takeLine: line firstLine: firstLine from: rowFilter filteredPlanes ].
	^ picture
]
