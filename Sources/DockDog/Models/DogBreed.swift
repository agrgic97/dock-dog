import AppKit
import SwiftUI

public struct PixelColor: Equatable, Hashable, Sendable {
    public let r: UInt8
    public let g: UInt8
    public let b: UInt8
    public let a: UInt8

    public init(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8 = 255) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    public static func hex(_ hex: UInt32, alpha: UInt8 = 255) -> PixelColor {
        PixelColor(
            UInt8((hex >> 16) & 0xFF),
            UInt8((hex >> 8) & 0xFF),
            UInt8(hex & 0xFF),
            alpha
        )
    }

    public func darkened(_ factor: Double = 0.80) -> PixelColor {
        PixelColor(
            UInt8(max(0, min(255, Double(r) * factor))),
            UInt8(max(0, min(255, Double(g) * factor))),
            UInt8(max(0, min(255, Double(b) * factor))),
            a
        )
    }

    public func lightened(_ factor: Double = 1.15) -> PixelColor {
        PixelColor(
            UInt8(max(0, min(255, Double(r) * factor))),
            UInt8(max(0, min(255, Double(g) * factor))),
            UInt8(max(0, min(255, Double(b) * factor))),
            a
        )
    }

    public var nsColor: NSColor {
        NSColor(
            srgbRed: CGFloat(r) / 255.0,
            green: CGFloat(g) / 255.0,
            blue: CGFloat(b) / 255.0,
            alpha: CGFloat(a) / 255.0
        )
    }

    public var swiftUIColor: Color {
        Color(nsColor: nsColor)
    }
}

public enum EarStyle: String, Codable, Sendable {
    case pointyLarge    // Corgi, German Shepherd
    case floppyLong     // Dachshund
    case pointyFox      // Shiba, Husky
    case floppySpotted  // Dalmatian
    case foldedSmall    // Pug
    case batRounded     // French Bulldog
    case floppySilky    // Golden Retriever, Bernese
    case poodleFluff    // Poodle
    case tippedCollie   // Border Collie
}

public enum TailStyle: String, Codable, Sendable {
    case fluffyNub      // Corgi, Frenchie
    case longProud      // Dachshund
    case curledDonut    // Shiba
    case athleticWhip   // Dalmatian
    case tinyCurl       // Pug
    case featheredPlume // Golden Retriever, Shepherd, Husky
    case whiteTipBrush  // Border Collie, Bernese
    case pomPom         // Poodle
}

public enum BreedGroup: String, CaseIterable, Identifiable, Sendable {
    case all = "Alle (12)"
    case small = "Klein & Kompakt"
    case sporty = "Sportlich & Schlau"
    case fluffy = "Groß & Flauschig"

    public var id: String { rawValue }
}

public enum DogBreed: String, CaseIterable, Identifiable, Codable, Sendable {
    case corgi
    case dachshund
    case shiba
    case dalmatian
    case pug
    case goldenRetriever
    case husky
    case frenchBulldog
    case poodle
    case germanShepherd
    case borderCollie
    case bernese

    public var id: String { rawValue }

    public var group: BreedGroup {
        switch self {
        case .corgi, .dachshund, .pug, .frenchBulldog, .poodle:
            return .small
        case .shiba, .dalmatian, .germanShepherd, .borderCollie:
            return .sporty
        case .goldenRetriever, .husky, .bernese:
            return .fluffy
        }
    }

    public var petName: String {
        switch self {
        case .corgi: return "Barni"
        case .dachshund: return "Waldi"
        case .shiba: return "Mochi"
        case .dalmatian: return "Pünktchen"
        case .pug: return "Moppel"
        case .goldenRetriever: return "Goldi"
        case .husky: return "Koda"
        case .frenchBulldog: return "Bella"
        case .poodle: return "Flocke"
        case .germanShepherd: return "Rex"
        case .borderCollie: return "Lotti"
        case .bernese: return "Bruno"
        }
    }

    public var breedTitle: String {
        switch self {
        case .corgi: return "Welsh Corgi"
        case .dachshund: return "Rauhaardackel"
        case .shiba: return "Shiba Inu"
        case .dalmatian: return "Dalmatiner"
        case .pug: return "Mops"
        case .goldenRetriever: return "Golden Retriever"
        case .husky: return "Siberian Husky"
        case .frenchBulldog: return "Franz. Bulldogge"
        case .poodle: return "Zwergpudel"
        case .germanShepherd: return "Deutscher Schäferhund"
        case .borderCollie: return "Border Collie"
        case .bernese: return "Berner Sennenhund"
        }
    }

