import SwiftUI
import UIKit
import CoreText

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255, opacity: alpha)
    }
}

/// Colour tokens, design-spec §1: the book's own values, read through `Tok`. These never change.
/// One accent family (vermilion); full cinnabar is reserved for the finale.
enum Day {
    static let paperNew = Color(hex: 0xF7F4EE)
    static let paperBack = Color(hex: 0xF1ECE3)       // the back of the sheet (frame v2-4)
    static let ink900 = Color(hex: 0x1F1B17)
    static let ink700 = Color(hex: 0x4A433B)
    static let ink600 = Color(hex: 0x5E564C)
    static let figure = Color(hex: 0x221C17)
    static let thread = Color(hex: 0xC0473A)
    static let threadAged = Color(hex: 0xB23A2E)
    static let shade = Color(hex: 0x6E604E)          // a stone's shadow on the backlit page, 5.05:1 (design-ch3 §5)
    static let lamp = Color(hex: 0xFFD08A)           // the lamp's glow through the top page: decoration only
    static let lockEdge = Color(hex: 0xC98A2B)       // a gap's outline lighting up when the shadows lock
    static let rimLight = Color(hex: 0xFBF6EA)       // the figure's backlit rim on a shadow
    static let threadDark = Color(hex: 0x93362C)
    static let sealMuted = Color(hex: 0xB9493B)
    static let hcLine = Color(hex: 0x8E2419)
    static let cinnabar = Color(hex: 0xC8322B)       // 「成」 only: the one full-cinnabar mark in the game (spec §0.7)
    static let hcGround = Color(hex: 0xEDEDED)
    static let table = Color(hex: 0xEAE5DC)
    // the closed stack (design-review-3 §closed): solid edge = bottom page, fine dashed edge = top page; ≥ 3:1 on paperBack
    static let edgeLower = Color(hex: 0x7D7163)       // 4.04:1
    static let edgeUpper = Color(hex: 0x5F6873)       // 4.81:1
    static let tileMirror = Color(hex: 0xF1ECE3).mix(with: Color(hex: 0x8C96A0), by: 0.12)
    // vol. 2 「翻页」 (design-v2c1 §2): letter paper, its printed grid, the glue
    static let paperLetter = Color(hex: 0xF6F3EC)
    /// rule.letter: the printed grid, 16 % (decoration, ~1.4:1; off in high contrast)
    static let ruleLetter = Color(hex: 0x545C76)
    /// glue: the amber wet smear, drawn at 62 % (decoration); the information is the drop's line (`glueLine`, 5.3:1)
    static let glue = Color(hex: 0xE8B848)
    static let glueLine = Color(hex: 0x8A5A14)
    // design-skins §1.2 / design-review-skins §2 — the pressed slot and the stone that sits in it
    static let tileEdge     = Color(hex: 0x857868)   // 1 pt all round, ≥ 3.28:1 on every paper
    static let stoneTop     = Color(hex: 0x8E816F)   // gradient top (was 0x9A8D7B)
    static let stoneBottom  = Color(hex: 0x7D7163)   // = edgeLower
    static let stoneOutline = Color(hex: 0x5A4A36)   // drawn at 0.70
    static let doorFrame    = Color(hex: 0x3A3835)
    static let dressInk     = Color(hex: 0xAE9D7C)   // margin marks only, ≤ 2.5:1 by design
    // skin.line = ink700, lamp = lamp (both exist). No dressFaint, no dressHC, no 0xF0A23C.
}

