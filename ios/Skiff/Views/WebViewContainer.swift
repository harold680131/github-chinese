import UIKit
import SwiftUI
import WebKit

/// 把分頁的 WKWebView 放進 SwiftUI。切換分頁時換成另一個分頁的 WKWebView，網頁不會重新載入。
struct WebViewContainer: UIViewRepresentable {
    let tab: BrowserTab

    func makeUIView(context: Context) -> WebHostView {
        let view = WebHostView()
        view.host(tab.webView)
        return view
    }

    func updateUIView(_ uiView: WebHostView, context: Context) {
        uiView.host(tab.webView)
    }
}

final class WebHostView: UIView {
    func host(_ webView: WKWebView) {
        guard webView.superview !== self else { return }
        subviews.forEach { $0.removeFromSuperview() }
        webView.removeFromSuperview()
        webView.frame = bounds
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(webView)
    }
}
