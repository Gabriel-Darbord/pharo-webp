Extension { #name : 'WebPFrame' }

{ #category : '*WebP-UI' }
WebPFrame >> inspectionPicture: aBuilder [
	<inspectorPresentationOrder: 0 title: 'Picture'>
	^ aBuilder newImage
		  autoScale: true;
		  image: self asForm;
		  yourself
]
