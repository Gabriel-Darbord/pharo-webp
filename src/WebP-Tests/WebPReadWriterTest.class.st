"
I test that the image tools of Pharo know WebP, and that they still know the other formats.
"
Class {
	#name : 'WebPReadWriterTest',
	#superclass : 'TestCase',
	#category : 'WebP-Tests-Core',
	#package : 'WebP-Tests',
	#tag : 'Core'
}

{ #category : 'helpers' }
WebPReadWriterTest >> bytesFrom: aReadWriterClass [
	^ ByteArray streamContents: [ :stream | (aReadWriterClass on: stream) nextPutImage: self form ]
]

{ #category : 'helpers' }
WebPReadWriterTest >> form [
	^ (Form extent: 6 @ 5 depth: 32)
		  fillColor: Color orange;
		  yourself
]

{ #category : 'tests' }
WebPReadWriterTest >> testFileExtension [
	self assert: (ImageReadWriter allTypicalFileExtensions includes: 'webp')
]

{ #category : 'tests' }
WebPReadWriterTest >> testFirstPictureOfAnAnimation [
	self
		assert: (ImageReadWriter formFromStream: WebPTestFiles animation readStream) extent
		equals: 24 @ 20
]

{ #category : 'tests' }
WebPReadWriterTest >> testOtherRiffFiles [
	"A sound file starts with RIFF too."

	| reader |
	reader := WebPReadWriter on: ('RIFF....WAVEfmt ' asByteArray) readStream.
	self deny: reader understandsImageFormat.
	self deny: (WebPReadWriter on: 'RIFF' asByteArray readStream) understandsImageFormat
]

{ #category : 'tests' }
WebPReadWriterTest >> testReadAndWrite [
	self
		assert: (ImageReadWriter formFromStream: (self bytesFrom: WebPReadWriter) readStream) bits
		equals: self form bits
]

{ #category : 'tests' }
WebPReadWriterTest >> testReadersFindTheirFormat [
	{ WebPReadWriter. PNGReadWriter. BMPReadWriter } do: [ :each |
		self
			assert: (ImageReadWriter readerClassFromStream:
					 (ZnPositionableReadStream on: (self bytesFrom: each) readStream))
			equals: each ]
]
