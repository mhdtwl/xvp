import Foundation
import Observation
import XVP

struct NetworkHistory {
  struct Sample {
    let speed: Double?
    let bitrate: Double?
    let buffered: Double?
  }
  static let limit = 60
  private(set) var samples: [Sample] = []

  mutating func add(speed: Double?, bitrate: Int?, buffered: Double) {
    if samples.count == Self.limit { samples.removeFirst() }
    samples.append(
      Sample(
        speed: speed.flatMap { $0.isFinite && $0 > 0 ? $0 : nil },
        bitrate: bitrate.flatMap { $0 > 0 ? Double($0) : nil },
        buffered: buffered.isFinite && buffered >= 0 ? buffered : nil))
  }
}

/// One sample a second while the Inspector or the readout is visible.
@Observable final class PlaybackMonitor {
  private(set) var numbers: PlaybackStatistics?
  private(set) var history = NetworkHistory()
  @ObservationIgnored private var readers = 0
  @ObservationIgnored private var sampling: Task<Void, Never>?

  func show(_ session: Session) {
    readers += 1
    guard sampling == nil else { return }
    sampling = Task { [weak session, weak self] in
      var last: PlaybackQueue.Item.ID?
      while !Task.isCancelled {
        if let session, let self {
          let item = session.queue.currentItem?.id
          if item != last {
            history = NetworkHistory()
            last = item
          }
          let sample = await session.player.statistics()
          guard !Task.isCancelled else { return }
          if item == session.queue.currentItem?.id {
            numbers = sample
            if !session.isFile {
              history.add(
                speed: sample.networkSpeed, bitrate: session.player.currentVideoTrack?.bitrate,
                buffered: sample.bufferedAhead)
            }
          }
        } else {
          return
        }
        try? await Task.sleep(for: .seconds(1))
      }
    }
  }

  func hide() {
    readers -= 1
    guard readers == 0 else { return }
    sampling?.cancel()
    sampling = nil
    numbers = nil
    history = NetworkHistory()
  }
}
