import SwiftUI

struct RGB: Codable, Equatable {
    var r: Double
    var g: Double
    var b: Double
    var color: Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
    func mixed(with o: RGB, _ t: Double) -> RGB {
        RGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t)
    }
}

enum Lamp {
    static let palette: [RGB] = [
        RGB(r: 245, g: 158, b: 11),
        RGB(r: 6, g: 182, b: 212),
        RGB(r: 236, g: 72, b: 153),
        RGB(r: 34, g: 197, b: 94),
        RGB(r: 165, g: 180, b: 252)
    ]
    static func nearest(to c: RGB) -> Int {
        var best = 0
        var bestD = Double.greatestFiniteMagnitude
        for i in 0..<palette.count {
            let p = palette[i]
            let d = abs(p.r - c.r) + abs(p.g - c.g) + abs(p.b - c.b)
            if d < bestD { bestD = d; best = i }
        }
        return best
    }
}

enum T {
    static let bg = Color(red: 243.0 / 255, green: 244.0 / 255, blue: 246.0 / 255)
    static let ink = Color(red: 17.0 / 255, green: 24.0 / 255, blue: 39.0 / 255)
    static let muted = Color(red: 107.0 / 255, green: 114.0 / 255, blue: 128.0 / 255)
    static let danger = Color(red: 239.0 / 255, green: 68.0 / 255, blue: 68.0 / 255)
    static let info = Color(red: 59.0 / 255, green: 130.0 / 255, blue: 246.0 / 255)
    static let warn = Color(red: 245.0 / 255, green: 158.0 / 255, blue: 11.0 / 255)
}

/// Whole-shilling money text, e.g. "UGX 1,250,000" (symbol is set in More > Account).
func money(_ v: Double) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.maximumFractionDigits = 0
    f.groupingSeparator = ","
    f.locale = Locale(identifier: "en_US")
    let s = f.string(from: NSNumber(value: v.rounded())) ?? "0"
    let sym = UserDefaults.standard.string(forKey: "currency") ?? "UGX"
    return sym.isEmpty ? s : sym + " " + s
}

func dmy(_ d: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "dd MMM yyyy"
    return f.string(from: d)
}

func shortNum(_ v: Double) -> String {
    if v >= 1_000_000 { return String(format: "%.1fM", v / 1_000_000) }
    if v >= 1_000 { return String(format: "%.1fK", v / 1_000) }
    return String(format: "%.0f", v)
}

func parseAmount(_ s: String) -> Double? {
    let t = s.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: " ", with: "")
    return Double(t)
}

func inputText(_ v: Double) -> String {
    if v == v.rounded() { return String(format: "%.0f", v) }
    return String(format: "%.2f", v)
}

struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
}

struct SlimBar: View {
    var value: Double      // 0...100
    var color: Color
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.gray.opacity(0.18))
                Capsule().fill(color)
                    .frame(width: geo.size.width * CGFloat(max(0, min(100, value)) / 100.0))
            }
        }
        .frame(height: 10)
    }
}

struct FieldLabel: View {
    var text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(T.muted)
    }
}

struct PrimaryButton: View {
    var title: String
    var color: Color
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}
