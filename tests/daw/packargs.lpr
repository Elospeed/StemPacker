{ ============================================================================
  packargs.lpr  -  ffmpeg-Parameter für DAW-Song-Ordner ausgeben (Test)

  Zweck   : Für den Tontest (tontest.sh): sucht mit FindDawSongs die Songs
            in Ordner (ParamStr(1)) und schreibt pro Song die Parameter von
            BuildPackArgs (eine Zeile pro Parameter) nach <Ausgabe>/<n>.args
            (ParamStr(2)). Format AAC 320, Master mischen erlaubt, fehlende
            Stems still - wie der StemPacker im DAW-Modus.
  Versionen:
    0.5  (21.12.2026)  Erste Version
  ============================================================================ }
program packargs;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, packmatch, packjob, packdaw;

var
  Cfg: TDawConfig;
  Songs: TList;
  Args: TStringList;
  Opt: TPackOptions;
  Tags: TSrcTags;
  i: Integer;
  S: TPackSong;
  OutDir: string;
begin
  OutDir := IncludeTrailingPathDelimiter(ParamStr(2));
  Cfg := TDawConfig.Create;
  Songs := TList.Create;
  Args := TStringList.Create;
  try
    FindDawSongs(ParamStr(1), Cfg, Songs, nil);
    Opt := Default(TPackOptions);
    Opt.AacKbps := 320;
    Opt.MixMaster := True;
    Opt.FillSilence := True;
    for i := 0 to Songs.Count - 1 do
    begin
      S := TPackSong(Songs[i]);
      Tags := Default(TSrcTags);
      BuildPackArgs(S, Opt, '', OutDir + IntToStr(i) + '.mp4', Tags, Args);
      Args.SaveToFile(OutDir + IntToStr(i) + '.args');
      WriteLn(i, ': ', S.Name, ' | ', S.Info);
    end;
  finally
    FreeSongs(Songs);
    Songs.Free;
    Args.Free;
    Cfg.Free;
  end;
end.
