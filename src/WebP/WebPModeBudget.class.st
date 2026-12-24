"
I watch how many bits the modes of the macroblocks take. They are all in the first partition of the image, which has a largest size (RFC 6386, section 9.1). A picture of some million pixels never comes near it. A very large one does, so then I forbid the modes that take many bits.

The bits are shared out evenly: what a macroblock leaves is there for those that follow. So the modes are not spent on the top of the picture. In the largest picture there are four bits for a macroblock, which is enough for the cheapest modes, and they are never forbidden.

As everywhere in the encoder, a price is a number of bits times 256.

	(WebPModeBudget bits: 4000 for: 100) allowsSubblockModes
"
Class {
	#name : 'WebPModeBudget',
	#superclass : 'Object',
	#instVars : [
		'share',
		'left'
	],
	#category : 'WebP-LossyWriting',
	#package : 'WebP',
	#tag : 'LossyWriting'
}

{ #category : 'instance creation' }
WebPModeBudget class >> bits: aNumber for: aCount [
	"So many bits for so many macroblocks."

	^ self new
		  setBits: aNumber for: aCount;
		  yourself
]

{ #category : 'testing' }
WebPModeBudget >> allowsAllWholeModes [
	"The modes of a macroblock that is predicted whole take less than 8 bits."

	^ left >= (8 * 256)
]

{ #category : 'testing' }
WebPModeBudget >> allowsSubblockModes [
	"The sixteen modes of the subblocks take less than 250 bits, also when each of them is a surprise."

	^ left >= self largestPrice
]

{ #category : 'private' }
WebPModeBudget >> largestPrice [

	^ 250 * 256
]

{ #category : 'initialization' }
WebPModeBudget >> setBits: aNumber for: aCount [
	"The first macroblock may take any mode, if there are enough bits at all."

	share := (aNumber * 256 - self largestPrice max: 0) // aCount.
	left := share max: (self largestPrice min: aNumber * 256)
]

{ #category : 'accessing' }
WebPModeBudget >> spend: aPrice [
	"The modes of a macroblock are chosen. The next one gets its share."

	left := left - aPrice + share
]
