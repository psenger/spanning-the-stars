import SwiftUI

/// Non-modal banner shown for scheduled updates when automatic download/install is off.
struct UpdateBanner: View {
    let updater: SparkleUpdater
    let update: AvailableUpdate

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("Update available — \(update.version)")
                    .font(.system(size: 13, weight: .semibold))
                Text(update.summary)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 12)
            Button("Notes") { updater.openReleaseNotes() }
                .buttonStyle(.borderless)
            Button("Skip") { withAnimation(.snappy) { updater.skipAvailable() } }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            Button("Later") { withAnimation(.snappy) { updater.dismissAvailable() } }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            Button("Update") { updater.installAvailable() }
                .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.tint.opacity(0.35)))
        .shadow(color: .black.opacity(0.3), radius: 22, y: 10)
        .frame(maxWidth: 640)
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }
}
