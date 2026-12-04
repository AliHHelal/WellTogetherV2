import SwiftUI

/// "Liquid Glass" surface.
///
/// On iOS 26+ (built with Xcode 26 / Swift 6.2+) this uses the real `glassEffect`.
/// On older SDKs / OS versions it falls back to a blurred material with a hairline border,
/// so the project builds and looks right everywhere.
struct WTGlass: ViewModifier {
    var radius: CGFloat = WTRadius.card
    var tint: Color? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(glassStyle, in: shape)
                .overlay(shape.strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        } else {
            legacy(content, shape: shape)
        }
        #else
        legacy(content, shape: shape)
        #endif
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private var glassStyle: Glass {
        if let tint {
            return Glass.regular.tint(tint.opacity(0.25))
        }
        return Glass.regular
    }
    #endif

    @ViewBuilder
    private func legacy(_ content: Content, shape: RoundedRectangle) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .background((tint ?? WTColor.surface1).opacity(tint == nil ? 0.55 : 0.18), in: shape)
            .overlay(shape.strokeBorder(WTColor.border.opacity(0.8), lineWidth: 1))
    }
}

extension View {
    /// Wrap any view in a glass surface.
    func wtGlass(radius: CGFloat = WTRadius.card, tint: Color? = nil) -> some View {
        modifier(WTGlass(radius: radius, tint: tint))
    }
}
