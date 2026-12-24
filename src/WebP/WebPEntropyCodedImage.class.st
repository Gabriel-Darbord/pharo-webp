"
I decode the pixels of a lossless image, before its transforms are undone (RFC 9649, sections 3.5.2 and 3.7.3). The transforms and the choice of the prefix codes are stored as small images of the same kind, which I decode too.

A pixel is a literal, a place in the colour cache, or a copy of pixels that came before. A copy reaches back 1048576 pixels at most, so I keep that many and forget the older ones: the memory does not depend on the size of the image. My pixels variable is that window. In it, next is the index of the next pixel, and dropped counts the pixels that are forgotten.

	| writer reader |
	writer := WebPBitWriter new.
	(WebPEntropyCodedWriter on: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite) writer: writer) writeSubImage.
	reader := WebPBitReader on: writer contents from: 1 to: writer contents size.
	(WebPEntropyCodedImage on: reader width: 16 height: 16)
		readSubImageCodes;
		allPixels
"
Class {
	#name : 'WebPEntropyCodedImage',
	#superclass : 'Object',
	#instVars : [
		'reader',
		'width',
		'height',
		'pixels',
		'next',
		'dropped',
		'cachedTo',
		'cache',
		'cacheShift',
		'groups',
		'groupIndexes',
		'blockBits',
		'blocksPerRow'
	],
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'constants' }
WebPEntropyCodedImage class >> codeLengthOrder [
	"RFC 9649, section 3.7.2.1.2: kCodeLengthCodeOrder."

	^ #[ 17 18 0 1 2 3 4 5 16 6 7 8 9 10 11 12 13 14 15 ]
]