    public var tagline: String {
        switch self {
        case .corgi: return "Der freche Fenster-Schnapper"
        case .dachshund: return "Der furchtlose Briefträger-Schreck"
        case .shiba: return "Die dramatische Dock-Diva"
        case .dalmatian: return "Der athletische Hochspringer"
        case .pug: return "Der gemütliche Schnarch-Meister"
        case .goldenRetriever: return "Der sonnige Apportier-Weltmeister"
        case .husky: return "Die arktische Heul-Legende"
        case .frenchBulldog: return "Das charmante Fledermausohr-Paket"
        case .poodle: return "Die elegante Locken-Wolke"
        case .germanShepherd: return "Der pflichtbewusste Dock-Kommissar"
        case .borderCollie: return "Das blitzschnelle Code-Genie"
        case .bernese: return "Der gutmütige Schweizer Sanft-Riese"
        }
    }

    public var personalitySummary: String {
        switch self {
        case .corgi:
            return "Kurze Beine, riesiges Ego! Barni liebt es, nach neuen Fenstern zu schnappen und im Galopp über das Dock zu flitzen."
        case .dachshund:
            return "Extralang und extrem wachsam: Waldi verteidigt dein Dock lautstark gegen jede eingehende Mail- oder Chat-App."
        case .shiba:
            return "Urteilt heimlich über deinen Code, heult dramatisch bei Cmd+Q und dreht bei Stromanschluss völlig auf."
        case .dalmatian:
            return "Voller Sprungkraft! Pünktchen springt am höchsten nach Fenstern und fängt jeden geworfenen Tennisball aus der Luft."
        case .pug:
            return "Runde Kulleraugen und maximales Gemütlichkeitslevel. Liebt Bauchkraulen, Musik-Beats und ausgiebige Nickerchen."
        case .goldenRetriever:
            return "Immer gut gelaunt! Goldi liebt es, deine Zwischenablage (⌘C), Stöckchen und Bälle schwanzwedelnd herumzutragen."
        case .husky:
            return "Strahlend eisblaue Augen und endlos Energie: Koda legt bei geschlossenen Apps die schönsten Wolfs-Arien aufs Parkett."
        case .frenchBulldog:
            return "Große runde Fledermausohren und kompakter Körperbau. Bella sorgt mit witzigen Hüpfern für gute Laune."
        case .poodle:
            return "Mit flauschiger Lockenkrone und Pompon-Rute tänzelt Flocke federleicht übers Dock und liebt Musik-Sessions."
        case .germanShepherd:
            return "Aufmerksame Stehohren und schwarzer Sattel: Rex patrouilliert hochkonzentriert über dein Dock — kein Fenster entgeht ihm!"
        case .borderCollie:
            return "Schnellster Sprinter im Zwinger! Lotti findet jeden Bug in deinem Code und jagt geschüttelte Fenster im Rekordtempo."
        case .bernese:
            return "Dreifarbig, flauschig und bärenstark: Bruno bringt Ruhe auf den Schreibtisch, schnappt aber beherzt nach Störenfrieden."
        }
    }

    // MARK: - Palette

    public var coatPrimary: PixelColor {
        switch self {
        case .corgi: return .hex(0xE88B38)           // Golden-orange
        case .dachshund: return .hex(0x5C3422)       // Chestnut brown
        case .shiba: return .hex(0xDF7A30)           // Shiba red-sesame
        case .dalmatian: return .hex(0xF5F6F8)       // Crisp white
        case .pug: return .hex(0xDEC39B)             // Fawn beige
        case .goldenRetriever: return .hex(0xEAB354) // Warm honey gold
        case .husky: return .hex(0x475569)           // Arctic slate grey-black
        case .frenchBulldog: return .hex(0x64748B)   // Noble blue-frenchie slate
        case .poodle: return .hex(0xFFF7ED)          // Cream-white cloud
        case .germanShepherd: return .hex(0xC88A4B)  // Rich shepherd tan
        case .borderCollie: return .hex(0x1E232A)    // Jet collie black
        case .bernese: return .hex(0x1C1E24)         // Deep Bernese black
        }
    }