/// The Christmas card's palette (docs/xmas-1.1.1.md; the final table is the web card's): cyanotype blue paper, white snow, one
/// warm lamp, two paper figures in a cream cut edge, the red thread between two light edges. Contrast on the paper: text 9.3,
/// snow 9.7, a square's edge 3.9, the figures' and the thread's light edge 9.3 / 9.4; on snow: the figures 14.9, the thread 4.7,
/// a stone 14.7. A stone on the paper is told by its cap of snow (its own edge is 2.7).
enum Night {
    static let paper = Color(hex: 0x1B4079)
    static let table = Color(hex: 0x0B1B38)
    static let tile = Color(hex: 0x4A78B8)
    static let edge = Color(hex: 0x7DA3D6)
    static let ink = Color(hex: 0xEEF4FF)
    static let ink700 = Color(hex: 0xB3C6E4)
    static let snow = Color(hex: 0xF6F9FF)
    static let snowMid = Color(hex: 0xF3F7FF)
    static let snowLow = Color(hex: 0xCFDFF4)
    static let snowShade = Color(hex: 0x14315F, alpha: 0.30)
    static let bankLow = Color(hex: 0xB9CFEC)
    static let stone = Color(hex: 0x0E2445)
    static let stoneEdge = Color(hex: 0x5F86BB)
    static let figure = Color(hex: 0x14233D)
    static let her = Color(hex: 0x5A3A4D)
    static let cream = Color(hex: 0xFFF3DC)
    static let lamp = Color(hex: 0xFFC766)
    static let lampLine = Color(hex: 0xFFF0CF)
    static let thread = Color(hex: 0xC0473A)
    static let threadEdge = Color(hex: 0xFFF3EA, alpha: 0.85)
    static let dot = Color(hex: 0x5C84BD)
    static let dotOnSnow = Color(hex: 0xA9C2E4)
    static let bubble = Color(hex: 0x061126)
    static let panel = Color(hex: 0x16305A)
    // high contrast: darker paper, white edges
    static let hcPaper = Color(hex: 0x0C2A58)
    static let hcTile = Color(hex: 0x3A6CB4)
    static let hcGround = Color(hex: 0x071630)
    static let hcLine = Color(hex: 0xFF8F7D)
    static let hcMuted = Color(hex: 0xE6EEFC)
}

/// Which palette `Tok` answers with. Only `Router` turns the night on and off, under an opaque sheet, so a screen of the
/// book is never drawn with it.
enum Palette {
    static var night = false
}

/// The tokens the views read: the book's (`Day`) everywhere, the card's (`Night`) while the card is open.
enum Tok {
    private static func at(_ day: Color, _ night: @autoclosure () -> Color, hc: Color? = nil) -> Color {
        guard Palette.night else { return day }
        if let hc, AppSettings.shared.contrastHigh { return hc }
        return night()
    }
    static var paperNew: Color { at(Day.paperNew, Night.paper, hc: Night.hcPaper) }
    static var paperBack: Color { at(Day.paperBack, Night.paper) }
    static var ink900: Color { at(Day.ink900, Night.ink, hc: .white) }
    static var ink700: Color { at(Day.ink700, Night.ink700, hc: .white) }
    static var ink600: Color { at(Day.ink600, Night.ink700, hc: .white) }
    static var figure: Color { at(Day.figure, Night.figure, hc: .white) }
    static var thread: Color { at(Day.thread, Night.thread) }
    static var threadAged: Color { at(Day.threadAged, Night.thread) }
    static var shade: Color { at(Day.shade, Color(hex: 0x0A1730)) }
    static var lamp: Color { at(Day.lamp, Night.lamp) }
    static var lockEdge: Color { at(Day.lockEdge, Night.lamp) }
    static var rimLight: Color { at(Day.rimLight, Night.ink) }
    static var threadDark: Color { at(Day.threadDark, Night.thread) }
    static var sealMuted: Color { at(Day.sealMuted, Night.thread) }
    static var hcLine: Color { at(Day.hcLine, Night.hcLine) }
    static var cinnabar: Color { at(Day.cinnabar, Night.thread) }
    static var hcGround: Color { at(Day.hcGround, Night.hcGround) }
    static var table: Color { at(Day.table, Night.table) }
    static var edgeLower: Color { at(Day.edgeLower, Night.edge) }
    static var edgeUpper: Color { at(Day.edgeUpper, Night.edge) }
    static var tileMirror: Color { at(Day.tileMirror, Night.tile) }
    static var paperLetter: Color { at(Day.paperLetter, Night.paper) }
    static var ruleLetter: Color { at(Day.ruleLetter, Night.ink700) }
    static var glue: Color { at(Day.glue, Day.glue) }
    static var glueLine: Color { at(Day.glueLine, Night.lamp) }
    static var tileEdge: Color { at(Day.tileEdge, Night.edge) }
    static var stoneTop: Color { at(Day.stoneTop, Night.stone) }
    static var stoneBottom: Color { at(Day.stoneBottom, Night.stone) }
    static var stoneOutline: Color { at(Day.stoneOutline, Night.stoneEdge) }
    static var doorFrame: Color { at(Day.doorFrame, Night.table) }
    static var dressInk: Color { at(Day.dressInk, Night.ink700) }

