import AppKit
import SwiftUI

public struct KennelControlView: View {
    @ObservedObject var sim: DogSimulationController
    @State private var selectedTab: Int = 0
    @State private var selectedGroup: BreedGroup = .all

    public init(sim: DogSimulationController) {
        self.sim = sim
    }

    public var body: some View {
        VStack(spacing: 0) {
            heroHeader
            Divider()

            TabView(selection: $selectedTab) {
                breedSelectionTab
                    .tabItem {
                        Label("Hunde-Auswahl (12)", systemImage: "pawprint.fill")
                    }
                    .tag(0)

                scenariosLabTab
                    .tabItem {
                        Label("Lustige Szenarien (15)", systemImage: "sparkles")
                    }
                    .tag(1)

                settingsAndLogTab
                    .tabItem {
                        Label("Einstellungen & Log", systemImage: "slider.horizontal.3")
                    }
                    .tag(2)
            }
            .padding(14)
        }
        .frame(minWidth: 780, idealWidth: 820, minHeight: 590, idealHeight: 630)
    }

    // MARK: - Top Interactive Hero Bar

    private var heroHeader: some View {
        HStack(spacing: 16) {
            AnimatedDogPreview(breed: sim.selectedBreed, style: sim.spriteStyle, pixelSize: 64)
                .frame(width: 78, height: 68)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(sim.selectedBreed.collarColor.swiftUIColor.opacity(0.14))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(sim.selectedBreed.collarColor.swiftUIColor.opacity(0.45), lineWidth: 1.5)
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("\(sim.selectedBreed.petName) — \(sim.selectedBreed.breedTitle)")
                        .font(.title3.bold())
                    Text(sim.isPaused ? "Pausiert" : "Auf dem Dock aktiv")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(sim.isPaused ? Color.orange.opacity(0.2) : Color.green.opacity(0.2)))
                        .foregroundColor(sim.isPaused ? .orange : .green)
                }
                Text(sim.selectedBreed.tagline + " • Tipp: Streichle ihn mit der Maus, zieh ihn hoch oder klicke rechts auf ihn!")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Button("🎾 Ball werfen") { sim.throwToy(.tennisBall) }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                    Button("🦴 Knochen") { sim.throwToy(.bone) }
                        .controlSize(.small)

                    Button("🥩 Leckerli-Regen") { sim.rainTreats() }
                        .controlSize(.small)

                    Button("🤸 Salto") { sim.triggerBackflip() }
                        .controlSize(.small)

