"
I look for the parts of a raster that are repeated, so that they can be copied (RFC 9649, section 3.5.2).

I remember the last place of each pair of pixels, and for each place the one before with the same pair. I follow these links for a few steps, and keep the copy that saves the most bits.

	(WebPCopyFinder on: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite)) copies size
"
Class {
	#name : 'WebPCopyFinder',
	#superclass : 'Object',
	#instVars : [
		'raster',
		'pixels',
		'count',
		'distanceCodes',
		'copies',
		'literalBits',
		'last',
		'chain',
		'nextInsert'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'constants' }
WebPCopyFinder class >> hashBits [
	^ 16
]

{ #category : 'constants' }
WebPCopyFinder class >> leastBitsOfPixel [
	"In a picture of nearly one colour a pixel costs almost nothing. With this limit even there a copy is taken as soon as it is long enough, and the search goes on after it, so that it does not compare the same pixels again and again."

	^ 0.5
]

{ #category : 'constants' }
WebPCopyFinder class >> longestCopy [
	^ 4096
]

{ #category : 'constants' }
WebPCopyFinder class >> longestDistance [
	"RFC 9649, section 3.5.2.2: the largest distance that its symbols can say, less the 120 that name the pixels nearby."

	^ 1048576 - 120
]

{ #category : 'constants' }
WebPCopyFinder class >> mostSteps [
	"How many places with the same pair of pixels are tried."

	^ 24
]

{ #category : 'instance creation' }
WebPCopyFinder class >> on: aRaster [
	^ self new
		  setRaster: aRaster;
		  yourself
]

{ #category : 'private' }
WebPCopyFinder >> bestCopyAt: position [
	"Answer the bits that are saved, the length and the distance code, or nil when nothing is saved. The row above and the pixel on the left are tried first."

	| best bestLength bestCode longest try place steps earliest |
	self insertUpTo: position.
	best := 0.
	bestLength := 1.
	longest := count - position + 1 min: self class longestCopy.
	try := [ :start |
	       ((pixels at: start + bestLength) = (pixels at: position + bestLength) and: [
		        (pixels at: start) = (pixels at: position) ]) ifTrue: [
		       | length code saved |
		       length := self lengthFrom: start and: position longest: longest.
		       length > bestLength ifTrue: [
			       bestLength := length.
			       code := self codeOfDistance: position - start.
			       saved := length * literalBits - (self bitsForLength: length distance: code).
			       saved > best ifTrue: [
				       best := saved.
				       bestCode := { length. code } ] ] ] ].
	try value: position - 1.
	bestLength < longest & (position > raster width) ifTrue: [ try value: position - raster width ].
	place := chain at: position - 1 \\ chain size + 1.
	steps := self class mostSteps.
	earliest := position - self class longestDistance max: 1.
	[ place >= earliest and: [ steps > 0 and: [ bestLength < longest and: [ bestLength < 512 ] ] ] ] whileTrue: [
		try value: place.
		steps := steps - 1.
		place := chain at: place - 1 \\ chain size + 1 ].
	^ bestCode ifNotNil: [ { best. bestCode first. bestCode second } ]
]

{ #category : 'private' }
WebPCopyFinder >> bitsForLength: aLength distance: aCode [
	"The symbols take about five bits each, and then there are the extra bits."

	| bits |
	bits := 9.
	aLength > 4 ifTrue: [ bits := bits + (aLength - 1) highBit - 2 ].
	aCode > 4 ifTrue: [ bits := bits + (aCode - 1) highBit - 2 ].
	^ bits
]

{ #category : 'private' }
WebPCopyFinder >> bitsOfOnePixel [
	"What a pixel costs when nothing is copied."

	| counts |
	counts := WebPSymbolCounts cacheSize: 0.
	counts addPixels: pixels from: 1 to: count.
	^ counts bits / count
]

{ #category : 'private' }
WebPCopyFinder >> codeOfDistance: aDistance [
	| code |
	aDistance > distanceCodes size ifTrue: [ ^ aDistance + 120 ].
	code := distanceCodes at: aDistance.
	^ code = 0 ifTrue: [ aDistance + 120 ] ifFalse: [ code ]
]

{ #category : 'finding' }
WebPCopyFinder >> copies [
	"At each pixel take the best copy, but look first whether the next pixel starts a better one."

	| position |
	copies := WebPCopies new.
	literalBits := self bitsOfOnePixel max: self class leastBitsOfPixel.
	position := 2.
	[ position < count ] whileTrue: [
		| found |
		found := self bestCopyAt: position.
		found
			ifNil: [ position := position + 1 ]
			ifNotNil: [
				| later |
				[
				found second < 64 and: [
					position + 1 < count and: [
						(later := self bestCopyAt: position + 1) isNotNil and: [ later first > found first ] ] ] ]
					whileTrue: [
						found := later.
						position := position + 1 ].
				copies addAt: position length: found second distance: found third.
				position := position + found second ] ].
	^ copies
]

{ #category : 'private' }
WebPCopyFinder >> insertUpTo: aPosition [
	"Link the places up to this one. The link is the last place with the same hash. The table is a ring, so a link can lead to a place that is too far, and the search stops there."

	| mask size |
	mask := last size - 1.
	size := chain size.
	nextInsert to: (aPosition min: count - 1) do: [ :index |
		| hash |
		hash := (pixels at: index) * 16r1E35A7B + ((pixels at: index + 1) * 16r5BD1E99).
		hash := ((hash bitShift: -20) bitXor: hash) bitAnd: mask.
		chain at: index - 1 \\ size + 1 put: (last at: hash + 1).
		last at: hash + 1 put: index ].
	nextInsert := aPosition + 1 max: nextInsert
]

{ #category : 'private' }
WebPCopyFinder >> lengthFrom: start and: position longest: aCount [
	| length |
	length := 0.
	[ length < aCount and: [ (pixels at: start + length) = (pixels at: position + length) ] ]
		whileTrue: [ length := length + 1 ].
	^ length
]

{ #category : 'private' }
WebPCopyFinder >> makeDistanceCodes [
	"RFC 9649, section 3.5.2.2: the codes from 1 to 120 are places near the pixel. When two of them are the same place, the first one is taken."

	| width |
	width := raster width.
	distanceCodes := Array new: width * 7 + 8 withAll: 0.
	WebPEntropyCodedImage neighbours reverse withIndexDo: [ :step :index |
		| distance |
		distance := step second * width + step first.
		(distance between: 1 and: distanceCodes size) ifTrue: [
			distanceCodes at: distance put: 121 - index ] ]
]

{ #category : 'initialization' }
WebPCopyFinder >> setRaster: aRaster [
	raster := aRaster.
	pixels := raster pixels.
	count := raster size.
	self makeDistanceCodes.
	last := Array new: (1 bitShift: self class hashBits) withAll: 0.
	chain := Array new: (count min: 1048576) withAll: 0.
	nextInsert := 1
]
