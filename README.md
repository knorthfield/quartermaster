# Quartermaster

A file browser for macOS. It shows your folders as columns, as Finder does. It also shows your
files by kind, and it finds them with plain English.

Quartermaster keeps no index of its own. The folders come from the disk. Each list by kind and each
search is a live Spotlight query, so the lists change when your files change.

## Functions

- **Folders.** Your home folder, Desktop, Documents, Downloads, Applications and the folders that
  you pin, as columns. A selected folder opens as the next column. A selected file shows its preview.
  A folder also shows as a grid or a list: open a folder to go into it.
  Make a folder, rename an item, and drag items to a folder to move them (with Option: to copy them).
  Back and Forward go to the places that you were in. The path bar shows where the folder is: click
  a folder in it to go there.
- **Home.** The number and the size of your images, videos, music, documents, archives and apps,
  with the newest files of each kind.
- **Library.** Recents, one section for each kind, Large Files, Screenshots, and the folders that
  you pin. Show a section as a grid or a list, and sort it by name, size or kind.
- **Plain-English search.** Type `pdfs from last week over 5 mb`, `videos from my iphone in august`
  or `zips bigger than 1gb older than 6 months`. Chips show how Quartermaster read the text. You
  can save a search to the sidebar.
- **Apple Intelligence.** Rules read the search first, and give a result immediately. If the rules
  do not understand all the words, the on-device model of Apple Intelligence reads the text. On a
  Mac without Apple Intelligence, the rules do all the work.
- **Text in images.** A search such as `screenshots with wifi password` reads the text in your
  newest images with Apple's Vision framework. **Copy Text** copies the text of images and PDFs.
- **Downloaded From.** Shows where each download came from (Gmail, GitHub, Slack, or a website),
  and filters a list by source.
- **Duplicates.** Finds files with the same content (SHA-256), and photos that look almost the same
  (Vision). You select the file to keep.
- **Clean Up.** Finds old installers, old downloads, old screenshots, large old videos and apps
  that you do not use.
- **Housekeeping.** Rules that tidy a folder automatically. See [Housekeeping](#housekeeping).
- **Quick Search.** Press ⇧⌘Space in any app. Return opens the file, ⌘Return shows the search in
  Quartermaster, and ⌥Return shows the file in Finder.
- **Menu bar.** The last ten files that arrived in your Downloads folder.
- **Quick Look.** Press Space for Quick Look. The column view shows the details of the selected file.

Quartermaster never deletes a file. It only moves files to the Trash.

## Shortcuts

| Action | Shortcut |
| --- | --- |
| Quick Search, from any app | ⇧⌘Space |
| Find | ⌘F |
| Grid, list | ⌘1, ⌘2 |
| Bigger cards, smaller cards | ⌘+, ⌘− |
| Quick Look | Space |
| Housekeeping rules of the folder | ⌃⌘H |
| Copy text in an image or a PDF | ⇧⌘C |
| Home | ⇧⌘H |
| Downloaded From | ⇧⌘J |
| Clean Up | ⇧⌘K |
| Duplicates | ⇧⌘D |
| Move to Trash | ⌘⌫ |

## Housekeeping

Open a folder and click the Housekeeping button in the toolbar (⌃⌘H). A sidebar opens on the right.
Click Add Rules, then give the folder rules. The button is filled when the folder has rules. The
Housekeeping page shows all the folders that have rules, and what the rules did. The rules of a
folder are in the hidden file `.housekeeping.json` in that folder. You can edit the rules in the app or in the file.
Comments and trailing commas are permitted in the file.

```json
{
  "version": 1,
  "rules": [
    {
      "name": "File screenshots by month",
      "when": { "kinds": ["screenshot"], "olderThanDays": 1 },
      "then": { "moveTo": "Screenshots/{year}-{month}" }
    },
    {
      "name": "Trash old installers",
      "when": { "kinds": ["installer"], "olderThanDays": 30 },
      "then": { "trash": true }
    }
  ]
}
```

- **Conditions** (`when`; all must be true): `kinds` (`pdf`, `image`, `screenshot`, `video`,
  `audio`, `document`, `spreadsheet`, `presentation`, `zip`, `archive`, `installer`, `app`),
  `extensions`, `nameContains`, `olderThanDays` (from the date the file arrived in the folder),
  `largerThanMB`, `from` (a download source such as `gmail`, or a host such as `example.com`).
- **Actions** (`then`; one for each rule): `moveTo` (a folder: relative to the folder of the rules,
  absolute, or with `~`), `trash`, `addTag`.
- **Tokens** in `moveTo`: `{year}`, `{month}`, `{day}`, `{kind}`, `{extension}`, `{source}`.
- The first rule that matches a file is the only rule that acts on it. `"enabled": false` turns a
  rule off.
- The rules act only on the files directly in the folder. They do not act on folders, hidden files,
  files that a browser is still downloading, or files that changed in the last 5 seconds.

The rules run when the folder changes, each hour, when Quartermaster starts, and when you click
Run Now. Preview shows what a run does, and changes nothing. The rules run only while
Quartermaster is open: Settings has "Open Quartermaster at login".

Safety:

- A rules file does nothing until you turn it on in Quartermaster (Use These Rules in the sidebar).
- If the rules file changes outside Quartermaster, the rules stop until you approve them in the app.
- A move never replaces a file. The moved file gets a number in its name.
- The Activity list has an Undo for each action. Undo also pauses the rules of the folder.

## Privacy

Quartermaster makes no network connection. Spotlight, Vision and Apple Intelligence do their work
on your Mac.

## Limits

- A list shows the newest 2,000 files of a section. The totals are for all the files.
- A search for text in images reads the newest 300 images that agree with the other parts of the
  search.
- The duplicate scan reads files of 1 MB or more, and does not read files that are only in iCloud.

## Install

With [Homebrew](https://brew.sh):

```sh
brew install --cask knorthfield/tap/quartermaster
```

Or download `Quartermaster.zip` from the [latest release](https://github.com/knorthfield/quartermaster/releases/latest),
unzip it, and move Quartermaster to the Applications folder.

## Build

You need a Mac with Apple silicon, macOS 26 or later, Xcode 27 and `xcodegen`.

```sh
xcodegen generate
open Quartermaster.xcodeproj
```

Run the tests with `./test.sh`.

## Licence

MIT. See `LICENSE`. Quartermaster is an independent project.
