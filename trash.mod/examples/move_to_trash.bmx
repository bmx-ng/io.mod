SuperStrict
Framework IO.Trash
Import BRL.StandardIO

If AppArgs.Length<>2 Then
	Print "Pass the path of one file or folder."
	End
End If

Local path:String = AppArgs[1]
If Input("Move "+path+" to "+TrashName()+"? [y/N] ").Trim().ToLower()<>"y" Then End
Local result:TTrashResult = TrashItem(path)
If result.moved Then
	Print "Moved to "+TrashName()+"."
	If result.destination Then Print result.destination
Else
	Print result.errorText
End If
