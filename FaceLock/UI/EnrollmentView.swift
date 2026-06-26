import SwiftUI

struct EnrollmentView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GlassEffectContainer(spacing: Tokens.m) {
            VStack(spacing: Tokens.l) {
                HStack(spacing: Tokens.m) {
                    IconTile(systemName: "faceid", size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Enroll Your Face").font(.title2.weight(.semibold))
                        Text("Look at the camera and slowly turn your head a little.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                CameraPreview(session: app.session)
                    .frame(width: 320, height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: Tokens.rWindow))
                    .glassEffect(.regular, in: .rect(cornerRadius: Tokens.rWindow))

                GlassCard(padding: Tokens.m) {
                    VStack(alignment: .leading, spacing: Tokens.s) {
                        Text("Captured \(app.enrollCaptured) of \(app.enrollTarget)")
                            .font(.caption).foregroundStyle(.secondary)
                        ProgressView(value: Double(app.enrollCaptured), total: Double(app.enrollTarget))
                            .tint(.blue)
                    }
                }

                Button("Cancel") {
                    app.cancelEnrollment()
                    dismiss()
                }
                .buttonStyle(.glass)
            }
            .padding(Tokens.xl)
            .frame(width: 400)
        }
        .onChange(of: app.mode) { _, newMode in
            if newMode == .monitoring { dismiss() }
        }
    }
}
