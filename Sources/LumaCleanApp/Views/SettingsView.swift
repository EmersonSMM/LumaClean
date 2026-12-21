import SwiftUI
import LumaCleanCore

public struct SettingsView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    @State private var newWhitelistItem: String = ""
    @State private var newExcludedVolume: String = ""
    @State private var showDevDiagnostics: Bool = false
    @State private var showResetConfirm: Bool = false
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Cabecera
                VStack(alignment: .leading, spacing: 4) {
                    Text("Ajustes y Preferencias")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Configuración de políticas de seguridad, eliminación permanente, permisos y rendimiento")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                }
                .padding(.top, 20)
                
                Divider()
                    .background(theme.borderSubtle)
                
                // 1. Estado de Permisos del Sistema (FDA, Accesibilidad, Notificaciones)
                VStack(alignment: .leading, spacing: 14) {
                    Text("Estado de Permisos del Sistema")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    
                    VStack(spacing: 12) {
                        // Acceso Total al Disco (FDA)
                        HStack {
                            Circle()
                                .fill(viewModel.hasFDA ? theme.statusSuccess : theme.statusDanger)
                                .frame(width: 10, height: 10)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Acceso Total al Disco (Full Disk Access)")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(theme.textPrimary)
                                Text(viewModel.diskAccessSummary)
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.textMuted)
                            }
                            
                            Spacer()
                            
                            Button("Diagnóstico") { viewModel.showDiskAccessDetails() }
                            Button("Mostrar copia") { viewModel.revealRunningApp() }
                            if !viewModel.hasFDA {
                                Button("Abrir Ajustes") {
                                    viewModel.openSystemSettings(for: "fda")
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(theme.accentViolet)
                                .font(.system(size: 12))
                            } else {
                                Text("Lectura comprobada")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(theme.statusSuccess)
                            }
                        }
                        
                        Divider().background(theme.borderSubtle)
                        
                        // Notificaciones del Sistema
                        HStack {
                            Circle()
                                .fill((viewModel.enableNotifications && viewModel.notificationsAllowed) ? theme.statusSuccess : theme.textMuted)
                                .frame(width: 10, height: 10)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Notificaciones del Sistema")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(theme.textPrimary)
                                Text(viewModel.notificationPermissionText)
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.textMuted)
                            }
                            
                            Spacer()
                            
                            Button("Permisos") { viewModel.openSystemSettings(for: "notifications") }
                            Toggle("", isOn: Binding(get: { viewModel.enableNotifications && viewModel.notificationsAllowed }, set: { _ in viewModel.toggleNotifications() }))
                                .toggleStyle(.switch)
                                .disabled(viewModel.updatingNotifications)
                        }
                    }
                    .padding(14)
                    .background(theme.backgroundCard)
                    .cornerRadius(8)
                }
                
                // 2. Destino de Eliminación y Salvaguardas (V2: Permanente por defecto)
                VStack(alignment: .leading, spacing: 14) {
                    Text("Destino de Eliminación y Salvaguardas")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    
                    VStack(spacing: 12) {
                        // Destino de Eliminación
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text("Destino de Eliminación")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(theme.textPrimary)
                                    Text(viewModel.useTrash ? "Mover a la Papelera" : "Borrado Inmediato y Permanente")
                                        .font(.system(size: 11, weight: .bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(viewModel.useTrash ? theme.accentLilac.opacity(0.18) : theme.statusDanger.opacity(0.18))
                                        .foregroundColor(viewModel.useTrash ? theme.accentLilac : theme.statusDanger)
                                        .cornerRadius(4)
                                }
                                
                                Text(viewModel.useTrash ?
                                     "Los archivos se envían a la Papelera de macOS y requieren ser vaciados para liberar espacio físico." :
                                     "⚠️ Modo de purga directa: los archivos se borran de inmediato sin pasar por la Papelera. Acción irreversible.")
                                    .font(.system(size: 11))
                                    .foregroundColor(viewModel.useTrash ? theme.textMuted : theme.statusWarning)
                            }
                            
                            Spacer()
                            
                            Toggle("Enviar a Papelera", isOn: Binding(get: { viewModel.useTrash }, set: { _ in viewModel.toggleTrash() }))
                                .toggleStyle(.switch)
                        }
                        
                        Divider().background(theme.borderSubtle)
                        
                        // Confirmación Previa y Umbral
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Solicitar confirmación antes de eliminar")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(theme.textPrimary)
                                Text("Muestra el diálogo de advertencia con el conteo exacto de archivos y bytes a purgar.")
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.textMuted)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(get: { viewModel.confirmBeforeDelete }, set: { _ in viewModel.toggleConfirmBeforeDelete() }))
                                .toggleStyle(.switch)
                        }
                        
                        if viewModel.confirmBeforeDelete {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Umbral de advertencia especial:")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(theme.textSecondary)
                                    Text("Alerta visual destacada cuando la purga supere este tamaño.")
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.textMuted)
                                }
                                Spacer()
                                Picker("", selection: $viewModel.confirmThresholdGB) {
                                    Text("1 GB").tag(1)
                                    Text("5 GB (Recomendado)").tag(5)
                                    Text("10 GB").tag(10)
                                    Text("20 GB").tag(20)
                                }
                                .frame(width: 180)
                                .onChange(of: viewModel.confirmThresholdGB) { val in
                                    viewModel.setConfirmThresholdGB(val)
                                }
                            }
                            .padding(.leading, 12)
                        }
                        
                        Divider().background(theme.borderSubtle)
                        
                        // Modo Simulación (Dry-Run)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Modo Simulación (Dry-Run)")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(theme.textPrimary)
                                Text("Simula todas las operaciones de análisis y cálculo sin modificar ningún archivo.")
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.textMuted)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(get: { viewModel.dryRunMode }, set: { _ in viewModel.toggleDryRun() }))
                                .toggleStyle(.switch)
                        }
                    }
                    .padding(14)
                    .background(theme.backgroundCard)
                    .cornerRadius(8)
                }
                
                // 3. Automatización y Retención de Historial
                VStack(alignment: .leading, spacing: 14) {
                    Text("Automatización y Retención")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    
                    VStack(spacing: 12) {
                        // Limpieza Automática Programada
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Revisión de Limpieza Programada")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(theme.textPrimary)
                                Text("Escanea a las 10:00 (diaria, lunes o día 1 del mes) y avisa para revisar. Requiere tu confirmación para borrar. " + viewModel.scheduleStatus)
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.textMuted)
                            }
                            Spacer()
                            Picker("", selection: Binding(get: { viewModel.autoCleanSchedule }, set: { viewModel.setAutoCleanSchedule($0) })) {
                                Text("Desactivada").tag("never")
                                Text("Diaria").tag("daily")
                                Text("Semanal").tag("weekly")
                                Text("Mensual").tag("monthly")
                            }
                            .frame(width: 160)
                            .disabled(viewModel.updatingSchedule)
                        }
                        
                        Divider().background(theme.borderSubtle)
                        
                        // Política de Retención del Historial
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Retención del Historial de Auditoría")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(theme.textPrimary)
                                Text("Elimina automáticamente los registros que superen el periodo seleccionado.")
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.textMuted)
                            }
                            Spacer()
                            Picker("", selection: $viewModel.historyRetentionDays) {
                                Text("30 días").tag(30)
                                Text("90 días (Recomendado)").tag(90)
                                Text("Conservar Siempre").tag(0)
                            }
                            .frame(width: 180)
                            .onChange(of: viewModel.historyRetentionDays) { val in
                                viewModel.setHistoryRetentionDays(val)
                            }
                        }

                        Divider().background(theme.borderSubtle)

                        Toggle("Iniciar al arrancar el equipo", isOn: Binding(get: { viewModel.startAtLogin }, set: { _ in viewModel.toggleStartAtLogin() }))
                        Toggle("Mostrar el icono en la barra de menú", isOn: Binding(get: { viewModel.showMenuBarIcon }, set: { viewModel.setShowMenuBarIcon($0) }))
                        Toggle("Seguir en la barra de menú al cerrar la ventana", isOn: Binding(get: { viewModel.keepAliveInBackground }, set: { _ in viewModel.toggleKeepAliveInBackground() }))
                            .disabled(!viewModel.showMenuBarIcon)
                    }
                    .padding(14)
                    .background(theme.backgroundCard)
                    .cornerRadius(8)
                }
                
                // 4. Volúmenes y Discos Excluidos
                VStack(alignment: .leading, spacing: 14) {
                    Text("Volúmenes y Discos Excluidos")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Los discos o volúmenes montados listados aquí nunca serán escaneados ni modificados:")
                            .font(.system(size: 12))
                            .foregroundColor(theme.textSecondary)
                        
                        HStack {
                            TextField("Ej: /Volumes/BackupDisk o TimeMachine", text: $newExcludedVolume)
                                .textFieldStyle(.roundedBorder)
                            
                            Button("Excluir Volumen") {
                                guard !newExcludedVolume.isEmpty else { return }
                                viewModel.addExcludedVolume(newExcludedVolume)
                                newExcludedVolume = ""
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.accentViolet)
                        }
                        
                        if viewModel.excludedVolumes.isEmpty {
                            Text("No hay volúmenes excluidos.")
                                .font(.system(size: 11))
                                .foregroundColor(theme.textMuted)
                                .padding(.vertical, 4)
                        } else {
                            ForEach(viewModel.excludedVolumes, id: \.self) { vol in
                                HStack {
                                    Image(systemName: "externaldrive.badge.xmark")
                                        .foregroundColor(theme.statusDanger)
                                        .font(.system(size: 12))
                                    Text(vol)
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundColor(theme.textPrimary)
                                    Spacer()
                                    Button(action: {
                                        viewModel.removeExcludedVolume(vol)
                                    }) {
                                        Image(systemName: "trash")
                                            .foregroundColor(theme.statusDanger)
                                            .font(.system(size: 11))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(8)
                                .background(theme.backgroundPrimary)
                                .cornerRadius(6)
                            }
                        }
                    }
                    .padding(14)
                    .background(theme.backgroundCard)
                    .cornerRadius(8)
                }
                
                // 5. Lista Blanca de Rutas Protegidas (Whitelist)
                VStack(alignment: .leading, spacing: 14) {
                    Text("Lista Blanca de Exclusiones de Usuario")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Los archivos o rutas que coincidan con estos elementos jamás serán tocados:")
                            .font(.system(size: 12))
                            .foregroundColor(theme.textSecondary)
                        
                        HStack {
                            TextField("Ej: ~/Downloads/Proyectos o node_modules", text: $newWhitelistItem)
                                .textFieldStyle(.roundedBorder)
                            
                            Button("Añadir") {
                                guard !newWhitelistItem.isEmpty else { return }
                                viewModel.addWhitelistPath(newWhitelistItem)
                                newWhitelistItem = ""
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.accentViolet)
                        }
                        
                        if viewModel.whitelist.isEmpty {
                            Text("No hay elementos en la lista blanca del usuario.")
                                .font(.system(size: 11))
                                .foregroundColor(theme.textMuted)
                                .padding(.vertical, 4)
                        } else {
                            ForEach(viewModel.whitelist, id: \.self) { item in
                                HStack {
                                    Image(systemName: "shield.fill")
                                        .foregroundColor(theme.accentLilac)
                                        .font(.system(size: 11))
                                    Text(item)
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundColor(theme.textPrimary)
                                    Spacer()
                                    Button(action: {
                                        viewModel.removeWhitelistPath(item)
                                    }) {
                                        Image(systemName: "trash")
                                            .foregroundColor(theme.statusDanger)
                                            .font(.system(size: 11))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(8)
                                .background(theme.backgroundPrimary)
                                .cornerRadius(6)
                            }
                        }
                    }
                    .padding(14)
                    .background(theme.backgroundCard)
                    .cornerRadius(8)
                }
                
                // 6. Configuración: Exportar, Importar y Restablecer
                VStack(alignment: .leading, spacing: 14) {
                    Text("Gestión de Configuración")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    
                    HStack(spacing: 12) {
                        // Exportar JSON
                        Button(action: {
                            exportSettings()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "square.and.arrow.up")
                                Text("Exportar JSON")
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(theme.accentViolet)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        
                        // Importar JSON
                        Button(action: {
                            importSettings()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "square.and.arrow.down")
                                Text("Importar JSON")
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(theme.backgroundCard)
                            .foregroundColor(theme.textPrimary)
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        
                        Spacer()
                        
                        // Restablecer Valores por Defecto
                        Button(action: {
                            showResetConfirm = true
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.counterclockwise")
                                Text("Restablecer Valores por Defecto")
                            }
                            .font(.system(size: 13))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(theme.backgroundCard)
                            .foregroundColor(theme.statusDanger)
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(14)
                    .background(theme.backgroundCard)
                    .cornerRadius(8)
                }
                
                // 7. Panel de Diagnóstico de Recursos en Vivo (Métricas Reales)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Button(action: {
                            showDevDiagnostics.toggle()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: showDevDiagnostics ? "chevron.down" : "chevron.right")
                                Text("Panel de Diagnóstico de Recursos de LumaClean")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundColor(theme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    if showDevDiagnostics {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Métricas Reales de la Instancia en Ejecución:")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(theme.accentLilac)
                            
                            let pid = ProcessInfo.processInfo.processIdentifier
                            let resident = viewModel.appMemoryRSSBytes
                            
                            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                                GridRow {
                                    Text("PID:")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.textSecondary)
                                    Text("\(pid)")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.textPrimary)
                                }
                                GridRow {
                                    Text("Memoria Residente (RSS):")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.textSecondary)
                                    Text(ByteCountFormatter.string(fromByteCount: Int64(resident), countStyle: .memory))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.textPrimary)
                                }
                                GridRow {
                                    Text("Carga de CPU estimada:")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.textSecondary)
                                    Text(String(format: "%.1f %%", viewModel.cpuLoadPercent))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.textPrimary)
                                }
                                GridRow {
                                    Text("Tiempo activa (Uptime):")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.textSecondary)
                                    Text(viewModel.appUptimeString)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.textPrimary)
                                }
                                GridRow {
                                    Text("Hilos del sistema activos:")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.textSecondary)
                                    Text("\(viewModel.activeThreadCount)")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.textPrimary)
                                }
                                GridRow {
                                    Text("Tamaño de BD de auditoría:")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.textSecondary)
                                    Text(viewModel.auditDatabaseSizeFormatted)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.accentLilac)
                                }
                            }
                        }
                        .padding(14)
                        .background(theme.backgroundCard)
                        .cornerRadius(8)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
        .alert(isPresented: $showResetConfirm) {
            Alert(
                title: Text("Restablecer Valores por Defecto"),
                message: Text("Se restaurarán los valores iniciales. También se borrarán tu lista blanca (\(viewModel.whitelist.count) rutas) y los volúmenes excluidos."),
                primaryButton: .destructive(Text("Restablecer")) {
                    viewModel.resetAllSettings()
                },
                secondaryButton: .cancel(Text("Cancelar"))
            )
        }
    }
    
    private func exportSettings() {
        guard let json = viewModel.exportSettingsJSON() else { return }
        let savePanel = NSSavePanel()
        savePanel.title = "Exportar Configuración de LumaClean"
        savePanel.nameFieldStringValue = "LumaClean_Settings.json"
        savePanel.allowedContentTypes = [.json]
        savePanel.canCreateDirectories = true
        
        savePanel.begin { result in
            if result == .OK, let targetURL = savePanel.url {
                try? json.write(to: targetURL, atomically: true, encoding: .utf8)
            }
        }
    }
    
    private func importSettings() {
        let openPanel = NSOpenPanel()
        openPanel.title = "Importar Configuración de LumaClean"
        openPanel.allowedContentTypes = [.json]
        openPanel.allowsMultipleSelection = false
        openPanel.canChooseDirectories = false
        
        openPanel.begin { result in
            if result == .OK, let targetURL = openPanel.url,
               let json = try? String(contentsOf: targetURL) {
                _ = viewModel.importSettingsJSON(json)
            }
        }
    }
}
