import SwiftUI
import UIKit

/// What an action sheet asks, and the one thing it does.
public struct InterfaceActionSheet {
    public var title: Text
    public var message: Text
    /// The action's words, such as "Delete Folder". Say what happens, never "OK".
    public var action: LocalizedStringResource
    /// The SF Symbol before the action's words.
    public var symbol: String
    public var role: ButtonRole?
    /// The action's accessibility identifier. Cancel's is the same with `.cancel` after it.
    public var identifier: String
    public var perform: () -> Void

    /// - Parameter symbol: Leave it out for a trash can where the action destroys something, and a checkmark where it does not.
    public init(
        title: Text,
        message: Text,
        action: LocalizedStringResource,
        symbol: String? = nil,
        role: ButtonRole? = .destructive,
        identifier: String,
        perform: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.action = action
        self.symbol = symbol ?? (role == .destructive ? "trash" : "checkmark")
        self.role = role
        self.identifier = identifier
        self.perform = perform
    }
}

/// What a name sheet asks for.
public struct InterfaceNameSheet {
    public var title: LocalizedStringKey
    public var prompt: LocalizedStringKey
    public var initialName: String
    /// Whether an empty name can be saved, as when it brings back a name the app chose.
    public var allowsEmpty: Bool
    public var fieldIdentifier: String
    /// Save's accessibility identifier. Cancel's is the same with `.cancel` after it.
    public var saveIdentifier: String
    public var save: (String) -> Void

    public init(
        title: LocalizedStringKey,
        prompt: LocalizedStringKey,
        initialName: String = "",
        allowsEmpty: Bool = false,
        fieldIdentifier: String,
        saveIdentifier: String,
        save: @escaping (String) -> Void
    ) {
        self.title = title
        self.prompt = prompt
        self.initialName = initialName
        self.allowsEmpty = allowsEmpty
        self.fieldIdentifier = fieldIdentifier
        self.saveIdentifier = saveIdentifier
        self.save = save
    }

    func canSave(_ name: String) -> Bool {
        allowsEmpty || !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public extension View {
    /// Asks before something that can't be undone, in a sheet at half height.
    /// Use it in place of `confirmationDialog`. Attach it to the page, not to
    /// a button in a bar, which can go while the sheet is open. The action runs
    /// once the sheet has closed, so it may open another.
    func interfaceActionSheet(isPresented: Binding<Bool>, _ sheet: @escaping () -> InterfaceActionSheet?) -> some View {
        modifier(DeferredActionSheet(isPresented: isPresented) { run in
            if let sheet = sheet() {
                ActionSheetContent(sheet: sheet, onCancel: { isPresented.wrappedValue = false }, onConfirm: { run(sheet.perform) })
            }
        })
    }

    /// Asks for a name in a sheet at half height, which rises to full height for
    /// the keyboard. Use it in place of an alert with a field. The name is saved
    /// once the sheet has closed.
    func interfaceNameSheet(isPresented: Binding<Bool>, _ sheet: @escaping () -> InterfaceNameSheet?) -> some View {
        // With only half height to rest at, the system dims behind the sheet while the keyboard holds it up, which grays its glass.
        modifier(DeferredActionSheet(isPresented: isPresented, detents: [.medium, .large]) { run in
            if let sheet = sheet() {
                NameSheetContent(sheet: sheet, onCancel: { isPresented.wrappedValue = false }, onSave: { name in
                    run { sheet.save(name) }
                })
            }
        })
    }
}

public extension UIViewController {
    /// Asks before something that can't be undone, in a sheet at half height.
    /// Use it in place of an action sheet from `UIAlertController`.
    func presentInterfaceActionSheet(_ sheet: InterfaceActionSheet) {
        var confirmed = false
        weak var presented: InterfaceHostingController?
        let host = InterfaceHostingController {
            ActionSheetContent(sheet: sheet, onCancel: { presented?.dismissInterfaceSheet() }, onConfirm: {
                confirmed = true
                presented?.dismissInterfaceSheet()
            })
        }
        presented = host
        presentInterfaceSheet(host, configure: { $0.detents = [.medium()] }, onDismiss: {
            if confirmed { sheet.perform() }
        })
    }

    /// Asks for a name in a sheet at half height, which rises to full height for
    /// the keyboard. Use it in place of a `UIAlertController` with a field. The
    /// name is saved once the sheet has closed.
    func presentInterfaceNameSheet(_ sheet: InterfaceNameSheet) {
        var saved: String?
        weak var presented: InterfaceHostingController?
        let host = InterfaceHostingController {
            NameSheetContent(sheet: sheet, onCancel: { presented?.dismissInterfaceSheet() }, onSave: { name in
                saved = name
                presented?.dismissInterfaceSheet()
            })
        }
        presented = host
        presentInterfaceSheet(host, configure: { $0.detents = [.medium(), .large()] }, onDismiss: {
            if let saved { sheet.save(saved) }
        })
    }
}

/// Holds what was chosen until the sheet has closed.
private struct DeferredActionSheet<SheetContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    var detents: Set<InterfaceSheetConfiguration.Detent> = [.medium]
    @ViewBuilder let sheet: (_ run: @escaping (@escaping () -> Void) -> Void) -> SheetContent
    @State private var pending: (() -> Void)?

    func body(content: Content) -> some View {
        content.interfaceSheet(isPresented: $isPresented, onDismiss: {
            let action = pending
            pending = nil
            action?()
        }, configuration: .init(detents: detents)) {
            sheet { action in
                pending = action
                isPresented = false
            }
        }
    }
}

private struct ActionSheetContent: View {
    let sheet: InterfaceActionSheet
    let onCancel: () -> Void
    let onConfirm: () -> Void

