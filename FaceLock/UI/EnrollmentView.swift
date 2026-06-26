import SwiftUI

struct EnrollmentView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Text("Enroll Your Face").font(.title2).bold()
            Text("Look at the camera and slowly turn your head a little so FaceLock learns your face from a few angles.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            CameraPreview(session: app.session)
                .frame(width: 320, height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary.opacity(0.3)))

            ProgressView(value: Double(app.enrollCaptured), total: Double(app.enrollTarget)) {
                Text("Captured \(app.enrollCaptured) of \(app.enrollTarget)")
                    .font(.caption)
            }

            Button("Cancel") {
                app.cancelEnrollment()
                dismiss()
            }
        }
        .padding(20)
        .frame(width: 380)
        .onChange(of: app.mode) { _, newMode in
            // finishEnrollment flips us to monitoring once all samples are captured.
            if newMode == .monitoring { dismiss() }
        }
    }
}
