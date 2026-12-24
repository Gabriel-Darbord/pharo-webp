"
I say that an image has more pixels than the caller accepts. See WebPImage>>#maximumPixels:.

	[ (WebPImage fromFileNamed: 'photo.webp')
		  maximumPixels: 100;
		  asForm ]
		on: WebPTooLargeError
		do: [ :error | error messageText ]
"
Class {
	#name : 'WebPTooLargeError',
	#superclass : 'WebPError',
	#category : 'WebP-Container',
	#package : 'WebP',
	#tag : 'Container'
}
