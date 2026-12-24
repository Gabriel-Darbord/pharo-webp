"
I hold the samples of one row of macroblocks, for the luma or for one of the two chromas, while the loop filter smooths them. Above them I keep the last eight lines of the row before: the filter still changes three of them, and the lines that wait for their neighbours below are not yet turned into pixels.

	| plane |
	plane := WebPSamplePlane columns: 1 size: 8.
	(WebPFilteredPlane columns: 1 size: 8)
		takeRowFrom: plane;
		startOfLine: 0
"
Class {
	#name : 'WebPFilteredPlane',
	#superclass : 'Object',
	#instVars : [
		'samples',
		'stride',
		'size'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'instance creation' }
WebPFilteredPlane class >> columns: aCount size: aSize [
	^ self new
		  setColumns: aCount size: aSize;
		  yourself
]

{ #category : 'constants' }
WebPFilteredPlane class >> linesAbove [
	^ 8
]

{ #category : 'accessing' }
WebPFilteredPlane >> samples [
	^ samples
]

{ #category : 'initialization' }
WebPFilteredPlane >> setColumns: aCount size: aSize [
	size := aSize.
	stride := aCount * aSize.
	samples := ByteArray new: (aSize + self class linesAbove) * stride
]

{ #category : 'accessing' }
WebPFilteredPlane >> size [
	^ size
]

{ #category : 'accessing' }
WebPFilteredPlane >> startOfLine: aLine [
	"The index of the first sample of a line of the row. The lines from -8 to -1 are those above it."

	^ (aLine + self class linesAbove) * stride + 1
]

{ #category : 'accessing' }
WebPFilteredPlane >> stride [
	^ stride
]

{ #category : 'rows' }
WebPFilteredPlane >> takeRowFrom: aSamplePlane [
	"Copy the new row. The last lines of the old one move above it."

	samples
		replaceFrom: 1
		to: self class linesAbove * stride
		with: samples
		startingAt: size * stride + 1.
	0 to: size - 1 do: [ :line |
		| start |
		start := self startOfLine: line.
		samples
			replaceFrom: start
			to: start + stride - 1
			with: aSamplePlane samples
			startingAt: (aSamplePlane startOfLine: line) ]
]
