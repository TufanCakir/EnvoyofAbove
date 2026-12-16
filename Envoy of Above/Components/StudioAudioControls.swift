//
//  StudioAudioControls.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct StudioKnob: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    init(
        _ title: String,
        _ value: Binding<Double>,
        _ range: ClosedRange<Double> = 0...1
    ) {
        self.title = title
        _value = value
        self.range = range
    }

    var body: some View {
        HStack {
            Text(title).frame(width: 96, alignment: .leading)
            Slider(value: $value, in: range).accessibilityLabel(title)
            Text(
                value,
                format: .number.precision(
                    .fractionLength(range.upperBound > 100 ? 0 : 2)
                )
            )
            .monospacedDigit().frame(minWidth: 46, alignment: .trailing)
        }
        .font(.caption)
    }
}

struct StudioInstruments: View {
    @Binding var song: EnvoyScore
    @Binding var voice: Voice
    var mixer: Bool

    private var patch: Binding<VoicePatch> {
        Binding(
            get: { song.patches[voice] ?? voice.patch },
            set: { song.patches[voice] = $0 }
        )
    }

    var body: some View {
        VStack(spacing: 5) {
            Picker("Instrument", selection: $voice) {
                ForEach(Voice.allCases, id: \.rawValue) { item in
                    Text(item.rawValue.uppercased()).tag(item)
                }
            }
            if mixer {
                HStack {
                    Toggle("Solo", isOn: patch.solo)
                    Toggle("Mute", isOn: patch.mute)
                }
                StudioKnob("Gain", patch.gain, 0...1.6)
                StudioKnob("Width", patch.width)
                StudioKnob("Intensity", $song.intensity)
                Button("Reset channel") { song.patches[voice] = nil }
            } else {
                StudioKnob("Attack", patch.attack, 0.0005...0.6)
                StudioKnob("Decay", patch.decay, 0.01...1)
                StudioKnob("Sustain", patch.sustain)
                StudioKnob("Release", patch.release, 0.005...1.5)
                StudioKnob("Detune · ct", patch.detune, 0...30)
                StudioKnob("Cutoff · Hz", patch.cutoff, 60...18000)
                StudioKnob("Resonance", patch.resonance)
                StudioKnob("Modulation", patch.modulation)
                StudioKnob("Distortion", patch.distortion, 0.1...4)
            }
        }
    }
}

struct StudioSteps: View {
    @Binding var song: EnvoyScore
    @State private var drum = Voice.kick

    var body: some View {
        let style = (song.fusion?.dominant ?? song.look).style
        let bits =
            song.steps[drum]
            ?? (drum == .kick ? style.kick : drum == .snare ? style.snare : 0)
        VStack {
            Picker("Drum", selection: $drum) {
                ForEach(Voice.allCases.filter(\.drum), id: \.rawValue) {
                    voice in
                    Text(voice.rawValue.uppercased()).tag(voice)
                }
            }
            Text(
                song.steps[drum] == nil
                    ? "Automatic · tap to override" : "Custom · every bar"
            )
            .font(.caption).foregroundStyle(Color.envoyTextSecondary)
            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: 5),
                    count: 4
                ),
                spacing: 5
            ) {
                ForEach(0..<(song.beats * 4), id: \.self) { i in
                    let mask = UInt16(1) << i
                    let selected = bits & mask != 0
                    Button {
                        song.steps[drum] = bits ^ mask
                    } label: {
                        Text("\(i + 1)").frame(
                            maxWidth: .infinity,
                            minHeight: 44
                        )
                        .foregroundStyle(
                            selected
                                ? Color.flameOrange : Color.envoyTextSecondary
                        )
                        .envoyControl(selected: selected)
                    }
                    .accessibilityValue(selected ? "On" : "Off")
                }
            }
            HStack {
                Button("Clear") { song.steps[drum] = 0 }
                Spacer()
                Button("Automatic") { song.steps[drum] = nil }
            }
        }
    }
}

struct StudioProcessing: View {
    @Binding var master: MasterSettings
    let mastering: Bool

    var body: some View {
        VStack(spacing: 5) {
            if mastering {
                StudioKnob("High-pass", $master.highPass, 15...200)
                StudioKnob("Low-pass", $master.lowPass, 1000...20000)
                StudioKnob("EQ · Hz", $master.eqFrequency, 80...12000)
                StudioKnob("EQ · dB", $master.eqGain, -12...12)
                StudioKnob("EQ · Q", $master.eqQ, 0.3...5)
                StudioKnob("Compress", $master.compressor)
                StudioKnob("Multiband", $master.multiband)
                StudioKnob("Stereo", $master.width, 0...1.6)
                StudioKnob("Output", $master.output, 0...2)
                StudioKnob("Ceiling", $master.ceiling, 0.35...0.98)
            } else {
                StudioKnob("Sidechain", $master.sidechain)
                StudioKnob("Chorus", $master.chorus)
                StudioKnob("Phaser", $master.phaser)
                StudioKnob("Flanger", $master.flanger)
                StudioKnob("Delay", $master.delay)
                StudioKnob("Reverb", $master.reverb)
                StudioKnob("Saturation", $master.saturation, 0.25...3)
            }
        }
    }
}
