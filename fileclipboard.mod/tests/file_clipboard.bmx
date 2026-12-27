SuperStrict
Framework IO.FileClipboard
Import BRL.StandardIO
?macos
Import "pasteboard.m"
Extern "C"
	Function io_test_native:Int(name:String)
End Extern
?

Function Check(ok:Int,why:String)
	If Not ok Then Throw why
End Function

Local name:String = "org.blitzmax.test."+MilliSecs()
Local clip:TFileClipboard = New TFileClipboard(name)
Local paths:String[] = ["/tmp/α beta.txt","/tmp/Second #2"]
?win32
paths = ["C:/Temp/α beta.txt","C:/Temp/Second #2"]
?
Check(DefaultFileClipboard()=DefaultFileClipboard(),"shared instance")
Check(clip.Copy(paths),"copy")
Local data:TFileClipboardData = clip.Read()
Check(data And Not data.cut And data.paths.Length=2 And data.paths[0]=paths[0] And data.paths[1]=paths[1],"file list")
Check(Not clip.CompleteCut(data),"cannot complete a copy")
Local invalid:String[] = ["", "relative", "/", paths[0]+"/", paths[0]+"/.", paths[0]+"/..", paths[0]+"/../name", paths[0]+Chr(0)+"extra"]
?win32
invalid :+ ["C:/", "1:/file", "C:/file.", "C:/file ", "C:/folder/*", "C:/f?le", "//server/share/file"]
?Not win32
invalid :+ ["//server/share/file"]
?
For Local path:String = EachIn invalid
	Check(Not clip.Copy([paths[0],path]) And Not clip.Cut([path]),"invalid path: "+path)
Next
Check(clip.Read().paths.Length=2,"invalid writes leave prior contents intact")
?macos
Check(io_test_native(name),"AppKit reads file URLs")
data = clip.Read()
Check(data And Not data.cut And data.paths.Length=1 And data.paths[0]="/tmp/from Finder.txt","read AppKit file URL")
?
Check(clip.Cut(paths),"cut")
data = clip.Read()
Local other:TFileClipboard = New TFileClipboard(name+".other")
Check(Not other.CompleteCut(data),"reject snapshot from another clipboard")
Check(data.cut And clip.CompleteCut(data,paths[1..]),"partial move")
Check(Not clip.CompleteCut(data),"cannot reuse a completed revision")
data = clip.Read()
Check(data.cut And data.paths.Length=1 And data.paths[0]=paths[1],"pending cut")
Check(clip.Copy(paths) And Not clip.CompleteCut(data),"new clipboard survives")
Check(Not clip.Cut(["relative"]) And Not clip.Copy(Null),"reject invalid")
Check(clip.Cut(paths) And clip.CompleteCut(clip.Read()) And Not clip.Read(),"completed")
Print "File clipboard passed"
