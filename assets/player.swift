// Plays a queue of audio files and registers with macOS "Now Playing", so
// AirPods taps, media keys and Control Center can pause/resume/skip.
// Usage: player <queue.json>   where queue.json = [{path, title, composer}]
import AppKit
import AVFoundation
import MediaPlayer

struct Track: Decodable {
  let path: String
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
    audio = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: queue[i].path))
    guard let audio else { return play(i + 1) }  // unreadable file: skip it
    audio.delegate = self
    audio.play()
    update()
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
