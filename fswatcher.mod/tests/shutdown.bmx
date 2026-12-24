SuperStrict
Framework BRL.StandardIO
Import BRL.FileSystem
Import IO.FSWatcher

' Pass a fresh directory. An inactive file event service must not count as a pass.
Type TListener Implements IDirWatchListener
	Field owner:TFsWatcher
	Field calls:Int
	Field delivered:TSemaphore = TSemaphore.Create(0)
	Field closeOnEvent:Int
	Field blocked:TSemaphore

	Method Notify()
		calls :+ 1
		If blocked Then
			blocked.Post()
			Delay(100)
		End If
		If closeOnEvent Then owner.Close()
		delivered.Post()
	End Method

	Method Added(id:LongInt, dir:TPath, name:TPath, old:TPath) Override
		Notify()
	End Method
	Method Deleted(id:LongInt, dir:TPath, name:TPath, old:TPath) Override
		Notify()
	End Method
	Method Modified(id:LongInt, dir:TPath, name:TPath, old:TPath) Override
		Notify()
	End Method
	Method Moved(id:LongInt, dir:TPath, name:TPath, old:TPath) Override
		Notify()
	End Method
End Type

Function CloseWatcher:Object(data:Object)
	TFsWatcher(data).Close()
	Return data
End Function

If AppArgs.Length <> 2 Then Throw "Pass a fresh directory path"
Local folder:String = AppArgs[1]
If FileType(folder) Or Not CreateDir(folder) Then Throw "Expected a new directory"

For Local genericMode:Int = 0 To 1
	Local listener:TListener = New TListener
	Local watcher:TFsWatcher = New TFsWatcher(genericMode)
	listener.owner = watcher
	listener.closeOnEvent = True
	watcher.AddWatch(folder, True, listener)
	watcher.Start()
	For Local i:Int = 0 Until 10
		If Not CreateFile(folder + "/" + i + ".txt") Then Throw "Create failed"
	Next
	If listener.delivered.TimedWait(5000) Then Throw "No callback or callback could not close"
	watcher.Close()
	If watcher.IsWatching() Or listener.calls <> 1 Then Throw "Delivery continued after Close"
	For Local i:Int = 0 Until 10
		If Not DeleteFile(folder + "/" + i + ".txt") Then Throw "Delete failed"
	Next
Next

' Two outside callers must wait for an in-progress listener, even if it also closes.
Local busy:TFsWatcher = New TFsWatcher
Local handler:TListener = New TListener
handler.owner = busy
handler.blocked = TSemaphore.Create(0)
handler.closeOnEvent = True
busy.AddWatch(folder, True, handler)
busy.Start()
If Not CreateFile(folder + "/busy.txt") Then Throw "Create failed"
If handler.blocked.TimedWait(5000) Then Throw "No active listener"
Local closer:TThread = CreateThread(CloseWatcher, busy)
busy.Close()
If handler.delivered.TimedWait(0) Then Throw "Close returned during event delivery"
If closer.Wait() <> busy Then Throw "Concurrent close failed"
If Not DeleteFile(folder + "/busy.txt") Then Throw "Delete failed"

For Local round:Int = 1 To 50
	Local watcher:TFsWatcher = New TFsWatcher
	Local id:LongInt = watcher.AddWatch(folder, True, New TListener)
	watcher.Start()
	Delay(20)
	For Local i:Int = 0 Until 100
		Local path:String = folder + "/" + i + ".txt"
		If Not CreateFile(path) Or Not DeleteFile(path) Then Throw "File change failed"
	Next
	If round Mod 2 = 0 Then watcher.RemoveWatch(id)
	watcher.Close()
	watcher.Close()
	If round Mod 5 = 0 Then GCCollect()
Next
If Not DeleteDir(folder) Then Throw "Cleanup failed"
Print "Watcher shutdown passed"