    // what the drawings used to spell out inline: the same values by day
    /// High contrast's black (lines, hatching) and white (faces).
    static var hcInk: Color { at(.black, .white) }
    static var hcPaper: Color { at(.white, Night.hcPaper) }
    /// The screen behind the book.
    static var desk: Color { at(Color(hex: 0xEFEBE3), Night.table) }
    /// The button footer, the 「走」 panel and its keys.
    static var footer: Color { at(Color(hex: 0xF4F0E8), Night.panel, hc: Night.hcGround) }
    static var panel: Color { at(Color(hex: 0xFCFBF8), Night.panel, hc: Night.hcGround) }
    static var keycap: Color { at(Color(hex: 0xF1EDE5), Night.paper, hc: Color(hex: 0x1C3157)) }
    static var dimpleIn: Color { at(Color(hex: 0xD9D0C1), Color(hex: 0x1B3761)) }
    static var dimpleOut: Color { at(Color(hex: 0xE9E3D8), Color(hex: 0x244577)) }
    /// A square's cast shadow.
    static var castShade: Color { at(Color(hex: 0x5A4A36), Color(hex: 0x050D1C)) }
    /// White light raking over the paper: dark paper throws back a fifth of it.
    static func sheen(_ o: Double) -> Color { .white.opacity(Palette.night ? o * 0.2 : o) }
    static var creaseLight: Color { at(.white.opacity(0.95), Night.ink700.opacity(0.8)) }
    /// How much of the fibre texture shows (it was drawn for light paper).
    static func fibre(_ o: Double) -> Double { Palette.night ? o * 0.22 : o }
}

/// The only per-chapter variables (design-spec §0.1, §3): paper colour, translucency, ink saturation, backlight.
struct PaperState: Equatable {
    var color: Color
    var translucency: Double
    var inkSaturation: Double
    var backlit: Bool
    var thread: Color
    /// How much of the lamp comes through while the page leans (design-ch4 §4: 0.60 rice paper, 0.45 old thick paper).
    var backlight: Double = 0.60
    /// The crease gone white with folding (design-spec §4, design-ch4 §4): 0 … 1, chapter 4 only.
    var creaseWhite: Double = 0
    /// Vol. 2 letter paper: the grid is printed (`rule.letter`), every slot, the empty ones too.
    var ruled = false
    /// The chapter's skin (design-review-skins §3.1): it goes with the paper, a level cannot pick its own.
    var skin: Skin = .fold
    /// The chapter's margin marks (a constant per chapter, not per level; off in the three accessibility modes, see
    /// `GameModel.marginShown`).
    var margin: [MarginMark] = []
    /// 卷三's hard card (Chapter9Marks.swift, design-review-vol3-art §3.2): the squares are pressed in, stones lie flat.
    var card = false
    /// 卷四's 皮纸 + 冰纹 (design-vol4.md §3): faint ice-grain hairlines in the vellum (Chapter13Marks.swift `IceGrain`).
    var iceGrain = false
    /// 卷五's 回信笺: the right page has been written on (Chapter17Paper.swift `ReplyWriting`).
    var written = false
    /// Loose stones are balls drawn upright over the lifted page and roll on the angle (卷三 card; 卷四 vellum, where they slide).
    var balls = false
    var ballsUpright: Bool { card || balls }
    /// The Christmas card's night-blue paper.
    var night = false

    static let chapter1 = PaperState(color: Day.paperNew, translucency: 0.05, inkSaturation: 0.82, backlit: false, thread: Day.thread)
    static let chapter2 = PaperState(color: Color(hex: 0xF3EDE2), translucency: 0.15, inkSaturation: 0.78, backlit: false, thread: Day.thread, skin: .stand, margin: [.railing])
    static let chapter3 = PaperState(color: Color(hex: 0xF1E9D8), translucency: 0.60, inkSaturation: 0.70, backlit: true, thread: Day.threadAged, skin: .shadow, margin: [.lantern])
    /// paper.worn: old paper, thick, lit only while it leans (design-ch4 §4)
    static let chapter4 = PaperState(color: Color(hex: 0xEFE6D2), translucency: 0.10, inkSaturation: 0.88, backlit: true, thread: Day.threadAged, backlight: 0.45, skin: .shore, margin: [.reeds, .boat])
    /// paper.aged, the finale 4-6
    static let aged = PaperState(color: Color(hex: 0xEBE0C7), translucency: 0.10, inkSaturation: 0.95, backlit: true, thread: Day.threadAged, backlight: 0.45, creaseWhite: 1, skin: .shore, margin: [.reeds, .boat])
    /// paper.letter, vol. 2 「翻页」 (design-v2c1 §2): cooler and whiter, a printed grid; translucency 0.14, ink 100 %,
    /// lit only while it leans (0.45, as chapter 4)
    static let letter = PaperState(color: Day.paperLetter, translucency: 0.14, inkSaturation: 0.86, backlit: true, thread: Day.threadAged,
                                   backlight: 0.45, ruled: true, skin: .letter)
    /// The Christmas card: flat night-blue paper, the plain objects of chapter 1; no lamp behind it, so it never lights up.
    static let xmas = PaperState(color: Night.paper, translucency: 0.12, inkSaturation: 0.86, backlit: false, thread: Night.thread, night: true)
    /// The lamp's strength relative to chapter 3's rice paper.
    var lampScale: Double { backlight / 0.60 }

