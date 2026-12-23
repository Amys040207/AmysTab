# Split groups

Windows laid out side by side (halves, thirds, quarters, up to 6) show as one tile. Choosing that tile brings
all of them back in front, and gives the keyboard to the one used last.

## What counts as side by side
- Same Space and same screen, neither minimized nor hidden
- They overlap by 20pt at most, so snapped windows with small gaps or rounding still match
- Together they span at least 85% of the usable screen, with at most 8% of holes
- The layout is read every time the switcher opens: moving a window away dissolves its group

## Which windows go together
- The topmost windows are matched first, so the group is what the user sees or last saw
- On a Space that isn't visible the stacking order is unknown, so the groups last seen there are kept

## When windows stay separate
- While searching, so each window can be found by its title
- For shortcuts limited to some apps, or that show one window per app

## Picking one window
- Hovering a group's tile, or keeping it selected for 0.3s, shows its windows one by one right above it
- Clicking one of them brings only that window in front; clicking the group's tile brings them all
- Without room above, they show below the tile

## Tile
- The picture shows each window at its place; app icons are added when the apps differ
- Closing, minimizing and the like act on the window used last
- The picker never covers the search box: the box slides beside it, or, when the switcher is too narrow, the picker sits above the box

## Making a group
- The Group button, at the right end of the search box, offers 7 layouts for 2 to 6 windows
- Every window gets its own tile, and each click numbers one; a second click puts it back
- With the last window the switcher closes, and they take their places on the switcher's screen, the first one in front
- Minimized, hidden and fullscreen windows can be picked too; windows of another Space are faded, as they can't be moved here
- Such a group holds even when an app refuses to shrink enough, until one of its windows is moved, resized, minimized or closed
- Esc or ✕ goes back to the switcher
