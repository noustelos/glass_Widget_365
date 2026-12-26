import CoreText
import SwiftUI

/// Text already broken into lines at a size that fits.
struct FittedText {
    let lines: [String]
    let size: CGFloat
    let lineHeight: CGFloat
    var height: CGFloat { lineHeight * CGFloat(lines.count) }
}

/// The three layouts, worked out before drawing so that no text is ever cut:
/// the first size that fits is used, and `overflows` tells the check of any that do not.
struct FeastLayout {
    enum Kind: String { case medium, small, lock }

    /// Sizes to try. `day` is the big number of the small widget; 0 puts the whole date on one line.
    private struct Step {
        var day: CGFloat = 0
        let date: CGFloat, saint: CGFloat
        var quote: CGFloat = 0
    }

    static let fontName = "GFSDidot-Regular"

    /// Sizes are for the 158 pt high widget (72 pt on the lock screen) of a 390 pt wide iPhone, and scale with it.
    private static func steps(_ kind: Kind) -> [Step] {
        switch kind {
        case .medium:
            return [(22, 28), (22, 26), (22, 24), (22, 21), (22, 19), (20, 19), (20, 18), (19, 17), (18, 16), (17, 15)]
                .map { Step(date: 14, saint: $0.0, quote: $0.1) }
        case .small:
            // Every pair of number and saint, best first: the saint counts more than the number.
            let days: [CGFloat] = [64, 60, 56, 52, 48, 44, 40], saints: [CGFloat] = [25, 23, 21, 20, 19, 18, 17, 16, 15]
            func pairs(_ saints: [CGFloat]) -> [Step] {
                days.flatMap { day in saints.map { Step(day: day, date: day >= 56 ? 18 : day >= 48 ? 17 : 16, saint: $0) } }
            }
            return pairs(saints).sorted { $0.day + 2.5 * $0.saint > $1.day + 2.5 * $1.saint }
                + pairs([14, 13]) + [17, 16, 15, 14, 13].map { Step(date: 17, saint: $0) }
                case .lock:
            return [(25, 23), (25, 21), (24, 19), (23, 18), (22, 17), (21, 16), (20, 15), (18, 14), (17, 13), (16, 12)]
                .map { Step(date: $0.0, saint: $0.1) }
        }
    }

    let kind: Kind
    let scale: CGFloat
    let padding: CGSize
    /// The day's number when it stands alone, else empty.
    let day: String
    let daySize: CGFloat
    /// The month, or the whole date when `day` is empty.
    let date: String
    let dateSize: CGFloat
    let title: FittedText
    /// Never on the lock screen, where the date and the names fill the room.
    let subtitle: FittedText?
    let quote: FittedText?
    let overflows: Bool

    /// Didot's digits fill about seven tenths of their size, so the number needs no taller line.
    var dayHeight: CGFloat { daySize * 0.78 }

    /// As many names as leave them easy to read, or as large as two names would be.
    init(feast: Feast, size: CGSize) {
        self.init(title: feast.shorterTitles.last ?? feast.title, feast: feast, size: size)
        guard !feast.shorterTitles.isEmpty else { return }
        let least = min(title.size, (kind == .medium ? 17 : 15) * scale)
        for more in [feast.title] + feast.shorterTitles.dropLast() {
            let layout = FeastLayout(title: more, feast: feast, size: size)
            if !layout.overflows, layout.title.size >= least { self = layout; return }
        }
    }

