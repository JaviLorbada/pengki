import Darwin
import Foundation

/// The files this account's programs have open, as the kernel lists them:
/// about a tenth of a second for a thousand programs.
struct LiveOpenFiles: OpenFilesReading {
    func programs(in folders: [String]) async -> [String: String] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: self.search(folders))
            }
        }
    }

    private func search(_ folders: [String]) -> [String: String] {
        var programs: [String: String] = [:]
        for process in self.processes() where programs.count < folders.count {
            for file in self.openFiles(of: process) {
                for folder in folders where programs[folder] == nil && file.hasPrefix("\(folder)/") {
                    programs[folder] = self.name(of: process)
                }
            }
        }
        return programs
    }

    private func processes() -> [pid_t] {
        // Room for those that start meanwhile.
        var processes = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let size = Int32(processes.count * MemoryLayout<pid_t>.stride)
        let count = unsafe proc_listallpids(&processes, size)
        return Array(processes.prefix(Int(max(0, count))))
    }

    /// None for another account's, which the kernel doesn't tell of.
    private func openFiles(of process: pid_t) -> [String] {
        let stride = MemoryLayout<proc_fdinfo>.stride
        let room = Int(proc_pidinfo(process, PROC_PIDLISTFDS, 0, nil, 0)) / stride
        guard room > 0 else {
            return []
        }

        var descriptors = [proc_fdinfo](repeating: proc_fdinfo(), count: room)
        let size = unsafe proc_pidinfo(process, PROC_PIDLISTFDS, 0, &descriptors, Int32(room * stride))
        return descriptors
            .prefix(Int(max(0, size)) / stride)
            .filter { $0.proc_fdtype == UInt32(PROX_FDTYPE_VNODE) }
            .compactMap { self.path(of: $0.proc_fd, in: process) }
    }

    private func path(of descriptor: Int32, in process: pid_t) -> String? {
        var info = vnode_fdinfowithpath()
        let size = Int32(MemoryLayout<vnode_fdinfowithpath>.size)
        guard unsafe proc_pidfdinfo(process, descriptor, PROC_PIDFDVNODEPATHINFO, &info, size) == size else {
            return nil
        }

        return withUnsafeBytes(of: &info.pvip.vip_path) { bytes in
            unsafe String(bytes: bytes.prefix { $0 != 0 }, encoding: .utf8)
        }
    }

    private func name(of process: pid_t) -> String? {
        var name = [UInt8](repeating: 0, count: 2 * Int(MAXCOMLEN) + 1)
        let length = unsafe proc_name(process, &name, UInt32(name.count))
        return length > 0 ? String(bytes: name.prefix(Int(length)), encoding: .utf8) : nil
    }
}
