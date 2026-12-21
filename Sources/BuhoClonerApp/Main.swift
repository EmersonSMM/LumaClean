import SwiftUI
import BuhoClonerCore

@main
struct BuhoClonerApp: App {
    @StateObject private var viewModel = AppViewModel()
    
    var body: some Scene {
        WindowGroup {
            NavigationSplitView {
                SidebarView(viewModel: viewModel)
            } detail: {
                Group {
                    switch viewModel.selectedTab {
                    case .flashClean:
                        FlashCleanView(viewModel: viewModel)
                    case .uninstaller:
                        UninstallerView(viewModel: viewModel)
                    case .largeFiles:
                        LargeFilesView(viewModel: viewModel)
                    case .duplicates:
                        DuplicatesView(viewModel: viewModel)
                    case .startup:
                        StartupView(viewModel: viewModel)
                    case .toolkit:
                        ToolkitView(viewModel: viewModel)
                    }
                }
                .navigationTitle(viewModel.selectedTab.rawValue)
            }
            .frame(minWidth: 920, minHeight: 620)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
    }
}
