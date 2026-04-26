import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var coordinator: InPlaceDictationCoordinator
    @EnvironmentObject private var permissionsManager: PermissionsManager
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var settingsWindowPresenter: SettingsWindowPresenter
    @State private var recordingStartedAt = Date()

    var body: some View {
        ZStack {
            appBackground

            HStack(spacing: 0) {
                sidebar
                Divider()
                    .overlay(.white.opacity(0.08))
                liveWorkspace
            }
        }
        .frame(minWidth: 980, minHeight: 680)
        .task {
            coordinator.refreshPermissions()
            coordinator.preloadTranscriberModel()
        }
        .onChange(of: coordinator.isRecording) { _, isRecording in
            if isRecording {
                recordingStartedAt = Date()
            }
        }
    }

    private var appBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.015, green: 0.025, blue: 0.055),
                    Color(red: 0.015, green: 0.035, blue: 0.07),
                    Color.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [.cyan.opacity(0.24), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 520
            )

            RadialGradient(
                colors: [.purple.opacity(0.28), .clear],
                center: .bottomTrailing,
                startRadius: 40,
                endRadius: 520
            )

            RadialGradient(
                colors: [.blue.opacity(0.16), .clear],
                center: .leading,
                startRadius: 50,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(spacing: 8) {
                sidebarItem("Live-Transkript", systemImage: "waveform", isSelected: true)
                sidebarItem("Aufnahmen", systemImage: "folder", isSelected: false)
                sidebarItem("Verlauf", systemImage: "clock", isSelected: false)
                sidebarItem("Einstellungen", systemImage: "gearshape", isSelected: false) {
                    settingsWindowPresenter.show()
                }
                sidebarItem("Tastenkuerzel", systemImage: "keyboard", isSelected: false) {
                    settingsWindowPresenter.show()
                }
            }
            .padding(.top, 58)

            Divider()
                .overlay(.white.opacity(0.1))
                .padding(.vertical, 12)

            VStack(spacing: 8) {
                sidebarItem("Exportieren", systemImage: "square.and.arrow.up", isSelected: false)
                sidebarItem("Teilen", systemImage: "square.and.arrow.up", isSelected: false)
            }

            Spacer(minLength: 24)

            sidebarRecordingCard
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 22)
        .frame(width: 214)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(
                    LinearGradient(
                        colors: [.white.opacity(0.08), .cyan.opacity(0.04), .black.opacity(0.28)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }

    private func sidebarItem(
        _ title: String,
        systemImage: String,
        isSelected: Bool,
        action: @escaping () -> Void = {}
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 18)

                Text(title)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .medium, design: .rounded))

                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? .white : .white.opacity(0.72))
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [.cyan.opacity(0.2), .white.opacity(0.06)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(.white.opacity(0.12), lineWidth: 1)
                        )
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var sidebarRecordingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Circle()
                    .fill(coordinator.isRecording ? .cyan : .white.opacity(0.35))
                    .frame(width: 9, height: 9)
                    .shadow(color: coordinator.isRecording ? .cyan.opacity(0.8) : .clear, radius: 8)

                Text(coordinator.isRecording ? "Aufnahme laeuft" : coordinator.phase.displayName)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(coordinator.isRecording ? .cyan : .white.opacity(0.72))
            }

            miniWaveform(count: 34, height: 24)

            HStack {
                TimelineView(.periodic(from: recordingStartedAt, by: 1)) { context in
                    Text(coordinator.isRecording ? elapsedTime(at: context.date) : "00:00:00")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.72))
                        .contentTransition(.numericText())
                }

                Spacer()

                Button(coordinator.isWindowTestModeActive ? "Test aus" : "Test") {
                    coordinator.toggleWindowTestMode()
                }
                .buttonStyle(.plain)
                .disabled(coordinator.isRecording && !coordinator.isWindowTestModeActive)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(coordinator.isRecording && !coordinator.isWindowTestModeActive ? 0.35 : 0.75))
            }
        }
        .padding(14)
        .background(glassPanelBackground(cornerRadius: 18, tint: .cyan, glowOpacity: 0.1))
    }

    private var liveWorkspace: some View {
        VStack(spacing: 0) {
            workspaceHeader
                .padding(.top, 28)
                .padding(.horizontal, 28)

            ScrollView {
                VStack(spacing: 10) {
                    transcriptPanel
                    audioVisualPanel
                }
                .padding(.horizontal, 28)
                .padding(.top, 28)
                .padding(.bottom, 18)
            }
            .scrollIndicators(.never)

            bottomControls
                .padding(.horizontal, 28)
                .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var workspaceHeader: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center) {
                Spacer()

                VStack(spacing: 7) {
                    Text("Live-Transkript")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    HStack(spacing: 7) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 9, height: 9)
                            .shadow(color: statusColor.opacity(0.8), radius: coordinator.isRecording ? 7 : 0)

                        Text(statusText)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.72))
                    }
                }

                Spacer()

                Button {
                    settingsWindowPresenter.show()
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.76))
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.05), in: Circle())
                        .overlay(
                            Circle()
                                .stroke(.white.opacity(0.1), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            metadataBar
        }
    }

    private var metadataBar: some View {
        HStack(spacing: 8) {
            statusChip(settingsStore.dictationLanguage.displayName, systemImage: "globe")
            statusChip(settingsStore.selectedTranscriptionModel.displayName, systemImage: "shippingbox")
            statusChip(coordinator.hotkeyDescription, systemImage: "keyboard")
            statusChip(coordinator.transcriberPreloadState.displayName, systemImage: "bolt")

            if !permissionsManager.hasMicrophoneAccess || !permissionsManager.hasAccessibilityAccess {
                Button {
                    coordinator.requestPermissions()
                } label: {
                    Label("Berechtigungen", systemImage: "exclamationmark.triangle")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.orange.opacity(0.95))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.orange.opacity(0.1), in: Capsule())
            }

            if coordinator.isWindowTestModeActive {
                statusChip("Fenster-Test", systemImage: "macwindow")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func statusChip(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.64))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(glassCapsuleBackground(tint: .cyan, opacity: 0.055))
    }

    private var transcriptPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.cyan)

                Text("Live-Transkription")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.cyan)

                Spacer()

                TimelineView(.periodic(from: recordingStartedAt, by: 1)) { context in
                    Text(coordinator.isRecording ? elapsedTime(at: context.date) : "00:00:00")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.52))
                        .contentTransition(.numericText())
                }

                miniMeter
            }

            ScrollViewReader { proxy in
                ScrollView {
                    Text(transcriptAttributedString)
                        .font(.system(size: 28, weight: .medium, design: .rounded))
                        .lineSpacing(8)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .textSelection(.enabled)
                        .id("liveTranscriptEnd")
                }
                .frame(height: 176)
                .scrollIndicators(.never)
                .onChange(of: coordinator.liveTranscript) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("liveTranscriptEnd", anchor: .bottom)
                    }
                }
            }

            miniWaveform(count: 94, height: 20)

            if let errorMessage = coordinator.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.orange.opacity(0.95))
                    .lineLimit(2)
            }
        }
        .padding(24)
        .background(glassPanelBackground(cornerRadius: 26, tint: .cyan, glowOpacity: 0.2))
        .shadow(color: .cyan.opacity(0.18), radius: 26, x: -12, y: -10)
        .shadow(color: .black.opacity(0.34), radius: 24, x: 0, y: 18)
    }

    private var audioVisualPanel: some View {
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
                                endRadius: 88
                            )
                        )
                )
                .frame(width: 156, height: 156)
                .shadow(color: .cyan.opacity(0.28), radius: 18)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [.cyan.opacity(0.3), .purple.opacity(0.22), .black.opacity(0.2)],
                        center: .top,
                        startRadius: 4,
                        endRadius: 72
                    )
                )
                .frame(width: 106, height: 106)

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
        .frame(maxWidth: .infinity)
        .frame(height: 260)
    }

    private var radialBars: some View {
        ZStack {
            ForEach(0..<112, id: \.self) { index in
                Capsule()
                    .fill(radialBarColor(for: index))
                    .frame(width: 4, height: radialBarHeight(for: index))
                    .offset(y: -112)
                    .rotationEffect(.degrees(Double(index) * (360 / 112)))
                    .shadow(color: radialBarColor(for: index).opacity(0.5), radius: 5)
            }
        }
        .rotationEffect(.degrees(-90))
        .animation(.easeOut(duration: 0.12), value: coordinator.inputMeterLevel)
    }

    private var bottomControls: some View {
        HStack(spacing: 48) {
            controlPill("Markieren", systemImage: "bookmark", shortcut: "Cmd M", isEnabled: false)

            controlPill(
                coordinator.isRecording ? "Pause" : "Start",
                systemImage: coordinator.isRecording ? "pause.fill" : "play.fill",
                shortcut: "Cmd P",
                isProminent: true
            ) {
                coordinator.toggleRecordingFromUI()
            }

            controlPill("Tastatur", systemImage: "keyboard", shortcut: "Cmd K") {
                settingsWindowPresenter.show()
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func controlPill(
        _ title: String,
        systemImage: String,
        shortcut: String,
        isProminent: Bool = false,
        isEnabled: Bool = true,
        action: @escaping () -> Void = {}
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))

                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))

                Text(shortcut)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.34))
                    .padding(.leading, 10)
            }
            .foregroundStyle(isProminent ? .pink.opacity(isEnabled ? 0.95 : 0.35) : .white.opacity(isEnabled ? 0.76 : 0.32))
            .padding(.horizontal, 24)
            .padding(.vertical, 13)
            .background(glassCapsuleBackground(tint: isProminent ? .pink : .cyan, opacity: isProminent ? 0.16 : 0.055))
            .shadow(color: isProminent ? .pink.opacity(0.22) : .clear, radius: 16)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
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
                            colors: [.white.opacity(0.26), tint.opacity(0.26), .white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }

    private func glassCapsuleBackground(tint: Color, opacity: Double) -> some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .overlay(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.1), tint.opacity(opacity), .black.opacity(0.16)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                Capsule()
                    .stroke(.white.opacity(0.1), lineWidth: 1)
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

    private func miniWaveform(count: Int, height: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(waveformColor(for: index))
                    .frame(width: 2, height: waveformHeight(for: index, maxHeight: height))
            }
        }
        .frame(height: height)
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

    private var transcriptText: String {
        if !coordinator.liveTranscript.isEmpty {
            return coordinator.liveTranscript
        }

        if !coordinator.lastTranscript.isEmpty {
            return coordinator.lastTranscript
        }

        return coordinator.isRecording
            ? "Hoere zu..."
            : "Druecke den Hotkey oder starte die Aufnahme, um dein Live-Transkript hier zu sehen."
    }

    private var statusText: String {
        if coordinator.isWindowTestModeActive {
            return "Fenster-Test laeuft"
        }

        if coordinator.isRecording {
            return "Aufnahme laeuft"
        }

        return coordinator.phase.displayName
    }

    private var statusColor: Color {
        if coordinator.errorMessage != nil {
            return .orange
        }

        return coordinator.isRecording ? .cyan : .white.opacity(0.45)
    }

    private func elapsedTime(at date: Date) -> String {
        let elapsedSeconds = max(0, Int(date.timeIntervalSince(recordingStartedAt)))
        let minutes = elapsedSeconds / 60
        let seconds = elapsedSeconds % 60
        return String(format: "00:%02d:%02d", minutes, seconds)
    }

    private func miniMeterHeight(for index: Int) -> CGFloat {
        let pattern = [12, 22, 32, 22, 12]
        let boosted = CGFloat(pattern[index]) * (0.45 + CGFloat(coordinator.inputMeterLevel) * 0.75)
        return max(7, boosted)
    }

    private func waveformHeight(for index: Int, maxHeight: CGFloat) -> CGFloat {
        let wave = abs(sin(Double(index) * 0.34))
        let emphasis = index % 17 == 0 ? 1.0 : 0.45
        let level = CGFloat(coordinator.inputMeterLevel)
        return min(maxHeight, 2 + CGFloat(wave) * maxHeight * 0.42 * (0.25 + level) + CGFloat(emphasis) * 5 * level)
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
        return 22 + wave * 17 + level * (30 + wave * 28)
    }

    private func radialBarColor(for index: Int) -> Color {
        let progress = Double(index) / 112
        if progress < 0.45 {
            return .cyan
        }

        if progress < 0.72 {
            return .blue
        }

        return .purple
    }
}
