//
//  SkippedTitlesView.swift
//  Aidoku
//

import AidokuRunner
import SwiftUI

struct SkippedTitlesSettingView: View {
    @State private var count: Int?

    var body: some View {
        NavigationLink(destination: SkippedTitlesView()) {
            HStack {
                Text(NSLocalizedString("SKIPPED_TITLES"))
                    .lineLimit(1)
                Spacer()
                if let count, count > 0 {
                    Text(String(count))
                        .foregroundStyle(Color.secondaryLabel)
                }
            }
        }
        .task {
            await loadCount()
        }
        .onReceive(NotificationCenter.default.publisher(for: .updateLibrary)) { _ in
            Task {
                await loadCount()
            }
        }
    }

    private func loadCount() async {
        count = await CoreDataManager.shared.container.performBackgroundTask { context in
            CoreDataManager.shared.getSkippedUpdateManga(context: context).count
        }
    }
}

struct SkippedTitlesView: View {
    @EnvironmentObject private var path: NavigationCoordinator

    @State private var manga: [MangaInfo] = []
    @State private var isLoading = true
    @State private var editMode = EditMode.inactive
    @State private var showResumeAllConfirmation = false

    var body: some View {
        List {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .listRowBackground(Color.clear)
            } else if manga.isEmpty {
                UnavailableView(
                    NSLocalizedString("NO_SKIPPED_TITLES"),
                    systemImage: "eye.slash"
                )
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            } else {
                Section {
                    ForEach(manga, id: \.id) { item in
                        if editMode == .inactive {
                            NavigationLink(destination: MangaView(manga: item.toManga().toNew(), path: path)) {
                                SkippedTitleRow(manga: item)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    resume([item.id])
                                } label: {
                                    Label(NSLocalizedString("RESUME_UPDATES"), systemImage: "arrow.clockwise")
                                }
                            }
                        } else {
                            SkippedTitleRow(manga: item)
                        }
                    }
                    .onDelete { offsets in
                        resume(offsets.map { manga[$0].id })
                    }
                } footer: {
                    Text(NSLocalizedString("SKIPPED_TITLES_FOOTER"))
                }
            }
        }
        .navigationTitle(NSLocalizedString("SKIPPED_TITLES"))
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.editMode, $editMode)
        .onChange(of: editMode) { mode in
            if mode == .inactive {
                Task {
                    await load()
                }
            }
        }
        .alert(NSLocalizedString("RESUME_ALL_UPDATES"), isPresented: $showResumeAllConfirmation) {
            Button(NSLocalizedString("CANCEL"), role: .cancel) {}
            Button(NSLocalizedString("RESUME_UPDATES")) {
                resume(manga.map(\.id))
            }
        } message: {
            Text(NSLocalizedString("RESUME_ALL_UPDATES_CONFIRM"))
        }
        .task {
            await load()
        }
        .onReceive(NotificationCenter.default.publisher(for: .updateLibrary)) { _ in
            Task {
                await load()
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if editMode == .active {
                    DoneButton {
                        withAnimation {
                            editMode = .inactive
                        }
                    }
                } else if !manga.isEmpty {
                    Menu {
                        Button {
                            withAnimation {
                                editMode = .active
                            }
                        } label: {
                            Label(NSLocalizedString("SELECT"), systemImage: "checkmark.circle")
                        }
                        Button {
                            showResumeAllConfirmation = true
                        } label: {
                            Label(NSLocalizedString("RESUME_ALL_UPDATES"), systemImage: "arrow.clockwise")
                        }
                    } label: {
                        MoreIcon()
                    }
                }
            }
        }
    }

    private func load() async {
        manga = await CoreDataManager.shared.container.performBackgroundTask { context in
            CoreDataManager.shared.getSkippedUpdateManga(context: context)
        }
        isLoading = false
    }

    private func resume(_ ids: [MangaIdentifier]) {
        guard !ids.isEmpty else { return }
        let idSet = Set(ids)
        withAnimation {
            manga.removeAll { idSet.contains($0.id) }
        }
        Task {
            let saved = await CoreDataManager.shared.setNeverUpdate(mangaIds: ids, neverUpdate: false)
            if saved {
                NotificationCenter.default.post(name: .updateLibrary, object: nil)
            } else {
                await load()
            }
        }
    }
}

private struct SkippedTitleRow: View {
    let manga: MangaInfo

    var body: some View {
        HStack(spacing: 12) {
            MangaCoverView(
                source: SourceManager.shared.store.source(for: manga.id.sourceKey),
                coverImage: manga.coverUrl?.absoluteString ?? "",
                width: 56,
                height: 56 * 3 / 2
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(manga.title ?? NSLocalizedString("UNTITLED"))
                    .lineLimit(2)

                if let author = manga.author, !author.isEmpty {
                    Text(author)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()
        }
        .contentShape(Rectangle())
    }
}
