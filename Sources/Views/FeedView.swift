import PhotosUI
import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var library: MediaLibrary

    @State private var currentID: UUID?
    @State private var showLibrary = false
    @State private var showPhotos = false
    @State private var showFiles = false
    @State private var pickerSelections: [PhotosPickerItem] = []
    @AppStorage("flowfeed.muted") private var isMuted = false

    private var items: [MediaItem] { library.items }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if items.isEmpty {
                EmptyStage(showPhotos: $showPhotos, showFiles: $showFiles)
            } else {
                feed
                chrome
            }

            if library.isWorking {
                WorkingHUD(text: library.statusText)
            }
        }
        .photosPicker(
            isPresented: $showPhotos,
            selection: $pickerSelections,
            maxSelectionCount: 40,
            matching: .any(of: [.images, .videos]),
            photoLibrary: .shared()
        )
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
        .sheet(isPresented: $showLibrary) {
            LibraryView()
                .environmentObject(library)
        }
        .alert("导入出错", isPresented: Binding(
            get: { library.errorMessage != nil },
            set: { newValue in if !newValue { library.errorMessage = nil } }
        )) {
            Button("好") { library.errorMessage = nil }
        } message: {
            Text(library.errorMessage ?? "")
        }
        .onAppear { syncCurrent() }
        .onChange(of: items.count) { _ in syncCurrent() }
    }

    @ViewBuilder
    private var feed: some View {
        if #available(iOS 17.0, *) {
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(items) { item in
                        MediaPage(item: item, isActive: item.id == currentID, isMuted: isMuted)
                            .containerRelativeFrame(.vertical)
                            .id(item.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $currentID)
            .scrollIndicators(.hidden)
            .ignoresSafeArea()
        } else {
            TabView(selection: $currentID) {
                ForEach(items) { item in
                    MediaPage(item: item, isActive: item.id == currentID, isMuted: isMuted)
                        .tag(Optional(item.id))
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()
        }
    }

    private var chrome: some View {
        VStack(spacing: 0) {
            topBar
            Spacer(minLength: 0)
            bottomBar
        }
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("流影")
                    .font(.system(size: 17, weight: .semibold))
                Text("本地媒体 · \(items.count) 个")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .foregroundStyle(.white)

            Spacer(minLength: 0)

            Text(counterText)
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.9))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.14)))
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 30)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.55), Color.black.opacity(0.0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
        )
    }

    private var bottomBar: some View {
        HStack(spacing: 22) {
            toolButton("square.grid.2x2.fill", "媒体库") { showLibrary = true }
            toolButton("photo.on.rectangle.angled", "相册") { showPhotos = true }
            toolButton("folder.fill", "文件") { showFiles = true }
            toolButton(isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", isMuted ? "静音" : "声音") {
                isMuted.toggle()
            }
        }
        .padding(.bottom, 14)
        .padding(.top, 20)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.0), Color.black.opacity(0.6)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        )
    }

    private func toolButton(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
            }
            .foregroundStyle(.white)
            .frame(width: 58, height: 54)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.12))
            )
        }
        .buttonStyle(.plain)
    }

    private var counterText: String {
        guard let currentID,
              let index = items.firstIndex(where: { $0.id == currentID })
        else {
            return items.isEmpty ? "0 / 0" : "1 / \(items.count)"
        }
        return "\(index + 1) / \(items.count)"
    }

    private func syncCurrent() {
        if let currentID, items.contains(where: { $0.id == currentID }) {
            return
        }
        currentID = items.first?.id
    }
}