    public var coatSecondary: PixelColor {
        switch self {
        case .corgi: return .hex(0xFFF9F0)
        case .dachshund: return .hex(0xC67D43)
        case .shiba: return .hex(0xFDF3E1)
        case .dalmatian: return .hex(0xE5E8EE)
        case .pug: return .hex(0xCFAF82)
        case .goldenRetriever: return .hex(0xFEF3C7) // Soft cream-gold feathering
        case .husky: return .hex(0xF8FAFC)           // Crisp snow white
        case .frenchBulldog: return .hex(0xF1F5F9)   // White French chest bib
        case .poodle: return .hex(0xFDEBD0)          // Warm cream curls
        case .germanShepherd: return .hex(0xDDA366)  // Lighter tan underside
        case .borderCollie: return .hex(0xFFFFFF)    // Pure white shawl & socks
        case .bernese: return .hex(0xFFFFFF)         // Bright Swiss white chest & paws
        }
    }

    public var earColor: PixelColor {
        switch self {
        case .corgi: return .hex(0xDA7828)
        case .dachshund: return .hex(0x3D2014)
        case .shiba: return .hex(0xCA6622)
        case .dalmatian: return .hex(0x232428)
        case .pug: return .hex(0x352B27)
        case .goldenRetriever: return .hex(0xD29434)
        case .husky: return .hex(0x334155)
        case .frenchBulldog: return .hex(0x475569)
        case .poodle: return .hex(0xF6D8AE)
        case .germanShepherd: return .hex(0x272320)
        case .borderCollie: return .hex(0x181B20)
        case .bernese: return .hex(0x14161B)
        }
    }

    public var snoutColor: PixelColor {
        switch self {
        case .corgi: return .hex(0xFFF9F0)
        case .dachshund: return .hex(0xB86E35)
        case .shiba: return .hex(0xFDF3E1)
        case .dalmatian: return .hex(0xF5F6F8)
        case .pug: return .hex(0x362C28)
        case .goldenRetriever: return .hex(0xFDE68A)
        case .husky: return .hex(0xF8FAFC)
        case .frenchBulldog: return .hex(0x334155)
        case .poodle: return .hex(0xFFF7ED)
        case .germanShepherd: return .hex(0x29231E)  // Dark shepherd muzzle!
        case .borderCollie: return .hex(0xF8FAFC)
        case .bernese: return .hex(0xF8FAFC)
        }
    }

    public var collarColor: PixelColor {
        switch self {
        case .corgi: return .hex(0x3B82F6)
        case .dachshund: return .hex(0x229954)
        case .shiba: return .hex(0xE11D48)
        case .dalmatian: return .hex(0xDC2626)
        case .pug: return .hex(0x9333EA)
        case .goldenRetriever: return .hex(0x0D9488) // Teal
        case .husky: return .hex(0x0284C7)           // Arctic blue
        case .frenchBulldog: return .hex(0xEC4899)   // Berry pink
        case .poodle: return .hex(0xA855F7)          // Lavender
        case .germanShepherd: return .hex(0xB91C1C)  // Crimson badge red
        case .borderCollie: return .hex(0x16A34A)    // Meadow green
        case .bernese: return .hex(0xDC2626)         // Alpine Swiss red
        }
    }

    public var spotColor: PixelColor? {
        self == .dalmatian ? .hex(0x222428) : nil
    }

    public var saddleColor: PixelColor? {
        self == .germanShepherd ? .hex(0x26221E) : nil
    }

    public var rustTanAccent: PixelColor? {
        self == .bernese ? .hex(0xC86428) : nil
    }

    public var eyeIrisColor: PixelColor? {
        self == .husky ? .hex(0x38BDF8) : nil // Piercing icy blue Husky eyes!
    }

    // MARK: - Anatomy & Pattern Flags

    public var torsoLength: Int {
        switch self {
        case .corgi: return 14
        case .dachshund: return 18
        case .shiba: return 13
        case .dalmatian: return 14
        case .pug: return 11
        case .goldenRetriever: return 15
        case .husky: return 15
        case .frenchBulldog: return 11
        case .poodle: return 12
        case .germanShepherd: return 15
        case .borderCollie: return 14
        case .bernese: return 16
        }
    }

    public var torsoHeight: Int {
        switch self {
        case .corgi: return 7
        case .dachshund: return 6
        case .shiba: return 7
        case .dalmatian: return 7
        case .pug: return 8
        case .goldenRetriever: return 8
        case .husky: return 7
        case .frenchBulldog: return 8
        case .poodle: return 7
        case .germanShepherd: return 8
        case .borderCollie: return 7
        case .bernese: return 9
        }
    }

