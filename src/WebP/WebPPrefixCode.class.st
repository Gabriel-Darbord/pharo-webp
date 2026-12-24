"
I am a canonical prefix code (RFC 9649, section 3.7.2), stored as a table to look up.

The next eight bits of the data are the index in my table. An entry holds the length of the code in its five lowest bits, and above them the symbol, already shifted to its place in a pixel. A code with more than eight bits needs a second look: its first entry then holds 16 plus the number of bits to look at, and the place of a second table.

A code with one symbol takes no bit at all, and its table has one entry.

	(WebPPrefixCode fromLengths: #[ 1 2 2 ] shift: 0)
		nextFrom: (WebPBitReader on: #[ 2r11 ] from: 1 to: 1)
"
Class {
	#name : 'WebPPrefixCode',
	#superclass : 'Object',
	#instVars : [
		'table',
		'mask'
	],
	#category : 'WebP-Lossless',
	#package : 'WebP',
	#tag : 'Lossless'
}

{ #category : 'instance creation' }
WebPPrefixCode class >> fromLengths: aByteArray shift: anInteger [
	"The length at each index is the length of the code of the symbol index - 1. A length of 0 says that the symbol is not used. Answer nil when the lengths make no complete code."

	| code |
	code := self new.
	^ (code setLengths: aByteArray shift: anInteger) ifTrue: [ code ]
]

{ #category : 'constants' }
WebPPrefixCode class >> rootBits [
	"The number of bits of the first look."

	^ 8
]

{ #category : 'instance creation' }
WebPPrefixCode class >> withSymbol: aSymbol shift: anInteger [
	"The code of a single symbol. It takes no bit."

	^ self new
		  setTable: { (aSymbol bitShift: anInteger + 5) };
		  yourself
]

{ #category : 'private - table' }
WebPPrefixCode >> bitsOfTableFor: aLength counts: counts used: used longest: longest [
	"How many bits a second table needs, so that it holds all the codes that start with the same eight bits."

	| length left |
	length := aLength.
	left := (1 bitShift: length - 8) - ((counts at: length + 1) - used).
	[ left > 0 and: [ length < longest ] ] whileTrue: [
		length := length + 1.
		left := left * 2 - (counts at: length + 1) ].
	^ length - 8
]

{ #category : 'private - table' }
WebPPrefixCode >> fillWith: symbols shift: shift counts: counts longest: longest [
	"The codes are given to the symbols in their order. The bits of a code come from the data with the first one lowest, so the key of the table is the code with its bits reversed."

	| rootBits rootSize key next place size root |
	rootBits := longest min: self class rootBits.
	rootSize := 1 bitShift: rootBits.
	self setTable: (Array new: rootSize withAll: 0).
	key := 0.
	next := 1.
	root := -1.
	1 to: longest do: [ :length |
		1 to: (counts at: length + 1) do: [ :count |
			| entry |
			entry := ((symbols at: next) bitShift: shift + 5) + length.
			next := next + 1.
			length <= rootBits
				ifTrue: [ self put: entry from: key step: (1 bitShift: length) size: rootSize ]
				ifFalse: [
					(key bitAnd: 255) = root ifFalse: [
						| bits |
						root := key bitAnd: 255.
						bits := self bitsOfTableFor: length counts: counts used: count - 1 longest: longest.
						size := 1 bitShift: bits.
						place := table size.
						table at: root + 1 put: (place bitShift: 5) + 16 + bits.
						table := table , (Array new: size withAll: 0) ].
					self
						put: entry
						from: place + (key bitShift: -8)
						step: (1 bitShift: length - 8)
						size: place + size ].
			key := self keyAfter: key length: length ] ]
]

{ #category : 'private - table' }
WebPPrefixCode >> keyAfter: aKey length: aLength [
	"Add one to a number whose bits are reversed."

	| step |
	step := 1 bitShift: aLength - 1.
	[ aKey anyMask: step ] whileTrue: [ step := step bitShift: -1 ].
	step = 0 ifTrue: [ ^ aKey ].
	^ (aKey bitAnd: step - 1) + step
]

{ #category : 'accessing' }
WebPPrefixCode >> mask [
	"The mask that gives the first index from the bits."

	^ mask
]

{ #category : 'reading' }
WebPPrefixCode >> nextFrom: aBitReader [
	"Read one symbol. The loop that decodes the pixels does the same without a message."

	| entry length value |
	aBitReader refill.
	value := aBitReader loadedBits.
	entry := table at: (value bitAnd: mask) + 1.
	length := entry bitAnd: 31.
	length > 15 ifTrue: [
		entry := table at:
			         (entry bitShift: -5) + ((value bitShift: -8) bitAnd: (1 bitShift: length - 16) - 1) + 1.
		length := entry bitAnd: 31 ].
	aBitReader skip: length.
	^ entry bitShift: -5
]

{ #category : 'private - table' }
WebPPrefixCode >> put: entry from: start step: step size: size [
	"Each index whose lowest bits are the code gets the entry."

	start + 1 to: size by: step do: [ :index | table at: index put: entry ]
]

{ #category : 'initialization' }
WebPPrefixCode >> setLengths: lengths shift: shift [
	"Answer whether the lengths make a complete code. A single symbol is one, whatever its length is (RFC 9649, section 3.7.2.1.2)."

	| counts longest used room |
	counts := Array new: 16 withAll: 0.
	lengths do: [ :length | counts at: length + 1 put: (counts at: length + 1) + 1 ].
	used := lengths size - counts first.
	used = 0 ifTrue: [ ^ false ].
	used = 1 ifTrue: [
		self setTable: { ((lengths findFirst: [ :length | length > 0 ]) - 1 bitShift: shift + 5) }.
		^ true ].
	counts at: 1 put: 0.
	longest := counts findLast: [ :count | count > 0 ].
	longest := longest - 1.
	room := 1.
	1 to: longest do: [ :length |
		room := room * 2 - (counts at: length + 1).
		room < 0 ifTrue: [ ^ false ] ].
	room = 0 ifFalse: [ ^ false ].
	self fillWith: (self symbolsByLength: lengths counts: counts) shift: shift counts: counts longest: longest.
	^ true
]

{ #category : 'initialization' }
WebPPrefixCode >> setTable: anArray [
	table := anArray.
	mask := anArray size - 1
]

{ #category : 'accessing' }
WebPPrefixCode >> singleEntry [
	"The entry of the only symbol, or nil when there are several symbols."

	^ table size = 1 ifTrue: [ table first ]
]

{ #category : 'private - table' }
WebPPrefixCode >> symbolsByLength: lengths counts: counts [
	"The symbols that are used, the ones with the shortest codes first."

	| places symbols |
	places := Array new: 16 withAll: 1.
	2 to: 16 do: [ :index |
		places at: index put: (places at: index - 1) + (counts at: index - 1) ].
	symbols := Array new: counts sum.
	lengths withIndexDo: [ :length :index |
		length > 0 ifTrue: [
			| place |
			place := places at: length + 1.
			symbols at: place put: index - 1.
			places at: length + 1 put: place + 1 ] ].
	^ symbols
]

{ #category : 'accessing' }
WebPPrefixCode >> table [
	^ table
]
