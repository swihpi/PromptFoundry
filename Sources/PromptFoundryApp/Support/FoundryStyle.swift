import PromptFoundryCore
import SwiftUI

enum FoundryAppearance: String {
    case dark, light

    var scheme: ColorScheme { self == .light ? .light : .dark }

    @MainActor func apply() {
        NSApp.appearance = NSAppearance(named: self == .light ? .aqua : .darkAqua)
    }

    static func register(in defaults: UserDefaults) {
        // Preserve deliberate choices. The retired System option now uses Dark.
        defaults.register(defaults: [SettingsKeys.appearance: Self.dark.rawValue])
        if Self(rawValue: defaults.string(forKey: SettingsKeys.appearance) ?? "") == nil {
            defaults.set(Self.dark.rawValue, forKey: SettingsKeys.appearance)
        }
    }
}

enum FoundryStyle {
    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }

    static let accent = adaptive(0x326858, 0xBCC8EA)
    static let onAccent = adaptive(0xFFFFFF, 0x202534)
    static let canvas = adaptive(0xFEFEFD, 0x1D1E24)
    static let inset = adaptive(0xEFF5F2, 0x2B2E39)
    static let sidebar = adaptive(0xDCEBE5, 0x282B36)
    static let warmAccent = adaptive(0x946849, 0xD2B699)
    static let radius: CGFloat = 14
}

struct FoundrySurface: ViewModifier {
    var emphasized = false

    func body(content: Content) -> some View {
        content
            .background(emphasized ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(.thinMaterial),
                        in: RoundedRectangle(cornerRadius: FoundryStyle.radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: FoundryStyle.radius, style: .continuous)
                    .strokeBorder(.white.opacity(emphasized ? 0.17 : 0.10))
            }
            .shadow(color: .black.opacity(emphasized ? 0.09 : 0.045), radius: emphasized ? 16 : 8, y: 5)
    }
}

extension View {
    func foundrySurface(emphasized: Bool = false) -> some View {
        modifier(FoundrySurface(emphasized: emphasized))
    }
}

struct DepthBadge: View {
    let depth: Int

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "slider.horizontal.3")
            Text("Depth \(depth)")
            Text(PromptDepth.title(for: depth))
                .foregroundStyle(.secondary)
        }
        .font(.caption.weight(.medium))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(FoundryStyle.accent.opacity(0.12), in: Capsule())
        .foregroundStyle(FoundryStyle.accent)
    }
}

struct FoundryAction: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .padding(.horizontal, 17).frame(height: 38)
            .foregroundStyle(FoundryStyle.onAccent)
            .background(FoundryStyle.accent, in: RoundedRectangle(cornerRadius: 11))
            .opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.48)
            .contentShape(Rectangle())
    }
}

// One quiet line motif shared by the empty document and the split composer.
struct FoundryWave: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            for index in 0..<32 {
                let t = CGFloat(index) / 31
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h * (0.61 + 0.24 * t)))
                path.addCurve(to: CGPoint(x: w * 0.67, y: h * (0.48 - t * 0.18)),
                              control1: CGPoint(x: w * 0.26, y: h * (-0.52 + t * 1.53)),
                              control2: CGPoint(x: w * 0.43, y: h * (1.51 - t * 1.58)))
                path.addCurve(to: CGPoint(x: w, y: h * (0.38 + t * 0.48)),
                              control1: CGPoint(x: w * 0.81, y: h * (-0.03 + t * 0.09)),
                              control2: CGPoint(x: w * 0.90, y: h * (0.12 + t * 0.68)))
                context.stroke(path, with: .color(FoundryStyle.accent.opacity(0.30)), lineWidth: 0.75)
            }
        }
        .mask(LinearGradient(colors: [.clear, .black, .black, .clear], startPoint: .leading, endPoint: .trailing))
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
