# Change Log

1.1.0 (2027-01-01)
--------------------------

### New Features

- Show the pictures a program draws (SVG files) in the Run panel, beside the output or in its place.
- Add a button to the top bar that shows and hides the Run panel.


1.0.6 (2026-12-31)
--------------------------

### Improvements

- Show the message of a problem in a small window soon after resting the pointer on it, instead of in a slow tooltip.
- Draw that window as a flat card in the colors of the theme, tinted by the kind of problem, with colored code.
- Allow moving the pointer into the window that describes a problem or a name, to select and copy its text.


1.0.5 (2026-12-28)
--------------------------

### Fixes

- Fix an issue where a script that exits with an error showed only its exit status instead of the message it wrote to
  standard error.


1.0.4 (2026-12-28)
--------------------------

### Improvements

- Use the monospaced font for plain text (including untitled documents), LaTeX, and BibTeX by default. A font set for one
  of these syntaxes in Mode settings still applies.


1.0.3 (2026-12-18)
--------------------------

### Fixes

- Fix an issue where the window title jerked into place at the end of opening or closing the sidebar.


1.0.2 (2026-12-18)
--------------------------

### Fixes

- Fix an issue where Graupel showed an empty window for a moment and then no window at all when it was last quit with
  an empty untitled document open.
- Fix an issue where the AppleScript command `make new document` failed, and its `contents` property was ignored.


1.0.1 (2026-12-18)
--------------------------

### Fixes

- Fix an issue where the file browser shows only icons, without names, after files are added to or removed from the
  open folder.


1.0.0 (2026-12-17)
--------------------------

### Improvements

- Drag a tab to another window to move it there: a thin line in the tab row shows where it will go, and dropping it
  anywhere else on the window adds it at the end. Drop a tab outside Graupel’s windows to open it in a new window
  there.
- Run several files side by side: each file you run gets a tab in the Run panel that shows how its program ended,
  running it again replaces its tab, and the panel follows the editor to the file’s run.


0.6.0 (2026-12-16)
--------------------------

### Improvements

- Settings has nine panes instead of ten. The Window pane is now called View and keeps the editor display options;
  Open files in and Window size have moved to General, and the command-line tool, formerly the only setting in
  Integration, is now at the bottom of General.
- Lay out every Settings pane as rows in outlined cards, grouped under headings such as Startup, Saving, and
  Windows: each setting’s name on the left and its switch, menu, or field on the right, with no colons. Checkboxes
  that turn a setting on or off are now switches, and the grey card behind each pane is gone. In Mode and Language
  Servers the cards sit beside the list. “When document is changed by another application” is now a menu, When
  another app changes the file.
- Translate Graupel’s own new text into French, Italian, and Spanish: the new Settings headings and descriptions,
  the Language Servers pane, the Run panel and menu, and the language server and tab messages. These are drafts
  marked for review by a native speaker.
- Help opens in Graupel’s own Help window instead of the Tips app: the table of contents and a search field on the
  left, back and forward buttons above the page, and the pages in the window theme’s colors. Help buttons, alerts,
  and the Help menu all open it, and the Help menu’s search field lists Help pages.

### Fixes

- Opening a Settings pane no longer puts the cursor in its first text field.
- The German description of the command-line tool names `graupel` instead of `cot`.
- A Settings pane taller than the screen now scrolls, instead of running off the bottom of the screen. The Settings
  window can be resized in height: shorter to scroll a pane, and taller in Format, Snippets, and Shortcuts to show
  more of their lists. Switching panes fits the window to the new pane again.
- The first heading of each Settings pane now lines up with the first item in the sidebar, instead of sitting lower
  with an empty band above it.
- In Mode settings, “Words in document” and “Words defined in syntax” had each other’s translations in every
  language.
- Drop the colons left in some translations of Prefer using and Indent wrapped lines by.
- Help for Settings matches the panes again: each page names its pane’s headings, the Language Servers page lists
  every status and points to the run command, and the overview mentions tab rows, editor opacity, and run commands.