    private init(title shown: String, feast: Feast, size: CGSize) {
        let kind: Kind = size.height < 100 ? .lock : size.width > size.height * 1.5 ? .medium : .small
        self.kind = kind
        let scale = size.height / (kind == .lock ? 72 : 158)
        self.scale = scale
        switch kind {
        case .medium: padding = CGSize(width: 18 * scale, height: 16 * scale)
        case .small: padding = CGSize(width: 14 * scale, height: 14 * scale)
        case .lock: padding = .zero
        }
        let width = size.width - 2 * padding.width
        let height = size.height - 2 * padding.height
        let gap = (kind == .medium ? 19 : kind == .small ? 7 : 1) * scale
        let parts = feast.displayDate.split(separator: " ", maxSplits: 1).map(String.init)
        let numbered = parts.count == 2 && Int(parts[0]) != nil

        var chosen: (step: Step, title: FittedText, subtitle: FittedText?, quote: FittedText?)?
        var fits = false
        for step in Self.steps(kind) where !fits && (step.day == 0 || numbered) {
            let title = Self.fit(shown, size: step.saint * scale, leading: kind == .lock ? 1.08 : 1.14, width: width)
            let under = kind == .lock || feast.subtitle.isEmpty ? nil
                : Self.fit(feast.subtitle, size: max(11, step.saint * 0.58) * scale, leading: 1.2, width: width)
            let quote = kind == .medium ? Self.fit(feast.quote, size: step.quote * scale, leading: 1.2, width: width) : nil
            let label = step.day > 0 ? parts[1] : feast.displayDate
            let used = step.day * 0.78 * scale + step.date * 1.2 * scale + gap + title.text.height + (under?.text.height ?? 0) + (quote?.text.height ?? 0)
            chosen = (step, title.text, under?.text, quote?.text)
            fits = title.fits && (under?.fits ?? true) && (quote?.fits ?? true) && used <= height
                && Self.dateWidth(label, size: step.date * scale) <= width
        }
        let step = chosen!.step
        day = step.day > 0 ? parts[0] : ""
        daySize = step.day * scale
        date = step.day > 0 ? parts[1] : feast.displayDate
        dateSize = step.date * scale
        title = chosen!.title
        subtitle = chosen!.subtitle
        quote = chosen!.quote
        overflows = !fits
    }

    private static func dateWidth(_ text: String, size: CGFloat) -> CGFloat {
        let base = CTFontCreateUIFontForLanguage(.system, size, nil)!
        let traits = [kCTFontWeightTrait: 0.3] as CFDictionary
        let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontTraitsAttribute: traits] as CFDictionary)
        let font = CTFontCreateCopyWithAttributes(base, size, nil, descriptor)
        let line = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(line), nil, nil, nil))
    }

    /// Breaks `text` into the fewest lines, then evens them out, so that no last line holds one word.
    private static func fit(
        _ text: String, size: CGFloat, leading: CGFloat, width: CGFloat
    ) -> (text: FittedText, fits: Bool) {
        let font = CTFontCreateWithName(fontName as CFString, size, nil)
        func measure(_ string: String) -> CGFloat {
            let attributed = NSAttributedString(string: string, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
            ])
            return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attributed), nil, nil, nil))
        }
        func wrap(_ limit: CGFloat) -> [String] {
            var lines: [String] = []
            for word in words(text) {
                if let last = lines.last, measure(last + " " + word) <= limit {
                    lines[lines.count - 1] = last + " " + word
                } else {
                    lines.append(word)
                }
            }
            return lines
        }
        // The slanted quote leans a little past its measured width.
        let limit = width - size * 0.1
        var lines = wrap(limit)
        let fits = lines.allSatisfy { measure($0) <= limit }
        var low = limit / 2, high = limit
        while fits, lines.count > 1, high - low > 1 {
            let middle = (low + high) / 2
            let narrower = wrap(middle)
            if narrower.count == lines.count, narrower.allSatisfy({ measure($0) <= middle }) {
                high = middle
            } else {
                low = middle
            }
        }
        if high < limit { lines = wrap(high) }
        return (FittedText(lines: lines, size: size, lineHeight: size * leading), fits)
    }

    /// Words, with one-letter ones («ο», «ἡ») kept together with the next.
    private static func words(_ text: String) -> [String] {
        var result: [String] = []
        var carried = ""
        for word in text.split(whereSeparator: \.isWhitespace).map(String.init) {
            let whole = carried.isEmpty ? word : carried + " " + word
            if word.count == 1, word.first!.isLetter { carried = whole } else { result.append(whole); carried = "" }
        }
        if !carried.isEmpty { result.append(carried) }
        return result
    }
}

/// The colours of the home screen: the site's dark look, or its light one when the phone is set to light.
/// The lock screen has neither, because the phone colours it itself.
struct FeastLook {
    /// Red, green, blue. Plain numbers, so that the check can measure how well the words stand out.
    typealias RGB = (UInt8, UInt8, UInt8)

    let background: [(at: CGFloat, color: RGB)]
    let date: RGB, words: RGB, quote: RGB
    /// How strongly the smaller line under the names is drawn.
    let faint: Double

