import SwiftUI

public extension View {
    /// The system's search for SwiftUI content in a kit sheet: the field sits
    /// in the bottom bar where a phone has one, as it does on the kit's own
    /// searchable pages. The content stands in a `NavigationStack`.
    ///
    /// - Parameters:
    ///   - isPresented: Whether search is in use. Turn it off to leave search.
    ///   - prompt: The words in the empty field, for example "Search Languages".
    func interfaceSearch(text: Binding<String>, isPresented: Binding<Bool>, prompt: String) -> some View {
        searchable(text: text, isPresented: isPresented, prompt: Text(prompt))
            .interfaceSearchDictation()
            .toolbar { DefaultToolbarItem(kind: .search, placement: .bottomBar) }
    }

    /// The system's search with one control of the screen's own beside the
    /// field in the bottom bar, such as a filter menu or an add button.
    func interfaceSearch<Accessory: View>(
        text: Binding<String>,
        isPresented: Binding<Bool>,
        prompt: String,
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        let accessory = accessory()
        return searchable(text: text, isPresented: isPresented, prompt: Text(prompt))
            .interfaceSearchDictation()
            .toolbar {
                DefaultToolbarItem(kind: .search, placement: .bottomBar)
                ToolbarSpacer(.fixed, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) { accessory }
            }
    }

    /// Puts the microphone in the search field, to say the words instead of
    /// typing them, in an app that set `SearchDictation.listen`.
    /// `interfaceSearch` has it; add it to a `searchable` of your own.
    func interfaceSearchDictation() -> some View {
        background { SearchDictationAttachment() }
    }
}
