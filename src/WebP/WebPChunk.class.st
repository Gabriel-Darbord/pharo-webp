"
I am one chunk of a WebP file: a name of four characters, a size, and the bytes (RFC 9649, section 2.3).

I do not copy the bytes of the file until somebody asks for my data. My offset is the place of my name in the file, counted from 0. My payload starts eight bytes after it.

	(WebPImage fromFileNamed: 'photo.webp') chunks first fourCC
"
Class {
	#name : 'WebPChunk',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'fourCC',
		'offset',
		'size'
	],
	#category : 'WebP-Container',
	#package : 'WebP',
	#tag : 'Container'
}

{ #category : 'accessing' }
WebPChunk class >> contentNames [
	^ {
		  ('VP8 ' -> 'Lossy image').
		  ('VP8L' -> 'Lossless image').
		  ('VP8X' -> 'Features and canvas').
		  ('ALPH' -> 'Transparency').
		  ('ANIM' -> 'Animation').
		  ('ANMF' -> 'Frame').
		  ('ICCP' -> 'Colour profile').
		  ('EXIF' -> 'EXIF metadata').
		  ('XMP ' -> 'XMP metadata') } asDictionary
]

{ #category : 'instance creation' }
WebPChunk class >> on: aByteArray fourCC: aString offset: anInteger size: aSize [
	^ self new
		  setBytes: aByteArray fourCC: aString offset: anInteger size: aSize;
		  yourself
]

{ #category : 'accessing' }
WebPChunk >> contentName [
	"What the chunk holds, in words for a person (RFC 9649, section 2)."

	^ self class contentNames at: fourCC ifAbsent: [ 'Unknown' ]
]

{ #category : 'accessing' }
WebPChunk >> data [
	"A copy of the payload."

	^ bytes copyFrom: self start to: self stop
]

{ #category : 'accessing' }
WebPChunk >> fileBytes [
	"All the bytes of the file. The payload is between my start and my stop."

	^ bytes
]

{ #category : 'accessing' }
WebPChunk >> fourCC [
	"The four characters that name the chunk, such as 'VP8L', or 'XMP ' with its space."

	^ fourCC
]

{ #category : 'testing' }
WebPChunk >> isNamed: aString [
	^ fourCC = aString
]

{ #category : 'accessing' }
WebPChunk >> offset [
	"The place of the chunk in the file, counted from 0."

	^ offset
]

{ #category : 'printing' }
WebPChunk >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: fourCC;
		nextPutAll: ', ';
		print: size;
		nextPutAll: ' bytes at ';
		print: offset;
		nextPut: $)
]

{ #category : 'initialization' }
WebPChunk >> setBytes: aByteArray fourCC: aString offset: anInteger size: aSize [
	bytes := aByteArray.
	fourCC := aString.
	offset := anInteger.
	size := aSize
]

{ #category : 'accessing' }
WebPChunk >> size [
	"The number of bytes of the payload. The name, the size and the padding do not count."

	^ size
]

{ #category : 'accessing' }
WebPChunk >> start [
	"The index in the file of the first byte of the payload, counted from 1."

	^ offset + 9
]

{ #category : 'accessing' }
WebPChunk >> stop [
	"The index in the file of the last byte of the payload, counted from 1."

	^ offset + 8 + size
]
