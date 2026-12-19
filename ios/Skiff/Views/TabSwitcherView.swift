import SwiftUI
import UIKit

/// 分頁總覽：一般與無痕分頁分開顯示，可切換、關閉、新增。
struct TabSwitcherView: View {
    @Environment(BrowserStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showPrivate = false
    @State private var confirmCloseAll = false

    private let columns = [GridItem(.adaptive(minimum: 150, maximum: 240), spacing: 16)]

    private var tabs: [BrowserTab] { showPrivate ? store.privateTabs : store.normalTabs }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(tabs) { tab in
                        TabCard(tab: tab, isSelected: tab.id == store.currentID) {
                            withAnimation(.snappy) { store.close(tab) }
                        }
                        .onTapGesture {
                            store.select(tab)
                            dismiss()
                        }
                    }
                }
                .padding(16)
            }
            .overlay {
                if tabs.isEmpty {
                    ContentUnavailableView(
                        showPrivate ? "沒有無痕分頁" : "沒有分頁",
                        systemImage: showPrivate ? "hand.raised" : "square.on.square",
                        description: Text(showPrivate ? "無痕分頁不會留下歷史記錄與 Cookie。" : "點「＋」開一個新分頁。"))
                }
            }
            .background(showPrivate ? Color(white: 0.08) : Color(.systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("分頁種類", selection: $showPrivate) {
                        Text("\(store.normalTabs.count) 個分頁").tag(false)
                        Text("無痕").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button("全部關閉", role: .destructive) { confirmCloseAll = true }
                        .disabled(tabs.isEmpty)
                    Spacer()
                    Button {
                        store.newTab(isPrivate: showPrivate)
                        dismiss()
                    } label: {
                        Image(systemName: "plus").font(.title3.weight(.semibold))
                    }
                    .accessibilityLabel(showPrivate ? "新增無痕分頁" : "新增分頁")
                    Spacer()
                    Button("完成") { finish() }.fontWeight(.semibold)
                }
            }
            .toolbarBackground(.visible, for: .bottomBar)
            .confirmationDialog("關閉全部 \(tabs.count) 個\(showPrivate ? "無痕" : "")分頁？",
                                isPresented: $confirmCloseAll, titleVisibility: .visible) {
                Button("全部關閉", role: .destructive) {
                    store.closeAll(isPrivate: showPrivate)
                    dismiss()
                }
            }
        }
        .modifier(PrivateColorScheme(isPrivate: showPrivate))
        .onAppear { showPrivate = store.current?.isPrivate ?? false }
    }

    private func finish() {
        if let current = store.current, current.isPrivate == showPrivate {
            dismiss()
        } else if let first = tabs.last {
            store.select(first)
            dismiss()
        } else if showPrivate {
            store.newTab(isPrivate: true)
            dismiss()
        } else {
            dismiss()
        }
    }
}

private struct TabCard: View {
    let tab: BrowserTab
    let isSelected: Bool
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                if let url = tab.displayURL {
                    SiteBadge(url: url, title: tab.title, size: 18)
                }
                Text(tab.displayTitle)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.bold))
                        .padding(6)
                        .background(.quaternary, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("關閉「\(tab.displayTitle)」")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            preview
                .frame(height: 190)
                .frame(maxWidth: .infinity)
                .clipped()
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 3)
        }
        .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    @ViewBuilder
    private var preview: some View {
        if let snapshot = tab.snapshot {
            Image(uiImage: snapshot)
                .resizable()
                .scaledToFill()
                .frame(maxHeight: .infinity, alignment: .top)
        } else {
            ZStack {
                Color(.tertiarySystemGroupedBackground)
                Image(systemName: tab.displayURL == nil ? "safari" : "globe")
                    .font(.largeTitle)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}
