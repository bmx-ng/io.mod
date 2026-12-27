SuperStrict

Rem
bbdoc: Send local files and directories to the desktop's recoverable trash.
about: Use #TrashItem when you need diagnostics or a destination path. Use #MoveToTrash
for a simple success check. Both calls are synchronous and neither falls back to permanent deletion.
End Rem
Module IO.Trash
ModuleInfo "Version: 1.00"
ModuleInfo "License: MIT"

Import BRL.FileSystem
?macos
Import "-framework Foundation"
Import "trash_macos.m"
?win32
Import "-lole32"
Import "-lshell32"
Import "-luuid"
Import "trash_windows.cpp"
?linux And Not android
Import "-ldl"
Import "trash_linux.c"
?

Private
Extern "C"
?macos
	Function io_trash_mac:Int(path:String,destination:String Var,problem:String Var)
?win32
	Function io_trash_windows:Int(path:Short Ptr,destination:String Var)
?linux And Not android
	Function io_trash_linux:Int(path:Byte Ptr,problem:String Var,destination:String Var)
?
End Extern

' Do not resolve the last component. Trashing a link must leave its target alone.
Function LocalItem:String(path:String)
	If Not path Or path.Contains(Chr(0)) Then Return ""
	?win32
	path = path.Replace("\","/")
	If path.StartsWith("//") Or path.Contains("*") Or path.Contains("?") Then Return ""
	If path.StartsWith("/") Or (path.Contains(":") And path.Find(":/")<>1) Then Return ""
	If path.Find(":/")<>1 Then path = CurrentDir()+"/"+path
	If path.Find(":/")<>1 Or path[2..].Contains(":") Then Return ""
	?Not win32
	If Not path.StartsWith("/") Then path = CurrentDir()+"/"+path
	?
	While path.EndsWith("/")
		path = path[..path.Length-1]
	Wend
	If Not path Or path.EndsWith("/.") Or path.EndsWith("/..") Or path.Contains("/../") Then Return ""
	?win32
	If path.Length<=2 Then Return ""
	Local drive:Int = path[0]
	If Not ((drive>=65 And drive<=90) Or (drive>=97 And drive<=122)) Then Return ""
	For Local part:String = EachIn path[3..].Split("/")
		If part.EndsWith(" ") Or (part.EndsWith(".") And part<>".") Then Return ""
	Next
	path = path.Replace("/","\")
	?
	Return path
End Function
Public

Rem
bbdoc: Provides the English name of the platform trash for prompts.
returns: Recycle Bin on Windows and Trash elsewhere.
End Rem
Function TrashName:String()
	?win32
	Return "Recycle Bin"
	?Not win32
	Return "Trash"
	?
End Function

Rem
bbdoc: Outcome of a single #TrashItem request.
about: Check moved to decide whether the operation succeeded. A destination path is optional
even on success.
End Rem
Type TTrashResult
	Rem
	bbdoc: True when the desktop reported that the item was moved.
	End Rem
	Field ReadOnly moved:Int
	Rem
	bbdoc: Explanation of a failed request, or an empty string on success.
	End Rem
	Field ReadOnly errorText:String
	Rem
	bbdoc: Temporary filesystem path of the moved item, or an empty string if unavailable.
	about: The desktop may rename, restore or purge this item. Verify its identity and check
	that the original path is free before offering an undo operation.
	End Rem
	Field ReadOnly destination:String
	Internal
	Method New(path:String)
		path = LocalItem(path)
		If Not path Then
			errorText = "Expected a local file or folder path."
			Return
		End If
		Local problem:String, location:String
		?macos
		moved = io_trash_mac(path,location,problem)
		?win32
		Local wide:Short Ptr = path.ToWString()
		Local status:Int = io_trash_windows(wide,location)
		MemFree(wide)
		moved = status=0
		If Not moved Then problem = "Recycle Bin operation failed (HRESULT "+status+")."
		?linux And Not android
		Local bytes:Byte Ptr = path.ToUTF8String()
		moved = io_trash_linux(bytes,problem,location)
		MemFree(bytes)
		?
		If moved Then
			destination = location
		Else
			errorText = problem
			If Not errorText Then errorText = TrashName()+" is unavailable for this item."
		End If
	End Method
End Type

Rem
bbdoc: Moves one local file or directory to the desktop trash without a confirmation prompt.
param: Local path, absolute or relative to the current working directory.
returns: A #TTrashResult with the outcome and any available destination path.
about: The call waits for the desktop operation to finish. Roots and parent directory components
are rejected. On Windows use a local drive and call from an STA thread or a thread without
a COM apartment. If trash is unavailable the request fails without attempting permanent deletion.
End Rem
Function TrashItem:TTrashResult(path:String)
	Return New TTrashResult(path)
End Function

Rem
bbdoc: Moves one item to the desktop trash and discards the detailed result.
param: Local file or directory path, subject to the same restrictions as #TrashItem.
returns: True on success, or False if the item could not be moved.
End Rem
Function MoveToTrash:Int(path:String)
	Return TrashItem(path).moved
End Function
