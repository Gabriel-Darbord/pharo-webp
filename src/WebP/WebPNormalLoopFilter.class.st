"
I am the normal loop filter (RFC 6386, section 15.3). I change the luma and the chroma, up to three samples on each side of an edge.

	| samples |
	samples := #[ 100 100 100 100 104 104 104 104 ] copy.
	WebPNormalLoopFilter new
		setPlanes: #( nil ) sharpness: 0;
		setLevel: 20;
		filterMacroblockEdgeOf: samples from: 5 across: 1 along: 8 count: 1.
	samples
"
Class {
	#name : 'WebPNormalLoopFilter',
	#superclass : 'WebPLoopFilter',
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'private' }
WebPNormalLoopFilter >> filterInnerEdgeOf: samples from: start across: across along: along count: count [
	"RFC 6386, section 15.3: subblock_filter. When the samples vary much near the edge, two of them change, otherwise four. The samples p3 to p0 are before the edge, and q0 to q3 after it. When p0 is q0 and p1 is q1, the formulas change nothing."

	| index doubled p0 p1 p2 p3 q0 q1 q2 q3 difference outer change first second third |
	doubled := limit * 2 + 1.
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
		(difference + outer > 0 and: [ difference * 4 + outer <= doubled ]) ifTrue: [
			p2 := samples at: index - (across * 3).
			p3 := samples at: index - (across * 4).
			q2 := samples at: index + (across * 2).
			q3 := samples at: index + (across * 3).
			((difference := p1 - p0) <= interior and: [ 0 - difference <= interior and: [ (difference := q1 - q0) <= interior and: [ 0 - difference <= interior and: [ (difference := p2 - p1) <= interior and: [ 0 - difference <= interior and: [ (difference := q2 - q1) <= interior and: [ 0 - difference <= interior and: [ (difference := p3 - p2) <= interior and: [ 0 - difference <= interior and: [ (difference := q3 - q2) <= interior and: [ 0 - difference <= interior  ] ]  ] ]  ] ]  ] ]  ] ]  ]) ifTrue: [
				((difference := p1 - p0) > threshold or: [ 0 - difference > threshold or: [
					 (difference := q1 - q0) > threshold or: [ 0 - difference > threshold ] ] ])
					ifTrue: [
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
						samples at: index put: ((q0 bitAnd: -256) = 0 ifTrue: [ q0 ] ifFalse: [ q0 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]) ]
					ifFalse: [
						change := (q0 - p0) * 3.
						first := change + 4 bitShift: -3.
						first := first > 15 ifTrue: [ 15 ] ifFalse: [ first < -16 ifTrue: [ -16 ] ifFalse: [ first ] ].
						second := change + 3 bitShift: -3.
						second := second > 15 ifTrue: [ 15 ] ifFalse: [ second < -16 ifTrue: [ -16 ] ifFalse: [ second ] ].
						third := first + 1 bitShift: -1.
						p1 := p1 + third.
						p0 := p0 + second.
						q0 := q0 - first.
						q1 := q1 - third.
						samples at: index - across - across put: ((p1 bitAnd: -256) = 0 ifTrue: [ p1 ] ifFalse: [ p1 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
						samples at: index - across put: ((p0 bitAnd: -256) = 0 ifTrue: [ p0 ] ifFalse: [ p0 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
						samples at: index put: ((q0 bitAnd: -256) = 0 ifTrue: [ q0 ] ifFalse: [ q0 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
						samples at: index + across put: ((q1 bitAnd: -256) = 0 ifTrue: [ q1 ] ifFalse: [ q1 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]) ] ] ].
		index := index + along ]
]

{ #category : 'private' }
WebPNormalLoopFilter >> filterMacroblockEdgeOf: samples from: start across: across along: along count: count [
	"RFC 6386, section 15.3: MBfilter. When the samples vary much near the edge, two of them change, otherwise six. The samples p3 to p0 are before the edge, and q0 to q3 after it. When p0 is q0 and p1 is q1, the formulas change nothing."

	| index doubled p0 p1 p2 p3 q0 q1 q2 q3 difference outer change first second third |
	doubled := (limit + 4) * 2 + 1.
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
		(difference + outer > 0 and: [ difference * 4 + outer <= doubled ]) ifTrue: [
			p2 := samples at: index - (across * 3).
			p3 := samples at: index - (across * 4).
			q2 := samples at: index + (across * 2).
			q3 := samples at: index + (across * 3).
			((difference := p1 - p0) <= interior and: [ 0 - difference <= interior and: [ (difference := q1 - q0) <= interior and: [ 0 - difference <= interior and: [ (difference := p2 - p1) <= interior and: [ 0 - difference <= interior and: [ (difference := q2 - q1) <= interior and: [ 0 - difference <= interior and: [ (difference := p3 - p2) <= interior and: [ 0 - difference <= interior and: [ (difference := q3 - q2) <= interior and: [ 0 - difference <= interior  ] ]  ] ]  ] ]  ] ]  ] ]  ]) ifTrue: [
				((difference := p1 - p0) > threshold or: [ 0 - difference > threshold or: [
					 (difference := q1 - q0) > threshold or: [ 0 - difference > threshold ] ] ])
					ifTrue: [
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
						samples at: index put: ((q0 bitAnd: -256) = 0 ifTrue: [ q0 ] ifFalse: [ q0 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]) ]
					ifFalse: [
						change := p1 - q1.
						change := change > 127 ifTrue: [ 127 ] ifFalse: [ change < -128 ifTrue: [ -128 ] ifFalse: [ change ] ].
						change := (q0 - p0) * 3 + change.
						change := change > 127 ifTrue: [ 127 ] ifFalse: [ change < -128 ifTrue: [ -128 ] ifFalse: [ change ] ].
						first := change * 27 + 63 bitShift: -7.
						second := change * 18 + 63 bitShift: -7.
						third := change * 9 + 63 bitShift: -7.
						p2 := p2 + third.
						p1 := p1 + second.
						p0 := p0 + first.
						q0 := q0 - first.
						q1 := q1 - second.
						q2 := q2 - third.
						samples at: index - (across * 3) put: ((p2 bitAnd: -256) = 0 ifTrue: [ p2 ] ifFalse: [ p2 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
						samples at: index - across - across put: ((p1 bitAnd: -256) = 0 ifTrue: [ p1 ] ifFalse: [ p1 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
						samples at: index - across put: ((p0 bitAnd: -256) = 0 ifTrue: [ p0 ] ifFalse: [ p0 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
						samples at: index put: ((q0 bitAnd: -256) = 0 ifTrue: [ q0 ] ifFalse: [ q0 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
						samples at: index + across put: ((q1 bitAnd: -256) = 0 ifTrue: [ q1 ] ifFalse: [ q1 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]).
						samples at: index + (across * 2) put: ((q2 bitAnd: -256) = 0 ifTrue: [ q2 ] ifFalse: [ q2 < 0 ifTrue: [ 0 ] ifFalse: [ 255 ] ]) ] ] ].
		index := index + along ]
]
