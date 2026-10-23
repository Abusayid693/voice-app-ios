import Hugeicons
import SwiftUI
import UIKit

private enum HomeStartPhase: Hashable, CaseIterable {
    case books, voices, reading, playback
}

private struct HomeStartRun: Hashable {
    let phase: HomeStartPhase
    let canAnimate: Bool
    let navigationID: UUID
}

/// One-time welcome with textured book covers and a listening portrait.
struct HomeStartView: View {
    let isActive: Bool
    /// App Journey is over it. Pauses the demo without resetting the reveal,
    /// so returning shows the page as it was rather than replaying it.
    var isCovered = false
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var headlineSize: CGFloat = 24
    @State private var stage = 0
    @State private var isLeaving = false
    @State private var phase: HomeStartPhase = .books
    @State private var navigationID = UUID()
    @AccessibilityFocusState private var isHeadingFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { featureGeometry in
                VStack(spacing: 0) {
                    headline
                        .font(.system(size: headlineSize, weight: .medium))
                        .foregroundStyle(Color.appPrimaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .frame(maxWidth: .infinity)
                        .contentTransition(.opacity)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: phase)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityHint("Import books, choose a voice, read along with word highlighting, and keep listening page after page with your screen locked.")
                        .accessibilityFocused($isHeadingFocused)
                        .accessibilityValue("Feature \((HomeStartPhase.allCases.firstIndex(of: phase) ?? 0) + 1) of \(HomeStartPhase.allCases.count)")
                        .accessibilityAction(named: "Previous feature") { changePhase(by: -1) }
                        .accessibilityAction(named: "Next feature") { changePhase(by: 1) }
                        .padding(.horizontal, 24)
                        .padding(.top, 14)
                        .padding(.bottom, 8)
                        .modifier(HomeStartReveal(isVisible: stage >= 1, distance: 0))
                        .offset(y: 20)
                        .zIndex(3)

                    GeometryReader { geometry in
                        let graphicSize = CGSize(
                            width: max(0, geometry.size.width - 48),
                            height: min(max(geometry.size.height * 0.68, 240), 420))
                        ScrollView {
                            VStack(spacing: 0) {
                                Spacer(minLength: 8)

                                HomeStartHero(
                                    isRevealed: stage >= 1,
                                    isActive: isActive && !isLeaving && !isCovered && stage >= 1,
                                    phase: $phase,
                                    navigationID: $navigationID)
                                .frame(height: graphicSize.height)
                                .padding(.top, 18)
                                .modifier(HomeStartReveal(isVisible: stage >= 1, distance: 0))
                                .offset(y: 40)

                                HomeStartArrow()
                                    .trim(from: 0, to: stage >= 2 ? 1 : 0)
                                    .stroke(
                                        Color.tabSelected.opacity(0.85),
                                        style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                                    .frame(width: 56, height: 76)
                                    .scaleEffect(0.765)
                                    .padding(.top, 16)
                                    .animation(
                                        reduceMotion ? nil : .easeInOut(duration: 0.65),
                                        value: stage >= 2)
                                    .accessibilityHidden(true)
                                    .offset(y: 35)

                                Spacer(minLength: 12)
                            }
                            .padding(.horizontal, 24)
                            .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                        }
                        .scrollIndicators(.hidden)
                        .scrollClipDisabled()
                        .scrollBounceBehavior(.basedOnSize)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { location in
                    changePhase(by: location.x < featureGeometry.size.width / 2 ? -1 : 1)
                }
            }

            VStack(spacing: 12) {
                Button(action: continueFlow) {
                    HStack(spacing: 10) {
                        Text("Get Started")
                        Image(systemName: "arrow.right")
                    }
                    .frame(minHeight: 24)
                }
                .buttonStyle(.primary)
                .disabled(stage < 3 || isLeaving || isCovered || !isActive)
                .accessibilityHint("Start App Journey to explore the app's features")

                Text("Your books. Your voice. Your pace.")
                    .font(.footnote)
                    .foregroundStyle(Color.appTertiaryText)
                    .multilineTextAlignment(.center)

                connectionFooter
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .modifier(HomeStartReveal(isVisible: stage >= 3, distance: 12))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .task(id: isActive) {
            guard isActive else {
                stage = 0
                return
            }
            do {
                if reduceMotion {
                    stage = 3
                } else {
                    try await Task.sleep(for: .milliseconds(100))
                    stage = max(stage, 1)
                    try await Task.sleep(for: .milliseconds(240))
                    stage = max(stage, 2)
                    try await Task.sleep(for: .milliseconds(460))
                    stage = 3
                }
                try await Task.sleep(for: .milliseconds(350))
                isHeadingFocused = true
            } catch { /* A removed or covered welcome must not continue its reveal. */ }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced && isActive { stage = 3 }
        }
        .onChange(of: isCovered) { _, covered in
            if !covered { isLeaving = false }
        }
        .allowsHitTesting(!isCovered)
        .accessibilityHidden(isCovered)
    }

    private var headline: Text {
        switch phase {
        case .voices:
            Text("Find your perfect \(Text("voice").foregroundColor(.tabSelected)).")
        case .books:
            Text("Your \(Text("books").foregroundColor(.tabSelected)), ready to speak.")
        case .reading:
            Text("Follow every \(Text("word").foregroundColor(.tabSelected)).")
        case .playback:
            Text("Keep \(Text("listening").foregroundColor(.tabSelected)), screen locked.")
        }
    }

    private func changePhase(by direction: Int) {
        guard isActive, !isLeaving, stage >= 1,
              let current = HomeStartPhase.allCases.firstIndex(of: phase) else { return }
        let phases = HomeStartPhase.allCases
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            navigationID = UUID()
            phase = phases[(current + direction + phases.count) % phases.count]
        }
    }

    private var connectionFooter: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Rectangle()
                    .fill(Color.appTertiaryBackground.opacity(0.5))
                    .frame(height: 1)
                Text("Stay connected")
                    .font(.caption)
                    .foregroundStyle(Color.appSecondaryText)
                    .fixedSize()
                Rectangle()
                    .fill(Color.appTertiaryBackground.opacity(0.5))
                    .frame(height: 1)
            }

            HStack(spacing: 16) {
                Link(destination: URL(string: "mailto:abusayid693@gmail.com")!) {
                    Image(systemName: "envelope")
                        .font(.system(size: 21, weight: .regular))
                        .frame(width: 48, height: 48)
                        .background(Color.appSecondaryBackground, in: Circle())
                }
                .accessibilityLabel("Email us")

                // Replace the generic destination when the app's account is ready.
                Link(destination: URL(string: "https://www.instagram.com/")!) {
                    Hugeicons.instagram.image()
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                        .frame(width: 48, height: 48)
                        .background(Color.appSecondaryBackground, in: Circle())
                }
                .accessibilityLabel("Instagram")
            }
            .foregroundStyle(Color.appPrimaryText)
            .buttonStyle(.pressOpacity)

            // Placeholder destinations until the published policies are available.
            Text("[Privacy Policy](https://example.com/privacy)  ·  [Terms of Service](https://example.com/terms)")
                .font(.caption)
                .tint(Color.appSecondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
    }

    /// The journey slides over this page; `isLeaving` only blocks a second tap.
    private func continueFlow() {
        guard !isLeaving else { return }
        isLeaving = true
        onContinue()
    }
}

private struct HomeStartHero: View {
    let isRevealed: Bool
    let isActive: Bool
    @Binding var phase: HomeStartPhase
    @Binding var navigationID: UUID
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @State private var booksTravel: CGFloat = 0
    @State private var voicesTravel: CGFloat = 0

