import SwiftUI

#if os(iOS)
    let ToolbarLeading = ToolbarItemPlacement.topBarLeading
    let ToolbarTrailing = ToolbarItemPlacement.topBarTrailing
#else
    let ToolbarLeading = ToolbarItemPlacement.navigation
    let ToolbarTrailing = ToolbarItemPlacement.primaryAction
#endif

extension View {
    func decimalKeyboardType() -> some View {
#if os(iOS)
        return self.keyboardType(.decimalPad)
#else
        return self
#endif
    }
    
    func numberKeyboardType() -> some View {
#if os(iOS)
        return self.keyboardType(.numberPad)
#else
        return self
#endif
    }
    
    func adaptiveNavigationBarTitleInline() -> some View {
#if os(iOS)
        return self.navigationBarTitleDisplayMode(.inline)
#else
        return self
#endif
    }
    
    func adaptiveNoTextInputAutocapitalization() -> some View {
#if os(iOS)
        return self.textInputAutocapitalization(.never)
#else
        return self
#endif
    }

    @ViewBuilder
    func adaptiveToolbarLabelStyle(padding: CGFloat) -> some View {
#if compiler(>=6.3)
        if #available(iOS 27.1, macOS 27.1, *) {
            modifier(VerticalBarAwareLabelStyle(padding: padding))
        } else {
            self.labelStyle(.titleAndIcon).padding(padding)
        }
#else
        // The Xcode 27 SDK is out of reach on older toolchains; the iOS 27
        // vertical-bar refinement is pure polish, so fall back to the plain
        // title-and-icon style there.
        self.labelStyle(.titleAndIcon).padding(padding)
#endif
    }
}

#if compiler(>=6.3)
@available(iOS 27.1, macOS 27.1, *)
private struct VerticalBarAwareLabelStyle: ViewModifier {
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge
    let padding: CGFloat

    func body(content: Content) -> some View {
        if toolbarVerticalEdge != nil {
            content.labelStyle(.iconOnly)
        } else {
            content.labelStyle(.titleAndIcon).padding(padding)
        }
    }
}
#endif

extension ToolbarContent {
    /// Prefers placing the item in the vertical bar (e.g. on iPhone Duo) when one is present.
    func adaptiveVerticalPreferred() -> some ToolbarContent {
#if compiler(>=6.3)
#if os(iOS)
        // Avoid @ToolbarContentBuilder conditional: _ConditionalContent's
        // ToolbarContent conformance requires iOS 16.
        if #available(iOS 27.1, *) {
            return self.axisBehavior(.verticalPreferred)
        } else {
            return self
        }
#else
        return self
#endif
#else
        return self
#endif
    }
}

// MARK: - iOS 15 compatibility shims

/// `NavigationStack` with an iOS 15 `NavigationView` fallback.
struct CompatNavigationStack<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
#if os(iOS)
        if #available(iOS 16.0, *) {
            NavigationStack {
                content
            }
        } else {
            NavigationView {
                content
            }
            .navigationViewStyle(.stack)
        }
#else
        NavigationStack {
            content
        }
#endif
    }
}

/// Shadows `SwiftUI.LabeledContent` (iOS 16+) so existing call sites keep
/// working on iOS 15. On iOS 16+ the system implementation is forwarded to;
/// the iOS 15 fallback lays out a label/value row by hand.
struct LabeledContent<Content: View>: View {
    private let label: LocalizedStringKey
    private let content: Content

    init(_ label: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            SwiftUI.LabeledContent(label) {
                content
            }
        } else {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                Spacer(minLength: 8)
                content
                    .multilineTextAlignment(.trailing)
            }
        }
    }
}

extension LabeledContent where Content == Text {
    init<S: StringProtocol>(_ label: LocalizedStringKey, value: S) {
        self.init(label) {
            Text(String(value))
        }
    }
}

/// `NavigationLink(value:)` is iOS 16+. On iOS 15 the pane is selected directly
/// so that `AdaptiveNavigation` can present its detail column as a sheet.
struct CompatPaneLink<Value: Hashable>: View {
    private let title: LocalizedStringKey
    private let value: Value
    @Binding private var selection: Value?

    init(_ title: LocalizedStringKey, value: Value, selection: Binding<Value?>) {
        self.title = title
        self.value = value
        self._selection = selection
    }

    var body: some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            NavigationLink(title, value: value)
        } else {
            Button {
                selection = value
            } label: {
                Text(title)
            }
        }
    }
}

extension View {
    @ViewBuilder
    func adaptiveGroupedFormStyle() -> some View {
#if os(iOS)
        if #available(iOS 16.0, *) {
            self.formStyle(.grouped)
        } else {
            self
        }
#else
        self.formStyle(.grouped)
#endif
    }

    @ViewBuilder
    func adaptiveScrollDismissesKeyboardImmediately() -> some View {
#if os(iOS)
        if #available(iOS 16.0, *) {
            self.scrollDismissesKeyboard(.immediately)
        } else {
            self
        }
#else
        self
#endif
    }
}

