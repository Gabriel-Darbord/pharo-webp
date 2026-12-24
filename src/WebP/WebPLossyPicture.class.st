"
I give the chunks of a lossy picture: its transparency when it has some, then its colours. I can be asked again with another quality, and then only the colours are encoded again. So I can find the best quality that fits in a number of bytes.

	(WebPLossyPicture on: (WebPRaster fromForm: (Form extent: 20 @ 10 depth: 32) fillWhite)) chunksOfQuality: 75
"
Class {
	#name : 'WebPLossyPicture',
	#superclass : 'Object',
	#instVars : [
		'encoder',
		'alpha',
		'targetSize'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'instance creation' }
WebPLossyPicture class >> on: aRaster [

	^ self new
		  setRaster: aRaster;
		  yourself
]

{ #category : 'encoding' }
WebPLossyPicture >> chunksBesides: aCount [
	"The best quality with which a file has at most as many bytes as the target size, when all but the coded colours takes the count. An index of the encoder makes the colours a few parts of a hundred smaller than the one before it. So I look for the first index that is small enough."

	| room low high sizes best |
	room := targetSize - aCount.
	sizes := Dictionary new.
	low := -1.
	high := 128.
	[ high - low > 1 ] whileTrue: [
		| index bytes |
		index := self indexBetween: low and: high sizes: sizes room: room.
		bytes := encoder
			         quantizerIndex: index;
			         contents.
		sizes at: index put: (bytes size roundUpTo: 2).
		(sizes at: index) <= room
			ifTrue: [
				high := index.
				best := bytes ]
			ifFalse: [ low := index ] ].
	best ifNil: [
		WebPError
			signal: ('The picture does not fit in {1} bytes, the smallest file has {2}' format: {
					 targetSize.
					 (aCount + (sizes at: 127)) })
			at: 0 ].
	^ self chunksWith: best
]

{ #category : 'encoding' }
WebPLossyPicture >> chunksOfQuality: aNumber [
	"The quality goes from 0 to 100."

	encoder quality: aNumber.
	^ self chunksWith: encoder contents
]

{ #category : 'private' }
WebPLossyPicture >> chunksWith: aByteArray [

	| colours |
	colours := 'VP8 ' -> aByteArray.
	^ alpha ifNil: [ { colours } ] ifNotNil: [ { alpha. colours } ]
]

{ #category : 'encoding' }
WebPLossyPicture >> emptyChunks [
	"The chunks as they are before the colours are encoded."

	^ self chunksWith: #[  ]
]

{ #category : 'testing' }
WebPLossyPicture >> hasAlpha [

	^ alpha isNotNil
]

{ #category : 'private' }
WebPLossyPicture >> indexBetween: low and: high sizes: aDictionary room: aCount [
	"The logarithm of the size falls nearly in a line with the index. So the place between two known sizes tells where to look. With one known size, I suppose a fall of a fortieth for each index, which is usual for photos. The first try is in the range of the usual qualities. Some pictures do not follow this line, such as a flat one, whose size hardly changes. So after five sizes I halve what is left, and there are at most twelve tries."

	| goal larger smaller guess |
	aDictionary ifEmpty: [ ^ 30 ].
	aDictionary size >= 5 ifTrue: [ ^ low + high // 2 ].
	goal := (aCount max: 1) ln.
	larger := aDictionary at: low ifPresent: [ :size | size ln - goal ].
	smaller := aDictionary at: high ifPresent: [ :size | goal - size ln ].
	guess := larger
		         ifNil: [ high - (smaller * 40) ]
		         ifNotNil: [
			         low + (larger * (smaller
					           ifNil: [ 40 ]
					           ifNotNil: [ high - low / (larger + smaller max: 0.0001) ])) ].
	^ (guess rounded max: low + 1) min: high - 1
]

{ #category : 'initialization' }
WebPLossyPicture >> setRaster: aRaster [

	aRaster hasAlpha ifTrue: [ alpha := 'ALPH' -> (WebPAlphaEncoder on: aRaster) contents ].
	encoder := WebPLossyEncoder on: (WebPYuvPicture fromRaster: aRaster)
]

{ #category : 'accessing' }
WebPLossyPicture >> targetSize: anInteger [
	"The most bytes that the whole file may have. See chunksBesides:."

	targetSize := anInteger
]
