import Foundation

struct CommandResult {
    let exitCode: Int32
    let stdout: String
    let stderr: String

    var succeeded: Bool { exitCode == 0 }
}

enum ProcessRunner {
    static func run(
        executable: String,
        arguments: [String] = [],
        environment: [String: String]? = nil,
        timeout: TimeInterval = 30
    ) async -> CommandResult {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments

            var env = ProcessInfo.processInfo.environment
            let extraPath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
            env["PATH"] = extraPath + ":" + (env["PATH"] ?? "")
            if let custom = environment {
                for (k, v) in custom { env[k] = v }
            }
            process.environment = env

            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = errPipe

            final class FinishBox: @unchecked Sendable {
                private let lock = NSLock()
                private var value = false
                func tryMarkFinished() -> Bool {
                    lock.lock()
                    defer { lock.unlock() }
                    if value { return false }
                    value = true
                    return true
                }
                var isFinished: Bool {
                    lock.lock()
                    defer { lock.unlock() }
                    return value
                }
            }
            let box = FinishBox()

            // Les tubes sont vidés pendant l'exécution : au-delà de 64 Ko, le processus resterait bloqué.
            final class DataBox: @unchecked Sendable { var data = Data() }
            let output = DataBox()
            let errors = DataBox()
            let readers = DispatchGroup()

            let timer = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
            timer.schedule(deadline: .now() + timeout)
            timer.setEventHandler {
                if !box.isFinished && process.isRunning {
                    process.terminate()
                }
            }
            timer.resume()

            let launched = DispatchSemaphore(value: 0)
            process.terminationHandler = { proc in
                timer.cancel()
                guard box.tryMarkFinished() else { return }

                launched.wait()
                readers.wait()
                let stdout = String(decoding: output.data, as: UTF8.self)
                let stderr = String(decoding: errors.data, as: UTF8.self)
                continuation.resume(returning: CommandResult(exitCode: proc.terminationStatus, stdout: stdout, stderr: stderr))
            }

            do {
                try process.run()
                for (pipe, target) in [(outPipe, output), (errPipe, errors)] {
                    DispatchQueue.global(qos: .userInitiated).async(group: readers) {
                        target.data = pipe.fileHandleForReading.readDataToEndOfFile()
                    }
                }
                launched.signal()
            } catch {
                timer.cancel()
                if box.tryMarkFinished() {
                    continuation.resume(returning: CommandResult(exitCode: -1, stdout: "", stderr: error.localizedDescription))
                }
            }
        }
    }
}
