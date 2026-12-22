import SwiftUI
import LinkPresentation
import FoldCore

// 「把这张卡寄给一个人」 (docs/xmas-1.1.1.md): the ending's picture with this player's own ribbon, and with
// the web card's link, the sender's name in it if they gave one (optional). The system share sheet does the sending; the app itself sends nothing.

extension CardLink {
    /// `base`; DEBUG: `-cardBase <url>` tries the name field and the link before the address exists.
    static var address: URL? {
        #if DEBUG
        if let s = UserDefaults.standard.string(forKey: "cardBase"), let u = URL(string: s) { return u }
        #endif
        return base
    }
}

/// The picture that is sent: 1080 × 1440 px, the whole tree across the fold, one line, the book's name.
enum CardShareImage {
    static let size = CGSize(width: 360, height: 480)

    static func render(ribbon: [Cell]) -> UIImage? {
        let r = ImageRenderer(content: Picture(ribbon: ribbon)
            .environment(\.locale, L10n.locale)
            .environment(\.dynamicTypeSize, .large)     // a picture, not a screen: the same for everyone
            .typesettingLanguage(.init(identifier: L10n.lang)))
        r.scale = 3
        r.isOpaque = true
        return r.uiImage
    }

    private struct Picture: View {
        let ribbon: [Cell]
        let fonts = FontBook.shared
        var body: some View {
            VStack(spacing: 0) {
                HalfTreeView(ribbon: ribbon, progress: 1)
                    .frame(width: 328, height: 340)
                    .padding(.top, 24)
                Spacer(minLength: 0)
                Text(L10n.tight(L10n.t("xmas.ending"), size: 22))
                    .font(fonts.songti(.semibold, 22, relativeTo: .title2)).foregroundStyle(CardInk.text)
                    .lineLimit(1).minimumScaleFactor(0.7)
                if HalfTreeView.hasWish {
                    Text(L10n.t("xmas.wish")).font(fonts.songti(.regular, 14, relativeTo: .subheadline)).tracking(0.7).foregroundStyle(CardInk.text2)
                        .lineLimit(1).padding(.top, 8)
                }
                Spacer(minLength: 0)
                Text(verbatim: "折信 Letterfold")
                    .font(fonts.songti(.regular, 12, relativeTo: .caption)).foregroundStyle(CardInk.text2)
                    .padding(.bottom, 20)
            }
            .padding(.horizontal, 16)
            .frame(width: size.width, height: size.height)
            .background(CardInk.desk)
        }
    }
}

/// The ending's button. Without an address it goes straight to the share sheet; with one it first asks, optionally, for a name.
struct CardShareButton: View {
    let ribbon: [Cell]
    let fonts = FontBook.shared
    @State private var asking = false
    /// What goes to the share sheet once the name sheet is gone.
    @State private var link: URL?
    @State private var name = ""
    @State private var frame: CGRect = .zero
    var body: some View {
        Button {
            if CardLink.address == nil { share(url: nil) } else { asking = true }
        } label: {
            Text(L10n.t("xmas.app.send"))
                .font(fonts.songti(.bold, 19, relativeTo: .headline)).foregroundStyle(CardInk.buttonText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28).padding(.vertical, 12).frame(minHeight: 56)
                .background(RoundedRectangle(cornerRadius: 28).fill(CardInk.button))
                .contentShape(RoundedRectangle(cornerRadius: 28))
        }
        .buttonStyle(PressFade())
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
        .accessibilityIdentifier("card.send")
        .sheet(isPresented: $asking, onDismiss: { if let url = link { link = nil; share(url: url) } }) {
            NameSheet(name: $name) { go in
                link = go ? CardLink.url(from: name, base: CardLink.address) : nil
                asking = false
            }
        }
    }

    private func share(url: URL?) {
        // no picture: the link alone
        let items: [Any] = (CardShareImage.render(ribbon: ribbon).map { [CardPicture($0)] } ?? []) + (url.map { [$0] } ?? [])
        guard !items.isEmpty, var top = Self.top else { return }
        while let p = top.presentedViewController, !p.isBeingDismissed { top = p }
        guard !(top is UIActivityViewController) else { return }
        let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = top.view
        sheet.popoverPresentationController?.sourceRect = frame
        top.present(sheet, animated: true)
    }

    private static var top: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return (scene?.keyWindow ?? scene?.windows.first)?.rootViewController
    }
}

/// The picture as the share sheet sees it: the image, with the card's name and a thumbnail in the sheet's header.
private final class CardPicture: NSObject, UIActivityItemSource {
    let image: UIImage
    init(_ image: UIImage) { self.image = image }
    func activityViewControllerPlaceholderItem(_: UIActivityViewController) -> Any { image }
    func activityViewController(_: UIActivityViewController, itemForActivityType _: UIActivity.ActivityType?) -> Any? { image }
    func activityViewController(_: UIActivityViewController, subjectForActivityType _: UIActivity.ActivityType?) -> String { L10n.t("xmas.title") }
    func activityViewControllerLinkMetadata(_: UIActivityViewController) -> LPLinkMetadata? {
        let m = LPLinkMetadata()
        m.title = L10n.t("xmas.title")
        m.imageProvider = NSItemProvider(object: image)
        return m
    }
}

/// 「你的名字（可以不填）」: one optional line before the share sheet. `done(true)` sends, `done(false)` does not.
private struct NameSheet: View {
    @Binding var name: String
    let done: (Bool) -> Void
    let fonts = FontBook.shared
    @FocusState private var typing: Bool
    @State private var height = 240.0
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                TextField("", text: $name, prompt: Text(L10n.t("xmas.app.name")).foregroundStyle(CardInk.text2))
                    .font(.body).foregroundStyle(CardInk.text)
                    .textContentType(.nickname).submitLabel(.send).focused($typing)
                    .onSubmit { done(true) }
                    // the limit counts characters once they are committed: pinyin or kana still being typed is left alone
                    .onChange(of: name) { _, n in if n.count > CardLink.nameLimit * 3 { name = String(n.prefix(CardLink.nameLimit)) } }
                    .padding(.horizontal, 14).frame(minHeight: 52)
                    .background(RoundedRectangle(cornerRadius: 10).fill(CardInk.paper))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(CardInk.edge, lineWidth: 1))
                    .accessibilityLabel(L10n.t("xmas.app.name"))
                    .accessibilityIdentifier("card.name")
                Text(L10n.t("xmas.app.nameNote")).font(.footnote).foregroundStyle(CardInk.text2)
                HStack(spacing: 12) {
                    Button { done(false) } label: { Text(L10n.t("xmas.app.cancel")).font(.body).foregroundStyle(CardInk.text).frame(maxWidth: .infinity, minHeight: 50) }
                        .accessibilityIdentifier("card.cancel")
                    Button { done(true) } label: {
                        Text(L10n.t("xmas.app.go")).font(fonts.songti(.bold, 18, relativeTo: .headline)).foregroundStyle(CardInk.buttonText)
                            .frame(maxWidth: .infinity, minHeight: 50).background(Capsule().fill(CardInk.button))
                    }
                    .accessibilityIdentifier("card.go")
                }
                .buttonStyle(PressFade())
            }
            .padding(20).padding(.top, 8)
            .onGeometryChange(for: Double.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(CardInk.desk.ignoresSafeArea())
        .presentationDetents([.height(height)])
        .presentationBackground(CardInk.desk)
        .preferredColorScheme(.dark)
        .environment(\.locale, L10n.locale)
        .onAppear { typing = true }
    }
}
