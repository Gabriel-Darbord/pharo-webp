"
I test how an animation is played in the world, with a clock of my own.
"
Class {
	#name : 'WebPAnimationMorphTest',
	#superclass : 'TestCase',
	#instVars : [
		'morph'
	],
	#category : 'WebP-Tests-UI',
	#package : 'WebP-Tests',
	#tag : 'UI'
}

{ #category : 'helpers' }
WebPAnimationMorphTest >> positionsAt: times [
	"Start again at 1000, then step at these times."

	morph play; showNextAt: 1000.
	^ times collect: [ :each |
		  morph stepAt: 1000 + each.
		  morph player position ]
]

{ #category : 'running' }
WebPAnimationMorphTest >> setUp [
	super setUp.
	morph := WebPAnimationMorph on: (WebPImage fromBytes: WebPTestFiles animation)
]

{ #category : 'tests' }
WebPAnimationMorphTest >> testBrokenFrameEndsTheAnimation [
	| file image picture |
	file := WebPTestFiles animation.
	image := WebPImage fromBytes: file.
	(image frames at: 3) imageChunk in: [ :chunk |
		file from: chunk start + 5 to: chunk stop put: 255 ].
	morph := WebPAnimationMorph on: image.
	morph showNextAt: 1000.
	picture := morph picture.
	morph stepAt: 2000.
	self deny: morph isPlaying.
	self assert: morph picture identicalTo: picture
]

{ #category : 'tests' }
WebPAnimationMorphTest >> testClockThatStartsAgain [
	self assert: (self positionsAt: #( -900 -899 )) equals: #( 3 3 )
]

{ #category : 'tests' }
WebPAnimationMorphTest >> testDrawing [
	| canvas |
	morph := WebPAnimationMorph on: (WebPImage fromBytes: (WebPWriter bytesOf: (Form extent: 4 @ 4 depth: 32) fillWhite)).
	morph extent: 8 @ 8.
	canvas := FormCanvas extent: 8 @ 8 depth: 32.
	canvas fillColor: Color black.
	morph fullDrawOn: canvas.
	self assert: (canvas form colorAt: 1 @ 1) equals: Color black.
	self assert: (canvas form colorAt: 2 @ 2) equals: Color white.
	self assert: (canvas form colorAt: 6 @ 6) equals: Color black
]

{ #category : 'tests' }
WebPAnimationMorphTest >> testFrameStaysForItsTime [
	"The second frame starts at 1000 here, and stays 50 milliseconds."

	self assert: (self positionsAt: #( 10 49 50 60 149 150 )) equals: #( 2 2 3 3 3 4 )
]

{ #category : 'tests' }
WebPAnimationMorphTest >> testLateStepShowsTheNextFrame [
	self assert: (self positionsAt: #( 5000 10000 )) equals: #( 3 4 )
]

{ #category : 'tests' }
WebPAnimationMorphTest >> testPictureFitsInTheMorph [
	morph extent: 12 @ 50.
	self assert: morph scaledPicture extent equals: 12 @ 10.
	morph extent: 100 @ 100.
	self assert: morph scaledPicture identicalTo: morph picture
]

{ #category : 'tests' }
WebPAnimationMorphTest >> testStartsWithTheFirstFrame [
	self assert: morph isPlaying.
	self assert: morph player position equals: 1.
	self assert: morph picture bits equals: morph image asForm bits.
	self assert: morph extent equals: 24 @ 20
]

{ #category : 'tests' }
WebPAnimationMorphTest >> testStillImageStops [
	morph := WebPAnimationMorph on: (WebPImage fromBytes: WebPTestFiles lossless).
	morph stepAt: Time millisecondClockValue + 1000.
	self deny: morph isPlaying.
	self assert: morph picture isNotNil
]

{ #category : 'tests' }
WebPAnimationMorphTest >> testStopsAfterItsLoops [
	"There are two runs of six frames."

	| last |
	self positionsAt: ((1 to: 10) collect: [ :each | each * 1000 ]).
	self assert: morph isPlaying.
	last := morph picture.
	morph stepAt: 50000.
	self deny: morph isPlaying.
	self assert: morph picture identicalTo: last.
	morph stepAt: 60000.
	self assert: morph picture identicalTo: last
]
