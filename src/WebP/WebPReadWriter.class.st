"
I make WebP one of the image formats of Pharo. ImageReadWriter looks through its subclasses for one that knows a file, so the tools that open an image open a WebP file once I am loaded.

I read the first picture of an animation, and I write without any loss. WebPImage and WebPWriter can do more.

	WebPReadWriter putForm: (Form extent: 4 @ 3 depth: 32) fillWhite onFileNamed: 'picture.webp'.
	ImageReadWriter formFromFileNamed: 'picture.webp'
"
Class {
	#name : 'WebPReadWriter',
	#superclass : 'ImageReadWriter',
	#category : 'WebP-Core',
	#package : 'WebP',
	#tag : 'Core'
}

{ #category : 'image reading/writing' }
WebPReadWriter class >> typicalFileExtensions [
	^ #( 'webp' )
]

{ #category : 'accessing' }
WebPReadWriter >> nextImage [
	^ (WebPImage fromStream: stream) asForm
]

{ #category : 'accessing' }
WebPReadWriter >> nextPutImage: aForm [
	WebPWriter new
		form: aForm;
		writeOn: stream
]

{ #category : 'testing' }
WebPReadWriter >> understandsImageFormat [
	"RFC 9649, section 2.4: RIFF, a size, then WEBP. Other formats start with RIFF too."

	| header |
	header := stream next: 12.
	^ header size = 12 and: [
		  (header first: 4) asByteArray = 'RIFF' asByteArray and: [
			  (header last: 4) asByteArray = 'WEBP' asByteArray ] ]
]
