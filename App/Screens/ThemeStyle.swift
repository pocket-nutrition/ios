// SPDX-License-Identifier: MPL-2.0

import SwiftUI

extension EnvironmentValues {
    /// The theme every screen draws with, set once at the root (`RootTabView`). A view names a role of it and
    /// never asks which theme it is.
    @Entry var pnTheme: PnTheme = .default

    /// The colours of a screen's header: the theme's, on a page and on a sheet alike.
    var pnHeader: PnHeader { PnHeader(theme: pnTheme) }

    /// Whether these views stand on a sheet or a panel, which `pnSheet` says at the root of its content.
    @Entry var pnIsOnSheet = false

    /// The ground under these views: the screen's on a page, the sheet's on a sheet or a panel.
    var pnGround: Color { pnIsOnSheet ? pnTheme.sheetGround : pnTheme.screenGround }
}

extension View {
    /// For the content of a sheet or of a panel over the page: what it holds stands on the theme's sheet
    /// ground (`pnGround`), and so do the sheets it opens in turn.
    func pnSheet() -> some View { environment(\.pnIsOnSheet, true) }
}

/// What a screen's header is drawn with: the band behind the status bar, the navigation icons and the title,
/// and what stands on it.
struct PnHeader {
    let background: Color
    /// The title, plain icons and the key figure under the title.
    let foreground: Color
    /// The second line under the title.
    let foregroundSoft: Color
    /// Text actions and tinted icons.
    let tint: Color
    /// How far the band continues under the first card of the page.
    let overlap: CGFloat
    /// Light status bar and bar icons.
    let isDark: Bool
    /// Whether the band stands out from the ground: only then is the bar given a ground of its own, so that a
    /// header of the ground's colour keeps the system's bar exactly.
    let isBand: Bool
    /// Whether the buttons on the header are drawn by the app: on a dark band a button is an opaque shape in
    /// the header's foreground with its text or icon in the band's colour, the header's two colours swapped.
    /// The system's glass takes its shade from the device there, and came out grey on a phone.
    let hasOpaqueControls: Bool
    let controlBackground: Color
    let controlForeground: Color
    /// An icon in a bar button, for a label that sets its own colour: on the app's shape where it draws one,
    /// on the header itself elsewhere.
    var barIcon: Color { hasOpaqueControls ? controlForeground : foreground }

    init(theme: PnTheme) {
        background = theme.headerBackground
        foreground = theme.headerForeground
        foregroundSoft = theme.headerForegroundSoft
        tint = theme.headerTint
        overlap = theme.headerOverlap
        isDark = theme.isHeaderDark
        isBand = theme.headerBackground != theme.screenGround
        hasOpaqueControls = isBand && isDark
        controlBackground = theme.headerForeground
        controlForeground = theme.headerBackground
    }
}

// MARK: - Screen

extension EnvironmentValues {
    /// Where the navigation bar ends, from the top of the screen: measured by `pnScreen` for the band its
    /// content keeps under the bar.
    @Entry var pnBarBottom: CGFloat = 0
}

extension View {
    /// A screen under a navigation bar: the theme's ground, the sheet's own on a sheet (`pnSheet`). The header's
    /// band is drawn by the screen's content (`pnHeaderBand`, `pnListHeaderBand`, `pnHeaderBlock`), which this
    /// tells where the bar ends.
    ///
    /// `fixedHeader`: the top of the screen does not scroll (a search field over a list), so nothing ever
    /// passes under the bar. Only for a screen with a small title: a large one is drawn in the scroll view
    /// the bar follows.
    func pnScreen(fixedHeader: Bool = false) -> some View { modifier(PnScreenModifier(fixedHeader: fixedHeader)) }

    /// The header's band, for the content of a page, scrolling or not: from the bar down to `depth` under the
    /// top of this view, and kept under the bar when the content scrolls. `depth` is the content's top padding
    /// when a card comes first: the theme's overlap is added to it, and the card sits half on the band. With
    /// `overlapsCard` false the band stops at `depth`, for a page whose first element is not a card. Paint
    /// only, nothing moves.
    func pnHeaderBand(depth: CGFloat = 0, overlapsCard: Bool = true) -> some View {
        modifier(PnHeaderBandModifier(depth: depth, overlapsCard: overlapsCard))
    }

    /// The content of a page that fits it without scrolling, centred in the page: an empty state. It takes
    /// all the height it is offered, and carries the header's band.
    func pnFittingPage() -> some View { modifier(PnFittingPageModifier()) }

    /// `pnHeaderBand` for a `List`, whose content is the system's: the band is drawn behind the list and follows
    /// its scrolling. Before `pnScreen`, so the band lies over the ground.
    /// `inlineTitle`: the page's title is always in the bar, so the rows stop at the bar from the start.
    func pnListHeaderBand(depth: CGFloat = 0, overlapsCard: Bool = true, inlineTitle: Bool = false) -> some View {
        modifier(PnListHeaderBandModifier(depth: depth, overlapsCard: overlapsCard, inlineTitle: inlineTitle))
    }

