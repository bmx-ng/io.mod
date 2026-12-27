SuperStrict

Rem
bbdoc: Native desktop file lists for copy, cut and drag operations, independent of a window toolkit.
about: Use #DefaultFileClipboard to share file lists and #BeginFileDrag to start a copy-only
drag. These operations publish paths. Your application performs the actual transfers.
End Rem
Module IO.FileClipboard
ModuleInfo "Version: 1.00"
ModuleInfo "License: MIT"

?macos
Import "-framework AppKit"
Import "files.m"
?win32
Import "-lole32"
Import "-lshell32"
Import "-luuid"
Import "files.cpp"
?

Private
?macos Or win32
Extern "C"
	Function io_file_read:String[](board:String,cut:Int Var,revision:Long Var)
	Function io_file_write:Int(board:String,paths:String[],cut:Int,expected:Long)
	Function io_file_drag:Int(paths:String[])
End Extern
?

Function ValidPaths:Int(paths:String[])
	For Local path:String = EachIn paths
		If Not path Or path.Contains(Chr(0)) Then Return False
		?win32
		path = path.Replace("\","/")
		If path.Find(":/")<>1 Or path.Length<=3 Or path[2..].Contains(":") Then Return False
		Local drive:Int = path[0]
		If Not ((drive>=65 And drive<=90) Or (drive>=97 And drive<=122)) Then Return False
		If path.Contains("*") Or path.Contains("?") Then Return False
		For Local part:String = EachIn path[3..].Split("/")
			If part.EndsWith(" ") Or (part.EndsWith(".") And part<>".") Then Return False
		Next
		?Not win32
		If Not path.StartsWith("/") Or path.StartsWith("//") Then Return False
		?
		If path.EndsWith("/") Or path.EndsWith("/.") Or path.EndsWith("/..") Or path.Contains("/../") Then Return False
	Next
	Return True
End Function

Public
Rem
bbdoc: Snapshot of a file list and the operation requested by its publisher.
about: Keep this object until the transfer finishes. Pass it to the same clipboard's
CompleteCut method after moving any items.
End Rem
Type TFileClipboardData
	Rem
	bbdoc: Absolute local paths in clipboard order. Windows paths use forward slashes.
	End Rem
	Field ReadOnly paths:String[]
	Rem
	bbdoc: True for a move request and False for a copy request.
	End Rem
	Field ReadOnly cut:Int
	Internal
	Field revision:Long,source:TFileClipboard
	Internal
	Method New(owner:TFileClipboard,items:String[],move:Int,stamp:Long)
		source = owner
		paths = items
		cut = move
		revision = stamp
	End Method
End Type

Rem
bbdoc: Reads and publishes desktop file lists on the UI thread.
about: Use absolute local paths without trailing separators or parent traversal. The
clipboard does not check whether the files exist or transfer their contents.
End Rem
Type TFileClipboard
	Private
	Field board:String,localOnly:Int,items:String[],move:Int,stamp:Long
	Public
	Rem
	bbdoc: Opens the default clipboard or an independent file list.
	param: Empty for the default board or a name for an isolated board.
	about: macOS uses a named pasteboard when a name is supplied. Elsewhere a named board
	is private to this instance. Platforms without native file lists always use local storage.
	End Rem
	Method New(name:String = "")
		board = name
		?Not macos
		localOnly = name<>""
		?Not macos And Not win32
		localOnly = True
		?
	End Method

	Rem
	bbdoc: Reads the current list and its copy or move request.
	returns: A #TFileClipboardData snapshot, or Null if the list is missing, invalid or unavailable.
	about: Check the paths against your application's transfer policy before using them.
	End Rem
	Method Read:TFileClipboardData()
		Local paths:String[],cutFlag:Int,revision:Long
		If localOnly Then
			paths = items[..]
			cutFlag = move
			revision = stamp
		Else
			?macos Or win32
			paths = io_file_read(board,cutFlag,revision)
			?
		End If
		If Not paths.Length Or Not ValidPaths(paths) Then Return Null
		?win32
		For Local i:Int=0 Until paths.Length
			paths[i] = paths[i].Replace("\","/")
		Next
		?
		Return New TFileClipboardData(Self,paths,cutFlag,revision)
	End Method

	Rem
	bbdoc: Publishes a request to copy local files or directories.
	param: Non-empty array of absolute local paths.
	returns: True if the file list was published.
	End Rem
	Method Copy:Int(paths:String[])
		Return paths.Length>0 And Write(paths,False,-1)
	End Method

	Rem
	bbdoc: Publishes a move request without changing any files.
	param: Non-empty array of absolute local paths.
	returns: True if the file list and move request were published.
	about: On macOS other applications may treat the list as a copy because the move
	marker is specific to this module.
	End Rem
	Method Cut:Int(paths:String[])
		Return paths.Length>0 And Write(paths,True,-1)
	End Method

	Rem
	bbdoc: Updates a cut list after the application has moved one or more items.
	param: Cut snapshot returned by Read on this instance before the transfer.
	param: Paths still awaiting a move, or Null to clear the completed list.
	returns: True if the update succeeded. A stale, foreign or copy snapshot returns False.
	about: Leave the clipboard untouched if nothing moved. After a partial update call
	Read again before retrying. The original snapshot refers to the previous revision.
	End Rem
	Method CompleteCut:Int(data:TFileClipboardData,remaining:String[] = Null)
		If Not data Or data.source<>Self Or Not data.cut Then Return False
		Return Write(remaining,True,data.revision)
	End Method

	Private
	Method Write:Int(paths:String[],cutFlag:Int,expected:Long)
		If Not ValidPaths(paths) Then Return False
		If localOnly Then
			If expected>=0 And stamp<>expected Then Return False
			items = paths[..]
			move = cutFlag
			stamp :+ 1
			Return True
		End If
		?macos Or win32
		Return io_file_write(board,paths,cutFlag,expected)
		?
	End Method
End Type

Rem
bbdoc: Offers a copy-only file drag during a primary mouse drag on the UI thread.
param: Non-empty array of absolute local paths to offer to the drop target.
returns: True if the native drag was initiated, even if cancelled. False if unavailable or invalid.
about: macOS uses the key window. Windows runs an OLE drag loop. A successful return does
not indicate that the target copied any files.
End Rem
Function BeginFileDrag:Int(paths:String[])
	?macos Or win32
	If paths.Length And ValidPaths(paths) Then Return io_file_drag(paths)
	?
	Return False
End Function

Rem
bbdoc: Gets the shared file clipboard for the application.
returns: A shared #TFileClipboard using the desktop on macOS and Windows, or process-local storage elsewhere.
End Rem
Function DefaultFileClipboard:TFileClipboard()
	Global sharedBoard:TFileClipboard = New TFileClipboard
	Return sharedBoard
End Function
