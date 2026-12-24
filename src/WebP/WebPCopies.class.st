"
I am the list of the places in a raster where pixels are not written, but copied from before (RFC 9649, section 3.5.2). Each copy has the index of its first pixel, its length, and its distance as the file gives it: a small number for a pixel nearby, or the number of pixels plus 120.

	WebPCopies new
		addAt: 5 length: 4 distance: 1;
		upTo: 10
			literals: [ :start :stop | start -> stop ]
			copies: [ :position :length :distance | length ]
"
Class {
	#name : 'WebPCopies',
	#superclass : 'Object',
	#instVars : [
		'positions',
		'lengths',
		'distances',
		'count'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'adding' }
WebPCopies >> addAt: aPosition length: aLength distance: aDistanceCode [
	count = positions size ifTrue: [
		positions := positions grownBy: count.
		lengths := lengths grownBy: count.
		distances := distances grownBy: count ].
	count := count + 1.
	positions at: count put: aPosition.
	lengths at: count put: aLength.
	distances at: count put: aDistanceCode
]

{ #category : 'enumerating' }
WebPCopies >> do: aBlock [
	"The block takes the position, the length and the distance code."

	1 to: count do: [ :index |
		aBlock
			value: (positions at: index)
			value: (lengths at: index)
			value: (distances at: index) ]
]

{ #category : 'initialization' }
WebPCopies >> initialize [
	super initialize.
	positions := Array new: 64.
	lengths := Array new: 64.
	distances := Array new: 64.
	count := 0
]

{ #category : 'testing' }
WebPCopies >> isEmpty [
	^ count = 0
]

{ #category : 'accessing' }
WebPCopies >> size [
	^ count
]

{ #category : 'enumerating' }
WebPCopies >> upTo: aSize literals: literalBlock copies: copyBlock [
	"Go through a raster of this size in order. The first block takes the start and the stop of the pixels between two copies, and the second one takes a copy."

	| start |
	start := 1.
	self do: [ :position :length :distance |
		start < position ifTrue: [ literalBlock value: start value: position - 1 ].
		copyBlock value: position value: length value: distance.
		start := position + length ].
	start > aSize ifFalse: [ literalBlock value: start value: aSize ]
]
