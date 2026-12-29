// Godensio Song Mastering for iPhone and iPad · Godensio
import UIKit
import WebKit
import Security
import UniformTypeIdentifiers

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = DeskViewController()
        w.backgroundColor = DeskViewController.background
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

/// Serves the desk from inside the app as godensio://app/…, so its engine, separator and storage work like on a website.
final class DeskSchemeHandler: NSObject, WKURLSchemeHandler {
    let root: URL
    init(root: URL) { self.root = root }
    static let types: [String: String] = [
        "html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "mjs": "text/javascript; charset=utf-8",
        "css": "text/css; charset=utf-8", "json": "application/json", "wasm": "application/wasm", "svg": "image/svg+xml",
        "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "gif": "image/gif", "webp": "image/webp", "ico": "image/x-icon",
        "woff2": "font/woff2", "woff": "font/woff", "ttf": "font/ttf", "otf": "font/otf", "mp3": "audio/mpeg", "wav": "audio/wav",
        "m4a": "audio/mp4", "mp4": "video/mp4", "txt": "text/plain; charset=utf-8", "bin": "application/octet-stream"]
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        var path = url.path.removingPercentEncoding ?? url.path
        if path.isEmpty || path == "/" { path = "/index.html" }
        let file = root.appendingPathComponent(String(path.dropFirst())).standardizedFileURL
        guard file.path.hasPrefix(root.standardizedFileURL.path),
              let data = try? Data(contentsOf: file, options: .mappedIfSafe) else {
            let r = HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/plain"])!
            task.didReceive(r); task.didReceive(Data("Not found".utf8)); task.didFinish(); return
        }
        let type = Self.types[file.pathExtension.lowercased()] ?? "application/octet-stream"
        let r = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                headerFields: ["Content-Type": type, "Content-Length": String(data.count), "Cache-Control": "no-cache"])!
        task.didReceive(r); task.didReceive(data); task.didFinish()
    }
    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

final class DeskViewController: UIViewController, WKScriptMessageHandlerWithReply, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate {
    static let background = UIColor(red: 0.08, green: 0.086, blue: 0.106, alpha: 1)
    private var web: WKWebView!
    private var files: [Int: (handle: FileHandle, url: URL, name: String)] = [:]
    private var nextId = 1
    private var downloads: [ObjectIdentifier: URL] = [:]
    private let selfTest = ProcessInfo.processInfo.arguments.contains("-selftest")
    private lazy var docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Self.background
        let www = Bundle.main.resourceURL!.appendingPathComponent("www")
        let cfg = WKWebViewConfiguration()
        cfg.setURLSchemeHandler(DeskSchemeHandler(root: www), forURLScheme: "godensio")
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.websiteDataStore = .default()
        let uc = cfg.userContentController
        if let src = Bundle.main.url(forResource: "ios-bridge", withExtension: "js"), var js = try? String(contentsOf: src) {
            js = js.replacingOccurrences(of: "__GD_DEVICE__", with: DeviceCode.get())
            uc.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        }
        if selfTest, let src = Bundle.main.url(forResource: "selftest", withExtension: "js"), let js = try? String(contentsOf: src) {
            uc.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        uc.addScriptMessageHandler(self, contentWorld: .page, name: "gd")

        web = WKWebView(frame: view.bounds, configuration: cfg)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.isOpaque = false
        web.backgroundColor = Self.background
        web.scrollView.backgroundColor = Self.background
        web.uiDelegate = self
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = false
        if #available(iOS 16.4, *) { web.isInspectable = true }
        view.addSubview(web)
        web.load(URLRequest(url: URL(string: "godensio://app/mastering/index.html")!))
    }

