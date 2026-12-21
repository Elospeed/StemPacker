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
       (oder " – ", " — ") in Künstler und Titel geteilt (für die Tags),
       ein "(Stems)" am Ende gehört nicht zum Titel.
    7. Sonderfälle, damit nichts Falsches gepackt wird:
       - Instrumental, Acapella, Karaoke sind Summen mehrerer Stems: sie
         werden neben Einzelspuren nicht verwendet (DAW_SUM).
       - Remix, Radio Edit, Extended ... sind andere Fassungen: ein Ordner
         mit solchen Dateien ist ein Promo-Ordner, kein Song (DAW_VERSION).
       - Klick, Count In, Guide ... werden überall im Namen erkannt und
         nie verwendet (DAW_IGNORE).
       - Links/rechts geteilte Spuren ("Kick L" + "Kick R") ergäben Mono:
         der Ordner wird übersprungen und im Protokoll genannt.
       - Ordner ohne "Künstler - Titel" und ohne Master brauchen alle vier
         Stems (sonst wäre ein Sample-Ordner ein Song).
       - Der gemeinsame Anfang aller Dateien ist nur dann kein Projektname,
         wenn er selbst genau ein Spurname ist ("Drums" neben "Drums 2");
         "Deep Bass" bleibt Projektname und die Datei "Deep Bass" Master.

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
    0.5  (21.12.2026)  Erste Version; nach zweiter Prüfung: Summen,
                       Fassungen, Ignorieren überall, L/R-Paare, deutsche
                       Spurnamen, schwache Synth/FX-Wörter, Trennzeichen
                       NBSP und U+2010..U+201F
  ============================================================================ }
unit packdaw;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, IniFiles, LazFileUtils, LazUTF8, packmatch;

const
  DAW_IGNORE  = -1;        // Datei wird nicht verwendet (Klick, Metronom ...)
  DAW_UNKNOWN = -2;        // kein Wort erkannt
  DAW_SUM     = -3;        // Summe mehrerer Stems (Instrumental, Acapella, Karaoke)
  DAW_VERSION = -4;        // andere Fassung des Songs (Remix, Edit, Radio, Dub ...)
  DAW_INI     = 'StemPacker-DAW.ini';

  { Wortlisten für TDawConfig.Has (nur eingebaut, nicht einstellbar) }
  DW_BOUNCE   = 0;         // ganzer Song: Premaster, Bounce, Snippet, Demo ...
  DW_DRUMPART = 1;         // einzelnes Schlagzeugteil: Kick, Snare, Hats ...
  DW_BUS      = 2;         // Gruppen-/Bus-Spur: Bus, Group ...
  DW_FOLDER   = 3;         // Ordner, der kein Song ist: Kit, Pack, Samples, Album ...
  DW_GENERIC  = 4;         // Unterordner ohne eigenen Namen: Stems, Export, Audio ...

