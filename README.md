# Linkler

- [Overview](#overview)
- [Features](#features)
- [Populate Linkler with bookmarks](#populate-linkler-with-bookmarks)
	- [Bookmark a webpage or webpages currently open in a browser](#bookmark-a-webpage-or-webpages-currently-open-in-a-browser)
	- [Manually add a bookmark](#manually-add-a-bookmark)
	- [Import bookmarks exported from a browser](#import-bookmarks-exported-from-a-browser)
	- [Subscribe to an existing Linkler bookmark collection](#subscribe-to-an-existing-linkler-bookmark-collection)
	- [Organize and reorganize bookmarks](#organize-and-reorganize-bookmarks)
- [Open bookmark(s) in the default browser or a chosen browser](#open-bookmarks-in-the-default-browser-or-a-chosen-browser)
	- [Open a bookmark in the default browser or a chosen browser](#open-a-bookmark-in-the-default-browser-or-a-chosen-browser)
	- [Open a folder of bookmarks in a single window of the default browser or a chosen browser](#open-a-folder-of-bookmarks-in-a-single-window-of-the-default-browser-or-a-chosen-browser)
- [Advanced topics](#advanced-topics)
	- [Introduction](#introduction)
	- [Linkler’s bookmark-management architecture](#linklers-bookmark-management-architecture)
	- [Linkler bookmark-collection files](#linkler-bookmark-collection-files)
	- [Subscriptions and the Linkler subscription list](#subscriptions-and-the-linkler-subscription-list)
	- [The user’s Linkler directory](#the-users-linkler-directory)
	- [Add or remove browsers as targets for opening bookmarks](#add-or-remove-browsers-as-targets-for-opening-bookmarks)
	- [Change the keyboard shortcut for quickly bookmarking the active tab using the terminal](#change-the-keyboard-shortcut-for-quickly-bookmarking-the-active-tab-using-the-terminal)
- [Developer topics](#developer-topics)
	- [Build](#build)

## Overview
Linkler is a native-macOS browser-independent bookmark-management app inspired by the UI and functionality of Otto Bruni’s [Bookmark Bar](https://www.8mobile.org/bookmarkbar/), but aimed at a very specific, perhaps idiosyncratic, use case:
- Multiple users, each of whom wants to subscribe to a user-specific subset of shared bookmark collections—in addition to creating and opening the user’s private bookmarks.
- Each user’s set of Linkler bookmark collections should be able to be synced across Macs by placeing the user’s Linkler configuration directory in a cloud-syncing directory (e.g., Dropbox).
- Configuration of both Linkler and its associated bookmark collections should be amenable to declarative automation.[^DECLARATIVE-AUTOMATION]

[^DECLARATIVE-AUTOMATION]: In my case, I use [GenoMac-user](https://github.com/jimratliff/GenoMac-user) to automate the configuration of these users.

Rather than create and store bookmarks specifically in a particular browser, create and store them in Linkler, from which you can open them in any browser you want.

## Features
- Free and open source, made available under [the MIT License](https://opensource.org/license/mit).
- Linkler presents to the user three primary UI elements:
	- a status menu (i.e., in the right-most side of the menu bar), labeled by an icon (viz., outline of a bookmark ribbon with a V-shaped notch at the bottom): <img src="docs/images/bookmark.png" width="16" alt="Linkler’s outline bookmark icon">.
	- a bookmark-management window (the Manager) that can be displayed by the user from either (a) the application menu: **Window » Manage Bookmarks…** or (b) the status menu’s **Manage Bookmarks…** item.
	- Linkler’s settings, which can be accessed (a) from the **Linkler** application menu, (b) from Linkler’s status menu, or (c) by typing `⌘,` when Linkler is the active app.
- A user can open a bookmark (or folder of bookmarks) in the default browser or in any particular browser. (See “[Open bookmark(s) in the default browser or a chosen browser](#open-bookmarks-in-the-default-browser-or-a-chosen-browser)” below.)
- By default, Linkler works with the following browsers: Google Chrome, Helium, Safari, and Waterfox. See the section “[Add or remove browsers as targets for opening bookmarks](#add-or-remove-browsers-as-targets-for-opening-bookmarks)” below to add or subtract browsers from this list.
- Bookmarks can be organized in a nested hierarchy of subfolders. These folders and their bookmarks can be renamed and reorganized (using drag-and-drop) in the Manager window. See “[Organize and reorganize bookmarks](#organize-and-reorganize-bookmarks)” below.
- Bookmarks and/or bookmark collections can be added by:
	- Bookmarking the current URL that is displayed by a browser (or bookmarking all the tabs in the active browser window). (See “[Bookmark a webpage or webpages currently open in a browser](#bookmark-a-webpage-or-webpages-currently-open-in-a-browser)” below.)
	- Manually adding a bookmark in any subfolder by specifying a URL and the title you want to associate with that URL. (See “[Manually add a bookmark](#manually-add-a-bookmark)” below.)
	- Importing an `.html` file of bookmarks exported by a browser. (See “[Import bookmarks exported from a browser](#import-bookmarks-exported-from-a-browser)” below.)
	- Subscribing to one or more existing Linkler bookmark-collection files. (See “[Subscribe to an existing Linkler bookmark collection](#subscribe-to-an-existing-linkler-bookmark-collection)” below.)
- All of Linkler’s bookmark collections, and the list of bookmark collections to which a user subscribes, are simply text files with Markdown-format links—easy for a human to read and create, and syncable through cloud-syncing services such as Dropbox. (See “[The user’s Linkler directory](#the-users-linkler-directory)” and “[Linkler bookmark-collection files](#linkler-bookmark-collection-files)” below.)
- Linkler uses native SwiftUI menus and windows and targets macOS 14 and later. (However, I have tested it only in macOS 27 Golden Gate.)

## Populate Linkler with bookmarks

### Bookmark a webpage or webpages currently open in a browser

You can bookmark the active tab of a browser (or all tabs in a browser window) when that browser is the active app.[^BROWSER_MUST_BE_ACTIVE_APP]

[^BROWSER_MUST_BE_ACTIVE_APP]: The browser must be the active app (e.g., the browser’s name must appear immediately to the right of the  menu in the menu bar) when you activate Linkler’s status menu in order for Linkler to know what URL you want to bookmark. (This explains why this bookmarking functionality isn’t available using Linkler’s Manager window but only through Linkler’s status menu, which doesn’t change the active app to Linkler.)

#### Bookmark the active tab in the active browser window

There are two ways to quickly bookmark the currently active browser tab: The first is likely faster (once you know the keyboard shortcut), but you may want to ultimately move the resulting bookmark into a different folder location later. The second method requires a little more mousing, but the resulting bookmark winds up where you want it the first time.

After making sure that (a) the desired browser is the active app, (b) the desired browser window is active, and (c) the desired tab is the active tab:

- Use a keyboard shortcut to create a bookmark in Linkler’s dedicated “⚡️ Quick Links” folder.
	- From the keyboard, hit `⌃⌥⌘B` (control-option-command B). This puts a bookmark of the active tab into the “⚡️ Quick Links” folder, from where you can relocate it if necessary.
- Use Linkler’s status menu to create a bookmark in any folder you want. 
	- Within the status menu, navigate to the folder/subfolder into which you want to place the new bookmark and choose **Bookmark Current URL Here**.

Regarding the first method:
- The hotkey can be changed (a) in the **Shortcut** tab of Linkler’s settings or (b) in the terminal (see “[Change the keyboard shortcut for quickly bookmarking the active tab using the terminal](#change-the-keyboard-shortcut-for-quickly-bookmarking-the-active-tab-using-the-terminal)” below).
- The “⚡️ Quick Links” folder is automatically created by Linkler and is dedicated to playing this role of housing these quickly captured bookmarks. This folder is always listed last of all top-level folders by Linkler.[^QUICKLINKS_NOT_IN_SUBSCRIPTION_LIST] It cannot be reordered.

[^QUICKLINKS_NOT_IN_SUBSCRIPTION_LIST]: This folder is *not* listed in the user’s subscription list, since it is automatically created. (See “[Subscriptions and the Linkler subscription list](#subscriptions-and-the-linkler-subscription-list).”)

#### Bookmark all of the tabs in the active browser window
You can bookmark all of the tabs in the active browser window using the same technique as the more-mousey method for bookmarking a single tab. (See “[Bookmark the active tab in the active browser window](#bookmark-the-active-tab-in-the-active-browser-window)” above.)

After making sure that (a) the desired browser is the active app and (b) the desired browser window is active, use the Linkler status menu and navigate to the folder/subfolder into which you want to place the new bookmarks and choose **Bookmark All Tabs in Current Window** to add the window’s tabs in order.[^ALL_TABS_CAVEATS]

[^ALL_TABS_CAVEATS]: Browser-internal pages with unsupported URL schemes are skipped. Waterfox may briefly select each tab to read it and then restore the original selection.


### Manually add a bookmark
You can manually add a bookmark (for example, if you have the URL but don’t have the webpage open in any browser) in any subfolder.

In the Manager window, right-click on any folder and choose **New Bookmark…**.

This presents a “New Bookmark” dialog box with two text fields: “Title” and “URL”. Underneath “New Bookmark,” it states “Save in ‘*Some folder*’” so that you can confirm the destination before clicking the “Save” button.

###  Import bookmarks exported from a browser

You can import bookmarks from a browser, if you export the bookmarks in that browser as an `.html` file: Use Linkler’s **File » Import Bookmarks…** command, which presents an Open file dialog.

After selecting the .html file in the Open dialog, Linkler creates a new top-level folder of bookmarks.

Linkler creates bookmarks from `http`, `https`, and absolute file URLS (e.g., `file:///`) and skips browser-specific metadata.

Note that, when browsers export their bookmarks, they often add one or two higher-level wrapping folders that undesirably bury the ones you care about. You can promote the desired bookmark folder in Linkler’s Manager window using drag-and-drop (see “[Organize and reorganize bookmarks](#organize-and-reorganize-bookmarks)” below). You can instead create more-targeted exports using, for example, the “[Selective Bookmarks Export Tool](https://github.com/LightAPIs/free-export-bookmarks)” browser extension, which is available for all major browsers.

### Subscribe to an existing Linkler bookmark collection
You may have access to an existing Linkler bookmark collection. This would be a Markdown-formatted text file (extension `.md`) with links and perhaps hierarchical headings. (See “[Linkler bookmark-collection files](#linkler-bookmark-collection-files)” below.)

You can “subscribe” to that bookmark collection by using Linkler’s **File » Subscribe…** command, which presents an Open file dialog.

After navigating to and choosing the Markdown file, Linkler will create a new top-level of bookmarks from that file, maintaining the hierarchical structure specified there.

Alternatively, you can directly edit the user’s subscriptions list and add the Markdown file to it. (See “[Subscriptions and the Linkler subscription list](#subscriptions-and-the-linkler-subscription-list)” below.)

### Organize and reorganize bookmarks

You can organize and reorganize your Linkler bookmark collections by the following operations, all of which occur in Linkler’s Manager window (not the status menu):
- add, remove, or rename a folder of bookmarks
- add or remove a bookmark or edit its title and/or URL
- reorder and change the hierarchical relationships between folders of bookmarks using drag-and-drop

#### Folder operations

##### Add a folder

Adding a new top-level folder has slightly different options and instructions than adding a subfolder.

To add a new top-level folder, either:
- Click the “Folder+” icon (<img src="docs/images/folder.badge.plus.png" width="16" alt="Linkler’s new-folder icon">) in the toolbar of the Manager window
- Right-click in an empty region of the Manager window (e.g., either to the right of or below the displayed folders) and choose **Add folder…**.

To add a new subfolder, in the Manager window, navigate to and locate the folder into which you want to add a subfolder. Right-click on that folder and select **Add Folder…**.

Whichever mechanism you use to summon the Add Folder dialog box, you’ll enter the desired folder name there.

##### Remove or unsubscribe from a folder

If a user doesn’t want to see a folder of bookmarks show up in their menus, simply remove it using the Manager window: Navigate to and locate the folder you don’t want to see, and then right-click on it and select whichever of **Unsubscribe/Remove Folder** or **Remove Folder…** you see. (This depends on whether the folder is top level or a subfolder, respectively.[^REMOVE_UNSUBSCRIBE_DIFFERENCE])

[^REMOVE_UNSUBSCRIBE_DIFFERENCE]: Removing vis-à-vis unsubscribing from a folder typically looks the same to a user. If the folder of bookmarks is stored outside the user’s Linkler directory, it’s assumed that other users might want to subscribe to it. Thus, if one user wants to “remove” that folder, the source file is retained but the folder is simply not displayed to the removing user, i.e., that user unsubscribes from it. However, if a user removes a folder of bookmarks that corresponds to a Linkler bookmark collection Markdown file in that user’s Linkler directory, Linkler deletes that Markdown file. Therefore, don’t place any Linkler bookmark collection in a user’s Linkler directory if you want other users to be able to subscribe to it.

##### Rename a folder
To rename a folder, in the Manager window, navigate to and locate the folder you want to rename. Then right-click on it and select **Rename Folder…**. This will present a dialog box showing the current folder name in an editable text field. Edit that text and click “Save” (or bail out with “Cancel”.)

#### Bookmark operations

##### Removing a bookmark
To remove a bookmark, in the Manager window, navigate to and locate the bookmark you want to remove. Right-click on that bookmark and select **Delete Bookmark…**. Before deleting, Linkler presents a “Delete Bookmark?” confirmation dialog.

##### Editing a bookmark’s title and/or URL
To edit a bookmark’s title and/or URL, in the Manager window, navigate to and locate the bookmark you want to edit. Right-click on that bookmark and select **Edit Bookmark…**. This presents a dialog box with two editable text fields: “Title” and “URL”.

#### Reordering bookmarks and folders

You can reorder folders and bookmarks, including moving folders into or out from other folders, using the Manager window.

Note that, within a folder that has both bookmarks and subfolders, the bookmarks are necessarily listed first followed by the folders.[^WHY_BOOKMARKS_BEFORE_FOLDERS]

[^WHY_BOOKMARKS_BEFORE_FOLDERS]: This is a limitation imposed by using a Markdown document to represent a folder’s hierarchical structure. Whereas a browser’s internal bookmark representation allows bookmarks and folders to be intermingled, a bookmark folder in Markdown can be immediately followed only by another bookmark folder, not by a “loose bookmark.” A Markdown heading can *begin* the contents of a folder, but there’s no closing tag to a heading in Markdown. A “folder” of bookmarks that begins with a heading can be ended only with a heading of that level or numerically lower (to be clear, for example, a heading-2 can be ended with a next heading-2 or a next heading-1). Thus, you can’t have loose bookmarks between two subfolders with Markdown, but you can with a browser’s bookmarks. As a result, all loose bookmarks within a folder must be listed before the first subfolder.

- Drag-and-drop a bookmark or folder onto a folder to move it inside.
- Drag-and-drop a bookmark or folder between rows to place an item before another of the same kind.
- Drag-and-drop a subfolder either (a) between two top-level folders or (b) below the last top-level folder to promote it to a top-level folder.

Note that the “⚡️ Quick Links” folder, which is automatically created by Linkler, is always the last top-level folder displayed.

## Open bookmark(s) in the default browser or a chosen browser

By default, Linkler respects the user’s choice of default browser set in System Settings » Desktop & Dock » Default web browser. Alternatively, Linkler can target a particular browser (regardless of whether it’s the user’s default browser). By default, Linkler works with the following browsers: Google Chrome, Helium, Safari, and Waterfox. See the section “[Add or remove browsers as targets for opening bookmarks](#add-or-remove-browsers-as-targets-for-opening-bookmarks)” below to add or subtract browsers from this list.

The user can open in the specified browser either
- a particular bookmark
- an entire folder of bookmarks

using either
- Linkler’s status menu
- Linkler’s Manager window.

### Open a single bookmark in the default browser or a chosen browser

In either (a) Linkler’s status menu or (b) Linkler’s Manager window:
- Navigate through the folders and subfolders, if necessary, to find the bookmark you want to open.
- Hover over (or right-click on) the bookmark to open a submenu that gives you the following options:
	- Open in Default Browser
	- —————————————
	- Open in Google Chrome
	- Open in Helium
	- Open in Safari
	- Open in Waterfox
- Click the browser option you want, and that browser will open a new window and display the site corresponding to that bookmark.

### Open a folder of bookmarks in a single window of the default browser or a chosen browser
You can open all of a folder’s bookmarks in the browser of your choice using either (a) Linkler’s status menu or (b) Linkler’s Manager window. (This opens only those bookmarks that are at the root level of that folder. It doesn’t open bookmarks in subfolders of that folder.)

#### In Linkler’s status menu
- Navigate through the folders and subfolders, if necessary, to find the folder whose bookmarks you want to open.
- Hover over that folder to open a submenu, split vertically.
	- The top of that submenu shows you any bookmarks and any subfolders in that folder. 
	- If that folder *does* have root-level bookmarks, you’ll see at the bottom the options:
		- —————————————
		- Open All in Default Browser
		- Open All in > *(which opens a submenu to select the particular browser you want)*
- Click the browser option you want, and that browser will open a new window and create a tab for each bookmark.

## Advanced topics



### Linkler’s bookmark-management architecture

> [!TIP]
> 
> A typical user does *not* need to know the information in this section. For example, it’s possible for a user to create and > maintain a robust set of bookmarks without knowing the inner workings of how Linkler manages them under the hood.
> 
> However, the following may be of interest to those with certain more-advanced usecases, such as:
> - You want to sync some or all of your bookmarks either/both (a) with yourself on another Mac and/or (b) with others.
> - You want to programmatically configure user accounts.

The main elements of Linkler’s bookmark-management architecture are:
- Each user’s Linkler directory. (See “[The user’s Linkler directory](#the-users-linkler-directory)”)
- Linkler bookmark-collection Markdown files. (See “[Bookmark collections](#bookmark-collections)”)
- Each user’s subscription list. (“[A user’s subscription list](#a-users-subscription-list)”)

#### The user’s Linkler directory

Each user has a designated Linkler directory. This is where the following reside:
- The user’s subscription list, `0_Linkler_list_of_subscriptions.jsonl`. (See “[A user’s subscription list](#a-users-subscription-list).”)
- `⚡️ Quick Links.md`, the Linkler bookmark collection corresponding to the “⚡️ Quick Links” folder.
- Linkler bookmark-collection Markdown files corresponding to any top-level folder of bookmarks that Linkler itself creates, for example, if the user executes an **Add Folder…** command.
- Optionally, Linkler bookmark-collection Markdown files created other ways, for example, manually created, or harvested from someone else’s Linkler installation, may reside in the user’s Linkler directory.[^OPTIONAL_LBCF_IN_LINKLER_DIRECTORY]

[^OPTIONAL_LBCF_IN_LINKLER_DIRECTORY]: This type of file residing in this directory is optional in two senses: (a) these manually created bookmark collections need not exist and (b) if they exist, then need not reside in the user’s Linkler directory.

The default location for a user’s Linkler directory is `~/Documents/Linkler`. The location of the user’s Linkler directory can be changed in two ways:
- in the **Configuration** tab of Linkler’s settings
- from the terminal, by executing a command such as:
```sh
defaults write com.virtualperfection.linkler ConfigPath -string "$HOME/Library/CloudStorage/Dropbox/path/to/desired_Linkler_folder
```

Nevertheless, the user can subscribe to a bookmark-collection Markdown file located elsewhere, not just in the user’s Linkler directory. This enables users to subscribe to shared bookmark collections that reside outside their home directories.



#### Bookmark collections

Every top-level folder of bookmarks corresponds to a Markdown-formated text file (called a Linkler bookmark collection) which provides:
- the name of the top-level folder
- the names and hierarchy of all the subfolders
- for each bookmark, a (title, link) pair defining that bookmark
- in what folder each bookmark belongs

A bookmark-collection file has the following characteristics:
- its file extension is `.md`
- it uses Markdown headings to indicate the top-level folder’s name and Markdown subheadings to indicate subfolders
- it uses Markdown-formatted links for each bookmark (e.g., `[TItle](https://example.com)`)
- it uses Markdown-list formatting for the lists of bookmarks (e.g., a `-` as the first character on a line, followed by a space and then the text of the bookmark specification)

For example, here is an example Linkler bookmark collection, with filename `📰 News sites.md`:
```md
# 📰 News sites
## US news
- [The New York Times](https://www.nytimes.com/)
- [The Washington Post](https://www.washingtonpost.com/)
- [The Guardian](https://www.theguardian.com/us)
### US sports news
- [ESPN](https://www.espn.com/)
- [CBS Sports](https://www.cbssports.com/)
- [Yahoo Sports](https://sports.yahoo.com/)
## Local news
- [San Francisco Chronicle](https://www.sfchronicle.com/)
- [The Oaklandside](https://oaklandside.org/)
```
A Linkler bookmark-collection file can reside in a user’s Linkler directory, but it need not.

#### A user’s subscription list
For each user, Linkler maintains a subscription list in a text file named `0_Linkler_list_of_subscriptions.jsonl` that resides in the user’s Linkler directory.

This file contains a list of paths, with a path for each Linkler bookmark collection the user wants (with the exception of the “⚡️ Quick Links” folder, which is automatically present).

Each path can be either (a) an absolute path or (b) a relative path, relative to the user’s Linkler directory.
- In an absolute path, a tilde ('~') will be expanded to the user’s home directory.
- For example of a path relative to the user’s Linkler directory: The example Linkler bookmark collection `📰 News sites.md`, which resides in the user’s Linkler directory, could be referenced in the user’s subscription list simply by the relative path `"📰 News sites.md"`.

The user’s subscription list can include paths that point into the user’s Linkler directory but also include paths that are external to the user’s Linkler directory.


### Subscriptions and the Linkler subscription list
Subscriptions allow a user to define some or all of the user’s bookmarks by specifying one of more Markdown files of bookmarks to subscribe to. By subscribing to a Markdown file of bookmarks:
- The user will receive any changes to the bookmarks in that file either (a) when Linkler launches, (b) whenever the user chooses Linkler’s **Refresh** command,[^REFRESH] or (c) whenever the user adds, deletes, or makes a change to any of the bookmarks in the corresponding bookmark folder, which automatically triggers a **Refresh**..
- If the user adds, deletes, or makes a change to any of the bookmarks in the corresponding bookmark folder, Linkler will update the appropriate Markdown file so that other users that subscribe to that Markdown file will also see those changes to bookmark. (This assumes that the user has write permissions for that Markdown file.)



In that directory, create `0_Linkler_list_of_subscriptions.jsonl`. Put one JSON string per line, in the order you want the folders displayed. Paths can be absolute, start with `~/`, or be relative to the subscriptions directory. Use JSON escaping for quotes and backslashes. Linkler also accepts blank lines and whole-line comments beginning with `#` or `//`.

```jsonl
# Shared and personal bookmarks
"~/Library/CloudStorage/Dropbox/Shared/Research.md"
"Reference.md"
```

Use **Subscribe…** in the toolbar of the Manager window or the blank-area context menu to select an existing Markdown file. Linkler checks subscriptions and bookmark files at launch, when the menu-bar menu opens, when the bookmark manager comes forward, and on Refresh. On launch, if there is no subscriptions file, Linkler creates one from a commented template. An empty subscriptions list opens an empty manager. Linkler loads the available files and lists subscription problems in one warning. Files you can read but cannot write show **Editing disabled**.








[^REFRESH]: The **Refresh** command re-reads all the Markdown files of bookmarks to which the user is subscribed, ensuring the user sees the latest versions of the files. The user can execute the **Refresh** command by either (a) `⌘R` when Linkler is the active app, (b) by choosing **File » Refresh** from Linkler’s application menuu, or (c) choosing **Refresh** from Linkler’s status menu.

Whenever the user constructs a new top-level folder of bookmarks, that creates a new Markdown file, in the user’s Linkler directory, to which the user is automatically subscribed.



Linkler looks in `~/Documents/Linkler` by default. To use another directory, set this per macOS login:

```sh
defaults write com.virtualperfection.linkler ConfigPath -string \
  "$HOME/Library/CloudStorage/Dropbox/path/to/Linkler"
```



### Linkler bookmark-collection files

Each top-level folder of bookmarks corresponds to a single Markdown file. The name of the bookmark folder is given by the level-1 heading (e.g., `# Accounts to review`) within the Markdown file.[^FOLDER_NAME_WHEN_MARKDOWN_FILE_IS_EMPTY] Second-level and deeper headings within the Markdown file correspond to subfolders of bookmarks.

[^FOLDER_NAME_WHEN_MARKDOWN_FILE_IS_EMPTY]: If the Markdown file is empty, an empty folder of bookmarks is created and its name is the filename of the empty Markdown file (sans extension). A later-provided level-1 heading different from the filename would rename the folder next time it reads the file.




## Markdown

```markdown
# Research
- [Example](https://example.com/)

## References
[Apple Developer](https://developer.apple.com/)
```

Use a level-one heading on the first line, levels two through six for subfolders, and standalone Markdown links (optionally prefixed with a dash or asterisk). An empty file appears under its filename. Its first edit creates a level-one heading. Use **Add Folder…** on a writable folder to create a subfolder in the same Markdown file. Each folder’s **Open All** applies to its direct links. Refresh reloads the configured files and preferences. Editing an existing bookmark rereads its file before saving and replaces that bookmark’s line atomically.

### Add or remove browsers as targets for opening bookmarks

The set of targetable browsers is defined by their bundle IDs. By default, Linkler lets you open bookmarks in the following browsers, specified by their bundle IDs:
- Chrome ("com.google.chrome")
- Helium ("net.imput.helium")
- Safari ("com.apple.safari")
- Waterfox ("net.waterfox.waterfox")

You can change the list of targetable browsers using the terminal, using the following command as a model:[^BACKSLASH_LINE_ENDS]
```sh
defaults write com.virtualperfection.linkler BrowserBundleIDs -array \
  com.google.Chrome \
  net.imput.helium \
  com.apple.Safari \
  net.waterfox.waterfox
```
by adding the bundle ID of a different browser,[^FIND_BUNDLE_ID] or deleting the bundle ID of a browser you want to remove from the list.

> [!IMPORTANT]
> Linkler currently supports (a) opening an entire folder of bookmarks into a single browser window and (b) capturing the active tab of the active browser **only for Chrome, Helium, Safari, and Waterfox**.[^BROWSER_COMPATIBILITY_ISSUES] Thus, while most of Linkler’s functionality can be extended to additional browsers by a single `defaults write` command, capturing a browser’s current URLs and opening a folder of bookmarks in a single browser window would require browser-specific modifications in Linkler. Feel free to fork and ask Codex, Claude, etc. to make the necessary modifications.

[^BACKSLASH_LINE_ENDS]: The backslash (“\”) at the end of each line allows the command to continue to the next line. The backslash must be the last character on the line: no whitespace character may follow it.

[^FIND_BUNDLE_ID]: You’ll need the bundle ID of any browser you want to add. Either (a) see “[Get the bundle ID for a Mac app](https://support.apple.com/guide/deployment/get-the-bundle-id-for-a-mac-app-dep0af2cd611/web),” Apple Platform Development, or (b) in the terminal, the following command prints the bundle ID: `mdls -name kMDItemCFBundleIdentifier -r /Applications/Safari.app`, where `/Applications/Safari.app` would be replaced by the path to the browser you want to add.

[^BROWSER_COMPATIBILITY_ISSUES]: To bookmark the current tab, Linkler uses (a) a browser-specific AppleScript for Safari, Chrome, and Helium and (b) macOS Accessibility to read the URL and title of the current tab for Waterfox. For opening all bookmarks in a folder in a single browser window, Linkler uses (a) Apple Events for Safari, Chrome, and Helium and (b) macOS Accessibility for Waterfox.

To restore the default set of targetable browsers:
```sh
defaults delete com.virtualperfection.linkler BrowserBundleIDs
```

### Change the keyboard shortcut for quickly bookmarking the active tab using the terminal
In addition to configuring the keyboard shortcut for quickly bookmarking the active tab in Linkler’s Settings, you can do this in the terminal by executing a command such as:

```sh
defaults write com.virtualperfection.linkler QuickBookmarkHotKey -string 'control+option+command+B'
```

Use a letter or digit and include Control or Command. Option and Shift are also available. Refresh or relaunch Linkler after changing this key in Terminal.


## Developer topics
### Build

Build and run the Linkler scheme from `Linkler.xcodeproj`, or use:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project Linkler.xcodeproj -scheme Linkler \
  -configuration Debug -derivedDataPath build build
```

The resulting app is at `build/Build/Products/Debug/Linkler.app`. Safari may prompt for permission to let Linkler automate it.

The initial browser window implementations need hands-on verification. Extended selection, duplication, export, and Linkler’s incoming AppleScript interface are still pending.
