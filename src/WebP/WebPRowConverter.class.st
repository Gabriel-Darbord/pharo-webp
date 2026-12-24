"
I turn the lines of luma and chroma of a lossy image into rows of pixels.

There is one sample of each chroma for four pixels. RFC 9649 does not say how to spread them, and I do it as libwebp does by default: each pixel takes nine sixteenths of the nearest sample, three of the two next to it, and one of the last (libwebp calls it fancy upsampling). The colours come from the formulas of its file yuv.h. So the pixels are the same as in the programs that use libwebp.

I keep the two chromas in one number, 16 bits apart, to compute them together.

	| planes |
	planes := #( 16 8 8 ) collect: [ :size |
		          | plane |
		          plane := WebPFilteredPlane columns: 1 size: size.
		          plane samples atAllPut: 128.
		          plane ].
	(WebPRowConverter width: 16 height: 16 planes: planes) rowAt: 0 firstLine: 0
"
Class {
	#name : 'WebPRowConverter',
	#superclass : 'Object',
	#instVars : [
		'width',
		'chromaHeight',
		'luma',
		'chromaU',
		'chromaV',
		'row',
		'lumas',
		'redsOfV',
		'greensOfU',
		'greensOfV',
		'bluesOfU',
		'reds',
		'greens',
		'blues'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'instance creation' }
WebPRowConverter class >> width: aWidth height: aHeight planes: anArray [
	"The planes are the luma, then the two chromas."

	^ self new
		  setWidth: aWidth height: aHeight planes: anArray;
		  yourself
]

{ #category : 'private' }
WebPRowConverter >> convert: lumaStart near: nearStart far: farStart [
	"libwebp, upsampling.c: UPSAMPLE_FUNC, for one line. The near line of chroma is the one that belongs to the line of pixels, and the far one is on its other side.

	Between two columns of chroma there are two pixels. Both need the sum of the four samples around them, and each adds twice the two samples that are at the same distance of it. What pixelOf:luma: does is written out here, because this is done for every pixel."

	| ys us vs nearLeft farLeft nearRight farRight sum near far chroma index u v light |
	ys := luma samples.
	us := chromaU samples.
	vs := chromaV samples.
	near := nearStart.
	far := farStart.
	nearLeft := (us at: near) + ((vs at: near) bitShift: 16).
	farLeft := (us at: far) + ((vs at: far) bitShift: 16).
	self put: nearLeft * 3 + farLeft luma: (ys at: lumaStart) at: 1.
	index := 2.
	1 to: width - 1 // 2 do: [ :column |
		near := near + 1.
		far := far + 1.
		nearRight := (us at: near) + ((vs at: near) bitShift: 16).
		farRight := (us at: far) + ((vs at: far) bitShift: 16).
		sum := nearLeft + nearRight + farLeft + farRight + 16r80008.
		chroma := (sum + ((nearRight + farLeft) * 2) bitShift: -3) + nearLeft bitShift: -1.
		u := (chroma bitAnd: 255) + 1.
		v := (chroma bitShift: -16) + 1.
		light := lumas at: (ys at: lumaStart + index - 1) + 1.
		row at: index put: (reds at: (light + (redsOfV at: v) bitShift: -6))
			+ (greens at: (light + (greensOfU at: u) + (greensOfV at: v) bitShift: -6))
			+ (blues at: (light + (bluesOfU at: u) bitShift: -6)).
		chroma := (sum + ((nearLeft + farRight) * 2) bitShift: -3) + nearRight bitShift: -1.
		u := (chroma bitAnd: 255) + 1.
		v := (chroma bitShift: -16) + 1.
		light := lumas at: (ys at: lumaStart + index) + 1.
		row at: index + 1 put: (reds at: (light + (redsOfV at: v) bitShift: -6))
			+ (greens at: (light + (greensOfU at: u) + (greensOfV at: v) bitShift: -6))
			+ (blues at: (light + (bluesOfU at: u) bitShift: -6)).
		index := index + 2.
		nearLeft := nearRight.
		farLeft := farRight ].
	width even ifTrue: [
		self put: nearLeft * 3 + farLeft luma: (ys at: lumaStart + width - 1) at: width ]
]

{ #category : 'initialization' }
WebPRowConverter >> makeTables [
	"libwebp, yuv.h: VP8YUVToR, VP8YUVToG and VP8YUVToB. The products have 14 bits after the point, and 8 of them are cut at once.

	A component is the sum of two or three numbers, divided by 64 and kept between 0 and 255. The table that does the last step starts at -300, so 301 times 64 is added to the luma to make an index."

	| clip |
	lumas := (0 to: 255) collect: [ :y | (y * 19077 bitShift: -8) + (301 * 64) ].
	redsOfV := (0 to: 255) collect: [ :v | (v * 26149 bitShift: -8) - 14234 ].
	greensOfU := (0 to: 255) collect: [ :u | 8708 - (u * 6419 bitShift: -8) ].
	greensOfV := (0 to: 255) collect: [ :v | 0 - (v * 13320 bitShift: -8) ].
	bluesOfU := (0 to: 255) collect: [ :u | (u * 33050 bitShift: -8) - 17685 ].
	clip := (-300 to: 599) collect: [ :each | (each max: 0) min: 255 ].
	reds := clip collect: [ :each | (each bitShift: 16) + 16rFF000000 ].
	greens := clip collect: [ :each | each bitShift: 8 ].
	blues := clip
]

{ #category : 'private' }
WebPRowConverter >> pixelOf: chroma luma: y [
	"The bits of V that the divisions left between the two chromas are cut here, as in libwebp."

	| u v light |
	u := (chroma bitAnd: 255) + 1.
	v := (chroma bitShift: -16) + 1.
	light := lumas at: y + 1.
	^ (reds at: (light + (redsOfV at: v) bitShift: -6))
	  + (greens at: (light + (greensOfU at: u) + (greensOfV at: v) bitShift: -6))
	  + (blues at: (light + (bluesOfU at: u) bitShift: -6))
]

{ #category : 'private' }
WebPRowConverter >> put: chromas luma: y at: anIndex [
	"The first and the last pixels have chroma on one side only."

	row at: anIndex put: (self pixelOf: (chromas + 16r20002 bitShift: -2) luma: y)
]

{ #category : 'converting' }
WebPRowConverter >> rowAt: aLine firstLine: aFirstLine [
	"Answer the pixels of a line. The lines are counted from the top of the image. The first line is the one where the current row of macroblocks starts. The Bitmap is used again for the next line."

	| chroma other chromaStart |
	chroma := aLine // 2.
	other := aLine odd ifTrue: [ chroma + 1 ] ifFalse: [ chroma - 1 ].
	(other between: 0 and: chromaHeight - 1) ifFalse: [ other := chroma ].
	chromaStart := aFirstLine // 2.
	self
		convert: (luma startOfLine: aLine - aFirstLine)
		near: (chromaU startOfLine: chroma - chromaStart)
		far: (chromaU startOfLine: other - chromaStart).
	^ row
]

{ #category : 'initialization' }
WebPRowConverter >> setWidth: aWidth height: aHeight planes: anArray [
	width := aWidth.
	chromaHeight := aHeight + 1 // 2.
	luma := anArray first.
	chromaU := anArray at: 2.
	chromaV := anArray at: 3.
	row := Bitmap new: aWidth.
	self makeTables
]
