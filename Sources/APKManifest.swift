import Foundation

/// Lit l'identifiant de paquet dans le AndroidManifest.xml binaire d'un .APK (aucun outil du SDK requis).
enum APKManifest {
    static func packageName(apkPath: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-p", apkPath, "AndroidManifest.xml"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return packageName(manifest: [UInt8](data))
    }

    static func packageName(manifest b: [UInt8]) -> String? {
        func u16(_ o: Int) -> Int { o >= 0 && o + 2 <= b.count ? Int(b[o]) | Int(b[o + 1]) << 8 : 0 }
        func u32(_ o: Int) -> Int { u16(o) | u16(o + 2) << 16 }
        guard b.count > 8, u16(0) == 0x0003 else { return nil }

        var strings: [String] = []
        var offset = u16(2)
        while offset + 8 <= b.count {
            let type = u16(offset)
            let header = u16(offset + 2)
            let size = u32(offset + 4)
            guard size >= 8, offset + size <= b.count else { return nil }
            if type == 0x0001 {
                let utf8 = u32(offset + 16) & 0x100 != 0
                let start = offset + u32(offset + 20)
                for i in 0..<u32(offset + 8) {
                    var p = start + u32(offset + header + 4 * i)
                    guard p >= 0, p + 2 <= b.count else { return nil }
                    if utf8 {
                        p += b[p] & 0x80 != 0 ? 2 : 1
                        guard p + 2 <= b.count else { return nil }
                        var length = Int(b[p])
                        if length & 0x80 != 0 { length = (length & 0x7F) << 8 | Int(b[p + 1]); p += 2 } else { p += 1 }
                        guard p + length <= b.count else { return nil }
                        strings.append(String(decoding: b[p..<p + length], as: UTF8.self))
                    } else {
                        var length = u16(p)
                        if length & 0x8000 != 0 { length = (length & 0x7FFF) << 16 | u16(p + 2); p += 4 } else { p += 2 }
                        guard p + 2 * length <= b.count else { return nil }
                        strings.append(String(decoding: (0..<length).map { UInt16(u16(p + 2 * $0)) }, as: UTF16.self))
                    }
                }
            } else if type == 0x0102 {
                // Premier élément du document : <manifest package="…">
                let ext = offset + header
                let name = u32(ext + 4)
                guard name < strings.count, strings[name] == "manifest" else { return nil }
                var attribute = ext + u16(ext + 8)
                let step = u16(ext + 10)
                for _ in 0..<u16(ext + 12) {
                    let key = u32(attribute + 4)
                    let value = u32(attribute + 8)
                    if key < strings.count, strings[key] == "package", value < strings.count {
                        return strings[value]
                    }
                    attribute += step
                }
                return nil
            }
            offset += size
        }
        return nil
    }
}
