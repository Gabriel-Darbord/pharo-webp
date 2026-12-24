"
I load WebP, which reads and writes WebP images.

	Metacello new
		baseline: 'WebP';
		repository: 'github://Gabriel-Darbord/pharo-webp:main/src';
		load

The default group has no tests and none of their data. Load the group Tests, or all, to have them.
"
Class {
	#name : 'BaselineOfWebP',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfWebP',
	#package : 'BaselineOfWebP'
}

{ #category : 'baselines' }
BaselineOfWebP >> baseline: spec [
	<baseline>
	spec for: #common do: [
		spec
			package: 'WebP';
			package: 'WebP-UI' with: [ spec requires: #( 'WebP' ) ];
			package: 'WebP-Tests' with: [ spec requires: #( 'WebP' 'WebP-UI' ) ].
		spec
			group: 'default' with: #( 'WebP' 'WebP-UI' );
			group: 'Core' with: #( 'WebP' );
			group: 'Tests' with: #( 'default' 'WebP-Tests' );
			group: 'all' with: #( 'Tests' ) ]
]