    private var canAnimate: Bool {
        isActive && scenePhase == .active && !reduceMotion && !voiceOverEnabled
    }

    var body: some View {
        GeometryReader { geometry in
            let runID = navigationID
            let layout = HomeStartArtworkLayout(size: geometry.size)
            let artworkScale: CGFloat = 0.8694
            let portraitHeight = layout.portraitHeight
            let faceCenter = CGPoint(
                x: layout.faceCenter.x * artworkScale,
                y: layout.faceCenter.y * artworkScale)
            let coverWidth = min(82, geometry.size.width * 0.22) * 0.9
            ZStack {
                HomeStartListeningBlob(isActive: canAnimate)
                    .frame(
                        width: portraitHeight * 0.58 * artworkScale,
                        height: portraitHeight * 0.58 * artworkScale)
                    .offset(x: faceCenter.x, y: faceCenter.y)
                    .modifier(HomeStartReveal(isVisible: isRevealed, distance: 16))
                    .zIndex(1)

                Image("HomeStartListener")
                    .resizable()
                    .scaledToFit()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .mask {
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black, location: 0.78),
                                .init(color: .clear, location: 1),
                            ], startPoint: .top, endPoint: .bottom)
                    }
                    .background {
                        // Block rear artwork inside the silhouette even where the photo fades out.
                        Image("HomeStartListener")
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .foregroundStyle(Color.appBackground)
                    }
                    .scaleEffect(artworkScale * 1.1)
                    .offset(y: 10)
                    .modifier(HomeStartReveal(isVisible: isRevealed, distance: 16))
                    .zIndex(2)

