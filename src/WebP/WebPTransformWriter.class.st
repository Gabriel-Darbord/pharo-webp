"
I change the pixels of a raster so that they take less room, and write what the reader needs to undo it (RFC 9649, section 3.5). Each of my subclasses is one transform. WebPTransform and its subclasses undo them.

	(WebPTransformWriter allSubclasses select: [ :each | each subclasses isEmpty ])
		collect: [ :each | each canApplyTo: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite) ]
"
Class {
	#name : 'WebPTransformWriter',
	#superclass : 'Object',
	#instVars : [
		'writer'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'testing' }
WebPTransformWriter class >> canApplyTo: aRaster [
	^ true
]

{ #category : 'instance creation' }
WebPTransformWriter class >> on: aBitWriter [
	^ self new
		  setWriter: aBitWriter;
		  yourself
]

{ #category : 'transforming' }
WebPTransformWriter >> apply: aRaster [
	"Write the transform, and answer the raster that is left to write."

	self subclassResponsibility
]

{ #category : 'initialization' }
WebPTransformWriter >> setWriter: aBitWriter [
	writer := aBitWriter
]

{ #category : 'private' }
WebPTransformWriter >> writeType: anInteger [
	"RFC 9649, section 3.5: a bit that says that a transform follows, then two bits for its type."

	writer
		boolean: true;
		bits: anInteger count: 2
]
