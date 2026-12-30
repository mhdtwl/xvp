import SwiftUI

struct AboutView: View {
  private static let repository = URL(string: "https://github.com/xvpfoundation/xvp")!
  private let version = Self.version(in: Bundle.main.infoDictionary ?? [:])
  @Environment(\.accessibilityReduceMotion) private var still
  @State private var overIcon = false
  @State private var overVersion = false
  @State private var copied = false
  @FocusState private var focused: Bool

  static func version(in info: [String: Any]) -> String? {
    guard let version = info["CFBundleShortVersionString"] as? String, !version.isEmpty else {
      return nil
    }
    guard let build = info["CFBundleVersion"] as? String, !build.isEmpty else { return version }
    return "\(version) (\(build))"
  }

  static func copy(_ version: String, to board: NSPasteboard) -> Bool {
    board.clearContents()
    return board.setString(String(localized: .macXvp) + " " + version, forType: .string)
  }

  static func report(version: String?) -> URL {
    var url = repository.appending(path: "issues/new").appending(
      queryItems: [URLQueryItem(name: "template", value: "problem.yml")])
    if let version {
      let name = String(localized: .macXvp)
      url.append(queryItems: [URLQueryItem(name: "title", value: "[\(name) \(version) · macOS] ")])
    }
    return url
  }

  var body: some View {
    VStack(spacing: 0) {
      Image(nsImage: NSApp.applicationIconImage)
        .resizable().scaledToFit().frame(width: 108, height: 108)
        .scaleEffect(overIcon && !still ? 1.04 : 1)
        .animation(still ? nil : .smooth(duration: 0.22), value: overIcon)
        .onHover { overIcon = $0 }
        .accessibilityHidden(true)
      Text(.macXvp).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
      Text(.macAboutSummary).padding(.top, 4)
      if let version { versionButton(version).padding(.top, 5) }
      HStack(spacing: 10) {
        Link(destination: URL(string: "https://xvpfoundation.com/")!) {
          Label(String(localized: .macWebsite), systemImage: "globe")
        }
        Link(destination: Self.repository) {
          Label(
            String(localized: .macGithub), systemImage: "chevron.left.forwardslash.chevron.right")
        }
      }
      .buttonStyle(.bordered).controlSize(.large).padding(.top, 20)
      HStack(spacing: 18) {
        Link(
          String(localized: .macReleaseNotes),
          destination: Self.repository.appending(path: "releases"))
        Link(String(localized: .macReportAnIssue), destination: Self.report(version: version))
      }
      .padding(.top, 14)
      Divider().padding(.vertical, 18)
      Link(
        String(localized: .macContributorCredit),
        destination: Self.repository.appending(path: "graphs/contributors")
      )
      .font(.subheadline).foregroundStyle(.secondary)
    }
    .multilineTextAlignment(.center)
    .padding(.horizontal, 24).padding(.top, 30).padding(.bottom, 22)
    .frame(width: 380)
  }

  private func versionButton(_ version: String) -> some View {
    Button {
      copied = Self.copy(version, to: .general)
      if copied {
        AccessibilityNotification.Announcement(String(localized: .macVersionCopied)).post()
      }
    } label: {
      HStack(spacing: 5) {
        Text(.macVersion(version))
        Image(systemName: copied ? "checkmark" : "doc.on.doc")
          .frame(width: 14)
          .opacity(copied || focused || overVersion ? 1 : 0)
          .accessibilityHidden(true)
      }
      .padding(.leading, 19).padding(.vertical, 3).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .font(.subheadline)
    .foregroundStyle(copied || overVersion ? Color.brand : .secondary)
    .focused($focused)
    .onHover { overVersion = $0 }
    .help(Text(copied ? .macVersionCopied : .macCopyVersion))
    .accessibilityLabel(Text(.macCopyVersion))
    .accessibilityValue(Text(.macVersion(version)))
    .task(id: copied) {
      guard copied else { return }
      try? await Task.sleep(for: .seconds(1.6))
      if !Task.isCancelled { copied = false }
    }
  }
}
