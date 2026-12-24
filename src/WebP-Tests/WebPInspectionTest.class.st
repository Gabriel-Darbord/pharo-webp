"
I test the panes that the inspector shows for WebP files, and the preview of the file browser.
"
Class {
	#name : 'WebPInspectionTest',
	#superclass : 'TestCase',
	#instVars : [
		'directory'
	],
	#category : 'WebP-Tests-UI',
	#package : 'WebP-Tests',
	#tag : 'UI'
}

{ #category : 'helpers' }
WebPInspectionTest >> builder [
	^ SpPresenterBuilder newApplication: SpApplication new
]

{ #category : 'helpers' }
WebPInspectionTest >> file: aString with: aByteArray [
	| file |
	file := directory / aString.
	file binaryWriteStreamDo: [ :stream | stream nextPutAll: aByteArray ].
	^ file
]

{ #category : 'helpers' }
WebPInspectionTest >> rowsOf: aTable [
	^ aTable items collect: [ :each |
		  aTable columns collect: [ :column | (column readObject: each) asString ] as: Array ]
]

{ #category : 'running' }
WebPInspectionTest >> setUp [
	super setUp.
	directory := FileSystem memory root
]

{ #category : 'tests' }
WebPInspectionTest >> testBrokenFileSaysWhatIsWrong [
	| file |
	file := self file: 'cut.webp' with: (WebPTestFiles lossy allButLast: 20).
	#( inspectionWebPPicture: inspectionWebPFrames: inspectionWebPChunks: ) do: [ :each |
		self
			assert: ((file perform: each with: self builder) text includesSubstring: 'announces') ]
]

{ #category : 'tests' }
WebPInspectionTest >> testChunks [
	| file rows |
	file := self file: 'a.webp' with: WebPTestFiles animation.
	rows := self rowsOf: (file inspectionWebPChunks: self builder).
	self assert: (rows first: 2) equals: #( #( 'VP8X' 'Features and canvas' '12' '10' ) #( 'ANIM' 'Animation' '30' '6' ) ).
	self assert: (rows count: [ :each | each first = 'ANMF' ]) equals: 6.
	self assert: (rows collect: [ :each | each third asInteger ]) isSorted
]

{ #category : 'tests' }
WebPInspectionTest >> testChunksOfAStillImage [
	| file |
	file := self file: 'a.webp' with: WebPTestFiles lossless.
	self
		assert: (self rowsOf: (file inspectionWebPChunks: self builder)) first first
		equals: 'VP8L'
]

{ #category : 'tests' }
WebPInspectionTest >> testFrames [
	| file rows |
	file := self file: 'a.webp' with: WebPTestFiles animation.
	rows := self rowsOf: (file inspectionWebPFrames: self builder).
	self assert: rows size equals: 6.
	self assert: rows first equals: #( '1' '(0@0)' '(24@20)' '100' 'lossless' 'true' 'false' )
]

{ #category : 'tests' }
WebPInspectionTest >> testOnlyWebPFilesAreFound [
	self assert: (self file: 'a.webp' with: WebPTestFiles lossy) isWebPFile.
	self assert: (self file: 'noExtension' with: WebPTestFiles animation) isWebPFile.
	self deny: (self file: 'empty.webp' with: #[  ]) isWebPFile.
	self deny: (self file: 'text.webp' with: 'This is only text' asByteArray) isWebPFile.
	self deny: (directory / 'missing.webp') isWebPFile.
	self deny: directory isWebPFile
]

{ #category : 'tests' }
WebPInspectionTest >> testPicture [
	| file |
	file := self file: 'a.webp' with: WebPTestFiles lossy.
	self
		assert: (file inspectionWebPPicture: self builder) image bits
		equals: (WebPImage fromFileNamed: file) asForm bits
]

{ #category : 'tests' }
WebPInspectionTest >> testPictureOfAnAnimationMoves [
	| file |
	file := self file: 'a.webp' with: WebPTestFiles animation.
	self assert: (file inspectionWebPPicture: self builder) morph isPlaying
]

{ #category : 'tests' }
WebPInspectionTest >> testPreview [
	| file |
	file := self file: 'a.webp' with: WebPTestFiles lossless.
	self assert: (WebPFilePreviewer previewerFor: file) equals: WebPFilePreviewer.
	self assert: (WebPFilePreviewer new previewOn: file) image extent equals: (WebPImage fromFileNamed: file) extent
]

{ #category : 'tests' }
WebPInspectionTest >> testPreviewOfOtherFiles [
	| file |
	file := self
		        file: 'a.png'
		        with: (ByteArray streamContents: [ :stream |
				         PNGReadWriter putForm: (Form extent: 2 @ 2 depth: 32) onStream: stream ]).
	self assert: (WebPFilePreviewer previewerFor: file) equals: StFileBrowserPNGPreviewer
]
