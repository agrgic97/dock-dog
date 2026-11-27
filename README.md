# 🐾 DockDog — Dein Pixel-Hund fürs macOS-Dock

Eine native macOS-Desktop-Anwendung (Swift + AppKit + SwiftUI), die einen messerscharfen 4x-Retina-Hund (wahlweise im **Ultra-Scharf-HD-Vektorstil** oder als **Retro-Pixel-Art**) direkt auf deinem **Mac-Dock** entlanglaufen lässt und mit witzigen Animationen auf deine Aktionen am Mac reagiert — ganz ohne aufdringliche Systemberechtigungen.

## 🚀 Schnellstart

Die fertige App liegt direkt im Projektordner bereit:

```bash
open /Users/toni/ws/privat/dock-dog/DockDog.app
```

*(Oder einfach im Finder doppelt auf `DockDog.app` klicken!)*

Neu bauen bei Änderungen am Quellcode:

```bash
cd /Users/toni/ws/privat/dock-dog
./build-app.sh
```

---

## 🐕 Die 12 wählbaren Hunderassen

1. **Barni (Welsh Corgi)** — Kurze Beine, große Ohren, riesiges Ego. Flitzt unermüdlich übers Dock.
2. **Waldi (Rauhaardackel)** — Extralang und furchtlos: Verteidigt dein Dock gegen jede Mail-App.
3. **Mochi (Shiba Inu)** — Kringelschwanz & Diva-Charakter, heult dramatisch bei `⌘Q`.
4. **Pünktchen (Dalmatiner)** — Höchste Sprungkraft beim Fenster-Schnappen & Ballfangen.
5. **Moppel (Mops)** — Gemütlichster Schnarcher mit Kulleraugen und großem Appetit.
6. **Goldi (Golden Retriever)** — Sonniger Apportier-Champion mit gefiederter Fahnenrute.
7. **Koda (Siberian Husky)** — Arktische Wolfsmaske, eisblaue Augen und legendäre Heul-Arien.
8. **Bella (Französische Bulldogge)** — Edles Blau-Grau, weiße Brust und große runde Fledermausohren.
9. **Flocke (Zwergpudel)** — Flauschige Lockenkrone und Pompon-Schwänzchen, tänzelt übers Dock.
10. **Rex (Deutscher Schäferhund)** — Pflichtbewusster Dock-Kommissar mit schwarzem Rückensattel.
11. **Lotti (Border Collie)** — Blitzschnelles schwarz-weißes Code-Genie mit Knickohren und weißer Rutenspitze.
12. **Bruno (Berner Sennenhund)** — Sanfter dreifarbiger Schweizer Riese mit rostbraunen Abzeichen.

---

## 🎬 Die 15 automatischen Mac-Szenarien

Alle Szenarien passieren automatisch im Alltag **und** lassen sich im Tab **„Lustige Szenarien“** jederzeit per Klick auf **„▶ Vorführen“** sofort live testen:

| Szenario | Auslöser am Mac | Was macht der Hund? |
|---|---|---|
| 🪟 **Fenster-Schnapper** | Neues Fenster öffnen (z. B. `⌘N`) | Sprintet direkt unter das neue Fenster, geht in Lauerstellung, springt hoch und schnappt mit gefletschten Pixel-Zähnen (`💥 SCHNAPP!`) nach der Fensterkante! |
| 🏃‍♂️ **Fenster-Frisbee** | Fenster schnell hin- und herziehen | Hält das Fenster für eine Frisbee und hetzt bellend darunter her. |
| 🚀 **Dock-Begrüßung** | Neue App starten | Rennt begeistert hin, wedelt im Turbomodus und hüpft mit. |
| 🐺 **Abschieds-Wolfsheulen** | App beenden (`⌘Q`) | Setzt sich hin und heult der geschlossenen App dramatisch hinterher (`Awoooo!`). |
| 📬 **Briefträger-Alarm!** | Wechsel zu Mail, Slack, Teams, Discord, Nachrichten | Knurrt und bellt pflichtbewusst den virtuellen Postboten an. |
| 🤓 **Bug-Schnüffler** | Wechsel zu Xcode, VS Code, Cursor, Terminal | Setzt eine kleine Pixel-Nerdbrille auf, schnüffelt am Dock und kommentiert deine Bugs. |
| 🔍 **Datei-Ausbuddler** | Wechsel zum Finder | Schnüffelt am Boden und buddelt kleine Erdhügel auf der Suche nach verlorenen Dateien. |
| 🎵 **Musik-Kopfnicker** | Wechsel zu Musik / Spotify | Nickt rhythmisch mit dem Kopf zum Beat, während bunte Musiknoten (`♪ ♫`) aufsteigen. |
| 📋 **Copy-&-Paste-Apportieren** | Etwas kopieren (`⌘C`) | Fängt eine kleine Schriftrolle im Maul und trägt deine Zwischenablage stolz spazieren. |
| ⌨️ **Tipp-Marathon-Coach** | Mehrere Sekunden extrem schnell tippen | Trommelt begeistert mit den Vorderpfoten im Takt deiner Tastatur mit. |
| 🌀 **Doomscrolling-Schwindel** | Langes, heftiges Scrollen | Bekommt Spiral-Augen (`@_@`) und taumelt schwindelig. |
| 📸 **Screenshot-Photobomb** | Bildschirmfoto (`⌘⇧4` / Screenshot-App) | Setzt blitzschnell eine Sonnenbrille auf und posiert (`„Käsekuchen!!“`). |
| 💨 **Space-Schlitterpartie** | Wechsel zu einem anderen macOS-Space | Schlittert durch den Schwung mit quietschenden Pfoten übers Dock. |
| ⚡ **Ladekabel-Zoomies & Akku-Hunger** | Ladekabel anstecken / Akku < 20% | Bekommt 5 Sek. Vollgas-Zoomies mit Funken — oder bettelt bei leerem Akku vor dem roten Napf. |
| 😴 **Schlummer & Pantoffel-Dienst** | 45 Sek. Pause / nach 23 Uhr | Rollt sich schnarchend zusammen (`Zzz`) — und bringt dir spät nachts deine Pantoffeln im Maul! |

---

## 🖱 Direkte Maus-Interaktion auf dem Dock

- **Streicheln**: Fahre mit der Maus sanft über den Hund -> er wirft sich auf den Rücken und strampelt glücklich beim Bauchkraulen (`♥`)!
- **Anklicken**: Freuden-Hüpfer mit Bellen.
- **Hochziehen (Drag & Drop)**: Pack ihn mit der Maus am Nacken — seine Beinchen baumeln in der Luft, und beim Loslassen landet er wieder sanft auf dem Dock!
- **Rechtsklick auf den Hund** (oder Klick auf das `🐾`-Symbol in der Menüleiste): Schnellmenü für Tennisball, Knochen, Leckerli-Regen, Hund wechseln & Einstellungen.
- **Durchklicken (`⌥ Option`)**: Außerhalb des Hundes sind 100 % des Bildschirms klick-transparent. Steht der Hund mal direkt vor einem Dock-Icon, halte einfach **`⌥ Option`** gedrückt (oder aktiviere den **Geister-Modus**), um direkt hindurchzuklicken.
