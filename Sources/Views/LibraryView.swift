import PhotosUI
import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var library: MediaLibrary
    @Environment(\.dismiss) private var dismiss

    @State private var pickerSelections: [PhotosPickerItem] = []
    @State private var showFiles = false

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 3)]

    private var videoCount: Int { library.items.filter { $0.kind == .video }.count }
    private var photoCount: Int { library.items.filter { $0.kind == .photo }.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 3) {
                    ForEach(library.items) { item in
                        cell(item)
                            .contextMenu {
                                Button(role: .destructive) {
                                    library.delete(item)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                    }
                }
                .padding(3)
            }
            .scrollIndicators(.hidden)
            .background(Color.black.ignoresSafeArea())
            .overlay {
                if library.items.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "square.stack.3d.up.slash")
                            .font(.system(size: 34))
                            .foregroundStyle(.white.opacity(0.28))
                        Text("媒体库是空的")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                        Text("点右上角 ＋ 从相册或文件导入")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                }
            }
            .navigationTitle("媒体库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("完成") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    PhotosPicker(
                        selection: $pickerSelections,
                        maxSelectionCount: 40,
                        matching: .any(of: [.images, .videos]),
                        photoLibrary: .shared()
                    ) {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showFiles = true } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 14) {
                    Label("\(videoCount) 个视频", systemImage: "video.fill")
                    Label("\(photoCount) 张照片", systemImage: "photo.fill")
                    Spacer(minLength: 0)
                    Text("长按可删除").foregroundStyle(.white.opacity(0.35))
                }
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.6))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.black.opacity(0.9))
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: pickerSelections) { selection in
            guard !selection.isEmpty else { return }
            let batch = selection
            pickerSelections = []
            Task { await library.importPhotos(batch) }
        }
        .fileImporter(
            isPresented: $showFiles,
            allowedContentTypes: [.movie, .image],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                library.importFiles(urls)
            case .failure(let error):
                library.errorMessage = error.localizedDescription
            }
        }
    }

    private func cell(_ item: MediaItem) -> some View {
        ZStack(alignment: .bottomTrailing) {
            ThumbnailView(item: item)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let duration = item.durationText {
                Text(duration)
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Color.black.opacity(0.62))
                    )
                    .padding(5)
            }
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}
