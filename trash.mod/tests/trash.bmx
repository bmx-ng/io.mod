SuperStrict
Framework IO.Trash
Import BRL.StandardIO
Import BRL.FileSystem

Function Check(ok:Int,why:String)
	If Not ok Then Throw why
End Function

Local invalid:String[] = ["","/","//",".","..","./..","/a/../b","/a/"+Chr(0)+"b"]
?win32
invalid :+ ["C:/","1:/file","C:/file.","C:/file ","C:/f?le","C:/temp/*","//server/share/file"]
?
For Local path:String = EachIn invalid
	Local rejected:TTrashResult = TrashItem(path)
	Check(Not rejected.moved And rejected.errorText="Expected a local file or folder path." And Not rejected.destination,"unsafe path: "+path)
Next

Local root:String = RealPath(AppDir+"/trash-fixture-"+MilliSecs())
Check(Not FileType(root) And CreateDir(root),"fixture")
Local item:String = root+"/sample.txt"
Try
	Local missing:TTrashResult = TrashItem(item)
	Check(Not missing.moved And missing.errorText And Not missing.destination,"missing item reports failure")
	Check(CreateFile(item),"file")
	Check(Not MoveToTrash(item+Chr(0)+"extra") And FileType(item)=FILETYPE_FILE,"embedded NUL")
	Print "Trash validation passed"
Finally
	DeleteDir(root,True)
End Try
