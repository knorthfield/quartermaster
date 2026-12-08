# Quartermaster

A library-style file manager for macOS. It shows your files by kind, not by folder, and it finds
them with plain English.

Quartermaster keeps no index of its own. Each list and each search is a live Spotlight query, so
the lists change when your files change.

## Functions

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
- **Quick Search.** Press ⇧⌘Space in any app. Return opens the file, ⌘Return shows the search in
  Quartermaster, and ⌥Return shows the file in Finder.
- **Menu bar.** The last ten files that arrived in your Downloads folder.
- **Quick Look and Inspector.** Press Space for Quick Look, and ⌘I for the details of a file.

Quartermaster never deletes a file. It only moves files to the Trash.

## Shortcuts

| Action | Shortcut |
| --- | --- |
| Quick Search, from any app | ⇧⌘Space |
| Find | ⌘F |
| Grid, list | ⌘1, ⌘2 |
| Bigger cards, smaller cards | ⌘+, ⌘− |
| Quick Look | Space |
| Inspector | ⌘I |
| Copy text in an image or a PDF | ⇧⌘C |
| Home | ⇧⌘H |
| Downloaded From | ⇧⌘J |
| Clean Up | ⇧⌘K |
| Duplicates | ⇧⌘D |
| Move to Trash | ⌘⌫ |

## Privacy

Quartermaster makes no network connection. Spotlight, Vision and Apple Intelligence do their work
on your Mac.

## Limits

- A list shows the newest 2,000 files of a section. The totals are for all the files.
- A search for text in images reads the newest 300 images that agree with the other parts of the
  search.
- The duplicate scan reads files of 1 MB or more, and does not read files that are only in iCloud.

## Build

You need a Mac with Apple silicon, macOS 26 or later, Xcode 27 and `xcodegen`.

```sh
xcodegen generate
open Quartermaster.xcodeproj
```

Run the tests with `./test.sh`.

## Licence

MIT. See `LICENSE`. Quartermaster is an independent project.
