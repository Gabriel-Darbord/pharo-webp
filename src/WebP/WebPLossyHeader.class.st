"
I am the header of a lossy image, which is a key frame of a VP8 video (RFC 6386, sections 9 and 19.2). The parts that only a video needs are read and forgotten.

The first bytes give the size. The rest is read by readFrameHeader.

	(WebPLossyHeader on: (WebPImage fromFileNamed: 'photo.webp') frames first imageChunk) width
"
Class {
	#name : 'WebPLossyHeader',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'firstPartition',
		'modes',
		'partitions',
		'width',
		'height',
		'usesSegments',
		'updatesSegmentMap',
		'segmentsAreAbsolute',
		'segmentQuantizers',
		'segmentLevels',
		'segmentProbabilities',
		'usesSimpleFilter',
		'filterLevel',
		'sharpness',
		'levelDeltaOfKeyFrame',
		'levelDeltaOfSubblocks',
		'quantizers',
		'coefficientProbabilities',
		'skipProbability'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'instance creation' }
WebPLossyHeader class >> on: aChunk [
	^ self new
		  readStartOf: aChunk;
		  yourself
]

{ #category : 'accessing' }
WebPLossyHeader >> coefficientProbabilities [
	^ coefficientProbabilities
]

{ #category : 'filter' }
WebPLossyHeader >> filterLevelOf: aSegment withSubblocks: aBoolean [
	"RFC 6386, section 9.6."

	| level |
	level := usesSegments
		         ifFalse: [ filterLevel ]
		         ifTrue: [
			         (segmentLevels at: aSegment + 1) + (segmentsAreAbsolute ifTrue: [ 0 ] ifFalse: [ filterLevel ]) ].
	level := level + levelDeltaOfKeyFrame.
	aBoolean ifTrue: [ level := level + levelDeltaOfSubblocks ].
	^ (level max: 0) min: 63
]

{ #category : 'accessing' }
WebPLossyHeader >> height [
	^ height
]

{ #category : 'accessing' }
WebPLossyHeader >> modes [
	"The first partition. After the header, it holds the modes of the macroblocks."

	^ modes
]

{ #category : 'accessing' }
WebPLossyHeader >> partitions [
	"The decoders of the other partitions, which hold the coefficients. The rows of macroblocks use them in turn."

	^ partitions
]

{ #category : 'accessing' }
WebPLossyHeader >> quantizerOf: aSegment [
	"Three pairs of factors, for the first coefficient and for the others: those of the luma, those of the block of first coefficients, and those of the chroma."

	^ quantizers at: aSegment + 1
]

{ #category : 'private - reading' }
WebPLossyHeader >> quantizersFrom: anIndex differences: anArray [
	| dc ac |
	dc := [ :difference :largest |
	      WebPLossyTables dcFactors at: ((anIndex + difference max: 0) min: largest) + 1 ].
	ac := [ :difference | WebPLossyTables acFactors at: ((anIndex + difference max: 0) min: 127) + 1 ].
	^ {
		  { (dc value: anArray first value: 127). (ac value: 0) }.
		  { ((dc value: (anArray at: 2) value: 127) * 2).
		  ((ac value: (anArray at: 3)) * 155 // 100 max: 8) }.
		  { (dc value: (anArray at: 4) value: 117). (ac value: (anArray at: 5)) } }
]

{ #category : 'private - reading' }
WebPLossyHeader >> readCoefficientProbabilities [
	"RFC 6386, section 13.4."

	coefficientProbabilities := WebPLossyTables coefficientProbabilities copy.
	WebPLossyTables coefficientUpdateProbabilities withIndexDo: [ :probability :index |
		(modes bit: probability) = 1 ifTrue: [
			coefficientProbabilities at: index put: (modes literal: 8) ] ]
]

{ #category : 'private - reading' }
WebPLossyHeader >> readFilter [
	"RFC 6386, section 9.6. Of the eight differences, a key frame needs two: the one of its own kind, and the one of the macroblocks with a mode for each subblock."

	usesSimpleFilter := modes flag.
	filterLevel := modes literal: 6.
	sharpness := modes literal: 3.
	levelDeltaOfKeyFrame := 0.
	levelDeltaOfSubblocks := 0.
	(modes flag and: [ modes flag ]) ifFalse: [ ^ self ].
	levelDeltaOfKeyFrame := (modes optionalSigned: 6) ifNil: [ 0 ].
	3 timesRepeat: [ modes optionalSigned: 6 ].
	levelDeltaOfSubblocks := (modes optionalSigned: 6) ifNil: [ 0 ].
	3 timesRepeat: [ modes optionalSigned: 6 ]
]

{ #category : 'reading' }
WebPLossyHeader >> readFrameHeader [
	"RFC 6386, sections 9.2 to 9.11 and 19.2."

	firstPartition last >= partitions last ifTrue: [
		WebPTruncatedError
			signal: 'The data of the image ends in the first partition'
			at: partitions last ].
	modes := WebPBooleanDecoder on: bytes from: firstPartition first to: firstPartition last.
	"The colour space and the clamping are hints that change nothing (section 9.2)."
	modes
		flag;
		flag.
	self readSegments.
	self readFilter.
	modes checkEnd.
	self readPartitions.
	self readQuantizers.
	modes flag.
	self readCoefficientProbabilities.
	skipProbability := modes flag ifTrue: [ modes literal: 8 ].
	modes checkEnd
]

{ #category : 'private - reading' }
WebPLossyHeader >> readPartitions [
	"RFC 6386, section 9.5. The sizes of the partitions come first, but for the last one, which has all the bytes that are left. As in libwebp, a partition that is too long is cut, and the last one must have a byte."

	| count start stop |
	count := 1 bitShift: (modes literal: 2).
	start := partitions first + ((count - 1) * 3).
	stop := partitions last.
	start > stop ifTrue: [
		WebPTruncatedError signal: 'The sizes of the partitions are not complete' at: stop ].
	partitions := (1 to: count) collect: [ :index |
		              | end |
		              end := index = count
			                     ifTrue: [ stop ]
			                     ifFalse: [
				                     start - 1
				                     + (self uint24At: partitions first + ((index - 1) * 3)) min: stop ].
		              start > stop ifTrue: [
			              WebPTruncatedError signal: 'The last partition has no data' at: stop ].
		              (WebPTokenDecoder on: bytes from: start to: end) in: [ :decoder |
			              start := end + 1.
			              decoder ] ]
]

{ #category : 'private - reading' }
WebPLossyHeader >> readQuantizers [
	"RFC 6386, sections 9.6 and 14.1."

	| base differences |
	base := modes literal: 7.
	differences := (1 to: 5) collect: [ :each | (modes optionalSigned: 4) ifNil: [ 0 ] ].
	quantizers := segmentQuantizers collect: [ :each |
		              self
			              quantizersFrom: (usesSegments
					               ifFalse: [ base ]
					               ifTrue: [ segmentsAreAbsolute ifTrue: [ each ] ifFalse: [ each + base ] ])
			              differences: differences ]
]

{ #category : 'private - reading' }
WebPLossyHeader >> readSegments [
	"RFC 6386, section 9.3. The text of that section says that the mode 1 gives differences. Section 19.2 and the files say that 1 gives absolute values."

	usesSegments := modes flag.
	updatesSegmentMap := false.
	segmentsAreAbsolute := true.
	segmentQuantizers := #( 0 0 0 0 ).
	segmentLevels := #( 0 0 0 0 ).
	usesSegments ifFalse: [ ^ self ].
	updatesSegmentMap := modes flag.
	modes flag ifTrue: [
		segmentsAreAbsolute := modes flag.
		segmentQuantizers := (1 to: 4) collect: [ :each | (modes optionalSigned: 7) ifNil: [ 0 ] ].
		segmentLevels := (1 to: 4) collect: [ :each | (modes optionalSigned: 6) ifNil: [ 0 ] ] ].
	updatesSegmentMap ifTrue: [
		segmentProbabilities := (1 to: 3) collect: [ :each |
			                        modes flag ifTrue: [ modes literal: 8 ] ifFalse: [ 255 ] ] ]
]

{ #category : 'reading' }
WebPLossyHeader >> readStartOf: aChunk [
	"RFC 6386, section 9.1: ten bytes that are not compressed."

	| start tag size |
	bytes := aChunk fileBytes.
	start := aChunk start.
	(aChunk size < 10 or: [ start + 9 > bytes size ]) ifTrue: [
		WebPTruncatedError signal: 'The header of the lossy image is not complete' at: aChunk offset + 8 ].
	tag := self uint24At: start.
	(tag anyMask: 1) ifTrue: [ self signal: 'The image is not a key frame' at: start ].
	((tag bitShift: -1) bitAnd: 7) > 3 ifTrue: [ self signal: 'The profile is unknown' at: start ].
	(tag anyMask: 16) ifFalse: [ self signal: 'The image is hidden' at: start ].
	(self uint24At: start + 3) = 16r2A019D ifFalse: [
		self signal: 'The start code of a lossy image is missing' at: start + 3 ].
	size := tag bitShift: -5.
	size >= aChunk size ifTrue: [
		self signal: 'The first partition is larger than the image' at: start ].
	width := (bytes at: start + 6) + ((bytes at: start + 7) bitShift: 8) bitAnd: 16r3FFF.
	height := (bytes at: start + 8) + ((bytes at: start + 9) bitShift: 8) bitAnd: 16r3FFF.
	width * height = 0 ifTrue: [ self signal: 'The image has no pixel' at: start + 6 ].
	firstPartition := start + 10 to: start + 9 + size.
	partitions := firstPartition last + 1 to: aChunk stop
]

{ #category : 'accessing' }
WebPLossyHeader >> segmentProbabilities [
	"The three probabilities to read the segment of a macroblock, or nil when the image does not say it."

	^ updatesSegmentMap ifTrue: [ segmentProbabilities ]
]

{ #category : 'filter' }
WebPLossyHeader >> sharpness [
	^ sharpness
]

{ #category : 'private' }
WebPLossyHeader >> signal: aString at: anIndex [
	WebPError signal: aString at: anIndex - 1
]

{ #category : 'accessing' }
WebPLossyHeader >> skipProbability [
	"The probability of the flag that says that a macroblock has no coefficient, or nil when there is no such flag."

	^ skipProbability
]

{ #category : 'private' }
WebPLossyHeader >> uint24At: anIndex [
	^ (bytes at: anIndex) + ((bytes at: anIndex + 1) bitShift: 8)
	  + ((bytes at: anIndex + 2) bitShift: 16)
]

{ #category : 'filter' }
WebPLossyHeader >> usesFilter [
	"A level of 0 in the header turns the filter off for all the segments, as in libwebp."

	^ filterLevel > 0
]

{ #category : 'filter' }
WebPLossyHeader >> usesSimpleFilter [
	^ usesSimpleFilter
]

{ #category : 'accessing' }
WebPLossyHeader >> width [
	^ width
]
