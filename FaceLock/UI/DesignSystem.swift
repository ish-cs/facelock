import SwiftUI

/// Spacing / radius tokens from the Liquid Glass design spec.
enum Tokens {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32

    static let rWindow: CGFloat = 16
    static let rPanel: CGFloat = 12
    static let rControl: CGFloat = 10
}

/// A tinted, rounded-square Liquid Glass tile holding an SF Symbol.
struct IconTile: View {
    let systemName: String
    var size: CGFloat = 36
    var tint: Color = .blue

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .glassEffect(.regular.tint(tint.opacity(0.22)), in: .rect(cornerRadius: Tokens.rControl))
    }
}

/// A Liquid Glass panel card.
struct GlassCard<Content: View>: View {
    var padding: CGFloat = Tokens.m
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: Tokens.rPanel))
    }
}

/// A two-line action row with a leading icon tile and hover highlight.
struct MenuActionRow: View {
    let systemName: String
    let title: String
    let subtitle: String
    var tint: Color = .blue
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            RowLabel(systemName: systemName, title: title, subtitle: subtitle, tint: tint)
                .background(RoundedRectangle(cornerRadius: Tokens.rControl)
                    .fill(.primary.opacity(hovering ? 0.08 : 0)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Shared row layout (used by buttons and SettingsLink).
struct RowLabel: View {
    let systemName: String
    let title: String
    let subtitle: String
    var tint: Color = .blue

    var body: some View {
        HStack(spacing: Tokens.m) {
            IconTile(systemName: systemName, tint: tint)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(.primary)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Tokens.xs)
        .padding(.horizontal, Tokens.s)
    }
}
