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
  Classes, SysUtils, FileUtil, LazFileUtils, packmatch, packdaw, packjob;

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
  B9: array[0..3] of string = ('Synth Wave', 'Synth Wave Drums', 'Synth Wave Bass', 'Synth Wave Vocals');
  B10: array[0..3] of string = ('Drums', 'Bass', 'Love Song', 'Vocals');
  B11: array[0..5] of string = ('Original Mix', 'Instrumental', 'Acapella', 'Extended Mix', 'Club Mix', 'Radio Edit');
  B12: array[0..3] of string = ('Kick 1', 'Kick 2', 'Bass 1', 'Pad 1');
  B13: array[0..5] of string = ('Kick In', 'Snare Top', 'OH L', 'Bass DI', 'Vox', 'Vox Dbl');
  B15: array[0..3] of string = ('Deep Bass', 'Deep Bass Drums', 'Deep Bass Bass', 'Deep Bass Vocals');
  B16: array[0..3] of string = ('Kick L', 'Kick R', 'Bass', 'Vox');
  B17: array[0..5] of string = ('Drums', 'Bass', 'Other', 'Vocals', 'Instrumental', 'Acapella');
  B25: array[0..5] of string = ('Kick', 'Snare', 'Hi Hat', 'Clap', 'Open Hat', '808');
  B19: array[0..3] of string = ('Schlagzeug', 'Bass', 'Gitarre', 'Gesang');
  { for-in über ein Array-Literal nähme die Länge des ersten Texts als
    Kurzstring-Länge, darum feste Konstanten }
var
  A, T: string;
  i: Integer;

{ Tags aus dem Ordnernamen (packjob): Master mit Titel, aber ohne
  Künstler -> Künstler vom Ordner; Master mit Künstler -> nicht überschreiben }
procedure TagChecks;
var
  S: TPackSong;
  Opt: TPackOptions;
  Tags: TSrcTags;
  Args: TStringList;
