Extension { #name : 'AbstractFileReference' }

{ #category : '*WebP-UI' }
AbstractFileReference >> inspectionWebPChunks: aBuilder [
	<inspectorPresentationOrder: 2 title: 'Chunks'>
	^ self webPImageDo: [ :image | image inspectionChunks: aBuilder ] with: aBuilder
]

{ #category : '*WebP-UI' }
AbstractFileReference >> inspectionWebPChunksContext: aContext [
	aContext active: self isWebPFile
]

{ #category : '*WebP-UI' }
AbstractFileReference >> inspectionWebPFrames: aBuilder [
	<inspectorPresentationOrder: 1 title: 'Frames'>
	^ self webPImageDo: [ :image | image inspectionFrames: aBuilder ] with: aBuilder
]

{ #category : '*WebP-UI' }
AbstractFileReference >> inspectionWebPFramesContext: aContext [
	aContext active: self isWebPFile
]

{ #category : '*WebP-UI' }
AbstractFileReference >> inspectionWebPPicture: aBuilder [
	<inspectorPresentationOrder: 0 title: 'Picture'>
	^ self webPImageDo: [ :image | image inspectionPicture: aBuilder ] with: aBuilder
]

{ #category : '*WebP-UI' }
AbstractFileReference >> inspectionWebPPictureContext: aContext [
	aContext active: self isWebPFile
]

{ #category : '*WebP-UI' }
AbstractFileReference >> isWebPFile [
	"Whether the file starts like a WebP file (RFC 9649, section 2.4)."

	^ self isFile and: [
		  [ self binaryReadStreamDo: [ :stream | (WebPReadWriter on: stream) understandsImageFormat ] ]
			  on: FileException
			  do: [ false ] ]
]

{ #category : '*WebP-UI' }
AbstractFileReference >> webPImageDo: aBlock with: aBuilder [
	"Answer the presenter of the block, or a text that says what is wrong with the file."

	^ [ aBlock value: (WebPImage fromFileNamed: self) ]
		  on: WebPError
		  do: [ :error |
			  aBuilder newText
				  editable: false;
				  text: error messageText;
				  yourself ]
]
