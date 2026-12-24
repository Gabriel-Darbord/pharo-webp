"
I run the examples of the class comments. An example is a block of lines that start with a tab. The files that the examples name are in a directory made for the test.
"
Class {
	#name : 'WebPExamplesTest',
	#superclass : 'TestCase',
	#instVars : [
		'directory',
		'windows'
	],
	#category : 'WebP-Tests-Core',
	#package : 'WebP-Tests',
	#tag : 'Core'
}

{ #category : 'helpers' }
WebPExamplesTest >> evaluate: aString in: aClass [
	| code |
	code := aString.
	self files keysDo: [ :name |
		code := code
			        copyReplaceAll: name printString
			        with: (directory / name) fullName printString ].
	^ aClass compiler evaluate: code
]

{ #category : 'helpers' }
WebPExamplesTest >> examplesOf: aClass [
	| examples current |
	examples := OrderedCollection new.
	aClass comment linesDo: [ :line |
		(line beginsWith: String tab)
			ifTrue: [
				current ifNil: [ examples add: (current := OrderedCollection new) ].
				current add: line ]
			ifFalse: [ current := nil ] ].
	^ examples collect: [ :each | String cr join: each ]
]

{ #category : 'helpers' }
WebPExamplesTest >> files [
	^ {
		  ('photo.webp' -> WebPTestFiles lossy).
		  ('drawing.webp' -> WebPTestFiles lossless).
		  ('picture.webp' -> WebPTestFiles lossless).
		  ('sticker.webp' -> WebPTestFiles compressedAlpha).
		  ('animation.webp' -> WebPTestFiles animation) } asDictionary
]

{ #category : 'running' }
WebPExamplesTest >> setUp [
	super setUp.
	directory := FileReference newTempFilePrefix: 'webp' suffix: ''.
	directory ensureCreateDirectory.
	self files keysAndValuesDo: [ :name :bytes |
		directory / name binaryWriteStreamDo: [ :stream | stream nextPutAll: bytes ] ].
	windows := self currentWorld submorphs
]

{ #category : 'running' }
WebPExamplesTest >> tearDown [
	(self currentWorld submorphs copyWithoutAll: windows) do: [ :each | each delete ].
	directory ensureDeleteAll.
	super tearDown
]

{ #category : 'tests' }
WebPExamplesTest >> testExamplesRun [
	#( 'WebP' 'WebP-UI' ) do: [ :package |
		package asPackage definedClasses do: [ :class |
			| examples |
			examples := self examplesOf: class.
			self deny: examples isEmpty description: ('{1} has no example' format: { class name }).
			examples do: [ :each |
				[ self evaluate: each in: class ]
					on: Error
					do: [ :error |
						self fail: ('The example of {1} fails: {2}' format: { class name. error messageText }) ] ] ] ]
]