{ #category : 'constants' }
WebPEntropyCodedImage class >> longestCopy [
	^ 4096
]

{ #category : 'constants' }
WebPEntropyCodedImage class >> neighbours [
	"RFC 9649, section 3.5.2.2: the pixels near the current one, which the 120 smallest distance codes name. Each has a step to the left and a step up."

	^ #( #( 0 1 ) #( 1 0 ) #( 1 1 ) #( -1 1 ) #( 0 2 ) #( 2 0 ) #( 1 2 )
	     #( -1 2 ) #( 2 1 ) #( -2 1 ) #( 2 2 ) #( -2 2 ) #( 0 3 ) #( 3 0 )
	     #( 1 3 ) #( -1 3 ) #( 3 1 ) #( -3 1 ) #( 2 3 ) #( -2 3 ) #( 3 2 )
	     #( -3 2 ) #( 0 4 ) #( 4 0 ) #( 1 4 ) #( -1 4 ) #( 4 1 ) #( -4 1 )
	     #( 3 3 ) #( -3 3 ) #( 2 4 ) #( -2 4 ) #( 4 2 ) #( -4 2 ) #( 0 5 )
	     #( 3 4 ) #( -3 4 ) #( 4 3 ) #( -4 3 ) #( 5 0 ) #( 1 5 ) #( -1 5 )
	     #( 5 1 ) #( -5 1 ) #( 2 5 ) #( -2 5 ) #( 5 2 ) #( -5 2 ) #( 4 4 )
	     #( -4 4 ) #( 3 5 ) #( -3 5 ) #( 5 3 ) #( -5 3 ) #( 0 6 ) #( 6 0 )
	     #( 1 6 ) #( -1 6 ) #( 6 1 ) #( -6 1 ) #( 2 6 ) #( -2 6 ) #( 6 2 )
	     #( -6 2 ) #( 4 5 ) #( -4 5 ) #( 5 4 ) #( -5 4 ) #( 3 6 ) #( -3 6 )
	     #( 6 3 ) #( -6 3 ) #( 0 7 ) #( 7 0 ) #( 1 7 ) #( -1 7 ) #( 5 5 )
	     #( -5 5 ) #( 7 1 ) #( -7 1 ) #( 4 6 ) #( -4 6 ) #( 6 4 ) #( -6 4 )
	     #( 2 7 ) #( -2 7 ) #( 7 2 ) #( -7 2 ) #( 3 7 ) #( -3 7 ) #( 7 3 )
	     #( -7 3 ) #( 5 6 ) #( -5 6 ) #( 6 5 ) #( -6 5 ) #( 8 0 ) #( 4 7 )
	     #( -4 7 ) #( 7 4 ) #( -7 4 ) #( 8 1 ) #( 8 2 ) #( 6 6 ) #( -6 6 )
	     #( 8 3 ) #( 5 7 ) #( -5 7 ) #( 7 5 ) #( -7 5 ) #( 8 4 ) #( 6 7 )
	     #( -6 7 ) #( 7 6 ) #( -7 6 ) #( 8 5 ) #( 7 7 ) #( -7 7 ) #( 8 6 )
	     #( 8 7 ) )
]

{ #category : 'instance creation' }
WebPEntropyCodedImage class >> on: aBitReader width: aWidth height: aHeight [
	^ self new
		  setReader: aBitReader width: aWidth height: aHeight;
		  yourself
]

{ #category : 'constants' }
WebPEntropyCodedImage class >> windowSize [
	"The distance of a copy has 20 bits (RFC 9649, section 3.5.2.2 and the largest prefix code of a distance)."

	^ 1048576
]

{ #category : 'reading' }
WebPEntropyCodedImage >> allPixels [
	"Decode the whole image into one Bitmap."

	| total |
	total := width * height.
	self growTo: (total min: 65536).
	[ next <= total ] whileTrue: [
		self hasRoomForAll ifFalse: [ self growTo: (pixels size * 2 min: total) ].
		self decodeTo: self lastStop ].
	reader checkEnd.
	^ pixels
]

{ #category : 'private - pixels' }
WebPEntropyCodedImage >> cachePixelsTo: stop [
	"RFC 9649, section 3.5.2.3. The pixels enter the colour cache late, all those since the last use at once. The pixel is taken as a signed number, so that its product stays a SmallInteger."

	cache ifNotNil: [
		| pixel |
		cachedTo to: stop - 1 do: [ :index |
			pixel := pixels at: index.
			cache
				at: (((((pixel bitXor: 16r80000000) - 16r80000000) * 16r1E35A7BD bitAnd: 16rFFFFFFFF)
					 bitShift: cacheShift) + 1)
				put: pixel ].
		cachedTo := stop ]
]

{ #category : 'private - pixels' }
WebPEntropyCodedImage >> copyPixels: length back: distance [
	"The source and the target can overlap. Then the copy repeats what it has just written, and each step copies twice as many pixels."

	| source left |
	source := next - distance.
	left := length.
	length < 8
		ifTrue: [
			next to: next + length - 1 do: [ :index |
				pixels at: index put: (pixels at: index - distance) ].
			next := next + length ]
		ifFalse: [
			[ left > 0 ] whileTrue: [
				| count |
				count := left min: next - source.
				pixels replaceFrom: next to: next + count - 1 with: pixels startingAt: source.
				next := next + count.
				left := left - count ] ]
]

{ #category : 'private - pixels' }
WebPEntropyCodedImage >> copyWithLengthCode: aCode distanceCode: aPrefixCode [
	"RFC 9649, section 3.5.2.2. The smallest 120 distances name a neighbour of the pixel, the others count pixels back."

	| length distance |
	length := self numberWithCode: aCode.
	distance := self numberWithCode: (aPrefixCode nextFrom: reader).
	distance := distance > 120
		            ifTrue: [ distance - 120 ]
		            ifFalse: [
			            | step |
			            step := self class neighbours at: distance.
			            step first + (step last * width) max: 1 ].
	distance < (next + dropped) ifFalse: [
		reader signal: 'A copy starts before the first pixel' ].
	next + dropped + length - 1 > (width * height) ifTrue: [
		reader signal: 'A copy ends after the last pixel' ].
	self copyPixels: length back: distance
]

{ #category : 'private - pixels' }
WebPEntropyCodedImage >> decodeTo: stop [
	"Decode pixels until the index stop is reached, or passed by a copy.

	This is where the time of a lossless image goes. So the state of the reader is in temporaries, each look in a table is written out, and nothing is sent for a literal. The groups of codes change only at the border of a block, so runStop says how far the current one is good. A pixel that comes from the cache goes into the cache too, but it is at its place already. Only the 0 of a place that was never written is not. See the comment of WebPPrefixCode for the entries of the tables."

	| bytes position lastWord value bitCount index runStop group green greenMask red redMask blue blueMask alpha alphaMask colors oneAlpha entry length pixel cached |
	bytes := reader bytes.
	lastWord := reader limit - 3.
	position := reader position.
	value := reader loadedBits.
	bitCount := reader bitCount.
	index := next.
	cached := cachedTo.
	runStop := 0.
	[ index < stop ] whileTrue: [
		index >= runStop ifTrue: [
			group := self groupAt: index.
			runStop := self stopOfGroupAt: index.
			green := group green table.
			greenMask := group green mask.
			red := group red table.
			redMask := group red mask.
			blue := group blue table.
			blueMask := group blue mask.
			alpha := group alpha table.
			alphaMask := group alpha mask.
			oneAlpha := alphaMask = 0.
			colors := group constantColors.
			group constantPixel ifNotNil: [ :constant |
				length := (runStop min: stop) - index.
				pixels from: index to: index + length - 1 put: constant.
				index := index + length ] ].
		index < stop & (index < runStop) ifTrue: [
			bitCount < 29 ifTrue: [
				position <= lastWord
					ifTrue: [
						value := value + ((bytes uint32AtOffset: position - 1) bitShift: bitCount).
						position := position + 4.
						bitCount := bitCount + 32 ]
					ifFalse: [
						reader loadedBits: value bitCount: bitCount position: position.
						reader refill.
						value := reader loadedBits.
						bitCount := reader bitCount.
						position := reader position ] ].
			entry := green at: (value bitAnd: greenMask) + 1.
			length := entry bitAnd: 31.
			length > 15 ifTrue: [
				entry := green at: (entry bitShift: -5)
					         + ((value bitShift: -8) bitAnd: (1 bitShift: length - 16) - 1) + 1.
				length := entry bitAnd: 31 ].
			value := value bitShift: 0 - length.
			bitCount := bitCount - length.
			entry < 2097152
				ifTrue: [
					colors
						ifNotNil: [ pixel := colors + (entry bitShift: -5) ]
						ifNil: [
							pixel := entry bitShift: -5.
							bitCount < 29 ifTrue: [
								position <= lastWord
									ifTrue: [
										value := value + ((bytes uint32AtOffset: position - 1) bitShift: bitCount).
										position := position + 4.
										bitCount := bitCount + 32 ]
									ifFalse: [
										reader loadedBits: value bitCount: bitCount position: position.
										reader refill.
										value := reader loadedBits.
										bitCount := reader bitCount.
										position := reader position ] ].
							entry := red at: (value bitAnd: redMask) + 1.
							length := entry bitAnd: 31.
							length > 15 ifTrue: [
								entry := red at: (entry bitShift: -5)
									         + ((value bitShift: -8) bitAnd: (1 bitShift: length - 16) - 1) + 1.
								length := entry bitAnd: 31 ].
							value := value bitShift: 0 - length.
							bitCount := bitCount - length.
							pixel := pixel + (entry bitShift: -5).
							bitCount < 29 ifTrue: [
								position <= lastWord
									ifTrue: [
										value := value + ((bytes uint32AtOffset: position - 1) bitShift: bitCount).
										position := position + 4.
										bitCount := bitCount + 32 ]
									ifFalse: [
										reader loadedBits: value bitCount: bitCount position: position.
										reader refill.
										value := reader loadedBits.
										bitCount := reader bitCount.
										position := reader position ] ].
							entry := blue at: (value bitAnd: blueMask) + 1.
							length := entry bitAnd: 31.
							length > 15 ifTrue: [
								entry := blue at: (entry bitShift: -5)
									         + ((value bitShift: -8) bitAnd: (1 bitShift: length - 16) - 1) + 1.
								length := entry bitAnd: 31 ].
							value := value bitShift: 0 - length.
							bitCount := bitCount - length.
							pixel := pixel + (entry bitShift: -5).
							oneAlpha
								ifTrue: [ pixel := pixel + (alpha first bitShift: -5) ]
								ifFalse: [
									reader loadedBits: value bitCount: bitCount position: position.
									pixel := pixel + (group alpha nextFrom: reader).
									value := reader loadedBits.
									bitCount := reader bitCount.
									position := reader position ] ].
					pixels at: index put: pixel.
					index := index + 1 ]
				ifFalse: [
					entry := entry bitShift: -13.
					next := index.
					entry < 280
						ifTrue: [
							reader loadedBits: value bitCount: bitCount position: position.
							self copyWithLengthCode: entry - 256 distanceCode: group distance.
							value := reader loadedBits.
							bitCount := reader bitCount.
							position := reader position ]
						ifFalse: [
							[ cached < index ] whileTrue: [
								pixel := pixels at: cached.
								cache
									at: (((((pixel bitXor: 16r80000000) - 16r80000000) * 16r1E35A7BD bitAnd: 16rFFFFFFFF)
										 bitShift: cacheShift) + 1)
									put: pixel.
								cached := cached + 1 ].
							pixel := cache at: entry - 279.
							pixels at: index put: pixel.
							next := index + 1.
							pixel = 0 ifFalse: [ cached := next ] ].
					index := next ] ] ].
	next := index.
	cachedTo := cached.
	reader loadedBits: value bitCount: bitCount position: position
]

{ #category : 'private - groups' }
WebPEntropyCodedImage >> groupAt: index [
	| position |
	groupIndexes ifNil: [ ^ groups first ].
	position := index - 1 + dropped.
	^ groups at: (groupIndexes at:
			   (position // width bitShift: 0 - blockBits) * blocksPerRow
			   + (position \\ width bitShift: 0 - blockBits) + 1) + 1
]

{ #category : 'private - groups' }
WebPEntropyCodedImage >> groupCount [
	^ groupIndexes ifNil: [ 1 ] ifNotNil: [ groupIndexes max + 1 ]
]

{ #category : 'private - window' }
WebPEntropyCodedImage >> growTo: aSize [
	| larger |
	larger := Bitmap new: aSize.
	pixels ifNotNil: [ larger replaceFrom: 1 to: next - 1 with: pixels startingAt: 1 ].
	pixels := larger
]

{ #category : 'private - window' }
WebPEntropyCodedImage >> hasRoomForAll [
	"Whether the pixels that are not forgotten and all those to come fit in the window."

	^ width * height - dropped <= pixels size
]

{ #category : 'private - window' }
WebPEntropyCodedImage >> lastStop [
	"The index where decoding has to stop. The last copy can go past it."

	^ self hasRoomForAll
		  ifTrue: [ width * height - dropped + 1 ]
		  ifFalse: [ pixels size + 1 - self class longestCopy ]
]

{ #category : 'private - window' }
WebPEntropyCodedImage >> makeRoomFor: aCount [
	"Have room for some more pixels, or for all that are left. The window grows with the pixels that arrive, never with the size that the file announces. Then it slides. Answer how many pixels were forgotten."

	| largest size extra |
	(self hasRoomForAll or: [ next + aCount <= self lastStop ]) ifTrue: [ ^ 0 ].
	size := pixels size.
	largest := width * height min: self class windowSize * 3.
	size < largest ifTrue: [
		self growTo: ((size * 2 max: next + aCount + self class longestCopy) min: largest).
		^ 0 ].
	extra := next - 1 - self class windowSize.
	self cachePixelsTo: next.
	pixels replaceFrom: 1 to: self class windowSize with: pixels startingAt: extra + 1.
	dropped := dropped + extra.
	next := next - extra.
	cachedTo := next.
	^ extra
]

{ #category : 'private - pixels' }
WebPEntropyCodedImage >> numberWithCode: aCode [
	"RFC 9649, section 3.5.2.2: the value of a prefix code and of the bits after it."

	| extraBits |
	aCode < 4 ifTrue: [ ^ aCode + 1 ].
	extraBits := aCode - 2 bitShift: -1.
	^ (2 + (aCode bitAnd: 1) bitShift: extraBits) + (reader bits: extraBits) + 1
]

{ #category : 'private - codes' }
WebPEntropyCodedImage >> readCodeOfLengths [
	| lengths |
	lengths := ByteArray new: 19.
	1 to: (reader bits: 4) + 4 do: [ :index |
		lengths at: (self class codeLengthOrder at: index) + 1 put: (reader bits: 3) ].
	^ (WebPPrefixCode fromLengths: lengths shift: 0) ifNil: [
		  reader signal: 'The code of the code lengths is not complete' ]
]

{ #category : 'private - codes' }
WebPEntropyCodedImage >> readCodeOfSize: aSize shift: aShift [
	"RFC 9649, section 3.7.2.1."

	| lengths |
	lengths := reader flag
		           ifTrue: [ self readSimpleLengths ]
		           ifFalse: [ self readLengthsOfSize: aSize ].
	(lengths size > aSize and: [ (aSize + 1 to: lengths size) anySatisfy: [ :index | (lengths at: index) > 0 ] ])
		ifTrue: [ reader signal: 'A prefix code has a symbol that does not exist' ].
	^ (WebPPrefixCode fromLengths: lengths shift: aShift) ifNil: [
		  reader signal: 'A prefix code is not complete' ]
]

{ #category : 'reading' }
WebPEntropyCodedImage >> readCodes [
	"The main image: the colour cache, the choice of the codes for each block, then the codes (RFC 9649, section 3.8.3)."

	| cacheBits |
	cacheBits := self readColorCache.
	self readGroupIndexes.
	self readGroups: self groupCount cacheBits: cacheBits
]

{ #category : 'private - codes' }
WebPEntropyCodedImage >> readColorCache [
	"RFC 9649, section 3.5.2.3. Answer the number of bits of the places, 0 when there is no cache."

	| bits |
	reader flag ifFalse: [ ^ 0 ].
	bits := reader bits: 4.
	(bits between: 1 and: 11) ifFalse: [
		reader signal: ('The colour cache has {1} bits' format: { bits }) ].
	cache := Bitmap new: (1 bitShift: bits).
	cacheShift := bits - 32.
	^ bits
]

{ #category : 'private - codes' }
WebPEntropyCodedImage >> readGroupIndexes [
	"RFC 9649, section 3.7.2.2: a small image whose red and green choose the codes of each block."

	| colors |
	reader flag ifFalse: [ ^ self ].
	blockBits := (reader bits: 3) + 2.
	blocksPerRow := width - 1 + (1 bitShift: blockBits) bitShift: 0 - blockBits.
	colors := (self class
		           on: reader
		           width: blocksPerRow
		           height: (height - 1 + (1 bitShift: blockBits) bitShift: 0 - blockBits))
		          readSubImageCodes;
		          allPixels.
	groupIndexes := colors.
	1 to: colors size do: [ :index |
		groupIndexes at: index put: (((colors at: index) bitShift: -8) bitAnd: 16rFFFF) ]
]

{ #category : 'private - codes' }
WebPEntropyCodedImage >> readGroups: aCount cacheBits: cacheBits [
	"Every group is in the file, even when no block uses it. The list grows as they are read."

	| greenSize |
	greenSize := cacheBits = 0 ifTrue: [ 280 ] ifFalse: [ 280 + (1 bitShift: cacheBits) ].
	groups := OrderedCollection new.
	aCount timesRepeat: [
		groups add: (WebPPrefixCodeGroup withCodes: {
					 (self readCodeOfSize: greenSize shift: 8).
					 (self readCodeOfSize: 256 shift: 16).
					 (self readCodeOfSize: 256 shift: 0).
					 (self readCodeOfSize: 256 shift: 24).
					 (self readCodeOfSize: 40 shift: 0) }) ]
]

{ #category : 'private - codes' }
WebPEntropyCodedImage >> readLengthsOfSize: aSize [
	"RFC 9649, section 3.7.2.1.2: the lengths are themselves written with a prefix code."

	| code lengths index left previous |
	code := self readCodeOfLengths.
	lengths := ByteArray new: aSize.
	left := reader flag
		        ifTrue: [ 2 + (reader bits: 2 + (2 * (reader bits: 3))) ]
		        ifFalse: [ aSize ].
	left > aSize ifTrue: [ reader signal: 'There are more code lengths than symbols' ].
	index := 1.
	previous := 8.
	[ index <= aSize and: [ left > 0 ] ] whileTrue: [
		| length |
		left := left - 1.
		length := code nextFrom: reader.
		length < 16
			ifTrue: [
				lengths at: index put: length.
				index := index + 1.
				length > 0 ifTrue: [ previous := length ] ]
			ifFalse: [
				| count |
				count := self repeatCountFor: length.
				index + count - 1 > aSize ifTrue: [
					reader signal: 'There are more code lengths than symbols' ].
				length = 16 ifTrue: [ lengths from: index to: index + count - 1 put: previous ].
				index := index + count ] ].
	^ lengths
]

{ #category : 'private - codes' }
WebPEntropyCodedImage >> readSimpleLengths [
	"RFC 9649, section 3.7.2.1.1: one or two symbols."

	| lengths hasTwo |
	lengths := ByteArray new: 256.
	hasTwo := reader flag.
	lengths at: (reader bits: (reader flag ifTrue: [ 8 ] ifFalse: [ 1 ])) + 1 put: 1.
	hasTwo ifTrue: [ lengths at: (reader bits: 8) + 1 put: 1 ].
	^ lengths
]

{ #category : 'reading' }
WebPEntropyCodedImage >> readSubImageCodes [
	"An image that belongs to a transform has one group of codes."

	| cacheBits |
	cacheBits := self readColorCache.
	self readGroups: 1 cacheBits: cacheBits
]

{ #category : 'private - codes' }
WebPEntropyCodedImage >> repeatCountFor: aSymbol [
	"16 repeats the last length that is not 0. 17 and 18 repeat a 0."

	aSymbol = 16 ifTrue: [ ^ (reader bits: 2) + 3 ].
	aSymbol = 17 ifTrue: [ ^ (reader bits: 3) + 3 ].
	^ (reader bits: 7) + 11
]

{ #category : 'reading' }
WebPEntropyCodedImage >> rowsDo: aBlock [
	"Evaluate the block for each row, with the window and the index in it of the first pixel of the row. The block must not change the window."

	| rowStart batch |
	self growTo: (width * height min: 65536).
	batch := width * 16 max: 16384.
	rowStart := 1.
	height timesRepeat: [
		[ next < (rowStart + width) ] whileTrue: [
			rowStart := rowStart - (self makeRoomFor: batch).
			self decodeTo: (next + batch min: self lastStop) ].
		aBlock value: pixels value: rowStart.
		rowStart := rowStart + width ].
	reader checkEnd
]

{ #category : 'initialization' }
WebPEntropyCodedImage >> setReader: aBitReader width: aWidth height: aHeight [
	reader := aBitReader.
	width := aWidth.
	height := aHeight.
	next := 1.
	dropped := 0.
	cachedTo := 1.
	cacheShift := 0
]

{ #category : 'private - groups' }
WebPEntropyCodedImage >> stopOfGroupAt: index [
	"The index of the first pixel that can have another group."

	| column blockSize |
	groupIndexes ifNil: [ ^ width * height - dropped + 1 ].
	column := index - 1 + dropped \\ width.
	blockSize := 1 bitShift: blockBits.
	^ index + (blockSize - (column bitAnd: blockSize - 1) min: width - column)
]

{ #category : 'accessing' }
WebPEntropyCodedImage >> width [
	^ width
]
