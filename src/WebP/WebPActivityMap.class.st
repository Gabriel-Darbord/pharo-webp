"
I say how much the luma of a picture varies in each macroblock, and put the macroblocks in up to four classes, from the calm ones to the lively ones. The eye sees an error much better where the picture is calm. So each class gets its own quantizer, see WebPLossySegment.

An activity is eight times the logarithm of the variance, in base 2. It is the mean of those of the four quarters, so that a calm quarter next to an edge still counts.

	(WebPActivityMap on: (WebPYuvPicture width: 32 height: 16)) classes
"
Class {
	#name : 'WebPActivityMap',
	#superclass : 'Object',
	#instVars : [
		'picture',
		'columns',
		'rows',
		'activities',
		'centers',
		'classes'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'instance creation' }
WebPActivityMap class >> on: aYuvPicture [

	^ self new
		  setPicture: aYuvPicture;
		  yourself
]

{ #category : 'accessing' }
WebPActivityMap >> activities [

	^ activities
]

{ #category : 'private' }
WebPActivityMap >> activityOf: bytes left: aLeft top: aTop [
	"For a square of 8 by 8 samples. Outside of the picture there is nothing to see."

	| sum squares count width variance |
	width := picture width.
	sum := squares := count := 0.
	aTop to: (aTop + 7 min: picture height - 1) do: [ :line |
		line * width + 1 + aLeft to: line * width + 1 + (aLeft + 7 min: width - 1) do: [ :index |
			| sample |
			sample := bytes at: index.
			sum := sum + sample.
			squares := squares + (sample * sample).
			count := count + 1 ] ].
	count = 0 ifTrue: [ ^ 16 ].
	variance := squares * count - (sum * sum) / (count * count) asFloat.
	^ (variance + 4.0 log: 2) * 8
]

{ #category : 'accessing' }
WebPActivityMap >> centers [
	"The mean activity of each class."

	^ centers
]

{ #category : 'accessing' }
WebPActivityMap >> classes [
	"For each macroblock a number from 0 to 3."

	^ classes
]

{ #category : 'private' }
WebPActivityMap >> findClasses [
	"The method of the k means, on a histogram: each activity goes to the nearest center, and a center moves to the mean of its activities."

	| histogram low high |
	histogram := Array new: 256 withAll: 0.
	activities do: [ :each | histogram at: each + 1 put: (histogram at: each + 1) + 1 ].
	low := (histogram findFirst: [ :each | each > 0 ]) - 1.
	high := (histogram findLast: [ :each | each > 0 ]) - 1.
	centers := #( 1 3 5 7 ) collect: [ :eighths | (high - low) * eighths / 8.0 + low ].
	10 timesRepeat: [ self moveCentersTo: histogram from: low to: high ].
	classes := activities collect: [ :each | (self nearestTo: each) - 1 ]
]

{ #category : 'accessing' }
WebPActivityMap >> mean [
	"The mean activity of the picture."

	^ (activities inject: 0 into: [ :sum :each | sum + each ]) / activities size asFloat
]

{ #category : 'private' }
WebPActivityMap >> measureActivities [

	| bytes |
	bytes := picture planes first.
	activities := ByteArray new: columns * rows.
	0 to: rows - 1 do: [ :row |
		0 to: columns - 1 do: [ :column |
			| sum |
			sum := 0.
			0 to: 3 do: [ :quarter |
				sum := sum + (self
					        activityOf: bytes
					        left: column * 16 + (quarter \\ 2 * 8)
					        top: row * 16 + (quarter // 2 * 8)) ].
			activities at: row * columns + column + 1 put: (sum / 4) rounded ] ]
]

{ #category : 'private' }
WebPActivityMap >> moveCentersTo: aHistogram from: low to: high [
	"A center without any activity stays where it is."

	| sums counts |
	sums := Array new: 4 withAll: 0.
	counts := Array new: 4 withAll: 0.
	low to: high do: [ :value |
		| nearest count |
		nearest := self nearestTo: value.
		count := aHistogram at: value + 1.
		sums at: nearest put: (sums at: nearest) + (value * count).
		counts at: nearest put: (counts at: nearest) + count ].
	centers := (1 to: 4) collect: [ :index |
		           (counts at: index) = 0
			           ifTrue: [ centers at: index ]
			           ifFalse: [ (sums at: index) / (counts at: index) asFloat ] ]
]

{ #category : 'private' }
WebPActivityMap >> nearestTo: anActivity [
	"The index of the nearest center."

	| best |
	best := 1.
	2 to: 4 do: [ :index |
		(anActivity - (centers at: index)) abs < (anActivity - (centers at: best)) abs ifTrue: [ best := index ] ].
	^ best
]

{ #category : 'initialization' }
WebPActivityMap >> setPicture: aYuvPicture [

	picture := aYuvPicture.
	columns := picture width + 15 // 16.
	rows := picture height + 15 // 16.
	self measureActivities.
	self findClasses
]
