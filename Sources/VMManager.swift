import Foundation

@MainActor
final class VMManager {
    private var qemuProcess: Process?
    private var avdProcesses: [String: Process] = [:]

    var isQemuRunning: Bool {
        qemuProcess?.isRunning == true
    }

    var hasRunningAVD: Bool {
        avdProcesses.values.contains { $0.isRunning }
    }

    func isAVDRunning(_ name: String) -> Bool {
        avdProcesses[name]?.isRunning == true
    }

    func startQemu(
        qemuPath: String,
        imagePath: String,
        profile: PowerProfile,
        adbPort: Int = 5555,
        onExit: @escaping @MainActor (Int32) -> Void
    ) throws {
        guard !isQemuRunning else { return }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: qemuPath)

        let imageURL = URL(fileURLWithPath: imagePath)
        let imageDir = imageURL.deletingLastPathComponent()
        let dataDiskURL = imageDir.appendingPathComponent("vdb.qcow2")

        var args: [String] = [
            "-M", "virt,highmem=on",
            "-accel", "hvf",
            "-cpu", "host",
            "-smp", "\(profile.vCPUs)",
            "-m", "\(profile.memoryMB)",
            "-display", "none",
            "-device", "virtio-gpu-pci",
            "-device", "qemu-xhci",
            "-device", "usb-kbd",
            "-device", "usb-tablet",
            "-netdev", "user,id=net0,hostfwd=tcp:127.0.0.1:\(adbPort)-:5555",
            "-device", "virtio-net-pci,netdev=net0",
            "-drive", "file=\(imagePath),if=virtio,cache=writethrough"
        ]

        if imageURL.lastPathComponent.lowercased() != "vdb.qcow2",
           FileManager.default.fileExists(atPath: dataDiskURL.path) {
            args.append(contentsOf: ["-drive", "file=\(dataDiskURL.path),if=virtio,cache=writethrough"])
        }

        // UEFI firmware bundled by Homebrew QEMU
        let firmwareCandidates = [
            "/opt/homebrew/share/qemu/edk2-aarch64-code.fd",
            "/usr/local/share/qemu/edk2-aarch64-code.fd"
        ]
        if let fw = firmwareCandidates.first(where: { FileManager.default.fileExists(atPath: $0) }) {
            args.append(contentsOf: ["-bios", fw])
        }

        process.arguments = args
        // Personne ne lit ces sorties : un tube plein bloquerait la machine virtuelle.
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { proc in
            Task { @MainActor in
                onExit(proc.terminationStatus)
            }
        }

        try process.run()
        qemuProcess = process
    }

    func stopQemu() {
        guard let proc = qemuProcess, proc.isRunning else {
            qemuProcess = nil
            return
        }
        proc.terminate()
        qemuProcess = nil
    }

    func startAVD(
        emulatorPath: String,
        avdName: String,
        onExit: @escaping @MainActor (Int32) -> Void
    ) throws {
        guard !isAVDRunning(avdName) else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: emulatorPath)
        process.arguments = ["-avd", avdName, "-no-window", "-no-boot-anim", "-gpu", "host"]
        // Personne ne lit ces sorties : un tube plein bloquerait la machine virtuelle.
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { proc in
            Task { @MainActor in
                self.avdProcesses.removeValue(forKey: avdName)
                onExit(proc.terminationStatus)
            }
        }
        try process.run()
        avdProcesses[avdName] = process
    }

    func stopAVD(_ avdName: String) {
        avdProcesses[avdName]?.terminate()
        avdProcesses.removeValue(forKey: avdName)
    }

    func stopAll() {
        stopQemu()
        for (_, proc) in avdProcesses where proc.isRunning {
            proc.terminate()
        }
        avdProcesses.removeAll()
    }

    func sampleQemuUsage() async -> (cpu: Double, memoryMB: Int) {
        guard let pid = qemuProcess?.processIdentifier, isQemuRunning else {
            return (0, 0)
        }
        let res = await ProcessRunner.run(executable: "/bin/ps", arguments: ["-o", "%cpu=,rss=", "-p", "\(pid)"], timeout: 3)
        guard res.succeeded else { return (0, 0) }
        let parts = res.stdout.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: { $0.isWhitespace })
        guard parts.count >= 2 else { return (0, 0) }
        let cpu = Double(parts[0].replacingOccurrences(of: ",", with: ".")) ?? 0
        let rssKB = Int(parts[1]) ?? 0
        return (cpu, rssKB / 1024)
    }
}
