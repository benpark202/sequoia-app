//
//  ContentView.swift
//  eco-app
//
//  Created by Ben Park on 5/5/26.
//

import SwiftUI
import MapKit
import CoreLocation
import UIKit
import FoundationModels
import ImageIO

enum EndangermentRating: String, Decodable, CaseIterable {
    case leastConcern = "Least Concern"
    case nearThreatened = "Near Threatened"
    case vulnerable = "Vulnerable"
    case endangered = "Endangered"
    case criticallyEndangered = "Critically Endangered"
    case extinctInWild = "Extinct in the Wild"
    case extinct = "Extinct"

    var abbreviation: String {
        switch self {
        case .leastConcern: return "LC"
        case .nearThreatened: return "NT"
        case .vulnerable: return "VU"
        case .endangered: return "EN"
        case .criticallyEndangered: return "CR"
        case .extinctInWild: return "EW"
        case .extinct: return "EX"
        }
    }

    var color: Color {
        switch self {
        case .leastConcern: return Color(red: 0.22, green: 0.70, blue: 0.29)
        case .nearThreatened: return Color(red: 0.55, green: 0.76, blue: 0.29)
        case .vulnerable: return Color(red: 0.95, green: 0.77, blue: 0.06)
        case .endangered: return Color(red: 0.97, green: 0.50, blue: 0.09)
        case .criticallyEndangered: return Color(red: 0.91, green: 0.18, blue: 0.18)
        case .extinctInWild: return Color(red: 0.55, green: 0.09, blue: 0.45)
        case .extinct: return Color(red: 0.40, green: 0.40, blue: 0.40)
        }
    }

    var severityRank: Int {
        switch self {
        case .extinct: return 6
        case .extinctInWild: return 5
        case .criticallyEndangered: return 4
        case .endangered: return 3
        case .vulnerable: return 2
        case .nearThreatened: return 1
        case .leastConcern: return 0
        }
    }

    var isAtRisk: Bool {
        self != .leastConcern
    }
}

struct Species: Identifiable {
    let id = UUID()
    let name: String
    let imageUrl: String?
}

struct Location: Identifiable {
    let id = UUID()
    let name: String
    let coordinate: CLLocationCoordinate2D
    let bannerColors: [Color]
    let icon: String
    let bannerUrl: String?
    let bannerAssetName: String?
    let description: String?
    let threats: [ParkThreat]
    let species: [Species]

    init(name: String, coordinate: CLLocationCoordinate2D, bannerColors: [Color], icon: String, bannerUrl: String? = nil, bannerAssetName: String? = nil, description: String? = nil, threats: [ParkThreat] = [], species: [Species] = []) {
        self.name = name
        self.coordinate = coordinate
        self.bannerColors = bannerColors
        self.icon = icon
        self.bannerUrl = bannerUrl
        self.bannerAssetName = bannerAssetName
        self.description = description
        self.threats = threats
        self.species = species
    }
}

struct ParkThreat: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let summary: String
}

struct ParkProfileItem: Identifiable, Hashable {
    var id: String { label }
    let label: String
    let value: String
    let symbol: String
    let imageUrl: String?

    init(label: String, value: String, symbol: String, imageUrl: String? = nil) {
        self.label = label
        self.value = value
        self.symbol = symbol
        self.imageUrl = imageUrl
    }
}

private struct BottomRoundedRectangle: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [.bottomLeft, .bottomRight],
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

private struct BannerRoundedRectangle: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [.topRight, .bottomLeft, .bottomRight],
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

private struct RoundedCornersShape: Shape {
    let corners: UIRectCorner
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

struct LocationDetailSheet: View {
    let location: Location
    @State private var weatherSnapshot: WeatherService.Snapshot?
    @State private var showFoodWeb = false
    @State private var showFullScreenMap = false
    @State private var cityStateSubtitle: String?
    @State private var liveThreatAssessments: [String: IUCNRedListService.AssessmentSummary] = [:]
    @State private var isThreatAssessmentsLoading = false
    @State private var didAttemptThreatAssessmentsLoad = false
    private let model = SystemLanguageModel.default
    private static let cardCornerRadius: CGFloat = 24

