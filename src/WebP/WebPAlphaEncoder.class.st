"
I write the transparency of a lossy image, which has a chunk of its own (RFC 9649, section 2.7.1.2). Nothing of it is lost: the values are compressed as the green of a lossless image.

	(WebPAlphaEncoder on: (WebPRaster fromForm: (Form extent: 20 @ 10 depth: 32))) contents
"
Class {
	#name : 'WebPAlphaEncoder',
	#superclass : 'Object',
	#instVars : [
		'raster'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'instance creation' }
WebPAlphaEncoder class >> on: aRaster [

	^ self new
		  setRaster: aRaster;
		  yourself
]

{ #category : 'private' }
WebPAlphaEncoder >> compress: aByteArray [
	"A lossless image without its first five bytes, which are the signature, the size and the version."

	| greens |
	greens := aByteArray collect: [ :each | 16rFF000000 + (each bitShift: 8) ] as: Bitmap.
	^ (WebPLosslessEncoder on: (raster withPixels: greens)) contents allButFirst: 5
]

{ #category : 'encoding' }
WebPAlphaEncoder >> contents [
	"The bytes of the chunk ALPH. The first one says that the values are compressed, that no filter was applied, and that none of them was changed. The predictions of the lossless format do the work of a filter."

	| values raw compressed |
	values := self values.
	raw := #[ 0 ] , values.
	compressed := #[ 1 ] , (self compress: values).
	^ compressed size < raw size ifTrue: [ compressed ] ifFalse: [ raw ]
]

{ #category : 'initialization' }
WebPAlphaEncoder >> setRaster: aRaster [

	raster := aRaster
]

{ #category : 'private' }
WebPAlphaEncoder >> values [
	"The alpha of each pixel."

	^ (1 to: raster size) collect: [ :index | (raster pixels at: index) bitShift: -24 ] as: ByteArray
]
