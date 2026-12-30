import AppKit
import Testing
import XVP

@testable import FinderMedia

@Suite(.serialized) struct FinderTests {
  @Test func movingOnCancelsOutstandingWork() async throws {
    _ = NSApplication.shared
    let preview = FinderMovie()
    defer { preview.close() }
    let file = clip
    for _ in 0..<20 {
      let open = Task { try await preview.open(file) }
      let still = Task { try await FinderMovie.thumbnail(file, pixels: 120) }
      open.cancel()
      still.cancel()
      await #expect(throws: CancellationError.self) { try await open.value }
      await #expect(throws: CancellationError.self) { try await still.value }
      #expect(preview.player.pictureSize == nil)
    }
    try await preview.open(file)
    #expect(preview.player.pictureSize != nil)
  }

  private var clip: URL {
    URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appending(path: "../../../../testdata/Tracks.mkv").standardizedFileURL
  }

  @Test func thumbnailFitsTheFinderRequest() async throws {
    for size in [32, 96, 512] {
      let image = try await FinderMovie.thumbnail(clip, pixels: size)
      #expect(max(image.width, image.height) <= size)
      let frame = FinderMovie.fit(image, in: CGSize(width: 128, height: 72))
      #expect(frame.width <= 128 && frame.height <= 72)
      #expect(abs(frame.width / frame.height - Double(image.width) / Double(image.height)) < 0.001)
    }
  }

  @Test func movingThroughFilesStopsThePreviousPreview() async throws {
    _ = NSApplication.shared
    let preview = FinderMovie()
    defer { preview.close() }
    for _ in 0..<12 {
      try await preview.open(clip)
      #expect(preview.player.pictureSize != nil)
      preview.close()
      #expect(!preview.player.isPlaying)
    }
    let invalid = URL.temporaryDirectory.appending(path: UUID().uuidString + ".mkv")
    try Data([0, 1, 2]).write(to: invalid)
    defer { try? FileManager.default.removeItem(at: invalid) }
    await #expect(throws: (any Error).self) { try await preview.open(invalid) }
    await #expect(throws: (any Error).self) {
      try await FinderMovie.thumbnail(invalid, pixels: 120)
    }
    let remote = try #require(URL(string: "https://example.org/a.mkv"))
    await #expect(throws: (any Error).self) { try await preview.open(remote) }
  }
}
