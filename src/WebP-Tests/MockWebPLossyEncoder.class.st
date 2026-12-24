"
I act as if the first partition had a smaller largest size than the format allows. Only a picture of many million pixels comes near the real one, and no test can wait for it.

	(MockWebPLossyEncoder on: (WebPYuvPicture width: 160 height: 160))
		largestFirstPartition: 2300;
		contents
"
Class {
	#name : 'MockWebPLossyEncoder',
	#superclass : 'WebPLossyEncoder',
	#instVars : [
		'largestFirstPartition'
	],
	#category : 'WebP-Tests-Support',
	#package : 'WebP-Tests',
	#tag : 'Support'
}

{ #category : 'private' }
MockWebPLossyEncoder >> largestFirstPartition [

	^ largestFirstPartition
]

{ #category : 'accessing' }
MockWebPLossyEncoder >> largestFirstPartition: anInteger [

	largestFirstPartition := anInteger
]
