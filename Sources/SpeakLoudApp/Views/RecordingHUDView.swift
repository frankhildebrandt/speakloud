import SwiftUI

struct RecordingHUDView: View {
    @EnvironmentObject private var coordinator: InPlaceDictationCoordinator
    @State private var recordingStartedAt = Date()

    var body: some View {
        VStack(spacing: 0) {
            transcriptPanel
                .padding(.bottom, 8)
            meterPanel
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 26)
        .frame(width: 680, height: 560)
        .background(
            RadialGradient(
                colors: [
                    .cyan.opacity(0.18),
                    .blue.opacity(0.08),
                    .black.opacity(0.01)
                ],
                center: .center,
                startRadius: 30,
                endRadius: 360
            )
        )
        .onChange(of: coordinator.isRecording) { _, isRecording in
            if isRecording {
                recordingStartedAt = Date()
            }
        }
    }

    private var transcriptPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.cyan)

                Text("Live-Transkription")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(.cyan)

                Spacer()

                TimelineView(.periodic(from: recordingStartedAt, by: 1)) { context in
                    Text(elapsedTime(at: context.date))
                        .font(.system(size: 16, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.54))
                        .contentTransition(.numericText())
                }

                miniMeter
            }

            ScrollViewReader { proxy in
                ScrollView {
                    transcriptTextView
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .id("hudTranscriptEnd")
                }
                .frame(height: 172)
                .scrollIndicators(.never)
                .onChange(of: coordinator.liveTranscript) {
                    withAnimation(.easeOut(duration: 0.18)) {
                        proxy.scrollTo("hudTranscriptEnd", anchor: .bottom)
                    }
                }
            }

            waveform
        }
        .padding(28)
        .background(glassPanelBackground(cornerRadius: 28, tint: .cyan, glowOpacity: 0.22))
        .shadow(color: .cyan.opacity(0.28), radius: 28, x: -18, y: -12)
        .shadow(color: .black.opacity(0.38), radius: 24, x: 0, y: 18)
    }

    private var meterPanel: some View {
        ZStack {
            radialBars

            Circle()
                .fill(.ultraThinMaterial)
                .overlay(
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [.white.opacity(0.16), .cyan.opacity(0.15), .black.opacity(0.42)],
                                center: .topLeading,
                                startRadius: 4,
                                endRadius: 86
                            )
                        )
                )
                .frame(width: 154, height: 154)
                .shadow(color: .cyan.opacity(0.3), radius: 18)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [.cyan.opacity(0.3), .purple.opacity(0.22), .black.opacity(0.18)],
                        center: .top,
                        startRadius: 4,
                        endRadius: 70
                    )
                )
                .frame(width: 104, height: 104)

            Image(systemName: "mic.fill")
                .font(.system(size: 50, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.cyan, .white, .purple.opacity(0.9)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .frame(width: 270, height: 270)
        .offset(y: -4)
    }

    private var transcriptTextView: Text {
        Text(transcriptAttributedString)
            .font(.system(size: 33, weight: .medium, design: .rounded))
    }

    private var transcriptAttributedString: AttributedString {
        var text = AttributedString(transcriptText)
        text.foregroundColor = coordinator.liveTranscript.isEmpty ? .white.opacity(0.5) : .white.opacity(0.94)

        if coordinator.isRecording {
            var cursor = AttributedString(" |")
            cursor.foregroundColor = .cyan
            text.append(cursor)
        }

        return text
    }

    private func glassPanelBackground(cornerRadius: CGFloat, tint: Color, glowOpacity: Double) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.16),
                                tint.opacity(glowOpacity),
                                .black.opacity(0.42)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.28), tint.opacity(0.28), .white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }

    private var miniMeter: some View {
        HStack(spacing: 3) {
            ForEach(0..<5, id: \.self) { index in
                Capsule()
                    .fill(.cyan)
                    .frame(width: 3, height: miniMeterHeight(for: index))
                    .opacity(0.55 + Double(coordinator.inputMeterLevel) * 0.45)
                    .animation(.easeOut(duration: 0.12), value: coordinator.inputMeterLevel)
            }
        }
    }

    private var waveform: some View {
        HStack(alignment: .center, spacing: 5) {
            ForEach(0..<78, id: \.self) { index in
                Capsule()
                    .fill(waveformColor(for: index))
                    .frame(width: 2, height: waveformHeight(for: index))
            }
        }
        .frame(height: 20)
    }

    private var radialBars: some View {
        ZStack {
            ForEach(0..<104, id: \.self) { index in
                Capsule()
                    .fill(radialBarColor(for: index))
                    .frame(width: 4, height: radialBarHeight(for: index))
                    .offset(y: -118)
                    .rotationEffect(.degrees(Double(index) * (360 / 104)))
                    .shadow(color: radialBarColor(for: index).opacity(0.55), radius: 5)
            }
        }
        .rotationEffect(.degrees(-90))
        .animation(.easeOut(duration: 0.12), value: coordinator.inputMeterLevel)
    }

    private var transcriptText: String {
        if coordinator.liveTranscript.isEmpty {
            return "Hoere zu..."
        }

        return coordinator.liveTranscript
    }

    private func elapsedTime(at date: Date) -> String {
        let elapsedSeconds = max(0, Int(date.timeIntervalSince(recordingStartedAt)))
        let minutes = elapsedSeconds / 60
        let seconds = elapsedSeconds % 60
        return String(format: "00:%02d:%02d", minutes, seconds)
    }

    private func miniMeterHeight(for index: Int) -> CGFloat {
        let pattern = [14, 24, 34, 24, 14]
        let boosted = CGFloat(pattern[index]) * (0.45 + CGFloat(coordinator.inputMeterLevel) * 0.75)
        return max(8, boosted)
    }

    private func waveformHeight(for index: Int) -> CGFloat {
        let wave = abs(sin(Double(index) * 0.34))
        let emphasis = index % 17 == 0 ? 1.0 : 0.45
        let level = CGFloat(coordinator.inputMeterLevel)
        return 2 + CGFloat(wave) * 8 * (0.25 + level) + CGFloat(emphasis) * 4 * level
    }

    private func waveformColor(for index: Int) -> Color {
        let level = coordinator.inputMeterLevel
        if index % 23 < 6 && level > 0.08 {
            return .cyan.opacity(0.55 + Double(level) * 0.35)
        }

        return .white.opacity(0.22)
    }

    private func radialBarHeight(for index: Int) -> CGFloat {
        let wave = abs(sin(Double(index) * 0.22))
        let level = CGFloat(coordinator.inputMeterLevel)
        return 24 + wave * 18 + level * (30 + wave * 28)
    }

    private func radialBarColor(for index: Int) -> Color {
        let progress = Double(index) / 104
        if progress < 0.45 {
            return .cyan
        }

        if progress < 0.72 {
            return .blue
        }

        return .purple
    }
}