    /// The widest the two buttons stand side by side.
    private static let maximumBarWidth: CGFloat = 480

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0

    private var room: CGFloat { min(width - InterfaceLayout.contentInset * 2, Self.maximumBarWidth) }

    /// The room the two buttons share in the bottom bar, or `nil` when one of them has too little for its words.
    private var barWidth: CGFloat? {
        (room - InterfaceLayout.rowSpacing) / 2 >= leastButtonWidth(at: typeSize) ? room : nil
    }

    /// The largest text, up to the reader's own, at which each button fits when it has the whole width.
    private var stackedTypeSize: DynamicTypeSize {
        DynamicTypeSize.allCases.last { $0 <= typeSize && leastButtonWidth(at: $0) <= room } ?? .xSmall
    }

    private func leastButtonWidth(at size: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        return [String(localized: sheet.action), Strings.localized("Cancel")]
            .map { SegmentActionControl.fittingWidth(of: $0, in: traits) }.max() ?? 0
    }

    var body: some View {
        let barWidth = barWidth
        NavigationStack {
            ScrollView {
                sheet.message
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, InterfaceLayout.contentInset)
                    .padding(.vertical, InterfaceLayout.groupedContentInset)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background {
                // Escape on a keyboard; the segments are not SwiftUI buttons.
                Button("", action: onCancel).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true)
            }
            .safeAreaBar(edge: .bottom) {
                // Words too long to stand side by side: the action above Cancel.
                if barWidth == nil, width > 0 {
                    VStack(spacing: InterfaceLayout.rowSpacing) { confirm; cancel }
                        .dynamicTypeSize(stackedTypeSize)
                        .frame(maxWidth: Self.maximumBarWidth)
                        .padding(.horizontal, InterfaceLayout.contentInset)
                        .padding(.vertical, InterfaceLayout.groupedContentInset)
                }
            }
            .toolbar {
                if let barWidth {
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    barItem(width: barWidth)
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                }
            }
            .navigationTitle(sheet.title)
            .toolbarTitleDisplayMode(.inline)
            .containerBackground(.clear, for: .navigation)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityAction(.escape, onCancel)
    }

    /// Cancel, then the action, in the bottom bar. They bring their own glass.
    @ToolbarContentBuilder
    private func barItem(width: CGFloat) -> some ToolbarContent {
        let item = ToolbarItem(placement: .bottomBar) {
            HStack(spacing: InterfaceLayout.rowSpacing) { cancel; confirm }.frame(width: width)
        }
        .sharedBackgroundVisibility(.hidden)
        if #available(iOS 27.0, *) { item.contentMarginsRemoved() } else { item }
    }

    private var confirm: some View {
        InterfaceSegmentAction(
            String(localized: sheet.action), symbol: sheet.symbol, role: sheet.role,
            identifier: sheet.identifier, action: onConfirm
        )
    }

    private var cancel: some View {
        InterfaceSegmentAction(
            Strings.localized("Cancel"), symbol: "xmark", role: .cancel,
            identifier: "\(sheet.identifier).cancel", action: onCancel
        )
    }
}

private struct NameSheetContent: View {
    let sheet: InterfaceNameSheet
    let onCancel: () -> Void
    let onSave: (String) -> Void
    @State private var name: String
    @FocusState private var isFocused: Bool

    init(sheet: InterfaceNameSheet, onCancel: @escaping () -> Void, onSave: @escaping (String) -> Void) {
        self.sheet = sheet
        self.onCancel = onCancel
        self.onSave = onSave
        _name = State(initialValue: sheet.initialName)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                TextField(sheet.prompt, text: $name)
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit { if sheet.canSave(name) { onSave(name) } }
                    .padding(.horizontal, InterfaceLayout.rowContentHorizontalInset)
                    .frame(minHeight: InterfaceLayout.rowMinimumHeight)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .accessibilityIdentifier(sheet.fieldIdentifier)
                    .padding(.horizontal, InterfaceLayout.groupedContentInset)
                    .padding(.vertical, InterfaceLayout.groupedContentInset)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(sheet.title)
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close, action: onCancel)
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("\(sheet.saveIdentifier).cancel")
                }
                // Clear glass like Close: the confirmation place would fill it with the tint.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(Strings.localized("Done"), systemImage: "checkmark") { onSave(name) }
                        .disabled(!sheet.canSave(name))
                        .accessibilityIdentifier(sheet.saveIdentifier)
                }
            }
            .containerBackground(.clear, for: .navigation)
        }
        .onAppear { isFocused = true }
    }
}

/// The mark at the start of a row while several can be chosen: an empty circle,
/// or a filled one with a checkmark. The row says whether it is chosen with
/// the `isSelected` trait.
public struct InterfaceSelectionMark: View {
    private let isSelected: Bool

    public init(isSelected: Bool) { self.isSelected = isSelected }

    public var body: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundStyle(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
            .contentTransition(.symbolEffect(.replace))
            .accessibilityHidden(true)
    }
}
