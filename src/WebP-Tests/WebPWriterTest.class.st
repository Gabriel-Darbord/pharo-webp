"
I test the files that WebPWriter makes: still pictures, animations and metadata.
"
Class {
	#name : 'WebPWriterTest',
	#superclass : 'TestCase',
	#category : 'WebP-Tests-Writing',
	#package : 'WebP-Tests',
	#tag : 'Writing'
}

{ #category : 'helpers' }
WebPWriterTest >> colorAt: aPoint in: aForm [
	"The colour that Pharo draws, as a word of 32 bits. With 16 bits a component has 5 bits, which are the highest ones of the 8 bits."

	| pixel |
	pixel := aForm pixelValueAt: aPoint.
	aForm depth = 32 ifTrue: [ ^ pixel ].
	aForm depth = 16 ifFalse: [ ^ (aForm colorAt: aPoint) pixelValueForDepth: 32 ].
	^ 16rFF000000 + ((pixel bitAnd: 16r7C00) bitShift: 9) + ((pixel bitAnd: 16r3E0) bitShift: 6)
	  + ((pixel bitAnd: 16r1F) bitShift: 3)
]

{ #category : 'helpers' }
WebPWriterTest >> colorsOf: aForm [

	^ Array streamContents: [ :stream |
		  0 to: aForm height - 1 do: [ :y | 0 to: aForm width - 1 do: [ :x | stream nextPut: (self colorAt: x @ y in: aForm) ] ] ]
]

{ #category : 'helpers' }
WebPWriterTest >> drawings [
	"A square that moves over a grey ground, and a last picture with a hole."

	^ (1 to: 5) collect: [ :index |
		  | form |
		  form := self formOf: 40 @ 30 color: Color gray.
		  form fill: (index * 5 @ 7 extent: 9 @ 9) fillColor: Color red.
		  index = 5 ifTrue: [
			  form fill: (3 @ 3 extent: 5 @ 5) rule: Form over fillColor: (Color blue alpha: 0.5).
			  form fill: (20 @ 20 extent: 5 @ 5) rule: Form over fillColor: Color transparent ].
		  form ]
]

{ #category : 'helpers' }
WebPWriterTest >> formOf: anExtent color: aColor [
	^ (Form extent: anExtent depth: 32)
		  fillColor: aColor;
		  yourself
]

{ #category : 'helpers' }
WebPWriterTest >> pictureOfDepth: aDepth [
	"Each row has several pixel values and does not end with a word. The last rows are alike, so that Pharo can compress the bits."

	| form largest |
	form := Form extent: 45 @ 40 depth: aDepth.
	largest := (1 bitShift: aDepth abs) - 1.
	0 to: 9 do: [ :y | 0 to: 44 do: [ :x | form pixelValueAt: x @ y put: (((x * 7) + (y * 5) + 1) * 16r1234567 bitAnd: largest) ] ].
	^ form
]

{ #category : 'helpers' }
WebPWriterTest >> picturesOf: aByteArray [
	"The pictures of an animation, each with its time."

	| pictures |
	pictures := OrderedCollection new.
	(WebPImage fromBytes: aByteArray) player do: [ :form :milliseconds | pictures add: form -> milliseconds ].
	^ pictures
]

{ #category : 'helpers' }
WebPWriterTest >> should: aForm comeBackAs: colors [

	| back wrong |
	back := (WebPImage fromBytes: (WebPWriter new
			          keepsTransparentColors: true;
			          form: aForm;
			          contents)) asForm.
	self assert: back extent equals: aForm extent.
	wrong := (1 to: colors size) reject: [ :index | (back bits at: index) = (colors at: index) ].
	self assertEmpty: wrong
]

{ #category : 'tests - animation' }
WebPWriterTest >> testAnimation [
	| writer pictures image |
	writer := WebPWriter new.
	self drawings doWithIndex: [ :form :index | writer addForm: form duration: index * 100 ].
	writer loopCount: 3.
	image := WebPImage fromBytes: writer contents.
	self assert: image isAnimated.
	self assert: image loopCount equals: 3.
	self assert: image hasAlpha.
	pictures := self picturesOf: writer contents.
	self assert: (pictures collect: [ :each | each value ] as: Array) equals: #( 100 200 300 400 500 ).
	pictures with: self drawings do: [ :each :form | self assert: each key bits equals: form bits ]
]

{ #category : 'tests - animation' }
WebPWriterTest >> testArgumentsThatAreRefused [
	| writer |
	writer := WebPWriter new.
	self should: [ writer loopCount: 65536 ] raise: WebPError.
	self should: [ writer addForm: self drawings first duration: 16777216 ] raise: WebPError.
	writer addForm: self drawings first duration: 1.
	self should: [ writer addForm: (Form extent: 2 @ 2 depth: 32) duration: 1 ] raise: WebPError
]

{ #category : 'tests - animation' }
WebPWriterTest >> testBackground [
	| writer |
	writer := WebPWriter new.
	writer
		addForm: self drawings first duration: 5;
		backgroundColor: Color yellow.
	self assert: (WebPImage fromBytes: writer contents) backgroundColor equals: Color yellow
]

{ #category : 'tests - animation' }
WebPWriterTest >> testBlendingIsUsedWhenItIsSmaller [
	"Points far from each other change on a ground of noise, which would be costly to write again."

	| random first second writer frame |
	random := Random seed: 3.
	first := Form extent: 60 @ 60 depth: 32.
	first bits: ((1 to: 3600) collect: [ :each | 16rFF000000 + (random nextInteger: 16rFFFFFF) ] as: Bitmap).
	second := first copy: first boundingBox.
	{ (0 @ 0). (30 @ 20). (59 @ 59) } do: [ :each | second pixelValueAt: each put: 16rFFFFFFFF ].
	writer := WebPWriter new.
	writer
		addForm: first duration: 40;
		addForm: second duration: 40.
	frame := (WebPImage fromBytes: writer contents) frames last.
	self assert: frame blends.
	self assert: frame imageChunk size < 100.
	self assert: (self picturesOf: writer contents) last key bits equals: second bits
]

{ #category : 'tests - pictures' }
WebPWriterTest >> testEveryDepth [
	"A negative depth says that the first pixel is in the lowest bits of a word."

	#( 1 2 4 8 16 32 ) do: [ :depth |
			{
				depth.
				depth negated } do: [ :each |
					| form |
					form := self pictureOfDepth: each.
					self should: form comeBackAs: (self colorsOf: form) ] ]
]

{ #category : 'tests - still' }
WebPWriterTest >> testFile [
	| file form |
	file := FileSystem memory root / 'picture.webp'.
	file writeStreamDo: [ :stream | 2000 timesRepeat: [ stream nextPutAll: 'old' ] ].
	form := self formOf: 5 @ 4 color: Color green.
	WebPWriter write: form toFileNamed: file.
	self assert: (WebPImage fromFileNamed: file) asForm bits equals: form bits.
	self assert: file size < 100
]

{ #category : 'tests - animation' }
WebPWriterTest >> testFormCanBeChangedAfterwards [
	| writer form |
	form := self formOf: 6 @ 6 color: Color red.
	writer := WebPWriter new.
	writer addForm: form duration: 30.
	form fillColor: Color blue.
	writer addForm: form duration: 30.
	self
		assert: ((self picturesOf: writer contents) collect: [ :each | each key colorAt: 2 @ 2 ] as: Array)
		equals: { Color red. Color blue }
]

{ #category : 'tests - pictures' }
WebPWriterTest >> testHibernatedForm [
	"Pharo compresses the bits of all its forms when it saves the image."

	| forms |
	forms := #( 1 8 -8 16 32 ) collect: [ :depth | self pictureOfDepth: depth ].
	forms := forms copyWith: ((ColorForm extent: 45 @ 40 depth: 8)
			          colors: {
					          Color red.
					          Color green.
					          Color blue };
			          fill: (5 @ 5 extent: 9 @ 9) fillColor: Color blue;
			          yourself).
	forms do: [ :form |
			| colors |
			colors := self colorsOf: form.
			form hibernate.
			self assert: form bits class equals: ByteArray.
			self should: form comeBackAs: colors ]
]

{ #category : 'tests - still' }
WebPWriterTest >> testMetadata [
	| image |
	image := WebPImage fromBytes: (WebPWriter new
			          form: (self formOf: 7 @ 3 color: (Color red alpha: 0.5));
			          iccProfile: #[ 1 2 3 ];
			          exif: #[ 4 5 ];
			          xmp: '<x/>' asByteArray;
			          contents).
	self assert: (image chunks collect: [ :each | each fourCC ] as: Array) equals: #( 'VP8X' 'ICCP' 'VP8L' 'EXIF' 'XMP ' ).
	self assert: image iccProfile equals: #[ 1 2 3 ].
	self assert: image exif equals: #[ 4 5 ].
	self assert: image xmp equals: '<x/>' asByteArray.
	self assert: image extent equals: 7 @ 3.
	self assert: image hasAlpha
]

{ #category : 'tests - still' }
WebPWriterTest >> testNothingToWrite [
	self should: [ WebPWriter new contents ] raise: WebPError
]

{ #category : 'tests - animation' }
WebPWriterTest >> testOnlyChangesAreWritten [
	"The square moves from 5 to 10, so the changes go from 5 to 18. The corner must have even numbers."

	| writer frame |
	writer := WebPWriter new.
	(self drawings first: 2) do: [ :form | writer addForm: form duration: 50 ].
	frame := (WebPImage fromBytes: writer contents) frames last.
	self assert: frame offset equals: 4 @ 6.
	self assert: frame extent equals: 15 @ 10
]

{ #category : 'tests - animation' }
WebPWriterTest >> testPictureThatDoesNotChange [
	| writer form pictures image |
	form := self drawings last.
	writer := WebPWriter new.
	writer
		addForm: form duration: 10;
		addForm: form duration: 20.
	image := WebPImage fromBytes: writer contents.
	self assert: image frames last extent equals: 1 @ 1.
	pictures := self picturesOf: writer contents.
	self assert: pictures last key bits equals: form bits.
	self assert: pictures last value equals: 20
]

{ #category : 'tests - still' }
WebPWriterTest >> testSimpleFile [
	"RFC 9649, section 2.6: one chunk is enough."

	| bytes image form |
	form := self formOf: 5 @ 4 color: Color green.
	bytes := WebPWriter bytesOf: form.
	image := WebPImage fromBytes: bytes.
	self assert: image chunks size equals: 1.
	self assert: image isLossless.
	self deny: image hasAlpha.
	self assert: image asForm bits equals: form bits.
	self assert: bytes size even
]

{ #category : 'tests - still' }
WebPWriterTest >> testSizesThatAreRefused [
	{ (0 @ 5). (16385 @ 1) } do: [ :extent |
		self
			should: [ WebPWriter bytesOf: (Form extent: extent depth: 32) ]
			raise: WebPTooLargeError ]
]

{ #category : 'tests - still' }
WebPWriterTest >> testTransparentColours [
	"They become black, and come back when it is asked."

	| form writer |
	form := self formOf: 3 @ 2 color: Color red.
	form pixelValueAt: 1 @ 1 put: 16r00123456.
	self
		assert: ((WebPImage fromBytes: (WebPWriter bytesOf: form)) asForm pixelValueAt: 1 @ 1)
		equals: 0.
	writer := WebPWriter new keepsTransparentColors: true.
	writer form: form.
	self assert: (WebPImage fromBytes: writer contents) asForm bits equals: form bits.
	self assert: (form pixelValueAt: 1 @ 1) equals: 16r00123456
]
