Extension { #name : 'WebPImage' }

{ #category : '*WebP-UI' }
WebPImage >> chunkTableOf: aCollection with: aBuilder [
	^ aBuilder newTable
		  addStyle: 'stList';
		  beResizable;
		  addColumn: (SpStringTableColumn title: 'Name' evaluated: [ :each | each fourCC ]);
		  addColumn: (SpStringTableColumn title: 'Content' evaluated: [ :each | each contentName ]);
		  addColumn: (SpStringTableColumn title: 'Offset' evaluated: [ :each | each offset ]);
		  addColumn: (SpStringTableColumn title: 'Bytes' evaluated: [ :each | each size ]);
		  items: aCollection;
		  yourself
]

{ #category : '*WebP-UI' }
WebPImage >> chunksWithThoseOfFrames [
	isAnimated ifFalse: [ ^ chunks ].
	^ chunks , (frames flatCollect: [ :each | each chunks ]) sorted: #offset ascending
]

{ #category : '*WebP-UI' }
WebPImage >> inspectionChunks: aBuilder [
	"The chunks of a frame follow the chunk that holds them."

	<inspectorPresentationOrder: 2 title: 'Chunks'>
	^ self chunkTableOf: self chunksWithThoseOfFrames with: aBuilder
]

{ #category : '*WebP-UI' }
WebPImage >> inspectionFrames: aBuilder [
	<inspectorPresentationOrder: 1 title: 'Frames'>
	^ aBuilder newTable
		  addStyle: 'stList';
		  beResizable;
		  addColumn: (SpStringTableColumn title: 'Number' evaluated: [ :each | frames identityIndexOf: each ]);
		  addColumn: (SpStringTableColumn title: 'Place' evaluated: [ :each | each offset ]);
		  addColumn: (SpStringTableColumn title: 'Size' evaluated: [ :each | each extent ]);
		  addColumn: (SpStringTableColumn title: 'Milliseconds' evaluated: [ :each | each duration ]);
		  addColumn: (SpStringTableColumn
				   title: 'Format'
				   evaluated: [ :each | each isLossless ifTrue: [ 'lossless' ] ifFalse: [ 'lossy' ] ]);
		  addColumn: (SpStringTableColumn title: 'Is blended' evaluated: [ :each | each blends ]);
		  addColumn: (SpStringTableColumn title: 'Is cleared after' evaluated: [ :each | each disposesToBackground ]);
		  items: frames;
		  yourself
]

{ #category : '*WebP-UI' }
WebPImage >> inspectionFramesContext: aContext [
	aContext active: isAnimated
]

{ #category : '*WebP-UI' }
WebPImage >> inspectionPicture: aBuilder [
	<inspectorPresentationOrder: 0 title: 'Picture'>
	isAnimated ifTrue: [
		^ aBuilder newMorph
			  morph: (WebPAnimationMorph on: self);
			  yourself ].
	^ frames first inspectionPicture: aBuilder
]
