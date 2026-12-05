import Foundation
import AVFoundation
import MediaPlayer
import Combine

@MainActor
final class PlayerManager: ObservableObject {
    static let shared = PlayerManager()

    @Published var currentMedia: NowPlayingMedia?
    @Published var isPlaying: Bool = false
    @Published var isBuffering: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var playbackRate: Float = 1.0
    @Published var isFullPlayerPresented: Bool = false
    @Published var errorMessage: String?

    let player = AVPlayer()
    private var timeObserver: Any?
    private var statusObserver: NSKeyValueObservation?
    private var rateObserver: NSKeyValueObservation?

    private init() {
        configureAudioSession()
        configureRemoteCommands()
        observePlayer()
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            print("[AudioSession] Error: \(error.localizedDescription)")
        }
    }

    private func observePlayer() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self else { return }
            Task { @MainActor in
                let seconds = time.seconds
                if seconds.isFinite && seconds >= 0 {
                    self.currentTime = seconds
                }
                if let itemDuration = self.player.currentItem?.duration.seconds,
                   itemDuration.isFinite && itemDuration > 0 {
                    self.duration = itemDuration
                }
                self.updateNowPlayingInfo()
            }
        }

        rateObserver = player.observe(\.rate, options: [.new]) { [weak self] player, _ in
            Task { @MainActor in
                self?.isPlaying = player.rate > 0.01
            }
        }
    }

    func play(media: NowPlayingMedia) {
        HapticManager.shared.trigger(.medium)
        errorMessage = nil
        isBuffering = true
        currentMedia = media
        currentTime = 0
        duration = 0

        let item = AVPlayerItem(url: media.streamURL)
        statusObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            Task { @MainActor in
                guard let self else { return }
                switch item.status {
                case .readyToPlay:
                    self.isBuffering = false
                    HapticManager.shared.trigger(.success)
                    self.updateNowPlayingInfo()
                case .failed:
                    self.isBuffering = false
                    self.errorMessage = item.error?.localizedDescription ?? "媒体加载失败"
                    HapticManager.shared.trigger(.error)
                default:
                    break
                }
            }
        }

        player.replaceCurrentItem(with: item)
        player.play()
        player.rate = playbackRate

        if media.isVideo {
            isFullPlayerPresented = true
        }
        updateNowPlayingInfo()
    }

    func togglePlayPause() {
        HapticManager.shared.trigger(.medium)
        if isPlaying {
            player.pause()
        } else {
            player.play()
            player.rate = playbackRate
        }
        updateNowPlayingInfo()
    }

    func seek(to seconds: Double) {
        let cm = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        player.seek(to: cm)
        currentTime = seconds
        updateNowPlayingInfo()
    }

    func skip(by delta: Double) {
        HapticManager.shared.trigger(.light)
        let target = max(0, min(currentTime + delta, duration > 0 ? duration : currentTime + delta))
        seek(to: target)
    }

    func setRate(_ rate: Float) {
        HapticManager.shared.trigger(.selection)
        playbackRate = rate
        if isPlaying {
            player.rate = rate
        }
    }

    func stop() {
        HapticManager.shared.trigger(.light)
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentMedia = nil
        isPlaying = false
        isFullPlayerPresented = false
    }

    // MARK: - Lock Screen Now Playing & Remote Commands

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.pause() }
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [15]
        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skip(by: 15) }
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skip(by: -15) }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let media = currentMedia else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: media.title,
            MPMediaItemPropertyArtist: media.subtitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? playbackRate : 0.0
        ]
        if duration > 0 && !media.isLive {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