    // MARK: messages from the desk (saving, sharing, printing)
    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
        guard let o = message.body as? [String: Any], let op = o["op"] as? String else { replyHandler(nil, "bad message"); return }
        switch op {
        case "begin":
            let name = Self.clean(o["name"] as? String ?? "Godensio file")
            let url = uniqueURL(name)
            guard FileManager.default.createFile(atPath: url.path, contents: nil), let h = try? FileHandle(forWritingTo: url) else { replyHandler(0, nil); return }
            let id = nextId; nextId += 1; files[id] = (h, url, url.lastPathComponent); replyHandler(id, nil)
        case "chunk":
            guard let id = o["id"] as? Int, let f = files[id], let s = o["data"] as? String, let d = Data(base64Encoded: s) else { replyHandler(false, nil); return }
            do { try f.handle.write(contentsOf: d); replyHandler(true, nil) } catch { replyHandler(false, nil) }
        case "end":
            guard let id = o["id"] as? Int, let f = files.removeValue(forKey: id) else { replyHandler(nil, "unknown file"); return }
            try? f.handle.close(); replyHandler(f.name, nil)
        case "fail":
            for (_, f) in files { try? f.handle.close(); try? FileManager.default.removeItem(at: f.url) }
            files.removeAll(); replyHandler(true, nil)
        case "share":
            let url = docs.appendingPathComponent(Self.clean(o["name"] as? String ?? ""))
            if FileManager.default.fileExists(atPath: url.path) { share([url]) }
            replyHandler(true, nil)
        case "print":
            let p = UIPrintInteractionController.shared
            let info = UIPrintInfo(dictionary: nil); info.jobName = o["title"] as? String ?? "Godensio Song Mastering"; info.outputType = .general
            p.printInfo = info; p.printFormatter = web.viewPrintFormatter(); p.present(animated: true)
            replyHandler(true, nil)
        default: replyHandler(nil, "unknown")
        }
    }

    private static func clean(_ s: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>\u{0}")
        let t = s.components(separatedBy: bad).joined(separator: "_").trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? "Godensio file" : String(t.prefix(180))
    }
    private func uniqueURL(_ name: String) -> URL {
        var url = docs.appendingPathComponent(name), n = 2
        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
        while FileManager.default.fileExists(atPath: url.path) {
            url = docs.appendingPathComponent(ext.isEmpty ? "\(base) (\(n))" : "\(base) (\(n)).\(ext)"); n += 1
        }
        return url
    }
    private func share(_ items: [Any]) {
        let a = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let pop = a.popoverPresentationController { pop.sourceView = view; pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 80, width: 1, height: 1) }
        present(a, animated: true)
    }

    // MARK: links: the desk stays inside the app, email and web links open in Mail or Safari
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url, let scheme = url.scheme?.lowercased() else { decisionHandler(.cancel); return }
        if action.shouldPerformDownload { decisionHandler(.download); return }
        if ["godensio", "blob", "data", "about"].contains(scheme) { decisionHandler(.allow); return }
        UIApplication.shared.open(url); decisionHandler(.cancel)
    }
    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(response.canShowMIMEType ? .allow : .download)
    }
    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = self }
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let url = uniqueURL(Self.clean(suggestedFilename)); downloads[ObjectIdentifier(download)] = url; completionHandler(url)
    }
    func downloadDidFinish(_ download: WKDownload) {
        if let url = downloads.removeValue(forKey: ObjectIdentifier(download)) { share([url]) }
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url {
            if url.scheme == "godensio" { webView.load(action.request) } else { UIApplication.shared.open(url) }
        }
        return nil
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard selfTest else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.runSelfTest() }
    }
    private func runSelfTest() {
        web.callAsyncJavaScript("return await window.__gdSelfTest()", arguments: [:], in: nil, in: .page) { result in
            let text: String
            switch result { case .success(let v): text = (v as? String) ?? "\(String(describing: v))"; case .failure(let e): text = "{\"ok\":false,\"error\":\"\(e.localizedDescription)\"}" }
            try? text.write(to: self.docs.appendingPathComponent("selftest.json"), atomically: true, encoding: .utf8)
            self.web.takeSnapshot(with: nil) { img, _ in
                if let d = img?.pngData() { try? d.write(to: self.docs.appendingPathComponent("selftest-screen.png")) }
                try? "done".write(to: self.docs.appendingPathComponent("selftest.done"), atomically: true, encoding: .utf8)
            }
        }
    }

    // MARK: alerts, confirms and prompts from the desk
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        if selfTest { completionHandler(); return }
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(a, animated: true)
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        if selfTest { completionHandler(true); return }
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(a, animated: true)
    }
    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        if selfTest { completionHandler(defaultText); return }
        let a = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        a.addTextField { $0.text = defaultText }
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(a.textFields?.first?.text) })
        present(a, animated: true)
    }
}

/// This device's code for the access token (e.g. K7Q2-9XMD). Kept in the Keychain, so it stays the same when the app is re-installed.
enum DeviceCode {
    static let alphabet = Array("23456789ABCDEFGHJKMNPQRSTVWXYZ")
    static func get() -> String {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.godensio.songmastering",
                                kSecAttrAccount as String: "device-code", kSecReturnData as String: true]
        var out: AnyObject?
        if SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data, let s = String(data: d, encoding: .utf8), s.count == 9 { return s }
        var c = ""
        for i in 0..<8 { if i == 4 { c += "-" }; c.append(alphabet[Int.random(in: 0..<alphabet.count)]) }
        let add: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.godensio.songmastering",
                                  kSecAttrAccount as String: "device-code", kSecValueData as String: Data(c.utf8),
                                  kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        SecItemAdd(add as CFDictionary, nil)
        return c
    }
}