    /// For the first screen of a sheet's navigation stack: the stack's bar takes the header's title colours,
    /// as the bars of the tabs' pages take theirs (`NavigationBarStyle`). A sheet's bar is outside the tabs.
    func pnSheetBar() -> some View { background(PnSheetBarStyler()) }

    /// Continues the header's band behind this view, which is header content written in the page (a date, a
    /// key figure, a title that wraps): from the bar down to `below` under its bottom edge. `bleed` is the
    /// horizontal padding of the content it sits in, so the band reaches both edges of the screen. Pass
    /// `overlapsCard` when a card comes next, for the theme's overlap. The page's content still takes
    /// `pnHeaderBand`, which keeps the band under the bar.
    func pnHeaderBlock(bleed: CGFloat, below: CGFloat = 0, overlapsCard: Bool = false) -> some View {
        modifier(PnHeaderBlockModifier(bleed: bleed, below: below, overlapsCard: overlapsCard))
    }
}

/// The band of a page's header.
///
/// On iOS 26 the bar has no ground of its own: the system draws the bar's buttons for what the page's
/// content shows under them, and a large title scrolls with that content. The band is therefore part of
/// the content: a ground behind its top, and a strip that stays under the bar while the rest scrolls.
/// SwiftUI's own bar ground is not used: it replaces the title's serif and colour, and the system does not
/// read it. The status bar's icons, which the system would pick the same way, are pinned by `StatusBar`.
///
/// Before iOS 26 the title is in the bar, which takes the band as its ground.
private struct PnScreenModifier: ViewModifier {
    let fixedHeader: Bool
    @Environment(\.pnGround) private var ground
    @Environment(\.pnHeader) private var header
    @State private var barBottom: CGFloat = 0

    func body(content: Content) -> some View {
        if !header.isBand {
            content.background(ground)
        } else if #available(iOS 26.0, *) {
            content
                .environment(\.pnBarBottom, barBottom)
                .background {
                    // The system reads what a scroll view shows under the bar. Where none reaches the bar,
                    // one that never scrolls holds the band there.
                    if fixedHeader {
                        ScrollView { Color.clear.frame(height: 1) }
                            .scrollDisabled(true)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                            .background(alignment: .top) {
                                header.background.ignoresSafeArea(edges: .top).frame(height: 0)
                            }
                    }
                }
                .background(ground)
                // The system veils the top of a scrolled view, which tints the band: darker on iOS 26,
                // lighter on iOS 27. The band is opaque and needs no veil to stand off the content.
                .scrollEdgeEffectHidden(true, for: .top)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.safeAreaInsets.top
                } action: { top in
                    barBottom = top
                }
        } else {
            content
                .background(ground)
                .toolbarBackground(header.background, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbarColorScheme(header.isDark ? .dark : .light, for: .navigationBar)
        }
    }
}

/// The part of the band above its lower edge: far enough to cover the bar and a pull down.
private let bandReach: CGFloat = 1000

/// The strip of the band that stays under the bar, drawn over the top of the content it is given.
@available(iOS 26.0, *)
private struct PnPinnedBand: View {
    @Environment(\.pnHeader) private var header
    @Environment(\.pnBarBottom) private var barBottom

