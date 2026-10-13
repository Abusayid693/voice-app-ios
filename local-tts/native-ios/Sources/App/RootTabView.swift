import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum AppTab: Hashable, CaseIterable {
    case shelf
    case tools
    case library
    case stats

    var title: String {
        switch self {
        case .shelf: return "My Shelf"
        case .stats: return "Stats"
        case .tools: return "Tools"
        case .library: return "Library"
        }
    }

    // System metadata for the hidden native tab bar. The visible custom row
    // uses code-native DesignSystem artwork below.
    var systemImage: String {
        switch self {
        case .shelf: return "books.vertical"
        case .stats: return "chart.bar.xaxis"
        case .tools: return "wrench.and.screwdriver"
        case .library: return "rectangle.stack"
        }
    }

    var icon: TabNavigationIconKind {
        switch self {
        case .shelf: return .shelf
        case .stats: return .stats
        case .tools: return .tools
        case .library: return .library
        }
    }

    private var usesLightSurface: Bool { self == .shelf || self == .stats }

    var colorScheme: ColorScheme { usesLightSurface ? .light : .dark }
    var background: Color { usesLightSurface ? BookShelfPalette.background : .appBackground }
}

struct ReaderRoute: Identifiable, Hashable {
    let id = UUID()
    let project: SavedGeneration
    let initialPageIndex: Int?
    /// Only set when `initialPageIndex` is — a route that defers to the
    /// project's saved page defers to its saved chunk too. Today the one
    /// caller is the mini player expanding onto the chunk that's sounding.
    var initialChunkIndex: Int?
    let initialSurfaceMode: ReaderSurfaceMode?
}

/// App-level tabs and presentation state. Each tab keeps its own navigation
/// stack while a reader push replaces the complete tab surface.
struct RootTabView: View {
    let app: AppEnvironment

    @ObservedObject private var library: LibraryViewModel
    @ObservedObject private var player: BookAudioPlayer

    @State private var selectedTab: AppTab = .shelf
    // Keep the tap event above the drawer's hosting boundary so replacing
    // its root content cannot reset the icon animation trigger.
    @State private var tabSelectionPulse = 0
    @State private var readerRoute: ReaderRoute?
    @State private var readerOwnerTab: AppTab?
    @State private var isSettingsPresented = false
    @State private var isDocumentPickerPresented = false
    @State private var isShelfDetailPresented = false
    @State private var statsRefreshToken = 0
    @ScaledMetric(relativeTo: .caption) private var tabRowHeight = AppTabBarMetrics.rowHeight

    init(app: AppEnvironment) {
        self.app = app
        _library = ObservedObject(wrappedValue: app.library)
        _player = ObservedObject(wrappedValue: app.player)
    }

