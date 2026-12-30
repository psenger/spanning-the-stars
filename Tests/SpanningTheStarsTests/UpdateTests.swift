import Foundation
import Testing
@testable import SpanningTheStars

@Suite struct UpdateTests {
    // MARK: - AvailableUpdate.releaseURL

    @Test func releaseURLPrefersMostSpecificLink() throws {
        let info = try #require(URL(string: "https://example.com/info"))
        let full = try #require(URL(string: "https://example.com/full"))
        let notes = try #require(URL(string: "https://example.com/notes"))

        #expect(AvailableUpdate.releaseURL(info: info, fullReleaseNotes: full, releaseNotes: notes) == info)
        #expect(AvailableUpdate.releaseURL(info: nil, fullReleaseNotes: full, releaseNotes: notes) == full)
        #expect(AvailableUpdate.releaseURL(info: nil, fullReleaseNotes: nil, releaseNotes: notes) == notes)
        #expect(AvailableUpdate.releaseURL(info: nil, fullReleaseNotes: nil, releaseNotes: nil)
                == AvailableUpdate.releasesIndexURL)
    }

    // MARK: - AvailableUpdate.NotesFormat

    @Test func notesFormatParsesSparkleValues() {
        #expect(AvailableUpdate.NotesFormat(sparkleFormat: "markdown") == .markdown)
        #expect(AvailableUpdate.NotesFormat(sparkleFormat: "MARKDOWN") == .markdown)
        #expect(AvailableUpdate.NotesFormat(sparkleFormat: "plain-text") == .plainText)
        #expect(AvailableUpdate.NotesFormat(sparkleFormat: "html") == .html)
        #expect(AvailableUpdate.NotesFormat(sparkleFormat: nil) == .html)
    }

    // MARK: - AvailableUpdate.summary

    @Test func markdownSummaryPrefersFirstListItemAndStripsFormatting() {
        let notes = """
        <!-- generated -->
        ## [1.2.0] - 2026-12-30

        Intro paragraph.

        - **Faster AI.** Added `Navigator` tuning with [benchmarks](https://example.com).
        - Second item.
        """
        #expect(AvailableUpdate.summary(of: notes, format: .markdown) == "Faster AI.")
    }

    @Test func markdownSummaryFallsBackToParagraphAndSkipsFences() {
        let notes = """
        ```swift
        let ignored = true
        ```

        Plain **summary** with `code`.
        """
        #expect(AvailableUpdate.summary(of: notes, format: .markdown) == "Plain summary with code.")
    }

    @Test func htmlSummaryStripsTagsAndDecodesEntities() {
        let notes = """
        <style>.hidden { display: none; }</style>
        <h2>Release 1.2.0</h2>
        <p>Improved &ldquo;Great Span&rdquo; &amp; Contract highlights.</p>
        """
        #expect(AvailableUpdate.summary(of: notes, format: .html) == "Improved “Great Span” & Contract highlights.")
    }

    @Test func plainTextSummaryJoinsFirstParagraph() {
        let notes = "\n  First line\n  second line.\n\nSecond paragraph."
        #expect(AvailableUpdate.summary(of: notes, format: .plainText) == "First line second line.")
    }

    @Test func emptyNotesUsesFallbackSummary() {
        #expect(AvailableUpdate.summary(of: "   \n<!-- comment -->\n  ", format: .markdown)
                == AvailableUpdate.fallbackSummary)
        #expect(AvailableUpdate.summary(of: "", format: .html) == AvailableUpdate.fallbackSummary)
    }

    // MARK: - SkippedUpdate

    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "dev.psenger.SpanningTheStars.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (defaults, suite)
    }

    @Test func skippedUpdateTracksLabelAndClears() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(!SkippedUpdate.isSkipping(in: defaults))
        #expect(SkippedUpdate.label(in: defaults) == nil)

        defaults.set("42", forKey: SkippedUpdate.minorVersionKey)
        #expect(SkippedUpdate.isSkipping(in: defaults))
        #expect(SkippedUpdate.skippedBuild(in: defaults) == "42")
        #expect(SkippedUpdate.label(in: defaults) == "build 42")

        SkippedUpdate.rememberDisplayVersion("1.2.0", forBuild: "42", in: defaults)
        #expect(SkippedUpdate.label(in: defaults) == "1.2.0")

        SkippedUpdate.clear(in: defaults)
        #expect(!SkippedUpdate.isSkipping(in: defaults))
        #expect(SkippedUpdate.label(in: defaults) == nil)
    }

    @Test func skippedUpdateMajorFallbackAndPruning() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("2", forKey: SkippedUpdate.majorVersionKey)
        #expect(SkippedUpdate.label(in: defaults) == "a major upgrade")

        defaults.set("10", forKey: SkippedUpdate.minorVersionKey)
        SkippedUpdate.rememberDisplayVersion("1.2.0", forBuild: "10", in: defaults)
        SkippedUpdate.dropReachedSkip(in: defaults) { build in Int(build)! > 10 }
        #expect(defaults.string(forKey: SkippedUpdate.minorVersionKey) == nil)
        // Major key still present, so label becomes major fallback.
        #expect(SkippedUpdate.label(in: defaults) == "a major upgrade")
    }
}
