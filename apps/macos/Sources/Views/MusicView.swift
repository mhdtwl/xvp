import SwiftUI

/// Shows the cover, for sound without a picture.
struct MusicView: View {
  let session: Session
  let panelWidth: CGFloat
  @Environment(\.titleBarHeight) private var titleBar

  var body: some View {
    let info = session.player.info
    let cover = session.queue.currentItem?.nowPlaying?.artwork
    ZStack {
      MusicBackground(cover: cover)
      ViewThatFits(in: .vertical) {
        VStack(spacing: 14) {
          Cover(image: cover).frame(minHeight: 100, idealHeight: 150)
          details(title: info.title ?? session.title, tags: info.tags)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        HStack(spacing: 14) {
          Cover(image: cover).frame(width: 54, height: 54)
          details(title: info.title ?? session.title, tags: info.tags, compact: true)
        }
      }
      .accessibilityElement(children: .combine)
      .help(
        [info.title ?? session.title, info.tags["artist"], info.tags["album"]].compactMap { $0 }
          .joined(separator: "\n")
      )
      .accessibilityHidden(session.panel != nil && panelWidth == 0)
      .padding(.horizontal, 28).padding(.top, titleBar + Layout.margin)
      .padding(.bottom, (session.controlsFrame?.height ?? 90) + 26)
      .padding(.trailing, panelWidth)
    }
  }

  private func details(title: String, tags: [String: String], compact: Bool = false) -> some View {
    VStack(alignment: compact ? .leading : .center, spacing: 3) {
      if compact {
        MusicTitle(text: title).font(.headline)
      } else {
        Text(title).font(.title2.weight(.semibold)).lineLimit(2)
      }
      if let artist = tags["artist"], !artist.isEmpty { Text(artist).lineLimit(1) }
      if let album = tags["album"], !album.isEmpty {
        Text(album).font(.callout).foregroundStyle(.secondary).lineLimit(1)
      }
    }.layoutPriority(1)
  }
}

/// Show the rest of a long title once. The pointer can ask to see it again.
struct MusicTitle: View {
  let text: String
  @Environment(\.accessibilityReduceMotion) private var still
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @Environment(\.appearsActive) private var active

  static func distance(text: CGFloat, available: CGFloat) -> CGFloat {
    available > 0 ? max(0, text - available) : 0
  }

  var body: some View {
    let title = Text(verbatim: text).lineLimit(1)
    Group {
      if still || voiceOver || !active || text.utf8.count > 4096 {
        title.truncationMode(.middle)
      } else {
        ViewThatFits(in: .horizontal) {
          title.fixedSize()
          MovingTitle(text: text).id(text)
        }
      }
    }
    .help(text)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(text)
  }
}

private struct MovingTitle: View {
  let text: String
  @State private var width: CGFloat = 0
  @State private var available: CGFloat = 0
  @State private var offset: CGFloat = 0
  @State private var replay = false

  private struct Pass: Equatable {
    let distance: CGFloat
    let replay: Bool
  }

  var body: some View {
    let distance = MusicTitle.distance(text: width, available: available)
    Text(verbatim: text).lineLimit(1).hidden()
      .onGeometryChange(for: CGFloat.self, of: \.size.width) { available = $0 }
      .overlay(alignment: .leading) {
        Text(verbatim: text).lineLimit(1).fixedSize()
          .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
          .offset(x: -offset)
      }
      .clipped()
      .contentShape(.rect)
      .onHover { if $0 && offset == 0 { replay.toggle() } }
      .task(id: Pass(distance: distance, replay: replay)) {
        offset = 0
        guard distance > 0 else { return }
        let seconds = max(1, distance / 30)
        do {
          try await Task.sleep(for: .seconds(1.5))
          withAnimation(.linear(duration: seconds)) { offset = distance }
          try await Task.sleep(for: .seconds(seconds + 1.5))
          withAnimation(.easeInOut(duration: 0.6)) { offset = 0 }
        } catch { return }
      }
  }
}

private struct Cover: View {
  let image: CGImage?

  var body: some View {
    ZStack {
      if let image {
        Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fit)
          .clipShape(.rect(cornerRadius: 12))
      } else {
        RoundedRectangle(cornerRadius: 12).fill(.quaternary)
          .aspectRatio(1, contentMode: .fit)
          .overlay {
            Image(systemName: "music.note").resizable().scaledToFit().foregroundStyle(.tint)
              .scaleEffect(0.25)
          }
      }
    }
    .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
    .frame(maxWidth: 420, maxHeight: 420)
    .accessibilityHidden(true)
  }
}

private struct MusicBackground: View {
  let cover: CGImage?
  @Environment(\.accessibilityReduceTransparency) private var solid
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    // An overlay takes no room. The cover is larger than the window, which would grow with it.
    Rectangle().fill(.windowBackground)
      .overlay {
        if !solid, contrast != .increased, let cover {
          Image(decorative: cover, scale: 1).resizable().scaledToFill()
            .blur(radius: 60, opaque: true)
            // Enough for white words over a white cover.
            .overlay(.black.opacity(0.6))
        }
      }
      .clipped()
  }
}

struct MiniPlayer: View {
  let session: Session

  var body: some View {
    HStack(spacing: 12) {
      Cover(image: session.queue.currentItem?.nowPlaying?.artwork).frame(width: 56, height: 56)
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 4) {
          if session.isPrivate { Image(systemName: "lock.fill").accessibilityHidden(true) }
          MusicTitle(text: session.menuBarTitle)
        }
        .font(.headline).help(session.menuBarTitle)
        HStack(spacing: 6) {
          let play = String(localized: session.isPlaying ? .macPause : .macPlay)
          let mute = String(localized: session.isSilent ? .macTurnSoundOn : .macMute)
          Button(
            play,
            systemImage: session.isPlaying ? "pause.fill" : "play.fill"
          ) { session.togglePlayback() }
          .help(session.preferences.keys.help(play, .play))
          Button(String(localized: .macNext), systemImage: "forward.end.fill") {
            session.playNext()
          }
          .disabled(!session.queue.hasNext)
          .help(KeyBindings.menuHelp(.macPlayTheNextOneInThePlaylist, "⌘→"))
          Button(mute, systemImage: session.volumeSymbol) { session.toggleMute(quietly: true) }
            .help(session.preferences.keys.help(mute, .mute))
          Spacer()
          Button(
            String(localized: .macReturnToWindow), systemImage: "arrow.up.left.and.arrow.down.right"
          ) {
            session.window?.toggleMiniPlayer()
          }.help(String(localized: .macReturnToWindow))
        }
        .buttonStyle(ControlButtonStyle())
      }
    }
    .padding(.horizontal, 14).padding(.top, 26)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(.windowBackground)
  }
}
