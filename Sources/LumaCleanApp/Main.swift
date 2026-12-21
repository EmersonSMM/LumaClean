import SwiftUI
import AppKit
import LumaCleanCore

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    public static var shared: AppDelegate?
    public var mainWindow: NSWindow?
    public weak var viewModel: LumaCleanViewModel?
    
    public func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        
        // Cargar el icono oficial de LumaClean para el Dock y Cmd+Tab
        if let iconImage = NSImage(named: "AppIcon") ?? NSImage(contentsOfFile: Bundle.main.bundlePath + "/Contents/Resources/AppIcon.icns") {
            NSApplication.shared.applicationIconImage = iconImage
        }
        
        // Bloqueo de instancia única: si ya hay otra instancia, enfocarla y salir
        let currentPID = ProcessInfo.processInfo.processIdentifier
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "com.antigravity.LumaClean")
        for app in apps where app.processIdentifier != currentPID {
            if app.bundleURL?.standardizedFileURL == Bundle.main.bundleURL.standardizedFileURL {
                app.activate(options: [.activateAllWindows])
                NSApp.terminate(nil)
                return
            }
            // Una copia con permisos distintos no puede sustituir silenciosamente a la instalada.
            let alert = NSAlert()
            alert.messageText = "Hay otra copia de LumaClean abierta"
            alert.informativeText = "Esta copia: \(Bundle.main.bundlePath)\nOtra copia: \(app.bundleURL?.path ?? "desconocida")\nCierra la otra copia con Salir por completo y vuelve a abrir esta. Los permisos pueden corresponder a otra versión o copia."
            alert.addButton(withTitle: "Entendido")
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        // Si arrancó con el sistema en segundo plano, ocultar del Dock inicialmente
        let settings = SettingsManager.shared.settings
        if settings.startAtLogin && settings.startInBackground {
            NSApp.setActivationPolicy(.accessory)
            viewModel?.pausePolling()
        }
    }
    
    // Al pulsar el icono del Dock cuando la app está minimizada u oculta
    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openMainWindow()
        return true
    }
    
    public func windowDidMiniaturize(_ notification: Notification) {
        viewModel?.pausePolling()
    }
    
    public func windowDidDeminiaturize(_ notification: Notification) {
        viewModel?.resumePolling()
    }
    
    public func windowWillClose(_ notification: Notification) {
        viewModel?.pausePolling()
    }
    
    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Sin icono en la barra no habría forma visible de volver: en ese caso se cierra la app.
        let keepAlive = SettingsManager.shared.settings.keepAliveInBackground && SettingsManager.shared.settings.showMenuBarIcon
        if keepAlive {
            // Primer aviso si no ha sido descartado por el usuario
            if !SettingsManager.shared.settings.dismissedBackgroundNotice {
                let alert = NSAlert()
                alert.messageText = "LumaClean sigue activa en la barra de menú"
                alert.informativeText = "Puedes acceder al monitor de recursos y a todas las funciones en cualquier momento desde el icono en la barra superior."
                alert.showsSuppressionButton = true
                alert.suppressionButton?.title = "No volver a mostrar"
                alert.addButton(withTitle: "Entendido")
                
                _ = alert.runModal()
                if alert.suppressionButton?.state == .on {
                    SettingsManager.shared.update(dismissedBackgroundNotice: true)
                }
            }
            
            // Ocultar del Dock y Cmd+Tab manteniendo el icono de la barra de menú
            NSApp.setActivationPolicy(.accessory)
            viewModel?.pausePolling()
            return false
        }
        return true
    }
    
    public func openMainWindow() {
        // Restaurar presencia en el Dock y activar
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        
        let targetWindow: NSWindow?
        if let w = mainWindow, !(w is NSPanel) {
            targetWindow = w
        } else {
            targetWindow = NSApp.windows.first(where: { !($0 is NSPanel) })
        }
        
        if let window = targetWindow {
            mainWindow = window
            window.delegate = self
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
        viewModel?.resumePolling()
    }
}

