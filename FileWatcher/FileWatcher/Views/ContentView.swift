import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var fileMonitor: FileMonitor
    @State private var isShowingFolderPicker = false
    @State private var isShowingExportPanel = false
    
    var body: some View {
        VStack(spacing: 0) {
            HeaderView(
                isShowingFolderPicker: $isShowingFolderPicker,
                isShowingExportPanel: $isShowingExportPanel
            )
            
            Divider()
            
            FilterView()
            
            Divider()
            
            TimelineView()
        }
        .fileImporter(
            isPresented: $isShowingFolderPicker,
            allowedContentTypes: [UTType.folder],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    fileMonitor.startMonitoring(path: url.path)
                }
            case .failure(let error):
                print("Failed to select folder: \(error)")
            }
        }
        .fileExporter(
            isPresented: $isShowingExportPanel,
            document: TextDocument(),
            contentType: UTType.plainText,
            defaultFilename: "file-audit-report.txt"
        ) { result in
            if case .success(let url) = result {
                _ = fileMonitor.exportReport(to: url)
            }
        }
    }
}

struct HeaderView: View {
    @EnvironmentObject var fileMonitor: FileMonitor
    @Binding var isShowingFolderPicker: Bool
    @Binding var isShowingExportPanel: Bool
    
    var body: some View {
        HStack(spacing: 16) {
            Button(action: {
                if fileMonitor.isMonitoring {
                    fileMonitor.stopMonitoring()
                } else {
                    isShowingFolderPicker = true
                }
            }) {
                Label(
                    fileMonitor.isMonitoring ? "Stop Monitoring" : "Select Folder",
                    systemImage: fileMonitor.isMonitoring ? "stop.fill" : "folder.badge.plus"
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(fileMonitor.isMonitoring ? .red : .accentColor)
            
            if fileMonitor.isMonitoring {
                StatusIndicatorView(isActive: true)
                Text("Monitoring")
                    .foregroundColor(.secondary)
            }
            
            if let path = fileMonitor.monitoredPath {
                Text(path)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            
            Spacer()
            
            Button(action: {
                fileMonitor.clearHistory()
            }) {
                Label("Clear", systemImage: "trash")
            }
            .buttonStyle(.bordered)
            .disabled(fileMonitor.fileChanges.isEmpty)
            
            Button(action: {
                isShowingExportPanel = true
            }) {
                Label("Export Report", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.bordered)
            .disabled(fileMonitor.fileChanges.isEmpty)
        }
        .padding()
    }
}

struct FilterView: View {
    @EnvironmentObject var fileMonitor: FileMonitor
    
    var body: some View {
        HStack(spacing: 12) {
            Text("Filter by type:")
                .font(.caption)
                .foregroundColor(.secondary)
            
            Picker("File Type", selection: $fileMonitor.filterType) {
                Text("All").tag(String?.none)
                ForEach(fileMonitor.availableFileTypes, id: \.self) { type in
                    Text(type.uppercased()).tag(String?.some(type))
                }
            }
            .pickerStyle(.menu)
            .frame(width: 120)
            
            Spacer()
            
            Text("\(fileMonitor.filteredChanges.count) events")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
}

struct TimelineView: View {
    @EnvironmentObject var fileMonitor: FileMonitor
    
    var body: some View {
        ScrollViewReader { proxy in
            List(fileMonitor.filteredChanges) { change in
                FileChangeRow(change: change)
                    .listRowSeparator(.visible)
            }
            .listStyle(.plain)
            .overlay(
                Group {
                    if fileMonitor.filteredChanges.isEmpty {
                        EmptyStateView()
                    }
                }
            )
        }
    }
}

struct FileChangeRow: View {
    let change: FileChange
    
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: change.type.icon)
                .foregroundColor(change.type.color)
                .font(.title2)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(change.fileName)
                        .font(.body)
                        .fontWeight(.medium)
                    
                    Text(change.type.rawValue)
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(change.type.color.opacity(0.2))
                        .foregroundColor(change.type.color)
                        .cornerRadius(4)
                    
                    Text(change.fileType)
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.1))
                        .foregroundColor(.secondary)
                        .cornerRadius(4)
                }
                
                Text(change.path)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                
                if change.type == .renamed, let oldName = change.oldFileName {
                    Text("Was: \(oldName)")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }
            
            Spacer()
            
            Text(Self.timeFormatter.string(from: change.timestamp))
                .font(.caption)
                .foregroundColor(.secondary)
                .monospacedDigit()
        }
        .padding(.vertical, 8)
    }
}

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "eye.slash")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            Text("No file changes detected")
                .font(.title2)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            Text("Select a folder to start monitoring")
                .font(.body)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct StatusIndicatorView: View {
    let isActive: Bool
    
    var body: some View {
        Circle()
            .fill(isActive ? Color.green : Color.red)
            .frame(width: 8, height: 8)
            .overlay(
                Circle()
                    .stroke(Color.white, lineWidth: 1)
            )
    }
}

struct TextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    
    init() {}
    
    init(configuration: ReadConfiguration) throws {
    }
    
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        return FileWrapper(regularFileWithContents: Data())
    }
}