                HomeStartVoiceOrbit(
                    isActive: canAnimate && voicesTravel > 0,
                    travel: voicesTravel,
                    center: faceCenter)
                    .zIndex(0)

                cover("HomeStartKingSolomonsMines", title: "King Solomon's Mines", width: coverWidth, rotation: -10)
                    .modifier(HomeStartOrbitItem(
                        travel: booksTravel,
                        originY: -portraitHeight * 0.21,
                        destination: bookDestination(
                            x: -geometry.size.width * 0.35 + 10,
                            y: -geometry.size.height * 0.27 - 50,
                            center: faceCenter),
                        delay: 0,
                        hasMotion: canAnimate))
                    .zIndex(0)

                cover("HomeStartWhiteFang", title: "White Fang", width: coverWidth, rotation: 9)
                    .modifier(HomeStartOrbitItem(
                        travel: booksTravel,
                        originY: -portraitHeight * 0.21,
                        destination: bookDestination(
                            x: geometry.size.width * 0.34,
                            y: -geometry.size.height * 0.10 - 50,
                            center: faceCenter),
                        delay: 0.06,
                        hasMotion: canAnimate))
                    .zIndex(0)

                cover("HomeStartThirtyNineSteps", title: "The Thirty-Nine Steps", width: coverWidth, rotation: -7)
                    .modifier(HomeStartOrbitItem(
                        travel: booksTravel,
                        originY: -portraitHeight * 0.21,
                        destination: bookDestination(
                            x: -geometry.size.width * 0.32,
                            y: geometry.size.height * 0.31 - 60,
                            center: faceCenter),
                        delay: 0.12,
                        hasMotion: canAnimate))
                    .zIndex(0)

                if phase == .reading {
                    HomeStartReadAlong(isAnimating: canAnimate) {
                        guard canAnimate, phase == .reading, navigationID == runID else { return }
                        withAnimation(.easeInOut(duration: 0.35)) {
                            phase = .playback
                        }
                    }
                    .id(runID)
                    .frame(width: min(280, max(0, geometry.size.width - 16)))
                    .offset(y: portraitHeight * 0.20)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 12)))
                    .zIndex(3)
                }

                if phase == .playback {
                    HomeStartBackgroundPlayback(isAnimating: canAnimate) {
                        guard canAnimate, phase == .playback, navigationID == runID else { return }
                        withAnimation(.easeInOut(duration: 0.35)) {
                            phase = .books
                        }
                    }
                    .id(runID)
                    .frame(width: min(300, max(0, geometry.size.width - 16)))
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
                    .offset(y: -50)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 12)))
                    .zIndex(0)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: HomeStartRun(phase: phase, canAnimate: canAnimate, navigationID: navigationID)) {
            let runID = navigationID
            guard canAnimate else {
                reset(books: phase == .books ? 1 : 0, voices: phase == .voices ? 1 : 0)
                return
            }
            reset(books: 0, voices: 0)
            do {
                switch phase {
                case .books:
                    try await Task.sleep(for: .milliseconds(120))
                    guard navigationID == runID, phase == .books else { return }
                    booksTravel = 1
                    try await Task.sleep(for: .milliseconds(2_500))
                    booksTravel = HomeStartArtworkLayout.exitTravel
                    try await Task.sleep(for: .milliseconds(800))
                    guard navigationID == runID, phase == .books else { return }
                    reset(books: 0, voices: 0)
                    phase = .voices
                case .voices:
                    try await Task.sleep(for: .milliseconds(120))
                    guard navigationID == runID, phase == .voices else { return }
                    voicesTravel = 1
                    try await Task.sleep(for: .milliseconds(2_500))
                    voicesTravel = HomeStartArtworkLayout.exitTravel
                    try await Task.sleep(for: .milliseconds(950))
                    guard navigationID == runID, phase == .voices else { return }
                    reset(books: 0, voices: 0)
                    withAnimation(.easeInOut(duration: 0.35)) {
                        phase = .reading
                    }
                case .reading, .playback:
                    break // Each demo advances the loop after finishing its sequence.
                }
            } catch { /* Leaving the welcome or backgrounding cancels the loop. */ }
        }
    }

    private func bookDestination(x: CGFloat, y: CGFloat, center: CGPoint) -> CGSize {
        CGSize(
            width: center.x + (x - center.x) * 0.9,
            height: center.y + (y - center.y) * 0.9)
    }

    private func reset(books: CGFloat, voices: CGFloat) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            booksTravel = books
            voicesTravel = voices
        }
    }

    private func cover(
        _ asset: String, title: String, width: CGFloat, rotation: Double
    ) -> some View {
        SavedProjectSpineArtworkView(
            coverImage: UIImage(named: asset),
            title: title,
            size: CGSize(width: width, height: width * 1.45))
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .overlay {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(.black.opacity(0.14), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.3), radius: 8, y: 5)
            .rotationEffect(.degrees(rotation))
    }
}

