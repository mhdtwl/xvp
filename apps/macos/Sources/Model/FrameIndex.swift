import AVFoundation

/// Sample cursors count pictures in presentation order, including a film with a changing rate.
actor FrameIndex {
  private let asset: AVURLAsset
  private let track: AVAssetTrack
  private let mapping: CMTimeMapping
  private let first: Int
  nonisolated let count: Int

  init?(_ url: URL) async throws {
    guard url.isFileURL else { return nil }
    let asset = AVURLAsset(url: url)
    let tracks = try await asset.loadTracks(withMediaType: .video)
    guard tracks.count == 1, let track = tracks.first else { return nil }
    let edits = try await track.load(.segments).filter { !$0.isEmpty }
    try Task.checkCancellation()
    // A cut or repeated part has no single offset into the track.
    guard edits.count == 1, let mapping = edits.first?.timeMapping,
      mapping.source.duration > .zero, mapping.target.duration > .zero,
      let start = Self.ordinal(at: mapping.source.start, in: track),
      let last = Self.ordinal(
        at: mapping.source.end - CMTime(value: 1, timescale: 1_000_000), in: track),
      last >= start
    else { return nil }
    self.asset = asset
    self.track = track
    self.mapping = mapping
    first = start
    count = last - start + 1
  }

  func number(at time: TimeInterval) -> Int? {
    guard !Task.isCancelled, time.isFinite else { return nil }
    if time <= mapping.target.start.seconds { return 0 }
    if time >= mapping.target.end.seconds { return count - 1 }
    let position = CMTime(seconds: time, preferredTimescale: 1_000_000_000)
    let source = CMTimeMapTimeFromRangeToRange(
      position, fromRange: mapping.target, toRange: mapping.source)
    // The player can round a sample timestamp to the preceding microsecond.
    guard let frame = Self.ordinal(at: source + CMTime(value: 1, timescale: 1_000_000), in: track)
    else { return nil }
    return min(count - 1, max(0, frame - first))
  }

  private static func ordinal(at time: CMTime, in track: AVAssetTrack) -> Int? {
    guard let cursor = track.makeSampleCursor(presentationTimeStamp: time) else { return nil }
    let limit = Int64(Int32.max)
    let moved = cursor.stepInPresentationOrder(byCount: -limit)
    return moved > -limit && moved <= 0 ? Int(-moved) : nil
  }
}
