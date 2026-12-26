# Linkler — a macOS browser-agnostic bookmark manager

<img src="docs/images/Linkler_in_action.png" alt="Linklerin action">

> [!TIP]
> [**Download Linkler for macOS**](https://github.com/jimratliff/linkler/releases/latest)

## Overview
Linkler is a native-macOS browser-independent bookmark-management app inspired by the UI and functionality of Otto Bruni’s [Bookmark Bar](https://www.8mobile.org/bookmarkbar/), but aimed at a very specific, perhaps idiosyncratic, use case:
- Multiple users, each of whom wants to subscribe to a user-specific subset of shared bookmark collections—in addition to creating and opening the user’s private bookmarks.
- Each user’s set of Linkler bookmark collections should be able to be synced across Macs by placing the user’s Linkler configuration directory in a cloud-syncing directory (e.g., Dropbox).
- Configuration of both Linkler and its associated bookmark collections should be amenable to declarative automation.[^DECLARATIVE-AUTOMATION]

[^DECLARATIVE-AUTOMATION]: In my case, I use [GenoMac-user](https://github.com/jimratliff/GenoMac-user) to automate the configuration of these users.

Rather than create and store bookmarks specifically in a particular browser, create and store them in Linkler, from which you can open them in any browser you want.

- [Overview](#overview)
- [Features](#features)
- [Populate Linkler with bookmarks](#populate-linkler-with-bookmarks)
	- [Bookmark a webpage or webpages currently open in a browser](#bookmark-a-webpage-or-webpages-currently-open-in-a-browser)
	- [Manually add a bookmark](#manually-add-a-bookmark)
	- [Import bookmarks exported from a browser](#import-bookmarks-exported-from-a-browser)
	- [Subscribe to an existing Linkler bookmark collection](#subscribe-to-an-existing-linkler-bookmark-collection)
	- [Organize and reorganize bookmarks](#organize-and-reorganize-bookmarks)
- [Open bookmark(s) in the default browser or a chosen browser](#open-bookmarks-in-the-default-browser-or-a-chosen-browser)
	- [Open a single bookmark in the default browser or a chosen browser](#open-a-single-bookmark-in-the-default-browser-or-a-chosen-browser)
	- [Open a folder of bookmarks in a single window of the default browser or a chosen browser](#open-a-folder-of-bookmarks-in-a-single-window-of-the-default-browser-or-a-chosen-browser)
- [Export bookmarks to a browser](#export-bookmarks-to-a-browser)
- [Advanced: Linkler’s bookmark-management architecture](#advanced-linklers-bookmark-management-architecture)
	- [The user’s Linkler directory](#the-users-linkler-directory)
	- [Linkler bookmark collections](#linkler-bookmark-collections)
	- [A user’s subscription list](#a-users-subscription-list)
- [Miscellaenous advanced topics](#miscellaneous-advanced-topics)
	- [Add or remove browsers as targets for opening bookmarks](#add-or-remove-browsers-as-targets-for-opening-bookmarks)
	- [Change the keyboard shortcut for quickly bookmarking the active tab using the terminal](#change-the-keyboard-shortcut-for-quickly-bookmarking-the-active-tab-using-the-terminal)
	- [What Linkler does during a Refresh](#what-linkler-does-during-a-refresh)
- [Feedback and contributions](#feedback-and-contributions)
- [Developer topics](#developer-topics)
	- [Build](#build)


## Features
- Free and open source, made available under the [MIT License](https://opensource.org/license/mit).
- The downloadable app is compiled exclusively for Apple silicon (M-series processor), signed with an Apple Developer ID certificate, and notarized by Apple.[^INTEL_UNKNOWN]
- Linkler presents to the user three primary UI elements:
	- a status menu (i.e., in the right-most side of the menu bar), labeled by an icon (viz., outline of a bookmark ribbon with a V-shaped notch at the bottom): <img src="docs/images/bookmark.png" width="16" alt="Linkler’s outline bookmark icon">.
	- a bookmark-management window (the Manager) that can be displayed by choosing **Manage Bookmarks…** from the status menu.
	- Linkler’s settings, which can be accessed by choosing **Settings…** from the status menu.
- A user can open a bookmark (or folder of bookmarks) in the default browser or in any particular browser. (See “[Open bookmark(s) in the default browser or a chosen browser](#open-bookmarks-in-the-default-browser-or-a-chosen-browser)” below.)
- By default, Linkler works with the following browsers: Google Chrome, Helium, Safari, and Waterfox. See the section “[Add or remove browsers as targets for opening bookmarks](#add-or-remove-browsers-as-targets-for-opening-bookmarks)” below to add or subtract browsers from this list.
- Bookmarks can be organized in a nested hierarchy of subfolders. These folders and their bookmarks can be renamed and reorganized (using drag-and-drop) in the Manager window. See “[Organize and reorganize bookmarks](#organize-and-reorganize-bookmarks)” below.
- Bookmarks and/or bookmark collections can be added by:
	- Bookmarking the current URL that is displayed by a browser (or bookmarking all the tabs in the active browser window). (See “[Bookmark a webpage or webpages currently open in a browser](#bookmark-a-webpage-or-webpages-currently-open-in-a-browser)” below.)
	- Manually adding a bookmark in any subfolder by specifying a URL and the title you want to associate with that URL. (See “[Manually add a bookmark](#manually-add-a-bookmark)” below.)
	- Importing an `.html` file of bookmarks exported by a browser. (See “[Import bookmarks exported from a browser](#import-bookmarks-exported-from-a-browser)” below.)
	- Subscribing to one or more existing Linkler bookmark-collection files. (See “[Subscribe to an existing Linkler bookmark collection](#subscribe-to-an-existing-linkler-bookmark-collection)” below.)
- All of Linkler’s bookmark collections, and the list of bookmark collections to which a user subscribes, are plain-text files with Markdown-format links—easy for a human to read and create, and syncable through cloud-syncing services such as Dropbox. (See “[Advanced: Linkler’s bookmark-management architecture](#advanced-linklers-bookmark-management-architecture)” below.)
- Linkler uses native macOS interface components provided by AppKit and SwiftUI and targets macOS 14 and later. (However, I have tested it only in macOS 27 Golden Gate.) Linkler is macOS agent application, so it doesn’t clutter your Dock or show up when cycling through your running applications with `⌘⇥`.

[^INTEL_UNKNOWN]: Building Linkler from source for Intel-based Macs may be possible, but has not been tested.

[**Download Linkler for macOS**](https://github.com/jimratliff/linkler/releases/latest)

## Populate Linkler with bookmarks

### Bookmark a webpage or webpages currently open in a browser

You can bookmark the active tab of a browser (or all tabs in a browser window) when that browser is the active app.[^BROWSER_MUST_BE_ACTIVE_APP] (The first time Linkler is asked to do this for a particular browser, macOS may request certain authorization from the user.[^AUTHORIZATION_TO_CAPTURE_TABS])

[^BROWSER_MUST_BE_ACTIVE_APP]: The browser must be the active app (e.g., the browser’s name must appear immediately to the right of the  menu in the menu bar) when you activate Linkler’s status menu in order for Linkler to know what URL you want to bookmark. (This explains why this bookmarking functionality isn’t available using Linkler’s Manager window but only through Linkler’s status menu, which doesn’t change the active app to Linkler.)

[^AUTHORIZATION_TO_CAPTURE_TABS]: For Google Chrome, Helium, and Safari, Linkler uses AppleScript to retrieve the titles and URLs of browser tabs. The relevant permissions are managed in System Settings » Privacy & Security » Automation. For Waterfox, Linkler uses the macOS Accessibility API. The location of the relevant permission settings depends on your macOS version (which is System & App Protection Override, beginning in macOS 27.3).

#### Bookmark the active tab in the active browser window

There are two ways to bookmark the currently active browser tab: The first is likely faster (once you know the keyboard shortcut), but, if you use that method, you may ultimately want to move the resulting bookmark into a different folder location later. The second method requires a little more mousing, but the resulting bookmark winds up where you want it the first time.

After making sure that (a) the desired browser is the active app, (b) the desired browser window is active, and (c) the desired tab is the active tab:

- Use a keyboard shortcut to create a bookmark in Linkler’s dedicated “⚡️ Quick Links” folder.
	- From the keyboard, hit the Quick Bookmark hotkey `⌃⌥⌘B` (control-option-command B). This puts a bookmark of the active tab into the “⚡️ Quick Links” folder, from where you can relocate it if necessary.
- Use Linkler’s status menu to create a bookmark in any folder you want. 
	- Within the status menu, navigate to the folder/subfolder into which you want to place the new bookmark and choose **Bookmark Current URL Here**.

Regarding the first, quicker method:
- The Quick Bookmark hotkey can be changed (a) in the **Shortcut** tab of Linkler’s settings or (b) in the terminal[^TERMINAL_CAPITALIZATION] (see “[Change the keyboard shortcut for quickly bookmarking the active tab using the terminal](#change-the-keyboard-shortcut-for-quickly-bookmarking-the-active-tab-using-the-terminal)” below).
- The “⚡️ Quick Links” folder is automatically created by Linkler when Linkler launches and is dedicated to playing this role of housing these quickly captured bookmarks. This folder is always listed last of all top-level folders by Linkler.[^QUICKLINKS_NOT_IN_SUBSCRIPTION_LIST] It cannot be reordered.

[^TERMINAL_CAPITALIZATION]: Throughout, I use lowercase “terminal” to refer to any terminal-emulation application, such as Apple’s Terminal, [iTerm](https://iterm2.com/), [Ghostty](https://ghostty.org/), etc.

[^QUICKLINKS_NOT_IN_SUBSCRIPTION_LIST]: This folder is *not* listed in the user’s subscription list, since it is automatically created. (See “[A user’s subscription list](#a-users-subscription-list).”)

#### Bookmark all of the tabs in the active browser window
You can bookmark all of the tabs in the active browser window using the same technique as the more-mousey method for bookmarking a single tab. (See “[Bookmark the active tab in the active browser window](#bookmark-the-active-tab-in-the-active-browser-window)” above.)

After making sure that (a) the desired browser is the active app and (b) the desired browser window is active, use the Linkler status menu and navigate to the folder/subfolder into which you want to place the new bookmarks and choose **Bookmark All Tabs in Current Window** to add the window’s tabs in order.[^ALL_TABS_CAVEATS]

[^ALL_TABS_CAVEATS]: Browser-internal pages with unsupported URL schemes are skipped. Waterfox may briefly select each tab to read it and then restore the original selection.


### Manually add a bookmark
You can manually add a bookmark (for example, if you have the URL but don’t have the webpage open in any browser) in any subfolder.

In the Manager window, right-click on any folder and choose **New Bookmark…**.

This presents a “New Bookmark” dialog box with two text fields: “Title” and “URL”. Underneath “New Bookmark,” it states “Save in ‘*Some folder*’” so that you can confirm the destination before clicking the “Save” button.

###  Import bookmarks exported from a browser

You can import bookmarks from a browser, if you first export the bookmarks in that browser as an `.html` file: Choose **Import Bookmarks…** from Linkler’s status menu, which presents an Open file dialog.

After selecting the .html file in the Open dialog, Linkler creates a new top-level folder of bookmarks.

Linkler creates bookmarks from `http`, `https`, and absolute file URLS (e.g., `file:///`) and skips browser-specific metadata.

Note that, when browsers export their bookmarks, they often add one or two higher-level wrapping folders that undesirably bury the ones you care about. You can promote the desired bookmark folder in Linkler’s Manager window using drag-and-drop (see “[Organize and reorganize bookmarks](#organize-and-reorganize-bookmarks)” below). You can instead create more-targeted exports using, for example, the “[Selective Bookmarks Export Tool](https://github.com/LightAPIs/free-export-bookmarks)” browser extension, which is available for all major browsers.

### Subscribe to an existing Linkler bookmark collection
You may have access to an existing Linkler bookmark collection. This would be a Markdown-formatted text file (extension `.md`) with links and perhaps hierarchical headings. (See “[Linkler bookmark collections](#linkler-bookmark-collections)” below.)

You can “subscribe” to that bookmark collection by using the **Subscribe…** button in the Manager window’s toolbar, which presents an Open file dialog. Then navigate to and choose the Markdown file you want to which you want to subscribe.[^DIRECTLY_EDIT_SUBSCRIPTION_LIST]

[^DIRECTLY_EDIT_SUBSCRIPTION_LIST]: Alternatively, you can directly edit the user’s subscriptions list and add the path to the Markdown file. (See “[A user’s subscription list](#a-users-subscription-list).”)

When you subscribe to a Linkler bookmark collection, Linkler creates a new top-level folder of bookmarks from that file, maintaining the hierarchical structure specified there.

By subscribing to a Markdown file of bookmarks:
- The user will receive any changes made by others to the bookmarks in that file whenever a **Refresh** occurs. (See “[What Linkler does during a Refresh](#what-linkler-does-during-a-refresh)” below.)
- If the user adds, deletes, or makes a change to any of the bookmarks in the corresponding bookmark folder, Linkler will update the subscribed Linkler bookmark-collection file so that other users who subscribe to that Linkler bookmark-collection file will also see those changes.

### Organize and reorganize bookmarks

You can organize and reorganize your Linkler bookmark collections by the following operations, all of which occur in Linkler’s Manager window (not the status menu):[^LACKING_WRITE_PERMISSION]
- add, remove, or rename a folder of bookmarks
- add or remove a bookmark or edit its title and/or URL
- reorder bookmarks and folders of bookmarks and change the hierarchical relationships between folders of bookmarks using drag-and-drop

[^LACKING_WRITE_PERMISSION]: If a folder of bookmarks corresponds to a Linkler bookmark-collection file to which the user cannot write, that folder will show **Editing disabled**.

#### Folder operations

##### Add a folder

Adding a new top-level folder has slightly different options and instructions than adding a subfolder.

To add a new top-level folder,[^NEW_FOLDER_CREATES_FILE] either:
- Click the “Folder+” icon (<img src="docs/images/folder.badge.plus.png" width="16" alt="Linkler’s new-folder icon">) in the toolbar of the Manager window
- Right-click in the empty region of the Manager window below the displayed folders and choose **Add folder…**.

[^NEW_FOLDER_CREATES_FILE]: Whenever the user constructs a new top-level folder of bookmarks, that creates a new Linkler bookmark-collection Markdown file, in the user’s Linkler directory, to which the user is automatically subscribed. (See “[Linkler bookmark collections](#linkler-bookmark-collections).”)

To add a new subfolder, in the Manager window, navigate to and locate the folder into which you want to add a subfolder. Right-click on that folder and select **Add Folder…**.

Whichever mechanism you use to summon the Add Folder dialog box, you’ll enter the desired folder name there.

##### Remove or unsubscribe from a folder

If you don’t want to see a folder of bookmarks show up in your menus, simply remove it using the Manager window: Navigate to and locate the folder you don’t want to see, and then right-click on it and select whichever of **Unsubscribe/Remove Folder** or **Remove Folder…** you see. (This depends on whether the folder is top level or a subfolder, respectively.[^REMOVE_FOLDER])

The “⚡️ Quick Links” folder cannot be removed.

[^REMOVE_FOLDER]: (A) If the folder being removed is a top-level folder, than you’re unsubscribing from it. (1) If that folder’s Linkler bookmark-collection file lies outside of the user’s Linkler directory, its path is removed from the subscription list (so that the user will not see these bookmarks), but the file is retained (so that users’ subscriptions don’t break). (2) If that folder’s Linkler bookmark-collection file lies inside the user’s Linkler directory, that file is moved to the trash. (Therefore, it’s safer not to place any Linkler bookmark collection in a user’s Linkler directory if you want other users to be able to subscribe to it.) (B) If the folder being removed is a subfolder, the corresponding Linkler bookmark-collection file is edited to remove that subfolder’s section from the file, removing the Markdown heading corresponding to the subfolder and removing all of the bookmarks within it.

##### Rename a folder
To rename a folder, in the Manager window navigate to and locate the folder you want to rename. Then right-click on it and select **Rename Folder…**. This will present a dialog box showing the current folder name in an editable text field. Edit that text and click “Save” (or bail out with “Cancel”).[^RENAMING_FOLDER]

[^RENAMING_FOLDER]: If you rename a top-level folder, this changes the level-1 Markdown heading inside its corresponding Linkler bookmark-collection file, without changing the filename of that file. If you rename a subfolder, this changes the corresponding level-2 or deeper Markdown heading in the Linkler bookmark-collection file corresponding to the subfolder’s highest ancestor.

The “⚡️ Quick Links” folder cannot be renamed.

#### Bookmark operations

##### Removing a bookmark
To remove a bookmark, in the Manager window navigate to and locate the bookmark you want to remove. Right-click on that bookmark and select **Delete Bookmark…**. Before deleting, Linkler presents a “Delete Bookmark?” confirmation dialog.[^REMOVE_BOOKMARK]

[^REMOVE_BOOKMARK]: This edits the Linkler bookmark-collection file corresponding to this bookmark’s highest ancestor, removing the Markdown link associated with this bookmark.

##### Editing a bookmark’s title and/or URL
To edit a bookmark’s title and/or URL, in the Manager window navigate to and locate the bookmark you want to edit. Right-click on that bookmark and select **Edit Bookmark…**. This presents a dialog box with two editable text fields: “Title” and “URL”.

#### Reordering bookmarks and folders

You can reorder folders and bookmarks, including moving folders into or out from other folders, using the Manager window:
- Drag-and-drop a bookmark or folder onto a folder to move it inside.[^MOVE_FOLDER_INSIDE]
- Drag-and-drop a bookmark or folder between rows to place an item before another of the same kind (i.e., folder or bookmark).
- Drag-and-drop a subfolder either (a) between two top-level folders or (b) below the last top-level folder to promote it to a top-level folder.[^PROMOTE_FOLDER]

[^MOVE_FOLDER_INSIDE]: If a top-level folder is moved inside another folder, all of its contents are written into the enclosing folder and the path to that moved top-level folder is removed from the user’s Linkler subscription list. If the moved folder previously resided in the user’s Linkler directory, the corresponding Linkler bookmark-collection file is moved to the Trash.

[^PROMOTE_FOLDER]: Promoting a subfolder to the top level creates a new Linkler bookmark collection file, to which the user is then automatically subscribed.

Note that, within a folder that has both bookmarks and subfolders, the bookmarks are necessarily listed first followed by the folders.[^WHY_BOOKMARKS_BEFORE_FOLDERS]

[^WHY_BOOKMARKS_BEFORE_FOLDERS]: This is a limitation imposed by using a Markdown document to represent a folder’s hierarchical structure. Whereas a browser’s internal bookmark representation allows bookmarks and folders to be intermingled, a bookmark folder in Markdown can be immediately followed only by another bookmark folder, not by a “loose bookmark.” (A Markdown heading can *begin* the contents of a folder, but there’s no closing tag to a heading in Markdown.) A “folder” of bookmarks that begins with a heading can be ended only with a heading of that level or numerically lower (to be clear, for example, a heading-2 can be ended with a next heading-2 or a next heading-1). Thus, you can’t have loose bookmarks between two subfolders with Markdown, but you can with a browser’s bookmarks. As a result, all loose bookmarks within a folder must be listed before the first subfolder.

Note that the “⚡️ Quick Links” folder, which is automatically created by Linkler, is always the last top-level folder displayed.

## Open bookmark(s) in the default browser or a chosen browser

By default, Linkler respects the user’s choice of default browser set in System Settings » Desktop & Dock » Default web browser. Alternatively, Linkler can target a particular browser (regardless of whether it’s the user’s default browser).

By default, Linkler works with the following browsers: Google Chrome, Helium, Safari, and Waterfox. See the section “[Add or remove browsers as targets for opening bookmarks](#add-or-remove-browsers-as-targets-for-opening-bookmarks)” below to add or subtract browsers from this list.

The user can open in the specified browser either
- a particular bookmark
- an entire folder of bookmarks

using either
- Linkler’s status menu
- Linkler’s Manager window.

### Open a single bookmark in the default browser or a chosen browser

In either (a) Linkler’s status menu or (b) Linkler’s Manager window:
- Navigate through the folders and subfolders, if necessary, to find the bookmark you want to open.
- If you want to open the bookmark in the default browser, just double-click on it.
- Alternatively, hover over (or right-click on) the bookmark to open a submenu that gives you the following options:
	- Open in Default Browser
	- —————————————
	- Google Chrome
	- Helium
	- Safari
	- Waterfox
- Click the browser option you want, and that browser will display the site corresponding to that bookmark.

### Open a folder of bookmarks in a single window of the default browser or a chosen browser
You can open all of a folder’s bookmarks in the browser of your choice using either (a) Linkler’s status menu or (b) Linkler’s Manager window. (This opens only those bookmarks that are at the root level of that folder. It doesn’t open bookmarks in subfolders of that folder.)

- Navigate through the folders and subfolders, if necessary, to find the folder whose bookmarks you want to open.
- In Linkler’s status menu
	- Hover over that folder to open a submenu, split vertically.
		- The top of that submenu shows you any bookmarks and any subfolders in that folder. 
		- If that folder *does* have root-level bookmarks, you’ll see at the bottom the options:
			- —————————————
			- Open All in Default Browser
			- Open All in > *(which opens a submenu to select the particular browser you want)*
- In Linkler’s Manager window
	- Right-click on that folder to open a submenu
	- If that folder *does* have root-level bookmarks, you’ll see at the top the options:
		- Open All in Default Browser
		- Open All in > *(which opens a submenu to select the particular browser you want)*
- Click the browser option you want, and that browser will open a new window and create a tab for each bookmark.



## Export bookmarks to a browser

To export all currently loaded Linkler bookmark collections, including the “⚡️ Quick Links” folder, choose **Export Bookmarks…** from Linkler’s status menu. Choose a name and location for the HTML file Linkler will create. The file uses the conventional browser bookmark-export format and preserves folder names, bookmark titles, URLs, and their ordering. You can import it using a browser’s bookmark-import feature.

## Advanced: Linkler’s bookmark-management architecture

> [!TIP]
> 
> A typical user does *not* need to know the information in this section. For example, it’s possible for a user to create and maintain a robust set of bookmarks without knowing the inner workings of how Linkler manages them under the hood.
> 
> However, the following may be of interest to those with certain more-advanced usecases, such as:
> - You want to sync some or all of your bookmarks either/both (a) with yourself on another Mac and/or (b) with others.
> - You want to programmatically configure user accounts.

The main elements of Linkler’s bookmark-management architecture are:
- Each user’s Linkler directory. (See “[The user’s Linkler directory](#the-users-linkler-directory)”)
- Linkler bookmark-collection Markdown files. (See “[Linkler bookmark collections](#linkler-bookmark-collections)”)
- Each user’s subscription list. (“[A user’s subscription list](#a-users-subscription-list)”)

### The user’s Linkler directory

Each user has a designated Linkler directory, which is created automatically by Linkler.[^AUTO_CREATION_LINKLER_DIRECTORY] This is where the following reside:
- The user’s subscription list, `0_Linkler_list_of_subscriptions.jsonl`. (See “[A user’s subscription list](#a-users-subscription-list).”)
- `⚡️ Quick Links.md`, the Linkler bookmark collection corresponding to the “⚡️ Quick Links” folder.
- Linkler bookmark-collection Markdown files corresponding to any top-level folder of bookmarks that Linkler itself creates, for example, if the user executes an **Add Folder…** command.
- Optionally, Linkler bookmark-collection Markdown files created other ways, for example, manually created, or harvested from someone else’s Linkler installation, may reside in the user’s Linkler directory.[^OPTIONAL_LBCF_IN_LINKLER_DIRECTORY]

[^AUTO_CREATION_LINKLER_DIRECTORY]: See “[What Linkler does during a Refresh](#what-linkler-does-during-a-refresh)” below.

[^OPTIONAL_LBCF_IN_LINKLER_DIRECTORY]: This type of file residing in this directory is optional in two senses: (a) these manually created bookmark collections need not exist and (b) if they exist, then need not reside in the user’s Linkler directory.

A user can open their Linkler directory by choosing **Open Configuration Folder** from Linkler’s status menu, but typically there’s no reason for a user to directly view the contents of this folder.

The default location for a user’s Linkler directory is `~/Documents/Linkler`. The location of the user’s Linkler directory can be changed in two ways:
- in the **Configuration** tab of Linkler’s settings
- from the terminal, by executing a command such as:
```sh
defaults write com.virtualperfection.linkler ConfigPath -string "$HOME/Library/CloudStorage/Dropbox/path/to/desired_Linkler_folder"
```

**Refresh** or relaunch Linkler after changing the location of the user’s Linkler directory via the terminal.

If a user changes the location of their Linkler directory, the contents of the former location remain there. The user would need to manually move contents from the former location to the new location if the user wanted those settings to follow.

Note that a user can subscribe to a bookmark-collection Markdown file located elsewhere, not just in the user’s Linkler directory. This enables users to subscribe to shared bookmark collections that reside outside their home directories.

### Linkler bookmark collections

Every top-level folder of bookmarks corresponds to a Markdown-formated text file (called a Linkler bookmark collection) which provides:
- the name of the top-level folder
- the names and hierarchy of all the subfolders
- for each bookmark, a (title, link) pair defining that bookmark
- in what folder each bookmark belongs

A bookmark-collection file has the following characteristics:
- its file extension is `.md` or `.markdown` (case insensitive)
- it uses Markdown headings to indicate the top-level folder’s name and Markdown subheadings to indicate subfolders[^BOOKMARK_FOLDER_NAME_FROM_HEADINGS] A nonempty file must begin with level-1 heading. Subfolders can be nested to arbitrary depth (notwithstanding Markdown’s conventional maximum of six levels).
- it uses Markdown-formatted links for each bookmark (e.g., `[Title](https://example.com)`). Each bookmark link must be on its own line. The URL can be `http://`, `https://`, or `file:///`.
- it accepts but doesn’t require Markdown-list formatting for the lists of bookmarks (e.g., a `-` or `*` as the first character on a line, followed by a space and then the text of the bookmark specification)

[^BOOKMARK_FOLDER_NAME_FROM_HEADINGS]: The name of the bookmark folder is given by the level-1 heading (e.g., `# Accounts to review`) within the Markdown file. (If the Markdown file is empty, an empty folder of bookmarks is created and its name is the filename of the empty Markdown file (sans extension). Its first edit creates a level-one heading. A later-provided level-1 heading different from the filename would rename the folder next time it reads the file.) Second-level and deeper headings within the Markdown file correspond to subfolders of bookmarks.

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

This file contains a list of paths, with a path for each Linkler bookmark collection the user wants (with the exception of the “⚡️ Quick Links” folder, which is automatically present in Linkler and therefore doesn’t have an entry in the subscription list).

The order in which the paths are listed in the subscription list determines the order in which the corresponding folders of bookmarks will be displayed in Linkler’s interface, both in the status menu and the Manager window.

Each path can be either (a) an absolute path or (b) a path relative to the user’s Linkler directory.
- In an absolute path, a tilde ('~') will be expanded to the user’s home directory.
- As an example of a path relative to the user’s Linkler directory: The above-example Linkler bookmark collection `📰 News sites.md`, which resides in the user’s Linkler directory, could be referenced in the user’s subscription list simply by the relative path `"📰 News sites.md"`.

The user’s subscription list can include paths that reference Linkler bookmark collections (a) in the user’s Linkler directory or (b) that are external to the user’s Linkler directory.

Here’s an example `0_Linkler_list_of_subscriptions.jsonl` subscription list:
```
# List of subscriptions, as a list of paths, either (a) absolute or (b) relative to user’s Linkler directory.
# Supply one quoted JSON path per line.
# Blank lines are OK.
# Whole-line comments beginning with `#` or `//` are OK.
# Use JSON escaping for quotes and backslashes.
# A tilde ('~') is expanded to the user’s home directory.
# E.g.,
#   "~/Documents/Linkler/Test_bookmarks.md"

"~/Library/CloudStorage/Dropbox/Linkler/📫 Mail.md"
"~/Library/CloudStorage/Dropbox/Linkler/🤖 Cyber.md"
"~/Library/CloudStorage/Dropbox/Linkler/📚 Reference.md"
"~/Library/CloudStorage/Dropbox/Linkler/🔥 Hot.md"
"📰 News sites.md"
"💰 Accounts to review monthly.md"
```
Linkler frequently “refreshes” the user’s subscription list. See “[What Linkler does during a Refresh](#what-linkler-does-during-a-refresh)” below.

## Miscellaneous advanced topics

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
> Linkler currently supports (a) opening an entire folder of bookmarks into a single browser window and (b) capturing the active tab of the active browser (or all tabs of the active window) **only for Chrome, Helium, Safari, and Waterfox**.[^BROWSER_COMPATIBILITY_ISSUES] Thus, while most of Linkler’s functionality can be extended to additional browsers by a single `defaults write` command, capturing a browser’s current URL(s) and opening a folder of bookmarks in a single browser window would require browser-specific modifications in Linkler. Feel free to fork this repo and ask Codex, Claude, etc. to make the necessary modifications.

[^BACKSLASH_LINE_ENDS]: The backslash (“\”) at the end of each line allows the command to continue to the next line. The backslash must be the last character on the line: no whitespace character may follow it.

[^FIND_BUNDLE_ID]: You’ll need the bundle ID of any browser you want to add. Either (a) see “[Get the bundle ID for a Mac app](https://support.apple.com/guide/deployment/get-the-bundle-id-for-a-mac-app-dep0af2cd611/web),” Apple Platform Development, or (b) in the terminal, the following command prints the bundle ID: `mdls -name kMDItemCFBundleIdentifier -r /Applications/Safari.app`, where `/Applications/Safari.app` would be replaced by the path to the browser you want to add.

[^BROWSER_COMPATIBILITY_ISSUES]: To bookmark the current tab, Linkler uses (a) a browser-specific AppleScript for Safari, Chrome, and Helium and (b) macOS Accessibility to read the URL and title of the current tab for Waterfox. For opening all bookmarks in a folder in a single browser window, Linkler (a) uses AppleScript for Safari and (b) directly invokes the browser’s executable, supplying browser-specific command-line arguments, to Chrome, Helium, and Waterfox.

To restore the default set of targetable browsers:
```sh
defaults delete com.virtualperfection.linkler BrowserBundleIDs
```

### Change the keyboard shortcut for quickly bookmarking the active tab using the terminal
In addition to configuring the keyboard shortcut for quickly bookmarking the active tab in the **Shortcut** tab of Linkler’s Settings, you can do also this in the terminal by executing a command such as the following (which is the default):

```sh
defaults write com.virtualperfection.linkler QuickBookmarkHotKey -string 'control+option+command+B'
```
subject to:
- the hotkey must include either the modifier 'control' or 'command' (or both)
- the hotkey may also include the modifiers 'option' and/or 'shift'
- the modifier(s) may appear in any order (but any modifier may appear only once)
- the non-modifier character must be a single ASCII letter (`A`–`Z`) or digit (`0`–`9`)
- the non-modifier character must follow all the modifiers
- the modifier names and the non-modifier letter are case insensitive.[^CASE_INSENSITIVE_HOTKEY]

[^CASE_INSENSITIVE_HOTKEY]: E.g., `command+control+b` and `Control+Command+B` are equivalent.

**Refresh** or relaunch Linkler after changing this key in the terminal.

To restore the default Quick Bookmark hotkey:
```sh
defaults delete com.virtualperfection.linkler QuickBookmarkHotKey
```
### What Linkler does during a **Refresh**
A **Refresh** is triggered whenever:
- Linkler launches
- the user chooses Linkler’s **Refresh** command
- the user adds, deletes, or makes a change to any bookmark
- the status menu is opened
- the Manager window is opened or becomes the active window
- before processing the global Quick Bookmark key

When a **Refresh** occurs:
- If the user’s Linkler directory doesn’t exist, it’s created (along, of course, with any necessary parent directories).
- If the user’s Linkler subscription list doesn’t exist, it’s created from a commented template.
- If the “⚡️ Quick Links” folder doesn’t exist, it is created.
- Linkler consults the user’s Linkler subscription list to identify Linkler bookmark-collection files to process.
	- If a path in the subscription list points to a file that doesn’t exist, Linkler’s action depends on where the target of the link resides:
		- if outside the user’s Linkler directory, the reference is preserved but Linkler issues a warning to the user.
		- If inside the user’s Linkler directory, the reference is removed from the subscription list.
- Linkler auto-discovers Markdown files directly within the user’s Linkler directory, even if they aren’t listed in the user’s Linkler subscription list. Any such newly discovered files are appended to the user’s Linkler subscription list.
- The relative ordering of top-level folders is preserved.

### How to manually trigger a Refresh
Because Linkler executes a **Refresh** so frequently (see “[What Linkler does during a Refresh](#what-linkler-does-during-a-refresh)” above), it would be rare for a user to need to trigger one manually.

Nevertheless, the user can execute the **Refresh** command by either:
- choosing **Refresh** from Linkler’s status menu, or
- choosing **Refresh** from the toolbar in the Manager window.

## Feedback and contributions
- If there’s a bug in the context of the currently supported browsers, I’d like to know. Please [open an issue](https://github.com/jimratliff/linkler/issues). Once you point out a bug, I can deal with it. So I’m not looking for a PR.
- This version (1.0) appears to cover my personal use cases (except maybe adding search would be helpful). So I’m not looking for feature requests.
- If you have feature suggestions or issues regarding browsers not currently explicitly reported, feel free to fork and ask an AI to make your fork bend to your will.


## Developer topics
### Build

Build and run the Linkler scheme from `Linkler.xcodeproj`, or use:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project Linkler.xcodeproj -scheme Linkler \
  -configuration Debug -derivedDataPath build build
```

The resulting app is at `build/Build/Products/Debug/Linkler.app`.

## Changelog

## 1.0.1 — December 25, 2026

- Fixed: v1.0 enabled Hardened Runtime during signing but failed to include the entitlement allowing Apple Events automation. (Preventing Linkler from retrieving titles/URLs of open browser tabs in Google Chrome, Helium, and Safari. This affected bookmarking operations with these browsers that rely on browser automation, including **Bookmark Current URL Here** and the **Quick Bookmark** keyboard shortcut.)

## 1.0 — December 20, 2026

Initial public release.

### Features

- Browser-independent bookmark management through a native macOS application
- Menu-bar access to bookmarks and bookmark collections
- Bookmarking of open browser tabs, including via a configurable global keyboard shortcut
- Opening individual bookmarks or entire folders of bookmarks in a selected browser
- Import and export of bookmarks using browser-compatible HTML files
- Support for private and shared bookmark collections, with user-specific subscriptions
- Support for synchronization across Macs through a cloud-synchronized configuration directory
- Declaratively configurable bookmark collections and subscriptions
- Support for, and only for, Google Chrome, Helium, Safari, and Waterfox
