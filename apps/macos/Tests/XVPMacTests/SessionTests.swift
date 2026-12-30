import Foundation
import Network
import Testing

@testable import MacUI

struct SessionTests {
  @Test func theReadoutAloneDoesNotRecordNetworkGraphs() async throws {
    let clip = URL(filePath: #filePath).appending(path: "../../../../../testdata/Clip.mp4")
    let server = try await Server(try Data(contentsOf: clip.standardizedFileURL))
    let url = try #require(URL(string: "http://127.0.0.1:\(server.port)/a.mp4"))
    let session = Session(isPrivate: true)
    defer { session.close() }
    session.player.isMuted = true
    session.open([url])
    for _ in 0..<120 where !session.isPlaying {
      try await Task.sleep(for: .milliseconds(50))
    }
    try #require(session.url == url && session.isPlaying)
    session.player.pause()
    let monitor = session.monitor
    monitor.show(session)
    defer { monitor.hide() }
    for _ in 0..<100 where monitor.numbers == nil {
      try await Task.sleep(for: .milliseconds(20))
    }
    try #require(monitor.numbers != nil)
    #expect(monitor.history.samples.isEmpty)

    for _ in 0..<20 {
      monitor.show(session, graphs: true)
      monitor.hide(graphs: true)
    }
    monitor.show(session, graphs: true)
    for _ in 0..<120 where monitor.history.samples.isEmpty {
      try await Task.sleep(for: .milliseconds(20))
    }
    #expect(!monitor.history.samples.isEmpty)
    monitor.hide(graphs: true)
    #expect(monitor.history.samples.isEmpty)
    #expect(monitor.numbers != nil)
    try await Task.sleep(for: .milliseconds(1200))
    #expect(monitor.history.samples.isEmpty)
  }

  /// Gives the same film for every address. One from a file would be in the list of the last
  /// documents of this Mac.
  private final class Server {
    private let listener: NWListener
    let port: UInt16

    init(_ film: Data) async throws {
      let listener = try NWListener(using: .tcp)
      let head = "HTTP/1.1 200 OK\r\nContent-Type: video/mp4\r\nContent-Length: \(film.count)\r\n"
      let answer = Data("\(head)Connection: close\r\n\r\n".utf8) + film
      listener.newConnectionHandler = { connection in
        connection.start(queue: .global())
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { _, _, _, _ in
          connection.send(content: answer, isComplete: true, completion: .contentProcessed { _ in })
        }
      }
      let states = AsyncStream<NWListener.State> { states in
        listener.stateUpdateHandler = { states.yield($0) }
      }
      listener.start(queue: .global())
      for await state in states where state != .setup { break }
      self.listener = listener
      port = try #require(listener.port).rawValue
    }

    isolated deinit { listener.cancel() }
  }

  /// The status does not change between them, and the session has to notice all the same.
  @Test func eachFilmOfAPlaylistIsRememberedWithoutAGapBetweenThem() async throws {
    let clip = URL(filePath: #filePath).appending(path: "../../../../../testdata/Clip.mp4")
    let server = try await Server(try Data(contentsOf: clip.standardizedFileURL))
    let folder = URL.temporaryDirectory.appending(path: "session-\(UUID())")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let name = "session-\(UUID())"
    defer {
      try? FileManager.default.removeItem(at: folder)
      UserDefaults().removePersistentDomain(forName: name)
    }
    let history = History(file: folder.appending(path: "history.json"))
    let store = try #require(UserDefaults(suiteName: name))
    let session = Session(preferences: Preferences(store: store), history: history)
    defer { session.close() }
    session.player.isMuted = true
    let films = try ["a", "b"].map {
      try #require(URL(string: "http://127.0.0.1:\(server.port)/\($0).mp4"))
    }
    session.open(films)
    let deadline = ContinuousClock.now + .seconds(20)
    while history.entries.count < 2, ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(20))
    }
    #expect(history.entries.map(\.url) == films.reversed())
    #expect(session.queue.currentIndex == 1 && session.player.status == .playing)
  }
}
