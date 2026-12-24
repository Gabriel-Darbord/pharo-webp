"
I am the simple loop filter (RFC 6386, section 15.2). I only change the luma, and two samples at each place of an edge.

	| samples |
	samples := #[ 100 100 100 100 104 104 104 104 ] copy.
	WebPSimpleLoopFilter new
		setPlanes: #( nil ) sharpness: 0;
		setLevel: 20;
		filterInnerEdgeOf: samples from: 5 across: 1 along: 8 count: 1.
	samples
"
Class {
	#name : 'WebPSimpleLoopFilter',
	#superclass : 'WebPLoopFilter',
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'private' }
WebPSimpleLoopFilter >> filterEdgeOf: samples from: start across: across along: along count: count limit: anInteger [
	"RFC 6386, section 15.2: simple_segment."

	| index doubled p0 p1 q0 q1 difference outer change first second |
	doubled := anInteger * 2 + 1.
	index := start.
	1 to: count do: [ :step |
		p0 := samples at: index - across.
		q0 := samples at: index.
		p1 := samples at: index - across - across.
		q1 := samples at: index + across.
		difference := p0 - q0.
		difference < 0 ifTrue: [ difference := 0 - difference ].
		outer := p1 - q1.
		outer < 0 ifTrue: [ outer := 0 - outer ].
		difference * 4 + outer <= doubled ifTrue: [
			change := p1 - q1.
			change := change > 127 ifTrue: [ 127 ] ifFalse: [ change < -128 ifTrue: [ -128 ] ifFalse: [ change ] ].
			change := (q0 - p0) * 3 + change.
			first := change + 4 bitShift: -3.
			first := first > 15 ifTrue: [ 15 ] ifFalse: [ first < -16 ifTrue: [ -16 ] ifFalse: [ first ] ].
			second := change + 3 bitShift: -3.
			second := second > 15 ifTrue: [ 15 ] ifFalse: [ second < -16 ifTrue: [ -16 ] ifFalse: [ second ] ].
			p0 := p0 + second.
			q0 := q0 - first.
			samples at: index - across put: ((p0 bitAnd: -256) = 0 ifTrue: [ p0 ] ifFalse: [ p0 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
			samples at: index put: ((q0 bitAnd: -256) = 0 ifTrue: [ q0 ] ifFalse: [ q0 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]) ].
		index := index + along ]
]

{ #category : 'private' }
WebPSimpleLoopFilter >> filterInnerEdgeOf: samples from: start across: across along: along count: count [
	self filterEdgeOf: samples from: start across: across along: along count: count limit: limit
]

{ #category : 'private' }
WebPSimpleLoopFilter >> filterMacroblockEdgeOf: samples from: start across: across along: along count: count [
	self filterEdgeOf: samples from: start across: across along: along count: count limit: limit + 4
]

{ #category : 'initialization' }
WebPSimpleLoopFilter >> setPlanes: aCollection sharpness: anInteger [
	super setPlanes: { aCollection first } sharpness: anInteger
]
