"
I tell which pixels of a raster can be written as a place in the colour cache (RFC 9649, section 3.6.2.3). The cache holds colours that were used before. A colour has one place, which is found with a multiplication.

	(WebPColorCacheWriter bits: 4)
		lookFor: (Bitmap with: 16rFF102030 with: 16rFF102030) size: 2;
		places
"
Class {
	#name : 'WebPColorCacheWriter',
	#superclass : 'Object',
	#instVars : [
		'size',
		'shift',
		'places'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
WebPColorCacheWriter class >> bits: anInteger [
	"A cache with 2 ** anInteger places, or none for 0."

	^ self new
		  setBits: anInteger;
		  yourself
]

{ #category : 'constants' }
WebPColorCacheWriter class >> mostBits [
	"The format allows 11, but libwebp does not go further than 10 and it is hardly ever better."

	^ 10
]

{ #category : 'accessing' }
WebPColorCacheWriter >> bits [
	^ self isOff ifTrue: [ 0 ] ifFalse: [ shift + 32 ]
]

{ #category : 'testing' }
WebPColorCacheWriter >> isOff [
	^ size = 0
]

{ #category : 'searching' }
WebPColorCacheWriter >> lookFor: pixels size: aCount [
	"Every pixel goes through the cache, also the copied ones. The pixel is taken as a signed number, so that its product stays a SmallInteger."

	| colors |
	places := Bitmap new: aCount.
	self isOff ifTrue: [ ^ self ].
	colors := Bitmap new: size.
	1 to: aCount do: [ :index |
		| pixel place |
		pixel := pixels at: index.
		place := ((((pixel bitXor: 16r80000000) - 16r80000000) * 16r1E35A7BD bitAnd: 16rFFFFFFFF) bitShift: shift) + 1.
		(colors at: place) = pixel
			ifTrue: [ places at: index put: place ]
			ifFalse: [ colors at: place put: pixel ] ]
]

{ #category : 'accessing' }
WebPColorCacheWriter >> places [
	"For each pixel of the raster its place in the cache, counted from 1, or 0 when the cache does not have it."

	^ places
]

{ #category : 'initialization' }
WebPColorCacheWriter >> setBits: anInteger [
	shift := anInteger - 32.
	size := anInteger = 0 ifTrue: [ 0 ] ifFalse: [ 1 bitShift: anInteger ]
]

{ #category : 'accessing' }
WebPColorCacheWriter >> size [
	^ size
]
