# Searching this Mac

Typing in the switcher's search box shows two groups: the open windows that match, and the apps, folders and files on this Mac whose name matches.

## The two groups
- The star puts a group first. That is remembered (`searchFilesFirst`); the windows come first by default
- The first group owns the selection, unless it is empty. Results that arrive late don't take the selection from a user who already moved
- ↑ and ↓ walk through one group into the other, Tab jumps between them, ← and → change the kind of file
- Return or a click opens; ⌘Return shows the file in Finder
- The selected result gets a closer look: how it starts for a text file, else its picture, else its icon. Below: its name, kind and size, last change and folder

## What is found
- By name: everything in the home folder, the applications and the shared folder. Every typed word must be in the name, whatever the case and the accents. đ counts as d
- A typed word must start a word of the name; capitals and digits start one too ("lab" finds FaceLab.swift). From four letters on it may also be inside a word. The jumbles of letters and digits in the names of downloaded pictures only count from their start: "abc" must not find "…5d1abcca80c.jpg"
- With "Deep search" on (⌘D, off by default, remembered as `searchDeep`), also by the text inside, after the best names: PDF, Word, Excel, PowerPoint, RTF and text files, and what can be read on pictures and scanned PDFs. The words must follow each other, starting at the start of a word. Accents count once the query has some
- Hidden folders, `~/Library`, build folders and the insides of packages are left out. So are files that are only in iCloud
- Order: same name, then names that start with the query, then names with words that start with it, then the rest. Apps and recent files go up

## Constraints
- The question is asked off the main thread, 70ms after the last keystroke, and only the latest one is answered
- Texts are read in the background once the deep search is on, newest documents first, then pictures. The switch shows how far it is. It stops in Low Power Mode
- The texts are kept in `~/Library/Application Support/AmysTab/search`, readable by this user only and left out of backups. Nothing leaves this Mac
- A file that crashes its reader is skipped from then on
