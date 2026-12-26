// Checks the iOS widget on a Mac without Xcode. See run.sh.
import CoreText
import SwiftUI

let args = CommandLine.arguments
let church = try ChurchCalendar(folder: URL(fileURLWithPath: "assets/data"))

func days(_ from: Int, _ to: Int) -> [(key: String, feast: Feast?)] {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!
    var date = utc.date(from: DateComponents(year: from, month: 1, day: 1))!
    var result: [(String, Feast?)] = []
    while true {
        let p = utc.dateComponents([.year, .month, .day], from: date)
        if p.year! > to { return result }
        let key = String(format: "%d-%02d-%02d", p.year!, p.month!, p.day!)
        result.append((key, church.feast(on: date, timeZone: utc.timeZone)))
        date = utc.date(byAdding: .day, value: 1, to: date)!
    }
}

switch args[1] {
case "dump":
    for (key, f) in days(Int(args[2])!, Int(args[3])!) {
        print("\(key)|\(f?.displayDate ?? "null")|\(f?.title ?? "null")|\(f?.subtitle ?? "")|\(f?.quote ?? "null")")
    }

case "fit":
    guard CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: "assets/fonts/GFSDidot-Regular.ttf") as CFURL, .process, nil),
          CTFontCopyPostScriptName(CTFontCreateWithName(FeastLayout.fontName as CFString, 20, nil)) as String == FeastLayout.fontName
    else { print("FAIL: the font \(FeastLayout.fontName) is not in the file"); exit(1) }
    // Apple's widget sizes, from the smallest iPhone to the largest iPad.
    let sizes: [(CGFloat, CGFloat)] = [
        (292, 141), (321, 148), (329, 155), (338, 158), (348, 159), (360, 169), (364, 170), (305.5, 141), (342, 160), (378.5, 178.5),
        (141, 141), (148, 148), (155, 155), (158, 158), (159, 159), (169, 169), (170, 170), (160, 160), (178.5, 178.5),
        (153, 68), (157, 72), (160, 72), (170, 76), (172, 76), // lock screen
    ]
    var seen = Set<String>(), failures = 0, smallest: [String: (CGFloat, String)] = [:], numbered = 0
    let feasts = days(2026, 2045).compactMap(\.feast).filter { seen.insert($0.displayDate + $0.title + $0.subtitle).inserted }
    // The sizes are worked out side by side, which takes a fraction of the time.
    var layouts = [[FeastLayout]](repeating: [], count: sizes.count)
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: sizes.count) { i in
        let done = feasts.map { FeastLayout(feast: $0, size: CGSize(width: sizes[i].0, height: sizes[i].1)) }
        lock.withLock { layouts[i] = done }
    }
    for (i, (w, h)) in sizes.enumerated() {
        for (f, layout) in zip(feasts, layouts[i]) {
            if layout.overflows { failures += 1; print("FAIL \(w)x\(h) \(f.displayDate) \(f.title)") }
            if w == 158, !layout.day.isEmpty { numbered += 1 }
            let size = (layout.quote?.size ?? layout.title.size)
            if size < smallest[layout.kind.rawValue]?.0 ?? 99 { smallest[layout.kind.rawValue] = (size, f.displayDate) }
        }
    }
    print("\(feasts.count) feasts x \(sizes.count) sizes, \(failures) do not fit; \(numbered) with the big number on the small widget")
    for (kind, text) in smallest.sorted(by: { $0.key < $1.key }) { print("smallest text, \(kind): \(text)") }
    exit(failures == 0 ? 0 : 1)

case "draw":
    CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: "assets/fonts/GFSDidot-Regular.ttf") as CFURL, .process, nil)
    let shown = args[3...].compactMap { key in days(Int(key.prefix(4))!, Int(key.prefix(4))!).first { $0.key == key }?.feast }
    let sheet = VStack(spacing: 14) {
        ForEach(Array(shown.enumerated()), id: \.offset) { _, f in
            HStack(spacing: 14) {
                ForEach([338, 158] as [CGFloat], id: \.self) { w in
                    FeastView(feast: f).frame(width: w, height: 158).background(FeastView.background)
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                }
                FeastView(feast: f).frame(width: 160, height: 72).padding(16).background(Color(red: 0.3, green: 0.07, blue: 0.12))
            }
        }
    }.padding(20).background(Color(white: 0.93))
    try MainActor.assumeIsolated {
        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 2
        let image = NSBitmapImageRep(cgImage: renderer.cgImage!)
        try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
    }

default:
    exit(2)
}