    var body: some View {
        SettingsDrawerPresentation(
            viewModel: app.tts,
            previewPlayer: app.previewPlayer,
            isPresented: $isSettingsPresented,
            isEdgeSwipeEnabled: selectedTab == .shelf
                && readerRoute == nil
                && !isShelfDetailPresented
                && !isDocumentPickerPresented,
            content: tabs)
        .ignoresSafeArea(.container)
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .fileImporter(
            isPresented: $isDocumentPickerPresented,
            allowedContentTypes: [.pdf, .epub],
            allowsMultipleSelection: false,
            onCompletion: importDocument)
        .preferredColorScheme(selectedTab.colorScheme)
        .onChange(of: selectedTab) { _, tab in
            if tab == .stats { statsRefreshToken &+= 1 }
        }
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            Tab(AppTab.shelf.title, systemImage: AppTab.shelf.systemImage, value: AppTab.shelf) {
                tabRoot {
                    NavigationStack {
                        ImportHomeView(
                            libraryViewModel: library,
                            app: app,
                            isBookDetailPresented: $isShelfDetailPresented,
                            onPresentSettings: { isSettingsPresented = true },
                            onAddBooks: presentDocumentPicker,
                            onOpenReader: openReader)
                            .navigationDestination(item: readerBinding(for: .shelf)) {
                                readerDestination($0)
                            }
                    }
                }
            }

            Tab(AppTab.tools.title, systemImage: AppTab.tools.systemImage, value: AppTab.tools) {
                tabRoot {
                    NavigationStack {
                        ToolsView(
                            libraryViewModel: library,
                            app: app,
                            onAddBooks: presentDocumentPicker,
                            onOpenProject: { project in
                                openReader(
                                    ReaderRoute(
                                        project: project,
                                        initialPageIndex: nil,
                                        initialSurfaceMode: nil))
                            },
                            onImportDownloadedBook: { url, format in
                                await app.pdfImports.importBook(
                                    from: url,
                                    format: format,
                                    engine: .kokoroAne,
                                    voiceName: app.tts.kokoroVoice)
                            })
                            .navigationDestination(item: readerBinding(for: .tools)) {
                                readerDestination($0)
                            }
                    }
                }
            }

            Tab(AppTab.library.title, systemImage: AppTab.library.systemImage, value: AppTab.library) {
                tabRoot {
                    NavigationStack {
                        LibraryTabView(
                            viewModel: library,
                            onOpenProject: { project in
                                openReader(
                                    ReaderRoute(
                                        project: project,
                                        initialPageIndex: nil,
                                        initialSurfaceMode: nil))
                            },
                            onListenToProject: { project in
                                openReader(
                                    ReaderRoute(
                                        project: project,
                                        initialPageIndex: nil,
                                        initialSurfaceMode: .audio))
                            },
                            onProjectUnavailable: { player.stopIfActive(projectID: $0) })
                            .navigationDestination(item: readerBinding(for: .library)) {
                                readerDestination($0)
                            }
                    }
                }
            }

            Tab(AppTab.stats.title, systemImage: AppTab.stats.systemImage, value: AppTab.stats) {
                tabRoot {
                    ReadingStatsView(
                        readingStats: app.readingStats,
                        refreshToken: statsRefreshToken,
                        coverURL: { library.coverURL(for: $0) })
                }
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .overlay(alignment: .bottom) {
            if readerRoute == nil {
                bottomChrome
            }
        }
        // Apply this inside the drawer's UIHostingController as well as on
        // its outer representable, keeping chrome behind the rename keyboard.
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    private var bottomChromeHeight: CGFloat {
        tabRowHeight + (player.activeRef == nil ? 0 : 70)
    }

    private var bottomChrome: some View {
        VStack(spacing: 0) {
            if player.activeRef != nil {
                MiniPlayerBar(player: player, onExpand: openPlayingBook)
                    .padding(.horizontal, 19)
                    .padding(.bottom, 10)
            }

            AppTabBar(selection: $selectedTab, selectionPulse: $tabSelectionPulse)
                .frame(height: tabRowHeight)
                .background {
                    // Anchor the band to the tab row, so the mini player
                    // never makes the blur taller. Only a short fade extends
                    // above the icons; the bottom reaches the home indicator.
                    TabBarProgressiveBackdrop(baseColor: selectedTab.background)
                        .padding(.top, -19.2)
                        .ignoresSafeArea(.container, edges: .bottom)
                }
        }
        .environment(\.colorScheme, selectedTab.colorScheme)
        .allowsHitTesting(!isShelfDetailPresented)
        .accessibilityHidden(isShelfDetailPresented)
    }

    private func tabRoot<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if readerRoute == nil {
                    Color.clear
                        .frame(height: bottomChromeHeight)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .toolbar(.hidden, for: .tabBar)
    }

    private func openReader(_ route: ReaderRoute) {
        readerOwnerTab = selectedTab
        readerRoute = route
    }

    private func readerBinding(for tab: AppTab) -> Binding<ReaderRoute?> {
        Binding(
            get: { readerOwnerTab == tab ? readerRoute : nil },
            set: { newValue in
                if let newValue {
                    readerOwnerTab = tab
                    readerRoute = newValue
                } else if readerOwnerTab == tab {
                    readerRoute = nil
                    readerOwnerTab = nil
                }
            })
    }

    private func readerDestination(_ route: ReaderRoute) -> some View {
        ChapterPlayerView(
            project: route.project,
            initialPageIndex: route.initialPageIndex,
            initialChunkIndex: route.initialChunkIndex,
            initialSurfaceMode: route.initialSurfaceMode,
            library: library,
            player: player,
            viewModel: app.tts,
            previewPlayer: app.previewPlayer,
            readingStats: app.readingStats)
            .toolbar(.hidden, for: .tabBar)
    }

    private func openPlayingBook() {
        guard
            let ref = player.activeRef,
            let project = library.project(for: ref.projectID)
        else { return }

        selectedTab = .shelf
        Task { @MainActor in
            await Task.yield()
            openReader(
                ReaderRoute(
                    project: project,
                    initialPageIndex: ref.pageIndex,
                    initialChunkIndex: player.currentChunkIndex,
                    initialSurfaceMode: .audio))
        }
    }

    private func presentDocumentPicker() {
        Task { @MainActor in
            await Task.yield()
            isDocumentPickerPresented = true
        }
    }

    private func importDocument(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        Task {
            await app.pdfImports.importBook(
                from: url,
                engine: .kokoroAne,
                voiceName: app.tts.kokoroVoice)
        }
    }
}

private enum AppTabBarMetrics {
    static let controlHeight: CGFloat = 56
    static let groupInset: CGFloat = 4
    static let verticalPadding: CGFloat = 6
    static let rowHeight = controlHeight + verticalPadding * 2
}

/// Icon-only chrome over the retained system TabView. UIKit owns the left
/// group's Liquid Glass selection lens; Stats remains a separate button.
private struct AppTabBar: View {
    @Binding var selection: AppTab
    @Binding var selectionPulse: Int

    var body: some View {
        HStack(spacing: 16) {
            if #available(iOS 26.0, *) {
                NativePrimaryTabBar(selection: $selection)
                    .frame(maxWidth: .infinity)
                    .frame(height: AppTabBarMetrics.controlHeight)
            } else {
                HStack(spacing: 3) {
                    fallbackTabButton(.shelf)
                    fallbackTabButton(.tools)
                    fallbackTabButton(.library)
                }
                .padding(AppTabBarMetrics.groupInset)
                .background(.ultraThinMaterial, in: Capsule())
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            statsButton
        }
        .padding(.horizontal, 20)
        .padding(.vertical, AppTabBarMetrics.verticalPadding)
    }

    private var unselectedColor: Color {
        .tabInactive(for: selection.colorScheme)
    }

    @ViewBuilder
    private var statsButton: some View {
        if #available(iOS 26.0, *) {
            tabControl(.stats, isSelected: selection == .stats)
                .glassEffect(
                    selection == .stats
                        ? .regular.tint(Color.tabSelected).interactive()
                        : .regular.interactive(),
                    in: Circle())
        } else {
            fallbackTabButton(.stats)
        }
    }

    private func fallbackTabButton(_ tab: AppTab) -> some View {
        tabControl(tab, isSelected: selection == tab)
            .background {
                if selection == tab {
                    Circle().fill(Color.tabSelected)
                } else if tab == .stats {
                    Circle().fill(.ultraThinMaterial)
                }
            }
    }

    private func tabControl(_ tab: AppTab, isSelected: Bool) -> some View {
        Button {
            selection = tab
            selectionPulse &+= 1
        } label: {
            AnimatedTabIcon(
                tab: tab,
                isSelected: isSelected,
                selectionPulse: selectionPulse)
                .foregroundStyle(isSelected ? Color.white : unselectedColor)
                .frame(
                    width: buttonDiameter(for: tab),
                    height: buttonDiameter(for: tab))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func buttonDiameter(for tab: AppTab) -> CGFloat {
        tab == .stats
            ? AppTabBarMetrics.controlHeight
            : AppTabBarMetrics.controlHeight - 2 * AppTabBarMetrics.groupInset
    }
}

/// A real tab bar supplies the moving/refracting selection lens and native
/// touch tracking. Do not replace its appearance or layer a second glass
/// surface over it: that removes the system interaction shown in the reference.
@available(iOS 26.0, *)
private struct NativePrimaryTabBar: UIViewRepresentable {
    @Binding var selection: AppTab
    private static let tabs: [AppTab] = [.shelf, .tools, .library]

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeUIView(context: Context) -> NativeTabBarHost {
        let host = NativeTabBarHost()
        let bar = host.tabBar
        bar.delegate = context.coordinator
        bar.itemPositioning = .fill
        bar.clipsToBounds = false
        // Render our existing artwork once when the control is created.
        // UIKit retains these template images through selection and drag frames.
        bar.items = Self.tabs.enumerated().map { index, tab in
            let item = UITabBarItem(
                title: nil,
                image: icon(for: tab, selected: false, scale: context.environment.displayScale),
                selectedImage: icon(for: tab, selected: true, scale: context.environment.displayScale))
            item.tag = index
            item.accessibilityLabel = tab.title
            return item
        }
        return host
    }

    func updateUIView(_ host: NativeTabBarHost, context: Context) {
        let bar = host.tabBar
        context.coordinator.selection = $selection
        let style: UIUserInterfaceStyle = selection.colorScheme == .light ? .light : .dark
        if bar.overrideUserInterfaceStyle != style {
            bar.overrideUserInterfaceStyle = style
        }
        bar.tintColor = UIColor(Color.tabSelected)
        bar.unselectedItemTintColor = UIColor(Color.tabInactive(for: selection.colorScheme))

        let selectedItem = Self.tabs.firstIndex(of: selection).flatMap { index in
            bar.items?.first { $0.tag == index }
        }
        // Avoid resetting UIKit's active lens on an unrelated root update.
        // Stats clears the left selection rather than leaving two tabs active.
        if bar.selectedItem !== selectedItem {
            bar.selectedItem = selectedItem
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: NativeTabBarHost, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 240, height: AppTabBarMetrics.controlHeight)
    }

    static func dismantleUIView(_ host: NativeTabBarHost, coordinator: Coordinator) {
        host.tabBar.delegate = nil
    }

    /// UIKit includes floating-bar gutters in its bounds and fitting size.
    /// Measure the visible control group's insets, then expand the *unscaled*
    /// bar behind those gutters so its platter fills our shared 56pt slot.
    final class NativeTabBarHost: UIView {
        let tabBar = EmbeddedTabBar()
        private var laidOutSize: CGSize?

        init() {
            super.init(frame: .zero)
            clipsToBounds = false
            addSubview(tabBar)
            registerForTraitChanges([
                UITraitHorizontalSizeClass.self,
                UITraitVerticalSizeClass.self,
                UITraitPreferredContentSizeCategory.self,
            ]) { (host: NativeTabBarHost, _: UITraitCollection) in
                host.laidOutSize = nil
                host.setNeedsLayout()
            }
        }

        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard bounds.width > 0, bounds.height > 0, laidOutSize != bounds.size else { return }

            UIView.performWithoutAnimation {
                tabBar.frame = CGRect(origin: .zero, size: bounds.size)
                tabBar.layoutIfNeeded()

                // Read public view geometry only. No private UIKit class names
                // or changes to its internal views/gestures/selection lens.
                guard let group = tabBar.subviews
                    .filter({ !$0.isHidden && Self.containsControl($0) })
                    .max(by: { $0.bounds.width < $1.bounds.width })
                else { return }
                let visible = group.convert(group.bounds, to: tabBar)
                guard visible.width > 0, visible.height > 0 else { return }
                let insets = UIEdgeInsets(
                    top: max(0, visible.minY),
                    left: max(0, visible.minX),
                    bottom: max(0, tabBar.bounds.height - visible.maxY),
                    right: max(0, tabBar.bounds.width - visible.maxX))
                tabBar.frame = CGRect(
                    x: -insets.left, y: -insets.top,
                    width: bounds.width + insets.left + insets.right,
                    height: bounds.height + insets.top + insets.bottom)
                tabBar.layoutIfNeeded()
                // Leave the native layout alone during subsequent tap/drag
                // updates; recalibrate only for a size or layout-trait change.
                laidOutSize = bounds.size
            }
        }

        private static func containsControl(_ view: UIView) -> Bool {
            view is UIControl || view.subviews.contains(where: containsControl)
        }
    }

    final class EmbeddedTabBar: UITabBar {
        // RootTabView already positions the visible chrome above the safe area.
        // The invisible UIKit gutters must not reserve that safe area again.
        override var safeAreaInsets: UIEdgeInsets { .zero }
    }

    private func icon(for tab: AppTab, selected: Bool, scale: CGFloat) -> UIImage? {
        let renderer = ImageRenderer(
            content: TabNavigationIcon(kind: tab.icon, isSelected: selected)
                .foregroundStyle(Color.black)
                .frame(width: 26, height: 26))
        renderer.scale = scale
        return renderer.uiImage?.withRenderingMode(.alwaysTemplate)
    }

    final class Coordinator: NSObject, UITabBarDelegate {
        var selection: Binding<AppTab>

        init(selection: Binding<AppTab>) { self.selection = selection }

        func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
            guard NativePrimaryTabBar.tabs.indices.contains(item.tag) else { return }
            selection.wrappedValue = NativePrimaryTabBar.tabs[item.tag]
        }
    }
}

/// Local presentation state animates the artwork only. The task runs for a
/// newly mounted selected icon as well as subsequent taps, so a tab/hosting
/// update cannot swallow the first activation. SwiftUI cancels the sequence
/// on a new trigger or disappearance; no delayed completion can replay it.
private struct AnimatedTabIcon: View {
    let tab: AppTab
    let isSelected: Bool
    let selectionPulse: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var motion: CGFloat = 0

