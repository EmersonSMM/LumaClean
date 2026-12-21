import SwiftUI
import LumaCleanCore

public struct DuplicatesView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            headerView
            
            Divider()
                .background(theme.borderSubtle)
            
            if viewModel.isDuplicateScanning {
                scanningView
            } else if viewModel.duplicateGroups.isEmpty {
                emptyView
            } else {
                duplicateListView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
    }
    
    // MARK: - Header
    private var headerView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
            if !viewModel.duplicateGroups.isEmpty {
                Button(action: {
                    viewModel.resetDuplicatesToIdle()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                        Text("Nuevo análisis")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(theme.backgroundCard)
                    .foregroundColor(theme.accentLilac)
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(theme.borderSubtle, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
            
            VStack(alignment: .leading, spacing: 3) {
                Text("Buscador de Duplicados")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(theme.textPrimary)
                Text("Detección estricta por huella de contenido bit a bit (SHA-256) en cualquier disco")
                    .font(.system(size: 12))
                    .foregroundColor(theme.textSecondary)
            }
            
            Spacer()
            
            }
            HStack(spacing: 10) {
            // Selector de Unidad
            if !viewModel.mountedVolumes.isEmpty {
                Picker("Unidad", selection: $viewModel.selectedVolume) {
                    ForEach(viewModel.mountedVolumes, id: \.self) { vol in
                        Text(vol.volumeName).tag(Optional(vol))
                    }
                }
                .frame(width: 190)
            }
            
            if !viewModel.duplicateGroups.isEmpty {
                // Selector de Estrategia de Selección Inteligente
                Menu {
                    ForEach(DuplicateKeepStrategy.allCases) { strategy in
                        Button(strategy.rawValue) {
                            viewModel.applyDuplicateStrategy(strategy)
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "wand.and.stars")
                        Text(viewModel.duplicateStrategy.rawValue)
                    }
                    .font(.system(size: 12, weight: .medium))
                }
                .frame(width: 200)

                Button(viewModel.selectedDuplicateCount == 0 ? "Marcar copias" : "Desmarcar") {
                    viewModel.setAllDuplicateCopiesSelected(viewModel.selectedDuplicateCount == 0)
                }
                .buttonStyle(LumaSecondaryButtonStyle())

                Button(action: {
                    viewModel.deleteDuplicates()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "trash")
                        Text("Eliminar (\(ByteCountFormatter.string(fromByteCount: viewModel.selectedDuplicateSize, countStyle: .file)))")
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(theme.statusDanger)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.selectedDuplicateCount == 0)
            }

            Button(action: {
                viewModel.startDuplicateScan()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.clockwise")
                    Text(viewModel.duplicateGroups.isEmpty ? "Buscar Duplicados" : "Reescanear")
                }
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(theme.accentViolet)
                .foregroundColor(.white)
                .cornerRadius(8)
            }
            .disabled(viewModel.isDuplicateScanning)
            .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }
    
    // MARK: - Estado Escaneando
    private var scanningView: some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .scaleEffect(1.2)
                .tint(theme.accentLilac)
            Text("Calculando huellas SHA-256 e inspeccionando inodos...")
                .font(.system(size: 13))
                .foregroundColor(theme.textSecondary)
            Spacer()
        }
    }
    
    // MARK: - Estado Vacío
    private var emptyView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "square.on.square.fill")
                .font(.system(size: 54))
                .foregroundColor(theme.accentLilac.opacity(0.6))
            Text("No hay duplicados encontrados o pulsa Buscar")
                .font(.system(size: 15))
                .foregroundColor(theme.textSecondary)
            Button("Iniciar Análisis de Duplicados") {
                viewModel.startDuplicateScan()
            }
            .buttonStyle(LumaPrimaryButtonStyle(tint: theme.accentViolet))
            Spacer()
        }
    }
    
    // MARK: - Lista de Grupos de Duplicados
    private var duplicateListView: some View {
        List {
            ForEach(viewModel.duplicateGroups) { group in
                Section(header:
                    HStack {
                        Text("Huella: \(group.shortHash)  •  \(group.formattedFileSize) c/u")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(theme.accentLilac)
                        Spacer()
                        Text("Desperdicio: \(group.formattedWastedSize)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(theme.statusWarning)
                    }
                    .padding(.vertical, 4)
                ) {
                    ForEach(group.items) { item in
                        duplicateItemRow(group: group, item: item)
                    }
                }
            }
        }
        .listStyle(.inset)
    }
    
    private func duplicateItemRow(group: LumaDuplicateGroup, item: LumaDuplicateItem) -> some View {
        HStack(spacing: 12) {
            Button(action: {
                if !item.isOriginal {
                    if let gIdx = viewModel.duplicateGroups.firstIndex(where: { $0.id == group.id }),
                       let iIdx = viewModel.duplicateGroups[gIdx].items.firstIndex(where: { $0.id == item.id }) {
                        viewModel.duplicateGroups[gIdx].items[iIdx].isSelected.toggle()
                    }
                }
            }) {
                Image(systemName: item.isOriginal ? "lock.fill" : (item.isSelected ? "checkmark.square.fill" : "square"))
                    .foregroundColor(item.isOriginal ? theme.textMuted : (item.isSelected ? theme.accentLilac : theme.textMuted))
            }
            .buttonStyle(.plain)
            .disabled(item.isOriginal)
            
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.textPrimary)
                    if item.isOriginal {
                        Text("ORIGINAL PROTEGIDO")
                            .font(.system(size: 8, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(theme.statusSuccess.opacity(0.2))
                            .foregroundColor(theme.statusSuccess)
                            .cornerRadius(4)
                    }
                }
                Text(item.path)
                    .font(.system(size: 10))
                    .foregroundColor(theme.textMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            
            Spacer()
            
            Button(action: {
                viewModel.revealInFinder(url: item.url)
            }) {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 11))
                    .foregroundColor(theme.textSecondary)
            }
            .buttonStyle(.plain)
            .help("Mostrar en Finder")
            
            Text(item.formattedDate)
                .font(.system(size: 11))
                .foregroundColor(theme.textMuted)
            
            Text(item.formattedSize)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(theme.textSecondary)
                .frame(width: 70, alignment: .trailing)
        }
        .padding(.vertical, 3)
    }
}
