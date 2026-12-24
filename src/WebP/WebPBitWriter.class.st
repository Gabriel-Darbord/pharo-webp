"
I write the bits of a lossless image: the lowest bit of each byte comes first (RFC 9649, section 3.1). WebPBitReader reads them back.

My value holds the bits that do not fill four bytes yet. The loop that writes pixels takes my state, works with it, and gives it back.

	WebPBitWriter new
		bits: 5 count: 3;
		contents
"
Class {
	#name : 'WebPBitWriter',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'position',
		'value',
		'bitCount'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'state' }
WebPBitWriter >> bitCount [
	^ bitCount
]

{ #category : 'writing' }
WebPBitWriter >> bits: aValue count: aCount [
	"Write the lowest bits of a number, at most 28 of them."

	value := value + (aValue bitShift: bitCount).
	bitCount := bitCount + aCount.
	bitCount >= 32 ifTrue: [ self flushWord ]
]

{ #category : 'writing' }
WebPBitWriter >> boolean: aBoolean [
	self bits: (aBoolean ifTrue: [ 1 ] ifFalse: [ 0 ]) count: 1
]

{ #category : 'state' }
WebPBitWriter >> bytes [
	^ bytes
]

{ #category : 'writing' }
WebPBitWriter >> code: anEntry [
	"Write a symbol. The entry comes from a WebPPrefixCodeWriter."

	self bits: (anEntry bitShift: -4) count: (anEntry bitAnd: 15)
]

{ #category : 'accessing' }
WebPBitWriter >> contents [
	"All the bytes. The missing bits of the last one are zeros."

	| count result |
	count := bitCount + 7 // 8.
	result := ByteArray new: position + count.
	result replaceFrom: 1 to: position with: bytes startingAt: 1.
	1 to: count do: [ :index |
		result at: position + index put: ((value bitShift: (1 - index) * 8) bitAnd: 255) ].
	^ result
]

{ #category : 'private' }
WebPBitWriter >> flushWord [
	self makeRoomFor: 4.
	bytes uint32AtOffset: position put: (value bitAnd: 16rFFFFFFFF).
	position := position + 4.
	value := value bitShift: -32.
	bitCount := bitCount - 32
]

{ #category : 'initialization' }
WebPBitWriter >> initialize [
	super initialize.
	bytes := ByteArray new: 1024.
	position := 0.
	value := 0.
	bitCount := 0
]

{ #category : 'state' }
WebPBitWriter >> makeRoomFor: aCount [
	"Have room for so many bytes more."

	| larger |
	position + aCount + 8 <= bytes size ifTrue: [ ^ self ].
	larger := ByteArray new: (bytes size * 2 max: position + aCount + 8).
	larger replaceFrom: 1 to: position with: bytes startingAt: 1.
	bytes := larger
]

{ #category : 'state' }
WebPBitWriter >> position [
	"The number of bytes that are written."

	^ position
]

{ #category : 'accessing' }
WebPBitWriter >> size [
	"The number of bits."

	^ position * 8 + bitCount
]

{ #category : 'state' }
WebPBitWriter >> waitingBits [
	"The bits that are not in the bytes yet."

	^ value
]

{ #category : 'state' }
WebPBitWriter >> waitingBits: anInteger bitCount: aCount position: anIndex [
	value := anInteger.
	bitCount := aCount.
	position := anIndex
]
