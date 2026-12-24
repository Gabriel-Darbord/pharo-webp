"
I decode the official test files of libwebp and compare the checksums of their pixels. I also write each picture again and read it back.

The files have no licence, so they are not in this repository. The script scripts/fetch-official-files.sh gets them, and the environment variable WEBP_TEST_DATA names their directory. Without it my tests are skipped.
"
Class {
	#name : 'WebPOfficialFilesTest',
	#superclass : 'TestCase',
	#instVars : [
		'files'
	],
	#category : 'WebP-Tests-Core',
	#package : 'WebP-Tests',
	#tag : 'Core'
}

{ #category : 'accessing' }
WebPOfficialFilesTest class >> filesOrSkip: aTestCase [
	"The bytes of each file, with its name."

	| directory |
	directory := OSEnvironment current at: 'WEBP_TEST_DATA' ifAbsent: [ aTestCase skip: 'WEBP_TEST_DATA is not set' ].
	^ (directory asFileReference files select: [ :each | each extension = 'webp' ])
		  collect: [ :each | each basename -> (each binaryReadStreamDo: [ :stream | stream upToEnd ]) ]
		  as: Dictionary
]

{ #category : 'helpers' }
WebPOfficialFilesTest >> checksumsOfDwebp [
	"For the files that the list does not have, the checksum of what dwebp -pam of libwebp 1.6.0 writes."

	^ {
		  ('bryce.webp' -> 'ffed7e2bb56f03e1a90dd5d6bb9d07a6').
		  ('lossless_big_random_alpha.webp' -> '122f102ab6a8b9e0f25cfe24ea3e6343').
		  ('lossless_color_transform.webp' -> 'f2e1d08aa768280f23e75356172300ce').
		  ('lossless_vec_1_0.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_1.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_10.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_11.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_12.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_13.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_14.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_15.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_2.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_3.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_4.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_5.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_6.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_7.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_8.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_1_9.webp' -> '6d473f85985752d4199cc874afea294d').
		  ('lossless_vec_2_0.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_1.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_10.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_11.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_12.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_13.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_14.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_15.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_2.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_3.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_4.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_5.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_6.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_7.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_8.webp' -> '69e4409de836c7ec87b2b96da6200c17').
		  ('lossless_vec_2_9.webp' -> '69e4409de836c7ec87b2b96da6200c17') } asDictionary
]

{ #category : 'helpers' }
WebPOfficialFilesTest >> listedChecksums [
	"The list that comes with the files. It has the checksum of what dwebp writes in five formats, and I use the PAM files."

	| list |
	list := (OSEnvironment current at: 'WEBP_TEST_DATA') asFileReference / 'libwebp_tests.md5'.
	^ (list contents lines
		   collect: [ :each | each substrings ]
		   thenSelect: [ :each | each size = 2 and: [ each second endsWith: '.webp.pam' ] ])
		  collect: [ :each | (each second allButLast: 4) -> each first ]
		  as: Dictionary
]

{ #category : 'running' }
WebPOfficialFilesTest >> setUp [
	super setUp.
	self timeLimit: 10 minutes.
	files := self class filesOrSkip: self
]

{ #category : 'tests' }
WebPOfficialFilesTest >> testAllFilesAreThere [
	self assert: files size equals: 131.
	self assert: self listedChecksums size equals: 96.
	self
		assertCollection: self listedChecksums keys , self checksumsOfDwebp keys
		hasSameElements: files keys
]

{ #category : 'tests' }
WebPOfficialFilesTest >> testLossyPicturesDecodeAsTheEncoderBelieves [
	"The encoder predicts from the pixels that the decoder will have. When the two differ at one place, the error spreads from there. The three pictures with more than a million pixels are left out for the time they take."

	| images wrong |
	images := files collect: [ :each | WebPImage fromBytes: each ].
	images := images reject: [ :each | each width * each height > 1000000 ].
	wrong := images keys reject: [ :each |
		         | encoder file |
		         encoder := WebPLossyEncoder on: (WebPYuvPicture fromRaster: (WebPRaster fromForm: (images at: each) asForm)).
		         encoder
			         quality: 75;
			         keepReconstruction.
		         file := WebPTestFiles fileWithChunks: { ('VP8 ' -> encoder contents) }.
		         (WebPImage fromBytes: file) frames first newDecoder yuvPicture bytes = encoder reconstruction bytes ].
	self assertEmpty: wrong
]

{ #category : 'tests' }
WebPOfficialFilesTest >> testPixels [
	| checksums wrong |
	checksums := self listedChecksums , self checksumsOfDwebp.
	wrong := files keys reject: [ :each |
		         (WebPTestFiles md5Of: (WebPImage fromBytes: (files at: each)) asForm) = (checksums at: each) ].
	self assertEmpty: wrong
]

{ #category : 'tests' }
WebPOfficialFilesTest >> testWrittenPicturesComeBack [
	"Writing takes more time than reading, so the three pictures with more than a million pixels are left out."

	| images wrong |
	images := files collect: [ :each | WebPImage fromBytes: each ].
	images := images reject: [ :each | each width * each height > 1000000 ].
	self assert: images size equals: 128.
	wrong := images keys reject: [ :each |
		         | form writer |
		         form := (images at: each) asForm.
		         writer := WebPWriter new.
		         writer keepsTransparentColors: true.
		         writer form: form.
		         (WebPImage fromBytes: writer contents) asForm bits = form bits ].
	self assertEmpty: wrong
]