                    Button("🪟 Fenster-Schnapp!") { sim.previewScenario(.windowSnap) }
                        .controlSize(.small)
                }
                .padding(.top, 2)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                Button {
                    sim.isPaused.toggle()
                } label: {
                    Label(sim.isPaused ? "Fortsetzen" : "Pausieren", systemImage: sim.isPaused ? "play.fill" : "pause.fill")
                }
                .controlSize(.small)

                Toggle("Töne", isOn: $sim.soundEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Tab 1: Breed Selection (5 Dogs)

    private var filteredBreeds: [DogBreed] {
        if selectedGroup == .all { return DogBreed.allCases }
        return DogBreed.allCases.filter { $0.group == selectedGroup }
    }

    private var breedSelectionTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Wähle deinen Begleiter fürs Mac-Dock (12 Rassen)")
                            .font(.headline)
                        Text("Jede Hunderasse besitzt eigene Proportionen, Fellzeichnungen, Ohren, Rute, Sprungkraft und Bell-Tonlage.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("🎲 Zufall") {
                        let others = DogBreed.allCases.filter { $0 != sim.selectedBreed }
                        if let pick = others.randomElement() {
                            sim.selectedBreed = pick
                        }
                    }
                    .controlSize(.small)

                    Picker("Grafikstil", selection: $sim.spriteStyle) {
                        ForEach(SpriteStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 290)
                }

                Picker("Kategorie", selection: $selectedGroup) {
                    ForEach(BreedGroup.allCases) { group in
                        Text(group.rawValue).tag(group)
                    }
                }
                .pickerStyle(.segmented)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 14)], spacing: 14) {
                    ForEach(filteredBreeds) { breed in
                        BreedSelectionCard(
                            breed: breed,
                            style: sim.spriteStyle,
                            isSelected: sim.selectedBreed == breed,
                            onSelect: { sim.selectedBreed = breed }
                        )
                    }
                }
            }
            .padding(6)
        }
    }

    // MARK: - Tab 2: Funny Mac Scenarios Lab

    private var scenariosLabTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Automatische Mac-Reaktionen & Szenarien-Labor")
                        .font(.headline)
                    Text("Dein Hund reagiert live auf deine Aktionen am Mac. Mit „Vorführen“ kannst du jede Reaktion sofort auf dem Dock testen!")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Alle aktivieren") {
                    sim.enabledScenarios = Set(ScenarioKind.allCases)
                }
                .controlSize(.small)
            }

            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(ScenarioKind.allCases) { scenario in
                        ScenarioRowCard(
                            scenario: scenario,
                            isEnabled: Binding(
                                get: { sim.enabledScenarios.contains(scenario) },
                                set: { on in
                                    if on {
                                        sim.enabledScenarios.insert(scenario)
                                    } else {
                                        sim.enabledScenarios.remove(scenario)
                                    }
                                }
                            ),
                            onPreview: { sim.previewScenario(scenario) }
                        )
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: - Tab 3: Settings & Live Log

    private var settingsAndLogTab: some View {
        HStack(alignment: .top, spacing: 20) {
            Form {
                Section("Darstellung & Bewegung") {
                    Picker("Sprite-Grafikstil", selection: $sim.spriteStyle) {
                        ForEach(SpriteStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Hundegröße auf dem Dock")
                            Spacer()
                            Text(String(format: "%.1fx", sim.pixelScale))
                                .foregroundColor(.secondary)
                                .monospacedDigit()
                        }
                        Slider(value: $sim.pixelScale, in: 2.0...4.6, step: 0.2)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Laufgeschwindigkeit")
                            Spacer()
                            Text(String(format: "%.0f%%", sim.speedSetting * 100))
                                .foregroundColor(.secondary)
                                .monospacedDigit()
                        }
                        Slider(value: $sim.speedSetting, in: 0.5...1.8, step: 0.1)
                    }

                    Toggle("Comic-Sprechblasen über dem Hund zeigen", isOn: $sim.showSpeechBubbles)
                    Toggle("Dezente Soundeffekte (Bellen, Schnappen, Boing)", isOn: $sim.soundEnabled)
                    Toggle("Geister-Modus (Mausklicks immer durch den Hund durchlassen)", isOn: $sim.ghostClickThrough)

                    Text("💡 Tipp: Auch ohne Geister-Modus kannst du jederzeit die Option-Taste (⌥) gedrückt halten, um direkt durch den Hund hindurch auf ein Dock-Icon zu klicken.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: 380)

            VStack(alignment: .leading, spacing: 8) {
                Text("📜 Live-Tagebuch deines Hundes")
                    .font(.headline)

                List(sim.activityLog) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(item.emoji)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.message)
                                .font(.callout)
                            Text(item.timestamp, style: .time)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(6)
    }
}

// MARK: - Subviews

private struct BreedSelectionCard: View {
    let breed: DogBreed
    let style: SpriteStyle
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 14) {
                    AnimatedDogPreview(breed: breed, style: style, pixelSize: 58)
                        .frame(width: 72, height: 62)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(breed.collarColor.swiftUIColor.opacity(0.12))
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(breed.petName)
                                .font(.title3.bold())
                            Text("(\(breed.breedTitle))")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.accentColor)
                                    .font(.title3)
                            }
                        }
                        Text(breed.tagline)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(breed.collarColor.swiftUIColor)
                    }
                }

                Text(breed.personalitySummary)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 12) {
                    StatPips(label: "Energie", value: breed.energyStat, color: .orange)
                    StatPips(label: "Sprung", value: breed.jumpStat, color: .blue)
                    StatPips(label: "Wachsam", value: breed.guardStat, color: .red)
                    StatPips(label: "Gemütlich", value: breed.cozyStat, color: .purple)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.2), lineWidth: isSelected ? 2.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct StatPips: View {
    let label: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.secondary)
            HStack(spacing: 2) {
                ForEach(1...5, id: \.self) { idx in
                    Circle()
                        .fill(idx <= value ? color : Color.secondary.opacity(0.22))
                        .frame(width: 6, height: 6)
                }
            }
        }
    }
}

private struct ScenarioRowCard: View {
    let scenario: ScenarioKind
    @Binding var isEnabled: Bool
    let onPreview: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(scenario.emoji)
                .font(.system(size: 28))
                .frame(width: 42, height: 42)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.10)))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(scenario.title)
                        .font(.subheadline.bold())
                    Text("Auslöser: \(scenario.triggerText)")
                        .font(.caption2.weight(.medium))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.accentColor.opacity(0.13)))
                        .foregroundColor(.accentColor)
                }
                Text(scenario.actionDescription)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Button("▶ Vorführen") {
                onPreview()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Toggle("", isOn: $isEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
        )
    }
}

private struct AnimatedDogPreview: View {
    let breed: DogBreed
    let style: SpriteStyle
    let pixelSize: CGFloat

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.16)) { timeline in
            let frame = Int(timeline.date.timeIntervalSinceReferenceDate / 0.16) % 4
            let expression: DogExpression = (frame == 1 || frame == 2) ? .panting : .happy
            let key = DogSpriteKey(breed: breed, pose: .walk(frame: frame), expression: expression)
            if style == .hdVector, let cg = DogHDVectorRenderer.shared.image(for: key) {
                Image(decorative: cg, scale: 4.0)
                    .resizable()
                    .interpolation(.high)
                    .antialiased(true)
                    .scaledToFit()
                    .frame(height: pixelSize)
            } else if let nsImg = DogPixelRenderer.shared.nsImage(for: key, pixelScale: 6.0) {
                Image(nsImage: nsImg)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(height: pixelSize)
            }
        }
    }
}
