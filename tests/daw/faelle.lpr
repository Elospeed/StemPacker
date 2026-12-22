{ ============================================================================
  faelle.lpr  -  Sammlung realer Ordner-Fälle für die DAW-Erkennung

  Zweck   : Legt für jeden Fall aus faelle.txt leere Dateien an (Zeile
            "#name" beginnt einen Fall, danach relative Pfade), ruft die
            alte Erkennung (DetectLayout, "old=") und FindDawSongs auf und
            schreibt Log und gefundene Songs. Die Ausgabe muss genau
            faelle-erwartet.txt entsprechen (jede Änderung bewusst prüfen).
  Benutzung:
            fpc -Fu../../src -Fu<lazutils> faelle.lpr
            ./faelle faelle.txt > ist.txt ; diff faelle-erwartet.txt ist.txt
  Versionen:
    0.5  (21.12.2026)  Erste Version (Fälle aus zwei unabhängigen Prüfungen)
  ============================================================================ }
program faelle;
{$mode objfpc}{$H+}
uses Classes, SysUtils, FileUtil, LazFileUtils, packmatch, packdaw, packdetect;
var
  Cfg: TDawConfig; Spec: TStringList; Root, CaseDir, Ln: string; i: Integer;
procedure Touch(const P: string);
var F: TFileStream;
begin ForceDirectories(ExtractFilePath(P)); F := TFileStream.Create(P, fmCreate); F.Free; end;
procedure Run(const Dir: string);
var Songs, Old: TList; Log: TStringList; k, r, m: Integer; S: TPackSong; Det: TDetectResult; T: string;
begin
  if Dir = '' then Exit;
  Det := DetectLayout(Dir);
  WriteLn('== ', ExtractFileName(ExcludeTrailingPathDelimiter(Dir)), '  old=', Ord(Det.Kind));
  Songs := TList.Create; Log := TStringList.Create;
  try
    FindDawSongs(Dir, Cfg, Songs, Log);
    for k := 0 to Log.Count-1 do WriteLn('   log', Log[k]);
    for k := 0 to Songs.Count-1 do begin
      S := TPackSong(Songs[k]);
      T := '   SONG ' + S.SubDir + S.Name + ' [' + S.Artist + '|' + S.Title + ']';
      for r := 0 to ROLE_COUNT-1 do begin
        T := T + ' ' + IntToStr(r) + ':' + ExtractFileName(S.Files[r]);
        if S.More[r] <> nil then for m := 0 to S.More[r].Count-1 do T := T + '+' + ExtractFileName(S.More[r][m]);
      end;
      WriteLn(T);
    end;
    if Songs.Count = 0 then WriteLn('   (kein Song)');
    if Det.Kind <> dkNone then
    begin
      Old := TList.Create;
      try
        FindSongs(Det.Rules, Old);
        WriteLn('   bisher ', Old.Count, ' Songs, DAW-Vorrang=', DawVorrang(Old, Songs));
      finally FreeSongs(Old); Old.Free; end;
    end;
  finally FreeSongs(Songs); Songs.Free; Log.Free; end;
end;
begin
  Cfg := TDawConfig.Create;
  Root := IncludeTrailingPathDelimiter(GetTempDir) + 'stempacker-faelle' + PathDelim;
  DeleteDirectory(Root, False);
  Spec := TStringList.Create; Spec.LoadFromFile(ParamStr(1));
  CaseDir := '';
  for i := 0 to Spec.Count-1 do begin
    Ln := Spec[i];
    if Trim(Ln) = '' then Continue;
    if Ln[1] = '#' then begin Run(CaseDir); CaseDir := Root + Trim(Copy(Ln, 2, MaxInt)) + '/'; ForceDirectories(CaseDir); end
    else Touch(CaseDir + Ln);
  end;
  Run(CaseDir);
end.
