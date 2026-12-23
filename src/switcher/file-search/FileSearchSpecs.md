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

## Quick answers
- Some questions are answered on the spot, as the first result. Return copies the answer, or does what was asked
- A sum: + - × ÷ ^ %, brackets, and Vietnamese short ways (500k, 2tr, 1tr5, 3 tỷ). "200 + 10%" is 220. A number alone isn't a sum, and neither is a date like 2026-12-24, which file names are full of
- "1.500" and "1,500" are read the way this computer writes numbers. Everything unclear is left to the file search
- Money: "100 usd", "$100", "500k sang usd". Without a second currency it becomes Vietnamese dong (or the currency of this Mac when it doesn't speak Vietnamese), and that one becomes US dollars
- The rates come from exchangerate-api.com, once a day and only when someone asks about money. The whole table is fetched, so the question never leaves this Mac. The last table also works offline, and its date is shown
- Units: "5 km sang mile", "70kg to lb". Both units are needed, since "5 m" alone may be anything. Dates: "hôm nay thứ mấy", "còn bao nhiêu ngày tới Tết"
- Sentences: anything that fits a phrase of `quick-answers.txt` is done, such as "mở zalo giúp t đi", "âm lượng 50", "nhắc t uống nước sau 20 phút". Words that only make it polite are left out first. A phrase must fit from the first word to the last
- What can only mean one thing comes before the files. What may be the name of a file ("dịch …", "youtube") comes after the best 4 of them, and so does the start of a command (from 3 letters on), so that looking for a file never runs one by accident
- "Mở X" and "Tắt X" are only offered for an app that is installed, or open
- What can't be undone (shut down, restart, log out, empty the trash) asks for a second Return, and a held key doesn't count. Apps with unsaved work still get to ask about it
- "mở báo cáo": when no file has all of it in its name, the search goes on without the verb
- Searching Google is the last result. It waits for the files, and stays away when it would be the only one next to open windows: Return belongs to them
- Reminders survive a restart of the app. One that came due while the computer slept is told on waking, as missed. See `PetNote`
- Nothing is sent anywhere to understand a sentence. Only opening a website does what it says
- What fails is said by the pet, since the switcher is already closed
- `resources/quick-answers.txt` holds every phrase, website, settings page, feast, unit, currency and text. Both apps read it

## Constraints
- The question is asked off the main thread, 70ms after the last keystroke, and only the latest one is answered
- Texts are read in the background once the deep search is on, newest documents first, then pictures. The switch shows how far it is. It stops in Low Power Mode
- The texts are kept in `~/Library/Application Support/AmysTab/search`, readable by this user only and left out of backups. Nothing leaves this Mac
- A file that crashes its reader is skipped from then on
