"
I read the bits of a lossy image, which are written with an arithmetic coder (RFC 6386, section 7). Each bit has its own probability to be 0, a number out of 256.

My value holds some bits that are loaded in advance, and bitCount says how many. My range is one less than the range of the RFC. When the data ends too early, I read zeros and I remember it: ask isPastEnd from time to time.

	(WebPBooleanDecoder on: #[ 16r9A 16r02 ] from: 1 to: 2) bit: 128
"
Class {
	#name : 'WebPBooleanDecoder',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'position',
		'limit',
		'value',
		'range',
		'bitCount',
		'pastEnd'
	],
	#classVars : [
		'Shifts'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'class initialization' }
WebPBooleanDecoder class >> initialize [
	"For each range less one, how many bits it has to move to the left until it has eight of them again."

	Shifts := (0 to: 255) collect: [ :less |
		          | range shift |
		          range := less + 1.
		          shift := 0.
		          [ range < 128 ] whileTrue: [
			          range := range * 2.
			          shift := shift + 1 ].
		          shift ] as: ByteArray
]

{ #category : 'instance creation' }
WebPBooleanDecoder class >> on: aByteArray from: start to: stop [
	^ self new
		  setBytes: aByteArray from: start to: stop;
		  yourself
]

{ #category : 'constants' }
WebPBooleanDecoder class >> shifts [
	"For each range less one, how many bits it has to move to the left until it has eight of them again."

	^ Shifts
]

{ #category : 'reading' }
WebPBooleanDecoder >> bit: probability [
	"Answer 0 or 1. The probability is the one of a 0, out of 256 (RFC 6386, section 7.3)."

	| split high shift |
	bitCount < 0 ifTrue: [ self load ].
	split := range * probability bitShift: -8.
	high := split + 1 bitShift: bitCount.
	value >= high
		ifTrue: [
			value := value - high.
			range := range - split - 1.
			shift := Shifts at: range + 1.
			range := (range + 1 bitShift: shift) - 1.
			bitCount := bitCount - shift.
			^ 1 ]
		ifFalse: [
			shift := Shifts at: split + 1.
			range := (split + 1 bitShift: shift) - 1.
			bitCount := bitCount - shift.
			^ 0 ]
]

{ #category : 'errors' }
WebPBooleanDecoder >> checkEnd [
	pastEnd ifTrue: [
		WebPTruncatedError signal: 'The data of the image ends too early' at: limit ]
]

{ #category : 'reading' }
WebPBooleanDecoder >> flag [
	"A bit whose two values have the same probability."

	^ (self bit: 128) = 1
]

{ #category : 'testing' }
WebPBooleanDecoder >> isPastEnd [
	"Whether bits were needed that are not in the data."

	^ pastEnd
]

{ #category : 'reading' }
WebPBooleanDecoder >> literal: aCount [
	"A number of so many bits, the highest first (RFC 6386, section 7.3)."

	| result |
	result := 0.
	aCount timesRepeat: [ result := result * 2 + (self bit: 128) ].
	^ result
]

{ #category : 'private' }
WebPBooleanDecoder >> load [
	"Near the end, the bytes are loaded one by one, so that pastEnd is right.

	What is left of my value has at most eight bits here, as it is smaller than my range. Data that no encoder writes can break this rule: data that starts with 255. So the bits above are cut off, otherwise my value would grow with each byte. libwebp cuts them off too, but it loads 24 or 56 bits at once, and its pixels for such data depend on that."

	value := value bitAnd: 255.
	position + 3 <= limit ifTrue: [
		value := (value bitShift: 32) + ((bytes at: position) bitShift: 24)
		         + ((bytes at: position + 1) bitShift: 16) + ((bytes at: position + 2) bitShift: 8)
		         + (bytes at: position + 3).
		position := position + 4.
		bitCount := bitCount + 32.
		^ self ].
	value := value bitShift: 8.
	bitCount := bitCount + 8.
	position <= limit
		ifTrue: [ value := value + (bytes at: position) ]
		ifFalse: [ pastEnd := true ].
	position := position + 1
]

{ #category : 'reading' }
WebPBooleanDecoder >> optionalSigned: aCount [
	"A flag says whether a number follows. Its sign comes after it (RFC 6386, section 9.6). Without a number, answer nil."

	| result |
	self flag ifFalse: [ ^ nil ].
	result := self literal: aCount.
	^ self flag ifTrue: [ result negated ] ifFalse: [ result ]
]

{ #category : 'initialization' }
WebPBooleanDecoder >> setBytes: aByteArray from: start to: stop [
	bytes := aByteArray.
	position := start.
	limit := stop.
	value := 0.
	range := 254.
	bitCount := -8.
	pastEnd := false
]
