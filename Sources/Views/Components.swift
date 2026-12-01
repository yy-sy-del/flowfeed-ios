import SwiftUI

struct EmptyStage: View {
    @Binding var showPhotos: Bool
    @Binding var showFiles: Bool

    var body: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 92, height: 92)
                Image(systemName: "play.rectangle.on.rectangle")
                    .font(.system(size: 34, weight: .regular))
                    .foregroundStyle(.white.opacity(0.75))
            }

            VStack(spacing: 8) {
                Text("还没有内容")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
                Text("把照片和视频放进来，然后像刷短视频一样上下滑。")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.5))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }

            HStack(spacing: 12) {
                Button { showPhotos = true } label: {
                    Text("从相册导入")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: 132, height: 44)
                        .background(Capsule().fill(Color.white))
                }
                .buttonStyle(.plain)

                Button { showFiles = true } label: {
                    Text("从文件导入")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 132, height: 44)
                        .background(Capsule().fill(Color.white.opacity(0.14)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)

            Text("也可以打开「文件」App → 我的 iPhone → 流影，把视频直接拷进去，回来就自动出现了")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.32))
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.horizontal, 44)
                .padding(.top, 2)
        }
        .padding(.horizontal, 16)
    }
}

struct WorkingHUD: View {
    let text: String

    var body: some View {
        VStack(spacing: 12) {
            ProgressView().tint(.white)
            Text(text.isEmpty ? "处理中…" : text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .monospacedDigit()
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.78))
        )
    }
}

struct ThumbnailView: View {
    let item: MediaItem
    var maxPixel: CGFloat = 420

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.white.opacity(0.07)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: item.kind == .video ? "video.fill" : "photo.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.white.opacity(0.28))
            }
        }
        .clipped()
        .task(id: item.id) {
            image = await ThumbnailStore.shared.thumbnail(for: item, maxPixel: maxPixel)
        }
    }
}
