"
I hold small WebP files for the tests, and I can build others chunk by chunk. The pictures were computed for these tests and written by cwebp 1.6.0.

I also write the pixels of a Form in the PAM format, as ""dwebp -pam"" does, so that a checksum compares a picture with what libwebp makes of it.

	WebPTestFiles md5Of: (WebPImage fromBytes: WebPTestFiles lossless) asForm
"
Class {
	#name : 'WebPTestFiles',
	#superclass : 'Object',
	#category : 'WebP-Tests-Support',
	#package : 'WebP-Tests',
	#tag : 'Support'
}

{ #category : 'files' }
WebPTestFiles class >> animation [
	"24 by 20 pixels, six frames with every way to blend and to clear. The program webpmux of libwebp 1.6.0 put it together."

	^ 'UklGRtgBAABXRUJQVlA4WAoAAAASAAAAFwAAEwAAQU5JTQYAAAAeFAr/AgBBTk1GagAAAAAAAAAAABcAABMAAGQAAABWUDhMUQAAAC8XwAQAf0CQbTOwItwf6QzDM1rzX4QMAMs7GFjTthUohRRSSCGFFFJIIYUUUkhhFEZhFOb/EZwT0f9I0HTpA/FZO2x4Nb7A0KMfxFedcOHXeABBTk1GOgAAAAIAAAIAAAsAAAkAADIAAAFWUDhMIQAAAC8LQAIQHzAogzwoAoEU77dB8QAwhATENWfd1D2I6H9gCwBBTk1GPAAAAAEAAAEAAA8AAAsAAAAAAABWUDhMJAAAAC8PwAIQFzDIQzE8ato2YEPEcqYjDsRBkG0zyUtetAoR/c84nkFOTUYyAAAABQAABAAACQAABwAARgAAAlZQOEwZAAAALwnAARAPEDH/AxgJAgGK4v9Hb1yI6H+sDwBBTk1GOAAAAAAAAAAAABcAABMAAFAAAAFWUDhMHwAAAC8XwAQQFzD6ox8CgSTYrZaNEUNIQDjppK96RP+jFI4AQU5NRjoAAAADAAADAAALAAAJAAA8AAAAVlA4TCEAAAAvC0ACEB8wKIM8KAKBFO+3QfEAMIQExDVn3dQ9iOh/YAsA' base64Decoded
]

{ #category : 'building' }
WebPTestFiles class >> animationHeaderWithLoops: anInteger [
	"The background is a red that is half transparent."

	^ 'ANIM' -> (#[ 0 0 255 128 ] , ((self uint32: anInteger) first: 2))
]

{ #category : 'building' }
WebPTestFiles class >> chunks: aCollection [
	^ ByteArray streamContents: [ :stream |
		  aCollection do: [ :each |
			  stream
				  nextPutAll: each key asByteArray;
				  nextPutAll: (self uint32: each value size);
				  nextPutAll: each value.
			  each value size odd ifTrue: [ stream nextPut: 0 ] ] ]
]

{ #category : 'files' }
WebPTestFiles class >> compressedAlpha [
	"33 by 18 pixels, lossy, with an alpha that is compressed."

	^ 'UklGRsYAAABXRUJQVlA4WAoAAAAQAAAAIAAAEQAAQUxQSBcAAAABuYzof4Bo2qb//1yqZ6ciJmACqjn+AgBWUDggiAAAAHAFAJ0BKiEAEgA+nUKYSaWkIqE6uZgAsBOJZACsMwTG+Ck7328sKdgy+3BCsopT5I4f5wAA/vnYbBfuoUvGLIJlkdbM7QoVer2ZtePOhjrYddAFpJEM1aEA++/m8dm9hkiCvNw3KAL8dIx844UazA3XmR56kQ2ugd+1ezKC45oyTnD29e7EAAA=' base64Decoded
]

{ #category : 'building' }
WebPTestFiles class >> extendedHeaderWithFlags: anInteger extent: aPoint [
	^ 'VP8X' -> ((self uint32: anInteger) , (self uint24: aPoint x - 1) , (self uint24: aPoint y - 1))
]

{ #category : 'building' }
WebPTestFiles class >> fileWithChunks: aCollection [
	"Each chunk is an association from its name to its bytes."

	^ ByteArray streamContents: [ :stream |
		  | body |
		  body := self chunks: aCollection.
		  stream
			  nextPutAll: 'RIFF' asByteArray;
			  nextPutAll: (self uint32: body size + 4);
			  nextPutAll: 'WEBP' asByteArray;
			  nextPutAll: body ]
]

{ #category : 'building' }
WebPTestFiles class >> frameAt: aPoint extent: anExtent duration: anInteger flags: flags chunks: aCollection [
	^ 'ANMF' -> ((self uint24: aPoint x // 2) , (self uint24: aPoint y // 2) , (self uint24: anExtent x - 1)
	   , (self uint24: anExtent y - 1) , (self uint24: anInteger) , { flags } asByteArray
	   , (self chunks: aCollection))
]

{ #category : 'building' }
WebPTestFiles class >> imageChunkOf: aByteArray [
	"The only chunk of a file of the simple form."

	| chunk |
	chunk := (WebPImage fromBytes: aByteArray) chunks first.
	^ chunk fourCC -> chunk data
]

{ #category : 'files' }
WebPTestFiles class >> lossless [
	"19 by 17 pixels, without a palette, with alpha. The formula of its pixels is in losslessPixelAt:."

	^ 'UklGRq4AAABXRUJQVlA4TKEAAAAvEgAEELkKRPQ/dlH46H9IHDeSpEhLsXzMTP7behbUXyyY4v5xdIN/FtC2B/mGo/FoPNqN4iiOulE8ikddNI7G0S6KozjqRvEoHoXrQVFSrtaDuW5+GKaVxdhq2MzuFg7DafkycRseM6/Fz/BbYiXY04c3WdgyEDwpQs0Y7lSh5BFubELOi+DKLqR8woVDSPiGjmNY+IWWU5j5h4ZzmP41VAA=' base64Decoded
]

{ #category : 'files' }
WebPTestFiles class >> losslessPixelAt: aPoint [
	"The pixel of the lossless file, as the program that made it computed it."

	| x y alpha |
	x := aPoint x.
	y := aPoint y.
	alpha := x + y \\ 3 = 0 ifTrue: [ x * 40 bitAnd: 255 ] ifFalse: [ 255 ].
	^ (alpha bitShift: 24) + ((x * 37 + (y * 11) bitAnd: 255) bitShift: 16)
	  + ((x * x + (y * 5) bitAnd: 255) bitShift: 8) + (255 - (x * 13) - (y * 7) bitAnd: 255)
]

{ #category : 'files' }
WebPTestFiles class >> lossy [
	"33 by 18 pixels, lossy, opaque."

	^ 'UklGRpQAAABXRUJQVlA4IIgAAACQBQCdASohABIAPp1CmEmlpCKhOrmYALATiWQAnTMqvxDYAmhpQWjCJdPjSEHZhVvce2PIAAD++dhsF+6hS8YsgmXW1Hl45hV/mcxdau61pwmDuQeXH7jnLGDORErgm6RZ/zJfHbMrPqOk6Tae/IFmxPZ+bL9TzjionwiRiN8DxzMdUHBhnAAA' base64Decoded
]

{ #category : 'checksums' }
WebPTestFiles class >> md5Of: aForm [
	"The checksum of the file that dwebp -pam writes for the same pixels."

	^ (MD5 hashMessage: (self pamOf: aForm)) hex
]

{ #category : 'files' }
WebPTestFiles class >> palette [
	"19 by 17 pixels with three colours, one of them transparent."

	^ 'UklGRjYAAABXRUJQVlA4TCoAAAAvEgAEEAazadv49FxfvHU18x/zr7ZtG0ajW3IH1yyo6wGDUqdBqaD4pwY=' base64Decoded
]

{ #category : 'checksums' }
WebPTestFiles class >> pamOf: aForm [
	| header bytes bits |
	header := (String streamContents: [ :stream |
		           stream << 'P7' << Character lf << 'WIDTH '.
		           stream print: aForm width.
		           stream << Character lf << 'HEIGHT '.
		           stream print: aForm height.
		           stream << Character lf << 'DEPTH 4' << Character lf << 'MAXVAL 255' << Character lf
		           << 'TUPLTYPE RGB_ALPHA' << Character lf << 'ENDHDR' << Character lf ]) asByteArray.
	bytes := ByteArray new: aForm width * aForm height * 4 + header size.
	bytes replaceFrom: 1 to: header size with: header startingAt: 1.
	bits := aForm bits.
	1 to: aForm width * aForm height do: [ :index |
		| pixel offset |
		pixel := bits at: index.
		offset := index * 4 + header size.
		bytes
			at: offset - 3 put: ((pixel bitShift: -16) bitAnd: 255);
			at: offset - 2 put: ((pixel bitShift: -8) bitAnd: 255);
			at: offset - 1 put: (pixel bitAnd: 255);
			at: offset put: (pixel bitShift: -24) ].
	^ bytes
]

{ #category : 'files' }
WebPTestFiles class >> rawAlpha [
	"33 by 18 pixels, lossy, with an alpha that is not compressed."

	^ 'UklGRtwCAABXRUJQVlA4WAoAAAAQAAAAIAAAEQAAQUxQSFMCAAAA//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKf//z59vPw7ern5OHe29jV0s/MycbDwL26t7SxrquopaKfAFZQOCBiAAAAcgQAnQEqIQASAD71aKdQP6Yjozq5mAfwHolkALjXoVYABf0UmgA8ELDa/uwA/vENsGo/LQd7/nIYCytuVyJN2rywON5YrT6A9fw1/tmR+mGSQUeT1cRVZfRLtAHHC5rGgAA=' base64Decoded
]

{ #category : 'building' }
WebPTestFiles class >> uint24: anInteger [
	^ (self uint32: anInteger) first: 3
]

{ #category : 'building' }
WebPTestFiles class >> uint32: anInteger [
	^ (ByteArray new: 4)
		  integerAt: 1 put: anInteger size: 4 signed: false;
		  yourself
]
