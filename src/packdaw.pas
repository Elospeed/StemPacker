{ ============================================================================
  packdaw.pas  -  Stems aus DAW-Exporten erkennen (Elospeed StemPacker)

  Autor   : Elospeed
  Lizenz  : frei (wie Elospeed StemMaker)

  Zweck
    Bitwig, Ableton, FL Studio, Logic und andere DAWs exportieren Stems
    mit nackten Spurnamen, ohne Songnamen im Dateinamen:
        Künstler - Titel\Vocals.wav, Drums.wav, Bass.wav, Guitar.wav ...
    Der Song steckt dort im Ordnernamen. Diese Unit findet solche
    Song-Ordner, ordnet jede Datei einem der vier Traktor-Stems zu und
    legt dafür TPackSong-Objekte an (wie FindSongs in packmatch.pas).

  Prinzip
    1. Alle Audiodateien des gezogenen Ordners (mit Unterordnern) werden
       nach Ordner gruppiert. Jeder Ordner ist ein möglicher Song.
    2. Pro Datei wird der Name bereinigt (Kleinschreibung, Satzzeichen
       -> Leerzeichen, Spurnummern am Ende weg, gemeinsamer Anfang aller
       Dateien im Ordner weg, z. B. der Projektname) und in Wörter zerlegt.
    3. Die Wörter werden mit den Wortlisten verglichen. Es zählt das am
       weitesten rechts stehende Wort bzw. die längste Wortgruppe:
         "Bass Guitar" -> Bass (Gruppe "bass guitar" ist länger)
         "Synth Bass"  -> Bass (steht rechts)
         "01 Kick 2"   -> Drums (Nummern zählen nicht)
       Master-Wörter und Wörter mit ~ davor sind "schwach": sie gelten nur,
       wenn kein anderes Wort passt ("Drum Mix" -> Drums, "Mix" -> Master).
       Unbekannte Namen kommen zu Other (einstellbar).
    4. Ein Ordner gilt als Song, wenn mindestens zwei verschiedene Stems
       darin vorkommen und es nicht mehr unbekannte als bekannte Dateien
       gibt (sonst wäre z. B. ein Album-Ordner ein "Song"). Bekannt heisst:
       das Spurwort steht am Ende ("01 Kick"), nicht mitten drin
       ("Bass Lover" ist ein Songtitel, kein Bass).
    5. Gleicher Name in mehreren Formaten (Drums.wav + Drums.mp3): nur eine
       Datei zählt (verlustfrei vor verlustbehaftet), sonst wäre der Stem
       doppelt so laut.
    6. Songname = Ordnername; "Künstler - Titel" wird beim ersten " - "
       in Künstler und Titel geteilt (für die Tags).

  Einstellbar (für weitere DAWs)
    Die Datei StemPacker-DAW.ini (neben StemPacker.ini) ergänzt die
    eingebauten Wortlisten. Abschnitte [Drums] [Bass] [Other] [Vocals]
    [Master] [Ignorieren], je Schlüssel Woerter=wort1, wort2, zwei woerter.
    Ein Wort aus der Datei gewinnt gegen ein eingebautes Wort mit gleichem
    Text in einer anderen Liste. [Einstellungen] Unbekannt=Other oder
    Unbekannt=Ignorieren. Fehlt die Datei, legt WriteDawTemplate eine leere
    Vorlage mit Erklärung an.

  Benutzung
    Cfg := TDawConfig.Create;  Cfg.LoadFromFile(...);
    if FindDawSongs(Ordner, Cfg, Songs, Log) > 0 then ...  // TPackSong-Liste

  Keine Oberfläche, darum auch ohne Windows testbar (tests/daw).

  Versionen:
    0.5  (21.12.2026)  Erste Version
  ============================================================================ }
unit packdaw;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, IniFiles, LazFileUtils, LazUTF8, packmatch;

const
  DAW_IGNORE  = -1;        // Datei wird nicht verwendet (Klick, Metronom ...)
  DAW_UNKNOWN = -2;        // kein Wort erkannt
  DAW_INI     = 'StemPacker-DAW.ini';

