"
I show a WebP file in the preview of the file browser. The browser looks through the subclasses of my superclass for one that knows a file.

	(WebPFilePreviewer new previewOn: 'photo.webp' asFileReference) open
"
Class {
	#name : 'WebPFilePreviewer',
	#superclass : 'StFileBrowserAbstractPreviewer',
	#category : 'WebP-UI-Previewer',
	#package : 'WebP-UI',
	#tag : 'Previewer'
}

{ #category : 'testing' }
WebPFilePreviewer >> canBeUsedOn: aFileReferenceOrString [
	"Pharo has no MIME type for WebP, so the first bytes of the file decide."

	^ aFileReferenceOrString isNotNil and: [ aFileReferenceOrString asFileReference isWebPFile ]
]

{ #category : 'testing' }
WebPFilePreviewer >> matchingMimeType: aZnMimeType [
	^ aZnMimeType main = 'image' and: [ aZnMimeType sub = 'webp' ]
]

{ #category : 'previewing' }
WebPFilePreviewer >> previewActionOn: aFileReference [
	^ (WebPImage fromFileNamed: aFileReference) inspectionPicture: SpPresenter new
]
