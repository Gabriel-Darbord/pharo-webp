"
I stand for a WebPLosslessDecoder when a transform reads its parameters: I answer bits and pixels that the test gives.
"
Class {
	#name : 'MockWebPSubImages',
	#superclass : 'Object',
	#instVars : [
		'reader',
		'pixels'
	],
	#category : 'WebP-Tests-Support',
	#package : 'WebP-Tests',
	#tag : 'Support'
}

{ #category : 'initialization' }
MockWebPSubImages >> bits: anInteger pixels: aCollection [
	reader := WebPBitReader on: (WebPTestFiles uint32: anInteger) from: 1 to: 4.
	pixels := Bitmap withAll: aCollection
]

{ #category : 'reading' }
MockWebPSubImages >> readSubImageOfWidth: aWidth height: aHeight [
	^ pixels
]

{ #category : 'accessing' }
MockWebPSubImages >> reader [
	^ reader
]
