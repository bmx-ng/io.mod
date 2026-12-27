# IO.Trash

Move one local file or directory to the desktop Trash or Recycle Bin from
a BlitzMax application. The module works without MaxUI. If the desktop
cannot trash an item, the operation fails without trying permanent deletion.

## Move an item with confirmation

Build [move_to_trash.bmx](examples/move_to_trash.bmx) as a console application.
Pass a disposable file or folder as its only argument. The example asks
before moving it. The module itself does not prompt.

§§§blitzmax
SuperStrict
Framework BRL.StandardIO
Import IO.Trash

If AppArgs.Length <> 2 Then End
Local path:String = AppArgs[1]
If Input("Move " + path + " to " + TrashName() + "? [y/N] ").Trim().ToLower() <> "y" Then End

Local result:TTrashResult = TrashItem(path)
If result.moved Then
    Print "Moved to " + TrashName()
    If result.destination Then Print result.destination
Else
    Print result.errorText
End If
§§§

Use §MoveToTrash(path)§ when a Boolean result is sufficient. It performs
the move itself, so call either it or §TrashItem§ once per item. Both are
synchronous. For a responsive UI, collect confirmation first and perform
the operation on a suitable worker thread.

## Paths and recovery

Relative paths start at the process's current working directory. Prefer
absolute paths when queuing work. Empty paths, embedded NULs, filesystem
roots and parent directory components are rejected. Windows accepts local
drive paths and excludes UNC and device paths.

Use §result.moved§ to decide whether the operation succeeded. On failure,
§errorText§ explains the problem. On success, §destination§ may contain
the new filesystem path. It can be empty even when the move succeeds.

The user can restore an item through the desktop. An application offering
undo should verify that the destination still identifies the moved item
and that the original path is unoccupied. The desktop may rename, restore
or purge an item at any time.

| Platform | Behaviour |
| --- | --- |
| macOS | Foundation's §NSFileManager§ supplies the resulting URL. The module returns its filesystem path. Access to items in Trash may require permission. |
| Windows | Shell §IFileOperation§ requests recycling and a progress sink vetoes non-recycling requests. Use an STA thread or a thread without a COM apartment. A recycled item may have no accessible path. |
| Linux | GIO's §g_file_trash§ is loaded from §libgio-2.0.so.0§ at runtime. Missing GIO or an unsupported mount causes failure. The module looks for a matching device and inode in desktop trash directories. |
| Other targets | Requests fail with an unavailable message. |

§TrashName()§ returns the English label “Recycle Bin” on Windows and
“Trash” elsewhere. Localise your own prompt when appropriate.

## Tests

[Validation](tests/trash.bmx) checks path rejection and missing files.
The [macOS recovery test](tests/recovery.bmx) moves its own temporary file
and non-empty directory to Trash, restores them and checks their contents.
Run it only where the process can access the resulting items.
