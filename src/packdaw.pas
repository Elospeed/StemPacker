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
       Wörter mit ~ davor sind "schwach": sie gelten nur, wenn kein
       anderes Wort passt ("Vocal FX" -> Vocals, "FX" -> Other).
       STRENG: jedes Wort muss erklärt sein. "Bass Lover", "Bass v2" oder
       "Drums of War" sind unbekannt. Namen nur aus Master-Wörtern
       ("Master v2", "Stereo Out", "Mix") oder mit dem Songtitel sind
       Master-Kandidaten.
    4. Ein Ordner gilt nur als Song, wenn alles eindeutig ist: keine
       unbekannte Datei (einstellbar), mindestens drei Stems, keine
       doppelte oder geteilte Spur, keine Sammelspur neben Einzelspuren
       (Liste der Gründe bei FindDawSongs). Lieber nicht erkennen als
       falsch mischen; der Grund steht im Log.
    5. Gleicher Name in mehreren Formaten (Drums.wav + Drums.mp3): nur eine
       Datei zählt (verlustfrei vor verlustbehaftet), sonst wäre der Stem
       doppelt so laut.
    6. Songname = Ordnername; "Künstler - Titel" wird beim ersten " - "
       (oder " – ", " — ") in Künstler und Titel geteilt (für die Tags),
       ein "(Stems)" am Ende gehört weder zum Titel noch zum Dateinamen.
       Ergeben zwei Ordner denselben Songnamen, wird keiner gepackt.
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
       - Gleichbedeutende Namen sind dieselbe Spur ("Vocals" + "Vox",
         "Beat" + "Drums", "BV 1" + "BV 01"): Ordner wird übersprungen.
         Zwei Sammelspuren einer Rolle nur bei Drums + Percussion.
       - Ableton-Returns "A-Reverb", "B-Delay": Buchstabe vorne zählt nicht.
       - Zwei Spurarten in einem Namen ("Drums+Bass", "Piano Vocal") ->
         DAW_MIXED, Ordner wird übersprungen (auch mit Unbekannt=Other).
       - Kategorie neben eigenen Teilen in Other ("Keys" + "Rhodes",
         "FX" + "Riser") und "Bass" neben weiteren Bass-Spuren: doppelt.
       - Mehrdeutige Namen ("Lead", "Beat", "Music") sind unbekannt.
       - Mehrere Master-Kandidaten: nur eindeutig, wenn genau einer wie
         der Ordner heisst. "Track 5", "Bus 1" sind keine Master.
       - Projektname gleich einem Spurnamen ("Piano.wav" neben
         "Piano - Drums"): Ordner wird übersprungen.

  Einstellbar (für weitere DAWs)
    Die Datei StemPacker-DAW.ini (neben StemPacker.ini) ergänzt die
    eingebauten Wortlisten. Abschnitte [Drums] [Bass] [Other] [Vocals]
    [Master] [Ignorieren], je Schlüssel Woerter=wort1, wort2, zwei woerter.
    Ein Wort aus der Datei gewinnt gegen ein eingebautes Wort mit gleichem
    Text in einer anderen Liste. [Einstellungen] Unbekannt=Ueberspringen
    (Standard: Ordner nicht packen), Unbekannt=Other oder
    Unbekannt=Ignorieren. Fehlt die Datei, legt WriteDawTemplate eine leere
    Vorlage mit Erklärung an.

  Vorrang
    Findet die bisherige Erkennung (packdetect) Songs, liesse dabei aber
    Spuren liegen (Bitwig mit Projektnamen: "Song - Keys", "Song - Pads"
    neben "Song - Synth"), gewinnt die DAW-Erkennung, wenn sie alle
    Dateien der bisherigen Songs mitnimmt (DawVorrang). Nur Stems zählen
    als liegengelassen (ein bisheriger Song mit nur einer Master-Datei
    "Song - Keys" deckt Keys nicht ab). Heisst der bisherige Song nur wie
    der Titel ("Song" im Ordner "Artist - Song"), gilt der Name als gleich.
    Liegt neben "Other" noch eine weitere Spur in Other, bleibt es bei der
    bisherigen Erkennung (Other enthält die Spur vielleicht schon).

  Benutzung
    Cfg := TDawConfig.Create;  Cfg.LoadFromFile(...);
    if FindDawSongs(Ordner, Cfg, Songs, Log) > 0 then ...  // TPackSong-Liste

  Keine Oberfläche, darum auch ohne Windows testbar (tests/daw).

  Versionen:
    0.5  (21.12.2026)  Erste Version; nach zweiter Prüfung: Summen,
                       Fassungen, Ignorieren überall, L/R-Paare, deutsche
                       Spurnamen, schwache Synth/FX-Wörter, Trennzeichen
                       NBSP und U+2010..U+201F; nach dritter Prüfung
                       streng: jedes Wort erklärt, Doppel-, Sammel- und
                       Bus-Spuren, Unterordner, Kopien -> überspringen;
                       nach vierter Prüfung: gleichbedeutende Namen,
                       Lead-Gesang, Ableton-Returns, Sample-Ordner weiter
                       oben, gleiche Songnamen, vollbreite Satzzeichen;
                       nach fünfter Prüfung: zwei Spurarten in einem
                       Namen, Kategorien in Other, Master-Kandidaten,
                       Lead/Beat/Music mehrdeutig, NFD-Umlaute, Album-
                       Nummer vor "Künstler - Titel"; nach sechster
                       Prüfung: DawVorrang, Akzente falten, Unterordner
                       "Stems 24bit" u. ä., Sammelordner mit Projektnamen,
                       weitere Kategorien, zwei Master -> überspringen;
                       nach siebter Prüfung: Zahl nur bei manchen Dateien
                       nach dem Projektnamen -> überspringen, Projektname
                       "One"/"Studio" ist ein Songname, Vorrang zählt nur
                       Stems und kennt Titel-Namen; nach achter Prüfung:
                       zweites Projekt ("Name 2 - Spur", "Name 2_Spur",
                       gleiche Zahl mehrmals, Master mit Zahl) -> überspringen,
                       Spurnummern bleiben, "24bit"/"48k" bleiben allgemein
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
  DAW_MIXED   = -5;        // zwei Spurarten in einem Namen ("Drums+Bass", "Piano Vocal")
  DAW_INI     = 'StemPacker-DAW.ini';

  { Wortlisten für TDawConfig.Has (nur eingebaut, nicht einstellbar) }
  DW_BOUNCE   = 0;         // ganzer Song: Premaster, Bounce, Snippet, Demo ...
  DW_SAMPLES  = 1;         // Sample-Wörter, die auch im Titel nach " - " zählen
  DW_BUS      = 2;         // Gruppen-/Bus-Spur: Bus, Group ...
  DW_FOLDER   = 3;         // Ordner, der kein Song ist: Kit, Pack, Samples, Album ...
  DW_GENERIC  = 4;         // Unterordner ohne eigenen Namen: Stems, Export, Audio ...

type
  { Unbekannte Spurnamen: Ordner überspringen (Standard), zu Other mischen
    oder die Datei weglassen }
  TDawUnknown = (dumSkip, dumOther, dumIgnore);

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
    UnknownMode: TDawUnknown;                          // was mit unbekannten Namen passiert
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
    function ClassifyEx(const BaseName, Prefix, Folder: string; out Clean: string): Integer;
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
{ Hat die DAW-Erkennung Vorrang vor der bisherigen? Nur wenn die bisherige
  Spuren liegen liesse (z. B. Bitwig mit Projektnamen: "Song - Keys",
  "Song - Pads" neben "Song - Synth") und die DAW-Songs alle Dateien der
  bisherigen Songs enthalten (sonst ginge dort etwas verloren). }
