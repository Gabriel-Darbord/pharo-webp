"
I am a picture on its way into a file: its width, its height, and a Bitmap with a word for each pixel. The transforms of the writer take one raster and answer another.

	WebPRaster fromForm: (Form extent: 4 @ 3 depth: 32)
"
Class {
	#name : 'WebPRaster',
	#superclass : 'Object',
	#instVars : [
		'pixels',
		'width',
		'height'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'private' }
WebPRaster class >> colorsOf: aForm [
	"For each pixel value the word of 32 bits that has its colour."

	| probe |
	probe := aForm copy: (0 @ 0 extent: 1 @ 1).
	^ (0 to: (1 bitShift: aForm depth) - 1)
		  collect: [ :pixel |
			  probe pixelValueAt: 0 @ 0 put: pixel.
			  (probe colorAt: 0 @ 0) pixelValueForDepth: 32 ]
		  as: Array
]

{ #category : 'instance creation' }
WebPRaster class >> fromForm: aForm [
	"The pixels are copied, whatever the depth of the form is. A form of 16 bits has no transparency, and one of 32 bits has the alpha that is in it. Pharo compresses the bits of its forms when it saves the image, so they are expanded first."

	aForm unhibernate.
	aForm depth <= 8 ifTrue: [ ^ self fromIndexedForm: aForm ].
	^ self pixels: (aForm asFormOfDepth: 32) bits copy width: aForm width height: aForm height
]

{ #category : 'private' }
WebPRaster class >> fromIndexedForm: aForm [
	"Take the colours that the form shows. BitBlt is not used, because it makes the pixel 0 transparent, whatever its colour is. The first pixel is in the highest bits of a word, or in the lowest ones when the depth is negative."

	| depth colors pixels index bits isLittleEndian |
	depth := aForm depth.
	isLittleEndian := aForm isLittleEndian.
	bits := aForm bits.
	colors := self colorsOf: aForm.
	pixels := Bitmap new: aForm width * aForm height.
	index := 0.
	0 to: aForm height - 1 do: [ :y |
			| start |
			start := y * (aForm width * depth + 31 // 32) + 1.
			0 to: aForm width - 1 do: [ :x |
					| word place pixel |
					word := bits at: start + (x * depth bitShift: -5).
					place := x * depth bitAnd: 31.
					isLittleEndian ifFalse: [ place := 32 - depth - place ].
					pixel := (word bitShift: 0 - place) bitAnd: colors size - 1.
					pixels at: (index := index + 1) put: (colors at: pixel + 1) ] ].
	^ self pixels: pixels width: aForm width height: aForm height
]

{ #category : 'instance creation' }
WebPRaster class >> pixels: aBitmap width: aWidth height: aHeight [
	^ self new
		  setPixels: aBitmap width: aWidth height: aHeight;
		  yourself
]

{ #category : 'changing' }
WebPRaster >> clearTransparentPixels [
	"The colour of a pixel that nobody sees costs room. Black costs the least."

	1 to: self size do: [ :index |
		(pixels at: index) < 16r1000000 ifTrue: [ pixels at: index put: 0 ] ]
]

{ #category : 'transparency' }
WebPRaster >> fillSquareAt: aPoint with: aColour [
	"The colour is for a square with nothing visible. Answer the one that was used."

	| red green blue count colour |
	red := green := blue := count := 0.
	self indexesOfSquareAt: aPoint do: [ :index |
		| pixel |
		pixel := pixels at: index.
		pixel >= 16r1000000 ifTrue: [
			count := count + 1.
			red := red + ((pixel bitShift: -16) bitAnd: 255).
			green := green + ((pixel bitShift: -8) bitAnd: 255).
			blue := blue + (pixel bitAnd: 255) ] ].
	colour := count = 0
		          ifTrue: [ aColour ]
		          ifFalse: [ ((red // count) bitShift: 16) + ((green // count) bitShift: 8) + (blue // count) ].
	self indexesOfSquareAt: aPoint do: [ :index |
		(pixels at: index) < 16r1000000 ifTrue: [ pixels at: index put: colour ] ].
	^ colour
]

{ #category : 'testing' }
WebPRaster >> hasAlpha [
	^ (1 to: self size) anySatisfy: [ :index | (pixels at: index) < 16rFF000000 ]
]

{ #category : 'accessing' }
WebPRaster >> height [
	^ height
]

{ #category : 'transparency' }
WebPRaster >> indexesOfSquareAt: aPoint do: aBlock [
	"The squares at the right and at the bottom can be smaller."

	aPoint y to: (aPoint y + 7 min: height - 1) do: [ :y |
		y * width + aPoint x + 1 to: y * width + (aPoint x + 8 min: width) do: aBlock ]
]

{ #category : 'accessing' }
WebPRaster >> pixels [
	^ pixels
]

{ #category : 'converting' }
WebPRaster >> rowsFrom: aRow count: aCount [
	"Some rows, as a raster of its own."

	^ self class
		  pixels: (pixels copyFrom: (aRow - 1) * width + 1 to: (aRow - 1 + aCount) * width)
		  width: width
		  height: aCount
]

{ #category : 'initialization' }
WebPRaster >> setPixels: aBitmap width: aWidth height: aHeight [
	pixels := aBitmap.
	width := aWidth.
	height := aHeight
]

{ #category : 'accessing' }
WebPRaster >> size [
	^ width * height
]

{ #category : 'accessing' }
WebPRaster >> width [
	^ width
]

{ #category : 'converting' }
WebPRaster >> withPixels: aBitmap [
	"The same size with other pixels."

	^ self class pixels: aBitmap width: width height: height
]

{ #category : 'transparency' }
WebPRaster >> withTransparentPixelsFilled [
	"A lossy image spreads the colour of a pixel over its neighbours. So a pixel that nobody sees takes the mean colour of the visible ones in its square of 8 by 8 pixels. In a square with nothing visible, it takes the colour of the square before."

	| result colour |
	result := self withPixels: pixels copy.
	colour := 0.
	0 to: height - 1 by: 8 do: [ :top |
		0 to: width - 1 by: 8 do: [ :left |
			colour := result fillSquareAt: left @ top with: colour ] ].
	^ result
]
