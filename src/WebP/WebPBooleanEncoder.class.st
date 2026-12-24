"
I write the bits of a lossy image with an arithmetic coder (RFC 6386, section 7). Each bit has its own probability to be 0, a number out of 256. WebPBooleanDecoder reads the bits back.

My value holds the bits that are not in the bytes yet, and eight bits that can still change. My range is one less than the range of the RFC.

	WebPBooleanEncoder new
		bit: 1 probability: 200;
		contents
"
Class {
	#name : 'WebPBooleanEncoder',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'position',
		'value',
		'range',
		'bitCount'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'private' }
WebPBooleanEncoder >> addCarry [

	| index |
	index := position.
	[ (bytes at: index) = 255 ] whileTrue: [
			bytes at: index put: 0.
			index := index - 1 ].
	bytes at: index put: (bytes at: index) + 1
]

{ #category : 'writing' }
WebPBooleanEncoder >> bit: aBit probability: probability [
	"RFC 6386, section 7.3: the range is cut in two, and the bit says which part is kept."

	| split |
	split := range * probability bitShift: -8.
	aBit = 0
		ifTrue: [ range := split ]
		ifFalse: [
				value := value + split + 1.
				range := range - split - 1 ].
	range < 127 ifTrue: [
			| shift |
			shift := WebPBooleanDecoder shifts at: range + 1.
			range := (range + 1 bitShift: shift) - 1.
			value := value bitShift: shift.
			bitCount := bitCount + shift.
			bitCount >= 32 ifTrue: [ self flushWord ] ]
]

{ #category : 'writing' }
WebPBooleanEncoder >> boolean: aBoolean [

	self
		bit: (aBoolean
				 ifTrue: [ 1 ]
				 ifFalse: [ 0 ])
		probability: 128
]

{ #category : 'accessing' }
WebPBooleanEncoder >> contents [
	"All the bytes. The missing bits of the last one are zeros."

	| missing count last |
	missing := bitCount negated \\ 8.
	count := bitCount + missing + 8 // 8.
	last := value bitShift: missing.
	(last bitShift: count * -8) > 0 ifTrue: [ self addCarry ].
	^ (bytes first: position)
	  , ((count - 1 to: 0 by: -1) collect: [ :index | (last bitShift: index * -8) bitAnd: 255 ] as: ByteArray)
]

{ #category : 'private' }
WebPBooleanEncoder >> flushWord [
	"Four bytes go out. When the value has one bit more than it should, that bit is a carry for the bytes before."

	| word |
	position + 4 > bytes size ifTrue: [ bytes := bytes , (ByteArray new: bytes size) ].
	word := value bitShift: 24 - bitCount.
	word > 16rFFFFFFFF ifTrue: [ self addCarry ].
	bytes at: position + 1 put: ((word bitShift: -24) bitAnd: 255).
	bytes at: position + 2 put: ((word bitShift: -16) bitAnd: 255).
	bytes at: position + 3 put: ((word bitShift: -8) bitAnd: 255).
	bytes at: position + 4 put: (word bitAnd: 255).
	position := position + 4.
	value := value bitAnd: (1 bitShift: bitCount - 24) - 1.
	bitCount := bitCount - 32
]

{ #category : 'initialization' }
WebPBooleanEncoder >> initialize [

	super initialize.
	bytes := ByteArray new: 1024.
	position := 0.
	value := 0.
	range := 254.
	bitCount := 0
]

{ #category : 'writing' }
WebPBooleanEncoder >> literal: anInteger count: aCount [
	"A number of so many bits, the highest first."

	aCount - 1 to: 0 by: -1 do: [ :place | self bit: ((anInteger bitShift: 0 - place) bitAnd: 1) probability: 128 ]
]

{ #category : 'writing' }
WebPBooleanEncoder >> optionalSigned: anInteger count: aCount [
	"A flag that says whether a number follows, which is so when it is not 0, then the number and its sign (RFC 6386, section 9.6)."

	self boolean: anInteger ~= 0.
	anInteger = 0 ifTrue: [ ^ self ].
	self literal: anInteger abs count: aCount.
	self boolean: anInteger < 0
]