    /// One step darker than the paper: the face of a walkable tile, ≈ 1.3:1 (design-skins §1.2: 25 %, was 7.5 %).
    /// The 1 pt `Tok.tileEdge` border carries the ≥ 3:1.
    var tileFace: Color { night ? Night.tile : color.mix(with: Color(hex: 0x8A7A62), by: 0.25) }
    var ink: Color { Tok.ink900.opacity(inkSaturation + 0.12) }
}

/// System fonts only (design-spec §0.6). Songti SC is an on-demand *system* font on iOS: it is requested from the OS
/// at launch (never bundled). Until it arrives, titles fall back to Hiragino Mincho (Japanese) or New York.
@Observable
final class FontBook {
    static let shared = FontBook()
    private(set) var songtiReady = false
    private static let songtiNames = ["STSongti-SC-Black", "STSongti-SC-Bold", "STSongti-SC-Regular"]

    func load() {
        if Self.songtiNames.allSatisfy({ UIFont(name: $0, size: 12) != nil }) { songtiReady = true; return }
        Self.download(Self.songtiNames)
    }

    func refresh() { songtiReady = Self.songtiNames.allSatisfy { UIFont(name: $0, size: 12) != nil } }

    /// CoreText calls back on its own queue: build the handler outside the main actor.
    nonisolated private static func download(_ names: [String]) {
        let descs = names.map { CTFontDescriptorCreateWithNameAndSize($0 as CFString, 0) } as CFArray
        CTFontDescriptorMatchFontDescriptorsWithProgressHandler(descs, nil) { state, _ in
            if state == .didFinish { Task { @MainActor in FontBook.shared.refresh() } }
            return true
        }
    }

    enum Weight { case black, bold, semibold, medium, regular }

    /// Songti SC at a design-spec size, scaled with Dynamic Type relative to `style`.
    func songti(_ w: Weight, _ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        let lang = L10n.lang
        if lang.hasPrefix("ja") {
            // Japanese must use Japanese glyph forms (plan §10): Hiragino Mincho, not a Chinese Song face.
            return .custom(w == .regular || w == .medium ? "HiraMinProN-W3" : "HiraMinProN-W6", size: size, relativeTo: style)
        }
        // English and Korean set their titles in their own system serif (New York, with AppleMyungjo for Hangul):
        // Songti's Latin and its Hangul fallback read as a foreign face. The cover's 「折」 is always Chinese.
        if !lang.hasPrefix("zh") && w != .black {
            let weight: Font.Weight = switch w { case .black: .heavy; case .bold: .bold; case .semibold: .semibold; case .medium: .medium; case .regular: .regular }
            return .system(style, design: .serif).weight(weight)   // follows Dynamic Type through the text style
        }
        if songtiReady {
            let name = switch w { case .black: "STSongti-SC-Black"; case .bold, .semibold: "STSongti-SC-Bold"; default: "STSongti-SC-Regular" }
            return .custom(name, size: size, relativeTo: style)
        }
        let weight: Font.Weight = switch w { case .black: .heavy; case .bold: .bold; case .semibold: .semibold; case .medium: .medium; case .regular: .regular }
        return .system(style, design: .serif).weight(weight)
    }

    /// The same faces at exactly `size`, for text that scales by itself (`ScaledMetric`): the system serif has no 14 pt text style.
    func songtiFixed(_ w: Weight, _ size: CGFloat) -> Font {
        let bold = w == .semibold || w == .bold || w == .black
        if L10n.lang.hasPrefix("ja") { return .custom(bold ? "HiraMinProN-W6" : "HiraMinProN-W3", fixedSize: size) }
        if L10n.lang.hasPrefix("zh") && songtiReady { return .custom(bold ? "STSongti-SC-Bold" : "STSongti-SC-Regular", fixedSize: size) }
        return .system(size: size, weight: bold ? .semibold : .regular, design: .serif)
    }

    /// Body text in the script's own system face (PingFang / SF / Hiragino Sans / Apple SD Gothic Neo).
    func body(_ style: Font.TextStyle = .body, weight: Font.Weight = .regular) -> Font { .system(style).weight(weight) }

    /// New York italic, for the English names under CJK titles.
    func italic(_ size: CGFloat, relativeTo style: Font.TextStyle = .subheadline) -> Font {
        .system(style, design: .serif).italic()
    }
}
