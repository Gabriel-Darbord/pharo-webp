"
I read the bits of a lossless image: the lowest bit of each byte comes first (RFC 9649, section 3.1).

I keep up to 60 bits in value, so that it stays a SmallInteger. My position is the index of the next byte to load. The loops that decode pixels take my state, work with it, and give it back.

Past the end of the data I answer zeros for a few bytes, and then I signal a WebPTruncatedError. So no loop that reads bits can go on for ever.

	(WebPBitReader on: #[ 2r00000101 ] from: 1 to: 1) bits: 3
"
Class {
	#name : 'WebPBitReader',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'position',
		'limit',
		'value',
		'bitCount'
	],
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'instance creation' }
WebPBitReader class >> on: aByteArray from: start to: stop [
	^ self new
		  setBytes: aByteArray from: start to: stop;
		  yourself
]

{ #category : 'reading' }
WebPBitReader >> bit [
	^ self bits: 1
]

{ #category : 'state' }
WebPBitReader >> bitCount [
	^ bitCount
]

{ #category : 'reading' }
WebPBitReader >> bits: anInteger [
	"Answer the next bits as a number. No field of the format has more than 24 of them."

	| result |
	self refill.
	result := value bitAnd: (1 bitShift: anInteger) - 1.
	self skip: anInteger.
	^ result
]

{ #category : 'state' }
WebPBitReader >> bytes [
	^ bytes
]

{ #category : 'errors' }
WebPBitReader >> checkEnd [
	"Signal an error when bits were read that are not in the data."

	(position - 1) * 8 - bitCount > (limit * 8) ifTrue: [ self signalTruncated ]
]

{ #category : 'reading' }
WebPBitReader >> flag [
	^ (self bits: 1) = 1
]

{ #category : 'private' }
WebPBitReader >> lastBytes [
	"Fewer than four bytes are left. The missing ones are zeros."

	position > (limit + 8) ifTrue: [ self signalTruncated ].
	^ (position to: limit) inject: 0 into: [ :sum :index |
		  sum + ((bytes at: index) bitShift: (index - position) * 8) ]
]

{ #category : 'state' }
WebPBitReader >> limit [
	"The index of the last byte."

	^ limit
]

{ #category : 'state' }
WebPBitReader >> loadedBits [
	"The bits that are loaded and not read yet."

	^ value
]

{ #category : 'state' }
WebPBitReader >> loadedBits: anInteger bitCount: aCount position: anIndex [
	value := anInteger.
	bitCount := aCount.
	position := anIndex
]

{ #category : 'errors' }
WebPBitReader >> offset [
	"The place in the file of the next bit, counted from 0."

	^ (position - 1) * 8 - bitCount // 8 min: limit
]

{ #category : 'state' }
WebPBitReader >> position [
	"The index of the next byte to load."

	^ position
]

{ #category : 'reading' }
WebPBitReader >> refill [
	"Have at least 29 bits in value."

	bitCount > 28 ifTrue: [ ^ self ].
	value := value + ((position + 3 <= limit
		           ifTrue: [ bytes uint32AtOffset: position - 1 ]
		           ifFalse: [ self lastBytes ]) bitShift: bitCount).
	bitCount := bitCount + 32.
	position := position + 4
]

{ #category : 'initialization' }
WebPBitReader >> setBytes: aByteArray from: start to: stop [
	bytes := aByteArray.
	position := start.
	limit := stop.
	value := 0.
	bitCount := 0
]

{ #category : 'errors' }
WebPBitReader >> signal: aString [
	WebPError signal: aString at: self offset
]

{ #category : 'errors' }
WebPBitReader >> signalTruncated [
	WebPTruncatedError signal: 'The data of the image ends too early' at: limit
]

{ #category : 'reading' }
WebPBitReader >> skip: anInteger [
	"Only bits that are loaded can be skipped."

	value := value bitShift: 0 - anInteger.
	bitCount := bitCount - anInteger
]
