# Dragging tiles

Press a tile, move, and drop it where you want it.

- A press that moves less than 8pt is still a click
- The tile follows the pointer, and the others make room as it passes over them
- The switcher then stays open, whatever keys are let go, so several tiles can be moved in a row
- Dropping never brings a window in front

## What stays
- A dropped tile keeps its place, counted from the first tile, each time the switcher opens
- The tiles never dragged keep flowing around it, last used first
- With too few windows to reach its place, it goes last, and comes back once there are enough
- Dropping it where it was picked up changes nothing
- A split group is dragged as one tile; its windows keep the place when they part
- The place is forgotten when the window closes, or when AmysTab quits

## The first selection
- Is still the window used before the current one, wherever its tile is

## When tiles can't be dragged
- While searching, or making a group
- With shortcuts limited to some apps, which also ignore the places
