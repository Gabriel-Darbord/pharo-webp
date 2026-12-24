"
I write bits that a WebPBooleanDecoder reads. I am the encoder of RFC 6386, section 7.3, with whole numbers that have no limit in the place of its carry.

	MockWebPBooleanEncoder new bit: 1 probability: 200; bytes
"
Class {
	#name : 'MockWebPBooleanEncoder',
	#superclass : 'Object',
	#instVars : [
		'bottom',
		'range',
		'bitCount'
	],
	#category : 'WebP-Tests-Support',
	#package : 'WebP-Tests',
	#tag : 'Support'
}

{ #category : 'writing' }
MockWebPBooleanEncoder >> bit: aBit probability: probability [
	"The range is cut in two. The bits already written are the bits of a large number."

	| split |
	split := 1 + ((range - 1) * probability bitShift: -8).
	aBit = 0
		ifTrue: [ range := split ]
		ifFalse: [
			bottom := bottom + split.
			range := range - split ].
	[ range < 128 ] whileTrue: [
		range := range * 2.
		bottom := bottom * 2.
		bitCount := bitCount + 1 ]
]

{ #category : 'accessing' }
MockWebPBooleanEncoder >> bytes [
	"The first byte holds the eight bits of the range before any move."

	| missing |
	missing := bitCount negated \\ 8.
	^ ByteArray readHexFrom: ((bottom bitShift: missing) printStringBase: 16 length: bitCount + missing + 8 // 4 padded: true)
]

{ #category : 'initialization' }
MockWebPBooleanEncoder >> initialize [
	super initialize.
	bottom := 0.
	bitCount := 0.
	range := 255
]
