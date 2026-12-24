"
I read many files that are broken at random. The test with the official files needs them, see WebPOfficialFilesTest.
"
Class {
	#name : 'WebPBrokenFilesTest',
	#superclass : 'TestCase',
	#category : 'WebP-Tests-Core',
	#package : 'WebP-Tests',
	#tag : 'Core'
}

{ #category : 'helpers' }
WebPBrokenFilesTest >> check: aWebPBrokenFiles [
	"A computer that is busy is slow, so this limit is large. A good file takes less than 200 nanoseconds for a pixel."

	self assertEmpty: aWebPBrokenFiles others.
	self assert: aWebPBrokenFiles slowest < 5000 description: [ aWebPBrokenFiles report ]
]

{ #category : 'tests' }
WebPBrokenFilesTest >> testOfficialFiles [
	| files |
	self timeLimit: 10 minutes.
	files := WebPBrokenFiles
		         seed: 6386
		         originals: (WebPOfficialFilesTest filesOrSkip: self) values.
	files run: 1000.
	self check: files
]

{ #category : 'tests' }
WebPBrokenFilesTest >> testSmallFiles [
	| files |
	files := WebPBrokenFiles
		         seed: 9649
		         originals: {
				         WebPTestFiles lossless.
				         WebPTestFiles palette.
				         WebPTestFiles lossy.
				         WebPTestFiles compressedAlpha.
				         WebPTestFiles rawAlpha.
				         WebPTestFiles animation }.
	files run: 1000.
	self check: files.
	self assert: files images > 0.
	self assert: files errors > 0
]
