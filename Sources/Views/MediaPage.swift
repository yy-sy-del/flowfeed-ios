import AVFoundation
import SwiftUI

struct MediaPage: View {
    let item: MediaItem
    let isActive: Bool
    let isMuted: Bool

    var body: some View {
        ZStack {
            Color.black

            switch item.kind {
            case .video:
                VideoPage(item: item, isActive: isActive, isMuted: isMuted)
            case .photo:
                PhotoPage(item: item)
            }

            caption
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    private var caption: some View {
        VStack {
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.displayTitle)
                        .font(.system(size: 14, weight: .medium))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.bottom, 104)
            .background(
                LinearGradient(
                    colors: [Color.black.opacity(0.0), Color.black.opacity(0.35)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            )
        }
        .allowsHitTesting(false)
    }

    private var subtitle: String {
        switch item.kind {
        case .video:
            return "视频" + (item.durationText.map { " · " + $0 } ?? "")
        case .photo:
            return "照片"
        }
    }
}

struct VideoPage: View {
    let item: MediaItem
    let isActive: Bool
    let isMuted: Bool

    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    @State private var cover: UIImage?
    @State private var userPaused = false
    @State private var showGlyph = false

    var body: some View {
        ZStack {
            Color.black

            if let cover {
                Image(uiImage: cover)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }

            if isActive, let player {
                PlayerSurface(player: player)
            }

            if showGlyph {
                Image(systemName: userPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .shadow(color: .black.opacity(0.4), radius: 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture { togglePlayback() }
        .onAppear { syncPlayback() }
        .onChange(of: isActive) { _ in syncPlayback() }
        .onChange(of: isMuted) { _ in player?.isMuted = isMuted }
        .task {
            cover = await ThumbnailStore.shared.thumbnail(for: item, maxPixel: 1200)
        }
    }

    private func syncPlayback() {
        guard isActive else {
            player?.pause()
            looper = nil
            player = nil
            userPaused = false
            showGlyph = false
            return
        }

        if player == nil {
            let queue = AVQueuePlayer()
            let template = AVPlayerItem(url: item.url)
            looper = AVPlayerLooper(player: queue, templateItem: template)
            player = queue
        }
        player?.isMuted = isMuted
        if !userPaused {
            player?.play()
        }
    }

    private func togglePlayback() {
        guard let player else { return }
        if userPaused {
            userPaused = false
            player.play()
            withAnimation(.easeOut(duration: 0.15)) { showGlyph = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                withAnimation(.easeIn(duration: 0.25)) { showGlyph = false }
            }
        } else {
            userPaused = true
            player.pause()
            withAnimation(.easeOut(duration: 0.15)) { showGlyph = true }
        }
    }
}

struct PlayerSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerLayerHost {
        let view = PlayerLayerHost()
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ uiView: PlayerLayerHost, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }
}

final class PlayerLayerHost: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    var playerLayer: AVPlayerLayer {
        guard let layer = layer as? AVPlayerLayer else { return AVPlayerLayer() }
        return layer
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
        playerLayer.videoGravity = .resizeAspectFill
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

struct PhotoPage: View {
    let item: MediaItem

    @State private var image: UIImage?
    @State private var scale: CGFloat = 1
    @State private var committedScale: CGFloat = 1

    var body: some View {
        ZStack {
            Color.black

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                scale = min(max(committedScale * value, 1.0), 4.0)
                            }
                            .onEnded { _ in
                                committedScale = scale
                            }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().tint(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .onTapGesture(count: 2) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                if scale > 1.02 {
                    scale = 1
                    committedScale = 1
                } else {
                    scale = 2
                    committedScale = 2
                }
            }
        }
        .task {
            image = await ThumbnailStore.shared.thumbnail(for: item, maxPixel: 2200)
        }
    }
}
