"
I collect the rows of an image in a Bitmap, one word for each pixel: alpha, red, green and blue, from the highest bits to the lowest. This is what a Form of 32 bits holds.

The size of an image comes from the file, and a broken file can ask for a gigabyte. So I start small, and grow only when rows arrive.

	(WebPPixelStore width: 2 height: 1 startingWith: 100)
		nextRow: (Bitmap with: 16rFFFF0000 with: 16rFF00FF00);
		bits
"
Class {
	#name : 'WebPPixelStore',
	#superclass : 'Object',
	#instVars : [
		'width',
		'size',
		'bits',
		'count'
	],
	#category : 'WebP-Core',
	#package : 'WebP',
	#tag : 'Core'
}

{ #category : 'instance creation' }
WebPPixelStore class >> width: aWidth height: aHeight startingWith: aSize [
	"Have room for so many pixels at first, but not for more than the image has."

	^ self new
		  setWidth: aWidth height: aHeight startingWith: aSize;
		  yourself
]

{ #category : 'accessing' }
WebPPixelStore >> bits [
	"The pixels. Before the last row arrives, there can be more words than pixels."

	^ bits
]

{ #category : 'private' }
WebPPixelStore >> growTo: anInteger [
	| larger |
	larger := Bitmap new: ((bits size * 2 max: anInteger) min: size).
	larger replaceFrom: 1 to: count with: bits startingAt: 1.
	bits := larger
]

{ #category : 'accessing' }
WebPPixelStore >> height [
	^ size // width
]

{ #category : 'adding' }
WebPPixelStore >> nextRow: aBitmap [
	"Copy the pixels of a row from the start of the bitmap."

	count + width > bits size ifTrue: [ self growTo: count + width ].
	bits replaceFrom: count + 1 to: count + width with: aBitmap startingAt: 1.
	count := count + width
]

{ #category : 'initialization' }
WebPPixelStore >> setWidth: aWidth height: aHeight startingWith: aSize [
	width := aWidth.
	size := aWidth * aHeight.
	count := 0.
	bits := Bitmap new: ((aSize max: 65536) min: size)
]

{ #category : 'accessing' }
WebPPixelStore >> width [
	^ width
]
