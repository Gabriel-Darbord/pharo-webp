"
I write a raster as a lossless image (RFC 9649, section 3). WebPLosslessDecoder reads it back with every pixel the same.

There are several ways to prepare the pixels, and which one is the best depends on the picture: a photo wants predictions, and a drawing does not. So I write the image in each way and keep the smallest. For a large image I only do this with some of its rows, and write the whole with the best way.

	(WebPLosslessEncoder on: (WebPRaster fromForm: (Form extent: 16 @ 16 depth: 32) fillWhite)) contents
"
Class {
	#name : 'WebPLosslessEncoder',
	#superclass : 'Object',
	#instVars : [
		'raster'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
WebPLosslessEncoder class >> on: aRaster [
	^ self new
		  setRaster: aRaster;
		  yourself
]

{ #category : 'constants' }
WebPLosslessEncoder class >> sampleSize [
	"With so many pixels or more, the choice is made with a sample."

	^ 131072
]

{ #category : 'constants' }
WebPLosslessEncoder class >> transforms [
	"The ways to prepare the pixels. Each one is a list of transforms, in their order."

	^ {
		  { WebPPaletteWriter }.
		  {  }.
		  { WebPSubtractGreenWriter }.
		  { WebPPredictorWriter }.
		  { WebPSubtractGreenWriter. WebPPredictorWriter. WebPColorWriter } }
]

{ #category : 'writing' }
WebPLosslessEncoder >> contents [
	"The bytes of the chunk VP8L."

	| sample best |
	raster size <= self class sampleSize ifTrue: [
		^ (self possibleTransforms collect: [ :each | self write: raster with: each ])
			  detectMin: [ :each | each size ] ].
	sample := self sample.
	best := self possibleTransforms detectMin: [ :each | (self write: sample with: each) size ].
	^ self write: raster with: best
]

{ #category : 'private' }
WebPLosslessEncoder >> possibleTransforms [
	^ self class transforms select: [ :each | each allSatisfy: [ :transform | transform canApplyTo: raster ] ]
]

{ #category : 'private' }
WebPLosslessEncoder >> sample [
	"Some rows from the middle."

	| count |
	count := self class sampleSize // raster width max: 1.
	^ raster rowsFrom: raster height - count // 2 + 1 count: count
]

{ #category : 'initialization' }
WebPLosslessEncoder >> setRaster: aRaster [
	raster := aRaster
]

{ #category : 'private' }
WebPLosslessEncoder >> write: aRaster with: transforms [
	"RFC 9649, sections 3.4 and 3.8.2: the header, then each transform with a bit before it, a bit that ends them, and the image."

	| writer left |
	writer := WebPBitWriter new.
	writer
		bits: 16r2F count: 8;
		bits: aRaster width - 1 count: 14;
		bits: aRaster height - 1 count: 14;
		boolean: aRaster hasAlpha;
		bits: 0 count: 3.
	left := transforms inject: aRaster into: [ :each :transform | (transform on: writer) apply: each ].
	writer boolean: false.
	(WebPEntropyCodedWriter on: left writer: writer) writeImage.
	^ writer contents
]