    private var gradientBanner: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: location.icon)
                .font(.system(size: 64))
                .foregroundStyle(.secondary.opacity(0.75))
        }
    }

    @ViewBuilder
    private func bannerImage() -> some View {
        Group {
            if let assetName = location.bannerAssetName {
                Image(assetName)
                    .resizable()
                    .scaledToFill()
            } else if let urlString = location.bannerUrl, let url = URL(string: urlString) {
                CachedRemoteImage(
                    url: url,
                    maxPixelDimension: 420,
                    content: { image in
                        image
                            .resizable()
                            .scaledToFill()
                    },
                    placeholder: {
                        gradientBanner
                    }
                )
            } else {
                gradientBanner
            }
        }
    }

    private var banner: some View {
        GeometryReader { proxy in
            let panelHeight = Self.bannerTitlePanelHeight(
                bannerWidth: proxy.size.width,
                title: displayTitle(for: location.name),
                subtitle: cityStateSubtitle
            )

            ZStack(alignment: .bottomLeading) {
                bannerImage()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                    .clipShape(BannerRoundedRectangle(radius: 48))

                Rectangle()
                    .fill(Color(.systemBackground))
                    .frame(height: panelHeight)

                VStack(alignment: .leading, spacing: 8) {
                    MarqueeText(
                        text: displayTitle(for: location.name),
                        font: .title.weight(.medium),
                        restingAlignment: .leading
                    )
                    .foregroundStyle(.primary)

                    if let cityStateSubtitle {
                        Text(cityStateSubtitle)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundStyle(.secondary)
                            .padding(.top, 1)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 22)
            }
        }
        .frame(height: 410)
    }

    private func displayTitle(for name: String) -> String {
        name.replacingOccurrences(of: " National Park", with: "")
    }

    private static let bannerTitleHorizontalPadding: CGFloat = 20
    private static let bannerTitleBottomPadding: CGFloat = 22
    private static let bannerTitleExtraBreathingRoom: CGFloat = 20

    private static func bannerTitlePanelHeight(
        bannerWidth: CGFloat,
        title: String,
        subtitle: String?
    ) -> CGFloat {
        let titleWidth = max(0, bannerWidth - (bannerTitleHorizontalPadding * 2))
        let titleHeight = ceil(UIFont.preferredFont(forTextStyle: .title1).lineHeight)

        let subtitleHeight: CGFloat
        let subtitleSpacing: CGFloat
        if let subtitle {
            let subtitleRect = (subtitle as NSString).boundingRect(
                with: CGSize(width: titleWidth, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: UIFont.preferredFont(forTextStyle: .subheadline)],
                context: nil
            )
            subtitleHeight = ceil(subtitleRect.height)
            subtitleSpacing = 4
        } else {
            subtitleHeight = 0
            subtitleSpacing = 0
        }

        let contentHeight = titleHeight + subtitleSpacing + subtitleHeight
        let neededHeight = contentHeight + bannerTitleBottomPadding + bannerTitleExtraBreathingRoom

        return max(108, neededHeight)
    }

    private var speciesSection: some View {
        let previewSpecies = Array(location.species.prefix(5))

        return VStack(alignment: .leading, spacing: 12) {
            Text("Species")
                .font(.title3)
                .fontWeight(.medium)
                .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(previewSpecies) { species in
                        Button {
                            selectedSpecies = species
                        } label: {
                            VStack(spacing: 8) {
                                Group {
                                    if let urlString = species.imageUrl, let url = URL(string: urlString) {
                                        CachedCircleRemoteImage(
                                            url: url,
                                            maxPixelDimension: 96,
                                            fallback: AnyView(Color(.systemGray5))
                                        )
                                    } else {
                                        Color(.systemGray5)
                                    }
                                }
                                .frame(width: 96, height: 96)
                                .clipShape(Circle())

                                Text(species.name)
                                    .font(.caption)
                                    .multilineTextAlignment(.center)
                                    .frame(width: 96)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        showFoodWeb = true
                    } label: {
                        VStack(spacing: 8) {
                            CyclingFoodWebGlyphView()
                            .frame(width: 96, height: 96)

                            Text("Food web")
                                .font(.caption)
                                .multilineTextAlignment(.center)
                                .frame(width: 96)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private var parkContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                banner

                VStack(alignment: .leading, spacing: 8) {
                    if let description = location.description {
                        Text(description)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .padding(.top, 4)
                    }

                    let profileItems = parkProfileItems(for: location.name)
                    if !profileItems.isEmpty {
                        parkProfileSection(profileItems)
                            .padding(.top, 16)
                    }

                    Button {
                        showFullScreenMap = true
                    } label: {
                        Map(initialPosition: .region(MKCoordinateRegion(
                            center: location.coordinate,
                            span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)
                        ))) {
                            Marker(location.name, coordinate: location.coordinate)
                        }
                        .frame(height: 218)
                        .frame(height: 200, alignment: .top)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: Self.cardCornerRadius, style: .continuous))
                        .overlay(alignment: .bottomLeading) {
                            if let weatherSnapshot {
                                WeatherConditionsPill(snapshot: weatherSnapshot)
                                    .padding(.leading, 12)
                                    .padding(.bottom, 12)
                            }
                        }
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .padding(10)
                                .background(.regularMaterial, in: Circle())
                                .padding(12)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 20)

                    VStack(alignment: .leading, spacing: 8) {
                        Label("Fun Fact", systemImage: "lightbulb.fill")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.secondary)

                        if isFunFactLoading && funFact.isEmpty {
                            ThinkingView()
                        } else {
                            Text(funFact)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.cardCornerRadius, style: .continuous))
                    .padding(.top, 16)

                    if !location.species.isEmpty {
                        speciesSection
                            .padding(.top, 42)
                            .padding(.horizontal, -20)
                    }
                }
                .padding(.top, 28)
                .padding(.bottom)
                .padding(.horizontal, 20)
            }
        }
        .ignoresSafeArea(edges: .top)
    }

    private func parkProfileSection(_ items: [ParkProfileItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Park Profile", systemImage: "globe.americas.fill")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Divider()
                            .opacity(0.35)
                    }

                    HStack(alignment: .top, spacing: 12) {
                        profileLeadingView(for: item)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.label)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundStyle(.primary)

                            Text(item.value)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.cardCornerRadius, style: .continuous))
    }

    private var threatSummary: some View {
        let atRiskCount = liveThreatItems.count
        let parkThreatCount = location.threats.count

        return HStack(spacing: 12) {
            threatWidget(
                title: "\(atRiskCount)",
                subtitle: "At-risk species",
                symbol: "exclamationmark.triangle.fill",
                gradient: [
                    Color(red: 0.99, green: 0.88, blue: 0.90),
                    Color(red: 0.95, green: 0.71, blue: 0.74),
                    Color(red: 0.89, green: 0.34, blue: 0.38)
                ],
                tint: Color(red: 0.81, green: 0.18, blue: 0.21)
            )
            threatWidget(
                title: "\(parkThreatCount)",
                subtitle: "Park threats",
                symbol: "leaf.fill",
                gradient: [
                    Color(red: 0.90, green: 0.97, blue: 0.91),
                    Color(red: 0.77, green: 0.92, blue: 0.79),
                    Color(red: 0.43, green: 0.78, blue: 0.51)
                ],
                tint: Color(red: 0.17, green: 0.61, blue: 0.26)
            )
        }
    }

    @ViewBuilder
    private func profileLeadingView(for item: ParkProfileItem) -> some View {
        if let imageUrl = item.imageUrl, let url = URL(string: imageUrl) {
            CachedRemoteImage(
                url: url,
                maxPixelDimension: 120,
                content: { image in
                    image
                        .resizable()
                        .scaledToFill()
                },
                placeholder: {
                    Color(.systemGray5)
                }
            )
            .frame(width: 28, height: 28)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.65), lineWidth: 1))
            .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
            .padding(.top, 2)
        } else {
            Image(systemName: item.symbol)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 18)
                .padding(.top, 2)
        }
    }

    private var threatLoadingView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                ProgressView()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Threats")
                        .font(.title3)
                        .fontWeight(.medium)
                    Text("Loading conservation ratings...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
        )
    }

    private func threatWidget(
        title: String,
        subtitle: String,
        symbol: String,
        gradient: [Color],
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.95))
                .frame(width: 28, height: 28)
                .background(.white.opacity(0.18), in: Circle())

            Text(title)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)

            Text(subtitle)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.white.opacity(0.82))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .frame(minHeight: 116)
        .background(
            LinearGradient(
                colors: gradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.white.opacity(0.30), lineWidth: 1)
        )
        .shadow(color: tint.opacity(0.18), radius: 14, x: 0, y: 8)
    }

    private var threatsContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("\(location.name) Threats")
                    .font(.largeTitle)
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if isThreatAssessmentsLoading || !didAttemptThreatAssessmentsLoad {
                    threatLoadingView
                } else {
                    threatSummary

                    if !location.threats.isEmpty {
                        parkThreatsSection
                    }

                    if liveThreatItems.isEmpty {
                        noThreatsView
                    } else {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("At-Risk Species")
                                .font(.title3)
                                .fontWeight(.medium)
                                .padding(.top, 15)
                                .padding(.horizontal, 4)

                            LazyVStack(spacing: 14) {
                                ForEach(liveThreatItems) { item in
                                    ThreatSpeciesCard(
                                        item: item,
                                        locationColors: location.bannerColors,
                                        threatSummary: threatInsight(for: item)
                                    ) {
                                        selectedSpecies = item.species
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.cardCornerRadius, style: .continuous))
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 24)
        }
    }

    private var parkThreatsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Park Threats")
                .font(.title3)
                .fontWeight(.medium)
                .padding(.top, 15)
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 12) {
                ForEach(location.threats) { threat in
                    ParkThreatCard(
                        threat: threat,
                        location: location
                    )
                }
            }
        }
    }

    private var noThreatsView: some View {
        VStack(spacing: 14) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(Color.green)

            Text("No species flagged in the local lookup")
                .font(.headline)

            Text("This means the current dataset does not mark any listed species as Near Threatened or higher. It is not a full field survey.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    @State private var selectedSpecies: Species? = nil
    @State private var showAIChat = false
    @State private var funFact: String = ""
    @State private var isFunFactLoading = false
    @State private var threatInsights: [String: String] = [:]
    @Environment(\.dismiss) private var dismiss

    private var liveThreatItems: [ThreatItem] {
        location.species.compactMap { species in
            guard let summary = liveThreatAssessments[species.name],
                  let rating = summary.endangermentRating,
                  rating.isAtRisk else {
                return nil
            }

            return ThreatItem(
                species: species,
                rating: rating
            )
        }
        .sorted {
            if $0.rating.severityRank == $1.rating.severityRank {
                return $0.species.name < $1.species.name
            }
            return $0.rating.severityRank > $1.rating.severityRank
        }
    }

    @MainActor
    private func loadFunFact() async {
        isFunFactLoading = true
        defer { isFunFactLoading = false }

        guard case .available = model.availability else {
            funFact = "\(location.name) is one of America's most treasured natural landmarks."
            return
        }

        do {
            let session = LanguageModelSession(instructions: "You are a concise nature guide. Respond with a single fun fact in one or two sentences. No preamble, no labels, just the fact.")
            let result = try await session.respond(to: "Give me a random fun fact about \(location.name).")
            funFact = result.content
        } catch {
            funFact = "\(location.name) is one of America's most treasured natural landmarks."
        }
    }

    var body: some View {
        NavigationStack {
            TabView {
                Tab {
                    parkContent
                } label: {
                    Label {
                        Text("Park")
                            .fontWidth(.expanded)
                    } icon: {
                        Image(systemName: "tree")
                    }
                }
                Tab {
                    threatsContent
                } label: {
                    Label {
                        Text("Threats")
                            .fontWidth(.expanded)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Label("Close", systemImage: "xmark")
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ShareLink(item: location.name)
                    Button("Ask AI", systemImage: "sparkles") {
                        showAIChat = true
                    }
                } label: {
                    Label("Actions", systemImage: "ellipsis.circle")
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .fontWidth(.expanded)
        .task(id: weatherTaskID) { await loadWeather() }
        .task(id: location.coordinate.latitude) { await loadCityStateSubtitle() }
        .task { await loadFunFact() }
        .task(id: threatAssessmentTaskID) { await loadThreatAssessments() }
        .sheet(item: $selectedSpecies) { species in
            SpeciesDetailSheet(species: species, locationColors: location.bannerColors)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showAIChat) {
            ParkAIChatSheet(
                location: location,
                cityStateSubtitle: cityStateSubtitle,
                weatherSnapshot: weatherSnapshot,
                contextSummary: parkAIContext
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $showFullScreenMap) {
            LocationMapFullScreen(location: location, weatherSnapshot: weatherSnapshot)
        }
        .fullScreenCover(isPresented: $showFoodWeb) {
            FoodWebSheet(location: location, isPresented: $showFoodWeb)
                .ignoresSafeArea()
        }
    }

    private var weatherTaskID: String {
        "\(location.coordinate.latitude),\(location.coordinate.longitude)"
    }

    @MainActor
    private func loadWeather() async {
        weatherSnapshot = await WeatherService.shared.currentConditions(for: location.coordinate)
    }

    private var parkAIContext: String {
        var parts: [String] = ["The user is viewing \(location.name)."]

        if let cityStateSubtitle {
            parts.append("Location subtitle: \(cityStateSubtitle).")
        }

        if let description = location.description {
            parts.append("Overview: \(description)")
        }

        let profileItems = parkProfileItems(for: location.name)
        if !profileItems.isEmpty {
            let profileText = profileItems.map { "\($0.label): \($0.value)" }.joined(separator: "; ")
            parts.append("Park profile: \(profileText).")
        }

        if !location.threats.isEmpty {
            let threatText = location.threats.map { "\($0.title): \($0.summary)" }.joined(separator: "; ")
            parts.append("Known park threats: \(threatText).")
        }

        if !location.species.isEmpty {
            parts.append("Species in this park: \(location.species.map(\.name).joined(separator: ", ")).")
        }

        if !liveThreatItems.isEmpty {
            parts.append("At-risk species present: \(liveThreatItems.map { "\($0.species.name) (\($0.rating.rawValue))" }.joined(separator: ", ")).")
        }

        if let weatherSnapshot {
            parts.append("Current weather near the park: \(weatherSnapshot.accessibilityLabel).")
        }

        return parts.joined(separator: " ")
    }

    @MainActor
    private func loadCityStateSubtitle() async {
        guard #available(iOS 26.0, *),
              let request = MKReverseGeocodingRequest(
                location: CLLocation(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
              ) else {
            cityStateSubtitle = nil
            return
        }

        let addressRepresentations = try? await request.mapItems.first?.addressRepresentations
        cityStateSubtitle = addressRepresentations?.cityWithContext ?? addressRepresentations?.cityName
    }

    private var threatAssessmentTaskID: String {
        location.species.map(\.name).joined(separator: "|")
    }

    private func loadThreatAssessments() async {
        await MainActor.run {
            isThreatAssessmentsLoading = true
            didAttemptThreatAssessmentsLoad = false
        }

        var loaded: [String: IUCNRedListService.AssessmentSummary] = [:]
        for species in location.species {
            if let summary = await IUCNRedListService.shared.assessment(for: species.name) {
                loaded[species.name] = summary
            }
        }

        await MainActor.run {
            liveThreatAssessments = loaded
            isThreatAssessmentsLoading = false
            didAttemptThreatAssessmentsLoad = true
        }

        await loadThreatInsights()
    }

    private func loadThreatInsights() async {
        let items = await MainActor.run { liveThreatItems }

        await MainActor.run {
            threatInsights = [:]
        }

        guard !items.isEmpty else {
            return
        }

        if case .available = model.availability {
            let session = LanguageModelSession(instructions: """
                You are a conservation educator.
                Write one short sentence, under 20 words.
                Explain the main threats driving the species toward decline.
                Do not describe the species itself.
                Focus on pressures such as habitat loss, fragmentation, poisoning, bycatch, collisions, invasive species, disease, drought, fire regime change, water management, prey decline, or human disturbance only if relevant.
                No labels, no bullets, no preamble.
                """)

            var generated: [String: String] = [:]
            for item in items {
                generated[item.species.name] = await generateThreatInsight(for: item, using: session)
                await MainActor.run {
                    threatInsights = generated
                }
            }
        } else {
            let fallback = Dictionary(uniqueKeysWithValues: items.map { item in
                (item.species.name, fallbackThreatInsight(for: item))
            })
            await MainActor.run {
                threatInsights = fallback
            }
        }
    }

    private func generateThreatInsight(
        for item: ThreatItem,
        using session: LanguageModelSession
    ) async -> String {
        let context = """
        Species: \(item.species.name)
        Conservation status: \(item.rating.rawValue)
        Reference context: \(speciesInfoMap[item.species.name]?.description ?? "No additional context available.")
        """

        do {
            let result = try await session.respond(to: context)
            return normalizeThreatInsight(result.content)
        } catch {
            return fallbackThreatInsight(for: item)
        }
    }

    private func normalizeThreatInsight(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Likely pressures include habitat change and human disturbance." : trimmed
    }

    private func threatInsight(for item: ThreatItem) -> String {
        threatInsights[item.species.name] ?? fallbackThreatInsight(for: item)
    }

    private func fallbackThreatInsight(for item: ThreatItem) -> String {
        if let speciesSpecific = speciesThreatHint(for: item.species.name) {
            return speciesSpecific
        }

        switch item.rating {
        case .criticallyEndangered, .endangered:
            return "Major pressures include habitat loss, disturbance, and small-population stress."
        case .vulnerable, .nearThreatened:
            return "Likely pressures include habitat fragmentation, resource decline, and repeated disturbance."
        default:
            return "Likely pressures include habitat change and cumulative human disturbance."
        }
    }

    private func speciesThreatHint(for speciesName: String) -> String? {
        switch speciesName {
        case "California Condor":
            return "Lead poisoning, carcass contamination, power lines, and human disturbance remain major threats."
        case "Desert Tortoise":
            return "Road mortality, habitat loss, disease, and off-road vehicle damage are key pressures."
        case "Blue Whale":
            return "Ship strikes, fishing-gear entanglement, and shifting prey caused by warming oceans are major threats."
        case "Island Fox":
            return "Disease, predation by introduced animals, and small-island habitat pressure threaten recovery."
        case "California Spotted Owl":
            return "Old-growth forest loss, wildfire, and fragmentation reduce nesting and hunting habitat."
        case "Gila Monster":
            return "Habitat loss, road mortality, and illegal collection are the main pressures."
        case "Lahontan Cutthroat Trout":
            return "Water diversion, warmer streams, habitat fragmentation, and introduced fish strain populations."
        case "Tricolored Blackbird":
            return "Wetland loss, agricultural conversion, and colony disturbance reduce breeding success."
        case "Least Sandpiper", "Western Sandpiper", "Dunlin", "Long-billed Dowitcher", "Marbled Godwit", "Killdeer":
            return "Wetland loss, shoreline disturbance, and changing water levels reduce feeding and nesting areas."
        case "Evening Grosbeak", "Pinyon Jay", "Black Swift", "Horned Grebe", "Yellow-billed Loon":
            return "Habitat loss, climate stress, and disturbance are common pressures on this species."
        default:
            return nil
        }
    }

}

private struct LocationMapFullScreen: View {
    let location: Location
    let weatherSnapshot: WeatherService.Snapshot?

    @Environment(\.dismiss) private var dismiss
    @State private var mapPosition: MapCameraPosition

    init(location: Location, weatherSnapshot: WeatherService.Snapshot?) {
        self.location = location
        self.weatherSnapshot = weatherSnapshot
        _mapPosition = State(initialValue: .camera(Self.cameraPosition(for: location.coordinate)))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Map(position: $mapPosition) {
                Marker(location.name, coordinate: location.coordinate)
            }
            .mapStyle(.imagery(elevation: .realistic))
            .ignoresSafeArea()

            LinearGradient(
                colors: [
                    Color.black.opacity(0.42),
                    Color.black.opacity(0.08),
                    .clear,
                ],
                startPoint: .top,
                endPoint: .center
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            HStack(alignment: .top) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline.weight(.medium))
                        .frame(width: 44, height: 44)
                        .foregroundStyle(.primary)
                        .background(.regularMaterial, in: Circle())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 10) {
                    if let weatherSnapshot {
                        WeatherConditionsPill(snapshot: weatherSnapshot)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .onAppear {
                mapPosition = .camera(Self.cameraPosition(for: location.coordinate))
            }

            VStack {
                Spacer(minLength: 0)

                MarqueeText(
                    text: location.name,
                    font: .system(size: 21, weight: .medium, design: .default)
                )
                    .padding(.horizontal, 20)
                    .padding(.vertical, 13)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                    .padding(.bottom, 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 24)
        }
        .fontWidth(.expanded)
    }

    private static func cameraPosition(for coordinate: CLLocationCoordinate2D) -> MapCamera {
        MapCamera(
            centerCoordinate: coordinate,
            distance: 6_000,
            heading: 25,
            pitch: 62
        )
    }
}

private struct MarqueeText: View {
    let text: String
    let font: Font
    var restingAlignment: Alignment = .center

    @State private var textWidth: CGFloat = 0
    @State private var availableWidth: CGFloat = 0
    @State private var offset: CGFloat = 0

    private let spacing: CGFloat = 28

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width

            Group {
                if textWidth > 0, availableWidth > 0, textWidth > availableWidth {
                    HStack(spacing: spacing) {
                        title
                        title
                    }
                    .offset(x: offset)
                    .frame(width: width, alignment: .leading)
                    .clipped()
                    .onAppear { startMarquee() }
                    .onChange(of: textWidth) { _, _ in startMarquee() }
                    .onChange(of: availableWidth) { _, _ in startMarquee() }
                } else {
                    title
                        .frame(width: width, alignment: restingAlignment)
                }
            }
            .onAppear {
                availableWidth = width
            }
            .onChange(of: width) { _, newWidth in
                availableWidth = newWidth
            }
        }
        .frame(height: 28)
    }

    private var title: some View {
        Text(text)
            .font(font)
            .foregroundStyle(.primary)
            .lineLimit(1)
            .minimumScaleFactor(1)
            .fixedSize(horizontal: true, vertical: false)
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { textWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, newWidth in
                            textWidth = newWidth
                        }
                }
            )
    }

    private func startMarquee() {
        guard textWidth > availableWidth, availableWidth > 0 else {
            offset = 0
            return
        }

        offset = 0
        withAnimation(.linear(duration: max(6, Double(textWidth) / 18)).repeatForever(autoreverses: false)) {
            offset = -(textWidth + spacing)
        }
    }
}

private struct ThreatSpeciesCard: View {
    let item: ThreatItem
    let locationColors: [Color]
    let threatSummary: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 14) {
                speciesThumbnail

                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top) {
                        Text(item.species.name)
                            .font(.headline)
                            .fontWeight(.medium)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        ThreatRatingPill(rating: item.rating)
                    }

                    Text(threatSummary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var speciesThumbnail: some View {
        Group {
            if let urlString = item.species.imageUrl, let url = URL(string: urlString) {
                CachedCircleRemoteImage(
                    url: url,
                    maxPixelDimension: 96,
                    fallback: AnyView(
                        LinearGradient(
                            colors: locationColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
            } else {
                LinearGradient(
                    colors: locationColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .frame(width: 72, height: 72)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct ParkThreatCard: View {
    let threat: ParkThreat
    let location: Location

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            threatThumbnail

            VStack(alignment: .leading, spacing: 4) {
                Text(threat.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)

                Text(threat.summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var threatThumbnail: some View {
        Group {
            if let url = threatThumbnailURL {
                CachedRemoteImage(
                    url: url,
                    maxPixelDimension: 96,
                    content: { image in
                        image
                            .resizable()
                            .scaledToFill()
                    },
                    placeholder: {
                        threatThumbnailFallback
                    }
                )
            } else {
                threatThumbnailFallback
            }
        }
        .frame(width: 72, height: 72)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var threatThumbnailFallback: some View {
        ZStack {
            LinearGradient(
                colors: location.bannerColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
        }
    }

    private var threatThumbnailURL: URL? {
        let key = "\(threat.title) \(threat.summary)".lowercased()

        let urlString: String? = {
            switch true {
            case key.contains("wildfire"),
                 key.contains("fire suppression"),
                 key.contains("megafire"),
                 key.contains("fire regime"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Wildfire%20Smoke%20-%2052958907889.jpg"
            case key.contains("snowpack"),
                 key.contains("pika"),
                 key.contains("climate change"),
                 key.contains("drying climate"),
                 key.contains("heat"),
                 key.contains("drought"):
                let candidates = key.contains("snowpack") || key.contains("pika")
                    ? [
                        "https://commons.wikimedia.org/wiki/Special:FilePath/Western%20Mountain%20Snow%20Melts%20Fast%20and%20Early%20%28154484%20-%20526%20lrg%29.jpg",
                        "https://commons.wikimedia.org/wiki/Special:FilePath/Whitebark%20Pine%20Forest%20%2827627405807%29.jpg"
                    ]
                    : [
                        "https://commons.wikimedia.org/wiki/Special:FilePath/Drought%20Along%20the%20Colorado%20River%20%28MODIS%202021-09-29%29.jpg",
                        "https://commons.wikimedia.org/wiki/Special:FilePath/Drought%20or%20dried%20out.jpg"
                    ]
                return Self.pickURL(from: candidates, key: key)
            case key.contains("nitrogen"),
                 key.contains("acid deposition"),
                 key.contains("acidification"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Acid%20rain%20woods1.JPG"
            case key.contains("ozone"),
                 key.contains("air quality"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/SmogNY.jpg"
            case key.contains("whitebark"),
                 key.contains("bark beetle"),
                 key.contains("forest decline"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Mountain%20Pine%20Beetle%20Damage%20%2816612752984%29.jpg"
            case key.contains("condor"),
                 key.contains("lead poisoning"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/California-condor.jpg"
            case key.contains("feral pig"),
                 key.contains("feral pigs"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Invasive%20feral%20hog%20%28Sus%20scrofa%29%20%28a490824e-4414-4c1b-acca-dc408702c978%29.JPG"
            case key.contains("pollution"),
                 key.contains("marine debris"),
                 key.contains("runoff"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Plastic%20pollution%20in%20the%20ocean.jpg"
            case key.contains("marine invasive"),
                 key.contains("kelp"),
                 key.contains("ocean warming"),
                 key.contains("marine heat"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Monterey%20Bay%20Aquarium%20kelp%20forest.jpg"
            case key.contains("invasive plant"),
                 key.contains("invasive species"),
                 key.contains("invasives"),
                 key.contains("invasive grass"):
                let candidates = [
                    "https://commons.wikimedia.org/wiki/Special:FilePath/Invasive%20Species%20Plant%20Invaders%20%286033823490%29.png",
                    "https://commons.wikimedia.org/wiki/Special:FilePath/Yellow%20star%20thistle.jpg",
                    "https://commons.wikimedia.org/wiki/Special:FilePath/Cheatgrass%20%2829352159098%29.jpg"
                ]
                return Self.pickURL(from: candidates, key: key)
            case key.contains("chytrid"),
                 key.contains("frog collapse"),
                 key.contains("non-native trout"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Chytridiomycosis%20in%20Rana%20muscosa.png"
            case key.contains("sea star"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/GRNMS%20-%20sea%20star%20closeup%20%2827208954686%29.jpg"
            case key.contains("joshua tree"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/In%20Joshua%20Tree%20National%20Park.jpg"
            case key.contains("pollinat"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Bee%20Pollinating%20%2850514202696%29.png"
            case key.contains("flood"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Flash%20flood%20in%20the%20Death%20Valley%20National%20Park.jpg"
            case key.contains("groundwater"),
                 key.contains("spring"),
                 key.contains("riparian"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Pego%20do%20Altar%20reservoir%20riverbed%20exposed%20during%20a%20severe%20drought%2C%20Santa%20Susana%2C%20Portugal%20%28PPL1-Corrected%29%20julesvernex2.jpg"
            case key.contains("feral animals"):
                return "https://commons.wikimedia.org/wiki/Special:FilePath/Invasive%20feral%20hog%20%28Sus%20scrofa%29%20%28a490824e-4414-4c1b-acca-dc408702c978%29.JPG"
            default:
                return nil
            }
        }()

        guard let urlString, let url = URL(string: urlString) else {
            return nil
        }
        return url
    }

    private static func pickURL(from candidates: [String], key: String) -> String? {
        guard !candidates.isEmpty else { return nil }
        let index = stableImageIndex(for: key, count: candidates.count)
        return candidates[index]
    }

    private static func stableImageIndex(for key: String, count: Int) -> Int {
        guard count > 0 else { return 0 }

        var hash: UInt64 = 1469598103934665603
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }

        return Int(hash % UInt64(count))
    }
}

private struct ThreatRatingPill: View {
    let rating: EndangermentRating

    var body: some View {
        Text(rating.abbreviation)
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(rating.color, in: Capsule())
    }
}

private struct ThinkingView: View {
    @State private var phase: CGFloat = -0.3

    var body: some View {
        Text("Thinking…")
            .font(.subheadline)
            .fontWidth(.expanded)
            .foregroundStyle(
                LinearGradient(
                    stops: [
                        .init(color: .secondary, location: min(max(phase - 0.25, 0), 1)),
                        .init(color: .primary, location: min(max(phase, 0), 1)),
                        .init(color: .secondary, location: min(max(phase + 0.25, 0), 1)),
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .onAppear {
                withAnimation(.linear(duration: 1.6).repeatForever(autoreverses: false)) {
                    phase = 1.3
                }
            }
    }
}

private struct FoodWebSheet: View {
    let location: Location
    @Binding var isPresented: Bool

    @State private var zoom: CGFloat = 0.82
    @State private var selectedNodeID: String? = nil
    @State private var revealTree = false
    @State private var graph: FoodWebGraph?
    @State private var isLoadingGraph = true
    @State private var trophicResponse = ""
    @State private var isTrophicLoading = false
    @State private var isTrophicSummaryVisible = false
    @State private var controlMorphExpanded = false
    @State private var suppressNextBackgroundTap = false
    private let model = SystemLanguageModel.default

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(.systemBackground),
                        Color(.systemBackground).opacity(0.96),
                        Color(.systemGray6).opacity(0.7),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                if isLoadingGraph {
                    ProgressView("Loading food web...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else if let graph {
                    ScrollView([.horizontal, .vertical], showsIndicators: false) {
                        FoodWebTreeView(
                            graph: graph,
                            location: location,
                            zoom: $zoom,
                            selectedNodeID: $selectedNodeID,
                            suppressNextBackgroundTap: $suppressNextBackgroundTap,
                            revealTree: revealTree,
                            onZoomIn: {
                                zoom = min(1.6, zoom + 0.12)
                            }
                        )
                        .padding(24)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .transition(.opacity.combined(with: .scale))
                } else {
                    ProgressView("Loading food web...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: 10) {
                    if isTrophicSummaryVisible {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Relationship Summary", systemImage: "sparkles")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundStyle(.secondary)

                            if isTrophicLoading && trophicResponse.isEmpty {
                                HStack(spacing: 10) {
                                    ProgressView()
                                    Text("Summarizing the current relationship...")
                                }
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            } else if trophicResponse.isEmpty {
                                Text("Tap the sparkles button to summarize the highlighted relationship in the food web.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            } else {
                                MarkdownText(text: trophicResponse)
                                    .font(.subheadline)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassEffect(in: .rect(cornerRadius: 28))
                        .padding(.horizontal, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    GlassEffectContainer(spacing: 72) {
                        HStack(spacing: controlMorphExpanded ? 84.0 : -20.0) {
                            HStack(spacing: 8) {
                                zoomButton(systemName: "minus") {
                                    zoom = max(0.6, zoom - 0.12)
                                }

                                Text("\(zoomPercent)%")
                                    .font(.system(size: 17, weight: .medium, design: .rounded))
                                    .foregroundStyle(.primary)
                                    .frame(minWidth: 52)

                                zoomButton(systemName: "plus") {
                                    zoom = min(1.6, zoom + 0.12)
                                }
                            }
                            .padding(8)
                            .glassEffect(.regular.interactive(), in: .capsule)

                            if selectedNode != nil {
                                intelligenceButton
                            }
                        }
                        .animation(.easeOut(duration: 0.32), value: controlMorphExpanded)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .padding(.top, 12)
                .background(.clear)
                .zIndex(20)
                .allowsHitTesting(true)
                .buttonStyle(.plain)
            }
            .safeAreaInset(edge: .top, alignment: .leading) {
                HStack {
                    closeButton
                    Spacer(minLength: 0)
                }
                .padding(.leading, 16)
                .padding(.top, 8)
                .padding(.trailing, 16)
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .onChange(of: selectedNodeID) { _, newValue in
                if newValue == nil {
                    trophicResponse = ""
                    isTrophicSummaryVisible = false
                    controlMorphExpanded = false
                } else {
                    withAnimation(.easeOut(duration: 0.32)) {
                        controlMorphExpanded = true
                    }
                }
            }
            .onAppear {
                revealTree = false
                selectedNodeID = nil
                trophicResponse = ""
                isTrophicSummaryVisible = false
                controlMorphExpanded = false
                isLoadingGraph = true
                graph = nil
                Task(priority: .userInitiated) {
                    let built = FoodWebGraphBuilder.build(for: location)
                    await MainActor.run {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            graph = built
                            isLoadingGraph = false
                        }
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 120_000_000)
                            withAnimation(.spring(response: 0.8, dampingFraction: 0.86)) {
                                revealTree = true
                            }
                        }
                    }
                }
            }
        }
        .fontWidth(.expanded)
        .ignoresSafeArea()
    }

    private var closeButton: some View {
        Button {
            isPresented = false
        } label: {
            Image(systemName: "xmark")
                .font(.headline.weight(.medium))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .zIndex(1000)
    }

    private func zoomButton(
        systemName: String,
        font: Font = .headline.weight(.medium),
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(font)
                .frame(width: 40, height: 40)
                .foregroundStyle(.primary)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private var zoomPercent: Int {
        Int((zoom * 100).rounded())
    }

    private var selectedNode: FoodWebGraphNode? {
        guard let graph, let selectedNodeID else { return nil }
        return graph.nodes.first(where: { $0.id == selectedNodeID })
    }

    private var isModelAvailable: Bool {
        if case .available = model.availability { return true }
        return false
    }

    private var intelligenceButton: some View {
        Button {
            suppressNextBackgroundTap = true
            isTrophicSummaryVisible = true
            Task { await askIntelligence() }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 180_000_000)
                suppressNextBackgroundTap = false
            }
        } label: {
            Image(systemName: isTrophicLoading ? "hourglass" : "sparkles")
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 40, height: 40)
                .contentTransition(.symbolEffect(.replace.magic(fallback: .replace)))
        }
        .padding(12)
        .glassEffect(.regular.interactive(), in: .circle)
        .disabled(isTrophicLoading || selectedNode == nil)
    }

    private func askIntelligence() async {
        guard let graph, let selectedNode else { return }
        guard isModelAvailable else {
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.2)) {
                    trophicResponse = fallbackRelationshipSummary(for: selectedNode, graph: graph)
                }
            }
            return
        }

        let context = relationshipContext(for: selectedNode, graph: graph)
        let prompt = """
        Summarize the highlighted relationship chain in this food web.
        Focus on the selected creature and the directly connected nodes in the highlighted path.
        Explain the energy flow in plain language and keep the answer concise and concrete.

        Context:
        \(context)
        """

        await MainActor.run {
            withAnimation(.easeInOut(duration: 0.2)) {
                isTrophicLoading = true
                isTrophicSummaryVisible = true
                trophicResponse = ""
            }
        }

        defer {
            Task { @MainActor in
                isTrophicLoading = false
            }
        }

        do {
            let session = LanguageModelSession(
                instructions: """
                    You are a concise ecology guide explaining highlighted relationships in a food web.
                    Use the provided highlighted-chain context to explain how energy moves between the
                    connected organisms. Do not add a preamble.
                    """
            )

            let stream = session.streamResponse(to: prompt)
            for try await partial in stream {
                await MainActor.run {
                    withAnimation(.easeIn(duration: 0.15)) {
                        trophicResponse = partial.content
                    }
                }
            }
        } catch {
            await MainActor.run {
                isTrophicSummaryVisible = true
                trophicResponse = fallbackRelationshipSummary(for: selectedNode, graph: graph)
            }
        }
    }

    private func fallbackRelationshipSummary(for selectedNode: FoodWebGraphNode, graph: FoodWebGraph) -> String {
        let nodeByID = Dictionary(uniqueKeysWithValues: graph.nodes.map { ($0.id, $0) })
        let incomingEdges = graph.edges.filter { $0.targetID == selectedNode.id }
        let outgoingEdges = graph.edges.filter { $0.sourceID == selectedNode.id }

        let foodSources = incomingEdges.compactMap { edge -> FoodWebGraphNode? in
            guard let sourceNode = nodeByID[edge.sourceID],
                  sourceNode.trophicLevel.rawValue < selectedNode.trophicLevel.rawValue else {
                return nil
            }
            return sourceNode
        }
        .removeDuplicates(by: { $0.id })

        let consumers = outgoingEdges.compactMap { edge -> FoodWebGraphNode? in
            guard let targetNode = nodeByID[edge.targetID],
                  targetNode.trophicLevel.rawValue > selectedNode.trophicLevel.rawValue else {
                return nil
            }
            return targetNode
        }
        .removeDuplicates(by: { $0.id })

        func names(_ nodes: [FoodWebGraphNode]) -> String {
            let titles = nodes.prefix(3).map(\.title)
            switch titles.count {
            case 0:
                return ""
            case 1:
                return titles[0]
            case 2:
                return "\(titles[0]) and \(titles[1])"
            default:
                return titles.dropLast().joined(separator: ", ") + ", and \(titles.last!)"
            }
        }

        let role: String = {
            switch selectedNode.trophicLevel {
            case .producer: return "producer"
            case .primaryConsumer: return "primary consumer"
            case .secondaryConsumer: return "secondary consumer"
            case .apexPredator: return "apex predator"
            }
        }()

        if !foodSources.isEmpty && !consumers.isEmpty {
            return "\(selectedNode.title) is a \(role). Energy flows from \(names(foodSources)) to \(selectedNode.title), and then to \(names(consumers))."
        }

        if !foodSources.isEmpty {
            return "\(selectedNode.title) is a \(role). It gets energy from \(names(foodSources))."
        }

        if !consumers.isEmpty {
            return "\(selectedNode.title) is a \(role). It passes energy to \(names(consumers))."
        }

        return "\(selectedNode.title) is a \(role), but no highlighted relationships were identified in this food web."
    }

    private func relationshipContext(for selectedNode: FoodWebGraphNode, graph: FoodWebGraph) -> String {
        let nodeByID = Dictionary(uniqueKeysWithValues: graph.nodes.map { ($0.id, $0) })
        let incomingEdges = graph.edges.filter { $0.targetID == selectedNode.id }
        let outgoingEdges = graph.edges.filter { $0.sourceID == selectedNode.id }
        let selectedEdges = graph.edges.filter { edge in
            edge.sourceID == selectedNode.id || edge.targetID == selectedNode.id
        }

        let upstreamNodes = incomingEdges.compactMap { edge -> FoodWebGraphNode? in
            guard let sourceNode = nodeByID[edge.sourceID],
                  sourceNode.trophicLevel.rawValue < selectedNode.trophicLevel.rawValue else {
                return nil
            }
            return sourceNode
        }

        let downstreamNodes = outgoingEdges.compactMap { edge -> FoodWebGraphNode? in
            guard let targetNode = nodeByID[edge.targetID],
                  targetNode.trophicLevel.rawValue > selectedNode.trophicLevel.rawValue else {
                return nil
            }
            return targetNode
        }

        let upstreamNames = upstreamNodes
            .removeDuplicates(by: { $0.id })
            .map { "\($0.title) (\($0.trophicLevel.displayName))" }

        let downstreamNames = downstreamNodes
            .removeDuplicates(by: { $0.id })
            .map { "\($0.title) (\($0.trophicLevel.displayName))" }

        let highlightedChain = highlightedRelationshipChain(
            for: selectedNode,
            graph: graph,
            nodeByID: nodeByID
        )

        var parts = [
            "Selected node: \(selectedNode.title).",
            "Trophic level: \(selectedNode.trophicLevel.displayName)."
        ]

        if highlightedChain.isEmpty {
            parts.append("Highlighted relationship chain: none identified.")
        } else {
            parts.append("Highlighted relationship chain: \(highlightedChain).")
        }

        if upstreamNames.isEmpty {
            parts.append("Upstream connections: none listed.")
        } else {
            parts.append("Upstream connections: \(upstreamNames.joined(separator: ", ")).")
        }

        if downstreamNames.isEmpty {
            parts.append("Downstream connections: none listed.")
        } else {
            parts.append("Downstream connections: \(downstreamNames.joined(separator: ", ")).")
        }

        let connectedNames = selectedEdges.compactMap { edge -> String? in
            if let sourceNode = nodeByID[edge.sourceID], sourceNode.id != selectedNode.id {
                return sourceNode.title
            }
            if let targetNode = nodeByID[edge.targetID], targetNode.id != selectedNode.id {
                return targetNode.title
            }
            return nil
        }.removeDuplicates()

        if !connectedNames.isEmpty {
            parts.append("All highlighted neighbors: \(connectedNames.joined(separator: ", ")).")
        }

        return parts.joined(separator: " ")
    }

    private func highlightedRelationshipChain(
        for selectedNode: FoodWebGraphNode,
        graph: FoodWebGraph,
        nodeByID: [String: FoodWebGraphNode]
    ) -> String {
        let upstreamNodes = graph.edges
            .filter { $0.targetID == selectedNode.id }
            .compactMap { edge -> FoodWebGraphNode? in
                guard let sourceNode = nodeByID[edge.sourceID],
                      sourceNode.trophicLevel.rawValue < selectedNode.trophicLevel.rawValue else {
                    return nil
                }
                return sourceNode
            }
            .removeDuplicates(by: { $0.id })

        let downstreamNodes = graph.edges
            .filter { $0.sourceID == selectedNode.id }
            .compactMap { edge -> FoodWebGraphNode? in
                guard let targetNode = nodeByID[edge.targetID],
                      targetNode.trophicLevel.rawValue > selectedNode.trophicLevel.rawValue else {
                    return nil
                }
                return targetNode
            }
            .removeDuplicates(by: { $0.id })

        if let upstream = upstreamNodes.first, let downstream = downstreamNodes.first {
            return "\(upstream.title) -> \(selectedNode.title) -> \(downstream.title)"
        }

        if let upstream = upstreamNodes.first {
            return "\(upstream.title) -> \(selectedNode.title)"
        }

        if let downstream = downstreamNodes.first {
            return "\(selectedNode.title) -> \(downstream.title)"
        }

        return ""
    }
}

private struct FoodWebTreeView: View {
    let graph: FoodWebGraph
    let location: Location
    @Binding var zoom: CGFloat
    @Binding var selectedNodeID: String?
    @Binding var suppressNextBackgroundTap: Bool
    let revealTree: Bool
    let onZoomIn: () -> Void
    @GestureState private var pinchZoom: CGFloat = 1

    private var selectionState: FoodWebSelectionState? {
        guard let selectedNodeID else { return nil }
        return Self.selectionState(for: selectedNodeID, graph: graph)
    }

    private var labelLayouts: [String: FoodWebLabelLayout] {
        Self.resolveLabelLayouts(for: graph.nodes)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            DotGridBackground()

            ZStack {
                ForEach(graph.edges) { edge in
                    let isHighlighted = selectionState?.connectedEdgeIDs.contains(edge.id) ?? false
                    FoodWebEdgeView(edge: edge, revealTree: revealTree, isHighlighted: isHighlighted)
                        .opacity(edgeOpacity(for: edge, isHighlighted: isHighlighted))
                }

                ForEach(graph.nodes) { node in
                    let isSelected = selectedNodeID == node.id
                    let isHighlighted = selectionState?.connectedNodeIDs.contains(node.id) ?? false
                    FoodWebNodeView(
                        node: node,
                        location: location,
                        labelLayout: labelLayouts[node.id],
                        revealTree: revealTree,
                        isHighlighted: isSelected,
                        interactionOpacity: nodeOpacity(for: node, isHighlighted: isHighlighted),
                        onTap: node.isSpecies ? {
                            toggleSelection(for: node.id)
                        } : nil
                    )
                    .position(node.position)
                }
            }
            .frame(width: graph.size.width, height: graph.size.height, alignment: .topLeading)
        }
        .contentShape(Rectangle())
        .highPriorityGesture(
            TapGesture(count: 2).onEnded {
                onZoomIn()
            }
        )
        .simultaneousGesture(
            MagnificationGesture()
                .updating($pinchZoom) { value, state, _ in
                    state = value
                }
                .onEnded { value in
                    zoom = Self.clampedZoom(zoom * value)
                }
        )
        .simultaneousGesture(
            SpatialTapGesture().onEnded { value in
                handleBackgroundTap(at: value.location)
            }
        )
        .frame(width: graph.size.width, height: graph.size.height, alignment: .topLeading)
        .scaleEffect(zoom * pinchZoom, anchor: .topLeading)
        .frame(
            width: graph.size.width * zoom * pinchZoom,
            height: graph.size.height * zoom * pinchZoom,
            alignment: .topLeading
        )
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: selectedNodeID)
        .animation(.spring(response: 0.45, dampingFraction: 0.9), value: zoom)
    }

    private static let labelRadiusLimit: CGFloat = 80
    private static let labelGap: CGFloat = 12
    private static let labelWidthsByTier: [Int: CGFloat] = [
        0: 148,
        1: 144,
        2: 144,
        3: 144
    ]
    private static let shortenedLabelWidths: [CGFloat] = [144, 132, 120, 108, 96, 84, 72, 64, 56]

    private static func resolveLabelLayouts(for nodes: [FoodWebGraphNode]) -> [String: FoodWebLabelLayout] {
        let orderedNodes = nodes.sorted {
            if $0.tier == $1.tier { return $0.position.x < $1.position.x }
            return $0.tier < $1.tier
        }

        let initialLayouts: [(String, FoodWebLabelLayout)] = orderedNodes.map { node in
            (node.id, Self.defaultLabelLayout(for: node))
        }
        var layouts: [String: FoodWebLabelLayout] = Dictionary(uniqueKeysWithValues: initialLayouts)

        for _ in 0..<4 {
            var didChange = false

            for node in orderedNodes {
                let resolved = bestLabelLayout(for: node, allNodes: orderedNodes, currentLayouts: layouts)
                if layouts[node.id] != resolved {
                    layouts[node.id] = resolved
                    didChange = true
                }
            }

            if !didChange { break }
        }

        return layouts
    }

    private static func defaultLabelLayout(for node: FoodWebGraphNode) -> FoodWebLabelLayout {
        let width = labelWidth(for: node)
        let frame = labelFrame(
            for: node,
            placement: .below,
            size: CGSize(width: width, height: 34)
        )
        return FoodWebLabelLayout(text: node.title, frame: frame, lineLimit: 2)
    }

    private static func bestLabelLayout(
        for node: FoodWebGraphNode,
        allNodes: [FoodWebGraphNode],
        currentLayouts: [String: FoodWebLabelLayout]
    ) -> FoodWebLabelLayout {
        let nearbyNodes = allNodes.filter { candidate in
            guard candidate.id != node.id else { return false }
            return distance(from: node.position, to: candidate.position) <= labelRadiusLimit
        }

        let fullTitleVariants = labelWidthVariants(for: node, shortened: false)
        for variant in fullTitleVariants {
            for placement in FoodWebLabelPlacement.allCases {
                let frame = labelFrame(
                    for: node,
                    placement: placement,
                    size: variant.size
                )

                guard !intersectsAnyNeighbor(
                    frame: frame,
                    nearbyNodes: nearbyNodes,
                    currentLayouts: currentLayouts
                ) else {
                    continue
                }

                return FoodWebLabelLayout(text: variant.text, frame: frame, lineLimit: 2)
            }
        }

        let shortenedVariants = labelWidthVariants(for: node, shortened: true)
        for variant in shortenedVariants {
            let frame = labelFrame(
                for: node,
                placement: .below,
                size: variant.size
            )

            if !intersectsAnyNeighbor(
                frame: frame,
                nearbyNodes: nearbyNodes,
                currentLayouts: currentLayouts
            ) {
                return FoodWebLabelLayout(text: variant.text, frame: frame, lineLimit: 1)
            }
        }

        if let fallback = shortenedVariants.last {
            return FoodWebLabelLayout(
                text: fallback.text,
                frame: labelFrame(for: node, placement: .below, size: fallback.size),
                lineLimit: 1
            )
        }

        let defaultFrame = labelFrame(
            for: node,
            placement: .below,
            size: CGSize(width: labelWidth(for: node), height: 32)
        )
        return FoodWebLabelLayout(text: node.title, frame: defaultFrame, lineLimit: 2)
    }

    private static func intersectsAnyNeighbor(
        frame: CGRect,
        nearbyNodes: [FoodWebGraphNode],
        currentLayouts: [String: FoodWebLabelLayout]
    ) -> Bool {
        for neighbor in nearbyNodes {
            if circleFrame(for: neighbor).intersects(frame) {
                if rectIntersectsCircle(frame, circleCenter: neighbor.position, radius: neighbor.circleSize / 2) {
                    return true
                }
            }

            if let label = currentLayouts[neighbor.id]?.frame, label.intersects(frame) {
                return true
            }
        }

        return false
    }

    private static func labelFrame(
        for node: FoodWebGraphNode,
        placement: FoodWebLabelPlacement,
        size: CGSize
    ) -> CGRect {
        let circleRadius = node.circleSize / 2
        switch placement {
        case .below:
            return CGRect(
                x: -size.width / 2,
                y: circleRadius + labelGap,
                width: size.width,
                height: size.height
            )
        case .above:
            return CGRect(
                x: -size.width / 2,
                y: -(circleRadius + labelGap + size.height),
                width: size.width,
                height: size.height
            )
        case .left:
            return CGRect(
                x: -(circleRadius + labelGap + size.width),
                y: -size.height / 2,
                width: size.width,
                height: size.height
            )
        case .right:
            return CGRect(
                x: circleRadius + labelGap,
                y: -size.height / 2,
                width: size.width,
                height: size.height
            )
        }
    }

    private static func labelWidthVariants(
        for node: FoodWebGraphNode,
        shortened: Bool
    ) -> [FoodWebLabelVariant] {
        let widths = shortened ? shortenedLabelWidths : [labelWidth(for: node), labelWidth(for: node) - 12, labelWidth(for: node) - 24, labelWidth(for: node) - 36]
        let filteredWidths = widths
            .map { max(52, $0) }
            .sorted(by: >)
            .removeDuplicates()

        return filteredWidths.compactMap { width in
            let text = shortened
                ? truncatedTitle(node.title, maxWidth: width, isAutotroph: node.isAutotroph)
                : node.title
            return FoodWebLabelVariant(
                text: text,
                size: CGSize(width: width, height: shortened ? 20 : 34)
            )
        }
    }

    private static func truncatedTitle(_ title: String, maxWidth: CGFloat, isAutotroph: Bool) -> String {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let estimatedCharacterWidth: CGFloat = isAutotroph ? 6.2 : 6.6
        let maxCharacters = max(4, Int(maxWidth / estimatedCharacterWidth))
        guard cleaned.count > maxCharacters else { return cleaned }

        let ellipsis = "…"
        let prefixLength = max(1, maxCharacters - 1)
        return String(cleaned.prefix(prefixLength)) + ellipsis
    }

    private static func labelWidth(for node: FoodWebGraphNode) -> CGFloat {
        switch node.tier {
        case 0: return labelWidthsByTier[0] ?? 148
        default: return labelWidthsByTier[node.tier] ?? 144
        }
    }

    private static func circleFrame(for node: FoodWebGraphNode) -> CGRect {
        let size = node.circleSize
        return CGRect(
            x: node.position.x - size / 2,
            y: node.position.y - size / 2,
            width: size,
            height: size
        )
    }

    private static func rectIntersectsCircle(_ rect: CGRect, circleCenter: CGPoint, radius: CGFloat) -> Bool {
        let closestX = min(max(rect.minX, circleCenter.x), rect.maxX)
        let closestY = min(max(rect.minY, circleCenter.y), rect.maxY)
        let dx = circleCenter.x - closestX
        let dy = circleCenter.y - closestY
        return dx * dx + dy * dy <= radius * radius
    }

    private static func distance(from lhs: CGPoint, to rhs: CGPoint) -> CGFloat {
        hypot(lhs.x - rhs.x, lhs.y - rhs.y)
    }

    private static func clampedZoom(_ value: CGFloat) -> CGFloat {
        min(1.6, max(0.6, value))
    }

    private static func selectionState(for selectedNodeID: String, graph: FoodWebGraph) -> FoodWebSelectionState {
        let nodeByID = Dictionary(uniqueKeysWithValues: graph.nodes.map { ($0.id, $0) })

        var incomingEdgesByNodeID: [String: [FoodWebEdge]] = [:]
        var outgoingEdgesByNodeID: [String: [FoodWebEdge]] = [:]
        for edge in graph.edges {
            outgoingEdgesByNodeID[edge.sourceID, default: []].append(edge)
            incomingEdgesByNodeID[edge.targetID, default: []].append(edge)
        }

        var connectedNodeIDs: Set<String> = [selectedNodeID]
        var connectedEdgeIDs: Set<UUID> = []
        var visitedDownstreamNodeIDs: Set<String> = [selectedNodeID]
        var visitedUpstreamNodeIDs: Set<String> = [selectedNodeID]

        func walkDownstream(from nodeID: String) {
            guard let node = nodeByID[nodeID], node.trophicLevel != .producer else { return }

            for edge in incomingEdgesByNodeID[nodeID] ?? [] {
                guard let sourceNode = nodeByID[edge.sourceID],
                      sourceNode.trophicLevel.rawValue < node.trophicLevel.rawValue else {
                    continue
                }

                connectedEdgeIDs.insert(edge.id)
                connectedNodeIDs.insert(sourceNode.id)

                guard visitedDownstreamNodeIDs.insert(sourceNode.id).inserted else { continue }
                walkDownstream(from: sourceNode.id)
            }
        }

        func walkUpstream(from nodeID: String) {
            guard let node = nodeByID[nodeID], node.trophicLevel != .apexPredator else { return }

            for edge in outgoingEdgesByNodeID[nodeID] ?? [] {
                guard let targetNode = nodeByID[edge.targetID],
                      targetNode.trophicLevel.rawValue > node.trophicLevel.rawValue else {
                    continue
                }

                connectedEdgeIDs.insert(edge.id)
                connectedNodeIDs.insert(targetNode.id)

                guard visitedUpstreamNodeIDs.insert(targetNode.id).inserted else { continue }
                walkUpstream(from: targetNode.id)
            }
        }

        walkDownstream(from: selectedNodeID)
        walkUpstream(from: selectedNodeID)

        return FoodWebSelectionState(
            selectedNodeID: selectedNodeID,
            connectedNodeIDs: connectedNodeIDs,
            connectedEdgeIDs: connectedEdgeIDs
        )
    }

    private func toggleSelection(for nodeID: String) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            selectedNodeID = selectedNodeID == nodeID ? nil : nodeID
        }
    }

    private func resetSelection() {
        guard selectedNodeID != nil else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            selectedNodeID = nil
        }
    }

    private func handleBackgroundTap(at location: CGPoint) {
        guard selectedNodeID != nil else { return }
        if suppressNextBackgroundTap {
            suppressNextBackgroundTap = false
            return
        }
        guard !isPointInsideSpeciesNode(location) else { return }
        resetSelection()
    }

    private func isPointInsideSpeciesNode(_ location: CGPoint) -> Bool {
        graph.nodes.contains { node in
            guard node.isSpecies else { return false }
            return nodeHitFrame(for: node).contains(location)
        }
    }

    private func nodeHitFrame(for node: FoodWebGraphNode) -> CGRect {
        let size = nodeHitSize(for: node)
        return CGRect(
            x: node.position.x - size.width / 2,
            y: node.position.y - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    private func nodeHitSize(for node: FoodWebGraphNode) -> CGSize {
        let width: CGFloat = node.tier == 0 ? 132 : 124
        let height: CGFloat

        switch node.tier {
        case 0: height = 140
        case 1: height = 136
        case 2: height = 132
        default: height = 128
        }

        return CGSize(width: width, height: height)
    }

    private func nodeOpacity(for node: FoodWebGraphNode, isHighlighted: Bool) -> Double {
        guard let selectionState else { return 1 }
        return (selectionState.selectedNodeID == node.id || isHighlighted) ? 1 : 0.10
    }

    private func edgeOpacity(for edge: FoodWebEdge, isHighlighted: Bool) -> Double {
        guard selectionState != nil else {
            switch edge.tier {
            case 1: return 0.46
            case 2: return 0.40
            default: return 0.26
            }
        }
        return isHighlighted ? 1.0 : 0.10
    }
}

private enum FoodWebLabelPlacement: CaseIterable {
    case below
    case above
    case left
    case right
}

private struct FoodWebLabelVariant {
    let text: String
    let size: CGSize
}

private struct FoodWebLabelLayout: Equatable {
    let text: String
    let frame: CGRect
    let lineLimit: Int
}

private struct DotGridBackground: View {
    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                let spacing: CGFloat = 42
                let dotRadius: CGFloat = 2.0
                let columns = Int(ceil(size.width / spacing))
                let rows = Int(ceil(size.height / spacing))
                let centerX = size.width * 0.5
                let centerY = size.height * 0.5
                let maxDistance = max(1, hypot(max(centerX, size.width - centerX), max(centerY, size.height - centerY)))

                for row in 0...rows {
                    for column in 0...columns {
                        let x = CGFloat(column) * spacing + (row.isMultiple(of: 2) ? 0 : spacing / 2)
                        let y = CGFloat(row) * spacing
                        guard x >= 0, x <= size.width, y >= 0, y <= size.height else { continue }

                        let rect = CGRect(
                            x: x - dotRadius,
                            y: y - dotRadius,
                            width: dotRadius * 2,
                            height: dotRadius * 2
                        )
                        let distance = hypot(x - centerX, y - centerY)
                        let fade = max(0, min(1, 1 - distance / maxDistance))
                        context.fill(
                            Path(ellipseIn: rect),
                            with: .color(.gray.opacity(0.10 + fade * 0.18))
                        )
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

private struct FoodWebEdge: Identifiable {
    let id = UUID()
    let sourceID: String
    let targetID: String
    let start: CGPoint
    let end: CGPoint
    let tier: Int
}

private struct FoodWebGraph {
    let nodes: [FoodWebGraphNode]
    let edges: [FoodWebEdge]
    let size: CGSize
}

private struct FoodWebGraphNode: Identifiable {
    enum Kind {
        case autotroph(name: String, imageURL: String?)
        case species(Species)
    }

    let id: String
    let title: String
    let kind: Kind
    let tier: Int
    let orderInTier: Int
    let position: CGPoint

    var isAutotroph: Bool {
        if case .autotroph = kind { return true }
        return false
    }

    var isSpecies: Bool {
        if case .species = kind { return true }
        return false
    }

    var trophicLevel: TrophicLevel {
        TrophicLevel(rawValue: tier) ?? .secondaryConsumer
    }
}

private enum TrophicLevel: Int {
    case producer = 0
    case primaryConsumer = 1
    case secondaryConsumer = 2
    case apexPredator = 3
}

private extension TrophicLevel {
    var displayName: String {
        switch self {
        case .producer: return "Producer"
        case .primaryConsumer: return "Primary consumer"
        case .secondaryConsumer: return "Secondary consumer"
        case .apexPredator: return "Apex predator"
        }
    }
}

private struct FoodWebSelectionState {
    let selectedNodeID: String
    let connectedNodeIDs: Set<String>
    let connectedEdgeIDs: Set<UUID>
}

private struct FoodWebGraphBuilder {
    private static let rowSpacing: CGFloat = 156
    private static let tierGap: CGFloat = 84
    private static let minimumNodeGap: CGFloat = 30
    private static let topPadding: CGFloat = 104
    private static let sidePadding: CGFloat = 72
    private static let nodeSize: CGFloat = 76
    private static let labelWidth: CGFloat = 144
    private static let bottomPadding: CGFloat = 160
    private static let maxNodesPerRow = 4
    private static let minimumCanvasWidth: CGFloat = 920

    private static let preyMap: [String: [String]] = [
        "Gray Wolf": ["Elk", "Mule Deer", "Moose", "American Bison"],
        "Mountain Lion": ["Mule Deer", "Elk", "Bighorn Sheep", "Moose", "Jackrabbit", "American Pika", "Marmot"],
        "Golden Eagle": ["Jackrabbit", "American Pika", "Marmot", "Bighorn Sheep"],
        "Peregrine Falcon": ["Steller's Jay", "Raven", "Brown Pelican", "Osprey"],
        "Bald Eagle": ["River Otter", "Brown Pelican", "Harbor Seal"],
        "Coyote": ["Jackrabbit", "Desert Tortoise", "Marmot", "Island Fox", "Steller's Jay"],
        "Kit Fox": ["Jackrabbit", "Desert Tortoise", "Marmot"],
        "Bobcat": ["Desert Cottontail", "Kangaroo Rat", "Western Gray Squirrel", "Douglas Squirrel"],
        "Great Horned Owl": ["Snowshoe Hare", "Desert Cottontail", "Kangaroo Rat", "Western Gray Squirrel"],
        "California Spotted Owl": ["Douglas Squirrel", "Western Gray Squirrel", "Snowshoe Hare", "Marmot"],
        "Great Gray Owl": ["Snowshoe Hare", "Marmot", "Western Gray Squirrel"],
        "Canada Lynx": ["Snowshoe Hare"],
        "Burrowing Owl": ["Kangaroo Rat", "Desert Cottontail"],
        "Gila Monster": ["Desert Cottontail", "Desert Iguana", "Kangaroo Rat"],
        "Pine Marten": ["Steller's Jay", "Marmot"],
        "Wolverine": ["Marmot", "American Pika"],
        "Black Bear": ["Rainbow Trout", "Fish", "River Otter"],
        "Grizzly Bear": ["Fish"],
        "California Sea Lion": ["Northern Anchovy", "Market Squid"],
        "Harbor Seal": ["Northern Anchovy", "Market Squid"],
        "Blue Whale": ["Krill"],
        "Elephant Seal": ["Northern Anchovy", "Market Squid"],
        "Brown Pelican": ["Northern Anchovy"],
        "Brandt's Cormorant": ["Northern Anchovy"],
        "Western Gull": ["Northern Anchovy"],
        "Osprey": ["Northern Anchovy"],
    ]

    static func build(for location: Location) -> FoodWebGraph {
        let producerSpecs = producerSpecs(for: location)
        let producerNodes = producerSpecs.enumerated().map { index, spec in
            FoodWebGraphNode(
                id: "producer-\(index)-\(spec.title)",
                title: spec.title,
                kind: .autotroph(name: spec.title, imageURL: spec.imageURL),
                tier: 0,
                orderInTier: index,
                position: .zero
            )
        }

        let speciesNodes: [FoodWebGraphNode] = location.species.enumerated().map { index, species in
            let tier = fallbackTier(for: species.name)
            return FoodWebGraphNode(
                id: species.id.uuidString,
                title: species.name,
                kind: .species(species),
                tier: tier,
                orderInTier: index,
                position: .zero
            )
        }

        let nodesByTier: [Int: [FoodWebGraphNode]] = Dictionary(grouping: producerNodes + speciesNodes, by: { $0.tier })
            .mapValues { nodes in
                nodes.sorted { lhs, rhs in
                    if lhs.tier == 0 && rhs.tier == 0 { return lhs.orderInTier < rhs.orderInTier }
                    return lhs.orderInTier < rhs.orderInTier
                }
            }

        let rowsByTier: [Int: [[FoodWebGraphNode]]] = Dictionary(uniqueKeysWithValues: nodesByTier.map { tier, nodes in
            (tier, Self.chunked(nodes, into: maxNodesPerRow))
        })
        let widestRowWidth = rowsByTier.values
            .flatMap { $0 }
            .map { Self.rowWidth(for: $0) }
            .max() ?? 0
        let contentWidth = max(
            minimumCanvasWidth,
            sidePadding * 2 + widestRowWidth
        )
        let maxTier = nodesByTier.keys.max() ?? 0

        var positionedNodes: [FoodWebGraphNode] = []
        var tierPositions: [Int: [FoodWebGraphNode]] = [:]
        var currentY = topPadding

        for tier in 0...maxTier {
            let nodes = nodesByTier[tier] ?? []
            let rows = rowsByTier[tier] ?? Self.chunked(nodes, into: maxNodesPerRow)
            let positioned = rows.enumerated().flatMap { rowIndex, row in
                let rowWidth = Self.rowWidth(for: row)
                let startX = (contentWidth - rowWidth) / 2
                let y = currentY + CGFloat(rowIndex) * rowSpacing

                var cursor = startX
                return row.enumerated().map { index, node -> FoodWebGraphNode in
                    let footprintWidth = Self.footprintWidth(for: node)
                    let x = cursor + footprintWidth / 2
                    cursor += footprintWidth
                    if index < row.count - 1 {
                        cursor += minimumNodeGap
                    }
                    return FoodWebGraphNode(
                        id: node.id,
                        title: node.title,
                        kind: node.kind,
                        tier: node.tier,
                        orderInTier: node.orderInTier,
                        position: CGPoint(x: x, y: y)
                    )
                }
            }
            positionedNodes.append(contentsOf: positioned)
            tierPositions[tier] = positioned
            let tierHeight = CGFloat(max(0, rows.count - 1)) * rowSpacing
            currentY += tierHeight + tierGap
        }

        let edges = buildEdges(
            nodesByTier: tierPositions,
            producerSpecs: producerSpecs,
            producerNodes: tierPositions[0] ?? []
        )

        let contentHeight = max(topPadding + bottomPadding, currentY - tierGap + bottomPadding)
        return FoodWebGraph(
            nodes: positionedNodes.sorted { lhs, rhs in
                if lhs.tier == rhs.tier { return lhs.position.x < rhs.position.x }
                return lhs.tier < rhs.tier
            },
            edges: edges,
            size: CGSize(width: contentWidth, height: contentHeight)
        )
    }

    private static func buildEdges(
        nodesByTier: [Int: [FoodWebGraphNode]],
        producerSpecs: [ProducerSpec],
        producerNodes: [FoodWebGraphNode]
    ) -> [FoodWebEdge] {
        var edges: [FoodWebEdge] = []
        var connectedNodeIDs = Set<String>()
        var connectedEdgeKeys = Set<String>()

        func appendEdge(source: FoodWebGraphNode, target: FoodWebGraphNode, tier: Int) {
            let edgeKey = "\(source.id)->\(target.id)"
            guard !connectedEdgeKeys.contains(edgeKey) else { return }
            connectedEdgeKeys.insert(edgeKey)
            connectedNodeIDs.insert(source.id)
            connectedNodeIDs.insert(target.id)
            edges.append(FoodWebEdge(sourceID: source.id, targetID: target.id, start: source.position, end: target.position, tier: tier))
        }

        for tier in nodesByTier.keys.sorted().filter({ $0 > 0 }) {
            guard let nodes = nodesByTier[tier] else { continue }

            for node in nodes {
                switch node.kind {
                case .autotroph:
                    continue
                case .species(let species):
                    let producerMatches = matchingProducerNodes(
                        for: species,
                        producerSpecs: producerSpecs,
                        producerNodes: producerNodes
                    )
                    let preyMatches = preyNodes(for: species, node: node, nodesByTier: nodesByTier)
                    let sourceNodes: [FoodWebGraphNode]
                    if !preyMatches.isEmpty {
                        sourceNodes = preyMatches
                    } else if let producerSources = producerSourceNodes(
                        for: species,
                        producerMatches: producerMatches,
                        producerNodes: producerNodes
                    ) {
                        sourceNodes = producerSources
                    } else {
                        sourceNodes = []
                    }

                    if !sourceNodes.isEmpty {
                        for source in sourceNodes.prefix(2) {
                            appendEdge(source: source, target: node, tier: tier)
                        }
                    }
                }
            }
        }

        let allNodes = nodesByTier.values.flatMap { $0 }
        for node in allNodes where !connectedNodeIDs.contains(node.id) {
            switch node.kind {
            case .autotroph:
                guard let target = fallbackConsumerNode(for: node, allNodes: allNodes) else { continue }
                appendEdge(source: node, target: target, tier: max(node.tier, target.tier))
            case .species(let species):
                guard let source = fallbackSourceNode(
                    for: species,
                    targetNode: node,
                    allNodes: allNodes,
                    producerSpecs: producerSpecs,
                    producerNodes: producerNodes,
                    nodesByTier: nodesByTier
                ) else { continue }
                appendEdge(source: source, target: node, tier: max(source.tier, node.tier))
            }
        }

#if DEBUG
        let orphanedNodes = allNodes.filter { !connectedNodeIDs.contains($0.id) }
        assert(orphanedNodes.isEmpty, "Food web contains orphaned nodes: \(orphanedNodes.map(\.title))")
#endif

        return edges
    }

    private static func rowWidth(for row: [FoodWebGraphNode]) -> CGFloat {
        guard !row.isEmpty else { return 0 }
        let nodesWidth = row.map { footprintWidth(for: $0) }.reduce(0, +)
        let gapsWidth = CGFloat(max(0, row.count - 1)) * minimumNodeGap
        return nodesWidth + gapsWidth
    }

    private static func footprintWidth(for node: FoodWebGraphNode) -> CGFloat {
        max(circleSize(for: node), titleWidth(for: node)) + minimumNodeGap
    }

    private static func circleSize(for node: FoodWebGraphNode) -> CGFloat {
        switch node.tier {
        case 0: return nodeSize + 8
        case 1: return nodeSize + 2
        case 2: return nodeSize - 2
        default: return nodeSize - 6
        }
    }

    private static func titleWidth(for node: FoodWebGraphNode) -> CGFloat {
        switch node.tier {
        case 0: return 148
        default: return labelWidth
        }
    }

    private struct ProducerSpec {
        let title: String
        let imageURL: String?
        let keywords: [String]
    }

    private static func sequoiaNationalParkProducerSpecs() -> [ProducerSpec] {
        let giantSequoiaImageURL = "https://upload.wikimedia.org/wikipedia/commons/8/8b/Giant_sequoia_in_Redwood_Canyon_in_Sequoia_National_Park.jpg"
        let californiaBlackOakImageURL = speciesInfoImageURL(for: "California Black Oak")
        let sugarPineImageURL = speciesInfoImageURL(for: "Sugar Pine")
        let quakingAspenImageURL = speciesInfoImageURL(for: "Quaking Aspen")
        let shrubImageURL = "https://upload.wikimedia.org/wikipedia/commons/5/52/CA_chaparral.jpg"
        let wildflowerImageURL = "https://upload.wikimedia.org/wikipedia/commons/b/bc/Sierra_Nevada_sulphur_flower_%28Eriogonum_umbellatum_furcosum%29_%286086219038%29.jpg"
        let grassImageURL = "https://upload.wikimedia.org/wikipedia/commons/0/0a/Grasslands_%2820240318-FS-ER-120%29.jpg"
        let mossImageURL = "https://upload.wikimedia.org/wikipedia/commons/0/0a/Caribou_Moss%2C_or_Reindeer_Lichen_%28Cladonia_rangifernia%29_%28c2298b84-1dd8-b71c-07e8-5986224e6cdb%29.jpg"
        let aquaticPlantsImageURL = "https://upload.wikimedia.org/wikipedia/commons/4/4f/Aquatic_plants.jpg"

        return [
            .init(title: "Giant Sequoias", imageURL: giantSequoiaImageURL, keywords: ["sequoia", "tree", "bark", "leaves", "needles"]),
            .init(title: "Oak Trees", imageURL: californiaBlackOakImageURL ?? giantSequoiaImageURL, keywords: ["oak", "acorns", "nuts", "glands"]),
            .init(title: "Pine Trees", imageURL: sugarPineImageURL ?? giantSequoiaImageURL, keywords: ["pine", "needles", "seeds", "cones", "nuts"]),
            .init(title: "Aspens", imageURL: quakingAspenImageURL ?? giantSequoiaImageURL, keywords: ["aspen", "buds", "leaves", "bark"]),
            .init(title: "Shrubs", imageURL: shrubImageURL, keywords: ["shrubs", "berries", "browse", "roots", "nuts"]),
            .init(title: "Wildflowers", imageURL: wildflowerImageURL, keywords: ["flowers", "forbs", "wildflowers", "nectar", "herbs"]),
            .init(title: "Grasses", imageURL: grassImageURL, keywords: ["grasses", "sedges", "forbs", "herbs"]),
            .init(title: "Mosses and Lichens", imageURL: mossImageURL, keywords: ["moss", "lichen", "lichens", "mosses"]),
            .init(title: "Aquatic Plants", imageURL: aquaticPlantsImageURL, keywords: ["aquatic plants", "plants", "willows", "roots"]),
        ]
    }

    private static func kingsCanyonProducerSpecs() -> [ProducerSpec] {
        let giantSequoiaImageURL = "https://upload.wikimedia.org/wikipedia/commons/d/db/Sequoiadendron_giganteum_-_giant_sequoia_tree_%28Sequoia_National_Park%2C_Sierra_Nevada_Mountains%2C_eastern_California%2C_USA%29_1_%2815715016987%29.jpg?utm_campaign=index&utm_content=original&utm_source=commons.wikimedia.org"
        let californiaBlackOakImageURL = speciesInfoImageURL(for: "California Black Oak")
        let sugarPineImageURL = speciesInfoImageURL(for: "Sugar Pine")
        let quakingAspenImageURL = speciesInfoImageURL(for: "Quaking Aspen")
        let shrubImageURL = "https://images.unsplash.com/photo-1536196112245-64fda3a1df0b?q=80&w=388&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        let wildflowerImageURL = "https://images.unsplash.com/photo-1682890041485-c44dbb0bfabc?q=80&w=435&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        let grassImageURL = "https://images.unsplash.com/photo-1775889743418-0670d0b882fe?q=80&w=387&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        let mossImageURL = "https://images.unsplash.com/photo-1620310638780-0eb0f8fb9348?q=80&w=433&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        let aquaticPlantsImageURL = "https://images.unsplash.com/photo-1711919268540-9d799077ab73?q=80&w=784&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"

        return [
            .init(title: "Giant Sequoias", imageURL: giantSequoiaImageURL, keywords: ["sequoia", "tree", "bark", "leaves", "needles"]),
            .init(title: "Oak Trees", imageURL: californiaBlackOakImageURL ?? shrubImageURL, keywords: ["oak", "acorns", "nuts", "glands"]),
            .init(title: "Pine Trees", imageURL: sugarPineImageURL ?? giantSequoiaImageURL, keywords: ["pine", "needles", "seeds", "cones", "nuts"]),
            .init(title: "Aspens", imageURL: quakingAspenImageURL ?? giantSequoiaImageURL, keywords: ["aspen", "buds", "leaves", "bark"]),
            .init(title: "Shrubs", imageURL: shrubImageURL, keywords: ["shrubs", "berries", "browse", "roots", "nuts"]),
            .init(title: "Wildflowers", imageURL: wildflowerImageURL, keywords: ["flowers", "forbs", "wildflowers", "nectar", "herbs"]),
            .init(title: "Grasses", imageURL: grassImageURL, keywords: ["grasses", "sedges", "forbs", "herbs"]),
            .init(title: "Mosses and Lichens", imageURL: mossImageURL, keywords: ["moss", "lichen", "lichens", "mosses"]),
            .init(title: "Aquatic Plants", imageURL: aquaticPlantsImageURL, keywords: ["aquatic plants", "plants", "willows", "roots"]),
        ]
    }

    private static func yosemiteNationalParkProducerSpecs() -> [ProducerSpec] {
        let giantSequoiaImageURL = "https://upload.wikimedia.org/wikipedia/commons/c/c8/Grizzly_Giant_Sequoia_Tree%2C_Yosemite_National_Park_%28July_2023%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original"
        let californiaBlackOakImageURL = speciesInfoImageURL(for: "California Black Oak")
        let ponderosaPineImageURL = speciesInfoImageURL(for: "Ponderosa Pine")
        let quakingAspenImageURL = speciesInfoImageURL(for: "Quaking Aspen")
        let shrubImageURL = "https://upload.wikimedia.org/wikipedia/commons/7/74/Arctostaphylos_patula_%28Green_leaf_Manzanita%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original"
        let wildflowerImageURL = "https://upload.wikimedia.org/wikipedia/commons/b/bc/Sierra_Nevada_sulphur_flower_%28Eriogonum_umbellatum_furcosum%29_%286086219038%29.jpg"
        let grassImageURL = "https://upload.wikimedia.org/wikipedia/commons/9/91/Yosemite_meadows_2004-09-04.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original"
        let mossImageURL = "https://upload.wikimedia.org/wikipedia/commons/0/0a/Caribou_Moss%2C_or_Reindeer_Lichen_%28Cladonia_rangifernia%29_%28c2298b84-1dd8-b71c-07e8-5986224e6cdb%29.jpg"
        let aquaticPlantsImageURL = "https://upload.wikimedia.org/wikipedia/commons/5/50/Meadow_wetland_in_Yosemite.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original"

        return [
            .init(title: "Giant Sequoia", imageURL: giantSequoiaImageURL, keywords: ["sequoia", "tree", "bark", "leaves", "needles"]),
            .init(title: "California Black Oak", imageURL: californiaBlackOakImageURL ?? giantSequoiaImageURL, keywords: ["oak", "acorns", "nuts", "glands"]),
            .init(title: "Ponderosa Pine", imageURL: ponderosaPineImageURL ?? giantSequoiaImageURL, keywords: ["pine", "needles", "seeds", "cones", "nuts"]),
            .init(title: "Quaking Aspen", imageURL: quakingAspenImageURL ?? giantSequoiaImageURL, keywords: ["aspen", "buds", "leaves", "bark"]),
            .init(title: "Greenleaf Manzanita", imageURL: shrubImageURL, keywords: ["shrubs", "berries", "browse", "roots", "nuts", "manzanita"]),
            .init(title: "Yosemite Wildflowers", imageURL: wildflowerImageURL, keywords: ["flowers", "forbs", "wildflowers", "nectar", "herbs"]),
            .init(title: "Meadow Grasses", imageURL: grassImageURL, keywords: ["grasses", "sedges", "forbs", "herbs"]),
            .init(title: "Mosses and Lichens", imageURL: mossImageURL, keywords: ["moss", "lichen", "lichens", "mosses"]),
            .init(title: "Wetland Aquatic Plants", imageURL: aquaticPlantsImageURL, keywords: ["aquatic plants", "plants", "willows", "roots", "wetland"]),
        ]
    }

    private static func deathValleyProducerSpecs() -> [ProducerSpec] {
        return [
            .init(title: "Creosote Bush", imageURL: "https://upload.wikimedia.org/wikipedia/commons/9/94/Creosote-bush_Larrea_tridentata.jpg", keywords: ["shrubs", "leaves", "browse", "berries"]),
            .init(title: "Joshua Trees", imageURL: "https://live.staticflickr.com/65535/48530001336_424b16f292_o.jpg", keywords: ["joshua tree", "yucca", "flowers", "seeds"]),
            .init(title: "Cacti", imageURL: "https://upload.wikimedia.org/wikipedia/commons/9/9c/Echinocactus_polycephalus_%28Cotton_Top_Cactus%29_above_Mesquite_Springs_Death_Valley.jpg", keywords: ["cactus", "cactus pads", "plant material", "succulent", "fruit"]),
            .init(title: "Desert Grasses", imageURL: "https://upload.wikimedia.org/wikipedia/commons/9/91/Death_Valley_grass_-_panoramio.jpg", keywords: ["grasses", "herbs", "sedges"]),
            .init(title: "Wildflowers", imageURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/b/bb/Deathvalleywildflowers.jpg/1280px-Deathvalleywildflowers.jpg", keywords: ["wildflowers", "flowers", "forbs", "nectar"]),
            .init(title: "Mesquite", imageURL: "https://upload.wikimedia.org/wikipedia/commons/2/24/Mesquite_tree_close_up_%2841813584502%29.jpg", keywords: ["twigs", "leaves", "seeds", "pods"]),
        ]
    }

    private static func joshuaTreeNationalParkProducerSpecs() -> [ProducerSpec] {
        return [
            .init(title: "Joshua Trees", imageURL: "https://upload.wikimedia.org/wikipedia/commons/7/77/Joshua_Tree_in_Joshua_Tree_National_Park.jpg", keywords: ["joshua tree", "yucca", "flowers", "seeds"]),
            .init(title: "Cacti", imageURL: "https://upload.wikimedia.org/wikipedia/commons/2/25/Cholla_Cactus_Garden%2C_Joshua_Tree_National_Park.jpg", keywords: ["cactus", "cactus pads", "plant material", "succulent", "fruit"]),
            .init(title: "Creosote Bush", imageURL: "https://upload.wikimedia.org/wikipedia/commons/0/00/Joshua_Tree_National_Park_-_Creosote_Bush_%28Larrea_tridentata%29.JPG", keywords: ["shrubs", "leaves", "browse", "berries"]),
            .init(title: "Desert Grasses", imageURL: "https://images.unsplash.com/photo-1775889743418-0670d0b882fe?q=80&w=387&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D", keywords: ["grasses", "herbs", "sedges"]),
            .init(title: "Wildflowers", imageURL: "https://upload.wikimedia.org/wikipedia/commons/7/73/Joshua_Tree_National_Park_-_Wildflowers_%282293909969%29.jpg", keywords: ["wildflowers", "flowers", "forbs", "nectar"]),
            .init(title: "Mesquite", imageURL: "https://upload.wikimedia.org/wikipedia/commons/6/60/Mesquite_tree.jpg", keywords: ["twigs", "leaves", "seeds", "pods"]),
        ]
    }

    private static func producerSpecs(for location: Location) -> [ProducerSpec] {
        let name = location.name.lowercased()
        let treeImageURL = "https://images.unsplash.com/photo-1504110690884-459d62a72275?q=80&w=449&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        let pineImageURL = "https://images.unsplash.com/photo-1576871194167-9987541ab8ae?q=80&w=449&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        let shrubImageURL = "https://images.unsplash.com/photo-1536196112245-64fda3a1df0b?q=80&w=388&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        let wildflowerImageURL = "https://images.unsplash.com/photo-1682890041485-c44dbb0bfabc?q=80&w=435&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        let grassImageURL = "https://images.unsplash.com/photo-1775889743418-0670d0b882fe?q=80&w=387&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        let aquaticPlantsImageURL = "https://images.unsplash.com/photo-1711919268540-9d799077ab73?q=80&w=784&auto=format&fit=crop&ixlib=rb-4.1.0&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D"
        if name.contains("sequoia national park") {
            return sequoiaNationalParkProducerSpecs()
        }
        if name.contains("kings canyon") {
            return kingsCanyonProducerSpecs()
        }
        if name.contains("sierra") {
            return sequoiaNationalParkProducerSpecs()
        }
        if name.contains("yosemite") {
            return yosemiteNationalParkProducerSpecs()
        }
        if name.contains("yosemite") || name.contains("sequoia") || name.contains("kings canyon") || name.contains("sierra") || name.contains("rocky") {
            return [
                .init(title: "Giant Sequoias", imageURL: treeImageURL, keywords: ["sequoia", "tree", "bark", "leaves", "needles"]),
                .init(title: "Oak Trees", imageURL: treeImageURL, keywords: ["oak", "acorns", "nuts", "glands"]),
                .init(title: "Pine Trees", imageURL: pineImageURL, keywords: ["pine", "needles", "seeds", "cones", "nuts"]),
                .init(title: "Aspens", imageURL: treeImageURL, keywords: ["aspen", "buds", "leaves", "bark"]),
                .init(title: "Shrubs", imageURL: shrubImageURL, keywords: ["shrubs", "berries", "browse", "roots", "nuts"]),
                .init(title: "Wildflowers", imageURL: wildflowerImageURL, keywords: ["flowers", "forbs", "wildflowers", "nectar", "herbs"]),
                .init(title: "Grasses", imageURL: grassImageURL, keywords: ["grasses", "sedges", "forbs", "herbs"]),
                .init(title: "Mosses and Lichens", imageURL: shrubImageURL, keywords: ["moss", "lichen", "lichens", "mosses"]),
                .init(title: "Aquatic Plants", imageURL: aquaticPlantsImageURL, keywords: ["aquatic plants", "plants", "willows", "roots"]),
            ]
        }

        if name.contains("yellowstone") {
            return [
                .init(title: "Grasses", imageURL: grassImageURL, keywords: ["grasses", "sedges", "forbs", "herbs"]),
                .init(title: "Willows", imageURL: treeImageURL, keywords: ["willows", "twigs", "leaves", "roots"]),
                .init(title: "Sagebrush", imageURL: shrubImageURL, keywords: ["shrubs", "sagebrush", "browse", "berries"]),
                .init(title: "Wildflowers", imageURL: wildflowerImageURL, keywords: ["flowers", "forbs", "nectar", "herbs"]),
                .init(title: "Aquatic Plants", imageURL: aquaticPlantsImageURL, keywords: ["aquatic plants", "plants"]),
            ]
        }

        if name.contains("death valley") {
            return deathValleyProducerSpecs()
        }

        if name.contains("joshua tree") {
            return joshuaTreeNationalParkProducerSpecs()
        }

        if name.contains("channel islands") {
            return [
                .init(title: "Kelp Forests", imageURL: "https://upload.wikimedia.org/wikipedia/commons/6/67/Kelp_forest.jpg", keywords: ["kelp", "algae", "marine plants"]),
                .init(title: "Phytoplankton", imageURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/9/9b/Phytoplankton.jpg/1280px-Phytoplankton.jpg", keywords: ["phytoplankton", "plankton", "microscopic plankton"]),
                .init(title: "Algae", imageURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/6/67/Fucus_serratus_2015-09-08_ag_M0010140.jpg/1280px-Fucus_serratus_2015-09-08_ag_M0010140.jpg", keywords: ["algae", "seaweed", "marine plants"]),
                .init(title: "Seagrass", imageURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/f/f7/Zostera_marina_-_National_Museum_of_Nature_and_Science%2C_Tokyo_-_DSC07663.JPG/500px-Zostera_marina_-_National_Museum_of_Nature_and_Science%2C_Tokyo_-_DSC07663.JPG", keywords: ["seagrass", "aquatic plants"]),
                .init(title: "Marine Algae", imageURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/6/67/Fucus_serratus_2015-09-08_ag_M0010140.jpg/1280px-Fucus_serratus_2015-09-08_ag_M0010140.jpg", keywords: ["algae", "seaweed", "marine plants"]),
                .init(title: "Shrubs", imageURL: shrubImageURL, keywords: ["shrubs", "berries", "roots"]),
                .init(title: "Torrey Pine", imageURL: "https://upload.wikimedia.org/wikipedia/commons/7/75/Torrey_Pine_at_Santa_Rosa_Island.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original", keywords: ["torrey pine", "cones", "needles", "seeds", "nuts"]),
                .init(title: "Bishop Pine", imageURL: "https://upload.wikimedia.org/wikipedia/commons/d/d3/Pinus_muricata%2C_Santa_Ynez_Mts%2C_Santa_Barbara%2C_California_1.jpg?utm_source=commons.wikimedia.org&utm_campaign=index&utm_content=original", keywords: ["bishop pine", "cones", "needles", "seeds", "nuts"]),
                .init(title: "Wildflowers", imageURL: wildflowerImageURL, keywords: ["flowers", "forbs", "nectar"]),
            ]
        }

        if name.contains("lake tahoe") {
            return [
                .init(title: "Sugar Pine", imageURL: speciesInfoImageURL(for: "Sugar Pine") ?? pineImageURL, keywords: ["cones", "needles", "seeds", "nuts"]),
                .init(title: "Ponderosa Pine", imageURL: speciesInfoImageURL(for: "Ponderosa Pine") ?? pineImageURL, keywords: ["cones", "needles", "seeds", "nuts"]),
                .init(title: "Jeffrey Pine", imageURL: speciesInfoImageURL(for: "Jeffrey Pine") ?? pineImageURL, keywords: ["cones", "needles", "seeds", "nuts"]),
                .init(title: "Incense Cedar", imageURL: speciesInfoImageURL(for: "Incense Cedar") ?? treeImageURL, keywords: ["cones", "needles", "seeds"]),
                .init(title: "Douglas-fir", imageURL: speciesInfoImageURL(for: "Douglas-fir") ?? treeImageURL, keywords: ["cones", "needles", "seeds"]),
                .init(title: "White Fir", imageURL: speciesInfoImageURL(for: "White Fir") ?? treeImageURL, keywords: ["cones", "needles", "seeds", "browse"]),
                .init(title: "Red Fir", imageURL: speciesInfoImageURL(for: "Red Fir") ?? treeImageURL, keywords: ["cones", "needles", "seeds", "browse"]),
                .init(title: "Quaking Aspen", imageURL: speciesInfoImageURL(for: "Quaking Aspen") ?? treeImageURL, keywords: ["buds", "leaves", "bark"]),
                .init(title: "Pacific Dogwood", imageURL: speciesInfoImageURL(for: "Pacific Dogwood") ?? treeImageURL, keywords: ["berries", "seeds", "leaves"]),
                .init(title: "Bigleaf Maple", imageURL: speciesInfoImageURL(for: "Bigleaf Maple") ?? treeImageURL, keywords: ["seeds", "leaves", "browse"]),
                .init(title: "California Black Oak", imageURL: speciesInfoImageURL(for: "California Black Oak") ?? treeImageURL, keywords: ["acorns", "nuts", "leaves"]),
                .init(title: "Pacific Madrone", imageURL: speciesInfoImageURL(for: "Pacific Madrone") ?? treeImageURL, keywords: ["berries", "seeds", "leaves"]),
                .init(title: "Shrubs", imageURL: shrubImageURL, keywords: ["shrubs", "berries", "roots"]),
                .init(title: "Wildflowers", imageURL: wildflowerImageURL, keywords: ["flowers", "forbs", "nectar"]),
                .init(title: "Grasses", imageURL: grassImageURL, keywords: ["grasses", "sedges", "forbs", "herbs"]),
                .init(title: "Aquatic Plants", imageURL: aquaticPlantsImageURL, keywords: ["aquatic plants", "plants", "willows", "roots"]),
            ]
        }

        return [
            .init(title: "Trees", imageURL: treeImageURL, keywords: ["trees", "leaves", "twigs", "bark", "seeds", "cones"]),
            .init(title: "Shrubs", imageURL: shrubImageURL, keywords: ["shrubs", "browse", "berries", "roots", "nuts"]),
            .init(title: "Grasses", imageURL: grassImageURL, keywords: ["grasses", "sedges", "forbs", "herbs"]),
            .init(title: "Wildflowers", imageURL: wildflowerImageURL, keywords: ["flowers", "nectar", "forbs", "herbs"]),
            .init(title: "Aquatic Plants", imageURL: aquaticPlantsImageURL, keywords: ["aquatic plants", "plants", "algae"]),
        ]
    }

    private static func fallbackTier(for speciesName: String) -> Int {
        let diet = speciesDietMap[speciesName]?.lowercased() ?? ""
        let description = speciesInfoMap[speciesName]?.description?.lowercased() ?? ""
        let plantSignals = [
            "grasses", "sedges", "shrubs", "forbs", "leaves", "twigs", "roots", "herbs",
            "flowers", "berries", "seeds", "cactus", "lichen", "moss", "aquatic plants",
            "phytoplankton", "plankton", "microalgae"
        ]
        let animalSignals = [
            "fish", "crayfish", "frogs", "mammals", "birds", "eggs", "rodents", "rabbits",
            "deer", "elk", "bison", "small prey", "squid", "krill", "carrion", "carcass"
        ]

        let hasPlants = plantSignals.contains { diet.contains($0) }
        let hasAnimals = animalSignals.contains { diet.contains($0) }
        let predatorSignals = ["predator", "raptor", "keystone", "scavenger", "carnivore", "hunt", "hunters"]
        let isPredator = predatorSignals.contains { description.contains($0) } || hasAnimals && !hasPlants

        if hasPlants && !hasAnimals {
            return 1
        }
        if isPredator {
            return 3
        }
        return 2
    }

    private static func matchingProducerNodes(
        for species: Species,
        producerSpecs: [ProducerSpec],
        producerNodes: [FoodWebGraphNode]
    ) -> [FoodWebGraphNode] {
        let category = dietCategory(for: species)
        guard category == .herbivore || category == .omnivore else { return [] }

        let diet = speciesDietMap[species.name]?.lowercased() ?? ""
        let description = speciesInfoMap[species.name]?.description?.lowercased() ?? ""
        let combinedText = diet + " " + description

        let matches = producerSpecs.enumerated().compactMap { index, spec -> FoodWebGraphNode? in
            guard spec.keywords.contains(where: { combinedText.contains($0) }) else { return nil }
            guard index < producerNodes.count else { return nil }
            return producerNodes[index]
        }

        return matches
    }

    private static func producerSourceNodes(
        for species: Species,
        producerMatches: [FoodWebGraphNode],
        producerNodes: [FoodWebGraphNode]
    ) -> [FoodWebGraphNode]? {
        let category = dietCategory(for: species)
        guard category == .herbivore || category == .omnivore else { return nil }

        if species.name == "Krill" {
            let preferredTitles = ["Phytoplankton", "Algae"]
            let krillSources = preferredTitles.compactMap { title in
                producerNodes.first { node in
                    guard case .autotroph(let name, _) = node.kind else { return false }
                    return name == title
                }
            }
            if !krillSources.isEmpty {
                return krillSources
            }
        }

        if !producerMatches.isEmpty {
            return producerMatches
        }

        // Fall back to the closest producer nodes so herbivores still show a plant link
        // even when the diet text doesn't cleanly match the location's producer labels.
        return Array(producerNodes.prefix(2))
    }

    private enum DietCategory {
        case herbivore
        case omnivore
        case carnivore
        case unknown
    }

    private static func dietCategory(for species: Species) -> DietCategory {
        let diet = speciesDietMap[species.name]?.lowercased() ?? ""
        let description = speciesInfoMap[species.name]?.description?.lowercased() ?? ""
        let combinedText = diet + " " + description

        let plantSignals = [
            "grasses", "sedges", "shrubs", "forbs", "leaves", "twigs", "roots", "herbs",
            "flowers", "berries", "seeds", "cactus", "lichen", "moss", "aquatic plants",
            "fruit", "fruits", "plants", "browse", "acorns", "nuts",
            "phytoplankton", "plankton", "microalgae"
        ]
        let animalSignals = [
            "fish", "crayfish", "frogs", "mammals", "birds", "eggs", "rodents", "rabbits",
            "deer", "elk", "bison", "small prey", "squid", "krill", "carrion", "carcass",
            "lizards", "snakes", "insects", "rodent", "prey"
        ]

        let hasPlants = plantSignals.contains { combinedText.contains($0) }
        let hasAnimals = animalSignals.contains { combinedText.contains($0) }

        switch (hasPlants, hasAnimals) {
        case (true, false):
            return .herbivore
        case (true, true):
            return .omnivore
        case (false, true):
            return .carnivore
        default:
            return .unknown
        }
    }

    private static func preyNodes(
        for species: Species,
        node: FoodWebGraphNode,
        nodesByTier: [Int: [FoodWebGraphNode]]
    ) -> [FoodWebGraphNode] {
        guard let preyNames = preyMap[species.name] else { return [] }

        return preyNames.prefix(3).compactMap { preyName in
            nodesByTier.values
                .flatMap({ $0 })
                .first(where: {
                    guard case .species(let candidate) = $0.kind else { return false }
                    return candidate.name == preyName && candidate.id != species.id && $0.tier < node.tier
                })
        }
    }

    private static func fallbackSourceNode(
        for species: Species,
        targetNode: FoodWebGraphNode,
        allNodes: [FoodWebGraphNode],
        producerSpecs: [ProducerSpec],
        producerNodes: [FoodWebGraphNode],
        nodesByTier: [Int: [FoodWebGraphNode]]
    ) -> FoodWebGraphNode? {
        let producerMatches = matchingProducerNodes(
            for: species,
            producerSpecs: producerSpecs,
            producerNodes: producerNodes
        )
        if let match = producerMatches.first {
            return match
        }

        let preyMatches = preyNodes(for: species, node: targetNode, nodesByTier: nodesByTier)
        if let match = preyMatches.first {
            return match
        }

        let lowerTierNodes = allNodes
            .filter { $0.tier < targetNode.tier && $0.id != targetNode.id }
            .sorted {
                if $0.tier == $1.tier { return $0.orderInTier < $1.orderInTier }
                return $0.tier > $1.tier
            }

        if let match = lowerTierNodes.first {
            return match
        }

        return producerNodes.first
    }

    private static func fallbackConsumerNode(
        for producer: FoodWebGraphNode,
        allNodes: [FoodWebGraphNode]
    ) -> FoodWebGraphNode? {
        let consumerNodes = allNodes
            .filter { $0.id != producer.id && $0.tier > producer.tier }
            .sorted {
                if $0.tier == $1.tier { return $0.orderInTier < $1.orderInTier }
                return $0.tier < $1.tier
            }

        if let herbivoreOrOmnivore = consumerNodes.first(where: { node in
            guard case .species(let species) = node.kind else { return false }
            let category = dietCategory(for: species)
            return category == .herbivore || category == .omnivore
        }) {
            return herbivoreOrOmnivore
        }

        return consumerNodes.first
    }

    private static func chunked<T>(_ items: [T], into size: Int) -> [[T]] {
        guard size > 0, !items.isEmpty else { return items.isEmpty ? [] : [items] }

        var result: [[T]] = []
        var index = items.startIndex
        while index < items.endIndex {
            let end = items.index(index, offsetBy: size, limitedBy: items.endIndex) ?? items.endIndex
            result.append(Array(items[index..<end]))
            index = end
        }
        return result
    }

}

private struct FoodWebEdgeView: View {
    let edge: FoodWebEdge
    let revealTree: Bool
    var isHighlighted: Bool = false

    var body: some View {
        ZStack {
            FoodWebEdgeShape(edge: edge)
                .stroke(
                    isHighlighted ? highlightColor : edgeColor,
                    style: StrokeStyle(lineWidth: isHighlighted ? 4.4 : 3.6, lineCap: .round, lineJoin: .round)
                )
                .opacity(revealTree ? 1 : 0)
                .shadow(color: (isHighlighted ? highlightColor : edgeColor).opacity(isHighlighted ? 0.45 : 0.30), radius: isHighlighted ? 3.5 : 2.5, y: 1)

            if isHighlighted && revealTree {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { timeline in
                    let phase = Self.streamPhase(for: timeline.date, edgeID: edge.id)
                    let geometry = Self.edgeGeometry(for: edge)
                    let points = Self.streamPoints(
                        on: geometry,
                        phase: phase,
                        particleCount: 4
                    )

                    ZStack {
                        ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            .white.opacity(0.98),
                                            highlightColor.opacity(0.92)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: Self.streamDiameter(for: index), height: Self.streamDiameter(for: index))
                                .shadow(color: highlightColor.opacity(0.65), radius: 4, y: 0)
                                .position(point)
                        }

                        if let leadingPoint = points.first {
                            Text("10%")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(highlightColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.ultraThinMaterial, in: Capsule())
                                .overlay(
                                    Capsule().strokeBorder(highlightColor.opacity(0.28), lineWidth: 1)
                                )
                                .position(x: leadingPoint.x + 28, y: leadingPoint.y - 14)
                                .opacity(0.92)
                        }
                    }
                    .allowsHitTesting(false)
                    .blendMode(.plusLighter)
                }
            }

            FoodWebArrowhead(edge: edge)
                .fill(isHighlighted ? highlightColor : edgeColor)
                .opacity(revealTree ? 1 : 0)
        }
        .animation(
            .easeInOut(duration: 0.75).delay(Double(edge.tier) * 0.12),
            value: revealTree
        )
    }

    private var edgeColor: Color {
        switch edge.tier {
        case 1: return Color(red: 0.23, green: 0.53, blue: 0.32)
        case 2: return Color(red: 0.25, green: 0.40, blue: 0.60)
        default: return .secondary
        }
    }

    private var highlightColor: Color {
        Color(red: 0.11, green: 0.68, blue: 0.28)
    }

    private static func streamDiameter(for index: Int) -> CGFloat {
        [10, 8, 7, 6][min(index, 3)]
    }

    private static func streamPhase(for date: Date, edgeID: UUID) -> Double {
        let seconds = date.timeIntervalSinceReferenceDate
        let jitter = Double(abs(edgeID.hashValue % 97)) / 97.0
        return (seconds * 0.85 + jitter).truncatingRemainder(dividingBy: 1)
    }

    private static func edgeGeometry(for edge: FoodWebEdge) -> (start: CGPoint, control1: CGPoint, control2: CGPoint, end: CGPoint) {
        let start = CGPoint(x: edge.start.x, y: edge.start.y + 34)
        let end = CGPoint(x: edge.end.x, y: edge.end.y - 34)
        let controlOffset: CGFloat = max(48, abs(end.y - start.y) * 0.33)
        return (
            start: start,
            control1: CGPoint(x: start.x, y: start.y + controlOffset),
            control2: CGPoint(x: end.x, y: end.y - controlOffset),
            end: end
        )
    }

    private static func streamPoints(
        on geometry: (start: CGPoint, control1: CGPoint, control2: CGPoint, end: CGPoint),
        phase: Double,
        particleCount: Int
    ) -> [CGPoint] {
        guard particleCount > 0 else { return [] }

        return (0..<particleCount).map { index in
            let offset = Double(index) / Double(particleCount)
            let t = CGFloat((phase + offset).truncatingRemainder(dividingBy: 1))
            return cubicBezierPoint(
                t: t,
                start: geometry.start,
                control1: geometry.control1,
                control2: geometry.control2,
                end: geometry.end
            )
        }
    }

    private static func cubicBezierPoint(
        t: CGFloat,
        start: CGPoint,
        control1: CGPoint,
        control2: CGPoint,
        end: CGPoint
    ) -> CGPoint {
        let u = 1 - t
        let tt = t * t
        let uu = u * u
        let uuu = uu * u
        let ttt = tt * t

        let x = uuu * start.x
            + 3 * uu * t * control1.x
            + 3 * u * tt * control2.x
            + ttt * end.x
        let y = uuu * start.y
            + 3 * uu * t * control1.y
            + 3 * u * tt * control2.y
            + ttt * end.y
        return CGPoint(x: x, y: y)
    }
}

private struct FoodWebEdgeShape: Shape {
    let edge: FoodWebEdge

    func path(in rect: CGRect) -> Path {
        let start = CGPoint(x: edge.start.x, y: edge.start.y + 34)
        let end = CGPoint(x: edge.end.x, y: edge.end.y - 34)
        let controlOffset: CGFloat = max(48, abs(end.y - start.y) * 0.33)

        var path = Path()
        path.move(to: start)
        path.addCurve(
            to: end,
            control1: CGPoint(x: start.x, y: start.y + controlOffset),
            control2: CGPoint(x: end.x, y: end.y - controlOffset)
        )
        return path
    }
}

private struct FoodWebArrowhead: Shape {
    let edge: FoodWebEdge

    func path(in rect: CGRect) -> Path {
        let start = CGPoint(x: edge.start.x, y: edge.start.y + 34)
        let end = CGPoint(x: edge.end.x, y: edge.end.y - 34)
        let angle = atan2(end.y - start.y, end.x - start.x)
        let tipLength: CGFloat = 12
        let wingWidth: CGFloat = 7

        let tip = end
        let left = CGPoint(
            x: tip.x - tipLength * cos(angle) + wingWidth * sin(angle),
            y: tip.y - tipLength * sin(angle) - wingWidth * cos(angle)
        )
        let right = CGPoint(
            x: tip.x - tipLength * cos(angle) - wingWidth * sin(angle),
            y: tip.y - tipLength * sin(angle) + wingWidth * cos(angle)
        )

        var path = Path()
        path.move(to: tip)
        path.addLine(to: left)
        path.addLine(to: right)
        path.closeSubpath()
        return path
    }
}

private struct FoodWebNodeView: View {
    let node: FoodWebGraphNode
    let location: Location
    let labelLayout: FoodWebLabelLayout?
    let revealTree: Bool
    let isHighlighted: Bool
    let interactionOpacity: Double
    let onTap: (() -> Void)?

    private let nodeSize: CGFloat = 76

    var body: some View {
        Group {
            if let onTap {
                Button(action: onTap) {
                    nodeContent
                }
                .buttonStyle(.plain)
            } else {
                nodeContent
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var nodeContent: some View {
        let label = labelLayout ?? Self.fallbackLabelLayout(for: node)
        let contentSize = Self.contentSize(circleSize: circleSize, labelFrame: label.frame)

        ZStack {
            nodeCircle
                .frame(width: circleSize, height: circleSize)
                .position(x: contentSize.width / 2, y: contentSize.height / 2)
                .shadow(color: .black.opacity(node.isAutotroph ? 0.10 : 0.14), radius: 12, y: 8)

            Text(label.text)
                .font(.caption)
                .fontWidth(.expanded)
                .lineLimit(label.lineLimit)
                .multilineTextAlignment(.center)
                .foregroundStyle(node.isAutotroph ? .secondary : .primary)
                .fontWeight(node.isAutotroph ? .regular : .medium)
                .frame(width: label.frame.width, height: label.frame.height, alignment: .center)
                .position(
                    x: contentSize.width / 2 + label.frame.midX,
                    y: contentSize.height / 2 + label.frame.midY
                )
        }
        .frame(width: contentSize.width, height: contentSize.height)
        .scaleEffect(revealTree ? (isHighlighted ? 1.1 : 1.0) : 0.6)
        .opacity(revealTree ? interactionOpacity : 0)
        .offset(y: revealTree ? 0 : 8)
        .animation(animation, value: revealTree)
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: isHighlighted)
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: interactionOpacity)
    }

    private var circleSize: CGFloat {
        switch node.tier {
        case 0: return nodeSize + 8
        case 1: return nodeSize + 2
        case 2: return nodeSize - 2
        default: return nodeSize - 6
        }
    }

    private static func fallbackLabelLayout(for node: FoodWebGraphNode) -> FoodWebLabelLayout {
        let width: CGFloat = node.tier == 0 ? 148 : 144
        let height: CGFloat = 34
        let frame = CGRect(
            x: -width / 2,
            y: node.circleSize / 2 + 12,
            width: width,
            height: height
        )
        return FoodWebLabelLayout(text: node.title, frame: frame, lineLimit: 2)
    }

    private static func contentSize(circleSize: CGFloat, labelFrame: CGRect) -> CGSize {
        let radiusX = max(circleSize / 2, abs(labelFrame.minX), abs(labelFrame.maxX))
        let radiusY = max(circleSize / 2, abs(labelFrame.minY), abs(labelFrame.maxY))
        return CGSize(width: ceil(radiusX * 2), height: ceil(radiusY * 2))
    }

    @ViewBuilder
    private var nodeCircle: some View {
        switch node.kind {
        case .autotroph(_, let imageURL):
            if let imageURL, let url = URL(string: imageURL) {
                CachedCircleRemoteImage(
                    url: url,
                    maxPixelDimension: 96,
                    fallback: AnyView(FoodWebFallbackNodeView(
                        title: node.title,
                        symbol: "leaf.fill",
                        isProducer: true,
                        locationColors: location.bannerColors
                    ))
                )
            } else {
                FoodWebFallbackNodeView(
                    title: node.title,
                    symbol: "leaf.fill",
                    isProducer: true,
                    locationColors: location.bannerColors
                )
            }
        case .species(let species):
            if let urlString = species.imageUrl, let url = URL(string: urlString) {
                CachedCircleRemoteImage(
                    url: url,
                    maxPixelDimension: 96,
                    fallback: AnyView(FoodWebFallbackNodeView(
                        title: species.name,
                        symbol: speciesFallbackSymbol(for: species.name),
                        isProducer: false,
                        locationColors: location.bannerColors
                    ))
                )
            } else {
                FoodWebFallbackNodeView(
                    title: species.name,
                    symbol: speciesFallbackSymbol(for: species.name),
                    isProducer: false,
                    locationColors: location.bannerColors
                )
            }
        }
    }

    private var animation: Animation {
        .spring(response: 0.62, dampingFraction: 0.86)
            .delay(Double(node.tier) * 0.1 + Double(node.orderInTier) * 0.035)
    }

    private func speciesFallbackSymbol(for name: String) -> String {
        let lowered = name.lowercased()
        if lowered.contains("wolf") || lowered.contains("coyote") || lowered.contains("fox") {
            return "hare.fill"
        }
        if lowered.contains("bear") {
            return "tortoise.fill"
        }
        if lowered.contains("eagle") || lowered.contains("falcon") || lowered.contains("hawk") {
            return "bird.fill"
        }
        if lowered.contains("fish") || lowered.contains("seal") || lowered.contains("otter") {
            return "fish.fill"
        }
        return "pawprint.fill"
    }
}

private extension FoodWebGraphNode {
    var circleSize: CGFloat {
        switch tier {
        case 0: return 84
        case 1: return 78
        case 2: return 74
        default: return 70
        }
    }
}

private extension Array {
    func removeDuplicates() -> [Element] where Element: Hashable {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }

    func removeDuplicates<Key: Hashable>(by keyPath: (Element) -> Key) -> [Element] {
        var seen = Set<Key>()
        return filter { seen.insert(keyPath($0)).inserted }
    }
}

private struct CachedRemoteImage<Content: View, Placeholder: View>: View {
    let url: URL
    let maxPixelDimension: CGFloat
    let content: (Image) -> Content
    let placeholder: Placeholder

    @State private var image: UIImage?
    @State private var isLoading = false
    @Environment(\.displayScale) private var displayScale

    init(
        url: URL,
        maxPixelDimension: CGFloat,
        @ViewBuilder content: @escaping (Image) -> Content,
        @ViewBuilder placeholder: () -> Placeholder
    ) {
        self.url = url
        self.maxPixelDimension = maxPixelDimension
        self.content = content
        self.placeholder = placeholder()
        self._image = State(wrappedValue: nil)
    }

    var body: some View {
        Group {
            if let image {
                content(Image(uiImage: image))
            } else {
                placeholder
            }
        }
        .task(id: url) {
            await loadImage(displayScale: displayScale)
        }
    }

    private func loadImage(displayScale: CGFloat) async {
        let pixelSize = maxPixelDimension * displayScale

        if let cached = SpeciesImageCache.shared.image(for: url, maxPixelDimension: pixelSize) {
            await MainActor.run {
                image = cached
            }
            return
        }

        guard !isLoading else { return }
        await MainActor.run { isLoading = true }

        defer {
            Task { @MainActor in
                isLoading = false
            }
        }

        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .returnCacheDataElseLoad
            let (data, _) = try await URLSession.shared.data(for: request)
            try Task.checkCancellation()

            guard let decoded = downsampledImage(from: data, maxPixelDimension: pixelSize, scale: displayScale) else {
                return
            }

            SpeciesImageCache.shared.store(decoded, for: url, maxPixelDimension: pixelSize)
            await MainActor.run {
                image = decoded
            }
        } catch {
            // Leave the placeholder in place.
        }
    }
}

private struct CachedCircleRemoteImage<Fallback: View>: View {
    let url: URL
    let maxPixelDimension: CGFloat
    let fallback: Fallback

    var body: some View {
        CachedRemoteImage(
            url: url,
            maxPixelDimension: maxPixelDimension,
            content: { image in
                image
                    .resizable()
                    .scaledToFill()
            },
            placeholder: {
                fallback
            }
        )
        .clipShape(Circle())
        .overlay(
            Circle().strokeBorder(Color.white.opacity(0.96), lineWidth: 3)
        )
    }
}

private final class SpeciesImageCache {
    static let shared = SpeciesImageCache()

    private let memory = NSCache<NSString, UIImage>()
    private let directory: URL = {
        let base = FileManager.default
            .urls(for: .cachesDirectory, in: .userDomainMask)
            .first ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let directory = base.appendingPathComponent("SpeciesImageCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }()

    private init() {
        memory.countLimit = 128
    }

    func image(for url: URL, maxPixelDimension: CGFloat) -> UIImage? {
        let key = cacheKey(for: url, maxPixelDimension: maxPixelDimension)
        if let cached = memory.object(forKey: key) {
            return cached
        }

        let path = fileURL(for: url, maxPixelDimension: maxPixelDimension)
        guard let data = try? Data(contentsOf: path),
              let image = UIImage(data: data) else {
            return nil
        }

        memory.setObject(image, forKey: key)
        return image
    }

    func store(_ image: UIImage, for url: URL, maxPixelDimension: CGFloat) {
        let key = cacheKey(for: url, maxPixelDimension: maxPixelDimension)
        memory.setObject(image, forKey: key)

        let fileURL = fileURL(for: url, maxPixelDimension: maxPixelDimension)
        DispatchQueue.global(qos: .utility).async {
            let data = Self.compressedData(for: image)
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private func cacheKey(for url: URL, maxPixelDimension: CGFloat) -> NSString {
        NSString(string: "\(url.absoluteString)#\(Int(maxPixelDimension.rounded(.up)))")
    }

    private func fileURL(for url: URL, maxPixelDimension: CGFloat) -> URL {
        let key = cacheKey(for: url, maxPixelDimension: maxPixelDimension)
        return directory.appendingPathComponent(Self.fileName(for: key as String))
    }

    private static func compressedData(for image: UIImage) -> Data {
        if let cgImage = image.cgImage {
            switch cgImage.alphaInfo {
            case .none, .noneSkipFirst, .noneSkipLast:
                if let jpegData = image.jpegData(compressionQuality: 0.9) {
                    return jpegData
                }
            default:
                break
            }
        }

        return image.pngData() ?? Data()
    }

    private static func fileName(for key: String) -> String {
        var hash: UInt64 = 5381
        for byte in key.utf8 {
            hash = hash &* 33 &+ UInt64(byte)
        }
        return String(hash, radix: 16)
    }
}

private func downsampledImage(from data: Data, maxPixelDimension: CGFloat, scale: CGFloat) -> UIImage? {
    let sourceOptions: [CFString: Any] = [
        kCGImageSourceShouldCache: false
    ]

    guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
        return nil
    }

    let thumbnailOptions: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceShouldCacheImmediately: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: max(1, Int(maxPixelDimension.rounded(.up)))
    ]

    guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else {
        return nil
    }

    return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
}

private struct FoodWebFallbackNodeView: View {
    let title: String
    let symbol: String
    let isProducer: Bool
    let locationColors: [Color]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: fallbackColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(.white.opacity(0.12))
                .frame(width: 34, height: 34)
                .overlay {
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))
                }
                .offset(y: -8)

            Text(nodeInitials)
                .font(.system(size: 18, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
                .padding(.top, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(Circle())
        .overlay(
            Circle().strokeBorder(Color.white.opacity(0.95), lineWidth: 3)
        )
    }

    private var nodeInitials: String {
        let words = title.split(separator: " ").prefix(2)
        let letters = words.compactMap { $0.first }.map(String.init)
        let initials = letters.joined()
        return initials.isEmpty ? String(title.prefix(1)) : initials
    }

    private var fallbackColors: [Color] {
        let base = isProducer
            ? [Color(red: 0.24, green: 0.52, blue: 0.31), Color(red: 0.18, green: 0.36, blue: 0.22)]
            : [Color(red: 0.20, green: 0.40, blue: 0.66), Color(red: 0.12, green: 0.24, blue: 0.42)]
        return base + Array(locationColors.prefix(1))
    }
}

private struct CyclingFoodWebGlyphView: View {
    @State private var symbolIndex = 0
    @State private var isTransitioning = false
    @Environment(\.colorScheme) private var colorScheme

    private let symbols = [
        "bird",
        "hare",
        "tortoise",
        "fish",
        "ant",
        "ladybug",
    ]

    var body: some View {
        ZStack {
            Circle()
                .fill(colorScheme == .dark ? Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0) : Color.blue.opacity(0.05))

            Image(systemName: symbols[symbolIndex])
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(Color.blue)
                .contentTransition(.symbolEffect(.replace.magic(fallback: .replace)))
                .scaleEffect(isTransitioning ? 0.94 : 1.0)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard !Task.isCancelled else { break }
                withAnimation(.easeInOut(duration: 0.16)) {
                    isTransitioning = true
                }
                try? await Task.sleep(nanoseconds: 180_000_000)
                guard !Task.isCancelled else { break }
                withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
                    symbolIndex = (symbolIndex + 1) % symbols.count
                }
                try? await Task.sleep(nanoseconds: 120_000_000)
                guard !Task.isCancelled else { break }
                withAnimation(.easeOut(duration: 0.18)) {
                    isTransitioning = false
                }
            }
        }
    }
}

private struct MarkdownText: View {
    let text: String

    private enum ParsedLine {
        case bullet(AttributedString)
        case paragraph(AttributedString)
    }

    private var parsedLines: [ParsedLine] {
        text.components(separatedBy: "\n").compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { return nil }
            if line.hasPrefix("- ") || line.hasPrefix("* ") {
                let content = String(line.dropFirst(2))
                let attr = (try? AttributedString(markdown: content)) ?? AttributedString(content)
                return .bullet(attr)
            }
            let attr = (try? AttributedString(markdown: line)) ?? AttributedString(line)
            return .paragraph(attr)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(parsedLines.enumerated()), id: \.offset) { _, line in
                switch line {
                case .bullet(let attr):
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").foregroundStyle(.secondary)
                        Text(attr)
                    }
                case .paragraph(let attr):
                    Text(attr)
                }
            }
        }
        .font(.subheadline)
        .fontWidth(.expanded)
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AskAIBar: View {
    let context: String

    @State private var query = ""
    @State private var response = ""
    @State private var isLoading = false
    @State private var session: LanguageModelSession?
    @FocusState private var isFocused: Bool

    private let model = SystemLanguageModel.default

    private var inputPlaceholder: String {
        isLoading ? "Thinking..." : "Ask Sequoia..."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !response.isEmpty {
                Group {
                    MarkdownText(text: response)
                        .contentTransition(.opacity)
                }
                .padding(16)
                .fixedSize(horizontal: false, vertical: true)
                .glassEffect(in: .rect(cornerRadius: 20))
                .padding(.horizontal, 16)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.body)
                    .foregroundStyle(isAvailable ? .primary : .secondary)

                TextField(inputPlaceholder, text: $query)
                    .font(.body)
                    .focused($isFocused)
                    .disabled(isLoading || !isAvailable)
                    .onSubmit { Task { await send() } }

            }
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .glassEffect(.regular.interactive())
            .padding(.horizontal, 16)
        }
        .padding(.bottom, 8)
        .onAppear { isFocused = true }
    }

    private var isAvailable: Bool {
        if case .available = model.availability { return true }
        return false
    }

    private func send() async {
        guard !query.isEmpty, !isLoading else { return }
        let prompt = query
        query = ""
        isLoading = true
        response = ""

        if session == nil {
            session = LanguageModelSession(instructions: """
                You are Sequoia, a knowledgeable and friendly nature and ecology guide. \
                Answer questions concisely and engagingly in 2–3 sentences unless more detail is clearly needed. \
                Context about what the user is currently viewing: \(context)
                """)
        }

        do {
            let stream = session!.streamResponse(to: prompt)
            for try await partial in stream {
                withAnimation(.easeIn(duration: 0.15)) {
                    response = partial.content
                }
            }
        } catch {
            response = "Sorry, I couldn't respond to that."
        }

        isLoading = false
    }
}

private struct ChatMessage: Identifiable {
    enum Role {
        case assistant
        case user
    }

    let id = UUID()
    let role: Role
    var content: String
}

private struct ChatBubble: View {
    let message: ChatMessage

    private var isAssistant: Bool {
        message.role == .assistant
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            if isAssistant {
                bubble
                Spacer(minLength: 32)
            } else {
                Spacer(minLength: 32)
                bubble
            }
        }
    }

    private var bubble: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isAssistant {
                MarkdownText(text: message.content)
                    .font(.subheadline)
            } else {
                Text(message.content)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: 320, alignment: .leading)
        .background(
            isAssistant ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(Color.green.opacity(0.18))
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(isAssistant ? 0.24 : 0.22), lineWidth: 1)
        )
    }
}

private struct ParkAIChatSheet: View {
    let location: Location
    let cityStateSubtitle: String?
    let weatherSnapshot: WeatherService.Snapshot?
    let contextSummary: String

    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool
    @State private var draft = ""
    @State private var messages: [ChatMessage] = []
    @State private var session: LanguageModelSession?
    @State private var isLoading = false
    @State private var scrollToken = 0
    private let model = SystemLanguageModel.default

    private var isAvailable: Bool {
        if case .available = model.availability { return true }
        return false
    }

    private var displayName: String {
        location.name.replacingOccurrences(of: " National Park", with: "")
    }

    @ViewBuilder
    private var parkThumbnail: some View {
        Group {
            if let assetName = location.bannerAssetName {
                Image(assetName)
                    .resizable()
                    .scaledToFill()
            } else if let urlString = location.bannerUrl, let url = URL(string: urlString) {
                CachedRemoteImage(
                    url: url,
                    maxPixelDimension: 220,
                    content: { image in
                        image
                            .resizable()
                            .scaledToFill()
                    },
                    placeholder: {
                        Color(.systemGray5)
                    }
                )
            } else {
                ZStack {
                    Color(.systemGray5)
                    Image(systemName: location.icon)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 34, height: 34)
        .clipShape(Circle())
    }

    private var suggestedPrompts: [String] {
        var prompts = [
            "What makes \(displayName) ecologically distinctive?",
            "What species should I pay attention to here?",
            "What are the biggest threats in this park?"
        ]

        if weatherSnapshot != nil {
            prompts.insert("Is the current weather good for a visit?", at: 2)
        }

        if let cityStateSubtitle {
            prompts.append("How does \(cityStateSubtitle) influence a visit?")
        }

        return prompts
    }

    private var systemInstructions: String {
        """
        You are Sequoia, a knowledgeable park naturalist embedded in a chat for \(location.name).
        Keep responses grounded in the provided park context and answer specifically for this park.
        Use the park description, species list, threats, live threat assessments, and weather snapshot when relevant.
        If the user asks for a recommendation, tailor it to the park's terrain, ecology, and conditions.
        Be concise and practical, usually 2-4 short sentences, but provide more detail when the user asks.
        If the context does not support a claim, say so rather than inventing details.
        Context: \(contextSummary)
        """
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(.systemBackground),
                        Color(.systemBackground).opacity(0.96),
                        Color(.systemGray6).opacity(0.72)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    header

                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 14) {
                                ForEach(messages) { message in
                                    ChatBubble(message: message)
                                }

                                Color.clear
                                    .frame(height: 1)
                                    .id("chat-bottom")
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                            .padding(.bottom, 14)
                        }
                        .onAppear {
                            proxy.scrollTo("chat-bottom", anchor: .bottom)
                        }
                        .onChange(of: scrollToken) { _, _ in
                            withAnimation(.easeOut(duration: 0.2)) {
                                proxy.scrollTo("chat-bottom", anchor: .bottom)
                            }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    if messages.isEmpty {
                        promptStrip
                    }

                    composer
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .fontWidth(.expanded)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                parkThumbnail

                VStack(alignment: .leading, spacing: 3) {
                    Text(displayName)
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)

                    if let cityStateSubtitle {
                        Text(cityStateSubtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 0)

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline.weight(.medium))
                        .frame(width: 40, height: 40)
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 34)
        .padding(.bottom, 8)
    }

    private var promptStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Try asking")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(suggestedPrompts.enumerated()), id: \.offset) { _, prompt in
                        Button {
                            Task { await send(prompt: prompt) }
                        } label: {
                            Text(prompt)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Color.green.opacity(0.18), in: Capsule())
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.green.opacity(0.22), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(isLoading || !isAvailable)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .padding(.bottom, 6)
    }

    private var composer: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.body)
                    .foregroundStyle(isAvailable ? .primary : .secondary)

                TextField(isAvailable ? "Ask about this park..." : "AI unavailable on this device", text: $draft, axis: .vertical)
                    .font(.body)
                    .focused($isFocused)
                    .lineLimit(1...4)
                    .disabled(isLoading || !isAvailable)
                    .submitLabel(.send)
                    .onSubmit {
                        Task { await send() }
                    }

                Button {
                    Task { await send() }
                } label: {
                    Image(systemName: isLoading ? "hourglass" : "arrow.up.circle.fill")
                        .font(.title3)
                        .foregroundStyle(isLoading || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .secondary : .primary)
                }
                .disabled(isLoading || !isAvailable || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .glassEffect(.regular.interactive())

            if !isAvailable {
                Text("AI assistance isn't available on this device.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }

    private func send(prompt: String? = nil) async {
        let text = (prompt ?? draft).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isLoading, isAvailable else { return }

        draft = ""
        isFocused = false
        messages.append(ChatMessage(role: .user, content: text))
        messages.append(ChatMessage(role: .assistant, content: ""))
        isLoading = true
        scrollToken += 1

        if session == nil {
            session = LanguageModelSession(instructions: systemInstructions)
        }

        do {
            let stream = session!.streamResponse(to: text)
            for try await partial in stream {
                if Task.isCancelled { break }
                withAnimation(.easeIn(duration: 0.15)) {
                    if !messages.isEmpty {
                        messages[messages.count - 1].content = partial.content
                        scrollToken += 1
                    }
                }
            }
        } catch {
            if !messages.isEmpty {
                messages[messages.count - 1].content = "Sorry, I couldn't respond right now."
                scrollToken += 1
            }
        }

        isLoading = false
    }
}

private struct EndangermentBar: View {
    let rating: EndangermentRating

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Conservation Status")
                .font(.title3)
                .fontWeight(.medium)
                .padding(.horizontal, 20)

            HStack(spacing: 3) {
                ForEach(EndangermentRating.allCases.indices, id: \.self) { index in
                    let level = EndangermentRating.allCases[index]
                    let corners: UIRectCorner = {
                        if index == 0 { return [.topLeft, .bottomLeft] }
                        if index == EndangermentRating.allCases.count - 1 { return [.topRight, .bottomRight] }
                        return []
                    }()

                    VStack(spacing: 5) {
                        RoundedCornersShape(corners: corners, radius: 4)
                            .fill(level.color.opacity(level == rating ? 1.0 : 0.2))
                            .frame(height: 28)
                            .overlay {
                                if level == rating {
                                    Text(level.abbreviation)
                                        .font(.caption2)
                                        .fontWeight(.medium)
                                        .foregroundStyle(.white)
                                }
                            }
                        Text(level.abbreviation)
                            .font(.system(size: 9))
                            .foregroundStyle(level == rating ? .primary : .secondary)
                    }
                }
            }
            .padding(.horizontal, 20)

            Text(rating.abbreviation)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(rating.color)
                .padding(.horizontal, 20)
        }
    }
}

struct SpeciesDetailSheet: View {
    let species: Species
    let locationColors: [Color]

    @Environment(\.dismiss) private var dismiss
    @State private var showAIBar = false
    private let model = SystemLanguageModel.default

    private var info: SpeciesInfoJSON? { speciesInfoMap[species.name] }
    private var diet: String? { speciesDietMap[species.name] }
    private var iucnSummary: IUCNRedListService.AssessmentSummary? {
        IUCNRedListService.localAssessment(for: species.name)
    }
    private var iucnStatusRationale: String? {
        iucnSummary.map { conservationOverviewRationale(for: species.name, summary: $0) }
    }

    private var aiContext: String {
        var parts = ["The user is viewing the \(species.name)."]
        if let info {
            if let description = info.description {
                parts.append(description)
            }
        }
        if let rating = iucnSummary?.endangermentRating {
            parts.append("Conservation status: \(rating.rawValue).")
        }
        if let diet {
            parts.append("Diet: \(diet)")
        }
        return parts.joined(separator: " ")
    }

    private var banner: some View {
        VStack(spacing: 16) {
            Group {
                if let urlString = (species.imageUrl?.isEmpty == false ? species.imageUrl : info?.imageUrl), let url = URL(string: urlString) {
                    CachedRemoteImage(
                        url: url,
                        maxPixelDimension: 540,
                        content: { image in
                            image
                                .resizable()
                                .scaledToFill()
                        },
                        placeholder: {
                            Color(.systemGray5)
                        }
                    )
                } else {
                    Color(.systemGray5)
                }
            }
            .frame(width: 280, height: 280)
            .clipShape(Circle())
            .overlay {
                Circle()
                    .strokeBorder(Color.white.opacity(0.96), lineWidth: 6)
            }
            .shadow(color: .black.opacity(0.12), radius: 16, x: 0, y: 8)
            .padding(.top, 44)

            Text(species.name)
                .font(.title)
                .fontWeight(.medium)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .allowsTightening(true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 12)
        .background(Color(.systemBackground))
        .clipShape(BottomRoundedRectangle(radius: 48))
    }

    private var speciesContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                banner

                VStack(alignment: .leading, spacing: 8) {
                    if let description = info?.description {
                        Text(description)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .padding(.top, 4)
                    }

                    if let diet {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("What It Eats", systemImage: "leaf.fill")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundStyle(.secondary)

                            Text(diet)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .padding(.top, 16)
                    }

                    if let rating = iucnSummary?.endangermentRating {
                        EndangermentBar(rating: rating)
                            .padding(.top, 24)
                            .padding(.horizontal, -20)
                    }

                    if let iucnStatusRationale {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Overview", systemImage: "sparkles")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundStyle(.secondary)

                            Text(iucnStatusRationale)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .padding(.top, 16)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 28)
                .padding(.bottom)
                .padding(.horizontal, 20)
                .background(Color(.systemBackground))
            }
        }
        .ignoresSafeArea(edges: .top)
        .safeAreaInset(edge: .bottom) {
            if showAIBar {
                AskAIBar(context: aiContext)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    var body: some View {
        NavigationStack {
            speciesContent
                .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Label("Close", systemImage: "xmark")
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ShareLink(item: species.name)
                    Button("Ask AI", systemImage: "sparkles") {
                        withAnimation(.spring) { showAIBar.toggle() }
                    }
                } label: {
                    Label("Actions", systemImage: "ellipsis.circle")
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .fontWidth(.expanded)
    }

    private static let atRiskOverviewCopy: [String: (threat: String, impact: String)] = [
        "american bison": (
            threat: "Habitat fragmentation and herd confinement",
            impact: "are limiting gene flow and reducing resilience in small free-ranging herds"
        ),
        "brewer's blackbird": (
            threat: "Wetland drainage and agricultural intensification",
            impact: "are shrinking nesting and foraging habitat"
        ),
        "california spotted owl": (
            threat: "Old-growth forest loss and high-severity wildfire",
            impact: "are reducing nesting habitat and fragmenting occupied territories"
        ),
        "dunlin": (
            threat: "Coastal wetland loss and shoreline disturbance",
            impact: "are reducing stopover foraging habitat"
        ),
        "gila monster": (
            threat: "Habitat fragmentation and illegal collection",
            impact: "are reducing burrow availability and juvenile survival"
        ),
        "greater yellowlegs": (
            threat: "Tidal wetland loss and human disturbance",
            impact: "are reducing migration stopover habitat and foraging success"
        ),
        "island fox": (
            threat: "Introduced disease and predation pressure from nonnative species",
            impact: "are suppressing juvenile survival and slowing island recovery"
        ),
        "killdeer": (
            threat: "Wetland drainage and shoreline development",
            impact: "are reducing open nesting habitat and chick survival"
        ),
        "least sandpiper": (
            threat: "Tidal marsh loss and coastal disturbance",
            impact: "are reducing migration stopover habitat"
        ),
        "loggerhead shrike": (
            threat: "Grassland conversion and prey decline",
            impact: "are reducing hunting success and fledgling recruitment"
        ),
        "long-billed dowitcher": (
            threat: "Wetland drainage and mudflat loss",
            impact: "are reducing refueling habitat along migration routes"
        ),
        "olive-sided flycatcher": (
            threat: "Logging and insect declines",
            impact: "are reducing nesting territory quality and food availability"
        ),
        "rufous hummingbird": (
            threat: "Climate-driven shifts in flowering times and habitat loss",
            impact: "are reducing nectar availability during migration and breeding"
        ),
        "spotted owl": (
            threat: "Old-growth forest loss and barred owl competition",
            impact: "are reducing nesting territory occupancy and reproductive output"
        ),
        "western sandpiper": (
            threat: "Coastal wetland loss and human disturbance",
            impact: "are reducing migration stopover efficiency"
        ),
        "yellow-billed loon": (
            threat: "Arctic lake change and shoreline disturbance",
            impact: "are reducing nesting success and chick survival"
        ),
        "black swift": (
            threat: "Reduced aerial insect prey and disturbance at nesting waterfalls",
            impact: "are reducing reproductive success"
        ),
        "evening grosbeak": (
            threat: "Conifer seed decline and forest change",
            impact: "are reducing winter food availability and population stability"
        ),
        "horned grebe": (
            threat: "Wetland drainage and degradation",
            impact: "are reducing nesting and brood-rearing habitat"
        ),
        "lahontan cutthroat trout": (
            threat: "Dams, water diversions, and nonnative trout",
            impact: "are fragmenting spawning runs and isolating remnant populations"
        ),
        "marbled godwit": (
            threat: "Prairie wetland drainage",
            impact: "are reducing nesting habitat and migration stopovers"
        ),
        "pinyon jay": (
            threat: "Pinyon-juniper woodland loss and mast failure",
            impact: "are reducing breeding success and juvenile recruitment"
        ),
        "yellow-billed magpie": (
            threat: "West Nile virus and oak woodland loss",
            impact: "are reducing overwinter survival and recruitment"
        ),
        "california condor": (
            threat: "Lead poisoning from scavenged carcasses and habitat disturbance",
            impact: "are reducing adult survival and chick recruitment"
        ),
        "desert tortoise": (
            threat: "Habitat fragmentation and road mortality",
            impact: "are reducing burrow use and juvenile recruitment"
        ),
        "blue whale": (
            threat: "Ship strikes and fishing-gear entanglement",
            impact: "are reducing adult survival and calf recruitment"
        ),
        "little brown myotis": (
            threat: "White-nose syndrome",
            impact: "is collapsing hibernating colonies and slowing regional recovery"
        ),
        "mountain yellow-legged frog": (
            threat: "Chytrid fungus and introduced trout",
            impact: "are eliminating breeding populations and larval survival"
        ),
        "tricolored blackbird": (
            threat: "Wetland conversion and colony disturbance",
            impact: "are shrinking breeding colonies and lowering reproductive output"
        )
    ]

    private func conservationOverviewRationale(for speciesName: String, summary: IUCNRedListService.AssessmentSummary) -> String {
        guard let rating = summary.endangermentRating else {
            return "This species is being tracked because conservation conditions need closer review."
        }

        let normalizedName = speciesName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let copy = Self.atRiskOverviewCopy[normalizedName] {
            return "\(copy.threat) is \(copy.impact), placing this species at risk of reclassification to \(nextIUCNStatusLevel(after: rating))."
        }

        switch rating {
        case .leastConcern:
            return "This species has no immediate threats to its population. Habitat and environmental conditions remain stable."
        case .nearThreatened:
            return "Habitat change and other pressures are beginning to outpace recovery, placing this species at risk of reclassification to Vulnerable."
        case .vulnerable:
            return "Habitat loss, disturbance, and environmental stress are reducing population resilience, placing this species at risk of reclassification to Endangered."
        case .endangered:
            return "Major habitat loss, fragmentation, and human pressure are driving population decline, placing this species at risk of reclassification to Critically Endangered."
        case .criticallyEndangered:
            return "Severe habitat loss, small population size, and ongoing pressure leave little room for recovery, placing this species at risk of reclassification to Extinct in the Wild."
        case .extinctInWild:
            return "It survives only in captivity or managed settings after severe decline in the wild, placing this species at risk of reclassification to Extinct."
        case .extinct:
            return "It has no surviving wild or captive populations."
        }
    }

    private func nextIUCNStatusLevel(after rating: EndangermentRating) -> String {
        switch rating {
        case .leastConcern:
            return EndangermentRating.nearThreatened.rawValue
        case .nearThreatened:
            return EndangermentRating.vulnerable.rawValue
        case .vulnerable:
            return EndangermentRating.endangered.rawValue
        case .endangered:
            return EndangermentRating.criticallyEndangered.rawValue
        case .criticallyEndangered:
            return EndangermentRating.extinctInWild.rawValue
        case .extinctInWild:
            return EndangermentRating.extinct.rawValue
        case .extinct:
            return EndangermentRating.extinct.rawValue
        }
    }
}

private struct SpeciesJSON: Decodable {
    let name: String
    let imageUrl: String
}

private struct LocationJSON: Decodable {
    let name: String
    let latitude: Double
    let longitude: Double
    let bannerUrl: String?
    let bannerAssetName: String?
    let description: String?
    let threats: [ParkThreatJSON]?
    let species: [SpeciesJSON]?
}

private struct ParkThreatJSON: Decodable {
    let title: String
    let summary: String
}

private struct SpeciesInfoJSON: Decodable {
    let description: String?
    let imageUrl: String?
}

private func loadSpeciesInfo() -> [String: SpeciesInfoJSON] {
    guard let url = Bundle.main.url(forResource: "species", withExtension: "json"),
          let data = try? Data(contentsOf: url),
          let dict = try? JSONDecoder().decode([String: SpeciesInfoJSON].self, from: data) else {
        return [:]
    }
    return dict
}

private let speciesInfoMap: [String: SpeciesInfoJSON] = loadSpeciesInfo()

private func speciesInfoImageURL(for speciesName: String) -> String? {
    guard let imageURL = speciesInfoMap[speciesName]?.imageUrl, !imageURL.isEmpty else {
        return nil
    }
    return imageURL
}

private let speciesDietEntries: [(String, String)] = [
    ("Grizzly Bear", "Fish, berries, roots, insects, small mammals, and carrion."),
    ("Gray Wolf", "Mainly elk and deer; also moose, bison calves, and smaller mammals."),
    ("American Bison", "Mostly grasses and sedges."),
    ("Elk", "Grasses, sedges, shrubs, and forbs."),
    ("Bald Eagle", "Primarily fish, plus waterfowl, carrion, and small mammals."),
    ("River Otter", "Fish, crayfish, frogs, and other aquatic prey."),
    ("California Condor", "Carrion, especially large mammal carcasses."),
    ("Bighorn Sheep", "Grasses, shrubs, forbs, and lichens."),
    ("Mule Deer", "Leaves, twigs, grasses, forbs, and shrubs."),
    ("Mountain Lion", "Deer, elk, smaller mammals, and occasionally livestock."),
    ("Ringtail Cat", "Small mammals, birds, insects, fruits, and eggs."),
    ("Peregrine Falcon", "Mostly medium-sized birds such as pigeons and shorebirds."),
    ("Desert Tortoise", "Desert grasses, wildflowers, herbs, and cactus pads."),
    ("Kit Fox", "Rabbits, rodents, insects, birds, and reptiles."),
    ("Roadrunner", "Lizards, snakes, insects, rodents, and occasionally fruit."),
    ("Raven", "Carrion, insects, seeds, grains, eggs, and small animals."),
    ("Coyote", "Rodents, rabbits, fruits, insects, carrion, and small prey."),
    ("Jackrabbit", "Grasses, herbs, shrubs, and other green vegetation."),
    ("Chuckwalla", "Leaves, flowers, fruit, and other plant material."),
    ("Black Bear", "Berries, nuts, insects, roots, fish, carrion, and sometimes small mammals."),
    ("Steller's Jay", "Seeds, nuts, berries, insects, eggs, and scraps from campsites."),
    ("Marmot", "Grasses, herbs, flowers, seeds, and roots."),
    ("Golden Eagle", "Rabbits, ground squirrels, rodents, and occasionally young ungulates."),
    ("American Pika", "Grasses, flowers, leaves, and alpine herbs."),
    ("Wolverine", "Carrion, rodents, birds, eggs, berries, and small mammals."),
    ("California Sea Lion", "Fish and squid."),
    ("Island Fox", "Insects, fruits, rodents, lizards, and bird eggs."),
    ("Harbor Seal", "Fish, squid, and crustaceans."),
    ("Brown Pelican", "Small fish."),
    ("Blue Whale", "Krill."),
    ("Osprey", "Fish."),
    ("Brandt's Cormorant", "Fish."),
    ("Northern Anchovy", "Plankton and tiny drifting organisms."),
    ("Market Squid", "Tiny drifting organisms in the open ocean."),
    ("Krill", "Phytoplankton."),
    ("Pine Marten", "Squirrels, birds, insects, berries, and eggs."),
    ("Moose", "Aquatic plants, leaves, twigs, and shrubs."),
    ("Mountain Goat", "Grasses, herbs, mosses, lichens, and shrubs."),
    ("Douglas Squirrel", "Seeds, fungi, cones, buds, and green plant matter."),
    ("Western Gray Squirrel", "Acorns, pine seeds, fungi, buds, and berries."),
    ("Clark's Nutcracker", "Pine seeds, insects, berries, and occasional carrion."),
    ("California Spotted Owl", "Small mammals, birds, and large insects."),
    ("Great Gray Owl", "Mostly voles and other small mammals."),
    ("American Beaver", "Bark, twigs, leaves, and aquatic plants."),
    ("Pronghorn", "Forbs, shrubs, sage, and grasses."),
    ("Trumpeter Swan", "Aquatic vegetation, pondweed, roots, and shoots."),
    ("Canada Lynx", "Snowshoe hares and other small mammals."),
    ("Snowshoe Hare", "Grasses, twigs, bark, forbs, and shrubs."),
    ("Great Horned Owl", "Rabbits, rodents, birds, and reptiles."),
    ("Desert Cottontail", "Grasses, herbs, cactus, and shrubs."),
    ("Bobcat", "Rabbits, rodents, birds, reptiles, and insects."),
    ("Gila Monster", "Eggs, small mammals, birds, reptiles, and carrion."),
    ("Kangaroo Rat", "Seeds, grasses, leaves, and desert shrubs."),
    ("Cactus Wren", "Insects, seeds, fruit, and cactus fruits."),
    ("Burrowing Owl", "Insects, small rodents, reptiles, and seeds."),
    ("Desert Iguana", "Flowers, leaves, buds, fruit, and seeds."),
    ("Elephant Seal", "Fish and squid."),
    ("Brandt's Cormorant", "Fish."),
    ("Western Gull", "Fish, marine invertebrates, eggs, and carrion."),
    ("Golden-mantled Ground Squirrel", "Seeds, fungi, grasses, and flowers."),
    ("Mountain Chickadee", "Insects, seeds, buds, and spiders."),
    ("Rainbow Trout", "Aquatic insects, crustaceans, and small fish."),
    ("Lahontan Cutthroat Trout", "Aquatic insects, crustaceans, and smaller fish."),
    ("Kokanee Salmon", "Zooplankton and aquatic insects."),
    ("Black-headed Grosbeak", "Insects, caterpillars, seeds, berries, and fruit."),
    ("Yellow-rumped Warbler", "Insects in summer; berries and waxy fruits in winter."),
    ("Red-winged Blackbird", "Seeds, insects, grain, and aquatic plant material."),
    ("Tricolored Blackbird", "Seeds and insects."),
    ("House Finch", "Seeds, buds, and fruits."),
    ("Pine Siskin", "Seeds, buds, and insects."),
    ("American Goldfinch", "Seeds, buds, and fruits."),
    ("Lesser Goldfinch", "Seeds, buds, and insects."),
    ("Cassin's Finch", "Seeds, buds, and fruits."),
    ("Purple Finch", "Seeds, buds, and berries."),
    ("California Quail", "Seeds, leaves, berries, and insects."),
    ("Wood Duck", "Aquatic plants, seeds, acorns, and insects."),
    ("Northern Pintail", "Seeds, aquatic plants, and small invertebrates."),
    ("American Wigeon", "Aquatic plants and grasses."),
    ("Mallard", "Aquatic plants, seeds, insects, and small invertebrates."),
    ("Canada Goose", "Grasses, sedges, aquatic plants, and grains."),
    ("Tundra Swan", "Aquatic vegetation, pondweeds, and roots."),
    ("Mountain Chickadee", "Insects, seeds, buds, and spiders."),
    ("Steller's Jay", "Seeds, nuts, berries, insects, eggs, and scraps."),
    ("Western Bluebird", "Insects, berries, and fruits."),
    ("Northern Flicker", "Ants and other insects, plus fruit and seeds."),
    ("White-headed Woodpecker", "Insects, pine seeds, and mast."),
    ("Hairy Woodpecker", "Insects and seeds."),
    ("Downy Woodpecker", "Insects, seeds, and berries."),
    ("Cedar Waxwing", "Fruit and berries, with insects in summer."),
    ("Townsend's Solitaire", "Berries, especially juniper and mistletoe fruits."),
    ("Dark-eyed Junco", "Seeds and insects."),
    ("Chipping Sparrow", "Seeds and insects."),
    ("Fox Sparrow", "Seeds, insects, berries, and fruits."),
    ("California Gull", "Insects, fish, eggs, and carrion."),
    ("Common Raven", "Carrion, insects, seeds, eggs, and small animals."),
    ("Belted Kingfisher", "Fish."),
    ("Osprey", "Fish."),
    ("Bald Eagle", "Primarily fish, plus waterfowl, carrion, and small mammals."),
    ("Brown Creeper", "Insects and spiders."),
    ("Ruby-crowned Kinglet", "Small insects and spiders."),
    ("Golden-crowned Kinglet", "Small insects and spiders."),
]

private let speciesDietMap: [String: String] = speciesDietEntries.reduce(into: [:]) { result, entry in
    result[entry.0] = entry.1
}

private let speciesImageTagOverrides: [String: String] = [
    "American Beaver": "beaver",
    "American Bison": "bison",
    "American Pika": "pika",
    "Bald Eagle": "eagle",
    "Black Bear": "bear",
    "Bighorn Sheep": "sheep",
    "Blue Whale": "whale",
    "Bobcat": "cat",
    "Brandt's Cormorant": "bird",
    "Brown Pelican": "bird",
    "Burrowing Owl": "owl",
    "Cactus Wren": "bird",
    "California Condor": "bird",
    "California Sea Lion": "seal",
    "California Spotted Owl": "owl",
    "Canada Lynx": "lynx",
    "Clark's Nutcracker": "bird",
    "Chuckwalla": "lizard",
    "Coyote": "coyote",
    "Desert Cottontail": "rabbit",
    "Desert Iguana": "lizard",
    "Desert Tortoise": "tortoise",
    "Douglas Squirrel": "squirrel",
    "Elephant Seal": "seal",
    "Elk": "deer",
    "Gila Monster": "lizard",
    "Golden Eagle": "eagle",
    "Golden-mantled Ground Squirrel": "squirrel",
    "Gray Wolf": "wolf",
    "Great Gray Owl": "owl",
    "Great Horned Owl": "owl",
    "Grizzly Bear": "bear",
    "Harbor Seal": "seal",
    "Island Fox": "fox",
    "Jackrabbit": "rabbit",
    "Kangaroo Rat": "rodent",
    "Kokanee Salmon": "fish",
    "Kit Fox": "fox",
    "Lahontan Cutthroat Trout": "fish",
    "Marmot": "marmot",
    "Moose": "moose",
    "Mountain Chickadee": "bird",
    "Mountain Goat": "goat",
    "Mountain Lion": "cougar",
    "Mule Deer": "deer",
    "Osprey": "bird",
    "Peregrine Falcon": "bird",
    "Pine Marten": "marten",
    "Pronghorn": "deer",
    "Rainbow Trout": "fish",
    "Raven": "bird",
    "River Otter": "otter",
    "Roadrunner": "bird",
    "Ringtail Cat": "ringtail",
    "Snowshoe Hare": "rabbit",
    "Steller's Jay": "bird",
    "Trumpeter Swan": "bird",
    "Western Gray Squirrel": "squirrel",
    "Western Gull": "bird",
    "Wolverine": "wolverine",
]

private func stableImageSeed(for speciesName: String) -> String {
    var hash: UInt64 = 1469598103934665603

    for byte in speciesName.utf8 {
        hash ^= UInt64(byte)
        hash &*= 1099511628211
    }

    return String(hash)
}

private func speciesImageTag(for speciesName: String) -> String {
    if let override = speciesImageTagOverrides[speciesName] {
        return override
    }

    let lowercased = speciesName.lowercased()
    if lowercased.contains("owl") { return "owl" }
    if lowercased.contains("bear") { return "bear" }
    if lowercased.contains("wolf") { return "wolf" }
    if lowercased.contains("eagle") { return "eagle" }
    if lowercased.contains("falcon") { return "bird" }
    if lowercased.contains("pelican") || lowercased.contains("cormorant") || lowercased.contains("gull") || lowercased.contains("jay") || lowercased.contains("wren") || lowercased.contains("nutcracker") || lowercased.contains("swan") || lowercased.contains("roadrunner") {
        return "bird"
    }
    if lowercased.contains("seal") || lowercased.contains("otter") {
        return "seal"
    }
    if lowercased.contains("whale") {
        return "whale"
    }
    if lowercased.contains("trout") || lowercased.contains("salmon") || lowercased.contains("fish") {
        return "fish"
    }
    if lowercased.contains("squirrel") || lowercased.contains("marmot") || lowercased.contains("rat") {
        return "squirrel"
    }
    if lowercased.contains("hare") || lowercased.contains("rabbit") || lowercased.contains("jackrabbit") || lowercased.contains("cottontail") {
        return "rabbit"
    }
    if lowercased.contains("tortoise") || lowercased.contains("iguana") || lowercased.contains("monster") || lowercased.contains("lizard") || lowercased.contains("chuckwalla") {
        return "lizard"
    }
    if lowercased.contains("deer") || lowercased.contains("elk") || lowercased.contains("bison") || lowercased.contains("pronghorn") || lowercased.contains("moose") {
        return "deer"
    }
    if lowercased.contains("fox") {
        return "fox"
    }
    if lowercased.contains("lion") || lowercased.contains("bobcat") || lowercased.contains("cat") {
        return "cat"
    }
    if lowercased.contains("beaver") {
        return "beaver"
    }

    return "animal"
}

private func speciesImageURL(for speciesName: String) -> String {
    if let imageURL = speciesInfoImageURL(for: speciesName) {
        return imageURL
    }

    let tag = speciesImageTag(for: speciesName)
    let seed = stableImageSeed(for: speciesName)
    return "https://loremflickr.com/320/320/\(tag)?lock=\(seed)"
}

private func resolvedSpeciesImageURL(explicitURL: String?, speciesName: String, allowGenericFallback: Bool = true) -> String? {
    if let imageURL = speciesInfoImageURL(for: speciesName) {
        return imageURL
    }
    if let explicitURL, !explicitURL.isEmpty {
        return explicitURL
    }
    guard allowGenericFallback else {
        return nil
    }
    return speciesImageURL(for: speciesName)
}

private func expandedSpecies(for locationName: String, existing: [Species]) -> [Species] {
    let existingNames = Set(existing.map(\.name))
    var seenAdditions = Set<String>()
    let additions = additionalSpeciesNames(for: locationName)
        .filter { seenAdditions.insert($0).inserted }
        .filter { !existingNames.contains($0) }
        .map { Species(name: $0, imageUrl: resolvedSpeciesImageURL(explicitURL: nil, speciesName: $0)) }
    return existing + additions
}

private func additionalSpeciesNames(for locationName: String) -> [String] {
    let name = locationName.lowercased()

    let forestSpecies = [
        "American Beaver",
        "Bobcat",
        "California Spotted Owl",
        "Canada Lynx",
        "Clark's Nutcracker",
        "Douglas Squirrel",
        "Golden-mantled Ground Squirrel",
        "Great Gray Owl",
        "Great Horned Owl",
        "Mountain Chickadee",
        "Pine Marten",
        "Ringtail Cat",
        "Snowshoe Hare",
        "Western Gray Squirrel",
    ]

    let desertSpecies = [
        "Bobcat",
        "Burrowing Owl",
        "Cactus Wren",
        "Chuckwalla",
        "Desert Cottontail",
        "Desert Iguana",
        "Gila Monster",
        "Golden Eagle",
        "Great Horned Owl",
        "Kangaroo Rat",
        "Pronghorn",
        "Roadrunner",
        "Raven",
    ]

    let coastalSpecies = [
        "Bald Eagle",
        "Blue Whale",
        "Brandt's Cormorant",
        "Brown Pelican",
        "California Sea Lion",
        "Elephant Seal",
        "Harbor Seal",
        "Island Fox",
        "Krill",
        "Market Squid",
        "Northern Anchovy",
        "Osprey",
        "Western Gull",
    ]

    let mountainSpecies = [
        "American Beaver",
        "American Pika",
        "Bobcat",
        "California Spotted Owl",
        "Clark's Nutcracker",
        "Douglas Squirrel",
        "Golden-mantled Ground Squirrel",
        "Great Gray Owl",
        "Mountain Chickadee",
        "Pine Marten",
        "Snowshoe Hare",
        "Western Gray Squirrel",
        "Rainbow Trout",
    ]

    if name.contains("death valley") || name.contains("joshua tree") {
        return desertSpecies
    }
    if name.contains("channel islands") {
        return coastalSpecies
    }
    if name.contains("pinnacles") {
        return desertSpecies + [
            "California Condor",
            "Mule Deer",
            "Peregrine Falcon",
            "Coyote",
        ]
    }
    if name.contains("yosemite") || name.contains("sequoia") || name.contains("kings canyon") || name.contains("lassen") || name.contains("sierra") || name.contains("lake tahoe") || name.contains("redwood") {
        if name.contains("lake tahoe") {
            return []
        }
        return forestSpecies + mountainSpecies
    }

    return mountainSpecies
}

private let locationMeta: [String: (colors: [Color], icon: String)] = [
    "Yosemite National Park":        ([.gray, .green],   "mountain.2.fill"),
    "Lassen Volcanic National Park":  ([.red, .orange],   "flame.fill"),
    "Pinnacles National Park":       ([.brown, .orange], "mountain.2.fill"),
    "Redwood National and State Parks": ([.green, .brown], "tree.fill"),
    "Death Valley National Park":    ([.yellow, .orange],"sun.max.fill"),
    "Joshua Tree National Park":     ([.brown, .yellow], "tree.fill"),
    "Sequoia National Park":         ([.green, .brown],  "tree.fill"),
    "Kings Canyon National Park":    ([.teal, .green],   "mountain.2.fill"),
    "Channel Islands National Park": ([.blue, .teal],    "water.waves"),
    "Lake Tahoe":                    ([.cyan, .blue],    "water.waves"),
    "Sierra National Forest":        ([.green, .teal],   "tree.fill"),
]

private let locationProfileMap: [String: [ParkProfileItem]] = [
    "Yosemite National Park": [
        ParkProfileItem(label: "Biome", value: "Sierra Nevada montane and alpine", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 45°F (7°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 36 in, mostly snow at higher elevations", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "About 2,000 to 13,000 ft", symbol: "mountain.2.fill")
    ],
    "Lassen Volcanic National Park": [
        ParkProfileItem(label: "Biome", value: "Subalpine volcanic forest and meadow", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 40°F (4°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 43 in", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "About 5,000 to 10,457 ft", symbol: "mountain.2.fill")
    ],
    "Death Valley National Park": [
        ParkProfileItem(label: "Biome", value: "Hot desert basin and badlands", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 77°F (25°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "Less than 2 in", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "About -282 to 11,049 ft", symbol: "mountain.2.fill")
    ],
    "Pinnacles National Park": [
        ParkProfileItem(label: "Biome", value: "Chaparral and grassland", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 66°F (19°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 16 in", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "About 770 to 3,304 ft", symbol: "mountain.2.fill")
    ],
    "Redwood National and State Parks": [
        ParkProfileItem(label: "Biome", value: "Temperate coastal rainforest", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 55°F (13°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 60 to 120 in", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "Sea level to about 3,000 ft", symbol: "mountain.2.fill")
    ],
    "Joshua Tree National Park": [
        ParkProfileItem(label: "Biome", value: "Mojave and Colorado Desert", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 75°F (24°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 3 to 12 in", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "About 536 to 5,814 ft", symbol: "mountain.2.fill")
    ],
    "Sequoia National Park": [
        ParkProfileItem(label: "Biome", value: "Foothill chaparral through alpine forest", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 44°F (7°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 35 to 45 in", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "About 1,370 to 14,494 ft", symbol: "mountain.2.fill")
    ],
    "Kings Canyon National Park": [
        ParkProfileItem(label: "Biome", value: "Subalpine canyon, meadow, and conifer forest", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 45°F (7°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 35 to 45 in", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "About 1,370 to 14,000 ft", symbol: "mountain.2.fill")
    ],
    "Channel Islands National Park": [
        ParkProfileItem(label: "Biome", value: "Island shrubland, coastal sage scrub, and kelp forest", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 60°F (16°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 10 to 16 in", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "Sea level to about 2,450 ft", symbol: "mountain.2.fill")
    ],
    "Lake Tahoe": [
        ParkProfileItem(label: "Biome", value: "Alpine lake and conifer forest", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 43°F (6°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 30 to 50 in, mostly snow", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "About 6,225 ft at the lake surface", symbol: "mountain.2.fill")
    ],
    "Sierra National Forest": [
        ParkProfileItem(label: "Biome", value: "Mixed conifer forest and montane woodland", symbol: "leaf.fill"),
        ParkProfileItem(label: "Average temperature", value: "About 48°F (9°C)", symbol: "thermometer.medium"),
        ParkProfileItem(label: "Annual precipitation", value: "About 25 to 50 in", symbol: "cloud.rain.fill"),
        ParkProfileItem(label: "Elevation range", value: "About 1,000 to 13,000 ft", symbol: "mountain.2.fill")
    ]
]

private func parkProfileItems(for locationName: String) -> [ParkProfileItem] {
    (locationProfileMap[locationName] ?? []).map { item in
        guard item.label == "Biome" else { return item }
        return ParkProfileItem(
            label: item.label,
            value: item.value,
            symbol: item.symbol,
            imageUrl: biomeImageURL(for: item.value, locationName: locationName)
        )
    }
}

private func biomeImageTag(for biome: String) -> String {
    let lowercased = biome.lowercased()

    if lowercased.contains("rainforest") { return "rainforest" }
    if lowercased.contains("chaparral") { return "chaparral" }
    if lowercased.contains("grassland") { return "grassland" }
    if lowercased.contains("desert") { return "desert" }
    if lowercased.contains("alpine") { return "alpine" }
    if lowercased.contains("meadow") { return "meadow" }
    if lowercased.contains("forest") { return "forest" }
    if lowercased.contains("woodland") { return "woodland" }
    if lowercased.contains("lake") { return "lake" }
    if lowercased.contains("coastal") { return "coast" }
    if lowercased.contains("island") { return "island" }

    return "nature"
}

private func biomeImageURL(for biome: String, locationName: String) -> String {
    let tag = biomeImageTag(for: biome)
    let seed = stableImageSeed(for: "\(locationName)-\(biome)")
    return "https://loremflickr.com/160/160/\(tag)?lock=\(seed)"
}

private func loadLocations() -> [Location] {
    guard let url = Bundle.main.url(forResource: "locations", withExtension: "json"),
          let data = try? Data(contentsOf: url),
          let items = try? JSONDecoder().decode([LocationJSON].self, from: data) else {
        return []
    }
    return items.map { item in
        let meta = locationMeta[item.name] ?? ([.green, .blue], "mappin")
        let expandedSpeciesList = expandedSpecies(
            for: item.name,
            existing: (item.species ?? []).map {
                Species(
                    name: $0.name,
                    imageUrl: resolvedSpeciesImageURL(
                        explicitURL: $0.imageUrl,
                        speciesName: $0.name,
                        allowGenericFallback: item.name.lowercased() != "lake tahoe"
                    )
                )
            }
        )
        var seenSpeciesNames = Set<String>()
        let species = expandedSpeciesList.filter { seenSpeciesNames.insert($0.name).inserted }
        return Location(
            name: item.name,
            coordinate: CLLocationCoordinate2D(latitude: item.latitude, longitude: item.longitude),
            bannerColors: meta.colors,
            icon: meta.icon,
            bannerUrl: item.bannerUrl?.isEmpty == false ? item.bannerUrl : nil,
            bannerAssetName: item.bannerAssetName?.isEmpty == false ? item.bannerAssetName : nil,
            description: item.description,
            threats: (item.threats ?? []).map { ParkThreat(title: $0.title, summary: $0.summary) },
            species: species
        )
    }
}

private struct CircularParkAnnotation: View {
    let location: Location
    var size: CGFloat = 46
    @Environment(\.colorScheme) private var colorScheme

    private var outlineColor: Color {
        colorScheme == .dark ? Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0) : .white
    }

    var body: some View {
        Group {
            if let assetName = location.bannerAssetName {
                Image(assetName)
                    .resizable()
                    .scaledToFill()
            } else if let urlString = location.bannerUrl, let url = URL(string: urlString) {
                CachedRemoteImage(
                    url: url,
                    maxPixelDimension: 420,
                    content: { image in
                        image
                            .resizable()
                            .scaledToFill()
                    },
                    placeholder: {
                        gradientFallback
                    }
                )
            } else {
                gradientFallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(outlineColor, lineWidth: size >= 40 ? 3 : 2))
        .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
    }

    private var gradientFallback: some View {
        ZStack {
            Color(.systemGray5)
            Image(systemName: location.icon)
                .foregroundStyle(.secondary.opacity(0.75))
        }
    }
}

private struct CircularSpeciesAnnotation: View {
    let species: Species
    let locationColors: [Color]
    var size: CGFloat = 46
    @Environment(\.colorScheme) private var colorScheme

    private var outlineColor: Color {
        colorScheme == .dark ? Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0) : .white
    }

    var body: some View {
        Group {
            if let urlString = species.imageUrl, let url = URL(string: urlString) {
                CachedCircleRemoteImage(
                    url: url,
                    maxPixelDimension: size * 2,
                    fallback: AnyView(Color(.systemGray5))
                )
            } else {
                Color(.systemGray5)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(outlineColor, lineWidth: size >= 40 ? 3 : 2))
        .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
    }
}

private enum SearchResult: Identifiable {
    case park(Location)
    case species(Species, locationColors: [Color])

    var id: String {
        switch self {
        case .park(let loc): return "park-\(loc.id)"
        case .species(let s, _): return "species-\(s.id)"
        }
    }

    var name: String {
        switch self {
        case .park(let loc): return loc.name
        case .species(let s, _): return s.name
        }
    }

    var subtitle: String {
        switch self {
        case .park: return "National Park"
        case .species: return "Species"
        }
    }
}

private struct SelectedSpecies: Identifiable {
    let species: Species
    let locationColors: [Color]
    var id: UUID { species.id }
}

private struct ThreatItem: Identifiable {
    let species: Species
    let rating: EndangermentRating

    var id: UUID { species.id }
}

private struct OpenParkTool: Tool {
    let name = "openPark"
    let description = "Opens the detail sheet for a national park by name"

    @Generable
    struct Arguments {
        @Guide(description: "The name of the national park to open")
        var parkName: String
    }

    let locations: [Location]
    nonisolated(unsafe) let onOpen: (Location) -> Void

    func call(arguments: Arguments) async throws -> String {
        guard let loc = locations.first(where: {
            $0.name.localizedCaseInsensitiveContains(arguments.parkName) ||
            arguments.parkName.localizedCaseInsensitiveContains($0.name)
        }) else {
            return "No park named '\(arguments.parkName)' found."
        }
        await MainActor.run { onOpen(loc) }
        return "Opened \(loc.name)."
    }
}

private struct OpenSpeciesTool: Tool {
    let name = "openSpecies"
    let description = "Opens the detail sheet for a wildlife species by name"

    @Generable
    struct Arguments {
        @Guide(description: "The name of the species to open")
        var speciesName: String
    }

    let locations: [Location]
    nonisolated(unsafe) let onOpen: (Species, [Color]) -> Void

    func call(arguments: Arguments) async throws -> String {
        for loc in locations {
            if let s = loc.species.first(where: {
                $0.name.localizedCaseInsensitiveContains(arguments.speciesName) ||
                arguments.speciesName.localizedCaseInsensitiveContains($0.name)
            }) {
                await MainActor.run { onOpen(s, loc.bannerColors) }
                return "Opened \(s.name)."
            }
        }
        return "No species named '\(arguments.speciesName)' found."
    }
}

struct ExploreView: View {
    @State private var selectedLocation: Location? = nil
    @State private var selectedSpecies: SelectedSpecies? = nil
    @State private var searchText = ""
    @FocusState private var searchFocused: Bool
    @State private var isAIMode = false
    @State private var aiResponse = ""
    @State private var isAILoading = false
    @State private var aiSession: LanguageModelSession?

    let locations: [Location] = loadLocations()

    private let model = SystemLanguageModel.default

    private var isModelAvailable: Bool {
        if case .available = model.availability { return true }
        return false
    }

    private var allSpeciesWithColors: [(Species, [Color])] {
        locations.flatMap { loc in loc.species.map { ($0, loc.bannerColors) } }
    }

    private var searchResults: [SearchResult] {
        let q = searchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        let parks = locations
            .filter { $0.name.localizedCaseInsensitiveContains(q) }
            .map { SearchResult.park($0) }
        let species = allSpeciesWithColors
            .filter { $0.0.name.localizedCaseInsensitiveContains(q) }
            .map { SearchResult.species($0.0, locationColors: $0.1) }
        return parks + species
    }

    private func looksLikeQuestion(_ q: String) -> Bool {
        let lower = q.lowercased()
        let starters = [
            "what", "how", "why", "where", "when", "who",
            "tell", "explain", "describe",
            "is ", "are ", "does ", "can ", "will ", "should ",
            "show", "open", "take me", "navigate", "find me", "go to"
        ]
        return q.hasSuffix("?") || starters.contains(where: { lower.hasPrefix($0) })
    }

    private var aiContext: String {
        let parkNames = locations.map(\.name).joined(separator: ", ")
        let uniqueSpecies = Array(Set(allSpeciesWithColors.map { $0.0.name })).sorted().joined(separator: ", ")
        return "The user is exploring a nature app. Available national parks: \(parkNames). Species found across parks: \(uniqueSpecies)."
    }

    private var searchPlaceholder: String {
        isAILoading ? "Thinking..." : "Find a national park or ask…"
    }

    private func sendAI() async {
        let prompt = searchText
        searchText = ""
        isAILoading = true
        aiResponse = ""

        if aiSession == nil {
            let locs = locations
            let openPark = OpenParkTool(locations: locs) { loc in
                self.selectedLocation = loc
            }
            let openSpecies = OpenSpeciesTool(locations: locs) { species, colors in
                self.selectedSpecies = SelectedSpecies(species: species, locationColors: colors)
            }
            aiSession = LanguageModelSession(
                tools: [openPark, openSpecies],
                instructions: """
                    You are Sequoia, a knowledgeable and friendly nature and ecology guide. \
                    Answer questions concisely and engagingly in 2–3 sentences unless more detail is clearly needed. \
                    When the user wants to view or learn more about a specific park, call openPark. \
                    When the user wants to view or learn more about a specific species, call openSpecies. \
                    Context: \(aiContext)
                    """
            )
        }

        do {
            let stream = aiSession!.streamResponse(to: prompt)
            for try await partial in stream {
                withAnimation(.easeIn(duration: 0.15)) {
                    aiResponse = partial.content
                }
            }
        } catch {
            aiResponse = "Sorry, I couldn't respond to that."
        }

        isAILoading = false
    }

    var body: some View {
        Map {
            ForEach(locations) { location in
                Annotation(location.name, coordinate: location.coordinate) {
                    Button {
                        selectedLocation = location
                        searchFocused = false
                        searchText = ""
                    } label: {
                        CircularParkAnnotation(location: location)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                if !aiResponse.isEmpty {
                    Group {
                        MarkdownText(text: aiResponse)
                            .contentTransition(.opacity)
                    }
                    .padding(16)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .glassEffect(in: .rect(cornerRadius: 32))
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if !searchResults.isEmpty {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(searchResults) { result in
                                Button {
                                    switch result {
                                    case .park(let loc):
                                        selectedLocation = loc
                                    case .species(let s, let colors):
                                        selectedSpecies = SelectedSpecies(species: s, locationColors: colors)
                                    }
                                    searchText = ""
                                    searchFocused = false
                                } label: {
                                    HStack(spacing: 12) {
                                        switch result {
                                        case .park(let loc):
                                            CircularParkAnnotation(location: loc, size: 36)
                                        case .species(let s, let colors):
                                            CircularSpeciesAnnotation(species: s, locationColors: colors, size: 36)
                                        }
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(result.name)
                                                .font(.body)
                                                .fontWidth(.expanded)
                                                .foregroundStyle(.primary)
                                            Text(result.subtitle)
                                                .font(.caption)
                                                .fontWidth(.expanded)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                }
                                .buttonStyle(.plain)
                                if result.id != searchResults.last?.id {
                                    Divider()
                                        .padding(.leading, 52)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 260)
                    .padding(.top, 10)
                    .glassEffect(in: .rect(cornerRadius: 32))
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if searchResults.isEmpty {
                    HStack {
                        Spacer()
                        Button {
                            if let random = locations.randomElement() {
                                selectedLocation = random
                            }
                        } label: {
                            Image(systemName: "dice.fill")
                                .font(.title3)
                                .foregroundStyle(.primary)
                                .frame(width: 50, height: 50)
                                .glassEffect(.regular.interactive(), in: .circle)
                        }
                        .padding(.trailing, 16)
                    }
                    .transition(.scale.combined(with: .opacity))
                }

                HStack(spacing: 10) {
                    Image(systemName: isAIMode ? "sparkles" : "magnifyingglass")
                        .font(.body)
                        .foregroundStyle(isAIMode ? .primary : .secondary)
                        .contentTransition(.symbolEffect(.replace.magic(fallback: .replace)))
                        .animation(.spring(duration: 0.4), value: isAIMode)

                    TextField(searchPlaceholder, text: $searchText)
                        .font(.body)
                        .fontWidth(.expanded)
                        .focused($searchFocused)
                        .disabled(isAILoading)
                        .submitLabel(.search)
                        .onSubmit {
                            if isAIMode && isModelAvailable {
                                Task { await sendAI() }
                            }
                        }

                    if !searchText.isEmpty || !aiResponse.isEmpty {
                        Button {
                            searchText = ""
                            aiResponse = ""
                            aiSession = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 15)
                .glassEffect(.regular.interactive())
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 8)
            .animation(.spring(duration: 0.3), value: searchResults.isEmpty)
            .animation(.spring(duration: 0.3), value: aiResponse.isEmpty && !isAILoading)
            .onChange(of: searchText) { _, new in
                let q = new.trimmingCharacters(in: .whitespaces)
                withAnimation(.spring(duration: 0.35)) {
                    isAIMode = !q.isEmpty && (looksLikeQuestion(q) || searchResults.isEmpty)
                }
                if q.isEmpty {
                    aiResponse = ""
                    aiSession = nil
                }
            }
        }
        .sheet(item: $selectedLocation) { location in
            LocationDetailSheet(location: location)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $selectedSpecies) { item in
            SpeciesDetailSheet(species: item.species, locationColors: item.locationColors)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }
}

struct ContentView: View {
    var body: some View {
        ExploreView()
    }
}

#Preview {
    ContentView()
}