type
  { Wortlisten: Rolle 0 = Master, 1..4 = Drums, Bass, Other, Vocals;
    dazu die Liste der Wörter, die ignoriert werden }
  TDawConfig = class
  private
    FWords  : array[0..ROLE_COUNT - 1] of TStringList;  // pro Rolle, Wörter normalisiert
    FIgnore : TStringList;                             // ignorierte Wörter
    procedure AddWords(List: TStringList; const CSV: string; UserWords: Boolean);
    procedure RemoveEverywhere(const W: string; Keep: TStringList);
  public
    UnknownToOther: Boolean;                           // unbekannte Namen -> Other (sonst ignorieren)
    constructor Create;                                // mit eingebauten Wortlisten
    destructor Destroy; override;
    { Ergänzungen aus StemPacker-DAW.ini laden (fehlt sie: nichts tun) }
    procedure LoadFromFile(const FileName: string);
    { Datei einem Stem zuordnen: 0..4, DAW_IGNORE oder DAW_UNKNOWN.
      Prefix = gemeinsamer Anfang (normalisiert) aller Dateien im Ordner,
      Folder = normalisierter Ordnername. }
    function Classify(const BaseName, Prefix, Folder: string): Integer;
    { Wie Classify; AtEnd = das Wort steht am Ende des Namens ("Drums",
      "01 Kick 2") und nicht mitten drin ("Drum Solo", "Bass Lover").
      Nur solche Treffer machen einen Ordner zum Song-Ordner. }
    function ClassifyEx(const BaseName, Prefix, Folder: string; out AtEnd: Boolean): Integer;
  end;

{ Text normalisieren: klein, alles ausser Buchstaben/Ziffern -> ein
  Leerzeichen, vorne/hinten ohne Leerzeichen. "Drums#01" -> "drums 01" }
function DawNormalize(const S: string): string;

{ "Künstler - Titel" teilen (auch mit "–"). Ohne Trenner: Artist = '' }
procedure SplitArtistTitle(const FolderName: string; out Artist, Title: string);

{ Song-Ordner im Ordner (mit Unterordnern) suchen und als TPackSong in
  Songs anhängen. Log bekommt pro Song die Zuordnung (darf nil sein).
  Ergebnis = Anzahl gefundener Songs. }
function FindDawSongs(const Folder: string; Cfg: TDawConfig; Songs: TList;
  Log: TStrings): Integer;

{ Leere Vorlage StemPacker-DAW.ini mit Erklärung schreiben (nur wenn es
  sie noch nicht gibt). Ergebnis: True, wenn die Datei jetzt existiert. }
function WriteDawTemplate(const FileName: string): Boolean;

implementation

const
  { Eingebaute Wortlisten. ~ = schwach (gilt nur ohne anderes Wort).
    Bitwig 6.2 "Export by Stem": Drums, Bass, Vocals, Keys, Guitar, Other,
    Synth, Pads, Percussion, Strings, Brass, Woodwinds, FX, Returns;
    Bitwig-Trennung: Piano; dazu übliche Spurnamen anderer DAWs. }
  DEF_DRUMS =
    'drums, drum, drumkit, drum kit, kit, percussion, percussions, perc, ' +
    'kick, kicks, bd, kick drum, bass drum, snare, snares, sd, clap, claps, ' +
    'rim, rimshot, hihat, hihats, hi hat, hi hats, hh, hat, hats, ride, crash, ' +
    'cymbal, cymbals, overhead, overheads, oh, tom, toms, shaker, shakers, ' +
    'tamb, tambourine, conga, congas, bongo, bongos, beat, beats, breakbeat, ' +
    'drum loop, drum bus, drum buss';
  DEF_BASS =
    'bass, basses, bassline, bass line, sub, subs, sub bass, subbass, 808, ' +
    '808s, bass guitar, electric bass, upright bass, double bass, synth bass, ' +
    'reese, bass bus, bass buss';
  DEF_OTHER =
    'other, others, instruments, instrument, instrumental, music, melody, ' +
    'melodies, guitar, guitars, gtr, acoustic, electric guitar, ' +
    'acoustic guitar, piano, pianos, keys, keyboard, keyboards, rhodes, ' +
    'organ, synth, synths, lead, leads, pad, pads, arp, arps, chord, chords, ' +
    'strings, string, brass, horn, horns, woodwind, woodwinds, winds, fx, ' +
    'sfx, effects, atmo, atmos, ambience, pluck, plucks, bell, bells, ' +
    'mallets, harmonics, ~returns, ~return, ~reverb, ~delay, ~sends';
  DEF_VOCALS =
    'vocals, vocal, vox, voice, voices, lead vocal, lead vocals, lead vox, ' +
    'backing vocal, backing vocals, backing vox, backings, bv, bvs, bgv, ' +
    'choir, choirs, adlib, adlibs, ad lib, ad libs, harmony, harmonies, ' +
    'rap, chant, chants, spoken, acapella, a cappella, acappella, singing, ' +
    'singer, vocal bus, vocals bus';
  DEF_MASTER =
    'master, mix, mixdown, full mix, stereo mix, main, main mix, stereo, ' +
    'full, project master, master track, mastered, original, song, ' +
    'master bus, 2 bus, 2bus';
  DEF_IGNORE =
    'click, clicktrack, click track, metronome, count in, countin, guide, ' +
    'guide track, reference, ref, cue, cues, timecode, smpte';

  { Kurze Zusätze am Ende, die nicht zum Spurnamen gehören ("Kick In",
    "Snare Top", "OH L", "Bass DI", "Vox Dbl") - werden wie Nummern
    weggelassen }
  TAIL_WORDS = ' l r left right in out top bottom bot dbl double di amp mono ' +
               'st take tk print wet dry final ';

  { Formate in Vorrangreihenfolge (gleiche Datei in mehreren Formaten) }
  EXT_ORDER = '.wav;.wave;.w64;.flac;.aif;.aiff;.wv;.m4a;.ogg;.opus;.mp3';

