import Foundation

public enum ScenarioKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case windowSnap
    case windowChase
    case appLaunchGreet
    case appQuitHowl
    case mailmanBark
    case coderMode
    case finderSniff
    case musicGroove
    case clipboardFetch
    case turboTyping
    case dizzyScroll
    case photobomb
    case spaceSlide
    case powerZoomies
    case idleSleep

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .windowSnap: return "Fenster-Schnapper"
        case .windowChase: return "Fenster-Frisbee jagen"
        case .appLaunchGreet: return "Dock-Begrüßungskomitee"
        case .appQuitHowl: return "Abschieds-Wolfsheulen"
        case .mailmanBark: return "Briefträger-Alarm!"
        case .coderMode: return "Bug-Schnüffler (Dev-Brille)"
        case .finderSniff: return "Datei-Ausbuddler"
        case .musicGroove: return "Musik-Kopfnicker"
        case .clipboardFetch: return "Copy-&-Paste-Apportieren"
        case .turboTyping: return "Tipp-Marathon-Anfeuerung"
        case .dizzyScroll: return "Doomscrolling-Schwindel"
        case .photobomb: return "Screenshot-Photobomb"
        case .spaceSlide: return "Space-Schlitterpartie"
        case .powerZoomies: return "Ladekabel-Zoomies"
        case .idleSleep: return "Schlummer & Pantoffel-Dienst"
        }
    }

    public var emoji: String {
        switch self {
        case .windowSnap: return "🪟"
        case .windowChase: return "🏃‍♂️"
        case .appLaunchGreet: return "🚀"
        case .appQuitHowl: return "🐺"
        case .mailmanBark: return "📬"
        case .coderMode: return "🤓"
        case .finderSniff: return "🔍"
        case .musicGroove: return "🎵"
        case .clipboardFetch: return "📋"
        case .turboTyping: return "⌨️"
        case .dizzyScroll: return "🌀"
        case .photobomb: return "📸"
        case .spaceSlide: return "💨"
        case .powerZoomies: return "⚡"
        case .idleSleep: return "😴"
        }
    }

    public var triggerText: String {
        switch self {
        case .windowSnap: return "Neues App-Fenster wird geöffnet (z. B. ⌘N)"
        case .windowChase: return "Fenster wird schnell hin und her gezogen"
        case .appLaunchGreet: return "Eine App wird neu gestartet"
        case .appQuitHowl: return "Eine App wird beendet (⌘Q)"
        case .mailmanBark: return "Wechsel zu Mail, Slack, Teams, Discord oder Nachrichten"
        case .coderMode: return "Wechsel zu Terminal, Xcode, VS Code oder Cursor"
        case .finderSniff: return "Wechsel zum Finder"
        case .musicGroove: return "Wechsel zu Musik oder Spotify"
        case .clipboardFetch: return "Text oder Datei kopieren (⌘C)"
        case .turboTyping: return "Mehrere Sekunden extrem schnelles Tippen"
        case .dizzyScroll: return "Heftiges, schnelles Scrollen am Stück"
        case .photobomb: return "Bildschirmfoto (⌘⇧4 / Screenshot-App)"
        case .spaceSlide: return "Wechsel zu einem anderen macOS-Space"
        case .powerZoomies: return "Ladekabel einstecken oder niedriger Akkustand"
        case .idleSleep: return "45 Sek. Pause am Mac (oder späte Uhrzeit > 23 Uhr)"
        }
    }

    public var actionDescription: String {
        switch self {
        case .windowSnap:
            return "Sprintet direkt unter das neue Fenster, geht in Lauerstellung, springt hoch und schnappt mit kleinen Pixel-Zähnen nach der Fensterkante!"
        case .windowChase:
            return "Hält dein gezogenes Fenster für eine Frisbee und hetzt bellend auf dem Dock unter dem Fenster her."
        case .appLaunchGreet:
            return "Rennt begeistert zum neuen Programm, wedelt im Turbomodus und hüpft zur Begrüßung mit."
        case .appQuitHowl:
            return "Setzt sich hin, legt den Kopf in den Nacken und heult der geschlossenen App dramatisch hinterher."
        case .mailmanBark:
            return "Knurrt und bellt pflichtbewusst den virtuellen Postboten an, sobald E-Mails oder Chats geöffnet werden."
        case .coderMode:
            return "Setzt eine kleine Nerdbrille auf, schnüffelt am Dock entlang und kommentiert trocken deine Bugs."
        case .finderSniff:
            return "Steckt die Nase tief auf den Boden und buddelt kleine Pixel-Erdhügel auf der Suche nach verlorenen Dateien."
        case .musicGroove:
            return "Nickt rhythmisch zum Beat mit dem Kopf, während bunte Musiknoten über dem Dock tanzen."
        case .clipboardFetch:
            return "Fängt eine kleine Schriftrolle mit dem Maul auf und trägt deine Zwischenablage stolz spazieren."
        case .turboTyping:
            return "Trommelt begeistert mit den Vorderpfoten im Takt deiner Tastaturanschläge mit."
        case .dizzyScroll:
            return "Bekommt vom Zuschauen Spiral-Augen (@_@) und kugelt einmal schwindelig über den Rücken."
        case .photobomb:
            return "Setzt blitzschnell eine coole Sonnenbrille auf und wirft sich für dein Bildschirmfoto in Pose."
        case .spaceSlide:
            return "Wird vom Wisch-Schwung erfasst und schlittert mit quietschenden Pfoten über das Dock."
        case .powerZoomies:
            return "Bekommt pure Energie-Zoomies und flitzt mit Blitz-Funken im Zickzack über das gesamte Dock!"
        case .idleSleep:
            return "Gähnt, rollt sich als kleiner Kringel zusammen und schnarcht mit Zzz-Bläschen (oder bringt nachts Pantoffeln)."
        }
    }

    public var minimumCooldownSeconds: TimeInterval {
        switch self {
        case .windowSnap: return 4.0
        case .windowChase: return 8.0
        case .appLaunchGreet: return 5.0
        case .appQuitHowl: return 6.0
        case .mailmanBark: return 28.0
        case .coderMode: return 32.0
        case .finderSniff: return 26.0
        case .musicGroove: return 25.0
        case .clipboardFetch: return 5.0
        case .turboTyping: return 45.0
        case .dizzyScroll: return 40.0
        case .photobomb: return 4.0
        case .spaceSlide: return 4.0
        case .powerZoomies: return 15.0
        case .idleSleep: return 10.0
        }
    }

    public func randomSpeechLine(contextLabel: String? = nil, petName: String = "Barni") -> String {
        let label = contextLabel?.isEmpty == false ? contextLabel! : "Fenster"
        switch self {
        case .windowSnap:
            return [
                "*SCHNAPP!* Hab dich, \(label)!",
                "CHOMP! Kein Fenster entkommt mir!",
                "*Schnapp!* Fast die Ecke von \(label) erwischt!",
                "Bleib stehen, neues \(label)! *Haps!*"
            ].randomElement()!
        case .windowChase:
            return [
                "Wirf das \(label) endlich!! 🥏",
                "Links! Rechts! Ich krieg dich!!",
                "Beste Fenster-Frisbee aller Zeiten!"
            ].randomElement()!
        case .appLaunchGreet:
            return [
                "Wuff! Hallo \(label)! Spielst du mit mir?",
                "Juhu, Besuch im Dock: \(label)!",
                "*Wedel wedel* Willkommen, \(label)!"
            ].randomElement()!
        case .appQuitHowl:
            return [
                "Awooooo... Tschüss \(label)!",
                "Awooo! Komm bald wieder, \(label)...",
                "*Schnief* \(label) ist weg... Awooo!"
            ].randomElement()!
        case .mailmanBark:
            return [
                "GRRR! WUFF! Der Briefträger ist da!!",
                "WUFF WUFF! Keine Rechnungen in mein Dock!",
                "Alarmstufe Postbote bei \(label)!!"
            ].randomElement()!
        case .coderMode:
            return [
                "🤓 Ich rieche einen Bug in Zeile 42...",
                "🤓 Kompiliert = Leckerli verdient!",
                "🤓 Hab den Stacktrace abgeschnüffelt: LGTM!",
                "🤓 git commit -m 'Mehr Knochen für \(petName)'"
            ].randomElement()!
        case .finderSniff:
            return [
                "*Schnüffel* Hier liegt irgendwo final_v3_neu.pdf!",
                "*Buddel buddel* Nur einen alten Knochen gefunden!",
                "*Schnupper* Riecht nach tausend Downloads..."
            ].randomElement()!
        case .musicGroove:
            return [
                "♪ ♫ Guter Beat zum Schwanzwedeln!",
                "♫ Dreh lauter! *Kopf-Nick*",
                "♪ Hunde-Disco auf dem Dock! ♫"
            ].randomElement()!
        case .clipboardFetch:
            return [
                "Hab's im Maul! Sag Bescheid für ⌘V!",
                "Apportiert! Ich pass auf dein ⌘C auf!",
                "Frisch gefangen! Bloß nicht fallen lassen!"
            ].randomElement()!
        case .turboTyping:
            return [
                "Tipp-Weltrekord!! Die Tasten glühen! 🔥",
                "*Tippel-tappel* Ich tipp einfach mit!!",
                "So schnell?! Schreibst du über Leckerlis?!"
            ].randomElement()!
        case .dizzyScroll:
            return [
                "@_@ Uff... mir wird schwindelig vom Scrollen!",
                "Halt die Seite an, alles dreht sich! @_@",
                "Sooo viel Text... *kugel*"
            ].randomElement()!
        case .photobomb:
            return [
                "😎 Käsekuchen!! Bin ich mit auf dem Bild?",
                "📸 Warte, meine Schokoladenseite!!",
                "😎 Schick mir den Screenshot auch!"
            ].randomElement()!
        case .spaceSlide:
            return [
                "Wuuuusch!! Kurvenlage im Dock!",
                "Huiii! Nächster Schreibtisch!",
                "*Quiiietsch* Pfoten-Drift!!"
            ].randomElement()!
        case .powerZoomies:
            return [
                "⚡ STROOOM!! LECKERLI-ENERGIE!! ⚡",
                "⚡ 1000 VOLT IM SCHWANZ!! ZOOMIES!!",
                "⚡ VOLLGAS ÜBERS GANZE DOCK!!"
            ].randomElement()!
        case .idleSleep:
            return [
                "Zzz... *träumt von fliegenden Würstchen*",
                "*Gääähn* Kurzes Dock-Nickerchen... Zzz",
                "Zzz... *leises Pfoten-Zucken*"
            ].randomElement()!
        }
    }
}

public struct ActivityLogEntry: Identifiable, Sendable {
    public let id = UUID()
    public let timestamp: Date
    public let emoji: String
    public let message: String

    public init(timestamp: Date = Date(), emoji: String, message: String) {
        self.timestamp = timestamp
        self.emoji = emoji
        self.message = message
    }
}
