import Foundation
import Combine
import SwiftUI

class FileMonitor: ObservableObject {
    @Published var monitoredPath: String?
    @Published var fileChanges: [FileChange] = []
    @Published var isMonitoring: Bool = false
    @Published var filterType: String?
    
    private var stream: FSEventStreamRef?
    private var lastEventId: FSEventStreamEventId = FSEventStreamEventId(kFSEventStreamEventIdSinceNow)
    
    var filteredChanges: [FileChange] {
        guard let filterType = filterType, !filterType.isEmpty else {
            return fileChanges
        }
        return fileChanges.filter { $0.fileExtension == filterType.lowercased() }
    }
    
    var availableFileTypes: [String] {
        let types = Set(fileChanges.map { $0.fileExtension })
        return Array(types).sorted()
    }
    
    func startMonitoring(path: String) {
        stopMonitoring()
        monitoredPath = path
        isMonitoring = true
        
        let pathsToWatch = [path] as CFArray
        let context = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        
        var contextStruct = FSEventStreamContext(
            version: 0,
            info: context,
            retain: { pointer -> UnsafeRawPointer? in
                guard let pointer = pointer else { return nil }
                let unmanaged = Unmanaged<FileMonitor>.fromOpaque(pointer)
                _ = unmanaged.retain()
                return UnsafeRawPointer(pointer)
            },
            release: { pointer in
                guard let pointer = pointer else { return }
                let unmanaged = Unmanaged<FileMonitor>.fromOpaque(pointer)
                unmanaged.release()
            },
            copyDescription: nil
        )
        
        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            { (streamRef, clientCallBackInfo, numEvents, eventPaths, eventFlags, eventIds) in
                guard let info = clientCallBackInfo, numEvents > 0 else { return }
                
                let monitor = Unmanaged<FileMonitor>.fromOpaque(info).takeUnretainedValue()
                
                let paths = Unmanaged<NSArray>.fromOpaque(eventPaths).takeUnretainedValue() as! [String]
                var events: [(String, FSEventStreamEventFlags)] = []
                events.reserveCapacity(numEvents)
                
                for i in 0..<numEvents {
                    let flags = eventFlags[i]
                    let path = paths[i]
                    events.append((path, flags))
                }
                
                DispatchQueue.main.async { [weak monitor] in
                    guard let monitor = monitor else { return }
                    monitor.processEvents(events)
                }
            },
            &contextStruct,
            pathsToWatch,
            lastEventId,
            0.1,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer)
        ) else {
            isMonitoring = false
            return
        }
        
        self.stream = stream
        
        FSEventStreamSetDispatchQueue(stream, DispatchQueue.main)
        FSEventStreamStart(stream)
    }
    
    func stopMonitoring() {
        guard let stream = stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        self.stream = nil
        isMonitoring = false
    }
    
    private func processEvents(_ events: [(String, FSEventStreamEventFlags)]) {
        var newChanges: [FileChange] = []
        
        for (path, flags) in events {
            let changeType: FileChangeType?
            
            if (flags & FSEventStreamEventFlags(kFSEventStreamEventFlagItemRenamed)) != 0 {
                changeType = .renamed
            } else if (flags & FSEventStreamEventFlags(kFSEventStreamEventFlagItemRemoved)) != 0 {
                changeType = .deleted
            } else if (flags & FSEventStreamEventFlags(kFSEventStreamEventFlagItemCreated)) != 0 {
                changeType = .created
            } else if (flags & FSEventStreamEventFlags(kFSEventStreamEventFlagItemModified)) != 0 {
                changeType = .modified
            } else {
                continue
            }
            
            if let changeType = changeType {
                newChanges.append(FileChange(type: changeType, path: path))
            }
        }
        
        if !newChanges.isEmpty {
            fileChanges.insert(contentsOf: newChanges, at: 0)
            if fileChanges.count > 1000 {
                fileChanges.removeLast(fileChanges.count - 1000)
            }
        }
    }
    
    func clearHistory() {
        fileChanges.removeAll()
    }
    
    func exportReport(to url: URL) -> Bool {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        
        var report = "File Watcher Audit Report\n"
        report += "========================\n\n"
        report += "Generated: \(dateFormatter.string(from: Date()))\n"
        report += "Monitored Path: \(monitoredPath ?? "N/A")\n"
        report += "Total Events: \(fileChanges.count)\n\n"
        report += "Event History:\n"
        report += "--------------\n\n"
        
        for change in fileChanges {
            let timestamp = dateFormatter.string(from: change.timestamp)
            var line = "[\(timestamp)] [\(change.type.rawValue.uppercased())] \(change.path)"
            if let oldName = change.oldFileName {
                line += " (was: \(oldName))"
            }
            line += "\n"
            report += line
        }
        
        do {
            try report.write(to: url, atomically: true, encoding: .utf8)
            return true
        } catch {
            print("Export failed: \(error)")
            return false
        }
    }
    
    deinit {
        stopMonitoring()
    }
}
