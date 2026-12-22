# Changelog – Elospeed StemPacker

🇬🇧 *This file is kept in German. English readers: see the [README](README.md).*

Was erledigt ist, pro Version, neueste oben.
Die technischen Hintergründe (Fehler und wie sie gelöst wurden) stehen im [Entwicklungslog](docs/ENTWICKLUNGSLOG.md).
Version 0.1 entstand als AddOn im Repository [Elospeed/StemMaker](https://github.com/Elospeed/StemMaker) (Pull Request #110) und wurde als Vor-Release `stempacker-test-1` dort veröffentlicht.

---

## Unveröffentlicht

- Anleitung (`StemPacker-User-Guide.pdf`): neuer Abschnitt „DAW exports“ und Stand 0.5.
- Projektseite: Version 0.5, DAW-Export (z. B. Bitwig) in Funktionen und FAQ.

---

## 0.5 – Stems aus Bitwig und anderen DAWs (21. Dezember 2026)

### Neu
- **DAW-Export ohne Umbenennen:** Bitwig, Ableton, FL Studio, Logic und andere DAWs exportieren Stems mit nackten Spurnamen wie `Drums.wav`, `Bass.wav`, `Vocals.wav`, `Guitar.wav`, `Piano.wav`. Liegt jeder Song in einem eigenen Ordner (z. B. `Künstler - Titel`), erkennt der StemPacker das jetzt selbst: Ordner mit allen Songs hineinziehen, fertig.
- **Künstler und Titel aus dem Ordnernamen:** Aus `Künstler - Titel` werden die Tags Künstler und Titel (hat die Master-Datei einen Titel, gilt dieser); die Datei heisst `Künstler - Titel.stem.mp4`. Ohne „Künstler - Titel“ wird der gemeinsame Projektname der Dateien (z. B. `MyTrack - Drums.wav`) zum Songnamen.
- **Mehr als vier Spuren:** Drums, Bass und Vocals werden eigene Stems, alles andere (Guitar, Piano, Keys, Synth, FX …) wird ohne Pegeländerung zu „Other“ gemischt. Mehrere Drum-Spuren (Kick, Snare, Hats …) ergeben zusammen „Drums“. Ohne Master-Datei wird der Master aus allen Spuren gemischt, fehlt ein Stem (z. B. Vocals bei einem Song ohne Gesang), bleibt seine Spur still. Ein Ordner braucht mindestens drei von Drums, Bass, Other und Vocals (alle vier ohne Master und ohne „Künstler - Titel“). Spurnummern wie `01 Kick` und ein vorangestellter Projektname stören nicht; Klick- und Metronom-Spuren werden weggelassen. Die Stems heissen in diesem Modus Drums, Bass, Other und Vox (Farben wie StemMaker).
- **Spurnamen einstellbar:** Mit dem Knopf **Spurnamen …** lassen sich eigene Wörter je Stem ergänzen (Datei `StemPacker-DAW.ini`), z. B. für die Spurnamen der eigenen DAW.
- **Lieber nicht packen als falsch mischen:** Ein Ordner wird nur gepackt, wenn jede Datei eindeutig ist. Ordner mit unbekannten Spurnamen, doppelten Spuren (`Bass` + `Bass 2`, `Vocals` + `Vox`, Kopien), links/rechts geteilten Spuren, Gruppen- neben Einzelspuren (`Drums` + `Kick`, `Keys` + `Rhodes`), zwei Spurarten in einem Namen (`Drums+Bass`), mehrdeutigen Namen (`Lead`, `Beat`, `Music`), mehreren möglichen Master-Dateien, zwei Projekten im selben Ordner (`Song - Drums` neben `Song 2 - Synth`) oder anderen Fassungen (Remix, Radio Edit) sowie Sample-, Kit- und Album-Ordner werden übersprungen; die Statuszeile zeigt ihre Zahl, der Grund steht im Log. Instrumental und Acapella werden nur neben allen vier Einzelstems akzeptiert (und dann nicht eingemischt). Deutsche Spurnamen (Schlagzeug, Gitarre, Klavier, Gesang, Chor …) werden erkannt, „(Stems)“ am Ende des Ordnernamens gehört weder zum Titel noch zum Dateinamen, ein Unterordner `Stems` oder `Export` bekommt den Namen des Ordners darüber. Ergeben zwei Ordner denselben Songnamen, wird keiner gepackt (sonst würde eine Datei die andere überschreiben). Return-Spuren aus Ableton (`A-Reverb`) kommen zu „Other“. Bitwig-Exporte mit Projektnamen im Dateinamen (`Song - Keys`, `Song - Pads` …), bei denen die bisherige Erkennung Spuren liegen liesse, laufen über die DAW-Erkennung, damit keine Spur verloren geht.

### Behoben
- Die Frage „Ordner jetzt öffnen?“ am Ende zeigt die Knöpfe jetzt in der eingestellten Sprache (vorher immer englisch „Yes/No“).
- Spalte „Dateien“ heisst jetzt „Stems“ (sie zählt die gefundenen Stems). Zähler ohne falsche Mehrzahl („Songs gefunden: 1“ statt „1 Songs gefunden“); Beschriftungen, Knöpfe und Formatauswahl sind so breit wie ihr Text (lange Übersetzungen wurden abgeschnitten); Übersetzungen in allen Sprachen überarbeitet; „Fehlende Stems mit Stille füllen“ statt „still füllen“.
- Die Fenstergrösse wird auch bei 200 % gemerkt (vorher wechselte die Höhe von Start zu Start, wenn das Fenster auf den Bildschirm verkleinert worden war).

### Unverändert
- Alles, was bisher erkannt wurde (`Song_drums`, `Song (A)`, `Song_1` …), und „Ordner und Muster selbst einstellen“ funktionieren genau wie in 0.4. Die DAW-Erkennung springt nur ein (und nur, wenn „Ordner und Muster selbst einstellen“ aus ist), wenn sonst nichts gefunden wird oder wenn die bisherige Erkennung Spuren liegen liesse und die DAW-Erkennung alle ihre Dateien mitnimmt.

### Entwicklung
- Neue Unit `src/packdaw.pas` (Erkennung und Zuordnung), `TPackSong` mit weiteren Dateien pro Stem, Künstler und Titel; `BuildPackArgs` mischt mehrere Dateien mit `amix normalize=0`.
- Tests: `tests/regress` (bisherige Erkennung und ffmpeg-Parameter unverändert gegenüber 0.4), `tests/daw` (Zuordnung der Spurnamen, Song-Ordner, über 550 Ordner-Fälle in `faelle.txt`, Tontest mit Nulltest).

---

## 0.4 – Linux hell oder dunkel (21. November 2026)

### Neu
- **Linux:** Mit StemMaker 2.5 unter Linux ist der StemPacker hell oder dunkel wie StemMaker, die Titelleiste ebenso.

---

## 0.3.1 – Hell oder dunkel, Hilfe (15. November 2026)

### Neu
- **Hell oder dunkel:** Der StemPacker folgt der StemMaker-Einstellung „Design“ (Automatisch wie Windows, Hell, Dunkel), ohne StemMaker dem Windows-„Standard-App-Modus“. Im dunklen Design sind Titelleiste, Listen, Knöpfe und Menüs dunkel (Windows 10 ab 1809 oder Windows 11; unter Linux hell). Umgesetzt mit der Bibliothek metadarkstyle wie in StemMaker.
- **Hilfe:** Der Knopf **?** und die Taste **F1** öffnen das StemPacker-Kapitel der bebilderten Anleitung, aus dem Ordner `hilfe\` von StemMaker oder sonst online. Dieselbe Version steckt in StemMaker 2.4.
- **StemPlayer 1.8.6 im ZIP** (aus StemMaker 2.4): ebenfalls mit dunkler Titelleiste und Hilfe auf F1.

### Entwicklung
- `src/upackdesign.pas`, `src/uhilfe.pas` und `src/uwine.pas` neu (Kopien aus StemMaker), `src/ustatusdraw.pas` mit dunklen Farben auf Stand StemMaker 2.4. metadarkstyle unverändert in `src/darkstyle/` (LGPL mit Ausnahme für das Linken, siehe README). Quelltext ausführlich dokumentiert.

## 0.3 – Einfach-Modus und neun Sprachen (7. November 2026)

### Neu
- **Einfach-Modus:** Ordner aufs Fenster ziehen oder „Ordner wählen …“ klicken. Der StemPacker erkennt die Benennung der Dateien selbst und zeigt gleich die Songs: Wörter wie `Song_drums`, `Song - Bass`, `Song (Vocals)` oder `Song [Other]` (auch `vox`, `melody`, `instruments` …), Nummern `Song_1` bis `_4` mit Master `_0`, und 5.1-DVD `Song (A)` bis `(D)` mit `(DOWNMIX #1)`. Master und Stems dürfen in verschiedenen Unterordnern liegen. Gibt es keinen Master, wird er aus den Stems gemischt. Was erkannt wurde, steht unter dem Ablagefeld.
- **Ordner und Muster selbst einstellen:** die bisherigen fünf Zeilen mit Ordner, Namensmuster, Stem-Name und Farbe gibt es weiter, mit einem Haken. Wird nichts erkannt, gehen sie von selbst auf.
- **Neun Sprachen wie StemMaker:** neu Französisch, Portugiesisch (Brasilien), Italienisch, Japanisch, Niederländisch und Polnisch.
- Der mitgelieferte StemPlayer kommt jetzt aus StemMaker 2.2 und spricht damit auch die neuen Sprachen.

---

## 0.2 – erste öffentliche Version (4. November 2026)

### Neu
- **Fehlt ein Stem, steht der gesuchte Dateiname in der Liste**, z. B. `fehlt: Stem 2 „Hallo (B)“`. Gibt es im selben Ordner eine ähnlich heissende Datei (andere Leerzeichen, Satzzeichen, Apostroph, Gross-/Kleinschreibung oder ein Name, der den Songnamen enthält), zeigt die Liste sie als `ähnlich: „…“`. Die Einzelheiten mit vollem Pfad stehen im Log.
- **Längenprüfung:** vor dem Packen vergleicht der StemPacker die Länge jeder Spur mit dem Master (beim Mischen mit der längsten Spur). Weicht eine um mehr als 0,5 s ab, wird trotzdem gepackt, aber die Liste zeigt z. B. `fertig, Achtung: Stem 2 ist 1,3 s kürzer als der Master`, und die Zusammenfassung am Ende nennt die Anzahl.
- **Info-Knopf** mit Version, Projektseite und Dank an Cuiusquemodi.
- **Ganzer Status in der Fusszeile:** ein Klick auf einen Song zeigt seine ganze Meldung unten im Fenster (die Spalte Status ist dafür breiter, aber lange Meldungen passen nicht immer hinein).

### Doku
- Häufige Fragen in README, LIESMICH und auf der Projektseite: Stem-Dateien laden in Traktor nur in Stem-Decks, nicht in Track-Decks (auch die von Native Instruments).
- Danke-Abschnitt: Cuiusquemodi hat die Idee gehabt und die Testversion mit 178 Songs in Traktor Pro 4 geprüft.

## 0.1 – erste Testversion (1. November 2026)

### Neu
- **Fertige Spuren zu Traktor-Stem-Dateien, ohne KI:** pro Song ein Master und bis zu vier Stems (z. B. aus der DAW, von 5.1-DVDs oder aus einem anderen Trennprogramm) werden zu einer Datei `<Song>.stem.mp4`.
- **Im Stapel:** „Songs suchen“ findet alle Songs in den gewählten Ordnern, „Alle packen“ packt sie nacheinander.
- **Ordner und Namensmuster je Spur:** der Stern `*` steht für den Songnamen, z. B. `* (DOWNMIX #1)` für den Master und `* (A)` bis `* (D)` für die Stems. Ein leerer Ordner heisst „wie die Zeile darüber“. Unterordner auf Wunsch.
- **Vorlagen:** 5.1-DVD, DAW-Export (`*_drums` …), Nummern, Eigene.
- **Eigene Stem-Namen und Farben**, die Traktor direkt anzeigt.
- **Tags und Cover vom Master** (Titel, Interpret, Album, BPM, Tonart, Label, ISRC …), ohne Titel wird der Songname genommen. Cover auf Wunsch aus dem Ordner (`<Song>.jpg`, `cover.jpg`, `folder.jpg` …).
- **Formate:** AAC 320 kbit/s wie Traktor, ALAC verlustfrei 16 Bit / 44,1 kHz und ALAC 24 Bit mit der Original-Abtastrate (Test, in Traktor noch nicht geprüft).
- **Master aus den Stems mischen** für Songs ohne fertigen Master, **fehlende Stems still füllen**, **vorhandene überschreiben** oder überspringen.
- Log `logs\StemPacker.log`, Einstellungen in `StemPacker.ini`.
- Deutsch, Englisch, Spanisch. Fenster für 100 bis 200 % Windows-Skalierung.

### Download-ZIP
- Mit `ffmpeg.exe` (LGPL), englischer Anleitung `StemPacker-User-Guide.pdf`, Beispielordner `Example\` und dem StemPlayer aus StemMaker zum Anhören der fertigen Dateien.
