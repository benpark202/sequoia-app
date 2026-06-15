import SwiftUI

struct WeatherConditionsPill: View {
    let snapshot: WeatherService.Snapshot

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: snapshot.symbolName)
                .font(.system(size: 13, weight: .medium))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(glyphColor)

            Text(snapshot.temperatureText)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Capsule())
        .weatherGlass()
        .overlay(
            Capsule()
                .strokeBorder(.white.opacity(0.55), lineWidth: 1)
                .blendMode(.overlay)
        )
        .shadow(color: .black.opacity(0.14), radius: 10, x: 0, y: 4)
        .accessibilityLabel(snapshot.accessibilityLabel)
    }

    private var glyphColor: Color {
        switch snapshot.symbolName {
        case "cloud.bolt.rain.fill":
            return .indigo
        case "cloud.rain.fill":
            return .blue
        case "cloud.snow.fill":
            return .cyan
        case "cloud.fog.fill":
            return .gray
        case "wind":
            return .teal
        case "sun.max.fill":
            return .yellow
        case "cloud.sun.fill", "cloud.moon.fill":
            return .gray
        case "cloud.fill":
            return .gray
        default:
            return .gray
        }
    }
}

private extension View {
    @ViewBuilder
    func weatherGlass() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
        }
    }
}