function DawVorrang(OldSongs, DawSongs: TList): Boolean;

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
    'tamb, tambourine, conga, congas, bongo, bongos, breakbeat, ' +
    'drum loop, drum bus, drum buss, drum machine, drummachine, ' +
    'schlagzeug, trommel, trommeln, becken, perkussion, bassdrum, ' +
    'kickdrum, snaredrum, kick sub, open hat, closed hat, open hihat, ' +
    'closed hihat, open hh, closed hh, perc loop, perc loops, top loop, ' +
    'top loops, tops, sub kick, kick 808, 808 kick';
  DEF_BASS =
    'bass, basses, bassline, bass line, sub, subs, sub bass, subbass, 808, ' +
    '808s, bass guitar, electric bass, upright bass, double bass, synth bass, ' +
    'reese, bass bus, bass buss, kontrabass, e bass';
  DEF_OTHER =
    'other, others, melody, ' +
    'melodies, guitar, guitars, gtr, acoustic, electric guitar, ' +
    'acoustic guitar, rhythm guitar, lead guitar, clean guitar, ' +
    'piano, pianos, electric piano, e piano, epiano, wurlitzer, wurli, ' +
    'keys, keyboard, keyboards, rhodes, ' +
    'organ, ~synth, ~synths, synthesizer, polysynth, lead synth, synth lead, ' +
    'pad, pads, ' +
    'arp, arps, chord, chords, strings, string, brass, horn, horns, ' +
    'woodwind, woodwinds, winds, ~fx, ~sfx, ~effects, atmo, atmos, ' +
    'ambience, pluck, plucks, bell, bells, mallets, harmonics, gitarre, ' +
    'gitarren, klavier, flügel, orgel, streicher, bläser, blaeser, ' +
    'tasten, ~returns, ~return, ~reverb, ~delay, ~sends, riser, risers, ' +
    'impact, impacts, sweep, sweeps, ~noise, sax, saxophone, trumpet, ' +
    'trumpets, trombone, violin, violins, viola, cello, cellos, flute, ' +
    'flutes, clarinet, harp, accordion, marimba, vibraphone, xylophone, ' +
    'glockenspiel, ukulele, banjo, mandolin, sitar, geige, ' +
    'querflöte, trompete, posaune, saxofon';
  DEF_VOCALS =
    'vocals, vocal, vox, voice, voices, lead vocal, lead vocals, lead vox, ' +
    'vox lead, vocal lead, vocals lead, vox main, main vocal, main vocals, ' +
    'vocal main, main vox, vocal chop, vocal chops, vox chop, vox chops, ' +
    'backing vocal, backing vocals, backing vox, backings, bv, bvs, bgv, ' +
    'choir, choirs, adlib, adlibs, ad lib, ad libs, harmony, harmonies, ' +
    'rap, chant, chants, spoken, singing, singer, vocal bus, vocals bus, ' +
    'gesang, stimme, stimmen, chor, hauptgesang, chorgesang';
  DEF_MASTER =
    'master, mix, mixdown, full mix, stereo mix, main, main mix, stereo, ' +
    'full, project master, master track, mastered, original, song, ' +
    'master bus, 2 bus, 2bus, stereo out, main out, master out, ' +
    '2 track, 2 track mix, 2trk, 2 trk';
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
    'remix, remixes, edit, edits, version, extended, radio, dub, ' +
    'clean version, dirty version, explicit, club mix, original mix, ' +
    'extended mix, radio edit, preview, snippet, demo, rough mix, ' +
    'vip, bootleg, rework, remaster, remastered, mashup';
  { Kopien einer Datei (Explorer "Drums - Kopie", "Bass Copy"): Ordner
    nicht packen, sonst wäre die Spur doppelt so laut }
  DEF_COPY = 'copy, kopie, duplicate, duplikat';
  { Datei mit dem ganzen Song (kein Stem): wird Master-Kandidat }
  DEF_BOUNCE =
    'premaster, pre master, bounce, bounced, final mix, full song, ' +
    'song mix, stereo bounce';
 { Teil von DEF_FOLDER, der auch im Titel ("Producer - Construction 01")
    einen Sample-Ordner verrät; "Pack", "Kit", "Volume" dürfen im Titel stehen }
  DEF_SAMPLES =
    'sample pack, samples, loops, one shots, oneshots, oneshot, ' +
    'construction kit, construction, presets, preset, splice, loopmasters, ' +
    'song starter, songstarter, starter, starters, grooves, essentials';
  DEF_BUS = 'bus, buss, group, grp, sum, submix';
  DEF_FOLDER =
    'kit, drum kit, drumkit, pack, sample pack, samples, sample, album, ' +
    'ep, vol, volume, collection, loops, one shots, oneshots, oneshot, ' +
    'construction kit, presets, preset, splice, loopmasters, song starter, ' +
    'songstarter, grooves, construction, essentials, starter, starters, ' +
    'downloads, download, desktop, documents, dokumente';
  DEF_GENERIC =
    'stems, stem, export, exports, exported, bounce, bounces, audio, wav, ' +
    'mixdown, mixdowns, render, renders, rendered, tracks, multitracks, ' +
    'multitrack, mp3, flac, aiff, aif, wave, bounced, individual tracks, ' +
    'files, final, bitwig, ableton, logic, reaper, cubase, fl studio, ' +
    'studio one, pro tools';

  { Kurze Zusätze am Ende, die nicht zum Spurnamen gehören ("Kick In",
    "Snare Top", "OH L", "Bass DI", "Vox Dbl") - werden wie Nummern
    weggelassen }
  TAIL_WORDS = ' l r left right in out top bottom bot dbl double di amp mono ' +
               'st take tk print wet dry final ';

  { Wörter, aus denen ein Master-Name bestehen darf ("Master v2",
    "Stereo Out", "Full Mix 24bit", "Song - Main") }
  MASTER_TOKENS = ' master mastered mstr mix mixdown fullmix full main stereo ' +
                  'print final premaster bounce bounced original 2bus hq ';
  { Wörter, die nur neben einem Wort aus MASTER_TOKENS einen Master
    ergeben ("Mix Bus", "Full Track", "Stereo Out"); allein ("Track 5",
    "Bus 1", "Out 3") sind es gewöhnliche Spuren }
  MASTER_WEAK = ' track bus buss out output song pre limited unlimited version ';

  { Formate in Vorrangreihenfolge (gleiche Datei in mehreren Formaten) }
  EXT_ORDER = '.wav;.wave;.w64;.flac;.aif;.aiff;.wv;.m4a;.ogg;.opus;.mp3';

{ DawNormalize
  Klein schreiben, jedes Zeichen ausser Buchstabe/Ziffer wird Leerzeichen,
  mehrere Leerzeichen werden eins. Bytes ab 128 (Umlaute in UTF-8) gelten
  als Buchstaben.  "Lead_Vocal (Dbl).WAV" -> "lead vocal dbl wav" }
{ FoldAccents
  Kombinierende Zeichen U+0300..U+036F (CC 80 .. CD AF) weglassen und
  Latin-1-Buchstaben mit Akzent (C3 80..BF, nach UTF8LowerCase) durch den
  Grundbuchstaben ersetzen: "jóga" -> "joga", "ß" -> "ss", "æ" -> "ae". }
function FoldAccents(const S: string): string;
const
  { Ersatz für C3 A0 .. C3 BF (à .. ÿ), "-" = unverändert lassen }
  BASE: array[$A0..$BF] of string = (
    'a', 'a', 'a', 'a', 'a', 'a', 'ae', 'c', 'e', 'e', 'e', 'e', 'i', 'i', 'i', 'i',
    'd', 'n', 'o', 'o', 'o', 'o', 'o', '-', 'o', 'u', 'u', 'u', 'u', 'y', 'th', 'y');
var
  i: Integer;
  C: Byte;
begin
  Result := '';
  i := 1;
  while i <= Length(S) do
  begin
    C := Ord(S[i]);
    if (C = $CC) and (i < Length(S)) and (Ord(S[i + 1]) in [$80..$BF]) then
      Inc(i, 2)                                        // U+0300..U+033F
    else if (C = $CD) and (i < Length(S)) and (Ord(S[i + 1]) in [$80..$AF]) then
      Inc(i, 2)                                        // U+0340..U+036F
    else if (C = $C3) and (i < Length(S)) and (Ord(S[i + 1]) = $9F) then
    begin
      Result := Result + 'ss';                         // ß
      Inc(i, 2);
    end
    else if (C = $C3) and (i < Length(S)) and (Ord(S[i + 1]) in [$A0..$BF]) and
            (BASE[Ord(S[i + 1])] <> '-') then
    begin
      Result := Result + BASE[Ord(S[i + 1])];
      Inc(i, 2);
    end
    else
    begin
      Result := Result + S[i];
      Inc(i);
    end;
  end;
