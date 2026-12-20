// Plays a queue of audio files and registers with macOS "Now Playing", so
// AirPods taps, media keys and Control Center can pause/resume/skip.
// Tracks missing from disk are downloaded from their url when reached.
// Usage: player <queue.json>   where queue.json = [{path, url, title, composer}]
import AppKit
import AVFoundation
import MediaPlayer

struct Track: Decodable {
  let path: String
  let url: String
  let title: String
  let composer: String
}

let queue = try! JSONDecoder().decode(
  [Track].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))

final class Player: NSObject, AVAudioPlayerDelegate {
  var index = 0
  var audio: AVAudioPlayer?

  func play(_ i: Int) {
    guard queue.indices.contains(i) else { exit(0) }
    index = i
    audio?.stop()
    guard FileManager.default.fileExists(atPath: queue[i].path) else {
      audio = nil
      // download it, then play it (or skip it if that failed), unless the user moved on meanwhile
      return fetch(i) { ok in if self.index == i { self.play(ok ? i : i + 1) } }
    }
    audio = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: queue[i].path))
    guard let audio else { return play(i + 1) }  // unreadable file: skip it
    audio.delegate = self
    audio.play()
    update()
    fetch(i + 1) { _ in }  // prefetch, so the next track starts without a gap
  }

  // Download queue[i] to its path unless it's already there; done(true) once the file exists.
  func fetch(_ i: Int, done: @escaping (Bool) -> Void) {
    guard queue.indices.contains(i), let url = URL(string: queue[i].url) else { return done(false) }
    let dest = URL(fileURLWithPath: queue[i].path)
    if FileManager.default.fileExists(atPath: dest.path) { return done(true) }
    URLSession.shared.downloadTask(with: url) { tmp, response, _ in
      if let tmp, (response as? HTTPURLResponse)?.statusCode == 200 {
        try? FileManager.default.moveItem(at: tmp, to: dest)  // fails harmlessly if a prefetch got there first
      }
      DispatchQueue.main.async { done(FileManager.default.fileExists(atPath: dest.path)) }
    }.resume()
  }

  func toggle() {
    guard let audio else { return }
    if audio.isPlaying { audio.pause() } else { audio.play() }
  }

  func update() {
    guard let audio else { return }
    let center = MPNowPlayingInfoCenter.default()
    center.nowPlayingInfo = [
      MPMediaItemPropertyTitle: queue[index].title,
      MPMediaItemPropertyArtist: queue[index].composer,
      MPMediaItemPropertyPlaybackDuration: audio.duration,
      MPNowPlayingInfoPropertyElapsedPlaybackTime: audio.currentTime,
      MPNowPlayingInfoPropertyPlaybackRate: audio.isPlaying ? 1.0 : 0.0,
    ]
    // macOS only routes remote commands to us while this is set
    center.playbackState = audio.isPlaying ? .playing : .paused
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    play(index + 1)
  }
}

let player = Player()
let commands = MPRemoteCommandCenter.shared()

func on(_ command: MPRemoteCommand, _ action: @escaping () -> Void) {
  command.addTarget { _ in
    action()
    player.update()
    return .success
  }
}

on(commands.playCommand) { player.audio?.play() }
on(commands.pauseCommand) { player.audio?.pause() }
on(commands.togglePlayPauseCommand) { player.toggle() }
on(commands.nextTrackCommand) { player.play(player.index + 1) }
on(commands.previousTrackCommand) {
  // like most players: restart the track unless we're near its start
  let restart = (player.audio?.currentTime ?? 0) > 3
  player.play(restart ? player.index : max(0, player.index - 1))
}

player.play(0)

// accessory app: gets Now Playing / media keys without a Dock icon
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.run()
