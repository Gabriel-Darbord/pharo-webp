"
I am a square of 16 by 16 pixels: how it is predicted, and the coefficients that correct the prediction. One object is used for all the squares of an image, one after the other.

I have 24 blocks of 4 by 4 samples: 16 of luma, then 4 of each chroma. My contents say for each of them whether it has no coefficient (0), only the first one (1), or more (2). After them, the coefficients have a last block, which holds the first coefficients of the luma blocks (RFC 6386, section 13.1).

	WebPMacroblock new coefficients size = (25 * 16)
"
Class {
	#name : 'WebPMacroblock',
	#superclass : 'Object',
	#instVars : [
		'lumaMode',
		'chromaMode',
		'subblockModes',
		'segment',
		'coefficients',
		'contents',
		'hasCoefficients'
	],
	#category : 'WebP-Lossy',
	#package : 'WebP',
	#tag : 'Lossy'
}

{ #category : 'accessing' }
WebPMacroblock >> chromaMode [
	^ chromaMode
]

{ #category : 'accessing' }
WebPMacroblock >> chromaMode: aSymbol [
	chromaMode := aSymbol
]

{ #category : 'accessing' }
WebPMacroblock >> coefficients [
	"16 numbers for each block, already multiplied by their factors. Who uses the coefficients of a block sets them to 0 again."

	^ coefficients
]

{ #category : 'accessing' }
WebPMacroblock >> contents [
	^ contents
]

{ #category : 'testing' }
WebPMacroblock >> hasCoefficients [
	"Whether a block has something that changes the prediction. If not, the loop filter leaves the inner edges alone."

	^ hasCoefficients
]

{ #category : 'testing' }
WebPMacroblock >> hasCoefficients: aBoolean [
	hasCoefficients := aBoolean
]

{ #category : 'testing' }
WebPMacroblock >> hasSubblockModes [
	^ lumaMode isNil
]

{ #category : 'initialization' }
WebPMacroblock >> initialize [
	super initialize.
	coefficients := Array new: 25 * 16 withAll: 0.
	contents := ByteArray new: 24.
	subblockModes := ByteArray new: 16.
	segment := 0.
	hasCoefficients := false
]

{ #category : 'accessing' }
WebPMacroblock >> lumaMode [
	"One of the four modes of a whole macroblock, or nil when each subblock has its own mode."

	^ lumaMode
]

{ #category : 'accessing' }
WebPMacroblock >> lumaMode: aSymbol [
	lumaMode := aSymbol
]

{ #category : 'accessing' }
WebPMacroblock >> segment [
	"A number from 0 to 3."

	^ segment
]

{ #category : 'accessing' }
WebPMacroblock >> segment: anInteger [
	segment := anInteger
]

{ #category : 'accessing' }
WebPMacroblock >> subblockModes [
	"The numbers of the modes of the 16 blocks of luma."

	^ subblockModes
]