- Raise the contrast of colors that were hard to read in the Graupel and Rain themes, on the background and on the
  current line: comments in all four themes, strings and teal names in Rain, and numbers in Rain (Dark).
- In French, Italian, and Spanish, VoiceOver reads the Run panel’s play button as “run” (Exécuter, Esegui,
  Ejecutar) instead of the panel’s title (Exécution, Esecuzione, Ejecución).


0.5.1 (2026-12-11)
--------------------------

### Fixes

- Fix menus in Settings, such as Window theme and Editor theme, showing two checkmarks next to the chosen item
  on macOS 27.


0.5.0 (2026-12-11)
--------------------------

### Improvements

- Draw the outline and Folder Find flat, in the theme’s colors: simpler outline icons in the colors the theme gives
  code, rounded selected rows and search boxes, and plain buttons.
- Choose what the sidebar shows with a strip of buttons on the left edge: File Browser, Folder Find, and Outline.
  Click the selected button to close the sidebar. Outline has moved out of the inspector (⌃⌘3), and windows without
  a folder can show it too. A gear button opens Settings.
- Open files in tabs in every window. A file or a new document opens as a tab in the front window, including a folder
  window, however you open it; choose New Window (⇧⌘N), or set Window settings > Open files in to New windows, for
  separate windows. Windows use Graupel’s own tabs instead of the macOS tabs, so Show Tab Bar has been removed, and
  the Open documents in tabs setting has been replaced. If you had set it to Never, files still open in new windows.
- Open the files of a folder window in tabs. Clicking a file uses a temporary tab until you double-click or edit
  it. In a folder window, Close (⌘W) now closes the tab, and Close Window (⇧⌘W) closes the window. The tabs have
  a row of their own or share the top bar (View > Tab Rows), and scroll or shrink when they don’t fit.
- Replace the toolbar and title bar with a top bar of rounded buttons in the window theme’s colors: Back and
  Forward, the folder and file name, Run, and the inspector button. The toolbar can no longer be
  customized or hidden; the commands for its optional buttons are in the menus.
- Move the syntax menu to the status bar, beside the text encoding and line endings.
- Color the whole window with a theme, and choose the window theme and the editor theme separately in
  Appearance settings, each light, dark, or matching your Mac. The Theme menu, the Appearance setting, and the status
  bar’s Tinted and Opaque setting have been removed, and themes are edited from the Create or Edit Theme button.
- Draw the sidebar and inspector flat, in the window theme’s colors: rounded buttons and tabs, a solid selected file,
  and a plain filter field.
- Replace the built-in themes with Graupel and Rain, each with a dark variant. Your own themes are kept; if you
  used a removed theme, the editor now matches the window.
- Simplify the Graupel theme’s colors: variables use the text color, and values (`true`, `false`) share the number
  color and attributes share the command color, so each hue means one thing.
- Redraw the Settings window in the window theme’s colors, with a list of the panes at the left instead of a toolbar
  that ran off the edge, so every pane is visible. It follows the window theme, and changes with it. Draw the controls in it flat with rounded corners, in the same colors, including the radio buttons, the opacity slider, the font fields, and the Snippets tabs. Draw its sheets (encoding list, theme editor, syntax editor and the others) in the theme too, with rounded selected rows in their lists and tables, and give the panes a little more room between rows.
- Boreas: highlight the type `int`, which replaced `integer`.
- Boreas: highlight `@`, which now marks a write that reaches the caller, and stop highlighting `update`, which
  Boreas no longer has as a keyword.
- Boreas: highlight the new built-in functions `count`, `findloc`, `lbound`, `maxloc`, `merge`, `minloc`, `norm2`,
  `pack`, `spread` and `ubound`.
- Boreas: highlight `where`, `elsewhere` and `end where`, and indent after a `where` or `elsewhere` line. A variable
  named `where` is left alone.
- Boreas: highlight the new `map` and `set` types (`map[string, integer]`, `set[string]`) and the built-in functions
  `get`, `has`, `keys` and `values`. A variable named `map` or `set` is left alone.