    var body: some View {
        GeometryReader { proxy in
            header.background
                .frame(height: bandReach)
                .offset(y: barBottom - proxy.frame(in: .global).minY - bandReach)
        }
        .frame(height: 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct PnHeaderBandModifier: ViewModifier {
    let depth: CGFloat
    let overlapsCard: Bool
    @Environment(\.pnHeader) private var header

    func body(content: Content) -> some View {
        if !header.isBand {
            content
        } else if #available(iOS 26.0, *) {
            content
                .background(alignment: .top) {
                    header.background
                        .frame(height: bandReach + depth + (overlapsCard ? header.overlap : 0))
                        .offset(y: -bandReach)
                }
                .overlay(alignment: .top) { PnPinnedBand() }
        } else {
            // The bar carries the band; under it, only what the first card overlaps.
            content.background(alignment: .top) {
                header.background
                    .frame(height: bandReach + depth + (overlapsCard ? header.overlap : 0))
                    .offset(y: -bandReach)
            }
        }
    }
}

private struct PnFittingPageModifier: ViewModifier {
    @Environment(\.pnHeader) private var header

    func body(content: Content) -> some View {
        if header.isBand, #available(iOS 26.0, *) {
            // The system reads the bar's ground from a scroll view (`PnScreenModifier`): this one holds the
            // content where it was, and only scrolls if the content does not fit.
            GeometryReader { proxy in
                ScrollView {
                    content
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                        .pnHeaderBand(overlapsCard: false)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        } else {
            content.frame(maxHeight: .infinity)
        }
    }
}

private struct PnListHeaderBandModifier: ViewModifier {
    let depth: CGFloat
    let overlapsCard: Bool
    let inlineTitle: Bool
    @Environment(\.pnHeader) private var header
    @Environment(\.pnBarBottom) private var barBottom
    @State private var scrolled: CGFloat = 0

    /// How far a list scrolls before its large title is in the bar.
    private static let largeTitleHeight: CGFloat = 44

    private var isCollapsed: Bool { scrolled >= (inlineTitle ? 0 : Self.largeTitleHeight) }

    func body(content: Content) -> some View {
        // Before iOS 26 the bar itself carries the band (`PnScreenModifier`), and the list is left as it is.
        if header.isBand, #available(iOS 26.0, *) {
            content
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    geometry.contentOffset.y + geometry.contentInsets.top
                } action: { _, offset in
                    scrolled = offset
                }
                // Once the title is in the bar, the rows stop at the bar and the band shows behind it.
                .mask {
                    VStack(spacing: 0) {
                        Color.clear.frame(height: isCollapsed ? barBottom : 0)
                        Rectangle()
                    }
                    .ignoresSafeArea()
                }
                .background(alignment: .top) {
                    header.background
                        .frame(height: bandReach + depth + (overlapsCard ? header.overlap : 0))
                        .offset(y: -bandReach - scrolled)
                }
                .background(alignment: .top) {
                    header.background
                        .ignoresSafeArea(edges: .top)
                        .frame(height: 0)
                        .opacity(isCollapsed ? 1 : 0)
                }
                // A list that fits the page stays put. Seen on iOS 26.5: left to bounce, it can come to rest
                // with its title in the bar and its rows too low, the band cut at the bar.
                .scrollBounceBehavior(.basedOnSize)
        } else {
            content
        }
    }
}

private struct PnHeaderBlockModifier: ViewModifier {
    let bleed: CGFloat
    let below: CGFloat
    let overlapsCard: Bool
    @Environment(\.pnHeader) private var header

    func body(content: Content) -> some View {
        if header.isBand {
            content.background {
                header.background
                    .padding(.horizontal, -bleed)
                    .padding(.top, -bandReach)
                    .padding(.bottom, -(below + (overlapsCard ? header.overlap : 0)))
            }
        } else {
            content
        }
    }
}

// MARK: - The bar of a sheet

private struct PnSheetBarStyler: UIViewControllerRepresentable {
    @Environment(\.pnHeader) private var header

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.header = header
        controller.apply()
    }

    final class Controller: UIViewController {
        var header: PnHeader?

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            apply()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            apply()
        }

        /// Only where the header is a band: elsewhere the bar is left exactly as the system made it.
        func apply() {
            guard let header, header.isBand, let bar = navigationController?.navigationBar else { return }
            let colour = UIColor(header.foreground)
            bar.titleTextAttributes = [.foregroundColor: colour]
            bar.largeTitleTextAttributes = [.font: NavigationBarStyle.largeTitleFont, .foregroundColor: colour]
            bar.tintColor = UIColor(header.tint)
        }
    }
}

// MARK: - Bar buttons

extension View {
    /// A button in a screen's navigation bar. Where the header has opaque controls it is drawn here: a pill
    /// for a text, a disc for an icon (`icon: true`). Elsewhere it is the system's, in the header's tint.
    ///
    /// The toolbar it sits in takes `PnBarControls`, which removes the system's glass from under it.
    func pnBarControl(icon: Bool = false) -> some View { modifier(PnBarControlModifier(isIcon: icon)) }

    /// The label of a menu in a screen's navigation bar, which takes no button style: the same shape as
    /// `pnBarControl`, drawn on the label itself.
    func pnBarMenuLabel() -> some View { modifier(PnBarMenuLabelModifier()) }

    /// For a page that is pushed: where the header has opaque controls, its back button is one of them, and
    /// the swipe from the edge still goes back. Elsewhere it stays the system's. `isHidden`: the page has no
    /// way back for now.
    func pnBackControl(isHidden: Bool = false) -> some View { modifier(PnBackControlModifier(isHidden: isHidden)) }
}

/// The measures of a control the app draws on the header.
private enum PnBarControlShape {
    static let height: CGFloat = 40
    static let textPadding: CGFloat = 14
    static let pressedOpacity = 0.7
    static let disabledOpacity = 0.5
}

private struct PnBarControlModifier: ViewModifier {
    let isIcon: Bool
    @Environment(\.pnHeader) private var header

    func body(content: Content) -> some View {
        if header.hasOpaqueControls {
            content.buttonStyle(PnBarControlStyle(header: header, isIcon: isIcon))
        } else {
            content.tint(header.tint)
        }
    }
}

