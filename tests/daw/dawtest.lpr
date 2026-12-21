{ ============================================================================
  dawtest.lpr  -  Tests für die DAW-Erkennung (packdaw.pas)

  Zweck   : Prüft die Zuordnung von Spurnamen zu Stems (Bitwig, Ableton,
            FL Studio, Logic, Reaper ...) und die Song-Ordner-Suche mit
            leeren Testdateien. Jede Abweichung wird mit FEHLER gemeldet,
            der Exitcode ist dann 1.
  Benutzung:
            fpc -Fu../../src -Fu<lazutils> dawtest.lpr && ./dawtest
  Versionen:
    0.5  (21.12.2026)  Erste Version
  ============================================================================ }
program dawtest;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, FileUtil, LazFileUtils, packmatch, packdaw;

var
  Cfg: TDawConfig;
  Fails, Checks: Integer;
  Root: string;

procedure Check(Ok: Boolean; const What: string);
begin
  Inc(Checks);
  if not Ok then
  begin
    Inc(Fails);
    WriteLn('FEHLER: ', What);
  end;
end;

{ Einzelnen Namen zuordnen (ohne Projektname/Ordner) }
procedure C(const Name: string; Want: Integer);
var Got: Integer;
begin
  Got := Cfg.Classify(Name, '', '');
  Check(Got = Want, Format('"%s" -> %d, erwartet %d', [Name, Got, Want]));
end;

procedure Touch(const Rel: string);
var F: TFileStream;
begin
  ForceDirectories(ExtractFilePath(Root + Rel));
  F := TFileStream.Create(Root + Rel, fmCreate);
  F.Free;
end;

{ Song-Ordner suchen und Ergebnis als Text zurückgeben:
  "Name|Artist|Title|M:datei|1:datei+datei|..." pro Song, mit ; getrennt }
function Scan(const Sub: string): string;
var
  Songs: TList;
  Log: TStringList;
  i, r, k: Integer;
  S: TPackSong;
begin
  Result := '';
  Songs := TList.Create;
  Log := TStringList.Create;
  try
    FindDawSongs(Root + Sub, Cfg, Songs, Log);
    for i := 0 to Songs.Count - 1 do
    begin
      S := TPackSong(Songs[i]);
      if Result <> '' then Result := Result + ';';
      Result := Result + S.SubDir + S.Name + '|' + S.Artist + '|' + S.Title;
      for r := 0 to ROLE_COUNT - 1 do
      begin
        Result := Result + '|' + IntToStr(r) + ':' + ExtractFileName(S.Files[r]);
        if S.More[r] <> nil then
          for k := 0 to S.More[r].Count - 1 do
            Result := Result + '+' + ExtractFileName(S.More[r][k]);
      end;
    end;
  finally
    FreeSongs(Songs);
    Songs.Free;
    Log.Free;
  end;
end;