    private struct Trigger: Equatable {
        let selected: Bool
        let pulse: Int
        let reduceMotion: Bool
    }

    var body: some View {
        TabNavigationIcon(kind: tab.icon, isSelected: isSelected)
            .frame(width: 26, height: 26)
            .scaleEffect(1 - 0.38 * motion)
            .rotationEffect(.degrees(flatTurn * Double(motion)))
            .rotation3DEffect(
                .degrees(tab == .shelf ? -50 * Double(motion) : 0),
                axis: (x: 0, y: 1, z: 0),
                anchor: .leading,
                perspective: 0.3)
            .task(
                id: Trigger(
                    selected: isSelected,
                    pulse: selectionPulse,
                    reduceMotion: reduceMotion)
            ) {
                await animateSelection()
            }
            .accessibilityHidden(true)
    }

    @MainActor
    private func animateSelection() async {
        guard isSelected, !reduceMotion else {
            var transaction = Transaction(animation: nil)
            transaction.disablesAnimations = true
            withTransaction(transaction) { motion = 0 }
            return
        }

        // Let a newly mounted icon render its neutral pose before starting.
        do { try await Task.sleep(for: .milliseconds(20)) }
        catch { return }

        withAnimation(.easeOut(duration: 0.12)) {
            motion = 1
        }

        do { try await Task.sleep(for: .milliseconds(120)) }
        catch { return }

        withAnimation(.spring(response: 0.34, dampingFraction: 0.65)) {
            motion = 0
        }
    }

    private var flatTurn: Double {
        switch tab {
        case .shelf: return 0
        case .stats: return 0
        case .tools: return -18
        case .library: return -24
        }
    }
}

private struct TabBarProgressiveBackdrop: View {
    let baseColor: Color

    var body: some View {
        // No blur — the gradient's own stops carry the "progressive" read.
        // Only a thin sliver at the very top is fully clear; opacity climbs
        // sharply right after that so whatever's scrolling underneath the
        // tab icons is mostly covered, not just lightly tinted. A ~1.5x
        // pass on these stops read as too harsh; this is the ~1.1x tuning
        // that followed it instead.
        LinearGradient(
            stops: [
                .init(color: baseColor.opacity(0), location: 0),
                .init(color: baseColor.opacity(0.09), location: 0.06),
                .init(color: baseColor.opacity(0.66), location: 0.26),
                .init(color: baseColor.opacity(0.99), location: 0.55),
                .init(color: baseColor.opacity(1.0), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview {
    RootTabView(app: .preview())
}
