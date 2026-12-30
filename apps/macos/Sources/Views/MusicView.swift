import SwiftUI

/// Shows the cover, for sound without a picture.
struct MusicView: View {
  let session: Session
  @Environment(\.titleBarHeight) private var titleBar

  var body: some View {
    let info = session.player.info
    let cover = session.queue.currentItem?.nowPlaying?.artwork
    ZStack {
      MusicBackground(cover: cover)
      ViewThatFits(in: .vertical) {
        VStack(spacing: 14) {
          Cover(image: cover).frame(minHeight: 100)
          details(title: info.title ?? session.title, tags: info.tags)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        HStack(spacing: 14) {
          Cover(image: cover).frame(width: 54, height: 54)
          details(title: info.title ?? session.title, tags: info.tags, compact: true)
        }
      }
      .padding(.horizontal, 28).padding(.top, titleBar + Layout.margin)
      .padding(.bottom, (session.controlsFrame?.height ?? 90) + 26)
      .accessibilityElement(children: .combine)
    }
    .help(
      [info.title ?? session.title, info.tags["artist"], info.tags["album"]].compactMap { $0 }
        .joined(separator: "\n")
    )
    .overlay(alignment: .topTrailing) {
      if !session.isFullScreen && session.panel == nil {
        Button(String(localized: .macMiniPlayer), systemImage: "arrow.down.right.and.arrow.up.left")
        {
          session.window?.toggleMiniPlayer()
        }
        .labelStyle(.iconOnly).buttonBorderShape(.circle).help(String(localized: .macMiniPlayer))
        .padding(.top, titleBar + 4).padding(.trailing, Layout.margin)
      }
    }
  }

  private func details(title: String, tags: [String: String], compact: Bool = false) -> some View {
    VStack(alignment: compact ? .leading : .center, spacing: 3) {
      Text(title).font(compact ? .headline : .title2.weight(.semibold)).lineLimit(compact ? 1 : 2)
      if let artist = tags["artist"], !artist.isEmpty { Text(artist).lineLimit(1) }
      if let album = tags["album"], !album.isEmpty {
        Text(album).font(.callout).foregroundStyle(.secondary).lineLimit(1)
      }
    }.layoutPriority(1)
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
          Text(session.menuBarTitle).lineLimit(1)
        }
        .font(.headline).help(session.menuBarTitle)
        HStack(spacing: 6) {
          Button(
            String(localized: session.isPlaying ? .macPause : .macPlay),
            systemImage: session.isPlaying ? "pause.fill" : "play.fill"
          ) { session.togglePlayback() }
          Button(String(localized: .macNext), systemImage: "forward.end.fill") {
            session.playNext()
          }.disabled(!session.queue.hasNext)
          Button(
            String(localized: session.isSilent ? .macTurnSoundOn : .macMute),
            systemImage: session.volumeSymbol
          ) { session.toggleMute(quietly: true) }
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
