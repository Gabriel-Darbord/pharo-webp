"
I am a change that the encoder made to the pixels of a lossless image, so that they take less space (RFC 9649, section 4). I undo it, one row after the other, from the first to the last.

Each of my subclasses is one of the four transforms. A file uses each of them at most once, in any order, and they are undone in the opposite order.

	(WebPTransform classForType: 2) new
		width: 2 height: 1;
		invertRow: (Bitmap with: 16rFF102030 with: 16rFF000000) at: 0
"
Class {
	#name : 'WebPTransform',
	#superclass : 'Object',
	#instVars : [
		'width',
		'height'
	],
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'accessing' }
WebPTransform class >> classForType: anInteger [
	"RFC 9649, section 4: the two bits that name a transform."

	^ self allSubclasses detect: [ :each | each type = anInteger ]
]

{ #category : 'accessing' }
WebPTransform class >> type [
	"The number of the transform in a file, or nil for a class that is no transform by itself."

	^ nil
]

{ #category : 'inverting' }
WebPTransform >> invertRow: aBitmap at: aRowIndex [
	"Change the row in place. The first row has the index 0, and the rows come in their order."

	self subclassResponsibility
]

{ #category : 'reading' }
WebPTransform >> readFrom: aLosslessDecoder [
	"Read my parameters. Most of my subclasses have some."
]

{ #category : 'accessing' }
WebPTransform >> storedWidth [
	"The number of pixels of a row before I am undone."

	^ width
]

{ #category : 'initialization' }
WebPTransform >> width: aWidth height: aHeight [
	"The size of the image after I am undone."

	width := aWidth.
	height := aHeight
]
