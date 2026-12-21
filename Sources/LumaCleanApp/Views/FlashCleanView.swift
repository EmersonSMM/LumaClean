import SwiftUI
import LumaCleanCore

public struct FlashCleanView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var isPulsing: Bool = false
    @State private var showDetailList: Bool = false
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            if !viewModel.hasFDA {
                FDAOnboardingBanner(viewModel: viewModel)
            }
            
            // Notificación solo si el usuario configuró enviar a la Papelera
            if viewModel.useTrash && viewModel.showTrashNotice && viewModel.trashSizeBytes > 0 {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .foregroundColor(theme.accentLilac)
                    Text("Los archivos se enviaron a la Papelera. El espacio en disco se liberará cuando la vacíes.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textPrimary)
                    Spacer()
                    Button("Vaciar Papelera (\(ByteCountFormatter.string(fromByteCount: viewModel.trashSizeBytes, countStyle: .file)))") {
                        viewModel.emptyTrash()
                        viewModel.showTrashNotice = false
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accentViolet)
                    .font(.system(size: 11, weight: .bold))
                }
                .padding(12)
                .background(theme.backgroundCard)
                .cornerRadius(8)
                .padding(.horizontal, 24)
                .padding(.top, 12)
            }
            
            if viewModel.isJunkScanning {
                scanningView
            } else if viewModel.junkGroups.isEmpty && !viewModel.showCleanCompleted {
                idlePulsingView
            } else if viewModel.showCleanCompleted {
                completedView
            } else {
                resultsAndDetailView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
        .onAppear {
            if !reduceMotion {
                withAnimation(Animation.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
        }
    }
    
    // MARK: - 1. Pantalla Idle con Botón de Inteligencia Pulsante
    private var idlePulsingView: some View {
        VStack(spacing: 32) {
            Spacer()
            
            VStack(spacing: 10) {
                Text("Smart Scan")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundColor(theme.textPrimary)
                
                Text("Análisis inteligente de cachés, registros, basura de desarrollo y residuos")
                    .font(.system(size: 14))
                    .foregroundColor(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 480)
            }
            
            // Botón central con efecto halo/latido luminoso
            ZStack {
                // Halo exterior pulsante
                Circle()
                    .fill(theme.accentLilac.opacity(isPulsing && !reduceMotion ? 0.35 : 0.12))
                    .frame(width: 190, height: 190)
                    .scaleEffect(isPulsing && !reduceMotion ? 1.14 : 0.96)
                    .blur(radius: isPulsing && !reduceMotion ? 12 : 4)
                
                // Anillo de brillo intermedio
                Circle()
                    .stroke(theme.accentLilac.opacity(0.4), lineWidth: 2)
                    .frame(width: 165, height: 165)
                    .scaleEffect(isPulsing && !reduceMotion ? 1.05 : 1.0)
                
                // Botón principal
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        viewModel.startJunkScan()
                    }
                }) {
                    ZStack {
                        Circle()
                            .fill(theme.accentGradient)
                            .frame(width: 145, height: 145)
                            .shadow(color: theme.accentViolet.opacity(0.6), radius: 16, x: 0, y: 6)
                        
                        VStack(spacing: 8) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 38, weight: .bold))
                                .foregroundColor(.white)
                            
                            Text("Escanear")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .frame(width: 220, height: 220)
            
            // Etiquetas de categorías analizadas
            HStack(spacing: 16) {
                Label("Cachés", systemImage: "sparkles")
                Label("Xcode", systemImage: "hammer")
                Label("Logs", systemImage: "doc.text")
                Label("Navegadores", systemImage: "globe")
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(theme.textMuted)
            
            Spacer()
        }
        .padding(32)
    }
    
    // MARK: - 2. Progreso de Escaneo
    private var scanningView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            ZStack {
                Circle()
                    .stroke(theme.borderSubtle, lineWidth: 8)
                    .frame(width: 130, height: 130)
                
                Circle()
                    .trim(from: 0, to: CGFloat(viewModel.junkProgressValue))
                    .stroke(theme.accentGradient, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: 130, height: 130)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear, value: viewModel.junkProgressValue)
                
                VStack {
                    Text("\(Int(viewModel.junkProgressValue * 100))%")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundColor(theme.textPrimary)
                }
            }
            
            VStack(spacing: 8) {
                Text(viewModel.junkProgressText)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(theme.textSecondary)
            }
            
            Button("Cancelar Escaneo") {
                viewModel.isJunkScanning = false
            }
            .buttonStyle(.bordered)
            .tint(theme.accentLilac)
            
            Spacer()
        }
    }
    
    // MARK: - 3. Resultados y Registro Detallado Pre-Limpieza
    private var resultsAndDetailView: some View {
        VStack(spacing: 16) {
            // Barra superior de resumen con botón de Inicio
            HStack(spacing: 14) {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.resetSmartScanToIdle()
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .bold))
                        Text("Inicio")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(theme.backgroundCard)
                    .foregroundColor(theme.accentLilac)
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(theme.borderSubtle, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                
                VStack(alignment: .leading, spacing: 3) {
                    Text("Resultados del Escaneo")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    
                    Text("Seleccionado: \(ByteCountFormatter.string(fromByteCount: viewModel.selectedJunkSize, countStyle: .file)) en \(viewModel.allJunkItemsFiltered.filter { $0.isSelected }.count) archivos")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                }
                
                Spacer()
                
                // Conmutador de vista resumida vs detallada
                Picker("", selection: $showDetailList) {
                    Text("Categorías").tag(false)
                    Text("Registro Detallado").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 220)
                
                Button(action: {
                    viewModel.requestCleanConfirmation()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                        Text(viewModel.dryRunMode ? "Simular Limpieza" : "Limpiar Ahora")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(theme.accentViolet)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            
            Divider()
                .background(theme.borderSubtle)
            
            if !showDetailList {
                // Vista por categorías expandibles
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach($viewModel.junkGroups) { $group in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Toggle("", isOn: $group.isSelected)
                                        .toggleStyle(.checkbox)
                                        .onChange(of: group.isSelected) { newValue in
                                            for idx in 0..<group.items.count {
                                                group.items[idx].isSelected = newValue
                                            }
                                        }
                                    
                                    Image(systemName: group.category.iconName)
                                        .font(.system(size: 16))
                                        .foregroundColor(theme.accentLilac)
                                        .frame(width: 24)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(group.category.rawValue)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(theme.textPrimary)
                                        Text(group.category.description)
                                            .font(.system(size: 11))
                                            .foregroundColor(theme.textMuted)
                                    }
                                    
                                    Spacer()
                                    
                                    Text(group.formattedTotalSize)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(theme.textSecondary)
                                }
                                .padding(12)
                                .background(theme.backgroundCard)
                                .cornerRadius(8)
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
            } else {
                // Vista Registro Detallado con Buscador y Filtro
                VStack(spacing: 10) {
                    HStack(spacing: 12) {
                        // Buscador
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(theme.textMuted)
                            TextField("Buscar por nombre o ruta...", text: $viewModel.junkSearchQuery)
                                .textFieldStyle(.plain)
                        }
                        .padding(8)
                        .background(theme.backgroundCard)
                        .cornerRadius(6)
                        
                        // Filtro de Categoría
                        Picker("Categoría", selection: $viewModel.selectedJunkCategoryFilter) {
                            Text("Todas").tag(LumaJunkCategory?.none)
                            ForEach(LumaJunkCategory.allCases) { cat in
                                Text(cat.rawValue).tag(LumaJunkCategory?.some(cat))
                            }
                        }
                        .frame(width: 180)
                    }
                    .padding(.horizontal, 24)
                    
                    // Tabla de archivos
                    List {
                        ForEach(viewModel.allJunkItemsFiltered) { item in
                            HStack(spacing: 12) {
                                Button(action: {
                                    viewModel.toggleJunkItemSelection(item.id)
                                }) {
                                    Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                                        .foregroundColor(item.isSelected ? theme.accentLilac : theme.textMuted)
                                }
                                .buttonStyle(.plain)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(theme.textPrimary)
                                    Text(item.url.path)
                                        .font(.system(size: 10))
                                        .foregroundColor(theme.textMuted)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                
                                Spacer()
                                
                                Text(item.formattedDate)
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.textMuted)
                                
                                Text(item.formattedSize)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(theme.textSecondary)
                                    .frame(width: 80, alignment: .trailing)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .listStyle(.inset)
                }
            }
        }
    }
    
    // MARK: - 4. Completado
    private var completedView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(theme.statusSuccess.opacity(0.18))
                    .frame(width: 110, height: 110)
                
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundColor(theme.statusSuccess)
            }
            
            VStack(spacing: 8) {
                Text(viewModel.dryRunMode ? "Simulación Finalizada" : "¡Purga Completada con Éxito!")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(theme.textPrimary)
                
                Text(viewModel.dryRunMode ?
                     "Se evaluó la liberación de \(ByteCountFormatter.string(fromByteCount: viewModel.processedJunkBytes, countStyle: .file)). Ningún archivo fue modificado." :
                     "Procesados: \(ByteCountFormatter.string(fromByteCount: viewModel.processedJunkBytes, countStyle: .file)). Aumento observado del espacio disponible: \(ByteCountFormatter.string(fromByteCount: viewModel.totalCleanedBytes, countStyle: .file)). Puede variar por snapshots y otras actividades.")
                    .font(.system(size: 14))
                    .foregroundColor(theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            
            HStack(spacing: 14) {
                Button("← Inicio") {
                    withAnimation {
                        viewModel.resetSmartScanToIdle()
                    }
                }
                .buttonStyle(.bordered)
                .tint(theme.accentLilac)
                
                Button("Nuevo Escaneo") {
                    viewModel.showCleanCompleted = false
                    viewModel.startJunkScan()
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accentViolet)
            }
            
            Spacer()
        }
    }
}