{ DawNormalize
  Klein schreiben, jedes Zeichen ausser Buchstabe/Ziffer wird Leerzeichen,
  mehrere Leerzeichen werden eins. Bytes ab 128 (Umlaute in UTF-8) gelten
  als Buchstaben.  "Lead_Vocal (Dbl).WAV" -> "lead vocal dbl wav" }
function DawNormalize(const S: string): string;
var
  i: Integer;
  L: string;
  C: Char;
  Space: Boolean;                                     // letztes Zeichen war ein Trenner
begin
  L := UTF8LowerCase(S);
  Result := '';
  Space := True;
  for i := 1 to Length(L) do
  begin
    C := L[i];
    if (C in ['a'..'z', '0'..'9']) or (Ord(C) >= 128) then
    begin
      Result := Result + C;
      Space := False;
    end
    else if not Space then
    begin
      Result := Result + ' ';
      Space := True;
    end;
  end;
  Result := Trim(Result);
end;

{ Ist das Wort nur aus Ziffern? }
function IsNumber(const W: string): Boolean;
var i: Integer;
begin
  Result := W <> '';
  for i := 1 to Length(W) do
    if not (W[i] in ['0'..'9']) then Exit(False);
end;

{ Normalisierten Namen ohne Nummern am Ende und am Anfang:
  "kick 2" -> "kick", "01 kick" -> "kick" }
function DawStripTail(const N: string): string;
var p: Integer;
begin
  Result := N;
  repeat
    p := LastDelimiter(' ', Result);
    if (p > 0) and IsNumber(Copy(Result, p + 1, MaxInt)) then
      Result := Copy(Result, 1, p - 1)
    else
      Break;
  until False;
  repeat
    p := Pos(' ', Result);
    if (p > 0) and IsNumber(Copy(Result, 1, p - 1)) then
      Result := Copy(Result, p + 1, MaxInt)
    else
      Break;
  until False;
end;

