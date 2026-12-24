"
I am the plane of samples in which the encoder rebuilds the macroblocks, as a decoder does. Next to them I keep the source: the samples of the picture. So I can compute what a prediction misses.

	| plane coefficients |
	plane := WebPCodedPlane columns: 1 size: 16.
	plane startRow: 0.
	plane takeRow: 0 of: (ByteArray new: 256 withAll: 90) width: 16 height: 16.
	plane predict: #dc column: 0 row: 0.
	coefficients := Array new: 16.
	plane transform: (plane startOfLine: 0) into: coefficients at: 0.
	coefficients
"
Class {
	#name : 'WebPCodedPlane',
	#superclass : 'WebPSamplePlane',
	#instVars : [
		'source'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'initialization' }
WebPCodedPlane >> setColumns: aCount size: aSize [

	super setColumns: aCount size: aSize.
	source := ByteArray new: samples size
]

{ #category : 'accessing' }
WebPCodedPlane >> source [

	^ source
]

{ #category : 'rows' }
WebPCodedPlane >> takeRow: aRow of: bytes width: aWidth height: aHeight [
	"Copy the samples of a row of macroblocks into my source. What is outside of the image repeats the last column and the last line."

	0 to: size - 1 do: [ :line |
			| from start |
			from := (aRow * size + line min: aHeight - 1) * aWidth.
			start := self startOfLine: line.
			source
				replaceFrom: start
				to: start + aWidth - 1
				with: bytes
				startingAt: from + 1.
			source from: start + aWidth to: start + self width - 1 put: (bytes at: from + aWidth) ]
]

{ #category : 'residue' }
WebPCodedPlane >> transform: anIndex into: coefficients at: aBase [
	"The cosine transform of the difference between the source and the prediction. It is the inverse of addBlock:of:to: (RFC 6386, section 14.3), whose two passes multiply by 4 and then divide by 8, so the coefficients here are twice those of an orthonormal transform. 5352 and 2217 are the square root of 2 times the cosine and the sine of an eighth of pi, out of 4096. The rows come first, with three bits after the point."

	| index place first second third fourth a b c d |
	index := anIndex.
	place := aBase + 1.
	[ place < (aBase + 17) ] whileTrue: [
			first := (source at: index) - (samples at: index).
			second := (source at: index + 1) - (samples at: index + 1).
			third := (source at: index + 2) - (samples at: index + 2).
			fourth := (source at: index + 3) - (samples at: index + 3).
			a := first + fourth.
			b := second + third.
			c := second - third.
			d := first - fourth.
			coefficients at: place put: (a + b) * 8.
			coefficients at: place + 1 put: (d * 5352 + (c * 2217) + 256 bitShift: -9).
			coefficients at: place + 2 put: (a - b) * 8.
			coefficients at: place + 3 put: (d * 2217 - (c * 5352) + 256 bitShift: -9).
			index := index + stride.
			place := place + 4 ].
	place := aBase + 1.
	[ place < (aBase + 5) ] whileTrue: [
			first := coefficients at: place.
			second := coefficients at: place + 4.
			third := coefficients at: place + 8.
			fourth := coefficients at: place + 12.
			a := first + fourth.
			b := second + third.
			c := second - third.
			d := first - fourth.
			coefficients at: place put: (a + b + 8 bitShift: -4).
			coefficients at: place + 4 put: (d * 5352 + (c * 2217) + 32768 bitShift: -16).
			coefficients at: place + 8 put: (a - b + 8 bitShift: -4).
			coefficients at: place + 12 put: (d * 2217 - (c * 5352) + 32768 bitShift: -16).
			place := place + 1 ]
]