### Fixes

- Leave full screen when you press Esc in the editor. Esc no longer shows completions; press Control-Space
  (Edit > Complete) or Option-Esc instead.
- Draw the selected sidebar tab in the window theme’s own color in light themes.
- Open a folder window for the first time with a narrower sidebar.
- Fix AppleScript: the selection, a folder document’s current document, and commands such as `jump`, `find` and
  `write to console` did nothing since the rename; they work again.
- Help: say that the Boreas server can format a document, and fix the README's statements that Graupel doesn't
  update itself and that `brew upgrade` keeps it current.


0.4.3 (2026-11-12)
--------------------------

### Fixes

- Fix the Run panel keeping more than its 1,000,000 characters of output when a program prints without stopping,
  so a runaway program could use more and more memory.


0.4.2 (2026-11-11)
--------------------------

### Fixes

- Fix syntax highlighting taking minutes on large files. A 10 MB Boreas file took 51 seconds to highlight and now
  takes about 13.


0.4.1 (2026-11-09)
--------------------------

### Notes

- This release checks that Graupel 0.4.0 can update itself. Nothing else changed.


0.4.0 (2026-11-09)
--------------------------

### New Features

- Graupel now updates itself. It checks for a new version once a day, or when you choose Graupel > Check for Updates,
  and shows what changed before installing. Change this under Updates in General settings.

### Notes

- Graupel 0.3.1 and earlier can't update themselves, so this version has to be installed by hand or with Homebrew.


0.3.1 (2026-11-09)
--------------------------

### Improvements

- Boreas: highlight the new built-in function `cshift`.

### Fixes

- Document windows no longer ask the App Store about a donation subscription, which was left over from CotEditor.
- Help: correct what the source code page says about images.


0.3.0 (2026-11-08)
--------------------------

### New Features

- Go to where a name is declared with Command-click or Find > Jump to Definition (Control-Command-J), and see what a
  name is by resting the pointer on it, when the language server supports it. The Boreas server does.

### Changes

- Add or remove an insertion point with Control-Shift-click; Command-click now goes to a definition.

### Improvements

- Add a Run/Stop button for the toolbar.
- Underline file locations in the Run panel's output, such as `tour.bor:12:5`; click one to go to that line.


0.2.0 (2026-11-08)
--------------------------

### New Features

- Run the document with Run > Run (Command-R): Graupel saves it and shows the program's output in a Run panel below
  the editor, with a field for input and a Stop command. Set the command for each language in Settings > Language
  Servers.

### Improvements

- Draw Graupel's own Help graphics, and use its own scroll icon for the Script menu.


0.1.0 (2026-11-06)
--------------------------

The first version of Graupel, based on CotEditor 7.2. For changes before Graupel, see
[CotEditor's change log](https://github.com/coteditor/CotEditor/blob/main/CHANGELOG.md).

### New Features

- Underline the problems that language servers report as you type, and show the one at the cursor in the status bar.
- Suggest completions from language servers; Esc shows the completion list.
- Find the language servers of the bundled syntaxes automatically, and set up servers in the new Language Servers
  settings.
- Tell users in the status bar when a language server is missing or has stopped.
- Bundle the Boreas syntax.
- Format the document through the language server, with Text > Format Document.
- Follow `.editorconfig` files for indentation (`indent_style`, `indent_size`, and `tab_width`).
- Detect the indent width a file already uses, and let syntaxes set a default.
- Indent after lines that open a block, with block delimiters that can be regular expressions.

### Changes

- Rename the app to Graupel, with its own icon and accent color.
- Turn off the App Sandbox, so that language servers run without the menu bar showing them as running scripts.
- Suggest completions while typing by default for code.
- Rewrite the Help in a shorter form, as Graupel's own.
- Rename the script variables to `GraupelXInput` and `GraupelXOutput`, and the script keys to `GraupelHandlers` and
  `GraupelExecutionModel`; CotEditor's names still work.

### Removed

- Leave out settings copies in iCloud, remote editing, and automatic updates for now.
