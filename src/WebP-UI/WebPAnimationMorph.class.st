"
I play a WebP animation in the world of Pharo. A picture that is larger than me is drawn smaller.

I take one frame at a step. So an animation whose frames need more time than they have plays slowly, and the world still answers.

	(WebPAnimationMorph on: (WebPImage fromFileNamed: 'animation.webp')) openInWindow
"
Class {
	#name : 'WebPAnimationMorph',
	#superclass : 'Morph',
	#instVars : [
		'image',
		'player',
		'picture',
		'scaledPicture',
		'dueAt',
		'runs',
		'isPlaying'
	],
	#category : 'WebP-UI-Morphs',
	#package : 'WebP-UI',
	#tag : 'Morphs'
}

{ #category : 'instance creation' }
WebPAnimationMorph class >> on: aWebPImage [
	^ self new
		  image: aWebPImage;
		  yourself
]

{ #category : 'drawing' }
WebPAnimationMorph >> drawOn: aCanvas [
	| form |
	form := self scaledPicture ifNil: [ ^ self ].
	aCanvas
		clipBy: self innerBounds
		during: [ :canvas |
			canvas translucentImage: form at: self innerBounds center - (form extent // 2) ]
]

{ #category : 'accessing' }
WebPAnimationMorph >> image [
	^ image
]

{ #category : 'accessing' }
WebPAnimationMorph >> image: aWebPImage [
	image := aWebPImage.
	player := aWebPImage player.
	self extent: aWebPImage extent.
	self play
]

{ #category : 'initialization' }
WebPAnimationMorph >> initialize [
	super initialize.
	runs := 0.
	isPlaying := false.
	self
		color: Color transparent;
		hResizing: #spaceFill;
		vResizing: #spaceFill
]

{ #category : 'playing' }
WebPAnimationMorph >> isPlaying [
	^ isPlaying
]

{ #category : 'playing' }
WebPAnimationMorph >> moveToNext [
	player atEnd ifTrue: [
		runs := runs + 1.
		(image frames size = 1 or: [ image loopCount > 0 and: [ runs >= image loopCount ] ])
			ifTrue: [ ^ self stop ].
		player reset ].
	player next
]

{ #category : 'accessing' }
WebPAnimationMorph >> picture [
	"The form that is shown now, in its own size."

	^ picture
]

{ #category : 'playing' }
WebPAnimationMorph >> play [
	"Start from the first frame."

	runs := 0.
	player reset.
	isPlaying := true.
	self showNextAt: Time millisecondClockValue
]

{ #category : 'accessing' }
WebPAnimationMorph >> player [
	^ player
]

{ #category : 'drawing' }
WebPAnimationMorph >> scaledPicture [
	"The picture in the size of the morph, never larger than it is in the file."

	| scale extent |
	picture ifNil: [ ^ nil ].
	scale := (self width / picture width min: self height / picture height) min: 1.
	extent := (picture extent * scale) rounded max: 1 @ 1.
	(scaledPicture isNotNil and: [ scaledPicture extent = extent ]) ifFalse: [
		scaledPicture := scale = 1
			                 ifTrue: [ picture ]
			                 ifFalse: [ picture scaledToSize: extent ] ].
	^ scaledPicture
]

{ #category : 'playing' }
WebPAnimationMorph >> showNextAt: milliseconds [
	"A broken frame ends the animation. The last good picture stays."

	[ self moveToNext ]
		on: WebPError
		do: [ self stop ].
	isPlaying ifFalse: [ ^ self ].
	picture := player form.
	scaledPicture := nil.
	dueAt := milliseconds + player frame shownTime.
	self changed
]

{ #category : 'stepping and presenter' }
WebPAnimationMorph >> step [
	self stepAt: Time millisecondClockValue
]

{ #category : 'stepping and presenter' }
WebPAnimationMorph >> stepAt: milliseconds [
	"The clock of Pharo starts again at 0 from time to time, so a frame that is due very late is shown now."

	(isPlaying and: [ milliseconds >= dueAt or: [ dueAt - milliseconds > player frame shownTime ] ])
		ifTrue: [ self showNextAt: milliseconds ]
]

{ #category : 'stepping and presenter' }
WebPAnimationMorph >> stepTime [
	^ 10
]

{ #category : 'stepping and presenter' }
WebPAnimationMorph >> stop [
	"The picture that is shown now stays."

	isPlaying := false
]

{ #category : 'stepping and presenter' }
WebPAnimationMorph >> wantsSteps [
	^ true
]
