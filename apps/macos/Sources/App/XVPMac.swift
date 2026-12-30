import SwiftUI

public struct XVPMac: App {
  public init() {}

  @AppStorage("showMenuBarPlayer") private var showMenuBarPlayer = false

  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

  public var body: some Scene {
    // ``Windows`` makes the windows of films, because each has the shape of its picture.
    Settings { SettingsView() }
      .commands { PlayerCommands() }
    MenuBarExtra(
      String(localized: .macXvp), systemImage: "play.circle", isInserted: $showMenuBarPlayer
    ) {
      if let session = Windows.shared.front {
        Text(session.menuBarTitle)
        Button(String(localized: session.isPlaying ? .macPause : .macPlay)) {
          session.togglePlayback()
        }
        Button(String(localized: .macPlayPrevious)) { session.playPrevious() }
          .disabled(!session.queue.hasPrevious)
        Button(String(localized: .macPlayNext)) { session.playNext() }
          .disabled(!session.queue.hasNext)
        Divider()
        Button(String(localized: .macReturnToWindow)) { session.window?.bringToFront() }
      } else {
        Text(.macNoMediaOpen)
        Button(String(localized: .macOpenDialog)) { Task { await Windows.shared.pickFiles() } }
      }
    }
  }
}
