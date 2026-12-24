"
I test the transparency of lossy images.
"
Class {
	#name : 'WebPAlphaTest',
	#superclass : 'TestCase',
	#category : 'WebP-Tests-Lossy',
	#package : 'WebP-Tests',
	#tag : 'Lossy'
}

{ #category : 'helpers' }
WebPAlphaTest >> chunkWith: aCollection [
	| bytes |
	bytes := WebPTestFiles chunks: { ('ALPH' -> aCollection asByteArray) }.
	^ WebPChunk on: bytes fourCC: 'ALPH' offset: 0 size: aCollection size
]

{ #category : 'helpers' }
WebPAlphaTest >> filter: aNumber values: aCollection [
	"The alpha of an image of 3 by 3 pixels whose values are stored with this filter."

	| store decoder chunk |
	store := WebPPixelStore width: 3 height: 3 startingWith: 9.
	3 timesRepeat: [ store nextRow: (Bitmap with: 1 with: 2 with: 3) ].
	chunk := self chunkWith: { (aNumber bitShift: 2) } , aCollection.
	decoder := WebPAlphaDecoder on: chunk.
	decoder decodeInto: store.
	self assert: (store bits asArray collect: [ :each | each bitAnd: 16rFFFFFF ]) equals: #( 1 2 3 1 2 3 1 2 3 ).
	^ store bits asArray collect: [ :each | each bitShift: -24 ]
]

{ #category : 'tests' }
WebPAlphaTest >> testCompressed [
	| image |
	image := WebPImage fromBytes: WebPTestFiles compressedAlpha.
	self assert: image hasAlpha.
	self assert: (WebPTestFiles md5Of: image asForm) equals: '7755fbea8c50172891748e6582e90c79'
]

{ #category : 'tests' }
WebPAlphaTest >> testCutData [
	self should: [ self filter: 0 values: #( 1 2 3 4 5 6 7 8 ) ] raise: WebPTruncatedError.
	self should: [ self filter: 1 values: #(  ) ] raise: WebPTruncatedError
]

{ #category : 'tests' }
WebPAlphaTest >> testFilters [
	"Each filter adds another prediction to the same differences. The numbers are kept modulo 256."

	| values |
	values := #( 10 1 1 5 255 0 200 100 100 ).
	self assert: (self filter: 0 values: values) equals: values.
	self assert: (self filter: 1 values: values) equals: #( 10 11 12 15 14 14 215 59 159 ).
	self assert: (self filter: 2 values: values) equals: #( 10 11 12 15 10 12 215 110 112 ).
	self assert: (self filter: 3 values: values) equals: #( 10 11 12 15 15 16 215 59 160 )
]

{ #category : 'tests' }
WebPAlphaTest >> testGradientStaysInItsRange [
	"The prediction of the last value is 250 + 250 - 0, which becomes 255."

	self
		assert: (self filter: 3 values: #( 0 250 0 250 0 0 0 0 0 ))
		equals: #( 0 250 250 250 255 255 250 255 255 )
]

{ #category : 'tests' }
WebPAlphaTest >> testPremultiplied [
	"The rule 34 of BitBlt wants colours that are multiplied by their alpha."

	| image straight premultiplied |
	image := WebPImage fromBytes: WebPTestFiles lossless.
	straight := image asForm.
	premultiplied := image asPremultipliedForm.
	0 to: 18 do: [ :x |
		| pixel other alpha |
		pixel := straight pixelValueAt: x @ 3.
		other := premultiplied pixelValueAt: x @ 3.
		alpha := pixel bitShift: -24.
		self assert: (other bitShift: -24) equals: alpha.
		#( 0 -8 -16 ) do: [ :shift |
			self
				assert: ((other bitShift: shift) bitAnd: 255)
				equals: ((pixel bitShift: shift) bitAnd: 255) * alpha // 255 ] ]
]

{ #category : 'tests' }
WebPAlphaTest >> testRaw [
	self
		assert: (WebPTestFiles md5Of: (WebPImage fromBytes: WebPTestFiles rawAlpha) asForm)
		equals: 'bf2db74dc166602a92a58ced21b58927'
]

{ #category : 'tests' }
WebPAlphaTest >> testUnknownCompression [
	| chunk |
	chunk := self chunkWith: #( 2 0 0 ).
	self should: [ WebPAlphaDecoder on: chunk ] raise: WebPError
]