procedure SplitArtistTitle(const FolderName: string; out Artist, Title: string);
var p, L: Integer;
begin
  Artist := '';
  Title := Trim(FolderName);
  { zuerst " - ", sonst Gedankenstrich " – " (UTF-8 E2 80 93) }
  p := Pos(' - ', FolderName);
  L := 3;
  if p = 0 then
  begin
    p := Pos(' ' + #$E2#$80#$93 + ' ', FolderName);
    L := 5;
  end;
  if p > 1 then
  begin
    Artist := Trim(Copy(FolderName, 1, p - 1));
    Title := Trim(Copy(FolderName, p + L, MaxInt));
    if Title = '' then
    begin
      Title := Trim(FolderName);
      Artist := '';
    end;
  end;
end;

{ ============================================================================
  TDawConfig
  ============================================================================ }

constructor TDawConfig.Create;
var r: Integer;
begin
  inherited Create;
  for r := 0 to ROLE_COUNT - 1 do FWords[r] := TStringList.Create;
  FIgnore := TStringList.Create;
  UnknownToOther := True;
  AddWords(FWords[0], DEF_MASTER, False);
  AddWords(FWords[1], DEF_DRUMS, False);
  AddWords(FWords[2], DEF_BASS, False);
  AddWords(FWords[3], DEF_OTHER, False);
  AddWords(FWords[4], DEF_VOCALS, False);
  AddWords(FIgnore, DEF_IGNORE, False);
end;

destructor TDawConfig.Destroy;
var r: Integer;
begin
  for r := 0 to ROLE_COUNT - 1 do FWords[r].Free;
  FIgnore.Free;
  inherited Destroy;
end;

{ TDawConfig.RemoveEverywhere
  Wort aus allen Listen ausser Keep entfernen (ein Wort aus der Datei
  gewinnt gegen das eingebaute in einer anderen Liste) }
procedure TDawConfig.RemoveEverywhere(const W: string; Keep: TStringList);
var
  r, i: Integer;

  procedure Drop(L: TStringList);
  begin
    if L = Keep then Exit;
    i := L.IndexOf(W);
    if i >= 0 then L.Delete(i);
    i := L.IndexOf('~' + W);
    if i >= 0 then L.Delete(i);
  end;

begin
  for r := 0 to ROLE_COUNT - 1 do Drop(FWords[r]);
  Drop(FIgnore);
end;

{ TDawConfig.AddWords
  Kommagetrennte Wörter normalisiert anhängen; ~ vorne bleibt erhalten
  (schwaches Wort). UserWords: aus der Datei, verdrängt gleiche Wörter
  in anderen Listen. }
procedure TDawConfig.AddWords(List: TStringList; const CSV: string; UserWords: Boolean);
var
  Parts: TStringList;
  i: Integer;
  W, Weak: string;
begin
  Parts := TStringList.Create;
  try
    Parts.StrictDelimiter := True;
    Parts.Delimiter := ',';
    Parts.DelimitedText := CSV;
    for i := 0 to Parts.Count - 1 do
    begin
      W := Trim(Parts[i]);
      Weak := '';
      if (W <> '') and (W[1] = '~') then
      begin
        Weak := '~';
        Delete(W, 1, 1);
      end;
      W := DawNormalize(W);
      if W = '' then Continue;
      if UserWords then RemoveEverywhere(W, List);
      if List.IndexOf(Weak + W) < 0 then List.Add(Weak + W);
    end;
  finally
    Parts.Free;
  end;
end;

procedure TDawConfig.LoadFromFile(const FileName: string);
const
  SECTIONS: array[0..ROLE_COUNT - 1] of string = ('Master', 'Drums', 'Bass', 'Other', 'Vocals');
var
  Ini: TIniFile;
  r: Integer;
  V: string;
begin
  if not FileExistsUTF8(FileName) then Exit;
  Ini := TIniFile.Create(FileName);
  try
    for r := 0 to ROLE_COUNT - 1 do
      AddWords(FWords[r], Ini.ReadString(SECTIONS[r], 'Woerter', ''), True);
    AddWords(FIgnore, Ini.ReadString('Ignorieren', 'Woerter', ''), True);
    V := LowerCase(Trim(Ini.ReadString('Einstellungen', 'Unbekannt', 'Other')));
    UnknownToOther := Pos('ignor', V) <> 1;
  finally
    Ini.Free;
  end;
end;

{ TDawConfig.Classify
  Siehe Kopf der Unit, Schritt 2 und 3. Rückgabe: Rolle 0..4, DAW_IGNORE
  oder DAW_UNKNOWN. }
function TDawConfig.Classify(const BaseName, Prefix, Folder: string): Integer;
var AtEnd: Boolean;
begin
  Result := ClassifyEx(BaseName, Prefix, Folder, AtEnd);
end;

function TDawConfig.ClassifyEx(const BaseName, Prefix, Folder: string; out AtEnd: Boolean): Integer;
var
  Toks, PToks: TStringList;
  Name: string;
  BestEnd, BestLen, BestRole: Integer;                 // beste starke Fundstelle
  WEnd, WLen, WRole: Integer;                          // beste schwache Fundstelle

  { Wörter eines Texts in eine Liste }
  procedure Split(const S: string; L: TStringList);
  begin
    L.Clear;
    L.StrictDelimiter := True;
    L.Delimiter := ' ';
    if S <> '' then L.DelimitedText := S;
  end;

  { Wortgruppe P (normalisiert, mit Leerzeichen) in Toks suchen; für jede
    Fundstelle merken, ob sie besser ist (weiter rechts, dann länger) }
  procedure Try1(const Entry: string; Role: Integer);
  var
    P: TStringList;
    Weak: Boolean;
    s, k, E: Integer;
    Ok: Boolean;
  begin
    Weak := (Entry <> '') and (Entry[1] = '~');
    P := TStringList.Create;
    try
      if Weak then Split(Copy(Entry, 2, MaxInt), P) else Split(Entry, P);
      if P.Count = 0 then Exit;
      if Role = 0 then
      begin
        Weak := True;                                  // Master-Wörter sind immer schwach
        { und gelten nur für den ganzen Namen: "Mix", "Full Mix", aber
          nicht "Love Song" oder "Original Mix" (Promo-Fassungen) }
        if P.Count <> Toks.Count then Exit;
      end;
      for s := 0 to Toks.Count - P.Count do
      begin
        Ok := True;
        for k := 0 to P.Count - 1 do
          if Toks[s + k] <> P[k] then begin Ok := False; Break; end;
        if not Ok then Continue;
        E := s + P.Count - 1;                           // Index des letzten Worts
        if Weak then
        begin
          if (E > WEnd) or ((E = WEnd) and (P.Count > WLen)) then
          begin
            WEnd := E; WLen := P.Count; WRole := Role;
          end;
        end
        else if (E > BestEnd) or ((E = BestEnd) and (P.Count > BestLen)) then
        begin
          BestEnd := E; BestLen := P.Count; BestRole := Role;
        end;
      end;
    finally
      P.Free;
    end;
  end;

var
  r, i: Integer;
begin
  AtEnd := True;
  Name := DawNormalize(BaseName);
  { Datei heisst wie der Ordner oder genau wie der gemeinsame Anfang aller
    Dateien (Projektname, z. B. "MyProj" neben "MyProj Drums") -> Master }
  if (Name <> '') and ((Name = Folder) or (Name = Prefix)) then Exit(0);
  Toks := TStringList.Create;
  PToks := TStringList.Create;
  try
    Split(Name, Toks);
    { gemeinsamen Anfang aller Dateien (z. B. Projektname) weglassen }
    Split(Prefix, PToks);
    if (PToks.Count > 0) and (PToks.Count < Toks.Count) then
    begin
      for i := 0 to PToks.Count - 1 do
        if Toks[i] <> PToks[i] then begin PToks.Clear; Break; end;
      for i := 1 to PToks.Count do Toks.Delete(0);
    end;
    { Ordnername vorne weglassen ("Künstler - Titel - Drums") }
    Split(Folder, PToks);
    if (PToks.Count > 0) and (PToks.Count < Toks.Count) then
    begin
      for i := 0 to PToks.Count - 1 do
        if Toks[i] <> PToks[i] then begin PToks.Clear; Break; end;
      for i := 1 to PToks.Count do Toks.Delete(0);
    end;
    { Spurnummern und kurze Zusätze am Ende weg ("Kick 2", "Drums#01",
      "Snare Top", "OH L"), ein Wort bleibt }
    while (Toks.Count > 1) and (IsNumber(Toks[Toks.Count - 1]) or
          (Pos(' ' + Toks[Toks.Count - 1] + ' ', TAIL_WORDS) > 0)) do
      Toks.Delete(Toks.Count - 1);
    if Toks.Count = 0 then Exit(DAW_UNKNOWN);

    BestEnd := -1; BestLen := 0; BestRole := DAW_UNKNOWN;
    WEnd := -1; WLen := 0; WRole := DAW_UNKNOWN;
    for r := 0 to ROLE_COUNT - 1 do
      for i := 0 to FWords[r].Count - 1 do
        Try1(FWords[r][i], r);
    for i := 0 to FIgnore.Count - 1 do
      Try1(FIgnore[i], DAW_IGNORE);
    if BestRole <> DAW_UNKNOWN then
    begin
      Result := BestRole;
      { "Drum Mix", "Drums Returns": Spurwort vorne, Zusatz am Ende }
      AtEnd := (BestEnd = Toks.Count - 1) or (WEnd = Toks.Count - 1);
    end
    else
    begin
      Result := WRole;
      AtEnd := WEnd = Toks.Count - 1;
    end;
  finally
    Toks.Free;
    PToks.Free;
  end;
end;

{ ============================================================================
  Song-Ordner suchen
  ============================================================================ }

{ Rang eines Formats (kleiner = besser), unbekannt = ganz hinten }
function ExtRank(const FileName: string): Integer;
var E: string;
begin
  E := LowerCase(ExtractFileExt(FileName));
  Result := Pos(';' + E + ';', ';' + EXT_ORDER + ';');
  if Result = 0 then Result := MaxInt;
end;

{ Gemeinsamer Wortanfang aller Namen (normalisiert), nur ganze Wörter,
  höchstens so lang wie der kürzeste Name. Bei weniger als zwei Namen leer.
  "myproj drums", "myproj bass", "myproj" -> "myproj" }
function CommonPrefix(Names: TStrings): string;
var
  i, k, n: Integer;
  A, B: TStringList;
begin
  Result := '';
  if Names.Count < 2 then Exit;
  A := TStringList.Create;
  B := TStringList.Create;
  try
    A.StrictDelimiter := True; A.Delimiter := ' ';
    B.StrictDelimiter := True; B.Delimiter := ' ';
    A.DelimitedText := Names[0];
    n := A.Count;
    for i := 1 to Names.Count - 1 do
    begin
      B.DelimitedText := Names[i];
      k := 0;
      while (k < n) and (k < B.Count) and (A[k] = B[k]) do Inc(k);
      n := k;
      if n = 0 then Break;
    end;
    for k := 0 to n - 1 do
    begin
      if Result <> '' then Result := Result + ' ';
      Result := Result + A[k];
    end;
  finally
    A.Free;
    B.Free;
  end;
end;

function FindDawSongs(const Folder: string; Cfg: TDawConfig; Songs: TList;
  Log: TStrings): Integer;
const
  ROLE_NAMES: array[0..ROLE_COUNT - 1] of string = ('Master', 'Drums', 'Bass', 'Other', 'Vocals');
var
  Names, Paths: TStringList;          // alle Audiodateien (relativ / voll)
  Dirs: TStringList;                  // Unterordner (relativ) -> Index-Liste
  Root, Dir, DirName, NormDir, Prefix, Key, Txt: string;
  Files, Norms: TStringList;          // Dateien eines Ordners (voll) / normalisierte Namen
  Roles: array of Integer;
  d, i, j, r, Known, Unknown, Distinct: Integer;
  Seen: array[1..ROLE_COUNT - 1] of Boolean;
  S: TPackSong;
  Masters: TStringList;
  Seen2: TStringList;                 // Dateiname (klein) -> Index in Files, sortiert
  Same: TStringList;                  // bereinigte Namen, um Sample-Ordner zu erkennen
  Artist, Title: string;
  AtEnd: Boolean;                     // Spurwort am Ende des Dateinamens
  NMaster: Integer;                   // Master-Kandidaten im Ordner
  Dup: Boolean;                       // zwei Dateien mit gleichem Namen bis auf die Nummer
begin
  Result := 0;
  if (Folder = '') or not DirectoryExistsUTF8(Folder) then Exit;
  Root := IncludeTrailingPathDelimiter(Folder);
  Names := TStringList.Create;
  Paths := TStringList.Create;
  Dirs := TStringList.Create;
  Files := TStringList.Create;
  Norms := TStringList.Create;
  Masters := TStringList.Create;
  Seen2 := TStringList.Create;
  Seen2.Sorted := True;
  Same := TStringList.Create;
  Same.Sorted := True;
  try
    ListAudio(Root, True, Names, Paths);
    { nach Ordner gruppieren (Objects = Index in Names) }
    Dirs.Sorted := True;
    Dirs.Duplicates := dupAccept;
    for i := 0 to Names.Count - 1 do
      Dirs.AddObject(ExtractFilePath(Names[i]), TObject(PtrInt(i)));

    d := 0;
    while d < Dirs.Count do
    begin
      Dir := Dirs[d];
      { alle Dateien dieses Ordners sammeln; gleicher Name in mehreren
        Formaten: nur das beste Format behalten }
      Files.Clear;
      Norms.Clear;
      Seen2.Clear;
      while (d < Dirs.Count) and (Dirs[d] = Dir) do
      begin
        i := PtrInt(Dirs.Objects[d]);
        Key := UTF8LowerCase(ExtractFileNameOnly(Names[i]));
        j := Seen2.IndexOf(Key);                       // sortiert: schnell auch bei vielen Dateien
        if j < 0 then
        begin
          Seen2.AddObject(Key, TObject(PtrInt(Files.Add(Paths[i]))));
          Norms.Add(Key);
        end
        else
        begin
          j := PtrInt(Seen2.Objects[j]);
          if ExtRank(Paths[i]) < ExtRank(Files[j]) then Files[j] := Paths[i];
        end;
        Inc(d);
      end;

      { Ordnername (beim gezogenen Ordner selbst: dessen Name) }
      if Dir = '' then
        DirName := ExtractFileName(ExcludeTrailingPathDelimiter(Folder))
      else
        DirName := ExtractFileName(ExcludeTrailingPathDelimiter(Dir));
      if DirName = '' then Continue;                   // Laufwerkswurzel (D:\) ist kein Song
      NormDir := DawNormalize(DirName);
      for i := 0 to Norms.Count - 1 do
        Norms[i] := DawNormalize(ExtractFileNameOnly(Files[i]));
      Prefix := CommonPrefix(Norms);
      { Ist der gemeinsame Anfang selbst ein Spurname ("drums" neben
        "drums 2", "bass" neben "bass guitar"), ist er kein Projektname.
        "Synth Wave" oder "Bass Music" bleiben Projektnamen. }
      if Prefix <> '' then
      begin
        r := Cfg.ClassifyEx(Prefix, '', '', AtEnd);
        if (r <> DAW_UNKNOWN) and (r <> 0) and AtEnd then Prefix := '';
      end;

      { jede Datei zuordnen }
      SetLength(Roles, Files.Count);
      Known := 0; Unknown := 0; Distinct := 0;
      for r := 1 to ROLE_COUNT - 1 do Seen[r] := False;
      NMaster := 0;
      Dup := False;
      Same.Clear;
      for i := 0 to Files.Count - 1 do
      begin
        Roles[i] := Cfg.ClassifyEx(ExtractFileNameOnly(Files[i]), Prefix, NormDir, AtEnd);
        { gleicher Name bis auf eine Nummer ("Kick 1", "Kick 2") }
        Key := DawStripTail(Norms[i]);
        if Same.IndexOf(Key) >= 0 then Dup := True else Same.Add(Key);
        if Roles[i] = 0 then
        begin
          Inc(NMaster);
          if NMaster > 1 then Inc(Unknown);            // zweiter Master: unklar
        end
        else if (Roles[i] >= 1) and not AtEnd then
          Inc(Unknown)                                   // "Bass Lover": zählt nicht als Spurname
        else if Roles[i] >= 1 then
        begin
          Inc(Known);
          if not Seen[Roles[i]] then begin Seen[Roles[i]] := True; Inc(Distinct); end;
        end
        else if Roles[i] = DAW_UNKNOWN then
          Inc(Unknown);
      end;
      { Song nur mit mindestens zwei verschiedenen Stems und nicht mehr
        unbekannten als bekannten Dateien }
      if (Distinct < 2) or (Unknown > Known) then Continue;
      { Ordner ohne "Künstler - Titel" und ohne Master: strenger, sonst
        wäre ein Sample-Ordner (Kick 1, Kick 2, Bass 1, Pad 1) ein Song }
      SplitArtistTitle(DirName, Artist, Title);
      if (Artist = '') and (NMaster = 0) and ((Distinct < 3) or Dup) then Continue;

      S := TPackSong.Create;
      S.Name := DirName;
      if Dir = '' then
        S.SubDir := ''
      else
        S.SubDir := ExtractFilePath(ExcludeTrailingPathDelimiter(Dir));
      S.Artist := Artist;
      S.Title := Title;
      Masters.Clear;
      { Dateien alphabetisch, damit die Reihenfolge immer gleich ist }
      for i := 0 to Files.Count - 1 do
        Files.Objects[i] := TObject(PtrInt(Roles[i]));
      Files.Sort;
      for i := 0 to Files.Count - 1 do
      begin
        r := PtrInt(Files.Objects[i]);
        if (r = DAW_UNKNOWN) and Cfg.UnknownToOther then r := 3;
        if r = 0 then
          Masters.Add(Files[i])
        else if r >= 1 then
          S.AddRoleFile(r, Files[i])
        else if Log <> nil then
          Log.Add(Format('  %s: %s wird nicht verwendet', [DirName, ExtractFileName(Files[i])]));
      end;
      { Master: genau eine Datei. Mehrere Kandidaten -> die, die wie der
        Ordner heisst, sonst die erste; die übrigen nicht verwenden }
      if Masters.Count > 0 then
      begin
        j := 0;
        for i := 0 to Masters.Count - 1 do
          if DawNormalize(ExtractFileNameOnly(Masters[i])) = NormDir then begin j := i; Break; end;
        S.Files[0] := Masters[j];
        if Log <> nil then
          for i := 0 to Masters.Count - 1 do
            if i <> j then
              Log.Add(Format('  %s: zweiter Master %s wird nicht verwendet',
                [DirName, ExtractFileName(Masters[i])]));
      end;
      { Zuordnung als Text: "Other = Guitar + Piano + Other" }
      Txt := '';
      for r := 1 to ROLE_COUNT - 1 do
        if S.RoleFileCount(r) > 1 then
        begin
          if Txt <> '' then Txt := Txt + '; ';
          Txt := Txt + ROLE_NAMES[r] + ' = ' + ExtractFileNameOnly(S.Files[r]);
          for i := 0 to S.More[r].Count - 1 do
            Txt := Txt + ' + ' + ExtractFileNameOnly(S.More[r][i]);
        end;
      S.Info := Txt;
      if Log <> nil then
      begin
        Txt := '';
        for r := 0 to ROLE_COUNT - 1 do
        begin
          Txt := Txt + ' | ' + ROLE_NAMES[r] + ': ';
          if S.Files[r] = '' then
            Txt := Txt + '-'
          else
          begin
            Txt := Txt + ExtractFileName(S.Files[r]);
            if S.More[r] <> nil then
              for i := 0 to S.More[r].Count - 1 do
                Txt := Txt + ' + ' + ExtractFileName(S.More[r][i]);
          end;
        end;
        Log.Add('  ' + DirName + Txt);
      end;
      Songs.Add(S);
      Inc(Result);
    end;
  finally
    Names.Free;
    Paths.Free;
    Dirs.Free;
    Files.Free;
    Norms.Free;
    Masters.Free;
    Seen2.Free;
    Same.Free;
  end;
end;

function WriteDawTemplate(const FileName: string): Boolean;
var L: TStringList;
begin
  Result := FileExistsUTF8(FileName);
  if Result then Exit;
  L := TStringList.Create;
  try
    L.Add('; Elospeed StemPacker - Spurnamen für den DAW-Export');
    L.Add('; Track names for DAW exports (Bitwig, Ableton, FL Studio, Logic ...)');
    L.Add(';');
    L.Add('; DE: Hier eigene Spurnamen ergänzen, durch Komma getrennt. Sie kommen zu den');
    L.Add(';     eingebauten Wörtern dazu (drums, kick, bass, guitar, piano, vocals ...).');
    L.Add(';     Ein Wort, das hier steht, gilt nur noch für diesen Stem.');
    L.Add(';     Danach den Ordner neu in den StemPacker ziehen.');
    L.Add('; EN: Add your own track names here, separated by commas. They are added to the');
    L.Add(';     built-in words. A word listed here only counts for this stem.');
    L.Add(';     Then drop the folder onto StemPacker again.');
    L.Add(';');
    L.Add('; Beispiel / example:   [Vocals]  Woerter=Gesang, Chor, Lead Singer');
    L.Add('');
    L.Add('[Drums]');
    L.Add('Woerter=');
    L.Add('');
    L.Add('[Bass]');
    L.Add('Woerter=');
    L.Add('');
    L.Add('[Other]');
    L.Add('Woerter=');
    L.Add('');
    L.Add('[Vocals]');
    L.Add('Woerter=');
    L.Add('');
    L.Add('; Master-Datei (sonst wird der Master aus allen Spuren gemischt)');
    L.Add('[Master]');
    L.Add('Woerter=');
    L.Add('');
    L.Add('; Spuren, die nicht in die Stem-Datei sollen (z. B. Klick)');
    L.Add('[Ignorieren]');
    L.Add('Woerter=');
    L.Add('');
    L.Add('[Einstellungen]');
    L.Add('; Unbekannte Spurnamen: Other (zu Other mischen) oder Ignorieren');
    L.Add('Unbekannt=Other');
    try
      L.SaveToFile(FileName);
      Result := True;
    except
      Result := False;
    end;
  finally
    L.Free;
  end;
end;

end.
