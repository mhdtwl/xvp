import AppKit
import QuickLookThumbnailing
import Testing
import XVP

@testable import FinderMedia

@Suite(.serialized) struct FinderTests {
  /// Use the system service so missing registration cannot pass as a working thumbnail.
  @Test(.enabled(if: ProcessInfo.processInfo.environment["XVP_FINDER"] == "1"))
  func quickLookDeliversNewMatroskaThumbnails() async throws {
    let source = clip
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: folder) }
    try await withThrowingTaskGroup(of: Void.self) { batch in
      for index in 0..<24 {
        batch.addTask {
          let file = folder.appending(path: "\(index).mkv")
          try FileManager.default.copyItem(at: source, to: file)
          let points = [32, 64, 128, 256][index % 4]
          let scale = index / 4 % 2 + 1
          let request = QLThumbnailGenerator.Request(
            fileAt: file, size: CGSize(width: points, height: points), scale: CGFloat(scale),
            representationTypes: .thumbnail)
          let picture = try await QLThumbnailGenerator.shared.generateBestRepresentation(
            for: request)
          #expect(picture.type == .thumbnail)
          #expect(picture.cgImage.width == points * scale)
          #expect(picture.cgImage.height == points * scale * 9 / 16)
        }
      }
      try await batch.waitForAll()
    }
  }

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
