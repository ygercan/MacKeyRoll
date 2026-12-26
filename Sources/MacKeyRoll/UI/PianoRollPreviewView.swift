import MacKeyRollCore
import SwiftUI

/// Live 1-octave Piano Roll miniature preview reflecting the user's current highlight settings and active scale.
struct PianoRollPreviewView: View {
    let settings: AppSettings
    let root: PitchClass
    let scale: MusicalScale

    @State private var useDarkLogicCanvas = true

    private let previewNotes: [Int] = Array((60...72).reversed()) // C4 down to C3
    private let rowHeight: CGFloat = 15
    private let keyStripWidth: CGFloat = 46

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Live Preview")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Picker("Canvas", selection: $useDarkLogicCanvas) {
                    Text("Dark").tag(true)
                    Text("Light").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 112)
                .controlSize(.small)
            }

            HStack(spacing: 0) {
                // Miniature piano keyboard strip
                VStack(spacing: 0) {
                    ForEach(previewNotes, id: \.self) { midi in
                        let pc = PitchClass.fromMIDINote(midi)
                        let isRoot = scale.isRoot(midiNote: midi, root: root)
                        let isInScale = scale.contains(midiNote: midi, root: root)

                        ZStack(alignment: .trailing) {
                            Rectangle()
                                .fill(keyBackground(isBlack: pc.isBlackKey))
                            HStack(spacing: 4) {
                                Text(PitchClass.noteLabel(forMIDINote: midi))
                                    .font(.system(size: 8.5, weight: isRoot ? .bold : .medium, design: .monospaced))
                                    .foregroundStyle(pc.isBlackKey ? Color.white.opacity(0.85) : Color.black.opacity(0.75))
                                if settings.showKeyboardStripMarkers && shouldShowMarker(isRoot: isRoot, isInScale: isInScale) {
                                    Circle()
                                        .fill(markerColor(isRoot: isRoot, isBlack: pc.isBlackKey))
                                        .frame(width: isRoot ? 5.5 : 4.2, height: isRoot ? 5.5 : 4.2)
                                }
                            }
                            .padding(.trailing, 4)
                        }
                        .frame(width: keyStripWidth, height: rowHeight)
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(Color.black.opacity(0.18))
                                .frame(height: 0.5)
                        }
                    }
                }

                // Grid canvas with sample MIDI note cutouts
                ZStack(alignment: .topLeading) {
                    VStack(spacing: 0) {
                        ForEach(previewNotes, id: \.self) { midi in
                            let pc = PitchClass.fromMIDINote(midi)
                            let isRoot = scale.isRoot(midiNote: midi, root: root)
                            let isInScale = scale.contains(midiNote: midi, root: root)

                            ZStack(alignment: .leading) {
                                Rectangle()
                                    .fill(baseRowBackground(isBlack: pc.isBlackKey))
                                Rectangle()
                                    .fill(overlayTint(isRoot: isRoot, isInScale: isInScale, isBlack: pc.isBlackKey))
                                if settings.showRootEdgeAccent && isRoot {
                                    Rectangle()
                                        .fill(swiftUIColor(rootRGB, opacity: 0.92))
                                        .frame(width: 3)
                                }
                            }
                            .frame(height: rowHeight)
                            .overlay(alignment: .bottom) {
                                Rectangle()
                                    .fill(useDarkLogicCanvas ? Color.white.opacity(0.06) : Color.black.opacity(0.08))
                                    .frame(height: 0.5)
                            }
                        }
                    }

                    // Sample vertical beat grid lines
                    GeometryReader { geo in
                        ForEach(1..<4, id: \.self) { beat in
                            Rectangle()
                                .fill(useDarkLogicCanvas ? Color.white.opacity(0.07) : Color.black.opacity(0.09))
                                .frame(width: beat == 2 ? 1.0 : 0.5)
                                .offset(x: geo.size.width * CGFloat(beat) / 4.0)
                        }

                        // Sample untinted MIDI note bars (demonstrating note preservation)
                        sampleNoteBar(midi: 60, xFraction: 0.05, widthFraction: 0.34, width: geo.size.width, label: "C3")
                        sampleNoteBar(midi: 63, xFraction: 0.22, widthFraction: 0.28, width: geo.size.width, label: "D♯3")
                        sampleNoteBar(midi: 67, xFraction: 0.44, widthFraction: 0.36, width: geo.size.width, label: "G3")
                        sampleNoteBar(midi: 70, xFraction: 0.64, widthFraction: 0.28, width: geo.size.width, label: "A♯3")
                    }
                }
            }
            .frame(height: rowHeight * CGFloat(previewNotes.count))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.75)
            )
        }
    }

    private var rootRGB: MacKeyRollCore.RGBColor {
        settings.useDistinctRootColor ? settings.rootColor : settings.inKeyColor
    }

    private func sampleNoteBar(midi: Int, xFraction: CGFloat, widthFraction: CGFloat, width: CGFloat, label: String) -> some View {
        let index = previewNotes.firstIndex(of: midi) ?? 0
        let y = CGFloat(index) * rowHeight + 1.5
        let noteColor = Color(red: 0.23, green: 0.66, blue: 0.40)

        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(noteColor)
            if !settings.preserveMIDINotes {
                let isRoot = scale.isRoot(midiNote: midi, root: root)
                let isInScale = scale.contains(midiNote: midi, root: root)
                let isBlack = PitchClass.fromMIDINote(midi).isBlackKey
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(overlayTint(isRoot: isRoot, isInScale: isInScale, isBlack: isBlack))
            }
            Text(label)
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
                .padding(.leading, 4)
        }
        .frame(width: max(28, width * widthFraction), height: rowHeight - 3)
        .overlay(
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .strokeBorder(Color.black.opacity(0.25), lineWidth: 0.5)
        )
        .offset(x: width * xFraction, y: y)
    }

    private func keyBackground(isBlack: Bool) -> Color {
        isBlack ? Color(white: 0.14) : Color(white: 0.94)
    }

    private func baseRowBackground(isBlack: Bool) -> Color {
        if useDarkLogicCanvas {
            return isBlack ? Color(white: 0.145) : Color(white: 0.19)
        }
        return isBlack ? Color(white: 0.87) : Color(white: 0.95)
    }

    private func overlayTint(isRoot: Bool, isInScale: Bool, isBlack: Bool) -> Color {
        let alpha = settings.intensity
        switch settings.highlightStyle {
        case .tintInScale:
            if isRoot && settings.useDistinctRootColor {
                return swiftUIColor(settings.rootColor, opacity: min(0.85, alpha * 1.12))
            }
            if isInScale {
                let color = (isBlack && settings.useDistinctBlackKeyColor) ? settings.blackKeyColor : settings.inKeyColor
                return swiftUIColor(color, opacity: alpha)
            }
            return .clear

        case .dimOutOfScale:
            if !isInScale {
                return Color.black.opacity(min(0.86, alpha * 1.35))
            }
            if isRoot && settings.useDistinctRootColor {
                return swiftUIColor(settings.rootColor, opacity: min(0.80, alpha * 0.78))
            }
            return .clear

        case .rootOnly:
            return isRoot ? swiftUIColor(rootRGB, opacity: min(0.85, alpha * 1.12)) : .clear
        }
    }

    private func shouldShowMarker(isRoot: Bool, isInScale: Bool) -> Bool {
        if settings.highlightStyle == .rootOnly {
            return isRoot
        }
        return isInScale
    }

    private func markerColor(isRoot: Bool, isBlack: Bool) -> Color {
        if isRoot {
            return swiftUIColor(rootRGB, opacity: 0.96)
        }
        if isBlack && settings.useDistinctBlackKeyColor {
            return swiftUIColor(settings.blackKeyColor, opacity: 0.92)
        }
        return swiftUIColor(settings.inKeyColor, opacity: 0.90)
    }

    private func swiftUIColor(_ color: MacKeyRollCore.RGBColor, opacity: Double) -> Color {
        Color(.sRGB, red: color.red, green: color.green, blue: color.blue, opacity: opacity)
    }
}
