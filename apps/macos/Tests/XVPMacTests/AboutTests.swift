import AppKit
import Testing

@testable import MacUI

@Suite(.serialized) struct AboutTests {
  @Test func aboutOpensOnceAndClosesIndependently() throws {
    _ = NSApplication.shared
    let windows = Windows()
    let title = String(localized: .macAboutXvp)
    func panels() -> [NSWindow] { NSApp.windows.filter { $0.isVisible && $0.title == title } }
    defer { windows.close(.about) }
    for _ in 0..<3 {
      windows.show(.about)
      let window = try #require(panels().first)
      windows.show(.about)
      #expect(panels() == [window])
      #expect(!window.isRestorable && window.tabbingMode == .disallowed)
      #expect(!window.styleMask.contains(.resizable))
      #expect(window.frame.width <= 440 && window.frame.height <= 540)
      windows.close(.about)
      #expect(panels().isEmpty)
    }
  }

  @Test func versionAndProblemReportUseTheRunningBuild() throws {
    let build = "42 & 7"
    let version = try #require(
      AboutView.version(in: ["CFBundleShortVersionString": "1.2.3", "CFBundleVersion": build]))
    #expect(version == "1.2.3 (42 & 7)")
    #expect(AboutView.version(in: ["CFBundleShortVersionString": "1.2.3"]) == "1.2.3")
    #expect(AboutView.version(in: [:]) == nil)
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    #expect(AboutView.copy(version, to: pasteboard))
    #expect(pasteboard.string(forType: .string) == "XVP " + version)
    let report = AboutView.report(version: version)
    #expect(report.host == "github.com" && report.path == "/xvpfoundation/xvp/issues/new")
    let items = try #require(URLComponents(url: report, resolvingAgainstBaseURL: false)?.queryItems)
    #expect(items.map(\.name) == ["template", "title"])
    #expect(items.first?.value == "problem.yml")
    #expect(items.last?.value?.contains(version) == true)
  }
}
