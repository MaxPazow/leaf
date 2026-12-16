import AppKit
import SwiftUI

extension Notification.Name {
  static let leafOpenDocument = Notification.Name("Leaf.openDocument")
}

final class AppDelegate: NSObject, NSApplicationDelegate {
  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.regular)
    NSApp.activate(ignoringOtherApps: true)
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    true
  }
}

@main
struct LeafApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

  var body: some Scene {
    WindowGroup {
      LeafWebView()
        .frame(minWidth: 720, minHeight: 560)
    }
    .defaultSize(width: 1080, height: 780)
    .windowStyle(.titleBar)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("Open…") {
          NotificationCenter.default.post(name: .leafOpenDocument, object: nil)
        }
        .keyboardShortcut("o")
      }
    }
  }
}
