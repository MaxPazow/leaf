import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WebKit

struct LeafWebView: NSViewRepresentable {
  func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  func makeNSView(context: Context) -> WKWebView {
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = .nonPersistent()
    configuration.defaultWebpagePreferences.allowsContentJavaScript = true

    guard let resourceURL = Bundle.main.resourceURL else {
      let webView = WKWebView(frame: .zero, configuration: configuration)
      webView.loadHTMLString(Self.missingResourcesPage, baseURL: nil)
      return webView
    }

    let webRoot = resourceURL.appendingPathComponent("Web", isDirectory: true)
    let schemeHandler = LocalResourceSchemeHandler(rootURL: webRoot)
    configuration.setURLSchemeHandler(schemeHandler, forURLScheme: "leaf")
    configuration.userContentController.add(context.coordinator, name: "leafOpenDocument")
    context.coordinator.schemeHandler = schemeHandler

    let webView = WKWebView(frame: .zero, configuration: configuration)
    webView.uiDelegate = context.coordinator
    webView.navigationDelegate = context.coordinator
    context.coordinator.attach(to: webView)

    guard let indexURL = URL(string: "leaf://app/index.html") else {
      webView.loadHTMLString(Self.missingResourcesPage, baseURL: nil)
      return webView
    }

    webView.load(URLRequest(url: indexURL))
    return webView
  }

  func updateNSView(_ webView: WKWebView, context: Context) {}

  private static let missingResourcesPage = """
  <!doctype html>
  <meta name="color-scheme" content="light dark">
  <style>
    body { font: 15px -apple-system; display: grid; place-items: center; min-height: 100vh; margin: 0; }
    main { max-width: 32rem; padding: 2rem; text-align: center; }
  </style>
  <main><h1>Leaf couldn’t start.</h1><p>The bundled reader files are missing. Rebuild Leaf and try again.</p></main>
  """

  final class Coordinator: NSObject, WKUIDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    private weak var webView: WKWebView?
    private var openObserver: NSObjectProtocol?
    var schemeHandler: LocalResourceSchemeHandler?

    deinit {
      if let openObserver {
        NotificationCenter.default.removeObserver(openObserver)
      }
    }

    func attach(to webView: WKWebView) {
      self.webView = webView
      openObserver = NotificationCenter.default.addObserver(
        forName: .leafOpenDocument,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.showDocumentPicker()
      }
    }

    private func showDocumentPicker() {
      let panel = NSOpenPanel()
      panel.title = "Open a DOCX"
      panel.prompt = "Open"
      panel.canChooseDirectories = false
      panel.canChooseFiles = true
      panel.allowsMultipleSelection = false
      panel.allowedContentTypes = [
        UTType(filenameExtension: "docx") ?? .data,
      ]

      panel.begin { [weak self] response in
        guard response == .OK, let url = panel.url else { return }
        self?.openDocument(at: url)
      }
    }

    private func openDocument(at url: URL) {
      guard let webView else { return }

      do {
        let data = try Data(contentsOf: url)
        let payload: [String: String] = [
          "name": url.lastPathComponent,
          "base64": data.base64EncodedString(),
        ]
        let payloadData = try JSONSerialization.data(withJSONObject: payload)
        guard let payloadJSON = String(data: payloadData, encoding: .utf8) else {
          throw CocoaError(.fileReadCorruptFile)
        }
        webView.evaluateJavaScript("window.leafOpenDocumentFromNative(\(payloadJSON))")
      } catch {
        let alert = NSAlert(error: error)
        alert.messageText = "Leaf couldn’t open that document."
        alert.runModal()
      }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
      guard message.name == "leafOpenDocument" else { return }
      showDocumentPicker()
    }

    func webView(
      _ webView: WKWebView,
      runOpenPanelWith parameters: WKOpenPanelParameters,
      initiatedByFrame frame: WKFrameInfo,
      completionHandler: @escaping ([URL]?) -> Void
    ) {
      let panel = NSOpenPanel()
      panel.title = "Open a DOCX"
      panel.prompt = "Open"
      panel.canChooseDirectories = false
      panel.canChooseFiles = true
      panel.allowsMultipleSelection = false
      panel.allowedContentTypes = [
        UTType(filenameExtension: "docx") ?? .data,
      ]

      panel.begin { response in
        completionHandler(response == .OK ? panel.urls : nil)
      }
    }

    func webView(
      _ webView: WKWebView,
      decidePolicyFor navigationAction: WKNavigationAction,
      decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
      guard let url = navigationAction.request.url else {
        decisionHandler(.cancel)
        return
      }

      if url.isFileURL || ["leaf", "about", "data", "blob"].contains(url.scheme) {
        decisionHandler(.allow)
        return
      }

      if navigationAction.navigationType == .linkActivated {
        NSWorkspace.shared.open(url)
      }
      decisionHandler(.cancel)
    }
  }
}

final class LocalResourceSchemeHandler: NSObject, WKURLSchemeHandler {
  private let rootURL: URL

  init(rootURL: URL) {
    self.rootURL = rootURL.standardizedFileURL
  }

  func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
    guard
      let requestURL = urlSchemeTask.request.url,
      requestURL.scheme == "leaf",
      requestURL.host == "app"
    else {
      urlSchemeTask.didFailWithError(URLError(.unsupportedURL))
      return
    }

    let relativePath = requestURL.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    let fileURL = rootURL.appendingPathComponent(relativePath).standardizedFileURL
    let allowedPrefix = rootURL.path.hasSuffix("/") ? rootURL.path : rootURL.path + "/"

    guard fileURL.path.hasPrefix(allowedPrefix) else {
      urlSchemeTask.didFailWithError(URLError(.noPermissionsToReadFile))
      return
    }

    do {
      let data = try Data(contentsOf: fileURL)
      let contentType = UTType(filenameExtension: fileURL.pathExtension)
      let response = URLResponse(
        url: requestURL,
        mimeType: contentType?.preferredMIMEType ?? "application/octet-stream",
        expectedContentLength: data.count,
        textEncodingName: contentType?.conforms(to: .text) == true ? "utf-8" : nil
      )
      urlSchemeTask.didReceive(response)
      urlSchemeTask.didReceive(data)
      urlSchemeTask.didFinish()
    } catch {
      urlSchemeTask.didFailWithError(error)
    }
  }

  func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}
}
