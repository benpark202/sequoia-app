import Foundation

actor IUCNRedListService {
    static let shared = IUCNRedListService()

    struct AssessmentSummary: Sendable {
        let commonName: String
        let scientificName: String
        let redListCategoryCode: String
        let endangermentRating: EndangermentRating?
        let assessmentYear: Int?
        let assessmentURL: URL?
        let isLatest: Bool
    }

    private static let statusLookup: [String: String] = IUCNRedListService.loadStatusLookup()

    init() {}

    func assessment(for speciesName: String) async -> AssessmentSummary? {
        Self.localAssessment(for: speciesName)
    }

    static func localAssessment(for speciesName: String) -> AssessmentSummary? {
        let key = Self.normalize(speciesName)
        guard let code = Self.statusLookup[key] else {
            return nil
        }

        return AssessmentSummary(
            commonName: speciesName,
            scientificName: speciesName,
            redListCategoryCode: code,
            endangermentRating: Self.rating(for: code),
            assessmentYear: nil,
            assessmentURL: nil,
            isLatest: true
        )
    }

    private static func loadStatusLookup() -> [String: String] {
        guard let url = Bundle.main.url(forResource: "ConservationStatusLookup", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            return [:]
        }

        let sanitized = stripCommentLines(from: data)

        guard let decoded = try? JSONDecoder().decode([String: String].self, from: sanitized) else {
            return [:]
        }

        var normalized: [String: String] = [:]
        for (name, code) in decoded {
            normalized[normalize(name)] = code
        }
        return normalized
    }

    private static func stripCommentLines(from data: Data) -> Data {
        guard let string = String(data: data, encoding: .utf8) else {
            return data
        }

        let filteredLines = string
            .split(whereSeparator: \.isNewline)
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("//") }

        return filteredLines.joined(separator: "\n").data(using: .utf8) ?? data
    }

    private static func normalize(_ value: String) -> String {
        value
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func rating(for redListCode: String) -> EndangermentRating? {
        switch redListCode.uppercased() {
        case "LC":
            return .leastConcern 
        case "NT":
            return .nearThreatened
        case "VU":
            return .vulnerable
        case "EN":
            return .endangered
        case "CR":
            return .criticallyEndangered
        case "EW":
            return .extinctInWild
        case "EX":
            return .extinct
        default:
            return nil
        }
    }
}
