"
I smooth the rows of macroblocks of a lossy image, one after the other, and tell which lines of the image are then finished.

The planes keep their samples as they are, because the prediction of the next row needs them. What I smooth is a copy, my filteredPlanes. Somebody first tells me the level of each macroblock of the row, and then that the row is complete.

	| planes filter |
	planes := #( 16 8 8 ) collect: [ :size | WebPSamplePlane columns: 1 size: size ].
	filter := WebPRowFilter height: 16 planes: planes.
	filter
		filter: (WebPNormalLoopFilter planes: filter filteredPlanes sharpness: 0);
		column: 0 level: 20 inner: true;
		finishRow: 0 linesDo: [ :line | line ]
"
Class {
	#name : 'WebPRowFilter',
	#superclass : 'Object',
	#instVars : [
		'height',
		'planes',
		'filteredPlanes',
		'filter',
		'levels',
		'inner',
		'nextLine'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'instance creation' }
WebPRowFilter class >> height: aHeight planes: aCollection [
	"The height of the image in pixels, and three WebPSamplePlanes."

	^ self new
		  setHeight: aHeight planes: aCollection;
		  yourself
]

{ #category : 'filtering' }
WebPRowFilter >> column: aColumn level: aLevel inner: aBoolean [
	"The level of a macroblock, and whether the edges inside of it are smoothed too."

	levels at: aColumn + 1 put: aLevel.
	inner at: aColumn + 1 put: aBoolean
]

{ #category : 'initialization' }
WebPRowFilter >> filter: aLoopFilter [
	"Who gives no filter gets the samples as they are."

	filter := aLoopFilter
]

{ #category : 'accessing' }
WebPRowFilter >> filteredPlanes [
	"The luma and the two chromas of the last row, and some lines above it."

	^ filteredPlanes
]

{ #category : 'filtering' }
WebPRowFilter >> finishRow: aRow linesDo: aBlock [
	"Smooth a row, and evaluate the block with the number of each line of the image that is finished now. The filteredPlanes hold these lines, and their line 0 is the first line of the row."

	| end |
	planes with: filteredPlanes do: [ :plane :filtered | filtered takeRowFrom: plane ].
	filter ifNotNil: [
		levels withIndexDo: [ :level :index |
			filter filterColumn: index - 1 row: aRow level: level inner: (inner at: index) ] ].
	end := self lastLineAfterRow: aRow.
	nextLine to: end do: aBlock.
	nextLine := end + 1
]

{ #category : 'private' }
WebPRowFilter >> lastLineAfterRow: aRow [
	"The filter of the next row still changes three lines of samples. For the chroma, these are the lines of six pixels, and the line of pixels before them needs the chroma below it. So eight lines wait, less the one that only looks up."

	^ aRow * 16 + 16 >= height
		  ifTrue: [ height - 1 ]
		  ifFalse: [ aRow * 16 + 8 ]
]

{ #category : 'initialization' }
WebPRowFilter >> setHeight: aHeight planes: aCollection [
	"The levels of 0 leave all macroblocks alone when there is no filter."

	height := aHeight.
	planes := aCollection.
	filteredPlanes := planes collect: [ :each | WebPFilteredPlane columns: each columns size: each size ].
	levels := ByteArray new: planes first columns.
	inner := Array new: planes first columns.
	nextLine := 0
]
