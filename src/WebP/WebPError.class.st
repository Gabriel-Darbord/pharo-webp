"
I say that a WebP file is broken, or that it is no WebP file at all.

My position is the offset in the file, counted from 0, where the reading stopped. It is nil when the error is not about a place in a file.

	[ WebPImage fromBytes: #[ 1 2 3 ] ]
		on: WebPError
		do: [ :error | error messageText ]
"
Class {
	#name : 'WebPError',
	#superclass : 'Error',
	#instVars : [
		'position'
	],
	#category : 'WebP-Container',
	#package : 'WebP',
	#tag : 'Container'
}

{ #category : 'signalling' }
WebPError class >> signal: aString at: anInteger [
	"The position is an offset in the file, counted from 0."

	^ self new
		  position: anInteger;
		  signal: ('{1} (at byte {2})' format: { aString. anInteger })
]

{ #category : 'accessing' }
WebPError >> position [
	^ position
]

{ #category : 'accessing' }
WebPError >> position: anInteger [
	position := anInteger
]
