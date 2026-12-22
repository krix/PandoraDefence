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

## Aufbau

| Ort | Inhalt |
| --- | --- |
| `scripts/defs.gd` | Alle Werte: Türme, Gegner, Gaben, Plagen, Wellen. Hier wird ausbalanciert. |
| `scripts/sim.gd` | Spielregeln, ohne Grafik lauffähig |
| `scripts/game.gd` | Darstellung und Eingabe |
| `scripts/ui.gd` | Oberfläche |
| `scripts/models.gd`, `scripts/looks.gd` | Setzt Figuren zusammen, Farben und Oberflächen |
| `scripts/stage.gd` | Insel, Meer, Licht, Gewitter und Grafikstufen |
| `scripts/fx.gd`, `shaders/` | Kampfeffekte und Shader |
| `tools/make_audio.py` | Erzeugt Musik und Geräusche |
| `art/` | Baut die 3D-Modelle in `assets/models`: erst `build_models.py` mit Blender (`bpy`), dann `pack_models.gd` mit Godot |

## Prüfen

    godot --headless -s tests/test_rules.gd     # Spielregeln
    godot -s tests/test_input.gd                # Maus und Tastatur
    tools/balance.sh 12                         # Bots spielen ganze Läufe
    tools/tour.sh /tmp/bilder 1 7               # Bilder aus Welle 7

## Lizenzen

Musik, Geräusche und Figuren sind selbst erzeugt. Die Schriften Cinzel und Alegreya Sans stehen unter der SIL Open Font License, siehe `assets/fonts`. Die Körper der Figuren in `assets/models` beruhen auf dem Grundmodell von MakeHuman (CC0, gemeinfrei), alles andere daran ist selbst erzeugt.
