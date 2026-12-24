"
I say that a file ends before the data that it announces. It was probably cut.

	[ WebPImage fromBytes: 'RIFF' asByteArray ]
		on: WebPTruncatedError
		do: [ :error | error position ]
"
Class {
	#name : 'WebPTruncatedError',
	#superclass : 'WebPError',
	#category : 'WebP-Container',
	#package : 'WebP',
	#tag : 'Container'
}
