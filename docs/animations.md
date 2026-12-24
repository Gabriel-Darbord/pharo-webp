# Animations

```smalltalk
| image |
image := WebPImage fromFileNamed: 'animation.webp'.
image isAnimated.
image frames size.
image loopCount.
image duration
```

The canvas has the size `image extent`. `loopCount` says how many times the
animation runs, and 0 means without end. `duration` is the time of one run in
milliseconds.

## Pictures

A frame of the file is often only a part of the picture. `WebPPlayer` puts the
frames together, with their place, their blending and their disposal. It answers
whole pictures:

```smalltalk
(WebPImage fromFileNamed: 'animation.webp') player
	do: [ :form :milliseconds | form ]
```

Each picture is a new `Form` of 32 bits. You can keep it and change it.

`next` answers one picture after the other, and `nil` at the end. `reset` goes
back to the start. `showFrame:` goes to the frame with a number, from 1 to the
number of frames. Another number signals a `WebPError`.

## With a clock

`formAt:` answers the picture to show so many milliseconds after the start. It
repeats the animation as often as the file says, and then the last picture
stays:

```smalltalk
| player start |
player := (WebPImage fromFileNamed: 'animation.webp') player.
start := Time millisecondClockValue.
player formAt: (Time millisecondsSince: start)
```

As long as the picture is the same, the answer is the same object. So a program
can compare it with the one that it shows.

Some files give a frame no time, or hardly any. Browsers show such a frame for a
tenth of a second, and `formAt:` does the same when the time is 10 milliseconds
or less. `do:` gives the time that is in the file.

## In the world

```smalltalk
(WebPAnimationMorph on: (WebPImage fromFileNamed: 'animation.webp')) openInWindow
```

The morph decodes one frame at most in each step. When a frame takes longer to
decode than to show, the animation is slow, but Pharo still answers.

## The frames themselves

`image frames` answers a `WebPFrame` for each part. It knows its `offset`,
`extent`, `duration`, `blends` and `disposesToBackground`. Its `asForm` has the
pixels of this part only.

## The background colour

A file can propose a colour for the canvas, which `backgroundColor` answers. It
is only a hint in the standard. The player uses a transparent canvas, as
`libwebp` and the browsers do. To have the colour, draw it below the picture.