    public var legLength: Int {
        switch self {
        case .corgi: return 3
        case .dachshund: return 3
        case .shiba: return 5
        case .dalmatian: return 6
        case .pug: return 4
        case .goldenRetriever: return 5
        case .husky: return 6
        case .frenchBulldog: return 4
        case .poodle: return 5
        case .germanShepherd: return 6
        case .borderCollie: return 5
        case .bernese: return 5
        }
    }

    public var earStyle: EarStyle {
        switch self {
        case .corgi, .germanShepherd: return .pointyLarge
        case .dachshund: return .floppyLong
        case .shiba, .husky: return .pointyFox
        case .dalmatian: return .floppySpotted
        case .pug: return .foldedSmall
        case .frenchBulldog: return .batRounded
        case .goldenRetriever, .bernese: return .floppySilky
        case .poodle: return .poodleFluff
        case .borderCollie: return .tippedCollie
        }
    }

    public var tailStyle: TailStyle {
        switch self {
        case .corgi, .frenchBulldog: return .fluffyNub
        case .dachshund: return .longProud
        case .shiba: return .curledDonut
        case .dalmatian: return .athleticWhip
        case .pug: return .tinyCurl
        case .goldenRetriever, .germanShepherd, .husky: return .featheredPlume
        case .borderCollie, .bernese: return .whiteTipBrush
        case .poodle: return .pomPom
        }
    }

    public var hasDarkMask: Bool { self == .pug || self == .frenchBulldog }
    public var hasWhiteBlaze: Bool { self == .corgi || self == .borderCollie || self == .bernese }
    public var hasHuskyMask: Bool { self == .husky }
    public var hasPoodleFluff: Bool { self == .poodle }
    public var hasCollieShawl: Bool { self == .borderCollie }
    public var hasShortSnout: Bool { self == .pug || self == .frenchBulldog }

    // MARK: - Physics Multipliers

    public var speedMultiplier: CGFloat {
        switch self {
        case .corgi: return 1.08
        case .dachshund: return 0.96
        case .shiba: return 1.12
        case .dalmatian: return 1.20
        case .pug: return 0.85
        case .goldenRetriever: return 1.06
        case .husky: return 1.18
        case .frenchBulldog: return 0.94
        case .poodle: return 1.05
        case .germanShepherd: return 1.16
        case .borderCollie: return 1.28
        case .bernese: return 0.90
        }
    }

    public var jumpMultiplier: CGFloat {
        switch self {
        case .corgi: return 1.02
        case .dachshund: return 0.90
        case .shiba: return 1.12
        case .dalmatian: return 1.28
        case .pug: return 0.86
        case .goldenRetriever: return 1.08
        case .husky: return 1.20
        case .frenchBulldog: return 0.95
        case .poodle: return 1.14
        case .germanShepherd: return 1.22
        case .borderCollie: return 1.26
        case .bernese: return 0.94
        }
    }

    public var barkBaseFrequency: Double {
        switch self {
        case .corgi: return 520
        case .dachshund: return 370
        case .shiba: return 590
        case .dalmatian: return 430
        case .pug: return 480
        case .goldenRetriever: return 390
        case .husky: return 450
        case .frenchBulldog: return 500
        case .poodle: return 610
        case .germanShepherd: return 330
        case .borderCollie: return 490
        case .bernese: return 295
        }
    }

    // MARK: - UI Stats (1...5)

    public var energyStat: Int {
        switch self {
        case .corgi, .dalmatian, .husky, .borderCollie: return 5
        case .dachshund, .shiba, .goldenRetriever, .poodle, .germanShepherd: return 4
        case .frenchBulldog, .bernese: return 3
        case .pug: return 2
        }
    }

    public var jumpStat: Int {
        switch self {
        case .dalmatian, .borderCollie, .germanShepherd: return 5
        case .corgi, .shiba, .goldenRetriever, .husky, .poodle: return 4
        case .dachshund, .frenchBulldog, .bernese: return 3
        case .pug: return 2
        }
    }

    public var guardStat: Int {
        switch self {
        case .dachshund, .germanShepherd: return 5
        case .corgi, .dalmatian, .borderCollie, .bernese: return 4
        case .shiba, .husky, .frenchBulldog, .poodle: return 3
        case .pug, .goldenRetriever: return 2
        }
    }

    public var cozyStat: Int {
        switch self {
        case .pug, .goldenRetriever, .bernese: return 5
        case .dachshund, .shiba, .frenchBulldog, .poodle: return 4
        case .corgi, .dalmatian, .husky, .borderCollie, .germanShepherd: return 3
        }
    }
}
