SuperStrict
Framework BRL.StandardIO
Import IO.FileClipboard

' Demonstrate clipboard bookkeeping without moving files or replacing the desktop clipboard.
Local board:TFileClipboard = New TFileClipboard("org.blitzmax.example."+MilliSecs())
Local paths:String[] = ["/tmp/first.txt", "/tmp/second.txt"]
?win32
paths = ["C:/Temp/first.txt", "C:/Temp/second.txt"]
?
If Not board.Cut(paths) Then Throw "Cannot publish file list"
Local data:TFileClipboardData = board.Read()
If Not data Or Not data.cut Then Throw "Expected a cut list"

' Simulate the first move succeeding and the second failing.
If Not board.CompleteCut(data, data.paths[1..]) Then Throw "Clipboard changed"
Local pending:TFileClipboardData = board.Read()
If Not pending Then Throw "Expected one pending file"
Print "Still to move: " + pending.paths[0]

' Simulate a successful retry using the new snapshot.
If Not board.CompleteCut(pending) Then Throw "Clipboard changed"
