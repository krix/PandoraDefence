# PandoraDefence

Ein 2.5D-Tower-Defence zur griechischen Mythologie, gebaut mit [Godot 4.8](https://godotengine.org). Stand: spielbarer Prototyp im Stil „Marmor und Gewitter“.

Verteidige die letzte Hoffnung in Pandoras Büchse über 15 Wellen und drei Bosse, danach auf Wunsch endlos.

## Spielidee

- **Labyrinth:** Türme und Säulen versperren Felder und lenken den Weg der Gegner. Die Karte ist in jedem Lauf anders.
- **Kombinationen:** Poseidon macht Gegner nass. Blitz überlädt sie, Kälte friert sie ein, Feuer lässt sie als Dampf explodieren. Pfeile zersplittern Gefrorene.
- **Göttergaben:** Vor jeder Welle wählst du eine von drei Gaben. Pandoras Büchse gibt dir eine zweite, bringt aber eine Plage.
- **Bosse:** Der Minotauros zertrümmert Säulen, Medusa versteinert Türme, der Hydra wachsen Köpfe nach, solange sie nicht brennt.

## Starten

Projektordner in Godot 4.8 öffnen und F5 drücken. Windows-Version bauen (Exportvorlagen müssen installiert sein):

    mkdir -p build/PandoraDefence
    godot --headless --import
    godot --headless --export-release Windows build/PandoraDefence/PandoraDefence.exe

## Tablet-Version (PWA)

Dasselbe Spiel läuft als Web-App auf Tablets, abgestimmt auf Android mit Chrome. Bauen (Web-Exportvorlagen müssen installiert sein) und am PC ausprobieren:

    python3 tools/build_web.py --serve

Nach jeder Änderung auf `main` baut GitHub die App selbst und stellt sie unter https://krix.github.io/PandoraDefence/ bereit (`.github/workflows/web.yml`). Dafür muss in den Einstellungen des Repositorys unter „Pages“ einmal „GitHub Actions“ als Quelle gewählt sein.

Der Ordner `build/web` besteht nur aus einfachen Dateien und kommt auf einen beliebigen Webspace mit HTTPS. Ohne HTTPS lässt sich die App nicht installieren. Beim ersten Start lädt sie rund 57 MB, danach startet sie ohne Internet. Eine neue Version lädt im Hintergrund und gilt ab dem nächsten Start.

- **Bedienung:** Turm antippen und den Finger auf dem Feld heben oder die Karte aufs Feld ziehen. Zwei Finger zoomen und verschieben. Die Touch-Oberfläche erscheint auf Tablets sofort, sonst bei der ersten Berührung.
- **Grafik:** Browser nutzen den einfacheren Compatibility-Renderer, also ohne Nebel und Umgebungsverdeckung. Fällt die Bildrate, senkt das Spiel die Qualität von selbst.

## Aufbau

| Ort | Inhalt |
| --- | --- |
| `scripts/defs.gd` | Alle Werte: Türme, Gegner, Gaben, Plagen, Wellen. Hier wird ausbalanciert. |
| `scripts/sim.gd` | Spielregeln, ohne Grafik lauffähig |
| `scripts/game.gd` | Darstellung und Eingabe |
| `scripts/ui.gd` | Oberfläche |
| `scripts/ui_style.gd`, `shaders/letters.gdshader` | Marmortafeln und gemeißelte Schrift. Die Bilder dafür baut `tools/make_ui.py`, die Titelschrift `tools/make_title_font.py`. |
| `scripts/models.gd`, `scripts/looks.gd` | Setzt Figuren zusammen, Farben und Oberflächen |
| `scripts/stage.gd` | Insel, Meer, Licht, Gewitter und Grafikstufen |
| `scripts/fx.gd`, `shaders/` | Kampfeffekte und Shader |
| `web/`, `scripts/web.gd` | Webseite um das Spiel, Offline-Speicher und Verbindung zum Browser |
| `tools/make_audio.py` | Erzeugt Musik und Geräusche |
| `art/` | Baut die 3D-Modelle in `assets/models`: erst `build_models.py` mit Blender (`bpy`), dann `pack_models.gd` mit Godot |
| `art/icon.py`, `tools/make_icons.py` | Rendert das App-Icon mit Blender (`bpy`) und schneidet alle Größen für Web-App und Windows zu |

## Prüfen

    godot --headless -s tests/test_rules.gd     # Spielregeln
    godot -s tests/test_input.gd                # Maus und Tastatur
    godot --rendering-driver opengl3 -s tests/test_touch.gd   # Finger
    tools/balance.sh 12                         # Bots spielen ganze Läufe
    tools/tour.sh /tmp/bilder 1 7               # Bilder aus Welle 7

## Lizenzen

Musik, Geräusche und Figuren sind selbst erzeugt. Die Schriften Cinzel (für das Relief angepasst als „Pandora Stone“), Quattrocento und Alegreya Sans stehen unter der SIL Open Font License, siehe `assets/fonts`. Die Körper der Figuren in `assets/models` beruhen auf dem Grundmodell von MakeHuman (CC0, gemeinfrei), alles andere daran ist selbst erzeugt.