    static let dark = FeastLook(
        background: [(0, (0x3A, 0x0C, 0x15)), (0.55, (0x5E, 0x15, 0x23)), (1, (0x8A, 0x31, 0x26))],
        date: (0xF3, 0xCE, 0x72), words: (0xFF, 0xFF, 0xFF), quote: (0xFB, 0xE3, 0xA6), faint: 0.78)
    static let light = FeastLook(
        background: [(0, (0xFD, 0xF8, 0xEE)), (0.55, (0xF9, 0xE6, 0xCB)), (1, (0xF3, 0xCF, 0xA4))],
        date: (0x8A, 0x4B, 0x08), words: (0x3A, 0x0C, 0x15), quote: (0x7D, 0x1D, 0x2D), faint: 0.84)

    static func of(_ scheme: ColorScheme) -> FeastLook { scheme == .light ? .light : .dark }

    static func color(_ c: RGB) -> Color {
        Color(red: Double(c.0) / 255, green: Double(c.1) / 255, blue: Double(c.2) / 255)
    }
}

struct FeastBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LinearGradient(
            stops: FeastLook.of(scheme).background.map { .init(color: FeastLook.color($0.color), location: $0.at) },
            startPoint: UnitPoint(x: 0.46, y: 0), endPoint: UnitPoint(x: 0.54, y: 1))
    }
}

struct FeastView: View {
    let feast: Feast
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let layout = FeastLayout(feast: feast, size: proxy.size)
            let look = FeastLook.of(scheme)
            let words = layout.kind == .lock ? Color.white : FeastLook.color(look.words)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    if !layout.day.isEmpty {
                        Text(layout.day)
                            .font(Font(CTFontCreateWithName(FeastLayout.fontName as CFString, layout.daySize, nil)))
                            .fixedSize()
                            .frame(height: layout.dayHeight)
                    }
                    Text(layout.date)
                        .font(.system(size: layout.dateSize, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize()
                        .frame(height: layout.dateSize * 1.2)
                }
                .foregroundColor(layout.kind == .lock ? .white : FeastLook.color(look.date))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(feast.displayDate)
                if layout.kind == .medium {
                    text(layout.title, slanted: false, color: words, spoken: feast.title)
                        .padding(.top, 5 * layout.scale)
                    subtitle(layout, look)
                    Spacer(minLength: 0)
                    if let quote = layout.quote {
                        text(quote, slanted: true,
                             color: FeastLook.color(look.quote), spoken: feast.quote)
                    }
                } else {
                    if layout.kind == .small { Spacer(minLength: 0) }
                    text(layout.title, slanted: false, color: words, spoken: feast.title)
                        .padding(.top, layout.kind == .lock ? layout.scale : 0)
                    subtitle(layout, look)
                }
            }
            .padding(.horizontal, layout.padding.width)
            .padding(.vertical, layout.padding.height)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: layout.kind == .lock ? .leading : .topLeading)
        }
    }

    @ViewBuilder private func subtitle(_ layout: FeastLayout, _ look: FeastLook) -> some View {
        if let subtitle = layout.subtitle {
            text(subtitle, slanted: false, color: FeastLook.color(look.words).opacity(look.faint), spoken: feast.subtitle)
        }
    }

    private func text(_ fitted: FittedText, slanted: Bool, color: Color, spoken: String) -> some View {
        // GFS Didot has no italic, so the quote is the upright letter slanted by 12 degrees around its baseline.
        // The view is slanted, not the font: iOS drops the matrix of a font when it stores a widget.
        let font = CTFontCreateWithName(FeastLayout.fontName as CFString, fitted.size, nil)
        let slope: CGFloat = slanted ? 0.21 : 0
        let baseline = (fitted.lineHeight + CTFontGetAscent(font) - CTFontGetDescent(font)) / 2
        let slant = CGAffineTransform(a: 1, b: 0, c: -slope, d: 1, tx: slope * baseline, ty: 0)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(fitted.lines.enumerated()), id: \.offset) { _, line in
                Text(line).fixedSize().frame(height: fitted.lineHeight).transformEffect(slant)
            }
        }
        .font(Font(font))
        .foregroundColor(color)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}
