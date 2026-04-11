program bg_replacer;

{$MODE OBJFPC}{$H+}

uses
  SysUtils, Classes, StrUtils;

{ --- Вспомогательная функция копирования файлов --- }
function SimpleFileCopy(const Src, Dest: string): Boolean;
var
  S, T: TFileStream;
begin
  Result := False;
  if not FileExists(Src) then Exit;
  try
    S := TFileStream.Create(Src, fmOpenRead or fmShareDenyWrite);
    try
      T := TFileStream.Create(Dest, fmCreate);
      try
        T.CopyFrom(S, S.Size);
        Result := True;
      finally
        T.Free;
      end;
    finally
      S.Free;
    end;
  except
    Result := False;
  end;
end;

{ --- Функция поиска имени фона в .osu файле --- }
function GetBackgroundName(const FilePath: string): string;
var
  FileLines: TStringList;
  Line: string;
  I, StartPos, EndPos: Integer;
begin
  Result := '';
  FileLines := TStringList.Create;
  try
    try
      FileLines.LoadFromFile(FilePath);
      for I := 0 to FileLines.Count - 1 do
      begin
        Line := FileLines[I];
        if ContainsText(Line, '.jpg') or ContainsText(Line, '.png') or ContainsText(Line, '.jpeg') then
        begin
          WriteLn(#9#9'Found background entry at line ', I + 1);
          StartPos := Pos('"', Line);
          EndPos := PosEx('"', Line, StartPos + 1);
          if (StartPos > 0) and (EndPos > StartPos) then
          begin
            Result := Copy(Line, StartPos + 1, EndPos - StartPos - 1);
            Break; // Нашли — выходим из цикла
          end;
        end;
      end;
    except
      Result := '';
    end;
  finally
    FileLines.Free;
  end;
end;

{ --- Процедура замены --- }
procedure Replace(const ReplacementImage: string);
var
  SR, SubSR: TSearchRec;
  DirName, ImageName, ImagePath: string;
begin
  if FindFirst('*', faDirectory, SR) = 0 then
  begin
    repeat
      // Проверяем, что это папка и не служебные '.' или '..'
      if ((SR.Attr and faDirectory) <> 0) and (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        DirName := SR.Name;
        WriteLn('Found folder "', DirName, '"');

        if FindFirst(DirName + PathDelim + '*.osu', faAnyFile, SubSR) = 0 then
        begin
          repeat
            WriteLn(#9'Found .osu file "', SubSR.Name, '"');
            ImageName := GetBackgroundName(DirName + PathDelim + SubSR.Name);

            if ImageName <> '' then
            begin
              ImagePath := DirName + PathDelim + ImageName;
              if FileExists(ImagePath) then
              begin
                if FileExists(ImagePath + '.bak') then
                  WriteLn(#9#9'File "', ImageName, '" is already backed up!')
                else
                begin
                  if RenameFile(ImagePath, ImagePath + '.bak') then
                    WriteLn(#9#9'Successfully backed up ', ImageName);
                end;

                if SimpleFileCopy(ReplacementImage, ImagePath) then
                   WriteLn(#9#9'Successfully copied new background!')
                else
                   WriteLn(#9#9'Failed to copy!');
              end;
            end;
          until FindNext(SubSR) <> 0;
          FindClose(SubSR);
        end;
        WriteLn;
      end;
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  WriteLn('Completed!');
end;

{ --- Процедура отката --- }
procedure Revert();
var
  SR, SubSR: TSearchRec;
  DirName, BakFile, OriginalFile: string;
begin
  if FindFirst('*', faDirectory, SR) = 0 then
  begin
    repeat
      if ((SR.Attr and faDirectory) <> 0) and (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        DirName := SR.Name;
        WriteLn('Found folder (', DirName, ')');

        if FindFirst(DirName + PathDelim + '*.bak', faAnyFile, SubSR) = 0 then
        begin
          repeat
            BakFile := DirName + PathDelim + SubSR.Name;
            // Убираем .bak (ChangeFileExt работает корректно)
            OriginalFile := ChangeFileExt(BakFile, '');

            if FileExists(OriginalFile) then DeleteFile(OriginalFile);
            if RenameFile(BakFile, OriginalFile) then
              WriteLn(#9#9'Successfully reverted: ', SubSR.Name)
            else
              WriteLn(#9#9'Failed to revert!');
          until FindNext(SubSR) <> 0;
          FindClose(SubSR);
        end;
        WriteLn;
      end;
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  WriteLn('Completed!');
end;

{ --- Главный блок --- }
var
  Choice, ImgName: string;
begin
  WriteLn('(1) Replace standard backgrounds with custom image');
  WriteLn('(2) Revert background change');
  Write(' > ');
  ReadLn(Choice);

  if Choice = '1' then
  begin
    WriteLn('Enter image name (e.g. background.jpg):');
    Write(' > ');
    ReadLn(ImgName);
    if FileExists(ImgName) then
      Replace(ImgName)
    else
      WriteLn('Error: File "', ImgName, '" not found in current directory!');
  end
  else if Choice = '2' then
    Revert();

  WriteLn('Press Enter to exit...');
  ReadLn;
end.