procedure Expect(const Sub, Want: string);
var Got: string;
begin
  Got := Scan(Sub);
  Check(Got = Want, Format('Ordner %s:'#10'  ist      %s'#10'  erwartet %s', [Sub, Got, Want]));
end;

const
  BW6: array[0..5] of string = ('Vocals', 'Drums', 'Bass', 'Guitar', 'Piano', 'Other');
  B2: array[0..5] of string = ('MyProj - Drums', 'MyProj - Bass', 'MyProj - Keys', 'MyProj - Vocals', 'MyProj - Master', 'MyProj - Returns');
  B3: array[0..2] of string = ('Drums', 'Bass', 'Other');
  B7: array[0..3] of string = ('Song7', 'Song7 Drums', 'Song7 Bass', 'Song7 Vocals');
  B8: array[0..3] of string = ('drums', 'drums 2', 'bass', 'vocals');
  { for-in über ein Array-Literal nähme die Länge des ersten Texts als
    Kurzstring-Länge, darum feste Konstanten }
var
  A, T: string;
  i: Integer;
begin
  Fails := 0; Checks := 0;
  Cfg := TDawConfig.Create;
  try
    { --- Normalisieren, Künstler/Titel --- }
    Check(DawNormalize('Lead_Vocal (Dbl).WAV') = 'lead vocal dbl wav', 'Normalize 1');
    Check(DawNormalize('  Drums#01 ') = 'drums 01', 'Normalize 2');
    SplitArtistTitle('Artist One - Song Title', A, T);
    Check((A = 'Artist One') and (T = 'Song Title'), 'Split 1');
    SplitArtistTitle('Daft Punk - Harder - Better (Remix)', A, T);
    Check((A = 'Daft Punk') and (T = 'Harder - Better (Remix)'), 'Split 2');
    SplitArtistTitle('NurTitel', A, T);
    Check((A = '') and (T = 'NurTitel'), 'Split 3');
    SplitArtistTitle('Künstler – Titel', A, T);
    Check((A = 'Künstler') and (T = 'Titel'), 'Split 4 Gedankenstrich');
    SplitArtistTitle('AC-DC - Back', A, T);
    Check((A = 'AC-DC') and (T = 'Back'), 'Split 5 Bindestrich im Namen');

    { --- Zuordnung einzelner Namen --- }
    { Bitwig 6.2 Stems und Trennung }
    C('Vocals', 4); C('Drums', 1); C('Bass', 2); C('Guitar', 3); C('Piano', 3); C('Other', 3);
    C('Keys', 3); C('Synth', 3); C('Pads', 3); C('Percussion', 1); C('Strings', 3);
    C('Brass', 3); C('Woodwinds', 3); C('FX', 3); C('Returns', 3); C('Master', 0);
    { Bitwig "Export by Track" mit Nummer }
    C('01 Kick', 1); C('02 Snare', 1); C('03 Hi-Hat', 1); C('04 Sub Bass', 2);
    C('05 Lead Vocal', 4); C('06 Lead', 3); C('07 Pad', 3);
    { Ableton, Logic, Reaper, FL }
    C('1-Drums', 1); C('2-Bass', 2); C('Drums#01', 1); C('Vocals_02', 4);
    C('Insert 3', -2); C('Kick 2', 1); C('808', 2); C('Bass Guitar', 2);
    C('Synth Bass', 2); C('Drum Mix', 1); C('Mix', 0); C('Full Mix', 0);
    C('Backing Vocals', 4); C('Choir', 4); C('BVs', 4); C('Click', -1);
    C('Metronome', -1); C('Drums Returns', 1); C('Vox (Dbl)', 4);
    C('Acoustic Guitar', 3); C('Gesang', -2); C('Something', -2);
    C('Electric Bass', 2); C('Bass Drum', 1); C('Drum Bus', 1);
    C('VOCALS', 4); C('vocals.final', 4);

    { --- Song-Ordner --- }
    Root := IncludeTrailingPathDelimiter(GetTempDir) + 'stempacker-dawtest' + PathDelim;
    DeleteDirectory(Root, False);
    { 1: Bitwig 6 Stems, zwei Song-Ordner }
    for i := 0 to 5 do
    begin A := BW6[i];
      Touch('b1/Artist One - Song Title/' + A + '.wav');
      Touch('b1/Zweiter - Über Ä/' + A + '.wav');
    end;
    Expect('b1', 'Artist One - Song Title|Artist One|Song Title|0:|1:Drums.wav|2:Bass.wav|3:Guitar.wav+Other.wav+Piano.wav|4:Vocals.wav;' +
                 'Zweiter - Über Ä|Zweiter|Über Ä|0:|1:Drums.wav|2:Bass.wav|3:Guitar.wav+Other.wav+Piano.wav|4:Vocals.wav');
    { 2: einzelner Song-Ordner direkt gezogen, mit Master und Projektname vorne }
    for i := 0 to 5 do
      Touch('b2/Mein Song/' + B2[i] + '.flac');
    Expect('b2/Mein Song', 'Mein Song||Mein Song|0:MyProj - Master.flac|1:MyProj - Drums.flac|2:MyProj - Bass.flac|3:MyProj - Keys.flac+MyProj - Returns.flac|4:MyProj - Vocals.flac');
    { 3: gleiche Datei in WAV und MP3 -> nur WAV; Klick ignoriert; Instrumental ohne Vocals }
    for i := 0 to 2 do
    begin A := B3[i];
      Touch('b3/X - Y/' + A + '.wav');
      Touch('b3/X - Y/' + A + '.mp3');
    end;
    Touch('b3/X - Y/Click.wav');
    Expect('b3', 'X - Y|X|Y|0:|1:Drums.wav|2:Bass.wav|3:Other.wav|4:');
    { 4: Album-Ordner mit normalen Songs -> kein Song }
    Touch('b4/Album/01 Morning Light.mp3'); Touch('b4/Album/02 Bass Lover.mp3');
    Touch('b4/Album/03 Midnight.mp3'); Touch('b4/Album/04 Drum Solo.mp3');
    Expect('b4', '');
    { 5: Sample-Ordner nur mit Drums -> kein Song }
    Touch('b5/Kicks/Kick 01.wav'); Touch('b5/Kicks/Kick 02.wav'); Touch('b5/Kicks/Snare.wav');
    Expect('b5', '');
    { 6: Master heisst wie der Ordner, Bitwig nummeriert, Unterordner-Ebene }
    Touch('b6/2026/Artist - Tune/Artist - Tune.wav');
    Touch('b6/2026/Artist - Tune/01 Kick.wav'); Touch('b6/2026/Artist - Tune/02 Snare.wav');
    Touch('b6/2026/Artist - Tune/03 Bass.wav'); Touch('b6/2026/Artist - Tune/04 Lead Vox.wav');
    Touch('b6/2026/Artist - Tune/05 Pad.wav');
    Expect('b6', '2026/Artist - Tune|Artist|Tune|0:Artist - Tune.wav|1:01 Kick.wav+02 Snare.wav|2:03 Bass.wav|3:05 Pad.wav|4:04 Lead Vox.wav');
    { 7: Projektname als Master ohne Trenner ("MyProj.wav" neben "MyProj Drums.wav") }
    for i := 0 to 3 do Touch('b7/Ordner/' + B7[i] + '.wav');
    Expect('b7', 'Ordner||Ordner|0:Song7.wav|1:Song7 Drums.wav|2:Song7 Bass.wav|3:|4:Song7 Vocals.wav');
    { 8: "drums" und "drums 2" -> kein Projektname, beides Drums }
    for i := 0 to 3 do Touch('b8/S/' + B8[i] + '.wav');
    Expect('b8', 'S||S|0:|1:drums 2.wav+drums.wav|2:bass.wav|3:|4:vocals.wav');

    { --- Datei aus StemPacker-DAW.ini --- }
    with TStringList.Create do
    try
      Add('[Vocals]'); Add('Woerter=Gesang, Lead');
      Add('[Ignorieren]'); Add('Woerter=Piano');
      SaveToFile(Root + 'daw.ini');
    finally
      Free;
    end;
    Cfg.LoadFromFile(Root + 'daw.ini');
    C('Gesang', 4); C('Lead', 4); C('Piano', -1); C('Guitar', 3);
    Check(WriteDawTemplate(Root + 'vorlage.ini') and FileExists(Root + 'vorlage.ini'), 'Vorlage');
    Cfg.Free;
    Cfg := TDawConfig.Create;
    Cfg.LoadFromFile(Root + 'vorlage.ini');           // leere Vorlage ändert nichts
    C('Piano', 3); C('Lead', 3); C('Something', -2);
    Check(Cfg.UnknownToOther, 'Vorlage: Unbekannt=Other');

    DeleteDirectory(Root, False);
  finally
    Cfg.Free;
  end;
  WriteLn(Checks, ' Prüfungen, ', Fails, ' Fehler');
  if Fails > 0 then Halt(1);
end.
