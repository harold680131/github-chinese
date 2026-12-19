import Combine
import SwiftUI
import UIKit

/// 底部的網址列：平常顯示網域，點一下可以編輯完整網址或輸入搜尋字詞。
struct AddressBar: View {
    let tab: BrowserTab
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    var onSubmit: (String) -> Void

    private var isEditing: Bool { focused.wrappedValue }

    private var displayHost: String {
        guard let host = tab.displayURL?.host() else { return "" }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    var body: some View {
        HStack(spacing: 6) {
            leadingIcon
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 18)

            ZStack {
                TextField("搜尋或輸入網址", text: $text)
                    .focused(focused)
                    .keyboardType(.webSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { onSubmit(text) }
                    .opacity(isEditing ? 1 : 0)

                if !isEditing {
                    Text(displayHost.isEmpty ? "搜尋或輸入網址" : displayHost)
                        .lineLimit(1)
                        .foregroundStyle(displayHost.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                        .onTapGesture { beginEditing() }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint("編輯網址")
                }
            }

            trailingButton
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(alignment: .bottom) { progressBar }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { note in
            // 開始編輯時全選網址，直接打字就能取代。
            guard let field = note.object as? UITextField else { return }
            DispatchQueue.main.async {
                if let current = field.text, !current.isEmpty, current == tab.displayURL?.absoluteString {
                    field.selectAll(nil)
                }
            }
        }
    }

    @ViewBuilder
    private var leadingIcon: some View {
        if isEditing {
            Image(systemName: "magnifyingglass")
        } else if tab.isPrivate {
            Image(systemName: "hand.raised.fill")
        } else if tab.url == nil {
            Image(systemName: "magnifyingglass")
        } else if tab.isSecure {
            Image(systemName: "lock.fill").accessibilityLabel("安全連線")
        } else {
            Image(systemName: "exclamationmark.triangle.fill").accessibilityLabel("不安全的連線")
        }
    }

    @ViewBuilder
    private var trailingButton: some View {
        if isEditing {
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .accessibilityLabel("清除")
            }
        } else if tab.url != nil {
            Button {
                if tab.isLoading { tab.webView.stopLoading() } else { tab.webView.reload() }
            } label: {
                Image(systemName: tab.isLoading ? "xmark" : "arrow.clockwise")
                    .font(.footnote.weight(.semibold))
            }
            .accessibilityLabel(tab.isLoading ? "停止載入" : "重新載入")
        }
    }

    @ViewBuilder
    private var progressBar: some View {
        if tab.isLoading && !isEditing {
            GeometryReader { proxy in
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(width: proxy.size.width * max(tab.estimatedProgress, 0.05), height: 2)
                    .animation(.easeOut(duration: 0.2), value: tab.estimatedProgress)
            }
            .frame(height: 2)
        }
    }

    private func beginEditing() {
        text = tab.displayURL?.absoluteString ?? ""
        focused.wrappedValue = true
    }
}
