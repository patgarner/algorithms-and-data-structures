import ContentKit
import SwiftUI

struct SidebarView: View {
    let outline: Outline
    @Binding var selection: SidebarItem?

    var body: some View {
        List(selection: $selection) {
            Section {
                Label(outline.introductionSection.title, systemImage: outline.introductionSection.icon ?? "book")
                    .tag(SidebarItem.introduction)
                Label(outline.gettingStartedSection.title, systemImage: outline.gettingStartedSection.icon ?? "figure.walk")
                    .tag(SidebarItem.gettingStarted)
            }

            ForEach(outline.groups) { group in
                Section(group.title) {
                    ForEach(group.categories) { category in
                        Label(category.shortTitle ?? category.title, systemImage: category.icon ?? "folder")
                            .tag(SidebarItem.category(category.id))
                    }
                }
            }
        }
        .navigationTitle("Algorithms & Data Structures")
        #if os(iOS)
        // The full name doesn't fit as a large title on iPhone.
        .navigationBarTitleDisplayMode(.inline)
        #endif
        #if os(macOS)
        .navigationSplitViewColumnWidth(min: 200, ideal: 230)
        #endif
    }
}