end;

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
  { Vollbreite Satzzeichen U+FF00..U+FF0F (EF BC 80..8F, z. B. "－", "（") }
  for i := $80 to $8F do
    L := StringReplace(L, #$EF#$BC + Chr(i), ' ', [rfReplaceAll]);
  { weitere Trenner: U+3000 (japanisches Leerzeichen), U+2026 "…", U+00B7 "·" }
  L := StringReplace(L, #$E3#$80#$80, ' ', [rfReplaceAll]);
  L := StringReplace(L, #$E2#$80#$A6, ' ', [rfReplaceAll]);
  L := StringReplace(L, #$C2#$B7, ' ', [rfReplaceAll]);
  { Akzente weglassen, damit zerlegte Mac-Namen (NFD: "u" + U+0308) und
    normale (NFC: "ü") gleich werden: "Flügel" = "Flu"#$CC#$88"gel" -> "flugel" }
  L := FoldAccents(L);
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

{ StemTailLess
  Ordnername ohne Zusatz "(Stems)", "[Stem]", "- Stems" am Ende und mit
  normalem statt geschütztem Leerzeichen.
  "Artist - Song (Stems)" -> "Artist - Song" }
function StemTailLess(const FolderName: string): string;
const
  { Zusätze am Ende des Ordnernamens, die nicht zum Titel gehören }
  STEM_TAILS: array[0..9] of string = ('(stems)', '[stems]', '- stems', '_stems', '.stems',
    ' stems', '(stem)', '[stem]', '- stem', '_stem');
var
  k: Integer;
  Inner: string;
begin
  Result := Trim(StringReplace(FolderName, #$C2#$A0, ' ', [rfReplaceAll]));
  for k := Low(STEM_TAILS) to High(STEM_TAILS) do
    if (Length(Result) > Length(STEM_TAILS[k])) and
       (LowerCase(Copy(Result, Length(Result) - Length(STEM_TAILS[k]) + 1, MaxInt)) = STEM_TAILS[k]) and
       { "_stems", ".stems", " stems" nur bei "Künstler - Titel Stems",
         "Remix Stems" bleibt }
       ((Pos(' ', Trim(STEM_TAILS[k])) > 0) or (STEM_TAILS[k][1] in ['(', '[']) or
        (Pos(' - ', Copy(Result, 1, Length(Result) - Length(STEM_TAILS[k]))) > 0)) then
    begin
      Result := Trim(Copy(Result, 1, Length(Result) - Length(STEM_TAILS[k])));
      Break;
    end;
  { Klammer am Ende, die mit "Stems" beginnt: "(Stems 24bit)", "[Stems - WAV]" }
  if (Result <> '') and (Result[Length(Result)] in [')', ']']) then
  begin
    if Result[Length(Result)] = ')' then
      k := LastDelimiter('(', Result)
    else
      k := LastDelimiter('[', Result);
    Inner := LowerCase(Copy(Result, k + 1, Length(Result) - k - 1));
    if (k > 1) and ((Inner = 'stem') or (Inner = 'stems') or (Copy(Inner, 1, 6) = 'stems ') or
       (Copy(Inner, 1, 5) = 'stem ')) then
      Result := Trim(Copy(Result, 1, k - 1));
  end;
end;

procedure SplitArtistTitle(const FolderName: string; out Artist, Title: string);
var
  p, L: Integer;
  F: string;
begin
  { "Titel (Stems)" -> "Titel", geschütztes Leerzeichen wie ein normales }
  F := StemTailLess(FolderName);
  { japanisches Leerzeichen und vollbreiter Strich: "Künstler　－　Titel" }
  F := StringReplace(F, #$E3#$80#$80, ' ', [rfReplaceAll]);
  F := StringReplace(F, ' ' + #$EF#$BC#$8D + ' ', ' - ', []);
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

{ Zusatz bei Master-Namen: Zahl, "v2", "24bit", "48k", "44khz" }
function IsMasterExtra(const W: string): Boolean;
var
  k: Integer;
  T: string;
begin
  if IsNumber(W) then Exit(True);
  if (Length(W) >= 2) and (W[1] = 'v') and IsNumber(Copy(W, 2, MaxInt)) then Exit(True);
  k := 1;
  while (k <= Length(W)) and (W[k] in ['0'..'9']) do Inc(k);
  if k = 1 then Exit(False);
  T := Copy(W, k, MaxInt);
  Result := (T = 'bit') or (T = 'k') or (T = 'khz');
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
  UnknownMode := dumSkip;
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
  AddWords(FExtra[DW_SAMPLES], DEF_SAMPLES, False);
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
  Drop(FCopy);
  for r := DW_BOUNCE to DW_GENERIC do Drop(FExtra[r]);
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
    V := LowerCase(Trim(Ini.ReadString('Einstellungen', 'Unbekannt', '')));
    if Pos('other', V) = 1 then UnknownMode := dumOther
    else if Pos('ignor', V) = 1 then UnknownMode := dumIgnore
    else if V <> '' then UnknownMode := dumSkip;
  finally
    Ini.Free;
  end;
end;

{ TDawConfig.Classify
  Siehe Kopf der Unit, Schritt 2 und 3. Rückgabe: Rolle 0..4, DAW_IGNORE,
  DAW_SUM, DAW_VERSION oder DAW_UNKNOWN. }
function TDawConfig.Classify(const BaseName, Prefix, Folder: string): Integer;
var Clean: string;
begin
  Result := ClassifyEx(BaseName, Prefix, Folder, Clean);
end;

{ TDawConfig.ClassifyEx
  Streng: jedes Wort des bereinigten Namens muss durch ein Spurwort erklärt
  sein, sonst DAW_UNKNOWN (und der Ordner wird nicht automatisch gepackt).
  Ablauf:
    1. Name = Ordnername oder Projektname -> Master.
    2. Projektname, Ordnername und Spurnummern vorne weglassen.
       Clean = was übrig bleibt (für L/R- und Doppel-Prüfung).
    3. Ignorieren / Summe / Kopie: Wort irgendwo im Namen genügt.
    4. Zusätze und Nummern am Ende weglassen ("Kick In", "Vox Dbl 2").
    5. Nur Master-Wörter ("Master", "Mix v2", "Stereo Out") -> Master.
    6. Spurwörter suchen: das rechte/längste starke Wort bestimmt die
       Rolle, schwache (~) nur ohne starkes. Bleibt ein Wort unerklärt
       ("Bass Lover", "Drums of War", "Bass v2"), ist die Datei unbekannt.
    7. Unbekannt mit Fassungswort (Remix, Radio Edit ...) -> DAW_VERSION. }
function TDawConfig.ClassifyEx(const BaseName, Prefix, Folder: string; out Clean: string): Integer;
var
  Toks, PToks: TStringList;
  Name: string;
  BestEnd, BestLen, BestRole: Integer;                 // beste starke Fundstelle
  WEnd, WLen, WRole: Integer;                          // beste schwache Fundstelle
  Covered: array of Boolean;                           // Wort ist durch ein Spurwort erklärt
  SpanS, SpanE, SpanR: array of Integer;               // alle starken Fundstellen (Anfang, Ende, Rolle)

  procedure Split(const S: string; L: TStringList);
  begin
    SplitWords(S, L);
  end;

  { Wortgruppe (normalisiert) in Toks suchen; jede Fundstelle markiert
    ihre Wörter als erklärt und wird gemerkt, wenn sie besser ist (weiter
    rechts, dann länger) }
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
      for s := 0 to Toks.Count - P.Count do
      begin
        Ok := True;
        for k := 0 to P.Count - 1 do
          if Toks[s + k] <> P[k] then begin Ok := False; Break; end;
        if not Ok then Continue;
        for k := 0 to P.Count - 1 do Covered[s + k] := True;
        E := s + P.Count - 1;                           // Index des letzten Worts
        if not Weak then
        begin
          k := Length(SpanS);
          SetLength(SpanS, k + 1); SetLength(SpanE, k + 1); SetLength(SpanR, k + 1);
          SpanS[k] := s; SpanE[k] := E; SpanR[k] := Role;
        end;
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

  { Alle Wörter sind Master-Wörter (mindestens eines ist keine Zahl) oder
    der ganze Name steht in der Master-Liste }
  function MasterOnly: Boolean;
  var
    k: Integer;
    W, J: string;
    Real: Boolean;
  begin
    J := '';
    for k := 0 to Toks.Count - 1 do
    begin
      if J <> '' then J := J + ' ';
      J := J + Toks[k];
    end;
    if (FWords[0].IndexOf(J) >= 0) or (FWords[0].IndexOf('~' + J) >= 0) then Exit(True);
    Real := False;
    for k := 0 to Toks.Count - 1 do
    begin
      W := Toks[k];
      if IsMasterExtra(W) then Continue;
      if Pos(' ' + W + ' ', MASTER_TOKENS) > 0 then
        Real := True
      else if Pos(' ' + W + ' ', MASTER_WEAK) = 0 then
        Exit(False);
    end;
    Result := Real;
  end;

  { Wörter einer Ganzer-Song-Wendung ("Rough Mix", "Preview", "Demo")
    und sonst nur Master-Wörter oder Zusätze -> Master-Kandidat }
  function BounceOnly: Boolean;
  var
    P: TStringList;
    Mark: array of Boolean;
    k, q, m: Integer;
    Ok, Any: Boolean;
    E: string;
  begin
    Result := False;
    SetLength(Mark, Toks.Count);
    for k := 0 to Toks.Count - 1 do Mark[k] := False;
    Any := False;
    P := TStringList.Create;
    try
      for q := 0 to FExtra[DW_BOUNCE].Count - 1 do
      begin
        E := FExtra[DW_BOUNCE][q];
        SplitWords(E, P);
        if P.Count = 0 then Continue;
        for k := 0 to Toks.Count - P.Count do
        begin
          Ok := True;
          for m := 0 to P.Count - 1 do
            if Toks[k + m] <> P[m] then begin Ok := False; Break; end;
          if Ok then
          begin
            Any := True;
            for m := 0 to P.Count - 1 do Mark[k + m] := True;
          end;
        end;
      end;
    finally
      P.Free;
    end;
    if not Any then Exit;
    for k := 0 to Toks.Count - 1 do
      if not Mark[k] and not IsMasterExtra(Toks[k]) and
         (Pos(' ' + Toks[k] + ' ', MASTER_TOKENS) = 0) and
         (Pos(' ' + Toks[k] + ' ', MASTER_WEAK) = 0) then Exit;
    Result := True;
  end;

var
  r, i, a, b: Integer;
begin
  Clean := '';
  { Ableton-Return-Spuren "A-Reverb", "B-Delay": Buchstabe vorne weglassen }
  if (Length(BaseName) > 2) and (UpCase(BaseName[1]) in ['A'..'L']) and (BaseName[2] = '-') then
    Name := DawNormalize(Copy(BaseName, 3, MaxInt))
  else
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
    { "2-Track" (Master) vor dem Weglassen der Nummern erkennen }
    if (FWords[0].IndexOf(Name) >= 0) and (Pos('2 ', Name) = 1) then Exit(0);
    { Spurnummern vorne ("01 Kick", "3-Bass") }
    while (Toks.Count > 1) and IsNumber(Toks[0]) do Toks.Delete(0);
    if Toks.Count = 0 then Exit(DAW_UNKNOWN);
    for i := 0 to Toks.Count - 1 do
    begin
      if Clean <> '' then Clean := Clean + ' ';
      Clean := Clean + Toks[i];
    end;
    { Ignorier-, Summen- und Kopie-Wörter gelten überall im Namen und vor
      dem Weglassen der Zusätze ("Count In", "Guide Vocal", "Instrumental") }
    if HasPhrase(Toks, FIgnore) then Exit(DAW_IGNORE);
    if HasPhrase(Toks, FSum) then Exit(DAW_SUM);
    if HasPhrase(Toks, FCopy) then Exit(DAW_VERSION);
    { Spurnummern und kurze Zusätze am Ende weg ("Kick 2", "Drums#01",
      "Snare Top", "OH L"), ein Wort bleibt }
    StripTailWords(Toks);
    if MasterOnly or BounceOnly then Exit(0);

    SetLength(SpanS, 0); SetLength(SpanE, 0); SetLength(SpanR, 0);
    SetLength(Covered, Toks.Count);
    for i := 0 to Toks.Count - 1 do Covered[i] := False;
    BestEnd := -1; BestLen := 0; BestRole := DAW_UNKNOWN;
    WEnd := -1; WLen := 0; WRole := DAW_UNKNOWN;
    for r := 1 to ROLE_COUNT - 1 do
      for i := 0 to FWords[r].Count - 1 do
        Try1(FWords[r][i], r);
    if BestRole <> DAW_UNKNOWN then Result := BestRole else Result := WRole;
    { jedes Wort muss erklärt sein }
    for i := 0 to Toks.Count - 1 do
      if not Covered[i] then begin Result := DAW_UNKNOWN; Break; end;
    { zwei Spurarten nebeneinander ("Drums+Bass", "Piano Vocal", "Kick &
      Bass"): nicht raten. Eine Fundstelle in einer längeren zählt nicht
      ("Bass" in "Bass Drum", "Guitar" in "Bass Guitar"). }
    { Fundstellen, die in einer längeren liegen, zählen nicht }
    for a := 0 to High(SpanS) do
      for b := 0 to High(SpanS) do
        if (a <> b) and (SpanR[a] >= 0) and (SpanS[b] <= SpanS[a]) and (SpanE[b] >= SpanE[a]) and
           (SpanE[b] - SpanS[b] > SpanE[a] - SpanS[a]) then
          SpanR[a] := -1;
    if Result <> DAW_UNKNOWN then
      for a := 0 to High(SpanS) do
        for b := 0 to High(SpanS) do
          if (SpanR[a] >= 0) and (SpanR[b] >= 0) and (SpanR[a] <> SpanR[b]) and
             not ((SpanS[a] <= SpanS[b]) and (SpanE[a] >= SpanE[b])) and
             not ((SpanS[b] <= SpanS[a]) and (SpanE[b] >= SpanE[a])) then
            Result := DAW_MIXED;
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

{ SepAtStr
  Länge eines Mehrbyte-Trenners (wie in DawNormalize: NBSP, "·", U+2010..
  U+201F, "…", vollbreite Satzzeichen, U+3000) an Stelle p, sonst 0. }
function SepAtStr(const S: string; p: Integer): Integer;
var c1, c2, c3: Byte;
begin
  Result := 0;
  if (p < 1) or (p + 1 > Length(S)) then Exit;
  c1 := Ord(S[p]); c2 := Ord(S[p + 1]);
  if (c1 = $C2) and ((c2 = $A0) or (c2 = $B7)) then Exit(2);
  if p + 2 > Length(S) then Exit;
  c3 := Ord(S[p + 2]);
  if (c1 = $E2) and (c2 = $80) and ((c3 in [$90..$9F]) or (c3 = $A6)) then Exit(3);
  if (c1 = $EF) and (c2 = $BC) and (c3 in [$80..$8F]) then Exit(3);
  if (c1 = $E3) and (c2 = $80) and (c3 = $80) then Exit(3);
end;

{ HasDash
  Enthält S einen Strich: "-", U+2010..U+2015 (E2 80 90..95), U+2212
  (E2 88 92) oder vollbreit "－" (EF BC 8D)? Byteweise, ohne Umwandlung. }
function HasDash(const S: string): Boolean;
var p: Integer;
begin
  Result := Pos('-', S) > 0;
  p := 1;
  while not Result and (p + 2 <= Length(S)) do
  begin
    if ((S[p] = #$E2) and (S[p + 1] = #$80) and (S[p + 2] in [#$90..#$95])) or
       ((S[p] = #$E2) and (S[p + 1] = #$88) and (S[p + 2] = #$92)) or
       ((S[p] = #$EF) and (S[p + 1] = #$BC) and (S[p + 2] = #$8D)) then
      Result := True;
    Inc(p);
  end;
end;

{ FindDawSongs
  Sucht unter Folder alle Song-Ordner eines DAW-Exports. Grundsatz: lieber
  einen Ordner nicht erkennen als falsche Spuren mischen. Ein Ordner wird
  übersprungen (und im Log genannt), wenn
    - er Unterordner mit Audiodateien hat (Teile des Songs lägen woanders),
    - eine Datei unbekannt ist, nach Kopie oder anderer Fassung aussieht,
    - eine Spur links/rechts oder dry/wet geteilt ist,
    - dieselbe Spur zweimal da ist ("Bass" und "Bass 2", "Vox" + "Vox Dbl"),
    - eine Sammelspur neben Einzelspuren liegt ("Drums" + "Kick",
      "Vocals" + "Lead Vox", Bus-Spuren),
    - Instrumental/Acapella da sind, aber nicht alle vier Stems,
    - weniger als drei Stems da sind (ohne "Künstler - Titel" und ohne
      Master: weniger als vier),
    - der Ordnername nach Samples/Kit/Album klingt oder alle Spuren am Ende
      nummeriert sind (Sample-Ordner). }
function FindDawSongs(const Folder: string; Cfg: TDawConfig; Songs: TList;
  Log: TStrings): Integer;
const
  ROLE_NAMES: array[0..ROLE_COUNT - 1] of string = ('Master', 'Drums', 'Bass', 'Other', 'Vocals');
  { Sammelnamen pro Rolle: dürfen nicht neben Einzelteilen derselben Rolle
    liegen (sonst wäre der Inhalt doppelt). "Other" ist kein Sammelname
    (bei Bitwig der Rest neben Guitar und Piano). }
  GROUP_NAMES = '|drums|drum|drumkit|drum kit|kit|drum bus|drum buss|drum loop|' +
                'percussion|percussions|perc|bass|basses|bass bus|bass buss|' +
                'vocals|vocal|vox|voices|vocal bus|vocals bus|';
  { Kategorien in "Other" (Bitwig: je eine Datei) und was sie enthalten.
    Kategorie neben einem eigenen Teil ("Keys" + "Rhodes", "Strings" +
    "Violin", "FX" + "Riser") wäre doppelt. Erstes Wort = Kategorie(n),
    nach dem ":" die Teile. }
  FAMILIES: array[0..7] of string = (
    'keys keyboard keyboards tasten:piano pianos rhodes organ orgel wurli wurlitzer epiano klavier flugel mallets',
    'synth synths synthesizer:polysynth arp arps pluck plucks lead bell bells',
    'strings streicher:violin violins viola cello cellos geige string harp',
    'brass blaser blaeser:trumpet trumpets trombone horn horns trompete posaune sax saxophone saxofon',
    'woodwinds woodwind winds:flute flutes clarinet sax saxophone saxofon querflote',
    'fx sfx effects:riser risers impact impacts sweep sweeps noise atmo atmos ambience',
    'guitars gitarren:guitar gtr gitarre acoustic banjo ukulele mandolin',
    'returns return sends:reverb delay');  // "Returns" enthält Reverb und Delay schon
  NEUTRAL_NAMES = '|other|others|returns|return|reverb|delay|sends|fx|sfx|effects|';
var
  Names, Paths: TStringList;          // alle Audiodateien (relativ / voll)
  Dirs: TStringList;                  // Unterordner (relativ) -> Index-Liste
  Root, Dir, DirName, NormDir, Prefix, Key, Txt, Why: string;
  Files, Norms, Cleans: TStringList;  // Dateien eines Ordners (voll) / normalisiert / bereinigt
  Roles: array of Integer;
  d, i, j, r, Distinct, NMaster, NSum, NNumbered, NStems: Integer;
  Seen: array[1..ROLE_COUNT - 1] of Boolean;
  HasGroup, HasPart, HasBus: array[1..ROLE_COUNT - 1] of Boolean;
  RoleFiles: array[1..ROLE_COUNT - 1] of Integer;
  Numbered: Boolean;                  // Spurname endet nur auf eine Nummer
  S: TPackSong;
  Masters: TStringList;
  Seen2: TStringList;                 // Dateiname (klein) -> Index in Files, sortiert
  Same: TStringList;                  // Spurname ohne Zusätze -> schon gesehen
  Sorted: TStringList;                // Cleans sortiert, für schnelles Suchen
  Done: TStringList;                  // SubDir+Name der schon gefundenen Songs
  Artist, Title, NormTitle, NormName, NormAT, Base: string;
  GroupKey: array[1..ROLE_COUNT - 1] of string;  // erste Sammelspur der Rolle (Schlüssel)
  Nums: TStringList;                  // Schlüssel + Nummer schon gesehen ("bv#1")
  Found: TList;                       // gefundene Songs, vor dem Doppel-Test
  Num, NExact: Integer;
  OtherTxt: TStringList;              // Spurnamen der Rolle Other (Kategorie-Test)
  PNums: TStringList;                 // Wörter nach dem Projektnamen (Nummern-Test)
  NumSeen: TStringList;               // Projektnummern schon gesehen (Nummern-Test)
  NNum, NPlain, PWords, pk: Integer;  // Dateien mit / ohne Projektnummer, Wörter im Projektnamen, Stelle
  ProjHit, Dup: Boolean;              // sicheres Zeichen für ein zweites Projekt / Zahl mehrmals
  SepHit, DashDup: Boolean;           // Trenner nach der Zahl / "- 2 -" mehrmals
  NPlainStem: Integer;                // Spuren ohne Zahl (ohne Master)
  PlainDash, NumNoDash: Boolean;      // "MyTrack - Drums" / "MyTrack 2 Keys": Stil verschieden
  OrigRest, Before, After, Dummy: string; // Originaltext nach dem Projektnamen
  Above: Boolean;                     // Songname kommt von oberhalb des gezogenen Ordners
  Walked: Boolean;                    // Songname vom Ordner darüber ("\Stems" weggelassen)
  PrefixNamed: Boolean;               // Songname kommt vom Projektnamen der Dateien

  { Name aus Wörtern ohne Zusätze und Nummern am Ende }
  function TailLess(const N: string): string;
  var
    T: TStringList;
    k: Integer;
  begin
    T := TStringList.Create;
    try
      SplitWords(N, T);
      StripTailWords(T);
      Result := '';
      for k := 0 to T.Count - 1 do
      begin
        if Result <> '' then Result := Result + ' ';
        Result := Result + T[k];
      end;
    finally
      T.Free;
    end;
  end;

  { Gibt es zu "x l"/"x left"/"x dry" die Gegenseite? Ergebnis: x, sonst '' }
  function SplitPair: string;
  const
    SIDES: array[0..2, 0..1] of string = ((' l', ' r'), (' left', ' right'), (' dry', ' wet'));
  var
    a, b: Integer;
    N: string;
  begin
    Result := '';
    for a := 0 to Cleans.Count - 1 do
    begin
      N := DawStripTail(Cleans[a]);
      for b := 0 to High(SIDES) do
        if (Length(N) > Length(SIDES[b, 0])) and
           (Copy(N, Length(N) - Length(SIDES[b, 0]) + 1, MaxInt) = SIDES[b, 0]) then
        begin
          Result := Copy(N, 1, Length(N) - Length(SIDES[b, 0]));
          if (Sorted.IndexOf(Result + SIDES[b, 1]) >= 0) then Exit;
          Result := '';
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

  { Liegt unter Dir (relativ) noch ein Ordner mit Audiodateien? }
  function HasAudioSubDir(const ADir: string): Boolean;
  var k: Integer;
  begin
    Result := False;
    k := Dirs.IndexOf(ADir);
    if k < 0 then Exit;
    while (k < Dirs.Count) and (Dirs[k] = ADir) do Inc(k);
    Result := (k < Dirs.Count) and (Copy(Dirs[k], 1, Length(ADir)) = ADir);
  end;

  { Normalisierter Name besteht aus dem Songtitel (oder Ordnernamen) und
    sonst nur Master-Wörtern: "Titel", "Titel (Master)", "Titel v2" }
  function IsTitleFile(const N: string): Boolean;
  var
    k: Integer;
    Rest: string;
  begin
    Result := False;
    if N = '' then Exit;
    if (N = NormDir) or (N = NormName) or (N = NormAT) or
       ((NormTitle <> '') and (N = NormTitle)) then Exit(True);
    for k := 0 to 3 do
    begin
      case k of
        0: Rest := NormDir;
        1: Rest := NormName;
        2: Rest := NormAT;
        else Rest := NormTitle;
      end;
      if (Rest = '') or (Pos(' ' + Rest + ' ', ' ' + N + ' ') = 0) then Continue;
      Rest := Trim(StringReplace(' ' + N + ' ', ' ' + Rest + ' ', ' ', []));
      if (Rest = '') or (Cfg.ClassifyEx(Rest, '', '', Txt) = 0) then Exit(True);
    end;
  end;

  { Besteht der normalisierte Ordnername nur aus allgemeinen Wörtern und
    Zahlen ("Stems", "Export 2", "Stems v1", "Audio Files 01", "2026 12 21")?
    "Remix Stems" nicht: "Remix" ist kein allgemeines Wort. }
  function AllGeneric(const N: string): Boolean;
  var
    T: TStringList;
    k: Integer;
  begin
    Result := False;
    if N = '' then Exit;
    if Cfg.IsExactly(N, DW_GENERIC) then Exit(True);
    T := TStringList.Create;
    try
      SplitWords(N, T);
      for k := 0 to T.Count - 1 do
        if not (IsNumber(T[k]) or Cfg.IsExactly(T[k], DW_GENERIC) or IsMasterExtra(T[k]) or
                (T[k] = 'bpm') or (Copy(T[k], Length(T[k]) - 2, 3) = 'bpm') or
                (Pos(' ' + T[k] + ' ', ' studio one fl pro tools ') > 0) or
                ((Length(T[k]) >= 2) and (T[k][1] = 'v') and IsNumber(Copy(T[k], 2, MaxInt)))) then Exit;
      Result := True;
    finally
      T.Free;
    end;
  end;

  { Ist der gemeinsame Projektname der Dateien nur ein allgemeines Wort?
    Strenger als AllGeneric: "One", "Studio", "Pro" sind hier echte
    Songnamen. Allgemein nur: genau ein Eintrag der Liste ("Stems",
    "Final Mix") oder nur Zahlen, "v2", "bpm" und Listenwörter. }
  function PrefixGeneric(const N: string): Boolean;
  var
    T: TStringList;
    k: Integer;
  begin
    Result := False;
    if N = '' then Exit;
    if Cfg.IsExactly(N, DW_GENERIC) then Exit(True);
    T := TStringList.Create;
    try
      SplitWords(N, T);
      for k := 0 to T.Count - 1 do
        if not (IsNumber(T[k]) or Cfg.IsExactly(T[k], DW_GENERIC) or IsMasterExtra(T[k]) or
                (T[k] = 'bpm') or (Copy(T[k], Length(T[k]) - 2, 3) = 'bpm') or
                ((Length(T[k]) >= 2) and (T[k][1] = 'v') and IsNumber(Copy(T[k], 2, MaxInt)))) then Exit;
      Result := True;
    finally
      T.Free;
    end;
  end;

  { Liegen unter dem Ordner Up (voller Pfad, innerhalb des gezogenen)
    noch Audiodateien ausserhalb von ADir (relativ)? Up = gezogener
    Ordner: nur Dateien direkt darin zählen (Geschwister sind andere Songs). }
  function OtherAudioNear(const Up, ADir: string): Boolean;
  var
    Rel: string;
    k: Integer;
  begin
    Result := False;
    if Length(Up) <= Length(ExcludeTrailingPathDelimiter(Folder)) then
      Rel := ''
    else
      Rel := IncludeTrailingPathDelimiter(Copy(Up, Length(Root) + 1, MaxInt));
    for k := 0 to Dirs.Count - 1 do
    begin
      if Dirs[k] = ADir then Continue;
      if Copy(Dirs[k], 1, Length(ADir)) = ADir then Continue;   // unterhalb ADir
      if Rel = '' then
      begin
        if Dirs[k] = '' then Exit(True);
      end
      else if Copy(Dirs[k], 1, Length(Rel)) = Rel then
        Exit(True);
    end;
  end;

  { Originalschreibweise der ersten N Wörter eines Dateinamens (wie
    DawNormalize sie zählt): ("MyTrack - Drums", 1) -> "MyTrack" }
  function OrigPrefix(const FileBase: string; N: Integer): string;
  var
    k, Words, SepLen: Integer;
    InWord: Boolean;

    { Länge eines Trenners an Stelle p (wie DawNormalize), sonst 0 }
    function SepAt(p: Integer): Integer;
    begin
      if Ord(FileBase[p]) < 128 then
      begin
        if FileBase[p] in ['a'..'z', 'A'..'Z', '0'..'9'] then Result := 0 else Result := 1;
      end
      else
        Result := SepAtStr(FileBase, p);
    end;

  begin
    Result := '';
    Words := 0;
    InWord := False;
    k := 1;
    while k <= Length(FileBase) do
    begin
      SepLen := SepAt(k);
      if SepLen = 0 then
      begin
        if not InWord then
        begin
          Inc(Words);
          if Words > N then Break;
        end;
        InWord := True;
        Result := Result + FileBase[k];
        Inc(k);
      end
      else
      begin
        InWord := False;
        Result := Result + Copy(FileBase, k, SepLen);
        Inc(k, SepLen);
      end;
    end;
    { Trenner am Ende weg ("MyTrack - " -> "MyTrack") }
    repeat
      Result := TrimRight(Result);
      k := Length(Result);
      if k = 0 then Break;
      if (k >= 3) and (SepAtStr(Result, k - 2) = 3) then Delete(Result, k - 2, 3)
      else if (k >= 2) and (SepAtStr(Result, k - 1) = 2) then Delete(Result, k - 1, 2)
      else if (Ord(Result[k]) < 128) and not (Result[k] in ['a'..'z', 'A'..'Z', '0'..'9', ')', ']']) then
        Delete(Result, k, 1)
      else Break;
    until False;
  end;

  { Dateiname ohne Endung und ohne den gemeinsamen Projektnamen Prefix
    (normalisiert) für die Statusspalte: "MyTrack - Keys" -> "Keys".
    Bleibt nichts übrig, der ganze Name. }
  function InfoName(const F: string): string;
  var
    B, P: string;
  begin
    B := ExtractFileNameOnly(F);
    Result := B;
    if Prefix = '' then Exit;
    P := OrigPrefix(B, Length(Prefix) - Length(StringReplace(Prefix, ' ', '', [rfReplaceAll])) + 1);
    if (P = '') or (Length(P) >= Length(B)) then Exit;
    B := Copy(B, Length(P) + 1, MaxInt);
    while (B <> '') and (B[1] in [' ', '-', '_', '.', '#']) do Delete(B, 1, 1);
    if B <> '' then Result := B;
  end;

  { Klingt ein Ordner auf dem Weg vom gezogenen Ordner bis hierher nach
    Samples, Kit oder Album? (Dir relativ, mit Trenner am Ende) }
  function FolderWordAbove(const ADir: string): Boolean;
  var
    T: string;
    k: Integer;
  begin
    Result := False;
    T := ExcludeTrailingPathDelimiter(ADir);
    while T <> '' do
    begin
      if Cfg.Has(DawNormalize(ExtractFileName(T)), DW_FOLDER) then Exit(True);
      k := LastDelimiter(PathDelim, T);
      if k = 0 then Break;
      T := Copy(T, 1, k - 1);
    end;
  end;

  { Schlüssel für "dieselbe Spur": Mehrzahl und gleichbedeutende Namen
    werden eins ("Vocals" = "Vox" = "Voice", "Beat" = "Drums",
    "Guitars" = "Guitar", "Bassline" = "Bass") }
  function Canon(const N: string): string;
  const
    SYN: array[0..25, 0..1] of string = (
      ('vox', 'vocal'), ('voice', 'vocal'), ('vocals', 'vocal'), ('voices', 'vocal'),
      ('drums', 'drum'), ('drumkit', 'drum'), ('drum kit', 'drum'), ('kit', 'drum'),
      ('beat', 'drum'), ('beats', 'drum'), ('drum loop', 'drum'), ('drum bus', 'drum'),
      ('drum buss', 'drum'), ('percussion', 'perc'), ('percussions', 'perc'),
      ('backing vocal', 'bv'), ('backing vocals', 'bv'), ('backing vox', 'bv'),
      ('keyboard', 'key'), ('keyboards', 'key'), ('sfx', 'fx'), ('effects', 'fx'),
      ('gtr', 'guitar'), ('synthesizer', 'synth'),
      ('others', 'other'), ('bassline', 'bass'));
  var
    T: TStringList;
    k: Integer;
    W: string;
  begin
    Result := N;
    if N = 'bass line' then Exit('bass');
    if (N = 'backings') or (N = 'bvs') or (N = 'bgv') then Exit('bv');
    for k := 0 to High(SYN) do
      if N = SYN[k, 0] then Exit(SYN[k, 1]);
    { sonst jedes Wort ohne Mehrzahl-s ("guitars" -> "guitar"), "ss" bleibt }
    T := TStringList.Create;
    try
      SplitWords(N, T);
      Result := '';
      for k := 0 to T.Count - 1 do
      begin
        W := T[k];
        if (Length(W) >= 4) and (W[Length(W)] = 's') and (W[Length(W) - 1] <> 's') then
          Delete(W, Length(W), 1);
        if Result <> '' then Result := Result + ' ';
        Result := Result + W;
      end;
    finally
      T.Free;
    end;
  end;

  { Kategorie neben eigenem Teil in "Other"? Ergebnis: Kategorie, sonst ''.
    OtherTxt = Spurnamen der Rolle Other (ohne Zusätze) }
  function FamilyClash(OtherTxt: TStringList): string;
  var
    f, a, b, c: Integer;
    Cats, Parts, T: TStringList;
  begin
    Result := '';
    Cats := TStringList.Create;
    Parts := TStringList.Create;
    T := TStringList.Create;
    try
      for f := 0 to High(FAMILIES) do
      begin
        SplitWords(Copy(FAMILIES[f], 1, Pos(':', FAMILIES[f]) - 1), Cats);
        SplitWords(Copy(FAMILIES[f], Pos(':', FAMILIES[f]) + 1, MaxInt), Parts);
        for a := 0 to OtherTxt.Count - 1 do
        begin
          if Cats.IndexOf(OtherTxt[a]) < 0 then Continue;   // keine Kategorie
          for b := 0 to OtherTxt.Count - 1 do
          begin
            if b = a then Continue;
            SplitWords(OtherTxt[b], T);
            for c := 0 to T.Count - 1 do
              if (Parts.IndexOf(T[c]) >= 0) or
                 ((Cats.IndexOf(T[c]) >= 0) and (Cats.IndexOf(OtherTxt[b]) < 0)) then
                Exit(OtherTxt[a]);
          end;
        end;
      end;
    finally
      Cats.Free;
      Parts.Free;
      T.Free;
    end;
  end;

  { Liste sortiert, Gross/Klein genau (Schlüssel sind schon klein) }
  procedure PrepSorted(L: TStringList);
  begin
    L.CaseSensitive := True;
    L.UseLocale := False;
    L.Sorted := True;
    L.Duplicates := dupAccept;
  end;

  procedure Skip(const Reason: string);
  begin
    if Log <> nil then
      Log.Add(Format('  %s: %s, Ordner wird übersprungen', [DirName, Reason]));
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
  Cleans := TStringList.Create;
  Masters := TStringList.Create;
  Seen2 := TStringList.Create;
  Same := TStringList.Create;
  Sorted := TStringList.Create;
  Done := TStringList.Create;
  Nums := TStringList.Create;
  Found := TList.Create;
  OtherTxt := TStringList.Create;
  PNums := TStringList.Create;
  NumSeen := TStringList.Create;
  PrepSorted(Seen2);
  PrepSorted(Nums);                                   // Schlüssel sind schon normalisiert
  PrepSorted(Same);
  PrepSorted(Sorted);
  PrepSorted(Done);
  try
    ListAudio(Root, True, Names, Paths);
    { nach Ordner gruppieren (Objects = Index in Names); Reste von
      Mac-ZIPs (__MACOSX, ._Datei) auslassen }
    Dirs.CaseSensitive := True;                        // Pfade genau so, wie gelistet
    Dirs.UseLocale := False;
    Dirs.Sorted := True;
    Dirs.Duplicates := dupAccept;
    for i := 0 to Names.Count - 1 do
    begin
      if Pos('__MACOSX', Names[i]) > 0 then Continue;
      if Copy(ExtractFileName(Names[i]), 1, 2) = '._' then Continue;
      Dirs.AddObject(ExtractFilePath(Names[i]), TObject(PtrInt(i)));
    end;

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
        j := Seen2.IndexOf(Key);
        if j < 0 then
          Seen2.AddObject(Key, TObject(PtrInt(Files.Add(Paths[i]))))
        else
        begin
          j := PtrInt(Seen2.Objects[j]);
          if ExtRank(Paths[i]) < ExtRank(Files[j]) then Files[j] := Paths[i];
        end;
        Inc(d);
      end;

      { 1. Ordnername (beim gezogenen Ordner selbst: dessen Name) }
      if Dir = '' then
        DirName := ExtractFileName(ExcludeTrailingPathDelimiter(Folder))
      else
        DirName := ExtractFileName(ExcludeTrailingPathDelimiter(Dir));
      if DirName = '' then Continue;                   // Laufwerkswurzel (D:\) ist kein Song
      NormDir := DawNormalize(DirName);
      { Unterordner ohne eigenen Namen ("Künstler - Titel\Stems", "Export",
        Datum/Uhrzeit): Name, Künstler und Titel vom Ordner darüber }
      if Dir = '' then
        Base := ExcludeTrailingPathDelimiter(Folder)
      else
        Base := ExcludeTrailingPathDelimiter(Root + Dir);
      Above := False;
      Walked := False;
      for j := 1 to 3 do                               // höchstens drei Ebenen hinauf
      begin
        if not AllGeneric(DawNormalize(ExtractFileName(Base))) then Break;
        Base := ExtractFileDir(Base);
        if ExtractFileName(Base) = '' then Break;      // Laufwerkswurzel
        DirName := ExtractFileName(Base);
        Walked := True;
        if Length(Base) < Length(ExcludeTrailingPathDelimiter(Folder)) then Above := True;
      end;
      NormDir := DawNormalize(ExtractFileName(ExcludeTrailingPathDelimiter(Root + Dir)));
      if HasAudioSubDir(Dir) then
      begin
        Skip('enthält Unterordner mit Audiodateien');
        Continue;
      end;
      { "Künstler - Titel\Künstler - Titel.wav" + "\Stems\": der Master liegt
        darüber (oder in "\Master\" daneben) und würde übergangen }
      if Walked and not Above and OtherAudioNear(Base, Dir) then
      begin
        Skip('weitere Audiodateien im Ordner darüber (Master?)');
        Continue;
      end;
      SplitArtistTitle(DirName, Artist, Title);
      { "01 - Künstler - Titel": Nummer weg, nochmals teilen; "01 - Intro":
        keine Künstlerangabe }
      if IsNumber(StringReplace(DawNormalize(Artist), ' ', '', [rfReplaceAll])) then
      begin
        Txt := Title;
        SplitArtistTitle(Txt, Artist, Title);
      end;
      { Unterordner mit allgemeinem Wort, aber eigenem Zusatz ("Remix Stems",
        "Stems 24bit", "Bitwig Export") unter "Künstler - Titel": Song
        "Künstler - Titel (Remix Stems)" }
      if not Walked and (Artist = '') and Cfg.Has(DawNormalize(DirName), DW_GENERIC) and
         (ExtractFileName(ExtractFileDir(Base)) <> '') then
      begin
        SplitArtistTitle(ExtractFileName(ExtractFileDir(Base)), Txt, Why);
        if (Txt <> '') and not IsNumber(StringReplace(DawNormalize(Txt), ' ', '', [rfReplaceAll])) then
        begin
          DirName := StemTailLess(ExtractFileName(ExtractFileDir(Base))) + ' (' + DirName + ')';
          SplitArtistTitle(DirName, Artist, Title);
          if Length(Base) - Length(ExtractFileName(Base)) - 1 <
             Length(ExcludeTrailingPathDelimiter(Folder)) then Above := True;
        end;
      end;
      { Sample-, Kit- und Album-Ordner: im eigenen Namen nur der Teil vor
        " - " (sonst wäre "Künstler - Pack It Up" kein Song), darüber alles }
      if Artist <> '' then Txt := DawNormalize(Artist) else Txt := DawNormalize(DirName);
      if Cfg.Has(Txt, DW_FOLDER) or Cfg.Has(DawNormalize(Title), DW_SAMPLES) or FolderWordAbove(ExtractFilePath(ExcludeTrailingPathDelimiter(Dir))) then
      begin
        Skip('Name klingt nach Samples/Kit/Album');
        Continue;
      end;
      NormName := DawNormalize(DirName);
      NormTitle := DawNormalize(Title);
      if Length(NormTitle) < 3 then NormTitle := '';    // "A - B": zu kurz zum Vergleichen
      NormAT := DawNormalize(Artist + ' ' + Title);    // ohne "(Stems)"

      { 2. Kopien vom Herunterladen ("Drums (1)") }
      Why := '';
      for i := 0 to Files.Count - 1 do
        if CopyNumber(ExtractFileNameOnly(Files[i])) then Why := ExtractFileName(Files[i]);
      if Why <> '' then
      begin
        Skip(Why + ' sieht nach einer Kopie aus');
        Continue;
      end;

      { 3. jede Datei zuordnen }
      for i := 0 to Files.Count - 1 do
        Norms.Add(DawNormalize(ExtractFileNameOnly(Files[i])));
      Prefix := CommonPrefix(Norms);
      { Ist der gemeinsame Anfang selbst ein Spurname ("drums" neben
        "drums 2"), ist er kein Projektname. "Deep Bass" bleibt Projektname. }
      if (Prefix <> '') and Cfg.IsTrackName(Prefix) then
      begin
        { "Piano.wav" neben "Piano - Drums", "Piano - Bass": Projekt heisst
          wie eine Spur. Ist "Piano" der Master oder eine Spur? Nicht raten. }
        j := 0;
        for i := 0 to Norms.Count - 1 do
          if Norms[i] = Prefix then Inc(j)
          else if Copy(Norms[i], 1, Length(Prefix) + 1) = Prefix + ' ' then Inc(j, 100);
        if (j mod 100 = 1) and (j div 100 >= 2) and (j div 100 = Norms.Count - 1) then
        begin
          Skip('Projektname „' + Prefix + '“ ist zugleich ein Spurname');
          Continue;
        end;
        Prefix := '';
      end;
      { Zweites Projekt im Ordner: "MyTrack - Drums" neben "MyTrack 2 -
        Synth" (auch "MyTrack 2_Synth", "MyTrack (2) - Synth", "MyTrack 2
        Keys" + "MyTrack 2 Vocals"). Eine Zahl direkt nach dem Projektnamen
        (ohne Strich davor) gilt als Projektnummer und der Ordner wird
        übersprungen, wenn auch Dateien ohne Zahl da sind und
          - nur eine Datei eine Zahl trägt, oder
          - eine Zahl mehrmals vorkommt, oder
          - nach der Zahl ein Trenner folgt ("2 - ", "2_", "2)") und nur
            eine Datei eine Zahl trägt oder mindestens zwei Spuren keine
            (Reaper "MyTrack 01 - Kick" + "MyTrack - Master" bleibt), oder
          - nach der Zahl nichts oder ein Master kommt ("MyTrack 2 - Mix"),
            oder
          - Dateien ohne Zahl einen Strich tragen ("MyTrack - Drums"), solche
            mit Zahl gar keinen ("MyTrack 2 Keys", "MyTrack 3 Vocals").
        Alle mit Zahl, eine Zahl mehrmals ("MyTrack 1 - Drums", "MyTrack 2 -
        Synth", "MyTrack 2 - Pads"): ebenfalls zwei Projekte.
        Spurnummern bleiben: Strich vor der Zahl ("MyTrack - 2 Vocals",
        "MyTrack - 2 Track" = Master), verschiedene Zahlen ohne Trenner
        ("MyTrack 01 Kick", "MyTrack 02 Bass") und Spurnamen wie "909". }
      if Prefix <> '' then
      begin
        NumSeen.Clear;
        NNum := 0; NPlain := 0; NPlainStem := 0; ProjHit := False; Dup := False;
        SepHit := False; DashDup := False;
        PlainDash := False; NumNoDash := False;
        PWords := Length(Prefix) - Length(StringReplace(Prefix, ' ', '', [rfReplaceAll])) + 1;
        for i := 0 to Norms.Count - 1 do
        begin
          if Copy(Norms[i], 1, Length(Prefix) + 1) <> Prefix + ' ' then Continue;
          SplitWords(Copy(Norms[i], Length(Prefix) + 2, MaxInt), PNums);
          { Originaltext nach dem Projektnamen }
          OrigRest := ExtractFileNameOnly(Files[i]);
          OrigRest := Copy(OrigRest, Length(OrigPrefix(OrigRest, PWords)) + 1, MaxInt);
          if (PNums.Count = 0) or not IsNumber(PNums[0]) or Cfg.IsTrackName(PNums[0]) then
          begin
            Inc(NPlain);
            { Trenner vor dem Spurnamen mit Strich ("MyTrack - Drums")? }
            pk := 1;
            while (pk <= Length(OrigRest)) and not (OrigRest[pk] in ['0'..'9', 'a'..'z', 'A'..'Z']) and
                  (Ord(OrigRest[pk]) < $C3) do Inc(pk);
            if HasDash(Copy(OrigRest, 1, pk - 1)) then PlainDash := True;
            if Cfg.ClassifyEx(Copy(Norms[i], Length(Prefix) + 2, MaxInt), '', '', Dummy) <> 0 then
              Inc(NPlainStem);                         // Spur ohne Zahl (kein Master)
            Continue;
          end;
          pk := 1;
          while (pk <= Length(OrigRest)) and not (OrigRest[pk] in ['0'..'9']) do Inc(pk);
          Before := Copy(OrigRest, 1, pk - 1);
          { Strich mit Leerzeichen vor der Zahl ("MyTrack - 2 Vocals"):
            Spurnummer. "MyTrack-2 - Synth" (ohne Leerzeichen) nicht. }
          if HasDash(Before) and (Pos(' ', Before) > 0) then
          begin
            Inc(NPlain);                               // "MyTrack - 2 Vocals": Spurnummer
            { dieselbe Zahl zweimal ("MyTrack - 2 - Keys", "MyTrack - 2 -
              Synth"): keine Spurnummer, sondern Projekt "MyTrack - 2" }
            Txt := 'd' + IntToStr(StrToIntDef(PNums[0], -1));
            if NumSeen.IndexOf(Txt) >= 0 then DashDup := True else NumSeen.Add(Txt);
            Continue;
          end;
          Inc(NNum);
          while (pk <= Length(OrigRest)) and (OrigRest[pk] in ['0'..'9']) do Inc(pk);
          After := TrimLeft(Copy(OrigRest, pk, MaxInt));
          { Trenner nach der Zahl ("2 - Synth", "2_Synth", "(2)"), aber nicht
            derselbe wie davor ("MyTrack_01_Kick": nur Worttrenner) }
          if (After <> '') and ((After[1] in ['-', '_', ')', ']', '.', '+', '#']) or HasDash(Copy(After, 1, 3))) and
             not ((Trim(Before) <> '') and (Copy(After, 1, Length(Trim(Before))) = Trim(Before))) then
            SepHit := True;
          { ohne jeden Strich ("MyTrack 2 Keys") neben "MyTrack - Drums":
            anderer Stil, wohl ein anderes Projekt }
          if not HasDash(Before) and not HasDash(Copy(After, 1, 3)) then NumNoDash := True;
          if (PNums.Count = 1) or
             (Cfg.ClassifyEx(Copy(Norms[i], Length(Prefix) + 2 + Length(PNums[0]) + 1, MaxInt), '', '', Dummy) = 0) then
            ProjHit := True;
          Txt := IntToStr(StrToIntDef(PNums[0], -1));       // "01" = "1"
          if NumSeen.IndexOf(Txt) >= 0 then
          begin
            ProjHit := True;
            Dup := True;
          end
          else
            NumSeen.Add(Txt);
        end;
        { mit Dateien ohne Zahl, oder alle mit Zahl, aber eine Zahl mehrmals
          und mindestens zwei verschiedene ("MyTrack 1 - Drums", "MyTrack 1 -
          Bass", "MyTrack 2 - Synth"): Spurnummern wiederholen sich nie }
        if PlainDash and NumNoDash then ProjHit := True;
        { Trenner nach der Zahl allein reicht nicht: Reaper "MyTrack 01 -
          Kick", "MyTrack 02 - Bass" ... neben "MyTrack - Master" sind
          Spurnummern. Erst mit nur einer Zahl oder mindestens zwei Spuren
          ohne Zahl ist es ein zweites Projekt. }
        if SepHit and ((NNum = 1) or (NPlainStem >= 2)) then ProjHit := True;
        if ((NNum > 0) and (NPlain > 0) and (ProjHit or (NNum = 1))) or
           (Dup and (NumSeen.Count >= 2)) or DashDup then
        begin
          Skip('zwei Projekte im Ordner? „' + Prefix + '“ und „' + Prefix + ' <Zahl>“');
          Continue;
        end;
      end;
      { Ordner ohne "Künstler - Titel", alle Dateien mit gemeinsamem
        Projektnamen ("Bitwig Exports\MyTrack - Drums.wav ..."): der
        Projektname ist der Songname (der Ordner ist oft nur ein Sammelordner) }
      PrefixNamed := False;
      if (Artist = '') and (Prefix <> '') and (Prefix <> NormDir) and (Prefix <> NormName) and
         not PrefixGeneric(Prefix) then
      begin
        Txt := OrigPrefix(ExtractFileNameOnly(Files[0]), Length(Prefix) - Length(StringReplace(Prefix, ' ', '', [rfReplaceAll])) + 1);
        if Txt <> '' then
        begin
          DirName := Txt;
          SplitArtistTitle(DirName, Artist, Title);
          NormName := DawNormalize(DirName);
          NormTitle := DawNormalize(Title);
          if Length(NormTitle) < 3 then NormTitle := '';
          NormAT := DawNormalize(Artist + ' ' + Title);
          PrefixNamed := True;
        end;
      end;
      { Name vom Ordner über dem gezogenen ("Musik\Export" gezogen): nur
        mit "Künstler - Titel" oder Projektnamen in den Dateien, sonst
        hiesse der Song z. B. "Musik" }
      if Above and (Artist = '') and not PrefixNamed then
      begin
        Skip('kein Songname (nur „Stems“, „Export“ oder Datum)');
        Continue;
      end;
      SetLength(Roles, Files.Count);
      Cleans.Clear;
      Why := '';
      for i := 0 to Files.Count - 1 do
      begin
        if IsTitleFile(Norms[i]) then
        begin
          Roles[i] := 0;                               // ganzer Song: Master-Kandidat
          Cleans.Add('');
          { Titel ist selbst ein Spurname ("Artist - Voices\Voices.wav"):
            Master oder Vocals? Nicht raten. }
          if (NormTitle <> '') and Cfg.IsTrackName(NormTitle) and
             (Norms[i] = NormTitle) then
            Why := ExtractFileName(Files[i]) + ' kann Master oder Spur sein';
        end
        else
        begin
          Roles[i] := Cfg.ClassifyEx(ExtractFileNameOnly(Files[i]), Prefix, NormDir, Txt);
          Cleans.Add(Txt);
        end;
        if (Roles[i] = DAW_UNKNOWN) and not (Cfg.UnknownMode in [dumOther, dumIgnore]) then
          Why := ExtractFileName(Files[i]) + ' ist kein bekannter Spurname';
        if Roles[i] = DAW_VERSION then
          Why := ExtractFileName(Files[i]) + ' ist eine andere Fassung oder Kopie';
        if Roles[i] = DAW_MIXED then
          Why := ExtractFileName(Files[i]) + ' nennt mehrere Spurarten';
        if (Roles[i] = DAW_UNKNOWN) and (Cfg.UnknownMode = dumOther) then Roles[i] := 3;
        if (Roles[i] = DAW_UNKNOWN) and (Cfg.UnknownMode = dumIgnore) then Roles[i] := DAW_IGNORE;
      end;
      if Why <> '' then begin Skip(Why); Continue; end;

      { 4. geteilte Spuren (links/rechts, dry/wet) }
      Sorted.Clear;
      for i := 0 to Cleans.Count - 1 do Sorted.Add(DawStripTail(Cleans[i]));
      Txt := SplitPair;
      if Txt <> '' then
      begin
        Skip('Spur „' + Txt + '“ ist geteilt (links/rechts oder dry/wet)');
        Continue;
      end;

      { 5. zählen: Stems, Master, Summen, Doppel, Sammel- neben Einzelspuren }
      Distinct := 0; NMaster := 0; NSum := 0; NNumbered := 0; NStems := 0;
      for r := 1 to ROLE_COUNT - 1 do
      begin
        Seen[r] := False; HasGroup[r] := False; HasPart[r] := False;
        HasBus[r] := False; RoleFiles[r] := 0; GroupKey[r] := '';
      end;
      Same.Clear;
      Nums.Clear;
      OtherTxt.Clear;
      NExact := 0;
      for i := 0 to Files.Count - 1 do
      begin
        r := Roles[i];
        if (r = 0) and ((Norms[i] = NormDir) or (Norms[i] = NormName) or (Norms[i] = NormAT)) then
          Inc(NExact);
        if r = 0 then Inc(NMaster)
        else if r = DAW_SUM then Inc(NSum)
        else if r >= 1 then
        begin
          Inc(NStems);
          Inc(RoleFiles[r]);
          if not Seen[r] then begin Seen[r] := True; Inc(Distinct); end;
          Txt := TailLess(Cleans[i]);                  // "vox dbl 2" -> "vox"
          { nur eine Nummer am Ende ("bv 2"), kein anderer Zusatz }
          Numbered := (Txt <> Cleans[i]) and (DawStripTail(Cleans[i]) = Txt);
          if Numbered then Inc(NNumbered);
          Base := Canon(Txt);                          // "vocals" = "vox"
          if r = 3 then OtherTxt.Add(Txt);
          { gleiche Nummer zweimal ("BV 1" und "BV 01") }
          if Numbered then
          begin
            Num := StrToIntDef(Copy(Cleans[i], LastDelimiter(' ', Cleans[i]) + 1, MaxInt), -1);
            if Nums.IndexOf(Base + '#' + IntToStr(Num)) >= 0 then
              Why := 'Spur „' + Cleans[i] + '“ ist mehrfach da'
            else
              Nums.Add(Base + '#' + IntToStr(Num));
          end;
          { dieselbe Spur zweimal: erlaubt nur als nummerierte Reihe
            ("BV 1", "BV 2"), nicht "Bass" + "Bass 2" oder "Vox" + "Vox Dbl" }
          j := Same.IndexOf(Base);
          if j >= 0 then
          begin
            if not Numbered or (Same.Objects[j] = nil) then
              Why := 'Spur „' + Base + '“ ist mehrfach da';
          end
          else if Numbered then
            Same.AddObject(Base, TObject(PtrInt(1)))
          else
            Same.AddObject(Base, nil);
          if Pos('|' + Txt + '|', NEUTRAL_NAMES) > 0 then
            { Rest und Effekte ("Other", "Returns") zählen weder als
              Sammel- noch als Einzelspur }
          else if (Pos('|' + Txt + '|', GROUP_NAMES) > 0) or Cfg.Has(Txt, DW_BUS) then
          begin
            HasGroup[r] := True;
            { Sammelspur nummeriert ("Vocals 1", "Vocals 2"): Teile oder Fassungen? }
            if Numbered and (j >= 0) then
              Why := 'Sammelspur „' + Txt + '“ ist mehrfach nummeriert';
            { zwei verschiedene Sammelspuren einer Rolle: nur Drums und
              Percussion (Bitwig) gehören sicher nicht ineinander }
            if GroupKey[r] = '' then
              GroupKey[r] := Base
            else if (GroupKey[r] <> Base) and
                    not (((GroupKey[r] = 'drum') and (Base = 'perc')) or
                         ((GroupKey[r] = 'perc') and (Base = 'drum'))) then
              Why := ROLE_NAMES[r] + ' hat zwei Sammelspuren';
          end
          else
            HasPart[r] := True;
          if Cfg.Has(Txt, DW_BUS) then HasBus[r] := True;
        end;
      end;
      if Why <> '' then begin Skip(Why); Continue; end;
      { mehrere Master-Kandidaten ("Master" + "Premaster", "Titel" +
        "Titel (Master)", "Song 1" + "Song 2"): welcher ist fertig? Nicht raten. }
      if NMaster > 1 then
      begin
        Skip('mehrere mögliche Master-Dateien');
        Continue;
      end;
      Txt := FamilyClash(OtherTxt);
      if Txt <> '' then
      begin
        Skip('Other: „' + Txt + '“ als Sammelspur und als Einzelspuren');
        Continue;
      end;
      { Sammelspur neben Einzelteilen derselben Rolle ("Drums" + "Kick",
        "Vocals" + "Lead Vox"); Bus-Spur neben jeder anderen Spur der Rolle.
        Zwei Sammelspuren sind erlaubt (Bitwig: Drums und Percussion). }
      for r := 1 to ROLE_COUNT - 1 do
        if (HasGroup[r] and HasPart[r]) or (HasBus[r] and (RoleFiles[r] > 1)) then
          Why := ROLE_NAMES[r] + ' als Sammelspur und als Einzelspuren';
      if Why <> '' then begin Skip(Why); Continue; end;
      if (NSum > 0) and (Distinct < 4) then
      begin
        Skip('Instrumental/Acapella ohne alle vier Einzelstems');
        Continue;
      end;
      { Mindestzahl der Stems }
      if (Distinct < 3) or ((Artist = '') and (NMaster = 0) and (Distinct < 4)) then
      begin
        if (Distinct >= 2) and (Log <> nil) then
          Skip(Format('nur %d verschiedene Stems', [Distinct]));
        Continue;
      end;
      { Sample-Ordner: ohne Master sind alle Spuren am Ende nummeriert }
      if (NMaster = 0) and (NStems > 1) and (NNumbered = NStems) then
      begin
        Skip('alle Spuren nummeriert (Sample-Ordner?)');
        Continue;
      end;

      { 6. Song anlegen }
      S := TPackSong.Create;
      try
        S.Name := StemTailLess(DirName);              // "Song (Stems)" -> Datei "Song.stem.mp4"
        if Dir = '' then
          S.SubDir := ''
        else
          S.SubDir := ExtractFilePath(ExcludeTrailingPathDelimiter(Dir));
        { gleicher Songname wie ein anderer Ordner: wird nach der Suche
          geprüft (dann beide weglassen, nicht raten, welcher gilt) }
        Done.AddObject(UTF8LowerCase(S.SubDir + S.Name), S);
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
          begin
            Txt := DawNormalize(ExtractFileNameOnly(Masters[i]));
            if (Txt = NormDir) or (Txt = NormName) or (Txt = NormAT) then begin j := i; Break; end;
          end;
          S.Files[0] := Masters[j];
          if Log <> nil then
            for i := 0 to Masters.Count - 1 do
              if i <> j then
                Log.Add(Format('  %s: zweiter Master %s wird nicht verwendet',
                  [DirName, ExtractFileName(Masters[i])]));
        end;
        { Zuordnung als Text: "Other = Guitar + Piano + Other", ohne den
          gemeinsamen Projektnamen ("MyTrack - Keys" -> "Keys"), damit die
          Statusspalte nicht abgekürzt wird }
        Txt := '';
        for r := 1 to ROLE_COUNT - 1 do
          if S.RoleFileCount(r) > 1 then
          begin
            if Txt <> '' then Txt := Txt + '; ';
            Txt := Txt + ROLE_NAMES[r] + ' = ' + InfoName(S.Files[r]);
            for i := 0 to S.More[r].Count - 1 do
              Txt := Txt + ' + ' + InfoName(S.More[r][i]);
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
        Found.Add(S);
        S := nil;
      finally
        if S <> nil then
        begin
          j := Done.IndexOfObject(S);                  // nur bei einer Ausnahme noch gesetzt
          if j >= 0 then Done.Delete(j);
          S.Free;
        end;
      end;
    end;

    { 7. zwei Ordner ergeben denselben Songnamen ("Song\Stems" und
      "Song\Export", "Song" und "Song (Stems)"): die Dateien würden sich
      überschreiben, keiner wird gepackt }
    for i := 0 to Found.Count - 1 do
    begin
      S := TPackSong(Found[i]);
      j := Done.IndexOf(UTF8LowerCase(S.SubDir + S.Name));
      if ((j > 0) and (Done[j - 1] = Done[j])) or
         ((j >= 0) and (j < Done.Count - 1) and (Done[j + 1] = Done[j])) then
      begin
        if Log <> nil then
          Log.Add(Format('  %s: gleicher Songname wie ein anderer Ordner, Ordner wird übersprungen',
            [S.Name]));
        S.Free;
      end
      else
      begin
        Songs.Add(S);
        Inc(Result);
      end;
    end;
    Found.Clear;                                       // alle übergeben oder freigegeben
    S := nil;
  finally
    for i := 0 to Found.Count - 1 do TObject(Found[i]).Free;  // nur nach einer Ausnahme
    Nums.Free;
    Found.Free;
    OtherTxt.Free;
    PNums.Free;
    NumSeen.Free;
    Names.Free;
    Paths.Free;
    Dirs.Free;
    Files.Free;
    Norms.Free;
    Cleans.Free;
    Masters.Free;
    Seen2.Free;
    Same.Free;
    Sorted.Free;
    Done.Free;
  end;
end;

{ DawVorrang
  Prinzip: Menge der Dateien der bisherigen Songs (Old) und der DAW-Songs
  (Daw, mit More). Vorrang, wenn Daw eine Datei hat, die Old nicht
  verwendet (Spur ginge verloren), und jede Datei von Old auch in Daw
  vorkommt. Beispiel: Old nimmt nur "Song - Synth" als Other, Daw mischt
  "Song - Keys" + "Song - Pads" + "Song - Synth" -> Vorrang. }
function DawVorrang(OldSongs, DawSongs: TList): Boolean;
var
  OldF, DawF, StemF: TStringList;     // Dateien bisher / DAW (alle) / DAW nur Stems
  OldStem: TStringList;               // Dateien bisher, nur Stems (ohne Master)
  i, r, k, d: Integer;
  S, D2: TPackSong;
  Lost, Found: Boolean;
  T: TStringList;

  function Key(const F: string): string;
  begin
    Result := UTF8LowerCase(ExpandFileName(F));
  end;

  { Liegt eine Datei "... Other" mit weiteren Dateien in Other? Dann
    enthält "Other" wohl schon Keys/Synth (4-Stem-Trennung) -> kein Vorrang }
  function OtherMixed(X: TPackSong): Boolean;
  var
    m: Integer;
    N: string;
  begin
    Result := False;
    if (X.More[3] = nil) or (X.More[3].Count = 0) then Exit;
    for m := -1 to X.More[3].Count - 1 do
    begin
      if m < 0 then N := X.Files[3] else N := X.More[3][m];
      SplitWords(DawNormalize(ExtractFileNameOnly(N)), T);
      if (T.Count > 0) and ((T[T.Count - 1] = 'other') or (T[T.Count - 1] = 'others')) then
        Exit(True);
    end;
  end;

begin
  Result := False;
  if (OldSongs = nil) or (DawSongs = nil) or (DawSongs.Count = 0) or (OldSongs.Count = 0) then Exit;
  OldF := TStringList.Create;
  DawF := TStringList.Create;
  StemF := TStringList.Create;
  OldStem := TStringList.Create;
  T := TStringList.Create;
  try
    OldF.CaseSensitive := True; OldF.Sorted := True; OldF.Duplicates := dupIgnore;
    DawF.CaseSensitive := True; DawF.Sorted := True; DawF.Duplicates := dupIgnore;
    StemF.CaseSensitive := True; StemF.Sorted := True; StemF.Duplicates := dupIgnore;
    OldStem.CaseSensitive := True; OldStem.Sorted := True; OldStem.Duplicates := dupIgnore;
    for i := 0 to OldSongs.Count - 1 do
    begin
      S := TPackSong(OldSongs[i]);
      for r := 0 to ROLE_COUNT - 1 do
        if S.Files[r] <> '' then
        begin
          OldF.Add(Key(S.Files[r]));
          if r > 0 then OldStem.Add(Key(S.Files[r]));
        end;
    end;
    for i := 0 to DawSongs.Count - 1 do
    begin
      S := TPackSong(DawSongs[i]);
      if OtherMixed(S) then Exit;
      for r := 0 to ROLE_COUNT - 1 do
      begin
        if S.Files[r] <> '' then DawF.Add(Key(S.Files[r]));
        if (r > 0) and (S.Files[r] <> '') then StemF.Add(Key(S.Files[r]));
        if S.More[r] <> nil then
          for k := 0 to S.More[r].Count - 1 do
          begin
            DawF.Add(Key(S.More[r][k]));
            if r > 0 then StemF.Add(Key(S.More[r][k]));
          end;
      end;
    end;
    { liegengebliebene Spur: ein Stem der DAW-Erkennung, den die bisherige
      nicht nimmt (ein Master zählt nicht) }
    Lost := False;
    for i := 0 to StemF.Count - 1 do
      if OldStem.IndexOf(StemF[i]) < 0 then begin Lost := True; Break; end;
    if not Lost then Exit;
    for i := 0 to OldF.Count - 1 do
      if DawF.IndexOf(OldF[i]) < 0 then Exit;     // bisheriger Song ginge verloren
    { jeder bisherige Song muss in der DAW-Erkennung gleich heissen }
    for i := 0 to OldSongs.Count - 1 do
    begin
      S := TPackSong(OldSongs[i]);
      Found := False;
      for d := 0 to DawSongs.Count - 1 do
      begin
        D2 := TPackSong(DawSongs[d]);
        for r := 1 to ROLE_COUNT - 1 do
          if (S.Files[r] <> '') and (D2.Files[r] <> '') and
             ((Key(S.Files[r]) = Key(D2.Files[r])) or
              ((D2.More[r] <> nil) and (D2.More[r].IndexOf(S.Files[r]) >= 0))) then
            Found := True;
        if Found then
        begin
          { gleicher Name, oder bisher nur der Titel ("Song" im Ordner
            "Artist - Song"): der DAW-Name ist dann vollständiger }
          if (DawNormalize(StemTailLess(S.Name)) <> DawNormalize(D2.Name)) and
             ((D2.Title = '') or (DawNormalize(StemTailLess(S.Name)) <> DawNormalize(D2.Title))) then Exit;
          Break;
        end;
      end;
    end;
    Result := True;
  finally
    OldF.Free;
    DawF.Free;
    StemF.Free;
    OldStem.Free;
    T.Free;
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
    L.Add('; Beispiel / example:   [Vocals]  Woerter=Lead Singer, Shouts');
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
    L.Add('; Master file (otherwise the master is mixed from all tracks)');
    L.Add('[Master]');
    L.Add('Woerter=');
    L.Add('');
    L.Add('; Spuren, die nicht in die Stem-Datei sollen (z. B. Klick)');
    L.Add('; Tracks to leave out of the stem file (e.g. click)');
    L.Add('[Ignorieren]');
    L.Add('Woerter=');
    L.Add('');
    L.Add('[Einstellungen]');
    L.Add('; Unbekannte Spurnamen: Ueberspringen (Ordner nicht packen, sicher),');
    L.Add('; Other (zu Other mischen) oder Ignorieren (Datei weglassen)');
    L.Add('; Unknown track names: Ueberspringen = skip the folder (safe),');
    L.Add('; Other = mix into Other, Ignorieren = leave the file out');
    L.Add('Unbekannt=Ueberspringen');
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
