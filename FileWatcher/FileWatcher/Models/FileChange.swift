import Foundation

enum FileChangeType: String, CaseIterable, Identifiable {
    case created = "Created"
    case modified = "Modified"
    case deleted = "Deleted"
    case renamed = "Renamed"
    
    var id: String { self.rawValue }
    
    var icon: String {
        switch self {
        case .created: return "plus.circle.fill"
        case .modified: return "pencil.circle.fill"
        case .deleted: return "trash.circle.fill"
        case .renamed: return "arrow.triangle.swap.circle.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .created: return .green
        case .modified: return .blue
        case .deleted: return .red
        case .renamed: return .orange
        }
    }
}

import SwiftUI

struct FileChange: Identifiable, Equatable {
    let id = UUID()
    let type: FileChangeType
    let path: String
    let oldPath: String?
    let timestamp: Date
    let fileType: String
    
    var fileName: String {
        (path as NSString).lastPathComponent
    }
    
    var oldFileName: String? {
        guard let oldPath = oldPath else { return nil }
        return (oldPath as NSString).lastPathComponent
    }
    
    var fileExtension: String {
        (path as NSString).pathExtension.lowercased()
    }
    
    init(type: FileChangeType, path: String, oldPath: String? = nil, timestamp: Date = Date()) {
        self.type = type
        self.path = path
        self.oldPath = oldPath
        self.timestamp = timestamp
        
        let ext = (path as NSString).pathExtension.lowercased()
        if ext.isEmpty {
            self.fileType = "Folder"
        } else {
            self.fileType = ext.uppercased()
        }
    }
    
    static func == (lhs: FileChange, rhs: FileChange) -> Bool {
        lhs.id == rhs.id
    }
}
