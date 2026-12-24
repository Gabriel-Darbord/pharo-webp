"
I hold the samples of one row of macroblocks, for the luma or for one of the two chromas, while they are predicted (RFC 6386, section 12).

Above the row I keep the last line of the row before, and on the left one column for the samples outside of the image. On the right there is room for four samples, which the subblocks of the last macroblock look at. These borders hold the numbers that the RFC gives.

The prediction uses the samples as they were before the loop filter. So the filter works on a copy, which is a WebPFilteredPlane.

	(WebPSamplePlane columns: 1 size: 16)
		startRow: 0;
		predict: 0 column: 0 row: 0;
		samples
"
Class {
	#name : 'WebPSamplePlane',
	#superclass : 'Object',
	#instVars : [
		'samples',
		'stride',
		'size',
		'columns'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'instance creation' }
WebPSamplePlane class >> columns: aCount size: aSize [
	"The size is the number of samples of a macroblock in each direction: 16 for the luma, 8 for the chroma."

	^ self new
		  setColumns: aCount size: aSize;
		  yourself
]

{ #category : 'constants' }
WebPSamplePlane class >> subblockPredictions [
	"The selectors for the modes of a subblock, in the order of RFC 6386, section 8.1: intra_bmode."

	^ #( #predictMean: #predictTrueMotion: #predictVertical: #predictHorizontal: #predictDownLeft:
	     #predictDownRight: #predictVerticalRight: #predictVerticalLeft: #predictHorizontalDown:
	     #predictHorizontalUp: )
]

{ #category : 'residue' }
WebPSamplePlane >> addBlock: aBase of: coefficients to: anIndex [
	"RFC 6386, section 14.3: the inverse of the cosine transform, first on the columns, then on the rows. The result is added to the prediction. The coefficients are set to 0 again."

	| index |
	aBase + 1 to: aBase + 4 do: [ :place |
		| first second third fourth a b c d |
		first := coefficients at: place.
		second := coefficients at: place + 4.
		third := coefficients at: place + 8.
		fourth := coefficients at: place + 12.
		a := first + third.
		b := first - third.
		c := (second * 35468 bitShift: -16) - fourth - (fourth * 20091 bitShift: -16).
		d := second + (second * 20091 bitShift: -16) + (fourth * 35468 bitShift: -16).
		coefficients at: place put: a + d.
		coefficients at: place + 4 put: b + c.
		coefficients at: place + 8 put: b - c.
		coefficients at: place + 12 put: a - d ].
	index := anIndex.
	aBase + 1 to: aBase + 13 by: 4 do: [ :place |
		| first second third fourth a b c d sample |
		first := (coefficients at: place) + 4.
		second := coefficients at: place + 1.
		third := coefficients at: place + 2.
		fourth := coefficients at: place + 3.
		a := first + third.
		b := first - third.
		c := (second * 35468 bitShift: -16) - fourth - (fourth * 20091 bitShift: -16).
		d := second + (second * 20091 bitShift: -16) + (fourth * 35468 bitShift: -16).
		sample := (samples at: index) + (a + d bitShift: -3).
		samples at: index put: ((sample bitAnd: -256) = 0 ifTrue: [ sample ] ifFalse: [ sample < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
		sample := (samples at: index + 1) + (b + c bitShift: -3).
		samples at: index + 1 put: ((sample bitAnd: -256) = 0 ifTrue: [ sample ] ifFalse: [ sample < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
		sample := (samples at: index + 2) + (b - c bitShift: -3).
		samples at: index + 2 put: ((sample bitAnd: -256) = 0 ifTrue: [ sample ] ifFalse: [ sample < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
		sample := (samples at: index + 3) + (a - d bitShift: -3).
		samples at: index + 3 put: ((sample bitAnd: -256) = 0 ifTrue: [ sample ] ifFalse: [ sample < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
		index := index + stride ].
	coefficients from: aBase + 1 to: aBase + 16 put: 0
]

{ #category : 'residue' }
WebPSamplePlane >> addCoefficientsOf: aMacroblock block: aBlock at: anIndex [
	| content |
	content := aMacroblock contents at: aBlock + 1.
	content = 0 ifTrue: [ ^ self ].
	content = 1
		ifTrue: [
			self addFirst: (aMacroblock coefficients at: aBlock * 16 + 1) to: anIndex.
			aMacroblock coefficients at: aBlock * 16 + 1 put: 0 ]
		ifFalse: [ self addBlock: aBlock * 16 of: aMacroblock coefficients to: anIndex ]
]

{ #category : 'macroblocks' }
WebPSamplePlane >> addCoefficientsOf: aMacroblock from: aFirstBlock column: aColumn [
	"Correct the prediction of the blocks, which are numbered row by row."

	| base blocks |
	base := stride + 2 + (aColumn * size).
	blocks := size // 4.
	0 to: blocks - 1 do: [ :y |
		0 to: blocks - 1 do: [ :x |
			self
				addCoefficientsOf: aMacroblock
				block: aFirstBlock + (y * blocks) + x
				at: base + (y * 4 * stride) + (x * 4) ] ]
]

{ #category : 'residue' }
WebPSamplePlane >> addFirst: aCoefficient to: anIndex [
	"When a block has only its first coefficient, all its samples change by the same number."

	| difference |
	difference := aCoefficient + 4 bitShift: -3.
	anIndex to: anIndex + (3 * stride) by: stride do: [ :line |
		line to: line + 3 do: [ :index |
			| sample |
			sample := (samples at: index) + difference.
			samples at: index put: ((sample bitAnd: -256) = 0
					 ifTrue: [ sample ]
					 ifFalse: [ sample < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]) ] ]
]

{ #category : 'accessing' }
WebPSamplePlane >> columns [
	"The number of macroblocks in a row."

	^ columns
]

{ #category : 'private' }
WebPSamplePlane >> copyAboveAt: base [
	base to: base + ((size - 1) * stride) by: stride do: [ :index |
		samples replaceFrom: index to: index + size - 1 with: samples startingAt: base - stride ]
]

{ #category : 'subblocks' }
WebPSamplePlane >> copyAboveRightAt: base [
	"The samples above on the right of the last column of subblocks come from the macroblock above for all four rows. They are copied down, where the next macroblock has nothing yet."

	1 to: 3 do: [ :row |
		samples
			replaceFrom: base + ((row * 4 - 1) * stride) + 16
			to: base + ((row * 4 - 1) * stride) + 19
			with: samples
			startingAt: base - stride + 16 ]
]

{ #category : 'private' }
WebPSamplePlane >> copyLeftAt: base [
	base to: base + ((size - 1) * stride) by: stride do: [ :index |
		samples from: index to: index + size - 1 put: (samples at: index - 1) ]
]

{ #category : 'private' }
WebPSamplePlane >> fill: aByte at: base [
	base to: base + ((size - 1) * stride) by: stride do: [ :index |
		samples from: index to: index + size - 1 put: aByte ]
]

{ #category : 'private' }
WebPSamplePlane >> meanAt: base withAbove: hasAbove withLeft: hasLeft [
	| sum count |
	sum := 0.
	count := 0.
	hasAbove ifTrue: [
		base - stride to: base - stride + size - 1 do: [ :index | sum := sum + (samples at: index) ].
		count := size ].
	hasLeft ifTrue: [
		base - 1 to: base - 1 + ((size - 1) * stride) by: stride do: [ :index |
			sum := sum + (samples at: index) ].
		count := count + size ].
	^ count = 0 ifTrue: [ 128 ] ifFalse: [ sum + (count // 2) // count ]
]

{ #category : 'macroblocks' }
WebPSamplePlane >> predict: aMode column: aColumn row: aRow [
	"RFC 6386, section 12.2: the four modes of a whole macroblock. The mean leaves out what is outside of the image."

	| base |
	base := stride + 2 + (aColumn * size).
	aMode == #dc ifTrue: [
		^ self fill: (self meanAt: base withAbove: aRow > 0 withLeft: aColumn > 0) at: base ].
	aMode == #vertical ifTrue: [ ^ self copyAboveAt: base ].
	aMode == #horizontal ifTrue: [ ^ self copyLeftAt: base ].
	self trueMotionAt: base size: size
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictDownLeft: base [
	"B_LD_PRED"

	| a b c d e f g h row2 row3 row4 |
	a := samples at: base - stride.
	b := samples at: base - stride + 1.
	c := samples at: base - stride + 2.
	d := samples at: base - stride + 3.
	e := samples at: base - stride + 4.
	f := samples at: base - stride + 5.
	g := samples at: base - stride + 6.
	h := samples at: base - stride + 7.
	row2 := base + stride.
	row3 := row2 + stride.
	row4 := row3 + stride.
	samples at: base put: (a + b + b + c + 2 bitShift: -2).
	samples at: row2 put: (samples at: base + 1 put: (b + c + c + d + 2 bitShift: -2)).
	samples at: row3 put: (samples at: row2 + 1 put: (samples at: base + 2 put: (c + d + d + e + 2 bitShift: -2))).
	samples at: row4 put: (samples at: row3 + 1 put: (samples at: row2 + 2 put: (samples at: base + 3 put: (d + e + e + f + 2 bitShift: -2)))).
	samples at: row4 + 1 put: (samples at: row3 + 2 put: (samples at: row2 + 3 put: (e + f + f + g + 2 bitShift: -2))).
	samples at: row4 + 2 put: (samples at: row3 + 3 put: (f + g + g + h + 2 bitShift: -2)).
	samples at: row4 + 3 put: (g + h + h + h + 2 bitShift: -2)
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictDownRight: base [
	"B_RD_PRED"

	| x a b c d i j k l row2 row3 row4 |
	x := samples at: base - stride - 1.
	a := samples at: base - stride.
	b := samples at: base - stride + 1.
	c := samples at: base - stride + 2.
	d := samples at: base - stride + 3.
	i := samples at: base - 1.
	j := samples at: base + stride - 1.
	k := samples at: base + (stride * 2) - 1.
	l := samples at: base + (stride * 3) - 1.
	row2 := base + stride.
	row3 := row2 + stride.
	row4 := row3 + stride.
	samples at: row4 put: (j + k + k + l + 2 bitShift: -2).
	samples at: row3 put: (samples at: row4 + 1 put: (i + j + j + k + 2 bitShift: -2)).
	samples at: row2 put: (samples at: row3 + 1 put: (samples at: row4 + 2 put: (x + i + i + j + 2 bitShift: -2))).
	samples at: base put: (samples at: row2 + 1 put: (samples at: row3 + 2 put: (samples at: row4 + 3 put: (a + x + x + i + 2 bitShift: -2)))).
	samples at: base + 1 put: (samples at: row2 + 2 put: (samples at: row3 + 3 put: (b + a + a + x + 2 bitShift: -2))).
	samples at: base + 2 put: (samples at: row2 + 3 put: (c + b + b + a + 2 bitShift: -2)).
	samples at: base + 3 put: (d + c + c + b + 2 bitShift: -2)
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictHorizontal: base [
	"B_HE_PRED: the column on the left, made smoother."

	| x i j k l row2 row3 row4 |
	x := samples at: base - stride - 1.
	i := samples at: base - 1.
	j := samples at: base + stride - 1.
	k := samples at: base + (stride * 2) - 1.
	l := samples at: base + (stride * 3) - 1.
	row2 := base + stride.
	row3 := row2 + stride.
	row4 := row3 + stride.
	samples at: base + 3 put: (samples at: base + 2 put: (samples at: base + 1 put: (samples at: base put: (x + i + i + j + 2 bitShift: -2)))).
	samples at: row2 + 3 put: (samples at: row2 + 2 put: (samples at: row2 + 1 put: (samples at: row2 put: (i + j + j + k + 2 bitShift: -2)))).
	samples at: row3 + 3 put: (samples at: row3 + 2 put: (samples at: row3 + 1 put: (samples at: row3 put: (j + k + k + l + 2 bitShift: -2)))).
	samples at: row4 + 3 put: (samples at: row4 + 2 put: (samples at: row4 + 1 put: (samples at: row4 put: (k + l + l + l + 2 bitShift: -2))))
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictHorizontalDown: base [
	"B_HD_PRED"

	| x a b c i j k l row2 row3 row4 |
	x := samples at: base - stride - 1.
	a := samples at: base - stride.
	b := samples at: base - stride + 1.
	c := samples at: base - stride + 2.
	i := samples at: base - 1.
	j := samples at: base + stride - 1.
	k := samples at: base + (stride * 2) - 1.
	l := samples at: base + (stride * 3) - 1.
	row2 := base + stride.
	row3 := row2 + stride.
	row4 := row3 + stride.
	samples at: row2 + 2 put: (samples at: base put: (i + x + 1 bitShift: -1)).
	samples at: row3 + 2 put: (samples at: row2 put: (j + i + 1 bitShift: -1)).
	samples at: row4 + 2 put: (samples at: row3 put: (k + j + 1 bitShift: -1)).
	samples at: row4 put: (l + k + 1 bitShift: -1).
	samples at: base + 3 put: (a + b + b + c + 2 bitShift: -2).
	samples at: base + 2 put: (x + a + a + b + 2 bitShift: -2).
	samples at: row2 + 3 put: (samples at: base + 1 put: (i + x + x + a + 2 bitShift: -2)).
	samples at: row3 + 3 put: (samples at: row2 + 1 put: (j + i + i + x + 2 bitShift: -2)).
	samples at: row4 + 3 put: (samples at: row3 + 1 put: (k + j + j + i + 2 bitShift: -2)).
	samples at: row4 + 1 put: (l + k + k + j + 2 bitShift: -2)
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictHorizontalUp: base [
	"B_HU_PRED"

	| i j k l row2 row3 row4 |
	i := samples at: base - 1.
	j := samples at: base + stride - 1.
	k := samples at: base + (stride * 2) - 1.
	l := samples at: base + (stride * 3) - 1.
	row2 := base + stride.
	row3 := row2 + stride.
	row4 := row3 + stride.
	samples at: base put: (i + j + 1 bitShift: -1).
	samples at: row2 put: (samples at: base + 2 put: (j + k + 1 bitShift: -1)).
	samples at: row3 put: (samples at: row2 + 2 put: (k + l + 1 bitShift: -1)).
	samples at: base + 1 put: (i + j + j + k + 2 bitShift: -2).
	samples at: row2 + 1 put: (samples at: base + 3 put: (j + k + k + l + 2 bitShift: -2)).
	samples at: row3 + 1 put: (samples at: row2 + 3 put: (k + l + l + l + 2 bitShift: -2)).
	samples at: row4 + 3 put: (samples at: row4 + 2 put: (samples at: row4 + 1 put: (samples at: row4 put: (samples at: row3 + 2 put: (samples at: row3 + 3 put: l)))))
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictMean: base [
	"B_DC_PRED"

	| sum |
	sum := 4.
	0 to: 3 do: [ :step |
		sum := sum + (samples at: base - stride + step) + (samples at: base + (step * stride) - 1) ].
	sum := sum bitShift: -3.
	base to: base + (3 * stride) by: stride do: [ :line |
		line to: line + 3 do: [ :index | samples at: index put: sum ] ]
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictSubblock: aMode at: anIndex [

	self perform: (self class subblockPredictions at: aMode + 1) with: anIndex
]

{ #category : 'macroblocks' }
WebPSamplePlane >> predictSubblocksOf: aMacroblock column: aColumn [
	"RFC 6386, section 12.3. Each subblock is corrected before the next one is predicted."

	| base modes |
	base := stride + 2 + (aColumn * size).
	self copyAboveRightAt: base.
	modes := aMacroblock subblockModes.
	0 to: 15 do: [ :block |
		| index |
		index := base + ((block bitShift: -2) * 4 * stride) + ((block bitAnd: 3) * 4).
		self predictSubblock: (modes at: block + 1) at: index.
		self addCoefficientsOf: aMacroblock block: block at: index ]
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictTrueMotion: base [
	"B_TM_PRED"

	self trueMotionAt: base size: 4
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictVertical: base [
	"B_VE_PRED: the row above, made smoother."

	| x a b c d e row2 row3 row4 |
	x := samples at: base - stride - 1.
	a := samples at: base - stride.
	b := samples at: base - stride + 1.
	c := samples at: base - stride + 2.
	d := samples at: base - stride + 3.
	e := samples at: base - stride + 4.
	row2 := base + stride.
	row3 := row2 + stride.
	row4 := row3 + stride.
	samples at: row4 put: (samples at: row3 put: (samples at: row2 put: (samples at: base put: (x + a + a + b + 2 bitShift: -2)))).
	samples at: row4 + 1 put: (samples at: row3 + 1 put: (samples at: row2 + 1 put: (samples at: base + 1 put: (a + b + b + c + 2 bitShift: -2)))).
	samples at: row4 + 2 put: (samples at: row3 + 2 put: (samples at: row2 + 2 put: (samples at: base + 2 put: (b + c + c + d + 2 bitShift: -2)))).
	samples at: row4 + 3 put: (samples at: row3 + 3 put: (samples at: row2 + 3 put: (samples at: base + 3 put: (c + d + d + e + 2 bitShift: -2))))
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictVerticalLeft: base [
	"B_VL_PRED"

	| a b c d e f g h row2 row3 row4 |
	a := samples at: base - stride.
	b := samples at: base - stride + 1.
	c := samples at: base - stride + 2.
	d := samples at: base - stride + 3.
	e := samples at: base - stride + 4.
	f := samples at: base - stride + 5.
	g := samples at: base - stride + 6.
	h := samples at: base - stride + 7.
	row2 := base + stride.
	row3 := row2 + stride.
	row4 := row3 + stride.
	samples at: base put: (a + b + 1 bitShift: -1).
	samples at: row3 put: (samples at: base + 1 put: (b + c + 1 bitShift: -1)).
	samples at: row3 + 1 put: (samples at: base + 2 put: (c + d + 1 bitShift: -1)).
	samples at: row3 + 2 put: (samples at: base + 3 put: (d + e + 1 bitShift: -1)).
	samples at: row2 put: (a + b + b + c + 2 bitShift: -2).
	samples at: row4 put: (samples at: row2 + 1 put: (b + c + c + d + 2 bitShift: -2)).
	samples at: row4 + 1 put: (samples at: row2 + 2 put: (c + d + d + e + 2 bitShift: -2)).
	samples at: row4 + 2 put: (samples at: row2 + 3 put: (d + e + e + f + 2 bitShift: -2)).
	samples at: row3 + 3 put: (e + f + f + g + 2 bitShift: -2).
	samples at: row4 + 3 put: (f + g + g + h + 2 bitShift: -2)
]

{ #category : 'subblocks' }
WebPSamplePlane >> predictVerticalRight: base [
	"B_VR_PRED"

	| x a b c d i j k row2 row3 row4 |
	x := samples at: base - stride - 1.
	a := samples at: base - stride.
	b := samples at: base - stride + 1.
	c := samples at: base - stride + 2.
	d := samples at: base - stride + 3.
	i := samples at: base - 1.
	j := samples at: base + stride - 1.
	k := samples at: base + (stride * 2) - 1.
	row2 := base + stride.
	row3 := row2 + stride.
	row4 := row3 + stride.
	samples at: row3 + 1 put: (samples at: base put: (x + a + 1 bitShift: -1)).
	samples at: row3 + 2 put: (samples at: base + 1 put: (a + b + 1 bitShift: -1)).
	samples at: row3 + 3 put: (samples at: base + 2 put: (b + c + 1 bitShift: -1)).
	samples at: base + 3 put: (c + d + 1 bitShift: -1).
	samples at: row4 put: (k + j + j + i + 2 bitShift: -2).
	samples at: row3 put: (j + i + i + x + 2 bitShift: -2).
	samples at: row4 + 1 put: (samples at: row2 put: (i + x + x + a + 2 bitShift: -2)).
	samples at: row4 + 2 put: (samples at: row2 + 1 put: (x + a + a + b + 2 bitShift: -2)).
	samples at: row4 + 3 put: (samples at: row2 + 2 put: (a + b + b + c + 2 bitShift: -2)).
	samples at: row2 + 3 put: (b + c + c + d + 2 bitShift: -2)
]

{ #category : 'accessing' }
WebPSamplePlane >> samples [
	^ samples
]

{ #category : 'initialization' }
WebPSamplePlane >> setColumns: aCount size: aSize [
	columns := aCount.
	size := aSize.
	stride := aCount * aSize + 5.
	samples := ByteArray new: (size + 1) * stride
]

{ #category : 'accessing' }
WebPSamplePlane >> size [
	^ size
]

{ #category : 'accessing' }
WebPSamplePlane >> startOfLine: aLine [
	"The index of the first sample of a line. The first line has the number 0."

	^ (aLine + 1) * stride + 2
]

{ #category : 'rows' }
WebPSamplePlane >> startRow: aRow [
	"RFC 6386, section 12.2 and 12.3: the samples above the image are 127, those on the left are 129. For the four samples on the right of the last macroblock, libwebp repeats the last sample above."

	aRow = 0
		ifTrue: [ samples from: 1 to: stride put: 127 ]
		ifFalse: [
			samples replaceFrom: 1 to: stride with: samples startingAt: size * stride + 1.
			samples at: 1 put: 129.
			samples from: stride - 3 to: stride put: (samples at: stride - 4) ].
	stride + 1 to: size * stride + 1 by: stride do: [ :index | samples at: index put: 129 ]
]

{ #category : 'accessing' }
WebPSamplePlane >> stride [
	^ stride
]

{ #category : 'private' }
WebPSamplePlane >> trueMotionAt: base size: aSize [
	"TM_PRED: the sample above, plus the difference between the left one and the corner."

	| corner |
	corner := samples at: base - stride - 1.
	base to: base + ((aSize - 1) * stride) by: stride do: [ :line |
		| difference |
		difference := (samples at: line - 1) - corner.
		0 to: aSize - 1 do: [ :x |
			| sample |
			sample := (samples at: base - stride + x) + difference.
			samples at: line + x put: ((sample bitAnd: -256) = 0
					 ifTrue: [ sample ]
					 ifFalse: [ sample < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]) ] ]
]

{ #category : 'accessing' }
WebPSamplePlane >> width [
	"The number of samples of a line, without the borders."

	^ columns * size
]
