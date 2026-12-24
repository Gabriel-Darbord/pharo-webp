"
I break WebP files at random and read them. Each one must end with an image or with a WebPError, in a time that fits its size. The same seed breaks the files in the same way.

	(WebPBrokenFiles seed: 42 originals: { WebPTestFiles lossy. WebPTestFiles animation })
		run: 100;
		report
"
Class {
	#name : 'WebPBrokenFiles',
	#superclass : 'Object',
	#instVars : [
		'random',
		'originals',
		'images',
		'errors',
		'others',
		'slowest',
		'slowestFile'
	],
	#category : 'WebP-Tests-Support',
	#package : 'WebP-Tests',
	#tag : 'Support'
}

{ #category : 'instance creation' }
WebPBrokenFiles class >> seed: anInteger originals: aCollection [
	"The originals are the bytes of files that are good."

	^ self new
		  setSeed: anInteger originals: aCollection;
		  yourself
]

{ #category : 'private - breaking' }
WebPBrokenFiles >> break: aByteArray [
	| place stop |
	aByteArray isEmpty ifTrue: [ ^ self randomBytes: 20 ].
	place := random nextInteger: aByteArray size.
	stop := place + (random nextInteger: 40) - 1 min: aByteArray size.
	^ (random nextInteger: 6)
		  caseOf: {
				  ([ 1 ] -> [ aByteArray at: place put: (random nextInteger: 256) - 1; yourself ]).
				  ([ 2 ] -> [ aByteArray at: place put: ((aByteArray at: place) bitXor: (1 bitShift: (random nextInteger: 8) - 1)); yourself ]).
				  ([ 3 ] -> [ aByteArray replaceFrom: place to: stop with: (self randomBytes: stop - place + 1); yourself ]).
				  ([ 4 ] -> [ aByteArray first: place - 1 ]).
				  ([ 5 ] -> [ (aByteArray first: place) , (self randomBytes: 40) , (aByteArray allButFirst: place) ]).
				  ([ 6 ] -> [ (aByteArray first: place - 1) , (aByteArray allButFirst: stop) ]) }
]

{ #category : 'private - reading' }
WebPBrokenFiles >> count: aByteArray [
	[
	self decode: aByteArray.
	images := images + 1 ]
		on: Error
		do: [ :error |
			(error isKindOf: WebPError)
				ifTrue: [ errors := errors + 1 ]
				ifFalse: [ others add: aByteArray -> error messageText ] ]
]

{ #category : 'private - reading' }
WebPBrokenFiles >> decode: aByteArray [
	"A broken size can still be a good one: a few bytes can hold a very large image of one colour. The limit keeps the memory of the test small."

	(WebPImage fromBytes: aByteArray)
		maximumPixels: self mostPixels;
		in: [ :image | image player do: [ :form :milliseconds | form ] ]
]

{ #category : 'accessing' }
WebPBrokenFiles >> errors [
	"How many files were refused with a WebPError."

	^ errors
]

{ #category : 'accessing' }
WebPBrokenFiles >> images [
	"How many files gave an image all the same."

	^ images
]

{ #category : 'initialization' }
WebPBrokenFiles >> initialize [
	super initialize.
	images := 0.
	errors := 0.
	slowest := 0.
	others := OrderedCollection new
]

{ #category : 'private - reading' }
WebPBrokenFiles >> mostPixels [
	^ 4000000
]

{ #category : 'private - breaking' }
WebPBrokenFiles >> nextFile [
	"In half of the files the sizes are made right again. Otherwise the container refuses nearly all those that were cut, and the decoders never see them."

	| bytes |
	bytes := (originals atRandom: random) copy.
	(random nextInteger: 3) timesRepeat: [ bytes := self break: bytes ].
	^ random next < 0.5
		  ifTrue: [ self withSizesOf: bytes ]
		  ifFalse: [ bytes ]
]

{ #category : 'accessing' }
WebPBrokenFiles >> others [
	"The files that ended with another error, each with the error."

	^ others
]

{ #category : 'private - reading' }
WebPBrokenFiles >> pixelsOf: aByteArray [
	"The pixels that a reader has to make, or 0 when the file is refused before."

	| image |
	image := [ WebPImage fromBytes: aByteArray ] on: WebPError do: [ ^ 0 ].
	image width * image height > self mostPixels ifTrue: [ ^ 0 ].
	^ image width * image height * image frames size
]

{ #category : 'private - breaking' }
WebPBrokenFiles >> randomBytes: aCount [
	^ (1 to: aCount) collect: [ :each | (random nextInteger: 256) - 1 ] as: ByteArray
]

{ #category : 'running' }
WebPBrokenFiles >> read: aByteArray [
	"A pause of the computer is no fault of the file, so a slow file is read three times and the best time counts."

	| best size |
	size := aByteArray size + 1 + (self pixelsOf: aByteArray).
	best := self timeToRead: aByteArray.
	self count: aByteArray.
	(best - 1000) * 1000 / size > slowest ifFalse: [ ^ self ].
	2 timesRepeat: [ best := best min: (self timeToRead: aByteArray) ].
	(best - 1000) * 1000 / size > slowest ifFalse: [ ^ self ].
	slowest := (best - 1000) * 1000 / size.
	slowestFile := aByteArray
]

{ #category : 'accessing' }
WebPBrokenFiles >> report [
	^ '{1} images, {2} refused, {3} other errors, at most {4} ns for a byte or a pixel' format: {
		  images.
		  errors.
		  others size.
		  slowest rounded }
]

{ #category : 'running' }
WebPBrokenFiles >> run: aCount [
	aCount timesRepeat: [ self read: self nextFile ]
]

{ #category : 'initialization' }
WebPBrokenFiles >> setSeed: anInteger originals: aCollection [
	random := Random seed: anInteger.
	originals := aCollection asArray
]

{ #category : 'private - breaking' }
WebPBrokenFiles >> size: anInteger in: aByteArray at: anIndex [
	aByteArray replaceFrom: anIndex to: anIndex + 3 with: (WebPTestFiles uint32: anInteger)
]

{ #category : 'accessing' }
WebPBrokenFiles >> slowest [
	"The largest number of nanoseconds that a file took for each of its bytes and pixels, not counting a first millisecond."

	^ slowest
]

{ #category : 'accessing' }
WebPBrokenFiles >> slowestFile [
	^ slowestFile
]

{ #category : 'private - reading' }
WebPBrokenFiles >> timeToRead: aByteArray [
	"In microseconds."

	| start |
	start := Time microsecondClockValue.
	[ self decode: aByteArray ] on: Error do: [ :error |  ].
	^ Time microsecondClockValue - start
]

{ #category : 'private - breaking' }
WebPBrokenFiles >> withSizesOf: aByteArray [
	"Write the size of the file, and the size of the last chunk, so that they fit."

	| offset size |
	aByteArray size < 20 ifTrue: [ ^ aByteArray ].
	self size: aByteArray size - 8 in: aByteArray at: 5.
	offset := 12.
	[
	size := aByteArray uint32AtOffset: offset + 4.
	offset + 8 + size + (size bitAnd: 1) + 8 <= aByteArray size ] whileTrue: [ offset := offset + 8 + size + (size bitAnd: 1) ].
	self size: aByteArray size - offset - 8 in: aByteArray at: offset + 5.
	^ aByteArray
]
