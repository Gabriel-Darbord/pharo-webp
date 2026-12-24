"
I write a raster with prefix codes, copies and a colour cache (RFC 9649, section 3.7). A large image is cut into square tiles, and the tiles that look alike share a group of codes. WebPEntropyCodedImage reads what I write.

A transform has a small image of its own, and I write that one too, without tiles.

	| writer |
	writer := WebPBitWriter new.
	(WebPEntropyCodedWriter on: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite) writer: writer) writeSubImage.
	writer contents
"
Class {
	#name : 'WebPEntropyCodedWriter',
	#superclass : 'Object',
	#instVars : [
		'raster',
		'copies',
		'cache',
		'writer',
		'tileBits',
		'groups',
		'groupOfTile'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'constants' }
WebPEntropyCodedWriter class >> mostTiles [
	^ 2048
]

{ #category : 'instance creation' }
WebPEntropyCodedWriter class >> on: aRaster writer: aBitWriter [
	^ self new
		  setRaster: aRaster writer: aBitWriter;
		  yourself
]

{ #category : 'private - choices' }
WebPEntropyCodedWriter >> chooseCache [
	"Try each size, and take the one with the fewest bits. The first sizes that are worse than none stop the search: then the pixels are hardly ever the same as others nearby."

	| best |
	cache := WebPColorCacheWriter bits: 0.
	cache lookFor: raster pixels size: raster size.
	best := (self countsWithCache: cache) bits.
	#( 8 10 6 4 2 1 ) do: [ :bits |
		| other cost |
		other := WebPColorCacheWriter bits: bits.
		other lookFor: raster pixels size: raster size.
		cost := (self countsWithCache: other) bits.
		cost < best
			ifTrue: [
				best := cost.
				cache := other ]
			ifFalse: [ (bits = 10 and: [ cache isOff ]) ifTrue: [ ^ self ] ] ]
]

{ #category : 'private - groups' }
WebPEntropyCodedWriter >> chooseGroups [
	"A small image has one group: more codes would cost more than they save."

	| tiles grouper |
	raster size < 4096 ifTrue: [ ^ self useOneGroup ].
	tileBits := 4.
	[ tileBits < 9 and: [ self tilesPerRow * (self tilesOf: raster height) > self class mostTiles ] ]
		whileTrue: [ tileBits := tileBits + 1 ].
	tiles := self countsOfTiles.
	grouper := WebPTileGrouper on: tiles.
	grouper group.
	groups := grouper groups.
	groupOfTile := grouper groupOfTile.
	groups size = 1 ifTrue: [ tileBits := 0 ]
]

{ #category : 'private - groups' }
WebPEntropyCodedWriter >> countsOfTiles [
	| tiles |
	tiles := (1 to: self tilesPerRow * (self tilesOf: raster height)) collect: [ :each |
		         WebPSymbolCounts cacheSize: cache size ].
	self
		runs: [ :tile :start :stop |
			cache isOff
				ifTrue: [ (tiles at: tile) addPixels: raster pixels from: start to: stop ]
				ifFalse: [ (tiles at: tile) addPixels: raster pixels cached: cache places from: start to: stop ] ]
		copies: [ :tile :length :distance | (tiles at: tile) addCopyOfLength: length distance: distance ].
	^ tiles
]

{ #category : 'private - choices' }
WebPEntropyCodedWriter >> countsWithCache: aCache [
	| counts |
	counts := WebPSymbolCounts cacheSize: aCache size.
	copies
		upTo: raster size
		literals: [ :start :stop |
			aCache isOff
				ifTrue: [ counts addPixels: raster pixels from: start to: stop ]
				ifFalse: [ counts addPixels: raster pixels cached: aCache places from: start to: stop ] ]
		copies: [ :position :length :distance | counts addCopyOfLength: length distance: distance ].
	^ counts
]

{ #category : 'private - choices' }
WebPEntropyCodedWriter >> dropCopiesThatCostMore [
	"The finder only guesses what a copy costs. Here the whole image is counted with the copies and without them."

	| none with |
	copies isEmpty ifTrue: [ ^ self ].
	with := (self countsWithCache: cache) bits + self extraBits.
	none := copies.
	copies := WebPCopies new.
	(self countsWithCache: cache) bits > with ifTrue: [ copies := none ]
]

{ #category : 'private - choices' }
WebPEntropyCodedWriter >> extraBits [
	| sum |
	sum := 0.
	copies do: [ :position :length :distance |
		sum := sum + (WebPSymbolCounts prefixOf: length) second
		       + (WebPSymbolCounts prefixOf: distance) second ].
	^ sum
]

{ #category : 'private - choices' }
WebPEntropyCodedWriter >> prepare [
	copies := (WebPCopyFinder on: raster) copies.
	self chooseCache.
	self dropCopiesThatCostMore
]

{ #category : 'private - groups' }
WebPEntropyCodedWriter >> runs: runBlock copies: copyBlock [
	"Go through the image in order. A run is a part of a row in one tile, whose pixels are not copied. With one group there are no tiles, and a run can be longer than a row."

	tileBits = 0 ifTrue: [
		^ copies
			  upTo: raster size
			  literals: [ :start :stop | runBlock value: 1 value: start value: stop ]
			  copies: [ :position :length :distance | copyBlock value: 1 value: length value: distance ] ].
	copies
		upTo: raster size
		literals: [ :start :stop |
			| next |
			next := start.
			[ next <= stop ] whileTrue: [
				| column end |
				column := next - 1 \\ raster width.
				end := next - column + ((column bitOr: (1 bitShift: tileBits) - 1) min: raster width - 1) min: stop.
				runBlock value: (self tileAt: next) value: next value: end.
				next := end + 1 ] ]
		copies: [ :position :length :distance |
			copyBlock value: (self tileAt: position) value: length value: distance ]
]

{ #category : 'initialization' }
WebPEntropyCodedWriter >> setRaster: aRaster writer: aBitWriter [
	raster := aRaster.
	writer := aBitWriter
]

{ #category : 'private - groups' }
WebPEntropyCodedWriter >> tileAt: aPosition [
	| row column |
	row := aPosition - 1 // raster width.
	column := aPosition - 1 - (row * raster width).
	^ (row bitShift: 0 - tileBits) * self tilesPerRow + (column bitShift: 0 - tileBits) + 1
]

{ #category : 'private - groups' }
WebPEntropyCodedWriter >> tilesOf: aLength [
	^ (aLength - 1 bitShift: 0 - tileBits) + 1
]

{ #category : 'private - groups' }
WebPEntropyCodedWriter >> tilesPerRow [
	^ self tilesOf: raster width
]

{ #category : 'private - groups' }
WebPEntropyCodedWriter >> useOneGroup [
	tileBits := 0.
	groups := { (self countsWithCache: cache) }.
	groupOfTile := #( 1 )
]

{ #category : 'private - writing' }
WebPEntropyCodedWriter >> write: aNumber with: entries offset: aSymbol [
	"RFC 9649, section 3.5.2.2: a symbol, then its extra bits."

	| prefix |
	prefix := WebPSymbolCounts prefixOf: aNumber.
	writer code: (entries at: aSymbol + prefix first + 1).
	prefix second > 0 ifTrue: [
		writer
			bits: (aNumber - 1 bitAnd: (1 bitShift: prefix second) - 1)
			count: prefix second ]
]

{ #category : 'private - writing' }
WebPEntropyCodedWriter >> writeColorCache [
	writer boolean: cache isOff not.
	cache isOff ifFalse: [ writer bits: cache bits count: 4 ]
]

{ #category : 'private - writing' }
WebPEntropyCodedWriter >> writeFrom: start to: stop with: tables [
	"RFC 9649, section 3.7.3: green, red, blue and alpha, or a place in the cache. The state of the writer is in temporaries, because most of the time of writing goes here."

	| pixels places green red blue alpha bytes position value bitCount |
	writer makeRoomFor: (stop - start + 1) * 8.
	pixels := raster pixels.
	places := cache places.
	green := tables first.
	red := tables at: 2.
	blue := tables at: 3.
	alpha := tables at: 4.
	bytes := writer bytes.
	position := writer position.
	value := writer waitingBits.
	bitCount := writer bitCount.
	start to: stop do: [ :index |
		| place pixel entry |
		place := places at: index.
		place = 0
			ifTrue: [
				pixel := pixels at: index.
				entry := green at: ((pixel bitShift: -8) bitAnd: 255) + 1.
				value := ((entry bitShift: -4) bitShift: bitCount) + value.
				bitCount := bitCount + (entry bitAnd: 15).
				entry := red at: ((pixel bitShift: -16) bitAnd: 255) + 1.
				value := ((entry bitShift: -4) bitShift: bitCount) + value.
				bitCount := bitCount + (entry bitAnd: 15).
				bitCount >= 32 ifTrue: [
					bytes uint32AtOffset: position put: (value bitAnd: 16rFFFFFFFF).
					position := position + 4.
					value := value bitShift: -32.
					bitCount := bitCount - 32 ].
				entry := blue at: (pixel bitAnd: 255) + 1.
				value := ((entry bitShift: -4) bitShift: bitCount) + value.
				bitCount := bitCount + (entry bitAnd: 15).
				entry := alpha at: (pixel bitShift: -24) + 1.
				value := ((entry bitShift: -4) bitShift: bitCount) + value.
				bitCount := bitCount + (entry bitAnd: 15) ]
			ifFalse: [
				entry := green at: 280 + place.
				value := ((entry bitShift: -4) bitShift: bitCount) + value.
				bitCount := bitCount + (entry bitAnd: 15) ].
		bitCount >= 32 ifTrue: [
			bytes uint32AtOffset: position put: (value bitAnd: 16rFFFFFFFF).
			position := position + 4.
			value := value bitShift: -32.
			bitCount := bitCount - 32 ] ].
	writer waitingBits: value bitCount: bitCount position: position
]

{ #category : 'writing' }
WebPEntropyCodedWriter >> writeImage [
	"The main image: the colour cache, the group of each tile, the codes and the pixels (RFC 9649, section 3.8.3)."

	self prepare.
	self writeColorCache.
	self chooseGroups.
	self writeTiles.
	self writePixels
]

{ #category : 'private - writing' }
WebPEntropyCodedWriter >> writePixels [
	| tables |
	tables := groups collect: [ :each |
		          | codes |
		          codes := each alphabets collect: [ :counts | WebPPrefixCodeWriter forCounts: counts ].
		          codes do: [ :code | code writeOn: writer ].
		          codes collect: [ :code | code entries ] ].
	self
		runs: [ :tile :start :stop | self writeFrom: start to: stop with: (tables at: (groupOfTile at: tile)) ]
		copies: [ :tile :length :distance |
			| codes |
			codes := tables at: (groupOfTile at: tile).
			self write: length with: codes first offset: 256.
			self write: distance with: codes fifth offset: 0 ]
]

{ #category : 'writing' }
WebPEntropyCodedWriter >> writeSubImage [
	"An image that belongs to a transform has one group of codes."

	self prepare.
	self writeColorCache.
	self useOneGroup.
	self writePixels
]

{ #category : 'private - writing' }
WebPEntropyCodedWriter >> writeTiles [
	"RFC 9649, section 3.7.2.2: the number of the group of each tile is in the red and the green of a small image."

	| pixels |
	writer boolean: groups size > 1.
	groups size = 1 ifTrue: [ ^ self ].
	writer bits: tileBits - 2 count: 3.
	pixels := groupOfTile collect: [ :group | (group - 1 bitShift: 8) + 16rFF000000 ] as: Bitmap.
	(self class
		 on: (WebPRaster pixels: pixels width: self tilesPerRow height: (self tilesOf: raster height))
		 writer: writer) writeSubImage
]
