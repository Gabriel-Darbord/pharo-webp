"
I test the lossy files that WebPWriter makes: still pictures with and without transparency, a target size, and animations.
"
Class {
	#name : 'WebPLossyWriterTest',
	#superclass : 'TestCase',
	#instVars : [
		'random'
	],
	#category : 'WebP-Tests-Writing',
	#package : 'WebP-Tests',
	#tag : 'Writing'
}

{ #category : 'helpers' }
WebPLossyWriterTest >> assert: aForm looksLike: anotherForm [
	"The alpha is the same, and the mean of the differences of the colours is small where they are seen."

	| sum count |
	self assert: aForm extent equals: anotherForm extent.
	self
		assert: (aForm bits collect: [ :each | each bitShift: -24 ] as: Array)
		equals: (anotherForm bits collect: [ :each | each bitShift: -24 ] as: Array).
	sum := count := 0.
	aForm bits with: anotherForm bits do: [ :one :other |
		one >= 16r1000000 ifTrue: [
			count := count + 3.
			#( 0 -8 -16 ) do: [ :shift |
				sum := sum + (((one bitShift: shift) bitAnd: 255) - ((other bitShift: shift) bitAnd: 255)) abs ] ] ].
	self assert: sum / count < 6
]

{ #category : 'helpers' }
WebPLossyWriterTest >> namesOf: aByteArray [

	^ (WebPImage fromBytes: aByteArray) chunks collect: [ :each | each fourCC ] as: Array
]

{ #category : 'helpers' }
WebPLossyWriterTest >> photo: anExtent [
	"Soft waves with a little noise."

	| form |
	form := Form extent: anExtent depth: 32.
	0 to: anExtent y - 1 do: [ :y |
		0 to: anExtent x - 1 do: [ :x |
			| light |
			light := (((x / 9.0) sin + (y / 13.0) cos) * 50 + 120 + (random nextInteger: 12)) rounded.
			form pixelValueAt: x @ y put: 16rFF000000 + (light bitShift: 16) + (light * 4 // 5 bitShift: 8) + (light // 2) ] ].
	^ form
]

{ #category : 'running' }
WebPLossyWriterTest >> setUp [

	super setUp.
	random := Random seed: 42
]

{ #category : 'helpers' }
WebPLossyWriterTest >> sticker: anExtent [
	"A photo whose alpha falls from the left to the right. Its first pixels are fully transparent."

	| form |
	form := self photo: anExtent.
	0 to: anExtent y - 1 do: [ :y |
		0 to: anExtent x - 1 do: [ :x |
			| alpha |
			alpha := x < 5 ifTrue: [ 0 ] ifFalse: [ 255 - (x * 2) ].
			form pixelValueAt: x @ y put: ((form pixelValueAt: x @ y) bitAnd: 16rFFFFFF) + (alpha bitShift: 24) ] ].
	^ form
]

{ #category : 'tests - transparency' }
WebPLossyWriterTest >> testAlpha [
	"The alpha is a ramp, which the lossless format predicts well."

	| form bytes image |
	form := self sticker: 100 @ 60.
	bytes := WebPWriter bytesOf: form quality: 75.
	image := WebPImage fromBytes: bytes.
	self assert: (self namesOf: bytes) equals: #( 'VP8X' 'ALPH' 'VP8 ' ).
	self assert: image hasAlpha.
	self assert: image asForm looksLike: form.
	self assert: image chunks second size < 200
]

{ #category : 'tests - transparency' }
WebPLossyWriterTest >> testAlphaThatDoesNotCompress [
	"Then the values are written as they are, after the byte of the header."

	| form chunk |
	form := Form extent: 9 @ 7 depth: 32.
	form bits: ((1 to: 63) collect: [ :each | random nextInteger: 16rFFFFFFFF ] as: Bitmap).
	chunk := (WebPImage fromBytes: (WebPWriter bytesOf: form quality: 75)) chunks second.
	self assert: chunk data first equals: 0.
	self assert: chunk data allButFirst asArray equals: (form bits collect: [ :each | each bitShift: -24 ] as: Array)
]

{ #category : 'tests - animation' }
WebPLossyWriterTest >> testAnimation [
	"The first picture is a photo, and is smaller with a loss. Then a red square appears, which is smaller without any loss."

	| photo second writer image pictures |
	photo := self photo: 80 @ 60.
	second := photo copy: photo boundingBox.
	second fill: (20 @ 10 extent: 32 @ 32) fillColor: Color red.
	writer := WebPWriter new.
	writer
		quality: 75;
		loopCount: 2;
		xmp: '<x/>' asByteArray;
		addForm: photo duration: 100;
		addForm: second duration: 200;
		addForm: photo duration: 300.
	image := WebPImage fromBytes: writer contents.
	self assert: (image frames collect: [ :each | each isLossless ] as: Array) equals: #( false true false ).
	self assert: image loopCount equals: 2.
	self assert: image xmp equals: '<x/>' asByteArray.
	self assert: image frames second extent equals: 32 @ 32.
	self deny: image hasAlpha.
	pictures := OrderedCollection new.
	image player do: [ :form :milliseconds | pictures add: form -> milliseconds ].
	self assert: (pictures collect: [ :each | each value ] as: Array) equals: #( 100 200 300 ).
	pictures with: { photo. second. photo } do: [ :each :form | self assert: each key looksLike: form ]
]

{ #category : 'tests - animation' }
WebPLossyWriterTest >> testAnimationOfOpaqueFormsHasNoColoursToKeep [
	"The pixels that did not change are transparent in a blended frame. Their colour is not one that the user gave. The squares that change have sharp edges, so blending them is smaller."

	| before after files frame |
	before := self photo: 96 @ 96.
	after := before copy: before boundingBox.
	0 to: 95 do: [ :y |
		0 to: 95 do: [ :x |
			(x \\ 16 < 8 and: [ y \\ 16 < 8 ]) ifTrue: [
				after pixelValueAt: x @ y put: ((before pixelValueAt: x @ y) bitXor: 16rFFFFFF) ] ] ].
	files := #( false true ) collect: [ :keeps |
		         WebPWriter new
			         keepsTransparentColors: keeps;
			         quality: 75;
			         addForm: before duration: 100;
			         addForm: after duration: 100;
			         contents ].
	frame := (WebPImage fromBytes: files first) frames second.
	self assert: frame blends.
	self deny: frame isLossless.
	self assert: files second equals: files first
]

{ #category : 'tests - animation' }
WebPLossyWriterTest >> testAnimationWithAlpha [
	"The second picture has transparent pixels where the first one has none, so it cannot be blended."

	| photo sticker writer image pictures |
	photo := self photo: 64 @ 48.
	sticker := self sticker: 64 @ 48.
	writer := WebPWriter new.
	writer
		quality: 75;
		addForm: photo duration: 100;
		addForm: sticker duration: 100.
	image := WebPImage fromBytes: writer contents.
	self assert: image hasAlpha.
	self assert: (image frames second chunks collect: [ :each | each fourCC ] as: Array) equals: #( 'ALPH' 'VP8 ' ).
	self deny: image frames second blends.
	pictures := OrderedCollection new.
	image player do: [ :form :milliseconds | pictures add: form ].
	self assert: pictures last looksLike: sticker
]

{ #category : 'tests - still' }
WebPLossyWriterTest >> testArgumentsThatAreRefused [

	| writer |
	writer := WebPWriter new.
	self should: [ writer quality: 101 ] raise: WebPError.
	self should: [ writer quality: -1 ] raise: WebPError.
	writer quality: 5.
	{ (16384 @ 1). (1 @ 16384). (0 @ 4) } do: [ :extent |
		self should: [ writer form: (Form extent: extent depth: 32) ] raise: WebPTooLargeError ].
	writer form: ((Form extent: 16383 @ 1 depth: 32) fillWhite; yourself).
	self assert: (WebPImage fromBytes: writer contents) extent equals: 16383 @ 1
]

{ #category : 'tests - still' }
WebPLossyWriterTest >> testFile [

	| file form |
	file := FileSystem memory root / 'photo.webp'.
	form := self photo: 20 @ 20.
	WebPWriter write: form quality: 50 toFileNamed: file.
	self assert: (file binaryReadStreamDo: [ :stream | stream upToEnd ]) equals: (WebPWriter bytesOf: form quality: 50)
]

{ #category : 'tests - still' }
WebPLossyWriterTest >> testLossIsOnlyForThePicturesAfter [

	| writer form |
	form := self photo: 30 @ 30.
	writer := WebPWriter new.
	writer
		form: form;
		quality: 50.
	self assert: (self namesOf: writer contents) equals: #( 'VP8L' ).
	writer form: form.
	self assert: (self namesOf: writer contents) equals: #( 'VP8 ' ).
	writer
		quality: nil;
		form: form.
	self assert: (self namesOf: writer contents) equals: #( 'VP8L' )
]

{ #category : 'tests - still' }
WebPLossyWriterTest >> testMetadata [

	| image |
	image := WebPImage fromBytes: (WebPWriter new
			          quality: 80;
			          form: (self sticker: 40 @ 30);
			          iccProfile: #[ 1 2 3 ];
			          exif: #[ 4 5 ];
			          xmp: '<x/>' asByteArray;
			          contents).
	self
		assert: (image chunks collect: [ :each | each fourCC ] as: Array)
		equals: #( 'VP8X' 'ICCP' 'ALPH' 'VP8 ' 'EXIF' 'XMP ' ).
	self assert: image iccProfile equals: #[ 1 2 3 ].
	self assert: image exif equals: #[ 4 5 ].
	self assert: image xmp equals: '<x/>' asByteArray.
	self assert: image hasAlpha
]

{ #category : 'tests - still' }
WebPLossyWriterTest >> testPhoto [
	"RFC 9649, section 2.5: one chunk is enough."

	| form bytes |
	form := self photo: 100 @ 75.
	bytes := WebPWriter bytesOf: form quality: 75.
	self assert: (self namesOf: bytes) equals: #( 'VP8 ' ).
	self assert: (WebPImage fromBytes: bytes) asForm looksLike: form.
	self assert: bytes size < ((WebPWriter bytesOf: form) size // 3)
]

{ #category : 'tests - still' }
WebPLossyWriterTest >> testSmallestPicture [

	| form |
	form := Form extent: 1 @ 1 depth: 32.
	form fillColor: Color red.
	self assert: (WebPImage fromBytes: (WebPWriter bytesOf: form quality: 90)) asForm looksLike: form.
	form fillColor: (Color red alpha: 0.5).
	self assert: (WebPImage fromBytes: (WebPWriter bytesOf: form quality: 90)) asForm looksLike: form
]

{ #category : 'tests - target size' }
WebPLossyWriterTest >> testTargetSize [
	"A larger file would not fit, and a file that is much smaller would lose more than it has to."

	| form |
	form := self photo: 120 @ 90.
	#( 700 1000 2000 4001 ) do: [ :size |
		| bytes |
		bytes := WebPWriter new
			         targetSize: size;
			         form: form;
			         contents.
		self assert: bytes size <= size.
		self assert: bytes size > (size * 85 // 100) ]
]

{ #category : 'tests - target size' }
WebPLossyWriterTest >> testTargetSizeCountsAllChunks [

	| writer |
	writer := WebPWriter new.
	writer
		targetSize: 2500;
		form: (self sticker: 90 @ 80);
		iccProfile: (ByteArray new: 501);
		exif: (ByteArray new: 300).
	self assert: writer contents size <= 2500.
	self assert: writer contents size > 2200.
	self assert: (self namesOf: writer contents) equals: #( 'VP8X' 'ICCP' 'ALPH' 'VP8 ' 'EXIF' )
]

{ #category : 'tests - target size' }
WebPLossyWriterTest >> testTargetSizeIsForThePictureAfter [

	| form writer |
	form := self photo: 60 @ 50.
	writer := WebPWriter new.
	writer
		targetSize: 700;
		form: form;
		targetSize: nil.
	self assert: writer contents size <= 700.
	writer form: form.
	self assert: writer contents equals: (WebPWriter bytesOf: form)
]

{ #category : 'tests - target size' }
WebPLossyWriterTest >> testTargetSizeIsNotForAnimations [

	| writer |
	writer := WebPWriter new targetSize: 1000.
	self should: [ writer addForm: (self photo: 9 @ 9) duration: 10 ] raise: WebPError
]

{ #category : 'tests - target size' }
WebPLossyWriterTest >> testTargetSizeTakesFewTries [
	"The size of a flat picture hardly changes with the index, so an estimate would go through the indexes one by one."

	| picture |
	picture := WebPLossyPicture new.
	#( 0 90 100 101 1000 ) do: [ :room |
		| low high sizes |
		low := -1.
		high := 128.
		sizes := Dictionary new.
		[ high - low > 1 ] whileTrue: [
			| index |
			index := picture indexBetween: low and: high sizes: sizes room: room.
			self assert: (index between: low + 1 and: high - 1).
			sizes at: index put: (index > 125 ifTrue: [ 100 ] ifFalse: [ 102 ]).
			(sizes at: index) <= room
				ifTrue: [ high := index ]
				ifFalse: [ low := index ] ].
		self assert: sizes size <= 12 ]
]

{ #category : 'tests - target size' }
WebPLossyWriterTest >> testTargetSizeThatIsTooSmall [
	"The error gives the smallest size, and a file of this size can be written."

	| form writer message smallest |
	form := self photo: 120 @ 90.
	writer := WebPWriter new.
	writer
		targetSize: 30;
		form: form.
	self should: [ writer contents ] raise: WebPError withExceptionDo: [ :error | message := error messageText ].
	self assert: (message beginsWith: 'The picture does not fit in 30 bytes, the smallest file has ').
	smallest := (message substrings detect: [ :each | each isAllDigits and: [ each asInteger > 30 ] ]) asInteger.
	writer
		targetSize: smallest;
		form: form.
	self assert: writer contents size equals: smallest
]

{ #category : 'tests - transparency' }
WebPLossyWriterTest >> testTransparentColours [
	"The colour under the transparent pixels only comes back when it is asked."

	| form writer |
	form := Form extent: 32 @ 16 depth: 32.
	form fillColor: Color red.
	form bits from: 1 to: 200 put: 16r000000FF.
	writer := WebPWriter new quality: 90.
	writer form: form.
	self assert: ((WebPImage fromBytes: writer contents) asForm pixelValueAt: 0 @ 0) >= 16r00F00000.
	writer
		keepsTransparentColors: true;
		form: form.
	self assert: ((WebPImage fromBytes: writer contents) asForm pixelValueAt: 0 @ 0) < 16r00100000
]

{ #category : 'tests - transparency' }
WebPLossyWriterTest >> testTransparentPixelsAreFilled [
	"In a square of 8 by 8 pixels they take the mean of the visible colours. The second square has no visible pixel, so it takes the colour of the first one."

	| raster filled |
	raster := WebPRaster pixels: (Bitmap new: 80 withAll: 0) width: 20 height: 4.
	raster pixels
		at: 1 put: 16rFF102030;
		at: 2 put: 16r01304050;
		at: 80 put: 16rFF123456.
	filled := raster withTransparentPixelsFilled.
	self assert: (filled pixels first: 3) asArray equals: #( 16rFF102030 16r01304050 16r00203040 ).
	self assert: (filled pixels at: 8) equals: 16r00203040.
	self assert: (filled pixels at: 16) equals: 16r00203040.
	self assert: (filled pixels at: 17) equals: 16r00123456.
	self assert: (filled pixels at: 80) equals: 16rFF123456.
	self assert: (raster pixels at: 3) equals: 0
]
