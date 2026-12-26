import CoreText
import SwiftUI

/// Text already broken into lines at a size that fits.
struct FittedText {
    let lines: [String]
    let size: CGFloat
    let lineHeight: CGFloat
    var height: CGFloat { lineHeight * CGFloat(lines.count) }
}

/// The two layouts, worked out before drawing so that no text is ever cut:
/// the first size that fits is used, and `overflows` tells the check of any that do not.
struct FeastLayout {
    static let fontName = "GFSDidot-Regular"

    /// Sizes are for the 158 pt high widget of a 390 pt wide iPhone, and scale with it.
    private static let mediumSteps: [(saint: CGFloat, quote: CGFloat)] = [
        (22, 28), (22, 26), (22, 24), (22, 21), (22, 19), (20, 19), (20, 18), (19, 17), (18, 16), (17, 15),
    ]
    private static let smallSteps: [CGFloat] = [25, 23, 21, 19, 17, 15, 14, 13, 12]

    let isMedium: Bool
    let scale: CGFloat
    let padding: CGSize
    let dateSize: CGFloat
    let saint: FittedText
    let quote: FittedText?
    let overflows: Bool

    init(feast: Feast, size: CGSize) {
        isMedium = size.width > size.height * 1.5
        scale = size.height / 158
        padding = CGSize(width: (isMedium ? 18 : 14) * scale, height: (isMedium ? 16 : 15) * scale)
        dateSize = 14 * scale
        let width = size.width - 2 * padding.width
        let gap = (isMedium ? 14 : 10) * scale
        let room = size.height - 2 * padding.height - dateSize * 1.2 - (isMedium ? 5 * scale : 0) - gap

        var chosen: (saint: FittedText, quote: FittedText?)?
        var fits = false
        let steps = isMedium ? Self.mediumSteps : Self.smallSteps.map { (saint: $0, quote: 0) }
        for step in steps where !fits {
            let saint = Self.fit(feast.saint, size: step.saint * scale, leading: 1.14, width: width)
            let quote = isMedium ? Self.fit(feast.quote, size: step.quote * scale, leading: 1.2, width: width) : nil
            chosen = (saint.text, quote?.text)
            fits = saint.fits && (quote?.fits ?? true) && saint.text.height + (quote?.text.height ?? 0) <= room
        }
        saint = chosen!.saint
        quote = chosen!.quote
        overflows = !fits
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

struct FeastView: View {
    let feast: Feast

    static let background = LinearGradient(
        stops: [
            .init(color: Color(red: 0x3A / 255, green: 0x0C / 255, blue: 0x15 / 255), location: 0),
            .init(color: Color(red: 0x5E / 255, green: 0x15 / 255, blue: 0x23 / 255), location: 0.55),
            .init(color: Color(red: 0x8A / 255, green: 0x31 / 255, blue: 0x26 / 255), location: 1),
        ],
        startPoint: UnitPoint(x: 0.46, y: 0), endPoint: UnitPoint(x: 0.54, y: 1))

    var body: some View {
        GeometryReader { proxy in
            let layout = FeastLayout(feast: feast, size: proxy.size)
            VStack(alignment: .leading, spacing: 0) {
                Text(feast.displayDate)
                    .font(.system(size: layout.dateSize, weight: .semibold))
                    .foregroundColor(Color(red: 0xF3 / 255, green: 0xCE / 255, blue: 0x72 / 255))
                    .lineLimit(1)
                if layout.isMedium {
                    text(layout.saint, slanted: false, color: .white, spoken: feast.saint)
                        .padding(.top, 5 * layout.scale)
                    Spacer(minLength: 0)
                    if let quote = layout.quote {
                        text(quote, slanted: true,
                             color: Color(red: 0xFB / 255, green: 0xE3 / 255, blue: 0xA6 / 255), spoken: feast.quote)
                    }
                } else {
                    Spacer(minLength: 0)
                    text(layout.saint, slanted: false, color: .white, spoken: feast.saint)
                }
            }
            .padding(.horizontal, layout.padding.width)
            .padding(.vertical, layout.padding.height)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
    }

    private func text(_ fitted: FittedText, slanted: Bool, color: Color, spoken: String) -> some View {
        // GFS Didot has no italic, so the quote is the upright letter slanted by 12 degrees.
        var slant = CGAffineTransform(a: 1, b: 0, c: slanted ? 0.21 : 0, d: 1, tx: 0, ty: 0)
        let font = CTFontCreateWithName(FeastLayout.fontName as CFString, fitted.size, &slant)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(fitted.lines.enumerated()), id: \.offset) { _, line in
                Text(line).fixedSize().frame(height: fitted.lineHeight)
            }
        }
        .font(Font(font))
        .foregroundColor(color)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}
