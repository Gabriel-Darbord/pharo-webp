"
I am a transform that has one parameter for each square tile of the raster. For each tile I look for the parameter that leaves the smallest numbers.

	WebPTileTransformWriter subclasses collect: [ :each |
		((each on: WebPBitWriter new) apply: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite)) size ]
"
Class {
	#name : 'WebPTileTransformWriter',
	#superclass : 'WebPTransformWriter',
	#instVars : [
		'raster',
		'pixels',
		'result',
		'width',
		'height',
		'tileBits',
		'costs'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'constants' }
WebPTileTransformWriter class >> costOfDifferences [
	"About how many sixteenths of a bit a difference takes, for each byte. A difference of 0 is by far the cheapest, and 255 is the same as -1."

	^ (0 to: 255) collect: [ :byte | ((((byte min: 256 - byte) + 1) log: 2) * 24) rounded ]
]

{ #category : 'transforming' }
WebPTileTransformWriter >> apply: aRaster [
	| parameters |
	self setUpFor: aRaster.
	parameters := self chooseParameters.
	self writeParameters: parameters.
	^ aRaster withPixels: result
]

{ #category : 'private' }
WebPTileTransformWriter >> chooseParameters [
	"Answer a pixel for each tile. The difference of the tile goes to the result."

	| parameters size |
	size := 1 bitShift: tileBits.
	parameters := OrderedCollection new.
	0 to: (self tilesOf: height) - 1 do: [ :row |
		0 to: (self tilesOf: width) - 1 do: [ :column |
			parameters add: (self
					 transformRows: row * size
					 to: ((row + 1) * size min: height) - 1
					 columns: column * size
					 to: ((column + 1) * size min: width) - 1) ] ].
	^ parameters asArray
]

{ #category : 'private' }
WebPTileTransformWriter >> chooseTileBits [
	"Small tiles suit the image better, but they are more parameters to write."

	^ raster size > 1000000 ifTrue: [ 5 ] ifFalse: [ 4 ]
]

{ #category : 'private' }
WebPTileTransformWriter >> setUpFor: aRaster [
	raster := aRaster.
	pixels := aRaster pixels.
	width := aRaster width.
	height := aRaster height.
	tileBits := self chooseTileBits.
	costs := self class costOfDifferences.
	result := Bitmap new: aRaster size
]

{ #category : 'private' }
WebPTileTransformWriter >> tilesOf: aLength [
	^ (aLength - 1 bitShift: 0 - tileBits) + 1
]

{ #category : 'private' }
WebPTileTransformWriter >> transformRows: firstRow to: lastRow columns: firstColumn to: lastColumn [
	"Put the new pixels of a tile in the result, and answer its parameter as a pixel."

	self subclassResponsibility
]

{ #category : 'private' }
WebPTileTransformWriter >> type [
	^ self subclassResponsibility
]

{ #category : 'private' }
WebPTileTransformWriter >> writeParameters: parameters [
	self writeType: self type.
	writer bits: tileBits - 2 count: 3.
	(WebPEntropyCodedWriter
		 on: (WebPRaster
				  pixels: (Bitmap withAll: parameters)
				  width: (self tilesOf: width)
				  height: (self tilesOf: height))
		 writer: writer) writeSubImage
]