/// Word changes redraw only this decorative preview, never the listening artwork.
private struct HomeStartReadAlong: View {
    let isAnimating: Bool
    let onFinished: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var wordSize: CGFloat = 16
    @State private var activeSentence = -1
    @State private var activeWord = -1

    private let sentences = [
        ["Every", "sentence", "comes", "alive."],
        ["Follow", "every", "spoken", "word."],
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Read along", systemImage: "text.alignleft")
                .font(.caption)
                .foregroundStyle(Color.appSecondaryText)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(sentences.indices, id: \.self) { sentence in
                    WordFlowLayout(horizontalSpacing: 2, verticalSpacing: 3) {
                        ForEach(sentences[sentence].indices, id: \.self) { word in
                            let isCurrent = activeSentence == sentence && activeWord == word
                            Text(sentences[sentence][word])
                                .font(.system(size: wordSize, design: .serif))
                                .foregroundStyle(isCurrent ? Color.primaryButtonText : Color.appPrimaryText)
                                .padding(.horizontal, 3)
                                .padding(.vertical, 3)
                                .background(
                                    isCurrent ? Color.primaryButtonBackground : .clear,
                                    in: RoundedRectangle(cornerRadius: 4))
                        }
                    }
                    .id(dynamicTypeSize)
                    .padding(4)
                    .background(
                        activeSentence == sentence ? Color.primaryButtonBackground.opacity(0.12) : .clear,
                        in: RoundedRectangle(cornerRadius: 7))
                }
            }
        }
        .padding(14)
        .background(Color.appSecondaryBackground, in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(Color.appPrimaryText.opacity(0.12), lineWidth: 0.5)
        }
        .shadow(color: Color.appBackground.opacity(0.5), radius: 14, y: 6)
        .task(id: isAnimating) {
            activeSentence = isAnimating ? -1 : 0
            activeWord = isAnimating ? -1 : 1
            guard isAnimating else { return }
            do {
                try await Task.sleep(for: .milliseconds(350))
                for sentence in sentences.indices {
                    for word in sentences[sentence].indices {
                        try Task.checkCancellation()
                        withAnimation(.easeInOut(duration: 0.12)) {
                            activeSentence = sentence
                            activeWord = word
                        }
                        try await Task.sleep(for: .milliseconds(250))
                    }
                }
                try await Task.sleep(for: .milliseconds(650))
                onFinished()
            } catch { /* Removing the card cancels the preview before it advances the phase. */ }
        }
    }
}

