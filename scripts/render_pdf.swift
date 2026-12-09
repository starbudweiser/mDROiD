import AppKit
import Foundation
import WebKit

@MainActor
final class PDFRenderer: NSObject, WKNavigationDelegate {
    private let webView: WKWebView
    private let outputURL: URL

    init(outputURL: URL) {
        self.outputURL = outputURL
        let config = WKWebViewConfiguration()
        self.webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 595, height: 842), configuration: config)
        super.init()
        self.webView.navigationDelegate = self
    }

    func render(html: String) {
        webView.loadHTMLString(html, baseURL: nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let pdfConfig = WKPDFConfiguration()
        pdfConfig.rect = CGRect(x: 0, y: 0, width: 595.28, height: 841.89)
        webView.createPDF(configuration: pdfConfig) { result in
            switch result {
            case .success(let data):
                do {
                    try data.write(to: self.outputURL)
                    print("PDF OK: \(self.outputURL.path)")
                    exit(0)
                } catch {
                    fputs("Write error: \(error)\n", stderr)
                    exit(1)
                }
            case .failure(let error):
                fputs("PDF error: \(error)\n", stderr)
                exit(1)
            }
        }
    }
}

func markdownToHTML(_ md: String, title: String) -> String {
    var htmlLines: [String] = []
    var inList = false
    var inTable = false
    var inCode = false

    func closeOpenBlocks() {
        if inList { htmlLines.append("</ul>"); inList = false }
        if inTable { htmlLines.append("</tbody></table>"); inTable = false }
    }

    func inlineFormat(_ s: String) -> String {
        var out = s
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        // Bold **...**
        out = out.replacingOccurrences(of: #"\*\*([^*]+)\*\*"#, with: "<strong>$1</strong>", options: .regularExpression)
        // Inline code `...`
        out = out.replacingOccurrences(of: #"`([^`]+)`"#, with: "<code>$1</code>", options: .regularExpression)
        return out
    }

    for raw in md.components(separatedBy: .newlines) {
        let line = raw.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("```") {
            closeOpenBlocks()
            if inCode { htmlLines.append("</code></pre>"); inCode = false }
            else { htmlLines.append("<pre><code>"); inCode = true }
            continue
        }
        if inCode {
            htmlLines.append(raw.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;"))
            continue
        }
        if line.isEmpty {
            closeOpenBlocks()
            continue
        }
        if line.hasPrefix("# ") {
            closeOpenBlocks()
            htmlLines.append("<h1>\(inlineFormat(String(line.dropFirst(2))))</h1>")
        } else if line.hasPrefix("## ") {
            closeOpenBlocks()
            htmlLines.append("<h2>\(inlineFormat(String(line.dropFirst(3))))</h2>")
        } else if line.hasPrefix("- ") || line.range(of: #"^\d+\. "#, options: .regularExpression) != nil {
            if inTable { htmlLines.append("</tbody></table>"); inTable = false }
            if !inList { htmlLines.append("<ul>"); inList = true }
            let item = line.replacingOccurrences(of: #"^(- |\d+\. )"#, with: "", options: .regularExpression)
            htmlLines.append("<li>\(inlineFormat(item))</li>")
        } else if line.hasPrefix("|") && line.hasSuffix("|") {
            if line.contains("---") { continue }
            let cells = line.dropFirst().dropLast().split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            if !inTable {
                if inList { htmlLines.append("</ul>"); inList = false }
                htmlLines.append("<table><thead><tr>" + cells.map { "<th>\(inlineFormat($0))</th>" }.joined() + "</tr></thead><tbody>")
                inTable = true
            } else {
                htmlLines.append("<tr>" + cells.map { "<td>\(inlineFormat($0))</td>" }.joined() + "</tr>")
            }
        } else {
            closeOpenBlocks()
            htmlLines.append("<p>\(inlineFormat(line))</p>")
        }
    }
    closeOpenBlocks()

    return """
    <!doctype html>
    <html lang="fr"><head><meta charset="utf-8"><title>\(title)</title>
    <style>
      @page { margin: 20mm 18mm; }
      body { font: 11pt/1.5 -apple-system, "SF Pro Text", sans-serif; color: #1c180e; background: #fff; margin: 24px 32px; }
      h1 { font-size: 20pt; font-weight: 700; color: #131316; border-bottom: 2px solid #0a84ff; padding-bottom: 6px; margin: 0 0 14px; }
      h2 { font-size: 13pt; font-weight: 700; color: #0a84ff; margin: 18px 0 8px; }
      p { margin: 6px 0 10px; }
      ul { margin: 6px 0 10px 18px; padding: 0; }
      li { margin: 4px 0; }
      code { font-family: ui-monospace, "SF Mono", Menlo, monospace; font-size: 9.5pt; background: #f2f2f5; padding: 1px 4px; border-radius: 3px; }
      pre { background: #f5f5f7; padding: 10px 12px; border-radius: 6px; overflow: hidden; }
      pre code { background: none; padding: 0; }
      table { width: 100%; border-collapse: collapse; margin: 10px 0 14px; font-size: 9.5pt; }
      th, td { border: 1px solid #d8d8de; padding: 6px 8px; text-align: left; vertical-align: top; }
      th { background: #f2f2f5; font-weight: 600; }
    </style></head><body>
    \(htmlLines.joined(separator: "\n"))
    </body></html>
    """
}

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: render_pdf <input.md> <output.pdf>\n", stderr)
    exit(1)
}

let inputPath = CommandLine.arguments[1]
let outputPath = CommandLine.arguments[2]
let md = try String(contentsOfFile: inputPath, encoding: .utf8)
let title = URL(fileURLWithPath: inputPath).deletingPathExtension().lastPathComponent
let html = markdownToHTML(md, title: title)

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    let renderer = PDFRenderer(outputURL: URL(fileURLWithPath: outputPath))
    renderer.render(html: html)
    app.run()
}
