# IO.FileClipboard

Exchange local file and folder paths with desktop applications. Use the
clipboard on the UI thread. The module publishes paths and a copy or move
request. Your application carries out the transfer. No MaxUI dependency is
required.

## Read a file list

§§§blitzmax
SuperStrict
Framework BRL.StandardIO
Import IO.FileClipboard

Local board:TFileClipboard = DefaultFileClipboard()
Local data:TFileClipboardData = board.Read()
If data Then
    If data.cut Then Print "Move requested"
    For Local path:String = EachIn data.paths
        Print path
    Next
Else
    Print "No local file list available"
End If
§§§

§Read()§ returns §Null§ for an empty, unavailable or unsupported list,
including a clipboard containing plain text. Check each path before acting
on it. The file may have changed or disappeared since the list was published.

## Copy, cut and paste

Call §board.Copy(paths)§ or §board.Cut(paths)§ with a non-empty string array.
Both return §True§ on successful publication. Supply absolute paths without
trailing separators, embedded NULs or parent traversal. Filesystem roots and
Windows network paths are unsupported. Windows reads use forward slashes.

1. At paste time, call §Read()§ and keep the returned snapshot. Check
   §data.cut§ to distinguish a requested move from a copy.
2. Perform the transfers. Leave the clipboard alone for copies or if no
   items moved.
3. After a partial move, call §board.CompleteCut(data, remainingPaths)§.
   Include only the original paths still awaiting a move. If every item
   moved, call §board.CompleteCut(data)§ to clear the list.
4. If completion returns §False§, the clipboard may have changed. Avoid
   overwriting it or repeating completed moves. Read a fresh snapshot before
   retrying, even after a successful partial update.

Use the same clipboard instance for reading and completing a cut. The
[partial cut example](examples/partial_cut.bmx) simulates one failed move
and a successful retry on a named board. It leaves the desktop clipboard
and filesystem untouched.

## Drag files out of a window

Call §BeginFileDrag(paths)§ during a primary mouse drag. The source offers
a copy only. A true result means the native drag started. It does not
tell you whether the target accepted it. Keep the original files intact.

| Platform | Default clipboard | Drag source |
| --- | --- | --- |
| macOS | File URLs with a BlitzMax-specific cut marker. Other apps may treat a cut as a copy. | Uses the key window's content view. |
| Windows | Unicode §CF_HDROP§ and §Preferred DropEffect§. Writing requires an active window or console window. | Runs an OLE drag loop until drop or cancellation. |
| Other targets | In-process file list shared through §DefaultFileClipboard()§. | Returns §False§. |

For tests, §New TFileClipboard(name)§ with a unique non-empty name selects
a named pasteboard on macOS and instance-local storage elsewhere. The
[clipboard tests](tests/file_clipboard.bmx) use this to exercise copy,
cut, partial completion and stale snapshots without replacing the user's
clipboard.