/// A silent, decorative lock-screen player; it never touches the real audio session.
private struct HomeStartBackgroundPlayback: View {
    let isAnimating: Bool
    let onFinished: () -> Void
    @State private var page = 12
    @State private var elapsed = 28
    @State private var progress: CGFloat = 28.0 / 30.0
    @State private var isPulsing = false

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Image("HomeStartKingSolomonsMines")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 44, height: 50)
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Page \(page)")
                            .font(.subheadline.weight(.semibold))
                            .contentTransition(.numericText())
                            .animation(.easeInOut(duration: 0.25), value: page)
                        Text("King Solomon's Mines")
                            .font(.caption)
                            .foregroundStyle(Color.appSecondaryText)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 2) {
                        ForEach(0..<5) { index in
                            Capsule()
                                .frame(width: 2, height: CGFloat([6, 12, 18, 10, 14][index]))
                                .scaleEffect(y: isPulsing ? 1 : 0.35)
                        }
                    }
                    .foregroundStyle(Color.appPrimaryText.opacity(0.8))
                }

                HStack(spacing: 8) {
                    Text(String(format: "0:%02d", elapsed))
                    GeometryReader { geometry in
                        Capsule()
                            .fill(Color.appPrimaryText.opacity(0.18))
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(Color.appPrimaryText)
                                    .frame(width: geometry.size.width * progress)
                            }
                    }
                    .frame(height: 3)
                    Text(String(format: "−0:%02d", 30 - elapsed))
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(Color.appSecondaryText)

                HStack(spacing: 40) {
                    Image(systemName: "gobackward.15")
                        .font(.system(size: 23))
                    Image(systemName: "pause.fill")
                        .font(.system(size: 29, weight: .semibold))
                    Image(systemName: "goforward.15")
                        .font(.system(size: 23))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(Color.appPrimaryText)
        .padding(16)
        .background { playerGlass }
        .task(id: isAnimating) {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                page = 12
                elapsed = 28
                progress = 28.0 / 30.0
                isPulsing = false
            }
            guard isAnimating else { return }
            withAnimation(.easeInOut(duration: 0.65).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
            do {
                try await Task.sleep(for: .milliseconds(350))
                withAnimation(.linear(duration: 2)) { progress = 1 }
                try await Task.sleep(for: .seconds(1))
                elapsed = 29
                try await Task.sleep(for: .seconds(1))
                // Advance straight into the next page while the playing indicator continues.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { progress = 0 }
                page = 13
                elapsed = 0
                try await Task.sleep(for: .milliseconds(50))
                for second in 1...2 {
                    withAnimation(.linear(duration: 1)) { progress = CGFloat(second) / 30 }
                    try await Task.sleep(for: .seconds(1))
                    elapsed = second
                }
                try await Task.sleep(for: .milliseconds(600))
                onFinished()
            } catch { /* Dismissal or backgrounding cancels the demonstration. */ }
        }
    }

    @ViewBuilder
    private var playerGlass: some View {
        if #available(iOS 26.0, *) {
            Color.clear
                .glassEffect(
                    .regular.tint(Color.appSecondaryBackground.opacity(0.35)),
                    in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.appPrimaryText.opacity(0.2), lineWidth: 0.75)
                }
        }
    }
}

/// Only this small shape redraws continuously; the portrait and covers stay static.
private struct HomeStartListeningBlob: View {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if isActive && !reduceMotion && scenePhase == .active {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                    blob(phase: CGFloat(timeline.date.timeIntervalSinceReferenceDate * 1.4))
                }
            } else {
                blob(phase: 0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func blob(phase: CGFloat) -> some View {
        BlobShape(amplitude: 0.65, phase: phase)
            .fill(Color.appSecondaryBackground)
    }
}

private struct HomeStartReveal: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isVisible: Bool
    let distance: CGFloat
    var horizontalDistance: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .offset(
                x: isVisible || reduceMotion ? 0 : horizontalDistance,
                y: isVisible || reduceMotion ? 0 : distance)
            .animation(
                reduceMotion ? nil : .spring(response: 0.65, dampingFraction: 0.9),
                value: isVisible)
            .accessibilityHidden(!isVisible)
    }
}

private struct HomeStartArrow: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }

        var path = Path()
        // Sweep from the upper right into one open loop, then down toward the CTA.
        path.move(to: point(0.94, 0.10))
        path.addCurve(
            to: point(0.12, 0.23),
            control1: point(0.61, 0.30),
            control2: point(0.31, 0.35))
        path.addCurve(
            to: point(0.15, 0.06),
            control1: point(0.01, 0.16),
            control2: point(0.02, 0.03))
        path.addCurve(
            to: point(0.42, 0.32),
            control1: point(0.31, 0.08),
            control2: point(0.42, 0.17))
        path.addCurve(
            to: point(0.50, 0.94),
            control1: point(0.42, 0.53),
            control2: point(0.42, 0.77))
        path.move(to: point(0.34, 0.86))
        path.addLine(to: point(0.50, 0.94))
        path.addQuadCurve(to: point(0.65, 0.81), control: point(0.55, 0.86))
        return path
    }
}

#Preview {
    HomeStartView(isActive: true, onContinue: {})
}
