//
//  CharacterRoster.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

import SwiftUI

struct CharacterRoster: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PlayerManager.self) private var manager
    @AppStorage("envoy.prologue.seen") private var introSeen = false
    @AppStorage("envoy.selectedFighter") private var selectedID = "envoy"
    @State private var fighting: Fighter?
    @State private var chapter: Chapter?
    private let gold = EnvoyMenuTheme.gold

    private enum Chapter { case intro, laws, tutorial, door, ending, firstRun }

    var body: some View {
        ZStack {
            EnvoyStudioBackground().ignoresSafeArea()
            switch Campaign.bundled {
            case .success(let campaign):
                roster(campaign)
                    .fullScreenCover(item: $fighting) { fighter in
                        GameView(
                            fighter: fighter,
                            campaign: campaign,
                            journey: manager.status.journey
                        )
                    }
                if let chapter {
                    dialogue(chapter, campaign: campaign)
                }
            case .failure(let error):
                VStack {
                    Text("Figuren konnten nicht geladen werden")
                    Text(error.localizedDescription)
                    Button("Zurück") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(gold)
    }

    private func roster(_ campaign: Campaign) -> some View {
        let selection =
            campaign.fighters.firstIndex { $0.id == selectedID } ?? 0
        let fighter = campaign.fighters[selection]
        return VStack(spacing: 12) {
            HStack {
                Button("Zurück", systemImage: "chevron.left") { dismiss() }
                Spacer()
                Button("Tutorial", systemImage: "questionmark.circle") {
                    chapter = .tutorial
                }
            }
            .font(.subheadline)
            ScrollView {
                VStack(spacing: 15) {
                    Text("CHARAKTERWAHL").font(.caption).tracking(4)
                        .foregroundStyle(gold)
                    HStack {
                        arrow(-1, selection, campaign.fighters)
                        if let base = PrinceAppearance.shared.current {
                            PrinceFigure(artwork: fighter.appearance(base))
                                .frame(height: 236)
                                .accessibilityLabel(fighter.name)
                        }
                        arrow(1, selection, campaign.fighters)
                    }
                    Text(verbatim: fighter.name)
                        .font(.system(.largeTitle, design: .serif))
                        .foregroundStyle(gold)
                    Text(verbatim: fighter.role).font(.headline)
                    Text(verbatim: fighter.bio).font(.body.italic())
                        .multilineTextAlignment(.center).foregroundStyle(
                            .secondary
                        )
                    EnvoyMenuDivider()
                    Text(verbatim: fighter.power).foregroundStyle(gold)
                    HStack(spacing: 24) {
                        Text("Kraft \(fighter.damage.formatted(.percent))")
                        Text("Tempo \(fighter.speed.formatted(.percent))")
                    }
                    .font(.caption.monospacedDigit())
                    if fighter.isEnvoy {
                        let progress = manager.status.journey.completed
                        if campaign.story.chapters.indices.contains(progress) {
                            Text(
                                verbatim: campaign.story.chapters[progress]
                                    .title
                            )
                        } else {
                            Text("Der König ist gebunden · Weitere Aufträge")
                        }
                        if !manager.status.journey.inHell, introSeen {
                            Button("Halle der Asche betreten") {
                                manager.update { $0.journey.inHell = true }
                                fighting = fighter
                            }
                        }
                        let remaining = manager.status.availableCards
                        Text("\(remaining) / \(campaign.pact.capacity) Karten")
                            .font(.headline.monospacedDigit())
                        ProgressView(
                            value: Double(campaign.pact.capacity - remaining),
                            total: Double(campaign.pact.capacity)
                        )
                        .accessibilityLabel("Erfüllter Paktanteil")
                        if remaining == 0 {
                            Button("Das letzte Siegel") { chapter = .ending }
                        }
                    } else if let summon = fighter.summon {
                        Text(
                            "Freier Kampf · \(summon.duration.formatted()) s Wirkung · \(summon.cooldown.formatted()) s Abklingzeit"
                        )
                        .font(.footnote).foregroundStyle(.secondary)
                    }
                    HStack {
                        Button("Prolog") { chapter = .intro }
                        Spacer()
                        Button("Die Gesetze") { chapter = .laws }
                        Spacer()
                        Button("Elterntür") { chapter = .door }
                    }
                    .font(.subheadline)
                    .padding(.vertical, 8)
                }
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button {
                if fighter.isEnvoy && !introSeen {
                    chapter = .firstRun
                } else {
                    fighting = fighter
                }
            } label: {
                Text(
                    fighter.isEnvoy
                        ? (manager.status.journey.inHell
                            ? "IN DER HÖLLE FORTSETZEN" : "ALS BOTE KÄMPFEN")
                        : "FREIER KAMPF"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(EnvoyMenuButtonStyle())
        }
        .padding()
        .frame(maxWidth: 600)
        .allowsHitTesting(chapter == nil)
        .accessibilityHidden(chapter != nil)
    }

    private func arrow(_ step: Int, _ index: Int, _ fighters: [Fighter])
        -> some View
    {
        Button {
            selectedID =
                fighters[(index + step + fighters.count) % fighters.count].id
        } label: {
            Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                .font(.title2).frame(width: 48, height: 48)
                .background(.black.opacity(0.65), in: Circle())
                .overlay(Circle().stroke(gold.opacity(0.45)))
        }
        .accessibilityLabel(step < 0 ? "Vorherige Figur" : "Nächste Figur")
    }

    private func dialogue(_ chapter: Chapter, campaign: Campaign) -> some View {
        let lines: [DialogueLine] =
            switch chapter {
            case .intro: campaign.story.prologue
            case .laws: campaign.story.law
            case .tutorial: campaign.tutorial
            case .door: campaign.story.door
            case .ending: campaign.story.ending
            case .firstRun: campaign.story.prologue + campaign.tutorial
            }
        return StoryDialogue(
            lines: lines,
            visit: chapter == .door ? campaign.story.visit : []
        ) {
            self.chapter = nil
            if chapter == .firstRun {
                introSeen = true
                fighting = campaign.fighters.first
            }
        }
    }
}

struct StoryDialogue: View {
    let lines: [DialogueLine]
    var visit: [DialogueLine] = []
    let finish: () -> Void
    @State private var index = 0
    @State private var entered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pages = entered ? visit : lines
        let line = pages[index]
        let last = index == pages.count - 1
        let door = last && !visit.isEmpty && !entered
        ZStack {
            Color.black.ignoresSafeArea()
            EnvoyStudioBackground().ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    StoryShot(
                        speaker: line.speaker,
                        closing: line.closing == true
                    )
                    .frame(height: 180)
                    .id(line.text)
                    .transition(
                        reduceMotion
                            ? .identity
                            : .asymmetric(
                                insertion: .opacity.combined(
                                    with: .move(edge: .leading)
                                ),
                                removal: .opacity
                            )
                    )
                    Text(verbatim: line.speaker)
                        .font(.system(.title2, design: .serif)).foregroundStyle(
                            EnvoyMenuTheme.gold
                        )
                    EnvoyMenuDivider()
                    Text(verbatim: line.text).font(
                        .system(.title3, design: .serif)
                    )
                    .multilineTextAlignment(.center).lineSpacing(6)
                    .id(line.text)
                    .transition(
                        reduceMotion
                            ? .identity
                            : .opacity.combined(with: .offset(y: 16))
                    )
                    Text("\(index + 1) / \(pages.count)").font(
                        .caption.monospacedDigit()
                    )
                    Button {
                        if last && !door {
                            finish()
                            return
                        }
                        withAnimation(
                            reduceMotion ? nil : .easeInOut(duration: 0.45)
                        ) {
                            if door {
                                index = 0
                                entered = true
                            } else {
                                index += 1
                            }
                        }
                    } label: {
                        Text(door ? "ANKLOPFEN" : last ? "FERTIG" : "WEITER")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(EnvoyMenuButtonStyle())
                    if !last || door {
                        Button(
                            door ? "Noch nicht" : "Überspringen",
                            action: finish
                        )
                        .foregroundStyle(EnvoyMenuTheme.gold)
                    }
                }
                .padding(24)
                .frame(maxWidth: 500)
                .frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.center)
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

private struct StoryShot: View {
    let speaker: String
    let closing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false

    var body: some View {
        let open = closing ? !revealed : revealed
        ZStack {
            RadialGradient(
                colors: [.orange.opacity(open ? 0.6 : 0.12), .clear],
                center: .center,
                startRadius: 2,
                endRadius: 132
            )
            if speaker == "Yarma" {
                PrinceFigure(portrait: true)
            } else if speaker == "The Envoy",
                let base = PrinceAppearance.shared.current,
                let envoy = try? Campaign.bundled.get().fighters.first
            {
                PrinceFigure(portrait: true, artwork: envoy.appearance(base))
            } else {
                let king = speaker == "The Demon King"
                ZStack {
                    if king {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 62))
                            .foregroundStyle(.orange)
                            .shadow(color: .red, radius: 12)
                            .offset(y: open ? -14 : 18)
                    }
                    ForEach([-1, 1], id: \.self) { side in
                        ZStack {
                            Rectangle().fill(
                                Color(red: 0.09, green: 0.05, blue: 0.06)
                            )
                            Rectangle().stroke(
                                EnvoyMenuTheme.gold,
                                lineWidth: 2
                            )
                            Rectangle().stroke(.orange.opacity(0.55)).padding(8)
                            Image(systemName: "diamond.fill").foregroundStyle(
                                EnvoyMenuTheme.gold
                            )
                        }
                        .frame(width: 65, height: 148)
                        .offset(
                            x: CGFloat(side) * (open ? (king ? 85 : 46) : 33)
                        )
                    }
                }
            }
            if !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 24)) { tick in
                    Canvas { context, size in
                        let t = tick.date.timeIntervalSinceReferenceDate
                        for i in 0..<32 {
                            let n = Double(i)
                            let phase =
                                (t * (0.18 + 0.025 * Double(i % 5)) + n * 0.27)
                                .truncatingRemainder(dividingBy: 1)
                            let x =
                                size.width / 2 + sin(n * 7) * 114 + cos(t + n)
                                * 10
                            let y = size.height * (1 - phase)
                            context.opacity = sin(phase * .pi)
                            context.fill(
                                Path(
                                    ellipseIn: CGRect(
                                        x: x,
                                        y: y,
                                        width: 2,
                                        height: 4
                                    )
                                ),
                                with: .color(.orange)
                            )
                        }
                    }
                }
            }
        }
        .scaleEffect(revealed ? 1 : 0.88)
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.6)) {
                revealed = true
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    CharacterRoster().environment(PlayerManager())
}
