# Wardrobe

Each puppy wears what the user picks in Settings > Pets: at most one hat, glasses, neckwear, outfit, thing on its back, toy and fur color.

## The file
- `resources/puppy/wardrobe.txt` holds every item, holiday and text of this feature. The Mac and Windows apps both read it, so they always look the same
- Items are drawn with vector paths on the puppy's canvas, and move with the part of the puppy they sit on
- Every shelf is split into groups. The first shelf has full sets: one click wears all of a set, and takes it all off again
- Its texts are in Vietnamese and English. Other languages see English

## Puppies, cats, seals, rabbits or hamsters
- One switch in Settings > Pets turns both animals, and everything else that shows one, into another kind: the switcher, the Settings window, the search box, the menu bar icon, the icon of the running app, and the texts
- The icon in Finder is part of the signed app, so it stays a puppy
- All of them share the canvas, the moods, the movements and the whole wardrobe. A fur color paints a cat's fur, stripes and tail
- The seal has flippers in place of paws and ears, and they flap in the moods where ears would. Clothes are drawn wider on it. A fur color paints its fur, muzzle and marks
- A seal starts as a white pup and turns gray in steps, on the days after `seal` in the file. The icons always show the pup
- The rabbit has one ear up and one folded. They lie down when it is sad, tired or asleep, and lean out to make room for a hat. Its icons show both ears up
- The hamster is as round as its cheeks, so clothes are drawn wider on it. A fur color paints its fur, its white face and belly, and its ears
- The cat, the seal, the rabbit and the hamster are our own drawings, not characters from elsewhere: this app is public

- The icon in the menu bar is dressed like the left pet or the right one, or stays plain. The same choice is among the icons in General. It changes together with the outfit, holidays included. It leaves out toys and things on the back, which would be cut off at its edge, and a very tall hat leaves out the paws

## Left or right
- A toy, and a back item marked `turns`, sits on one side. A button moves it to the other side, for each puppy on its own. The choice is per slot, so it stays when the item changes

## Names
- Each puppy can get a name of up to 20 characters, and so can each cat, seal, rabbit and hamster. It shows on a small tag over the head, or over the hat, and jumps along. No name, no tag

## Growing up
- A day counts when the switcher opens for the first time that day. Days without the app don't count, and nothing is ever lost
- Nearly everything is there to pick from the start. Special items open on their day, at most one a day, and show dimmed with that day until then
- That is so for the puppy, the seal, the rabbit and the hamster, who count the same days. The cat has everything open from the start. Back on another animal, what it can't wear yet stays off
- The day an item opens, the puppy says so once, and offers to try it on
- The name of the puppy's age changes along the way

## Night
- From 11 in the evening to 5 in the morning they wear a nightcap and pajamas by themselves, and keep their fur color. A holiday goes first
- Picking something else stays until the next night. The switch "Pajamas at night" turns this off

## Showing off
- A button makes a picture of both pets with their outfits and names, 1080 × 1350, on a background to choose from. `resources/puppy/cards.txt` holds the backgrounds, drawn for this app, and both apps read it. It can be copied, saved or shared. Nothing is sent by itself

## Holidays
- On the dates in the file, the puppies dress up by themselves, even with items that aren't open yet. They keep their fur color
- Picking something that day starts from the holiday outfit, and stays until the user changes it
- The switch "Dress up on holidays" turns this off
