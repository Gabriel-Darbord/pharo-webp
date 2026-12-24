"
I am the prefix code of one alphabet, made from the number of times that each symbol is used. The more a symbol is used, the fewer bits it takes, and no symbol takes more than 15 bits (RFC 9649, section 3.7.2).

An entry of my table holds the bits of a symbol, ready to be written, times 16, plus their number. WebPPrefixCode reads what I write.

	(WebPPrefixCodeWriter forCounts: #( 10 1 0 3 )) lengths
"
Class {
	#name : 'WebPPrefixCodeWriter',
	#superclass : 'Object',
	#instVars : [
		'lengths',
		'entries'
	],
	#category : 'WebP-Writing',
	#package : 'WebP',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
WebPPrefixCodeWriter class >> forCounts: anArray [
	^ self forCounts: anArray longest: 15
]

{ #category : 'instance creation' }
WebPPrefixCodeWriter class >> forCounts: anArray longest: aLength [
	^ self new
		  setLengths: (self lengthsFor: anArray longest: aLength);
		  yourself
]

{ #category : 'private' }
WebPPrefixCodeWriter class >> lengthsFor: symbols counts: counts size: aSize [
	"The leaves are sorted by their count, and the nodes are made in the order of theirs. So the two smallest ones are always at the start of the two lines."

	| order weights parents leaf node last depths lengths smallest |
	order := (1 to: counts size) asArray sort: [ :a :b |
		         (counts at: a) < (counts at: b) or: [ (counts at: a) = (counts at: b) and: [ a < b ] ] ].
	last := counts size * 2 - 1.
	weights := Array new: last.
	parents := Array new: last withAll: 0.
	order withIndexDo: [ :each :index | weights at: index put: (counts at: each) ].
	leaf := 1.
	node := counts size + 1.
	smallest := [ :index |
	            | taken |
	            taken := (node >= index or: [ leaf <= counts size and: [ (weights at: leaf) <= (weights at: node) ] ])
		                     ifTrue: [ (leaf := leaf + 1) - 1 ]
		                     ifFalse: [ (node := node + 1) - 1 ].
	            parents at: taken put: index.
	            weights at: taken ].
	counts size + 1 to: last do: [ :index |
		weights at: index put: (smallest value: index) + (smallest value: index) ].
	depths := Array new: last withAll: 0.
	last - 1 to: 1 by: -1 do: [ :index | depths at: index put: (depths at: (parents at: index)) + 1 ].
	lengths := Array new: aSize withAll: 0.
	order withIndexDo: [ :each :index | lengths at: (symbols at: each) put: (depths at: index) ].
	^ lengths
]

{ #category : 'private' }
WebPPrefixCodeWriter class >> lengthsFor: counts longest: aLength [
	"The algorithm of Huffman. When a code is too long, the symbols that are used the least are counted as more, and the code is made again. In the end all are counted the same, so the loop ends."

	| symbols least lengths |
	symbols := OrderedCollection new.
	counts withIndexDo: [ :count :index | count > 0 ifTrue: [ symbols add: index ] ].
	symbols size < 3 ifTrue: [
		lengths := ByteArray new: counts size.
		symbols do: [ :each | lengths at: each put: 1 ].
		^ lengths ].
	least := 1.
	[
		lengths := self
			           lengthsFor: symbols
			           counts: (symbols collect: [ :each | (counts at: each) max: least ] as: Array)
			           size: counts size.
		lengths max > aLength ] whileTrue: [ least := least * 2 ].
	^ lengths
]

{ #category : 'private' }
WebPPrefixCodeWriter >> add: aCount of: aLength after: previous to: tokens [
	| left |
	left := aCount.
	aLength = previous ifFalse: [
		tokens add: { aLength. 0. 0 }.
		left := left - 1 ].
	[ left > 2 ] whileTrue: [
		| run |
		run := left min: 6.
		tokens add: { 16. (run - 3). 2 }.
		left := left - run ].
	left timesRepeat: [ tokens add: { aLength. 0. 0 } ]
]

{ #category : 'private' }
WebPPrefixCodeWriter >> addZeros: aCount to: tokens [
	| left |
	left := aCount.
	[ left > 10 ] whileTrue: [
		| run |
		run := left min: 138.
		tokens add: { 18. (run - 11). 7 }.
		left := left - run ].
	left > 2 ifTrue: [
		tokens add: { 17. (left - 3). 3 }.
		^ self ].
	left timesRepeat: [ tokens add: #( 0 0 0 ) ]
]

{ #category : 'accessing' }
WebPPrefixCodeWriter >> entries [
	^ entries
]

{ #category : 'private' }
WebPPrefixCodeWriter >> lengthTokens [
	"Each token is a symbol, then the value and the number of its extra bits. The symbol 16 repeats the last length that is not zero, 17 and 18 repeat zeros."

	| tokens index previous |
	tokens := OrderedCollection new.
	previous := 8.
	index := 1.
	[ index <= lengths size ] whileTrue: [
		| length run |
		length := lengths at: index.
		run := 1.
		[ index + run <= lengths size and: [ (lengths at: index + run) = length ] ]
			whileTrue: [ run := run + 1 ].
		index := index + run.
		length = 0
			ifTrue: [ self addZeros: run to: tokens ]
			ifFalse: [
				self add: run of: length after: previous to: tokens.
				previous := length ] ].
	^ tokens
]

{ #category : 'accessing' }
WebPPrefixCodeWriter >> lengths [
	^ lengths
]

{ #category : 'private' }
WebPPrefixCodeWriter >> makeEntries [
	"RFC 9649, section 3.7.2.1: the codes are given in the order of their lengths, then of their symbols. They are written from their highest bit on, so they are turned round here. A symbol that is alone takes no bit."

	| next result |
	result := Array new: lengths size withAll: 0.
	(lengths count: [ :each | each > 0 ]) < 2 ifTrue: [ ^ result ].
	next := 0.
	1 to: lengths max do: [ :length |
		next := next * 2.
		1 to: lengths size do: [ :index |
			(lengths at: index) = length ifTrue: [
				result at: index put: ((self reverse: next count: length) bitShift: 4) + length.
				next := next + 1 ] ] ].
	^ result
]

{ #category : 'private' }
WebPPrefixCodeWriter >> reverse: anInteger count: aCount [
	| result |
	result := 0.
	0 to: aCount - 1 do: [ :bit |
		result := result * 2 + ((anInteger bitShift: 0 - bit) bitAnd: 1) ].
	^ result
]

{ #category : 'initialization' }
WebPPrefixCodeWriter >> setLengths: aCollection [
	lengths := aCollection.
	entries := self makeEntries
]

{ #category : 'private' }
WebPPrefixCodeWriter >> writeCountOf: tokens on: aBitWriter [
	"The zeros at the end of the alphabet are left out when the number of the tokens takes less room."

	| count bits |
	count := tokens size.
	[ count > 2 and: [ #( 0 17 18 ) includes: (tokens at: count) first ] ] whileTrue: [ count := count - 1 ].
	tokens size - count < 2 ifTrue: [ ^ aBitWriter boolean: false ].
	tokens removeLast: tokens size - count.
	bits := (count - 2) highBit max: 1.
	bits odd ifTrue: [ bits := bits + 1 ].
	aBitWriter
		boolean: true;
		bits: bits - 2 // 2 count: 3;
		bits: count - 2 count: bits
]

{ #category : 'private' }
WebPPrefixCodeWriter >> writeLengthsOn: aBitWriter [
	"RFC 9649, section 3.7.2.1.2: the normal code. The lengths are written with a prefix code of their own."

	| tokens counts code order last |
	tokens := self lengthTokens.
	counts := Array new: 19 withAll: 0.
	tokens do: [ :each | counts at: each first + 1 put: (counts at: each first + 1) + 1 ].
	code := self class forCounts: counts longest: 7.
	order := WebPEntropyCodedImage codeLengthOrder.
	last := (order findLast: [ :symbol | (code lengths at: symbol + 1) > 0 ]) max: 4.
	aBitWriter
		boolean: false;
		bits: last - 4 count: 4.
	1 to: last do: [ :index | aBitWriter bits: (code lengths at: (order at: index) + 1) count: 3 ].
	self writeCountOf: tokens on: aBitWriter.
	tokens do: [ :each |
		aBitWriter
			code: (code entries at: each first + 1);
			bits: each second count: each third ]
]

{ #category : 'writing' }
WebPPrefixCodeWriter >> writeOn: aBitWriter [
	"RFC 9649, section 3.7.2.1: a code with one or two symbols that are bytes has a short form."

	| used |
	used := (1 to: lengths size) select: [ :index | (lengths at: index) > 0 ] thenCollect: [ :index | index - 1 ].
	used ifEmpty: [ used := #( 0 ) ].
	(used size < 3 and: [ used last < 256 ])
		ifTrue: [ self writeSymbols: used on: aBitWriter ]
		ifFalse: [ self writeLengthsOn: aBitWriter ]
]

{ #category : 'private' }
WebPPrefixCodeWriter >> writeSymbols: anArray on: aBitWriter [
	"RFC 9649, section 3.7.2.1.1: the simple code."

	aBitWriter
		boolean: true;
		bits: anArray size - 1 count: 1.
	anArray first < 2
		ifTrue: [
			aBitWriter
				bits: 0 count: 1;
				bits: anArray first count: 1 ]
		ifFalse: [
			aBitWriter
				bits: 1 count: 1;
				bits: anArray first count: 8 ].
	anArray size = 2 ifTrue: [ aBitWriter bits: anArray last count: 8 ]
]
