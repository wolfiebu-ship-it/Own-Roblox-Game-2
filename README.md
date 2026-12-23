# ABWÄRTS – Hotel Morgenrot

Ein Koop-Horrorspiel für Roblox mit **bis zu 6 Spielern**.

Ihr trefft euch in der Lobby des verlassenen Hotels Morgenrot (geschlossen seit 1987).
Zusammen steigt ihr in einen der beiden Messing-Aufzüge. Der Aufzug fährt nur **abwärts**.
Auf jeder Etage müsst ihr Aufgaben erledigen, damit er weiterfährt. Dabei jagen euch Monster.

## Ablauf

1. **Lobby**: Geht zusammen in einen Aufzug (max. 6 Personen). Der Countdown läuft 20 s, oder nur 5 s, wenn der Aufzug voll ist.
2. **Etagen**: Jede Runde wird die Etage neu und zufällig erzeugt.

   | Etage | Name | Aufgaben | Monster |
   |---|---|---|---|
   | B1 | Hotelkeller | Sicherungen, Generator | Der Bleiche |
   | B2 | Wäscherei | Sicherungen, Ventile | Der Bleiche, Das Flackern |
   | B3 | Krankenstation | Sicherungen, Generator | 2× Die Puppe, Das Flackern |
   | B4 | Der Schlund | Sicherungen, Ventile, Generator | Der Lauscher, Der Bleiche, Das Flackern |

3. **Abfahrt**: Sind alle Aufgaben erledigt, fährt der Aufzug nach 30 Sekunden ab. Wer dann nicht drin ist, bleibt zurück.
4. Nach B4 fährt der Aufzug nach oben: **ENTKOMMEN**.
   Wer stirbt, schaut den anderen zu und steht bei der nächsten Fahrt wieder im Aufzug.
   Sterben alle, ist die Runde verloren.

## Aufgaben

- **Sicherungen** suchen und in den Kasten neben dem Aufzug stecken.
- **Generator** starten (E gedrückt halten). Achtung: Er ist laut und lockt Monster an.
- **Ventile** zudrehen (E gedrückt halten), bevor der Dampfdruck steigt.
- Nebenbei: Batterien für die Taschenlampe und Notizen mit der Geschichte des Hotels.

## Monster

- **Der Bleiche**: Ein großer, dürrer Mann ohne Gesicht. Er sieht dich früher, wenn deine Lampe an ist.
  Versteck dich im Schrank, aber nicht, während er zuschaut.
- **Die Puppe**: Bewegt sich nur, wenn niemand hinschaut. Schaut sie an!
- **Der Lauscher**: Blind, hört aber alles. Schleichen (C) ist lautlos.
- **Das Flackern**: Wenn das Licht flackert, sofort in einen Schrank!

## Steuerung

| Taste | Aktion |
|---|---|
| WASD | Laufen |
| Shift | Sprinten (Ausdauer) |
| C | Schleichen |
| F | Taschenlampe (Batterie) |
| E | Benutzen / Verstecken |
| Q / E (tot) | Anderen Spielern zuschauen |

## In Roblox Studio öffnen

Du brauchst [Rojo](https://rojo.space) (Version 7).

```bash
rojo build -o Abwaerts.rbxlx
```

Öffne `Abwaerts.rbxlx` in Roblox Studio. Alternativ kannst du `rojo serve` starten und das Rojo-Plugin in Studio verbinden.

Danach:

1. **Spieleinstellungen → Sicherheit**: „Studio-Zugriff auf API-Dienste“ einschalten (für die Bestenliste).
2. **Veröffentlichen → Spieleinstellungen → Orte**: maximale Spielerzahl pro Server auf mindestens **12** stellen (2 Aufzüge × 6).
3. Zum Testen mit mehreren Spielern: Reiter **Test → Server & Clients** mit 2–6 Spielern starten.

Lobby und Etagen werden beim Start per Skript gebaut. Du musst nichts von Hand platzieren.

## Sounds

In `src/shared/Sounds.lua` stehen alle Geräusche mit leerer `Id`.
Lade eigene Sounds hoch (Creator Hub → Audio) und trage die `rbxassetid://…` dort ein.
Ohne IDs läuft das Spiel trotzdem, nur eben still.

## Projektaufbau

```
src/shared/          Konfiguration, Farben, Notizen, Remotes
src/shared/Build/    Lobby, Aufzug, Etagen-Generator, Möbel, Monster-Modelle
src/server/          Lobby, Runden, Spieler, Türen, Monster-KI
src/client/          HUD, Steuerung, Atmosphäre, Jumpscares, Monster-Animation
tools/               Vorschau-Renderer (Lune + Blender)
screenshots/         Vorschaubilder
```
