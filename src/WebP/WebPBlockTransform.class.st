"
I am a transform that has a parameter for each square block of pixels. The parameters are the pixels of a small image.

	WebPBlockTransform subclasses collect: [ :each | each type ]
"
Class {
	#name : 'WebPBlockTransform',
	#superclass : 'WebPTransform',
	#instVars : [
		'blockBits',
		'blocksPerRow',
		'blocks'
	],
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'private' }
WebPBlockTransform >> parametersFrom: start at: aRowIndex do: aBlock [
	"Evaluate the block for each run of pixels that have the same parameter, with the parameter and the first and the last index of the run. The pixels before the start are left out."

	| blockIndex first stop |
	blockIndex := (aRowIndex bitShift: 0 - blockBits) * blocksPerRow + 1.
	first := start.
	stop := 0.
	[ stop < width ] whileTrue: [
		stop := stop + (1 bitShift: blockBits) min: width.
		first <= stop ifTrue: [
			aBlock value: (blocks at: blockIndex) value: first value: stop.
			first := stop + 1 ].
		blockIndex := blockIndex + 1 ]
]

{ #category : 'reading' }
WebPBlockTransform >> readFrom: aLosslessDecoder [
	| blockSize |
	blockBits := (aLosslessDecoder reader bits: 3) + 2.
	blockSize := 1 bitShift: blockBits.
	blocksPerRow := width + blockSize - 1 bitShift: 0 - blockBits.
	blocks := aLosslessDecoder
		          readSubImageOfWidth: blocksPerRow
		          height: (height + blockSize - 1 bitShift: 0 - blockBits)
]
