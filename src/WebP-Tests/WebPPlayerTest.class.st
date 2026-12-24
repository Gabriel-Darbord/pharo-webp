"
I test how the frames of an animation are composed. The checksums are those of the pictures that anim_dump of libwebp 1.6.0 writes for the same file. That program makes the transparent pixels black, so I do the same before I compare.
"
Class {
	#name : 'WebPPlayerTest',
	#superclass : 'TestCase',
	#instVars : [
		'player'
	],
	#category : 'WebP-Tests-Core',
	#package : 'WebP-Tests',
	#tag : 'Core'
}

{ #category : 'helpers' }
WebPPlayerTest >> checksumOf: aForm [
	| cleared |
	cleared := aForm copy: aForm boundingBox.
	cleared bits withIndexDo: [ :pixel :index |
		pixel < 16r1000000 ifTrue: [ cleared bits at: index put: 0 ] ].
	^ WebPTestFiles md5Of: cleared
]

{ #category : 'helpers' }
WebPPlayerTest >> checksums [
	^ #( 'c9c28c971711dda8648859f4edc8754a' '30ea24711aa49120c1a4dd3fc0088246'
	     'faa32f4347c4c092d1c70877eb080458' 'cbd315ee147109e009f80185c366f93a'
	     '26bfedcabc5ee296d8084f63d4e78c6c' '3416bf0619ec751badc0b9c9fd02eace' )
]

{ #category : 'running' }
WebPPlayerTest >> setUp [
	super setUp.
	player := (WebPImage fromBytes: WebPTestFiles animation) player
]

{ #category : 'tests' }
WebPPlayerTest >> testCanvasThatIsTooLarge [
	"The canvas is only asked for when it has fewer pixels than the limit."

	| file image |
	file := WebPTestFiles animation.
	file replaceFrom: 25 to: 30 with: #[ 255 255 255 254 0 0 ] startingAt: 1.
	image := WebPImage fromBytes: file.
	self assert: image extent equals: 16777216 @ 255.
	self should: [ image asForm ] raise: WebPTooLargeError
]

{ #category : 'tests' }
WebPPlayerTest >> testClock [
	"The third frame has no time, and a player gives it 100 milliseconds. One run takes 460, and there are two."

	self assert: player runTime equals: 460.
	#( 0 1 99 1 100 2 149 2 150 3 249 3 250 4 320 5 400 6 459 6 460 1 560 2 919 6 920 6 100000 6 )
		pairsDo: [ :time :index |
			player formAt: time.
			self assert: player position equals: index ].
	self deny: (player isFinishedAt: 919).
	self assert: (player isFinishedAt: 920)
]

{ #category : 'tests' }
WebPPlayerTest >> testEachPictureIsANewForm [
	| first second |
	first := player next.
	second := player next.
	self deny: first identicalTo: second.
	self assert: (self checksumOf: first) equals: self checksums first.
	self assert: player form identicalTo: second.
	self assert: player frame identicalTo: player image frames second
]

{ #category : 'tests' }
WebPPlayerTest >> testFormOfAnAnimationIsItsFirstPicture [
	self assert: (self checksumOf: player image asForm) equals: self checksums first
]

{ #category : 'tests' }
WebPPlayerTest >> testPicturesAreThoseOfLibwebp [
	| checksums times |
	checksums := OrderedCollection new.
	times := OrderedCollection new.
	player do: [ :form :milliseconds |
		checksums add: (self checksumOf: form).
		times add: milliseconds ].
	self assert: checksums asArray equals: self checksums.
	self assert: times asArray equals: #( 100 50 0 70 80 60 ).
	self assert: player atEnd.
	self assert: player next isNil
]

{ #category : 'tests' }
WebPPlayerTest >> testReset [
	player next; next; next.
	player reset.
	self assert: player form isNil.
	self assert: player frame isNil.
	self assert: (self checksumOf: player next) equals: self checksums first
]

{ #category : 'tests' }
WebPPlayerTest >> testSamePictureIsTheSameForm [
	self assert: (player formAt: 10) identicalTo: (player formAt: 90)
]

{ #category : 'tests' }
WebPPlayerTest >> testShowFrame [
	#( 3 6 2 2 ) do: [ :index |
		self
			assert: (self checksumOf: (player showFrame: index))
			equals: (self checksums at: index) ]
]

{ #category : 'tests' }
WebPPlayerTest >> testShowFrameThatIsNotThere [
	"The player stays where it is."

	player showFrame: 2.
	{
		-1.
		0.
		(player image frames size + 1) } do: [ :index |
			self should: [ player showFrame: index ] raise: WebPError.
			self assert: player position equals: 2 ]
]

{ #category : 'tests' }
WebPPlayerTest >> testStillImage [
	| image forms |
	image := WebPImage fromBytes: WebPTestFiles lossless.
	forms := OrderedCollection new.
	image player do: [ :form :milliseconds | forms add: form ].
	self assert: forms size equals: 1.
	self assert: forms first bits equals: image asForm bits
]
