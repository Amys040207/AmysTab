# Puppy

Two puppies sit on the top edge of the switcher panel, one near each corner, and react to what the user does.
They live in their own click-through windows, so they cover no tile and never take the mouse or the keyboard.

## Size and place
- They are drawn at 1.6 times their base size, and shrink when a tall switcher leaves less room above it. The room is counted up to the top of their hats and names
- With too little room for that (the search with files, many windows), they stand on both sides of the switcher, on its floor. Without room there either, they stay on top and get as small as it takes, down to 0.6 times
- The left puppy mirrors the right one and moves at a slightly different pace
- A puppy that a split group's windows would cover jumps to its corner, else right beside them, else on top of them, and jumps back afterwards
- When the switcher is too narrow for both, only the right one shows

## Mood when the switcher opens (first match wins)
- On battery with 20% or less: weak. Crossed eyes and an empty battery over the head, until it is plugged in
- No window to show: curious
- At least 3 fewer windows than last time: love, for tidying up
- 15 windows or more: sad
- First summon after a 30 min break, or between 23:00 and 05:00: sleepy
- Otherwise: happy

## Mood afterwards
- While happy, they greet with a high jump, then hop every couple of seconds
- The selection moves: playful, and it jumps toward the new selection
- 5 moves within 1.5s: excited
- A click between the tiles, which keeps the switcher open: playful, with one hop
- 1.2s after the last move: back to the mood it had when the switcher opened
- 5s without any move: asleep, until the next move. A weak puppy stays weak

## Speech bubble
- It appears beside the right puppy, or over its head when it stands beside the switcher, 0.7s after the switcher opens, so a quick switch never sees it
- First comes the battery: once at 20%, once more at 10%, and once when it is plugged in after that
- Then news about the wardrobe (see `WardrobeSpecs.md`)
- Then a break: after an hour without one it suggests water, looking far away or stretching. "Later" asks again after 15 minutes. Only a screen that was dark or locked for 5 minutes counts as a break: someone who writes for an hour without switching needs it most. Nothing watches the keyboard or the mouse
- One switch in Settings turns off the battery and the breaks
- Otherwise the puppy may ask about one window that nobody used for 24 hours: "Close it" closes it like its close button would, so an app with unsaved work still asks. "Keep it" is remembered for as long as that window exists
- It asks at most once every 4 hours, and never closes anything by itself. A switch in Settings turns it off
- What was used when is only known since the app started
- It hides while a split group shows its windows, and goes away with the switcher

## Constraints
- Everything runs after the panel is on screen, so the puppy never delays the switcher
- Animations run in the render server and stop when the switcher closes
- With "Reduce motion" on, the puppy changes expression but doesn't move

## Notes
- With the switcher closed, the right pet can still tell something, at the top of the screen in what it wears: a reminder stays until it is answered ("Ừ", or again in 5 minutes), news leaves after 2.4s
- A note never takes the keyboard, and only one shows at a time