type
  { Wortlisten: Rolle 0 = Master, 1..4 = Drums, Bass, Other, Vocals;
    dazu die Liste der Wörter, die ignoriert werden }
  TDawConfig = class
  private
    FWords  : array[0..ROLE_COUNT - 1] of TStringList;  // pro Rolle, Wörter normalisiert
    FIgnore : TStringList;                             // ignorierte Wörter
    FSum    : TStringList;                             // Summen-Wörter (Instrumental ...)
    FVersion: TStringList;                             // Fassungs-Wörter (Remix, Edit ...)
    FCopy   : TStringList;                             // Kopie-Wörter (Copy, Kopie ...)
    FExtra  : array[DW_BOUNCE..DW_GENERIC] of TStringList;  // Listen für Has
    procedure AddWords(List: TStringList; const CSV: string; UserWords: Boolean);
    procedure RemoveEverywhere(const W: string; Keep: TStringList);
  public
    UnknownToOther: Boolean;                           // unbekannte Namen -> Other (sonst ignorieren)
    constructor Create;                                // mit eingebauten Wortlisten
    destructor Destroy; override;
    { Ergänzungen aus StemPacker-DAW.ini laden (fehlt sie: nichts tun) }
    procedure LoadFromFile(const FileName: string);
    { Datei einem Stem zuordnen: 0..4, DAW_IGNORE, DAW_SUM, DAW_VERSION
      oder DAW_UNKNOWN.
      Prefix = gemeinsamer Anfang (normalisiert) aller Dateien im Ordner,
      Folder = normalisierter Ordnername. }
    function Classify(const BaseName, Prefix, Folder: string): Integer;
    { Wie Classify; AtEnd = das Wort steht am Ende des Namens ("Drums",
      "01 Kick 2") und nicht mitten drin ("Drum Solo", "Bass Lover").
      Nur solche Treffer machen einen Ordner zum Song-Ordner. }
    function ClassifyEx(const BaseName, Prefix, Folder: string; out AtEnd: Boolean): Integer;
    { Ist der (normalisierte) Text genau ein Spurname aus einer Liste,
      höchstens mit Nummern/Zusätzen am Ende? "drums", "bass guitar 2" ja,
      "deep bass" nein. }
    function IsTrackName(const N: string): Boolean;
    { Kommt ein Wort der eingebauten Liste Kind (DW_...) im normalisierten
      Text N vor? }
    function Has(const N: string; Kind: Integer): Boolean;
    { Ist der normalisierte Text N genau ein Eintrag der Liste Kind? }
    function IsExactly(const N: string; Kind: Integer): Boolean;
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
    'drum loop, drum bus, drum buss, drum machine, drummachine, ' +
    'schlagzeug, trommel, trommeln, becken, perkussion, bassdrum, ' +
    'kickdrum, snaredrum, kick sub';
  DEF_BASS =
    'bass, basses, bassline, bass line, sub, subs, sub bass, subbass, 808, ' +
    '808s, bass guitar, electric bass, upright bass, double bass, synth bass, ' +
    'reese, bass bus, bass buss, kontrabass, e bass';
  DEF_OTHER =
    'other, others, instruments, instrument, music, melody, ' +
    'melodies, guitar, guitars, gtr, acoustic, electric guitar, ' +
    'acoustic guitar, piano, pianos, keys, keyboard, keyboards, rhodes, ' +
    'organ, ~synth, ~synths, synthesizer, polysynth, lead, leads, pad, pads, ' +
    'arp, arps, chord, chords, strings, string, brass, horn, horns, ' +
    'woodwind, woodwinds, winds, ~fx, ~sfx, ~effects, atmo, atmos, ' +
    'ambience, pluck, plucks, bell, bells, mallets, harmonics, gitarre, ' +
    'gitarren, klavier, flügel, orgel, streicher, bläser, blaeser, ' +
    'tasten, ~returns, ~return, ~reverb, ~delay, ~sends';
  DEF_VOCALS =
    'vocals, vocal, vox, voice, voices, lead vocal, lead vocals, lead vox, ' +
    'backing vocal, backing vocals, backing vox, backings, bv, bvs, bgv, ' +
    'choir, choirs, adlib, adlibs, ad lib, ad libs, harmony, harmonies, ' +
    'rap, chant, chants, spoken, singing, singer, vocal bus, vocals bus, ' +
    'gesang, stimme, stimmen, chor, hauptgesang, chorgesang';
  DEF_MASTER =
    'master, mix, mixdown, full mix, stereo mix, main, main mix, stereo, ' +
    'full, project master, master track, mastered, original, song, ' +
    'master bus, 2 bus, 2bus';
  DEF_IGNORE =
    'click, clicktrack, click track, metronome, count in, countin, guide, ' +
    'guide track, reference, ref, cue, cues, timecode, smpte';
  { Summen mehrerer Stems: nicht verwenden, wenn es Einzelspuren gibt
    (sonst wären Drums/Bass/Other doppelt) }
  DEF_SUM =
    'instrumental, instrumentals, acapella, acapellas, ' +
    'a cappella, acappella, a capella, karaoke, backing track, ' +
    'minus one, playback';
  { Andere Fassungen des Songs: ein Ordner mit solchen Dateien ist ein
    Promo- oder Album-Ordner, kein Stem-Export }
  DEF_VERSION =
    'remix, remixes, edit, edits, version, extended, radio, dub, clean, ' +
    'dirty, explicit, club mix, original mix, extended mix, radio edit, ' +
    'vip, bootleg, rework, remaster, remastered, mashup';
  { Kopien einer Datei (Explorer "Drums - Kopie", "Bass Copy"): Ordner
    nicht packen, sonst wäre die Spur doppelt so laut }
  DEF_COPY = 'copy, kopie, duplicate, duplikat';
  { Datei mit dem ganzen Song (kein Stem): wird Master-Kandidat }
  DEF_BOUNCE =
    'premaster, pre master, bounce, bounced, preview, snippet, demo, ' +
    'final mix, rough mix, full song, song mix, stereo bounce';
  DEF_DRUMPART =
    'kick, kicks, bd, bass drum, bassdrum, kickdrum, snare, snares, sd, ' +
    'snaredrum, clap, claps, rim, rimshot, hihat, hihats, hi hat, hi hats, ' +
    'hh, hat, hats, ride, crash, cymbal, cymbals, overhead, overheads, oh, ' +
    'tom, toms';
  DEF_BUS = 'bus, buss, group, grp, sum, submix';
  DEF_FOLDER =
    'kit, drum kit, drumkit, pack, sample pack, samples, sample, album, ' +
    'ep, vol, volume, collection, loops, one shots, oneshots, oneshot, ' +
    'construction kit, presets, preset';
  DEF_GENERIC =
    'stems, stem, export, exports, exported, bounce, bounces, audio, wav, ' +
    'mixdown, mixdowns, render, renders, rendered, tracks, multitracks, ' +
    'multitrack';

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
  { Geschütztes Leerzeichen (C2 A0), Striche und Anführungszeichen
    U+2010..U+201F (E2 80 90..9F) sind Trenner, keine Buchstaben }
  L := StringReplace(L, #$C2#$A0, ' ', [rfReplaceAll]);
  for i := $90 to $9F do
    L := StringReplace(L, #$E2#$80 + Chr(i), ' ', [rfReplaceAll]);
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
const
  { Zusätze am Ende des Ordnernamens, die nicht zum Titel gehören }
  STEM_TAILS: array[0..5] of string = ('(stems)', '[stems]', '- stems', '(stem)', '[stem]', '- stem');
var
  p, L, k: Integer;
  F: string;
begin
  { geschütztes Leerzeichen wie ein normales behandeln }
  F := Trim(StringReplace(FolderName, #$C2#$A0, ' ', [rfReplaceAll]));
  { "Titel (Stems)" -> "Titel" }
  for k := Low(STEM_TAILS) to High(STEM_TAILS) do
    if (Length(F) > Length(STEM_TAILS[k])) and
       (LowerCase(Copy(F, Length(F) - Length(STEM_TAILS[k]) + 1, MaxInt)) = STEM_TAILS[k]) then
    begin
      F := Trim(Copy(F, 1, Length(F) - Length(STEM_TAILS[k])));
      Break;
    end;
  Artist := '';
  Title := F;
  { zuerst " - ", sonst Gedankenstrich " – " (E2 80 93) oder " — " (E2 80 94) }
  p := Pos(' - ', F);
  L := 3;
  if p = 0 then
  begin
    p := Pos(' ' + #$E2#$80#$93 + ' ', F);
    L := 5;
  end;
  if p = 0 then
    p := Pos(' ' + #$E2#$80#$94 + ' ', F);
  if p > 1 then
  begin
    Artist := Trim(Copy(F, 1, p - 1));
    Title := Trim(Copy(F, p + L, MaxInt));
    if Title = '' then
    begin
      Title := F;
      Artist := '';
    end;
  end;
end;

{ Wörter eines normalisierten Texts in eine Liste }
procedure SplitWords(const S: string; L: TStringList);
begin
  L.Clear;
  L.StrictDelimiter := True;
  L.Delimiter := ' ';
  if S <> '' then L.DelimitedText := S;
end;

{ Kommt eine Wortgruppe der Liste (~ vorne wird übergangen) irgendwo in
  Toks vor? }
function HasPhrase(Toks, List: TStringList): Boolean;
var
  P: TStringList;
  i, s, k: Integer;
  E: string;
  Ok: Boolean;
begin
  Result := False;
  P := TStringList.Create;
  try
    for i := 0 to List.Count - 1 do
    begin
      E := List[i];
      if (E <> '') and (E[1] = '~') then Delete(E, 1, 1);
      SplitWords(E, P);
      if P.Count = 0 then Continue;
      for s := 0 to Toks.Count - P.Count do
      begin
        Ok := True;
        for k := 0 to P.Count - 1 do
          if Toks[s + k] <> P[k] then begin Ok := False; Break; end;
        if Ok then Exit(True);
      end;
    end;
  finally
    P.Free;
  end;
end;

{ Nummern und kurze Zusätze am Ende weglassen, ein Wort bleibt }
procedure StripTailWords(Toks: TStringList);
begin
  while (Toks.Count > 1) and (IsNumber(Toks[Toks.Count - 1]) or
        (Pos(' ' + Toks[Toks.Count - 1] + ' ', TAIL_WORDS) > 0)) do
    Toks.Delete(Toks.Count - 1);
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
  FSum := TStringList.Create;
  FVersion := TStringList.Create;
  FCopy := TStringList.Create;
  for r := DW_BOUNCE to DW_GENERIC do FExtra[r] := TStringList.Create;
  UnknownToOther := True;
  AddWords(FWords[0], DEF_MASTER, False);
  AddWords(FWords[1], DEF_DRUMS, False);
  AddWords(FWords[2], DEF_BASS, False);
  AddWords(FWords[3], DEF_OTHER, False);
  AddWords(FWords[4], DEF_VOCALS, False);
  AddWords(FIgnore, DEF_IGNORE, False);
  AddWords(FSum, DEF_SUM, False);
  AddWords(FVersion, DEF_VERSION, False);
  AddWords(FCopy, DEF_COPY, False);
  AddWords(FExtra[DW_BOUNCE], DEF_BOUNCE, False);
  AddWords(FExtra[DW_DRUMPART], DEF_DRUMPART, False);
  AddWords(FExtra[DW_BUS], DEF_BUS, False);
  AddWords(FExtra[DW_FOLDER], DEF_FOLDER, False);
  AddWords(FExtra[DW_GENERIC], DEF_GENERIC, False);
end;

destructor TDawConfig.Destroy;
var r: Integer;
begin
  for r := 0 to ROLE_COUNT - 1 do FWords[r].Free;
  FIgnore.Free;
  FSum.Free;
  FVersion.Free;
  FCopy.Free;
  for r := DW_BOUNCE to DW_GENERIC do FExtra[r].Free;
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
  Drop(FSum);
  Drop(FVersion);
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
  Siehe Kopf der Unit, Schritt 2 und 3. Rückgabe: Rolle 0..4, DAW_IGNORE,
  DAW_SUM, DAW_VERSION oder DAW_UNKNOWN. }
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

  procedure Split(const S: string; L: TStringList);
  begin
    SplitWords(S, L);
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
    if Toks.Count = 0 then Exit(DAW_UNKNOWN);
    { Ignorier- und Summen-Wörter gelten überall im Namen und vor dem
      Weglassen der Zusätze ("Count In", "Guide Vocal", "Instrumental") }
    if HasPhrase(Toks, FIgnore) then Exit(DAW_IGNORE);
    if HasPhrase(Toks, FSum) then Exit(DAW_SUM);
    if HasPhrase(Toks, FCopy) then Exit(DAW_VERSION); // Kopie einer Spur
    { Spurnummern und kurze Zusätze am Ende weg ("Kick 2", "Drums#01",
      "Snare Top", "OH L"), ein Wort bleibt }
    StripTailWords(Toks);

    BestEnd := -1; BestLen := 0; BestRole := DAW_UNKNOWN;
    WEnd := -1; WLen := 0; WRole := DAW_UNKNOWN;
    for r := 0 to ROLE_COUNT - 1 do
      for i := 0 to FWords[r].Count - 1 do
        Try1(FWords[r][i], r);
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
    { unbekannt, aber "Remix", "Radio Edit" ...: andere Fassung }
    if (Result = DAW_UNKNOWN) and HasPhrase(Toks, FVersion) then
      Result := DAW_VERSION;
  finally
    Toks.Free;
    PToks.Free;
  end;
end;

function TDawConfig.IsTrackName(const N: string): Boolean;
var
  Toks: TStringList;
  T: string;
  r: Integer;

  function InList(L: TStringList): Boolean;
  begin
    Result := (L.IndexOf(T) >= 0) or (L.IndexOf('~' + T) >= 0);
  end;

begin
  Result := False;
  Toks := TStringList.Create;
  try
    SplitWords(N, Toks);
    StripTailWords(Toks);
    Toks.Delimiter := ' ';
    T := Trim(StringReplace(Toks.DelimitedText, '"', '', [rfReplaceAll]));
    if T = '' then Exit;
    for r := 1 to ROLE_COUNT - 1 do
      if InList(FWords[r]) then Exit(True);
    Result := InList(FIgnore) or InList(FSum);
  finally
    Toks.Free;
  end;
end;

function TDawConfig.Has(const N: string; Kind: Integer): Boolean;
var Toks: TStringList;
begin
  Toks := TStringList.Create;
  try
    SplitWords(N, Toks);
    Result := HasPhrase(Toks, FExtra[Kind]);
  finally
    Toks.Free;
  end;
end;

function TDawConfig.IsExactly(const N: string; Kind: Integer): Boolean;
begin
  Result := (N <> '') and (FExtra[Kind].IndexOf(N) >= 0);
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
  Version: Boolean;                   // eine Datei ist eine andere Fassung (Remix ...)
  Pair: string;                       // Name einer links/rechts geteilten Spur
  SortedNorms: TStringList;           // Norms sortiert, für schnelles Suchen
  NormTitle, Why: string;             // Titel normalisiert / Grund fürs Überspringen
  DupGroups: Integer;                 // Anzahl Namen, die mehrfach mit Nummer vorkommen
  HasBus: array[1..ROLE_COUNT - 1] of Boolean;   // Rolle hat eine Gruppen-/Bus-Spur
  RoleFiles: array[1..ROLE_COUNT - 1] of Integer; // Dateien pro Rolle
  DrumWhole, DrumPart: Boolean;       // "Drums" und einzelne Teile ("Kick") zugleich

  { Gibt es zu einer Datei "x l"/"x left"/"x dry" die Gegenseite
    "x r"/"x right"/"x wet"? Ergebnis: der Name ohne Seite, sonst '' }
  function LeftRightPair: string;
  const
    SIDES: array[0..2, 0..1] of string = ((' l', ' r'), (' left', ' right'), (' dry', ' wet'));
  var
    a, b: Integer;
    N, Base: string;
  begin
    Result := '';
    SortedNorms.Clear;
    SortedNorms.AddStrings(Norms);                     // sortiert: IndexOf ist schnell
    for a := 0 to Norms.Count - 1 do
    begin
      N := Norms[a];
      for b := 0 to High(SIDES) do
        if (Length(N) > Length(SIDES[b, 0])) and
           (Copy(N, Length(N) - Length(SIDES[b, 0]) + 1, MaxInt) = SIDES[b, 0]) then
        begin
          Base := Copy(N, 1, Length(N) - Length(SIDES[b, 0]));
          if SortedNorms.IndexOf(Base + SIDES[b, 1]) >= 0 then Exit(Base);
        end;
    end;
  end;

  { Endet der Dateiname auf eine Kopie-Nummer wie "Drums (1)"? }
  function CopyNumber(const BaseName: string): Boolean;
  var
    k: Integer;
    T: string;
  begin
    Result := False;
    T := Trim(BaseName);
    if (Length(T) < 4) or (T[Length(T)] <> ')') then Exit;
    k := Length(T) - 1;
    while (k > 0) and (T[k] in ['0'..'9']) do Dec(k);
    Result := (k < Length(T) - 1) and (k > 1) and (T[k] = '(') and (T[k - 1] = ' ');
  end;

  { Enthält der normalisierte Name N die Wortfolge W (ganze Wörter)? }
  function ContainsWords(const N, W: string): Boolean;
  begin
    Result := (W <> '') and (Pos(' ' + W + ' ', ' ' + N + ' ') > 0);
  end;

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
  Seen2.CaseSensitive := True;                         // Schlüssel sind schon klein
  Seen2.UseLocale := False;
  Seen2.Sorted := True;
  Same := TStringList.Create;
  Same.CaseSensitive := True;
  Same.UseLocale := False;
  Same.Sorted := True;
  SortedNorms := TStringList.Create;
  SortedNorms.CaseSensitive := True;
  SortedNorms.UseLocale := False;
  SortedNorms.Sorted := True;
  SortedNorms.Duplicates := dupAccept;
  try
    ListAudio(Root, True, Names, Paths);
    { nach Ordner gruppieren (Objects = Index in Names) }
    Dirs.CaseSensitive := True;                        // Pfade genau so, wie gelistet
    Dirs.UseLocale := False;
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
      { Unterordner ohne eigenen Namen ("Künstler - Titel\Stems"): Name,
        Künstler und Titel kommen vom Ordner darüber }
      if Cfg.IsExactly(DawStripTail(NormDir), DW_GENERIC) then
      begin
        if Dir = '' then
          Txt := ExtractFileName(ExtractFileDir(ExcludeTrailingPathDelimiter(Folder)))
        else
          Txt := ExtractFileName(ExtractFileDir(ExcludeTrailingPathDelimiter(Root + Dir)));
        if Txt <> '' then DirName := Txt;
      end;
      { Sample-, Kit- und Album-Ordner sind keine Songs }
      if Cfg.Has(DawNormalize(DirName), DW_FOLDER) then
      begin
        if Log <> nil then
          Log.Add(Format('  %s: Ordnername klingt nach Samples/Album, wird übersprungen', [DirName]));
        Continue;
      end;
      for i := 0 to Norms.Count - 1 do
        Norms[i] := DawNormalize(ExtractFileNameOnly(Files[i]));
      { links/rechts geteilte Mono-Spuren ("Kick L", "Kick R") würden zu
        Mono zusammengemischt: solche Ordner nicht automatisch packen }
      Pair := LeftRightPair;
      if Pair <> '' then
      begin
        if Log <> nil then
          Log.Add(Format('  %s: Spur „%s“ ist geteilt (links/rechts oder dry/wet), Ordner wird übersprungen',
            [DirName, Pair]));
        Continue;
      end;
      { Kopie einer Datei ("Drums (1)" vom Herunterladen) wäre doppelt laut }
      Why := '';
      for i := 0 to Files.Count - 1 do
        if CopyNumber(ExtractFileNameOnly(Files[i])) then
          Why := ExtractFileName(Files[i]);
      if Why <> '' then
      begin
        if Log <> nil then
          Log.Add(Format('  %s: %s sieht nach einer Kopie aus, Ordner wird übersprungen', [DirName, Why]));
        Continue;
      end;
      SplitArtistTitle(DirName, Artist, Title);
      if IsNumber(DawNormalize(Artist)) then Artist := ''; // "01 - Intro": keine Künstlerangabe
      NormTitle := DawNormalize(Title);
      if Length(NormTitle) < 3 then NormTitle := '';   // "A - B": zu kurz zum Vergleichen
      Prefix := CommonPrefix(Norms);
      { Ist der gemeinsame Anfang selbst ein Spurname ("drums" neben
        "drums 2", "bass" neben "bass guitar"), ist er kein Projektname.
        "Deep Bass" oder "Synth Wave" bleiben Projektnamen. }
      if (Prefix <> '') and Cfg.IsTrackName(Prefix) then Prefix := '';

      { jede Datei zuordnen }
      SetLength(Roles, Files.Count);
      Known := 0; Unknown := 0; Distinct := 0;
      for r := 1 to ROLE_COUNT - 1 do Seen[r] := False;
      NMaster := 0;
      Dup := False;
      DupGroups := 0;
      Version := False;
      Same.Clear;
      for r := 1 to ROLE_COUNT - 1 do begin HasBus[r] := False; RoleFiles[r] := 0; end;
      DrumWhole := False; DrumPart := False;
      for i := 0 to Files.Count - 1 do
      begin
        Roles[i] := Cfg.ClassifyEx(ExtractFileNameOnly(Files[i]), Prefix, NormDir, AtEnd);
        { Unbekannte Datei mit dem Songtitel ("Titel v2", "Titel (Final)")
          oder "Premaster", "Bounce": ganzer Song, nie zu Other mischen,
          sondern Master-Kandidat }
        if (Roles[i] = DAW_UNKNOWN) and
           (ContainsWords(Norms[i], NormTitle) or Cfg.Has(Norms[i], DW_BOUNCE)) then
          Roles[i] := 0;
        { gleicher Name bis auf eine Nummer ("Kick 1", "Kick 2") }
        Key := DawStripTail(Norms[i]);
        j := Same.IndexOf(Key);
        if j >= 0 then
        begin
          Dup := True;
          if Same.Objects[j] = nil then
          begin
            Inc(DupGroups);
            Same.Objects[j] := TObject(PtrInt(1));     // Gruppe nur einmal zählen
          end;
        end
        else
          Same.Add(Key);
        { Gruppen-/Bus-Spuren und Schlagzeug als Ganzes neben Einzelteilen }
        if (Roles[i] >= 1) and (Roles[i] < ROLE_COUNT) then
        begin
          Inc(RoleFiles[Roles[i]]);
          if Cfg.Has(Norms[i], DW_BUS) then HasBus[Roles[i]] := True;
          if Roles[i] = 1 then
          begin
            if Cfg.Has(Norms[i], DW_DRUMPART) then
              DrumPart := True
            else if (Key = 'drums') or (Key = 'drum') or (Key = 'drumkit') or
                    (Key = 'drum kit') or (Key = 'kit') then
              DrumWhole := True;
          end;
        end;
        if Roles[i] = DAW_VERSION then
          Version := True
        else if Roles[i] = 0 then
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
      { Song nur mit mindestens zwei verschiedenen Stems, nicht mehr
        unbekannten als bekannten Dateien und ohne andere Fassungen
        (Promo-Ordner mit Remix, Radio Edit ...) }
      if (Distinct < 2) or (Unknown > Known) or Version then Continue;
      { Gruppenspur ("Drum Bus") oder "Drums" neben den Einzelteilen
        ("Kick", "Snare"): das Schlagzeug wäre doppelt drin }
      Why := '';
      for r := 1 to ROLE_COUNT - 1 do
        if HasBus[r] and (RoleFiles[r] > 1) then Why := ROLE_NAMES[r];
      if DrumWhole and DrumPart then Why := ROLE_NAMES[1];
      if Why <> '' then
      begin
        if Log <> nil then
          Log.Add(Format('  %s: %s als Gruppe und als Einzelspuren, Ordner wird übersprungen',
            [DirName, Why]));
        Continue;
      end;
      { Ordner ohne "Künstler - Titel" und ohne Master: streng, alle vier
        Stems nötig. Mit "Künstler - Titel" ohne Master: mindestens drei.
        Mehrere nummerierte Gruppen (Kick 1, Kick 2, Snare 1, Snare 2)
        sehen nach Samples aus. Sonst wäre ein Sample-Ordner ein Song. }
      if (NMaster = 0) and (((Artist = '') and ((Distinct < 4) or Dup)) or
                            ((Artist <> '') and (Distinct < 3))) then Continue;
      if DupGroups >= 2 then Continue;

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
    SortedNorms.Free;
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