@main
struct LumaCleanApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var viewModel = LumaCleanViewModel()
    @ObservedObject var theme = AppTheme.shared
    
    init() {
        if CommandLine.arguments.contains("--running-copies") {
            let ownPID = ProcessInfo.processInfo.processIdentifier
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: "com.antigravity.LumaClean") where app.processIdentifier != ownPID {
                if let path = app.bundleURL?.path { print(path) }
            }
            exit(0)
        }
        // Verificación de distribución sin crear ventanas ni solicitar permisos.
        if CommandLine.arguments.contains("--verify-bundle") {
            let memory = SystemMetrics.shared.getMemoryStats()
            print("LumaClean bundle OK; core linked; physicalMemory=\(memory.totalBytes)")
            exit(memory.totalBytes > 0 ? 0 : 1)
        }
    }

    var body: some Scene {
        // 1. Ventana Principal de la Aplicación
        WindowGroup {
            NavigationSplitView {
                SidebarView(viewModel: viewModel)
            } detail: {
                GeometryReader { bounds in
                VStack(spacing: 0) {
                    if viewModel.dryRunMode { DryRunStrip() }
                    ScanStatusBanner(viewModel: viewModel)
                    Group {
                    switch viewModel.selectedTab {
                    case .dashboard:
                        DashboardView(viewModel: viewModel)
                    case .flashClean:
                        FlashCleanView(viewModel: viewModel)
                    case .uninstaller:
                        UninstallerView(viewModel: viewModel)
                    case .largeFiles:
                        LargeFilesView(viewModel: viewModel)
                    case .duplicates:
                        DuplicatesView(viewModel: viewModel)
                    case .diskAnalyzer:
                        DiskAnalyzerView(viewModel: viewModel)
                    case .privacy:
                        PrivacyView(viewModel: viewModel)
                    case .shredder:
                        ShredderView(viewModel: viewModel)
                    case .toolkit:
                        ToolkitView(viewModel: viewModel)
                    case .history:
                        HistoryView(viewModel: viewModel)
                    case .settings:
                        SettingsView(viewModel: viewModel)
                    }
                }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(width: bounds.size.width, height: bounds.size.height, alignment: .top)
                .clipped()
                }
                .navigationTitle(viewModel.selectedTab.rawValue)
            }
            .frame(minWidth: 980, minHeight: 720)
            .sheet(isPresented: $viewModel.showOnboarding) {
                OnboardingModalView(viewModel: viewModel)
            }
            .sheet(isPresented: $viewModel.showRAMProcessModal) {
                RAMProcessModalView(viewModel: viewModel)
            }
            .sheet(isPresented: $viewModel.showRAMReportModal) {
                RAMReportModalView(viewModel: viewModel)
            }
            .sheet(isPresented: $viewModel.showConfirmModal) {
                ConfirmationModalView(viewModel: viewModel)
            }
            .sheet(isPresented: $viewModel.showEmptyTrashConfirm) {
                EmptyTrashModalView(viewModel: viewModel)
            }
            .alert(isPresented: $viewModel.showAlert) {
                Alert(
                    title: Text("LumaClean"),
                    message: Text(viewModel.alertMessage ?? ""),
                    dismissButton: .default(Text("Aceptar"))
                )
            }
            .onOpenURL { url in
                if url.scheme == "lumaclean", url.host == "scheduled-scan" { viewModel.handleScheduledScanURL() }
            }
            .onAppear {
                appDelegate.viewModel = viewModel
                if let window = NSApp.windows.first(where: { $0.canBecomeKey && !($0 is NSPanel) }) {
                    appDelegate.mainWindow = window
                    window.delegate = appDelegate
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didMiniaturizeNotification)) { _ in
                viewModel.pausePolling()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didDeminiaturizeNotification)) { _ in
                viewModel.resumePolling()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                viewModel.refreshSystemStats()
                Task { await viewModel.refreshNotificationPermission() }
            }
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        
        // 2. Widget de Barra de Menú (En Vivo)
        // Enlace de solo lectura: con uno editable SwiftUI reescribe el valor sin parar (100 % de CPU).
        MenuBarExtra(isInserted: .constant(viewModel.showMenuBarIcon)) {
MenuBarPanelView(
                viewModel: viewModel,
                onOpenMainWindow: {
                    appDelegate.openMainWindow()
                },
                onOpenSettings: {
                    appDelegate.openMainWindow()
                    viewModel.selectedTab = .settings
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "sparkles")
                if let ram = viewModel.memoryStats {
                    Text("\(Int(ram.usagePercentage * 100))%")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
