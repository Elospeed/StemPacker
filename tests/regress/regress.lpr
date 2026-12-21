{ ============================================================================
  regress.lpr  -  Regressionstest Erkennung und ffmpeg-Aufruf (StemPacker)

  Zweck   : Beweist, dass Änderungen das bisherige Verhalten nicht
            verändern. Legt Testordner mit leeren Dateien an (alle
            bisherigen Benennungen), lässt DetectLayout, FindSongs und
            BuildPackArgs darüber laufen und schreibt alles als Text.
  Benutzung:
            fpc -Fu../../src -Fu<lazutils> regress.lpr
            ./regress > ist.txt ; diff erwartet.txt ist.txt
            Keine Abweichung = altes Verhalten unverändert.
  Versionen:
    0.5  (21.12.2026)  Erste Version (Stand 0.4 als Erwartung)
  ============================================================================ }
program regress;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, FileUtil, LazFileUtils, packmatch, packjob, packdetect;

var
  Root: string;                                    // Wurzel der Testordner

{ leere Datei anlegen (Unterordner werden erzeugt) }
procedure Touch(const Rel: string);
var F: TFileStream;
begin
  ForceDirectories(ExtractFilePath(Root + Rel));
  F := TFileStream.Create(Root + Rel, fmCreate);
  F.Free;
end;

{ Pfade ohne Testwurzel ausgeben, damit die Ausgabe vergleichbar bleibt }
function NoRoot(const S: string): string;
begin
  Result := StringReplace(S, Root, '<ROOT>/', [rfReplaceAll]);
end;

{ Einen Fall durchspielen: Erkennung, Songs, ffmpeg-Parameter }
procedure RunCase(const Name: string);
const
  KINDS: array[TDetectKind] of string = ('none', 'words', 'numbers', 'dvd');
var
  D: TDetectResult;
  Songs: TList;
  i, r, f: Integer;
  S: TPackSong;
  Opt: TPackOptions;
  Args: TStringList;
  Tags: TSrcTags;
  Why: string;
begin
  WriteLn('=== ', Name);
  D := DetectLayout(Root + Name);
  WriteLn('kind=', KINDS[D.Kind], ' songs=', D.Songs, ' complete=', D.Complete,
    ' masters=', D.Masters, ' mix=', D.Rules.MixMaster, ' sub=', D.Rules.SubFolders);
  for r := 0 to ROLE_COUNT - 1 do
    WriteLn('  role', r, ' folder=', NoRoot(D.Rules.Folders[r]), ' pattern=', D.Rules.Patterns[r]);
  if D.Kind = dkNone then Exit;
  Songs := TList.Create;
  Args := TStringList.Create;
  try
    FindSongs(D.Rules, Songs);
    for i := 0 to Songs.Count - 1 do
    begin
      S := TPackSong(Songs[i]);
      WriteLn('  song "', S.SubDir, S.Name, '" found=', S.FoundCount, ' stems=', S.StemCount);
      for r := 0 to ROLE_COUNT - 1 do
        WriteLn('    ', r, ': ', NoRoot(S.Files[r]));
      { drei Optionssätze: wie erkannt, still füllen, ALAC 24 }
      for f := 0 to 2 do
      begin
        Opt := Default(TPackOptions);
        Opt.AacKbps := 320;
        Opt.MixMaster := D.Rules.MixMaster;
        Opt.FillSilence := f >= 1;
        if f = 2 then Opt.Format := pfALAC24 else Opt.Format := pfAAC;
        Tags := Default(TSrcTags);
        if f = 2 then Tags.Title := 'T';
        Tags.Bpm := '128';
        WriteLn('    ready', f, '=', SongReady(S, Opt, Why), ' ', Why);
        BuildPackArgs(S, Opt, '', Root + 'out.mp4', Tags, Args);
        WriteLn('    args', f, ': ', NoRoot(StringReplace(Args.Text, LineEnding, ' | ', [rfReplaceAll])));
      end;
    end;
  finally
    FreeSongs(Songs);
    Songs.Free;
    Args.Free;
  end;
end;

const
  W: array[1..4] of string = ('drums', 'bass', 'other', 'vocals');
  BW6: array[1..6] of string = ('Vocals', 'Drums', 'Bass', 'Guitar', 'Piano', 'Other');
var
  i: Integer;
  s: string;
begin
  Root := IncludeTrailingPathDelimiter(GetTempDir) + 'stempacker-regress' + PathDelim;
  DeleteDirectory(Root, False);
  { a: Wörter mit _, Master ohne Zusatz }
  for s in ['Song A', 'Song B'] do
  begin
    Touch('a/' + s + '.wav');
    for i := 1 to 4 do Touch('a/' + s + '_' + W[i] + '.wav');
  end;
  { b: " - " mit Master "Mix", ein Song ohne Vocals }
  Touch('b/Track 1 - Mix.flac'); Touch('b/Track 1 - Drums.flac'); Touch('b/Track 1 - Bass.flac');
  Touch('b/Track 1 - Melody.flac'); Touch('b/Track 1 - Vox.flac');
  Touch('b/Track 2 - Mix.flac'); Touch('b/Track 2 - Drums.flac'); Touch('b/Track 2 - Bass.flac');
  Touch('b/Track 2 - Melody.flac');
  { c: Nummern }
  for i := 0 to 4 do Touch('c/Hello_' + IntToStr(i) + '.wav');
  for i := 0 to 4 do Touch('c/World_' + IntToStr(i) + '.wav');
  { d: 5.1-DVD, Master und Stems in eigenen Ordnern }
  Touch('d/Downmix/Intro (DOWNMIX #1).wav');
  for s in ['A', 'B', 'C', 'D'] do Touch('d/Spuren/Intro (' + s + ').wav');
  { e: UVR-Stil ohne Master }
  for i := 1 to 4 do Touch('e/1_Tune_(' + W[i] + ').wav');
  { f: Unterordner pro Album }
  for s in ['Album1/X', 'Album2/Y'] do
  begin
    Touch('f/' + s + '.mp3');
    for i := 1 to 4 do Touch('f/' + s + '_' + W[i] + '.mp3');
  end;
  { g: nichts erkennbar }
  Touch('g/foo.wav'); Touch('g/bar.wav');
  { h: Bitwig-Export, nackte Namen in Ordnern "Künstler - Titel" }
  for s in ['Artist One - Song Title', 'Zweiter - Über Ä'] do
    for i := 1 to 6 do
      Touch('h/' + s + '/' + BW6[i] + '.wav');
  { i: gemischt: alte Benennung + Bitwig-Ordner }
  Touch('i/Old.wav');
  for i := 1 to 4 do Touch('i/Old_' + W[i] + '.wav');
  for i := 1 to 3 do Touch('i/A - B/' + BW6[i] + '.wav');
  Touch('i/A - B/Other.wav');
  { j: Stems nur mit Nummer in Klammern + Master mit Zusatz }
  Touch('j/Song (1).wav'); Touch('j/Song (2).wav'); Touch('j/Song (3).wav'); Touch('j/Song (4).wav');

  { k: Bitwig mit Projektname vorne ("Proj - Drums") - die bisherige
    Erkennung findet das schon (" - " + Wort), sie gewinnt weiterhin }
  for i := 1 to 6 do Touch('k/A - S/Proj - ' + BW6[i] + '.wav');

  for s in ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k'] do RunCase(s);
  DeleteDirectory(Root, False);
end.
