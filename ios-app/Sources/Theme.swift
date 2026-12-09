import SwiftUI

enum Theme {
  static let background = Color(red: 0.955, green: 0.965, blue: 0.985)
  static let card = Color.white
  static let ink = Color(red: 0.09, green: 0.13, blue: 0.20)
  static let secondary = Color(red: 0.42, green: 0.47, blue: 0.55)
  static let accent = Color(red: 0.16, green: 0.36, blue: 0.92)
  static let blue = Color(red: 0.16, green: 0.36, blue: 0.92)
  static let accentSoft = Color(red: 0.90, green: 0.94, blue: 1.0)
  static let teal = Color(red: 0.10, green: 0.68, blue: 0.62)
  static let orange = Color(red: 0.98, green: 0.60, blue: 0.18)
  static let red = Color(red: 0.86, green: 0.28, blue: 0.30)
  static let line = Color.black.opacity(0.06)
  static let muted = Color(red: 0.95, green: 0.96, blue: 0.98)

  static let heroGradient = LinearGradient(
    colors: [
      Color(red: 0.12, green: 0.25, blue: 0.55),
      Color(red: 0.18, green: 0.42, blue: 0.88),
      Color(red: 0.36, green: 0.62, blue: 0.96),
    ],
    startPoint: .topLeading,
    endPoint: .bottomTrailing
  )

  static let warmGradient = LinearGradient(
    colors: [Color(red: 1.0, green: 0.72, blue: 0.36), Color(red: 0.96, green: 0.45, blue: 0.28)],
    startPoint: .topLeading,
    endPoint: .bottomTrailing
  )
}

struct CardBackground: ViewModifier {
  var radius: CGFloat = 20

  func body(content: Content) -> some View {
    content
      .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: radius, style: .continuous)
          .stroke(Theme.line, lineWidth: 1)
      )
      .shadow(color: Color.black.opacity(0.045), radius: 12, x: 0, y: 5)
  }
}

extension View {
  func cardBackground(radius: CGFloat = 20) -> some View {
    modifier(CardBackground(radius: radius))
  }
}

struct StatusChip: View {
  let text: String
  let color: Color

  var body: some View {
    Text(text)
      .font(.caption2.weight(.semibold))
      .foregroundColor(color)
      .padding(.horizontal, 8)
      .padding(.vertical, 4)
      .background(color.opacity(0.12), in: Capsule())
  }
}
