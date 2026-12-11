import ContentKit
import SwiftUI

struct SidebarView: View {
    let outline: Outline
    @Binding var selection: SidebarItem?

    var body: some View {
        List(selection: $selection) {
            Section {
                Label("Home", systemImage: "house")
                    .tag(SidebarItem.home)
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

            // On the Mac, About is in the app menu, where people look for it.
            #if !os(macOS)
            Section {
                Label("About", systemImage: "info.circle")
                    .tag(SidebarItem.about)
            }
            #endif
        }
        // The app's name heads the Home screen. As a sidebar title it truncated on iPhone and iPad.
        .navigationTitle("Browse")
        #if os(macOS)
        .navigationSplitViewColumnWidth(min: 200, ideal: 230)
        #endif
    }
}
