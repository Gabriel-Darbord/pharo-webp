"
I decode the transparency of a lossy image, which has a chunk of its own (RFC 9649, section 2.7.1.2), and put it in the pixels that are already decoded.

The values are raw, or compressed as the green of a lossless image. When the encoder reduced the number of the values, the file says so, but nothing has to be undone: the values that are there are the ones to use.

	| frame store |
	frame := (WebPImage fromFileNamed: 'sticker.webp') frames first.
	store := WebPPixelStore width: frame width height: frame height startingWith: 0.
	(WebPLossyDecoder on: frame imageChunk) decodeInto: store.
	(WebPAlphaDecoder on: frame alphaChunk) decodeInto: store.
	store bits
"
Class {
	#name : 'WebPAlphaDecoder',
	#superclass : 'Object',
	#instVars : [
		'chunk',
		'filter',
		'isCompressed'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'instance creation' }
WebPAlphaDecoder class >> on: aChunk [
	^ self new
		  setChunk: aChunk;
		  yourself
]

{ #category : 'private' }
WebPAlphaDecoder >> copyWidth: width height: height into: aMerger [
	| row index bytes |
	width * height > (chunk size - 1) ifTrue: [ self signalTruncated ].
	row := Bitmap new: width.
	bytes := chunk fileBytes.
	index := chunk start.
	height timesRepeat: [
		1 to: width do: [ :column | row at: column put: ((bytes at: index + column) bitShift: 8) ].
		index := index + width.
		aMerger nextRow: row ]
]

{ #category : 'decoding' }
WebPAlphaDecoder >> decodeInto: aStore [
	"The store holds all the pixels of the image."

	| merger |
	merger := WebPAlphaMerger on: aStore filter: filter.
	isCompressed
		ifTrue: [
			(WebPLosslessDecoder
				 on: (WebPBitReader on: chunk fileBytes from: chunk start + 1 to: chunk stop)
				 width: aStore width
				 height: aStore height) decodeInto: merger ]
		ifFalse: [ self copyWidth: aStore width height: aStore height into: merger ]
]

{ #category : 'initialization' }
WebPAlphaDecoder >> setChunk: aChunk [
	"RFC 9649, section 2.7.1.2, figure 10: two bits for the compression, two for the filter, and two that say how the values were prepared. The last two bits are reserved."

	| header compression |
	chunk := aChunk.
	chunk size isZero ifTrue: [ self signalTruncated ].
	header := chunk fileBytes at: chunk start.
	compression := header bitAnd: 3.
	compression > 1 ifTrue: [
		WebPError signal: 'The compression of the transparency is unknown' at: chunk offset + 8 ].
	isCompressed := compression = 1.
	filter := (header bitShift: -2) bitAnd: 3
]

{ #category : 'private' }
WebPAlphaDecoder >> signalTruncated [
	WebPTruncatedError signal: 'The transparency of the image ends too early' at: chunk stop
]
