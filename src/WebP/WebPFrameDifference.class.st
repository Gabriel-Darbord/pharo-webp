"
I tell what changes from one picture of an animation to the next, which is all that has to be written.

There are two ways to write it. The rectangle around the changes can replace what is there. Or it can be blended, and then its pixels that did not change are transparent. The second way only works when all the changed pixels are opaque.

	| before after |
	before := Form extent: 8 @ 8 depth: 32.
	after := before copy: before boundingBox.
	after colorAt: 3 @ 5 put: Color red.
	(WebPFrameDifference
		from: (WebPRaster fromForm: before)
		to: (WebPRaster fromForm: after)) rectangle
"
Class {
	#name : 'WebPFrameDifference',
	#superclass : 'Object',
	#instVars : [
		'before',
		'after',
		'left',
		'top',
		'right',
		'bottom'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
WebPFrameDifference class >> from: aRaster to: anotherRaster [
	^ self new
		  setBefore: aRaster after: anotherRaster;
		  yourself
]

{ #category : 'rasters' }
WebPFrameDifference >> blendedPart [
	"The pixels that did not change are transparent."

	^ self partWith: [ :old :new | old = new ifTrue: [ 0 ] ifFalse: [ new ] ]
]

{ #category : 'testing' }
WebPFrameDifference >> canBlend [
	"Whether each pixel that changes is opaque. The others would be mixed with what is there."

	| old new |
	old := before pixels.
	new := after pixels.
	^ (1 to: after size) allSatisfy: [ :index |
		  | pixel |
		  pixel := new at: index.
		  pixel >= 16rFF000000 or: [ pixel = (old at: index) ] ]
]

{ #category : 'rasters' }
WebPFrameDifference >> changedPart [
	^ self partWith: [ :old :new | new ]
]

{ #category : 'private' }
WebPFrameDifference >> findBounds [
	| old new width |
	old := before pixels.
	new := after pixels.
	width := after width.
	left := width.
	top := after height.
	right := bottom := -1.
	0 to: after height - 1 do: [ :y |
		| start first last |
		start := y * width + 1.
		first := 0.
		[ first < width and: [ (old at: start + first) = (new at: start + first) ] ]
			whileTrue: [ first := first + 1 ].
		first < width ifTrue: [
			last := width - 1.
			[ (old at: start + last) = (new at: start + last) ] whileTrue: [ last := last - 1 ].
			left := left min: first.
			right := right max: last.
			top := top min: y.
			bottom := y ] ].
	bottom < 0 ifTrue: [ left := top := right := bottom := 0 ].
	left := left - (left \\ 2).
	top := top - (top \\ 2)
]

{ #category : 'private' }
WebPFrameDifference >> partWith: aBlock [
	"The block takes the pixel before and the one after."

	| old new part next |
	old := before pixels.
	new := after pixels.
	part := Bitmap new: (right - left + 1) * (bottom - top + 1).
	next := 0.
	top to: bottom do: [ :y |
		y * after width + left + 1 to: y * after width + right + 1 do: [ :index |
			part at: (next := next + 1) put: (aBlock value: (old at: index) value: (new at: index)) ] ].
	^ WebPRaster pixels: part width: right - left + 1 height: bottom - top + 1
]

{ #category : 'accessing' }
WebPFrameDifference >> rectangle [
	"The smallest one around the changes whose corner has even numbers, as the format wants it (RFC 9649, section 2.7.1.1). When nothing changes it has one pixel."

	^ left @ top corner: right + 1 @ (bottom + 1)
]

{ #category : 'initialization' }
WebPFrameDifference >> setBefore: aRaster after: anotherRaster [
	before := aRaster.
	after := anotherRaster.
	self findBounds
]