begin
  S := TPackSong.Create;
  Args := TStringList.Create;
  try
    S.Name := 'Artist - Song'; S.Artist := 'Artist'; S.Title := 'Song';
    S.Files[0] := '/x/Song.wav'; S.Files[1] := '/x/Drums.wav'; S.Files[2] := '/x/Bass.wav';
    S.Files[3] := '/x/Keys.wav'; S.Files[4] := '/x/Vocals.wav';
    Opt := Default(TPackOptions); Opt.AacKbps := 320;
    Tags := Default(TSrcTags); Tags.Title := 'Song (Original Mix)';
    BuildPackArgs(S, Opt, '', '/x/o.mp4', Tags, Args);
    Check(Args.IndexOf('artist=Artist') >= 0, 'Tags: Master-Titel ohne Künstler -> Künstler vom Ordner');
    Check(Args.IndexOf('title=Song') < 0, 'Tags: Master-Titel bleibt');
    Args.Clear; Tags.Artist := 'Someone';
    BuildPackArgs(S, Opt, '', '/x/o.mp4', Tags, Args);
    Check(Args.IndexOf('artist=Artist') < 0, 'Tags: Master-Künstler bleibt');
    Args.Clear; Tags := Default(TSrcTags);
    BuildPackArgs(S, Opt, '', '/x/o.mp4', Tags, Args);
    Check((Args.IndexOf('artist=Artist') >= 0) and (Args.IndexOf('title=Song') >= 0), 'Tags: ohne Master-Tags vom Ordner');
    { nur album_artist im Master: Traktor zeigt keinen Künstler -> vom Ordner }
    Tags := ParseFFMetadata(';FFMETADATA1'#10'title=Song (Original Mix)'#10'album_artist=Various'#10);
    Check(Tags.Artist = '', 'Tags: album_artist zählt nicht als Künstler');
    Args.Clear;
    BuildPackArgs(S, Opt, '', '/x/o.mp4', Tags, Args);
    Check(Args.IndexOf('artist=Artist') >= 0, 'Tags: nur album_artist -> Künstler vom Ordner');
  finally
    Args.Free;
    S.Free;
  end;
end;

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
    SplitArtistTitle('Künstler — Titel (Stems)', A, T);
    Check((A = 'Künstler') and (T = 'Titel'), 'Split 6 langer Strich + (Stems)');
    SplitArtistTitle('A'#$C2#$A0'- B [stems]', A, T);
    Check((A = 'A') and (T = 'B'), 'Split 7 NBSP + [stems]');

    { --- Zuordnung einzelner Namen --- }
    { Bitwig 6.2 Stems und Trennung }
    C('Vocals', 4); C('Drums', 1); C('Bass', 2); C('Guitar', 3); C('Piano', 3); C('Other', 3);
    C('Keys', 3); C('Synth', 3); C('Pads', 3); C('Percussion', 1); C('Strings', 3);
    C('Brass', 3); C('Woodwinds', 3); C('FX', 3); C('Returns', 3); C('Master', 0);
    { Bitwig "Export by Track" mit Nummer }
    C('01 Kick', 1); C('02 Snare', 1); C('03 Hi-Hat', 1); C('04 Sub Bass', 2);
    C('05 Lead Vocal', 4); C('06 Lead', -2); C('07 Pad', 3);
    { Ableton, Logic, Reaper, FL }
    C('1-Drums', 1); C('2-Bass', 2); C('Drums#01', 1); C('Vocals_02', 4);
    C('Insert 3', -2); C('Kick 2', 1); C('808', 2); C('Bass Guitar', 2);
    C('Synth Bass', 2); C('Drum Mix', -2); C('Mix', 0); C('Full Mix', 0);
    C('Backing Vocals', 4); C('Choir', 4); C('BVs', 4); C('Click', -1);
    C('Metronome', -1); C('Drums Returns', 1); C('Vox (Dbl)', 4);
    C('Acoustic Guitar', 3); C('Gesang', 4); C('Something', -2);
    C('Electric Bass', 2); C('Bass Drum', 1); C('Drum Bus', 1);
    C('VOCALS', 4); C('vocals.final', 4);
    { Zusätze am Ende, schwache Master-Wörter }
    C('Kick In', 1); C('Snare Top', 1); C('OH L', 1); C('Bass DI', 2); C('Vox Dbl', 4);
    C('Drums (L)', 1); C('Love Song', -2); C('Original Mix', 0); C('Main', 0);
    C('Stereo Mix', 0); C('Lead Me', -2);
    { Summen, Fassungen, Ignorieren überall, deutsche Namen, schwache Wörter }
    C('Instrumental', -3); C('Acapella', -3); C('A Cappella', -3); C('Karaoke', -3);
    C('Remix', -4); C('Radio Edit', -4); C('Extended', -4);
    C('Count In', -1); C('Guide Vocal', -1); C('Click 2', -1);
    C('Bass Synth', 2); C('Vocal FX', 4); C('Drum FX', 1); C('Synths', 3); C('SFX', 3);
    C('Schlagzeug', 1); C('Gitarre', 3); C('Klavier', 3); C('Streicher', 3);
    C('Chor', 4); C('Bläser', 3); C('Flügel', 3); C('Drum Machine', 1); C('Polysynth', 3);
    C('Kontrabass', 2); C('Inst 1', -2); C('Bassdrum', 1); C('Kick Sub', 1);
    C('Drums Copy', -4); C('Bass - Kopie', -4);
    Check(DawNormalize('Lead'#$C2#$A0'Vocal') = 'lead vocal', 'Normalize NBSP');
    Check(DawNormalize('Kick'#$E2#$80#$90'1') = 'kick 1', 'Normalize U+2010');
    Check(DawNormalize('„Vox“') = 'vox', 'Normalize Anführungszeichen');
    Check(Cfg.IsTrackName('drums') and Cfg.IsTrackName('bass guitar 2') and
          not Cfg.IsTrackName('deep bass') and not Cfg.IsTrackName('synth wave'), 'IsTrackName');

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
    Expect('b2/Mein Song', 'MyProj||MyProj|0:MyProj - Master.flac|1:MyProj - Drums.flac|2:MyProj - Bass.flac|3:MyProj - Keys.flac+MyProj - Returns.flac|4:MyProj - Vocals.flac');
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
    Expect('b7', 'Song7||Song7|0:Song7.wav|1:Song7 Drums.wav|2:Song7 Bass.wav|3:|4:Song7 Vocals.wav');
    { 8: "drums" und "drums 2" -> kein Projektname, beides Drums }
    for i := 0 to 3 do Touch('b8/A - S/' + B8[i] + '.wav');
    Expect('b8', '');                  // "drums" + "drums 2": doppelt, nicht packen
    { 9: Projektname mit Spurwort ("Synth Wave") bleibt Projektname -> Master }
    for i := 0 to 3 do Touch('b9/Neu/' + B9[i] + '.wav');
    Expect('b9', 'Synth Wave||Synth Wave|0:Synth Wave.wav|1:Synth Wave Drums.wav|2:Synth Wave Bass.wav|3:|4:Synth Wave Vocals.wav');
    { 10: Spur "Love Song" ist kein Master, sondern Other }
    for i := 0 to 3 do Touch('b10/K - T/' + B10[i] + '.wav');
    Expect('b10', '');                 // "Love Song" ist kein Spurname
    { 11: Promo-Ordner mit Mix-Fassungen -> kein Song }
    for i := 0 to 5 do Touch('b11/Promo/Track X (' + B11[i] + ').wav');
    Expect('b11', '');
    { 12: Sample-Ordner ohne Künstler-Titel -> kein Song }
    for i := 0 to 3 do Touch('b12/Pack/' + B12[i] + '.wav');
    Expect('b12', '');
    { 13: Mehrspur-Namen mit Zusätzen }
    for i := 0 to 5 do Touch('b13/A - B/' + B13[i] + '.wav');
    Expect('b13', '');                 // "Vox" + "Vox Dbl": doppelt
    for i := 0 to 4 do Touch('b13b/A - B/' + B13[i] + '.wav');
    Expect('b13b', 'A - B|A|B|0:|1:Kick In.wav+OH L.wav+Snare Top.wav|2:Bass DI.wav|3:|4:Vox.wav');

    { 15: Projektname "Deep Bass" bleibt Projektname -> Master }
    for i := 0 to 3 do Touch('b15/Neu/' + B15[i] + '.wav');
    Expect('b15', 'Deep Bass||Deep Bass|0:Deep Bass.wav|1:Deep Bass Drums.wav|2:Deep Bass Bass.wav|3:|4:Deep Bass Vocals.wav');
    { 16: links/rechts geteilte Spur -> Ordner nicht automatisch }
    for i := 0 to 3 do Touch('b16/A - B/' + B16[i] + '.wav');
    Expect('b16', '');
    { 17: Stems plus Instrumental und Acapella -> Summen nicht verwenden }
    for i := 0 to 5 do Touch('b17/A - B/' + B17[i] + '.wav');
    Expect('b17', 'A - B|A|B|0:|1:Drums.wav|2:Bass.wav|3:Other.wav|4:Vocals.wav');
    { 18: Stems plus andere Fassung -> Promo-Ordner, kein Song }
    for i := 0 to 3 do Touch('b18/A - B/' + B3[i mod 3] + '.wav');
    Touch('b18/A - B/Vocals.wav'); Touch('b18/A - B/Radio Edit.wav');
    Expect('b18', '');
    { 19: ohne Trenner und Master: drei Stems reichen nicht, vier deutsche schon }
    for i := 0 to 2 do Touch('b19/Drei/' + B3[i] + '.wav');
    for i := 0 to 3 do Touch('b19/Vier/' + B19[i] + '.wav');
    Expect('b19', 'Vier||Vier|0:|1:Schlagzeug.wav|2:Bass.wav|3:Gitarre.wav|4:Gesang.wav');
    { 20: "(Stems)" im Ordnernamen gehört nicht zum Titel }
    for i := 0 to 2 do Touch('b20/A - B (Stems)/' + B3[i] + '.wav');
    Expect('b20', 'A - B|A|B|0:|1:Drums.wav|2:Bass.wav|3:Other.wav|4:');

    { 21: Gesamtmix mit Titel im Namen wird Master, nicht Other }
    for i := 0 to 3 do Touch('b21/Artist - Title/' + B17[i] + '.wav');
    Touch('b21/Artist - Title/Artist - Title (Final Mix).wav');
    Expect('b21', 'Artist - Title|Artist|Title|0:Artist - Title (Final Mix).wav|1:Drums.wav|2:Bass.wav|3:Other.wav|4:Vocals.wav');
    { 22: Premaster neben Stems -> Master }
    for i := 0 to 3 do Touch('b22/A - Song/' + B17[i] + '.wav');
    Touch('b22/A - Song/Premaster.wav');
    Expect('b22', 'A - Song|A|Song|0:Premaster.wav|1:Drums.wav|2:Bass.wav|3:Other.wav|4:Vocals.wav');
    { 23: Kopien ("- Kopie", "(1)") -> Ordner nicht packen }
    for i := 0 to 3 do Touch('b23/A - Song/' + B17[i] + '.wav');
    Touch('b23/A - Song/Drums - Kopie.wav');
    for i := 0 to 3 do Touch('b23/B - Song/' + B17[i] + '.wav');
    Touch('b23/B - Song/Bass (1).wav');
    Expect('b23', '');
    { 24: "Drums" neben Kick/Snare, Bus neben Einzelspuren, Dry/Wet -> nicht packen }
    for i := 0 to 3 do Touch('b24/A - Song/' + B17[i] + '.wav');
    Touch('b24/A - Song/Kick.wav'); Touch('b24/A - Song/Snare.wav');
    for i := 0 to 3 do Touch('b24/B - Song/' + B17[i] + '.wav');
    Touch('b24/B - Song/Vocal Bus.wav');
    Touch('b24/C - Song/Drums.wav'); Touch('b24/C - Song/Bass.wav');
    Touch('b24/C - Song/Lead Vocal Dry.wav'); Touch('b24/C - Song/Lead Vocal Wet.wav');
    Expect('b24', '');
    { 25: Kit-, Album- und Zahlen-Ordner -> kein Song }
    for i := 0 to 5 do Touch('b25/Metro - Drum Kit/' + B25[i] + '.wav');
    Touch('b25/Artist - Album/01 Intro.mp3'); Touch('b25/Artist - Album/02 Bass.mp3');
    Touch('b25/Artist - Album/03 Drums.mp3'); Touch('b25/Artist - Album/04 Outro.mp3');
    Touch('b25/01 - Intro/Drums.wav'); Touch('b25/01 - Intro/Bass.wav');
    Expect('b25', '');
    { 26: Unterordner "Stems" -> Name vom Ordner darüber }
    for i := 0 to 3 do Touch('b26/Künstler - Titel/Stems/' + B17[i] + '.wav');
    Expect('b26', 'Künstler - Titel/Künstler - Titel|Künstler|Titel|0:|1:Drums.wav|2:Bass.wav|3:Other.wav|4:Vocals.wav');
    { 27: Bitwig 6.2 Kategorien mit Drums und Percussion -> beide Drums }
    Touch('b27/A - Song/Drums.wav'); Touch('b27/A - Song/Percussion.wav');
    Touch('b27/A - Song/Bass.wav'); Touch('b27/A - Song/Keys.wav'); Touch('b27/A - Song/Master.wav');
    Expect('b27', 'A - Song|A|Song|0:Master.wav|1:Drums.wav+Percussion.wav|2:Bass.wav|3:Keys.wav|4:');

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
    C('Piano', 3); C('Lead', -2); C('Something', -2);
    Check(Cfg.UnknownMode = dumSkip, 'Vorlage: Unbekannt=Ueberspringen');
    with TStringList.Create do
    try
      Add('[Einstellungen]'); Add('Unbekannt=Ignorieren');
      SaveToFile(Root + 'ign.ini');
    finally
      Free;
    end;
    Cfg.LoadFromFile(Root + 'ign.ini');
    Check(Cfg.UnknownMode = dumIgnore, 'Unbekannt=Ignorieren');
    Touch('b14/A - B/Drums.wav'); Touch('b14/A - B/Bass.wav'); Touch('b14/A - B/Insert 3.wav');
    Touch('b14/A - B/Vocals.wav');
    Expect('b14', 'A - B|A|B|0:|1:Drums.wav|2:Bass.wav|3:|4:Vocals.wav');

    DeleteDirectory(Root, False);
  finally
    Cfg.Free;
  end;
  TagChecks;
  WriteLn(Checks, ' Prüfungen, ', Fails, ' Fehler');
  if Fails > 0 then Halt(1);
end.
