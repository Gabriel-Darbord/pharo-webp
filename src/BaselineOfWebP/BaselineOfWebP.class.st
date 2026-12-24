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
			package: 'WebP-Tests' with: [ spec requires: #( 'WebP' ) ].
		spec
			group: 'default' with: #( 'WebP' );
			group: 'Core' with: #( 'WebP' );
			group: 'Tests' with: #( 'default' 'WebP-Tests' );
			group: 'all' with: #( 'Tests' ) ]
]
