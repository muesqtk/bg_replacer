program bg_replacer;

{$MODE OBJFPC}{$H+}

uses
  SysUtils, Classes, StrUtils;

const
  CreatedSuffix = '.bg_replacer_created';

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
function GetBackgroundName(const FilePath: string; EventsOnly: Boolean): string;
var
  FileLines: TStringList;
  Line: string;
  I, StartPos, EndPos: Integer;
  InEvents: Boolean;
begin
  Result := '';
  InEvents := False;
  FileLines := TStringList.Create;
  try
    try
      FileLines.LoadFromFile(FilePath);
      for I := 0 to FileLines.Count - 1 do
      begin
        Line := FileLines[I];
        if EventsOnly then
        begin
          Line := Trim(Line);
          if StartsStr('[', Line) then
          begin
            InEvents := SameText(Line, '[Events]');
            Continue;
          end;
          if not InEvents then Continue;
          if not (StartsText('0,', Line) or StartsText('Background,', Line)) then
            Continue;
        end;
        if ContainsText(Line, '.jpg') or ContainsText(Line, '.png') or ContainsText(Line, '.jpeg') then
        begin
          WriteLn(#9#9'Found background entry at line ', I + 1);
          StartPos := Pos('"', Line);
          EndPos := PosEx('"', Line, StartPos + 1);
          if (StartPos > 0) and (EndPos > StartPos) then
          begin
            Result := Copy(Line, StartPos + 1, EndPos - StartPos - 1);
          end
          else if EventsOnly then
            Result := Trim(ExtractDelimited(3, Line, [',']));
          if Result <> '' then
          begin
            if (not EventsOnly) or
               MatchText(ExtractFileExt(Result), ['.jpg', '.jpeg', '.png']) then
              Break;
            Result := '';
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

{ --- Проверка пути для нового режима (только внутри папки карты) --- }
function ResolveBackgroundPath(const DirName, ImageName: string): string;
var
  BaseDir, RelativeName, FullPath: string;
begin
  Result := '';
  RelativeName := StringReplace(ImageName, '\', PathDelim, [rfReplaceAll]);
  RelativeName := StringReplace(RelativeName, '/', PathDelim, [rfReplaceAll]);
  if RelativeName = '' then Exit;
  if (RelativeName[1] = PathDelim) or (Pos(':', RelativeName) > 0) then Exit;
  BaseDir := IncludeTrailingPathDelimiter(ExpandFileName(DirName));
  FullPath := ExpandFileName(BaseDir + RelativeName);
  {$IFDEF WINDOWS}
  if not StartsText(BaseDir, FullPath) then Exit;
  {$ELSE}
  if not StartsStr(BaseDir, FullPath) then Exit;
  {$ENDIF}
  Result := FullPath;
end;

{ --- Создание отсутствующего фона с отметкой для отката --- }
procedure CreateMissingBackground(const ReplacementImage, ImagePath: string);
var
  Marker: TFileStream;
  MarkerPath: string;
  NeedsMarker: Boolean;
begin
  MarkerPath := ImagePath + CreatedSuffix;
  // Если оригинал уже сохранён в .bak, откат восстановит его обычным способом.
  NeedsMarker := not FileExists(ImagePath + '.bak');
  if NeedsMarker and not FileExists(MarkerPath) then
  begin
    try
      Marker := TFileStream.Create(MarkerPath, fmCreate);
      Marker.Free;
    except
      WriteLn(#9#9'Failed to create rollback marker!');
      Exit;
    end;
  end;

  if SimpleFileCopy(ReplacementImage, ImagePath) then
    WriteLn(#9#9'Successfully created missing background!')
  else
  begin
    if FileExists(ImagePath) then DeleteFile(ImagePath);
    if NeedsMarker and not FileExists(ImagePath) then DeleteFile(MarkerPath);
    WriteLn(#9#9'Failed to create missing background!');
  end;
end;

{ --- Процедура замены --- }
procedure Replace(const ReplacementImage: string; CreateMissing: Boolean);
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
            ImageName := GetBackgroundName(DirName + PathDelim + SubSR.Name, CreateMissing);

            if ImageName <> '' then
            begin
              ImagePath := DirName + PathDelim + ImageName;
              if CreateMissing then
                ImagePath := ResolveBackgroundPath(DirName, ImageName);
              if ImagePath = '' then
                WriteLn(#9#9'Invalid background path; skipped!')
              else if FileExists(ImagePath) then
              begin
                if FileExists(ImagePath + CreatedSuffix) then
                  WriteLn(#9#9'Background was created by bg_replacer; no original to back up.')
                else if FileExists(ImagePath + '.bak') then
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
              end
              else if CreateMissing then
                CreateMissingBackground(ReplacementImage, ImagePath);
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

{ --- Удаление только фонов, созданных новым режимом --- }
procedure RevertCreatedBackgrounds(const DirName: string);
var
  SR: TSearchRec;
  MarkerPath, ImagePath: string;
begin
  if FindFirst(DirName + PathDelim + '*', faAnyFile, SR) <> 0 then Exit;
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      if (SR.Attr and faSymLink) <> 0 then Continue;
      MarkerPath := DirName + PathDelim + SR.Name;
      if (SR.Attr and faDirectory) <> 0 then
        RevertCreatedBackgrounds(MarkerPath)
      else if EndsStr(CreatedSuffix, SR.Name) and
              (Length(SR.Name) > Length(CreatedSuffix)) then
      begin
        ImagePath := Copy(MarkerPath, 1, Length(MarkerPath) - Length(CreatedSuffix));
        if not FileExists(ImagePath) or DeleteFile(ImagePath) then
        begin
          if DeleteFile(MarkerPath) then
            WriteLn(#9#9'Removed created background: ', ImagePath)
          else
            WriteLn(#9#9'Failed to remove rollback marker!');
        end
        else
          WriteLn(#9#9'Failed to remove created background: ', ImagePath);
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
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

        RevertCreatedBackgrounds(DirName);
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
  WriteLn('(3) Replace backgrounds, including missing files');
  Write(' > ');
  ReadLn(Choice);

  if (Choice = '1') or (Choice = '3') then
  begin
    WriteLn('Enter image name (e.g. background.jpg):');
    Write(' > ');
    ReadLn(ImgName);
    if FileExists(ImgName) then
      Replace(ImgName, Choice = '3')
    else
      WriteLn('Error: File "', ImgName, '" not found in current directory!');
  end
  else if Choice = '2' then
    Revert();

  WriteLn('Press Enter to exit...');
  ReadLn;
end.