private struct PnBarControlStyle: ButtonStyle {
    let header: PnHeader
    let isIcon: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(header.controlForeground)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, isIcon ? 0 : PnBarControlShape.textPadding)
            // A fixed size: the bar offers a text less width than it needs at the leading edge.
            .frame(width: isIcon ? PnBarControlShape.height : nil, height: PnBarControlShape.height)
            .background(header.controlBackground, in: Capsule())
            .contentShape(Capsule())
            .opacity(
                !isEnabled ? PnBarControlShape.disabledOpacity
                    : configuration.isPressed ? PnBarControlShape.pressedOpacity : 1)
    }
}

private struct PnBarMenuLabelModifier: ViewModifier {
    @Environment(\.pnHeader) private var header

    func body(content: Content) -> some View {
        if header.hasOpaqueControls {
            content
                .foregroundStyle(header.controlForeground)
                .frame(width: PnBarControlShape.height, height: PnBarControlShape.height)
                .background(header.controlBackground, in: Circle())
                .contentShape(Circle())
        } else {
            content.foregroundStyle(header.tint)
        }
    }
}

private struct PnBackControlModifier: ViewModifier {
    let isHidden: Bool
    @Environment(\.pnHeader) private var header
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        if header.hasOpaqueControls {
            content
                .navigationBarBackButtonHidden(true)
                .toolbar {
                    if !isHidden {
                        PnBarControls {
                            ToolbarItem(placement: .topBarLeading) {
                                Button { dismiss() } label: {
                                    Image(systemName: "chevron.backward").font(.body.weight(.semibold))
                                }
                                .pnBarControl(icon: true)
                                .accessibilityLabel(Strings.active.questionnaireBack)
                                .accessibilityIdentifier("pn-back")
                            }
                        }
                    }
                }
                .background(PnBackSwipe(isEnabled: !isHidden))
        } else {
            content.navigationBarBackButtonHidden(isHidden)
        }
    }
}

/// The swipe that goes back, kept for a page whose back button the app draws: the system turns the swipe
/// off with its own button. While the page is shown, it answers for the stack's two pop gestures in the
/// system's place, and hands them back as it leaves.
private struct PnBackSwipe: UIViewControllerRepresentable {
    let isEnabled: Bool

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) { controller.isEnabled = isEnabled }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var isEnabled = true
        private var taken: [(recognizer: UIGestureRecognizer, delegate: UIGestureRecognizerDelegate?)] = []

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard taken.isEmpty, let stack = navigationController else { return }
            var recognizers = [stack.interactivePopGestureRecognizer]
            if #available(iOS 26.0, *) { recognizers.append(stack.interactiveContentPopGestureRecognizer) }
            for recognizer in recognizers.compactMap({ $0 }) {
                taken.append((recognizer, recognizer.delegate))
                recognizer.delegate = self
            }
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            for (recognizer, delegate) in taken where recognizer.delegate === self { recognizer.delegate = delegate }
            taken = []
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard isEnabled, let stack = navigationController else { return false }
            return stack.viewControllers.count > 1 && stack.transitionCoordinator == nil
        }
    }
}

/// The buttons of a screen's navigation bar: where the header has opaque controls, the system's glass is
/// taken from under them, as each draws its own shape (`pnBarControl`).
struct PnBarControls<Content: ToolbarContent>: ToolbarContent {
    @Environment(\.pnHeader) private var header
    @ToolbarContentBuilder let content: () -> Content

    var body: some ToolbarContent {
        if #available(iOS 26.0, *) {
            content().sharedBackgroundVisibility(header.hasOpaqueControls ? .hidden : .automatic)
        } else {
            content()
        }
    }
}

/// For the bar of a page that holds no button: a point of clear glass, which shows nothing.
///
/// Seen on iOS 26.5: with nothing in the bar, the status bar keeps dark icons over a dark band until the page
/// scrolls and the title joins the bar. One glass item in the bar is enough for them to follow the band.
struct PnBarAnchor: ToolbarContent {
    var body: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarTrailing) {
                Color.clear.frame(width: 1, height: 1).glassEffect(.clear).accessibilityHidden(true)
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
}

// MARK: - Inset

extension View {
    /// A block of text set inside a card (a licence notice, recovery codes, a phrase to copy): the theme's
    /// inset fill and its 1 pt edge. Both are always drawn; where the fill already sets the block apart from
    /// the card, the edge is transparent.
    func pnInset(cornerRadius: CGFloat) -> some View { modifier(PnInsetModifier(cornerRadius: cornerRadius)) }
}

private struct PnInsetModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.pnTheme) private var theme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(theme.insetBackground)
            .clipShape(shape)
            .overlay(shape.strokeBorder(theme.insetBorder, lineWidth: 1))
    }
}
