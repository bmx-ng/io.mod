SuperStrict
Framework IO.Trash
Import BRL.FileSystem
Import BRL.StandardIO
Import BRL.Stream

Function Check(ok:Int,why:String)
	If Not ok Then Throw why
End Function

?macos
' This integration test requires access to the user's Trash to put the fixture back.
Function RoundTrip(path:String,folder:Int)
	Local marker:String = path
	If folder Then
		Check(CreateDir(path),"create directory")
		marker :+ "/marker.txt"
	End If
	Local stream:TStream = WriteStream(marker)
	Check(stream<>Null,"create marker")
	stream.WriteLine("temporary IO.Trash test")
	stream.Close()
	Local result:TTrashResult = TrashItem(path)
	Check(result.moved,result.errorText)
	Print "Moved fixture to "+result.destination
	Check(Not FileType(path) And result.destination<>"","source moved")
	Check(RenameFile(result.destination,path),"Cannot restore test fixture from "+result.destination)
	stream = ReadStream(marker)
	Check(stream And stream.ReadLine()="temporary IO.Trash test","restored contents")
	stream.Close()
End Function

Local name:String = "io-trash-test-"+MilliSecs()
Local root:String = RealPath(AppDir+"/"+name)
Check(Not FileType(root) And CreateDir(root),"fixture directory")
Try
	RoundTrip(root+"/"+name+"-résumé.txt",False)
	RoundTrip(root+"/"+name+"-folder",True)
	Print "Trash recovery passed"
Finally
	DeleteDir(root,True)
End Try
?
