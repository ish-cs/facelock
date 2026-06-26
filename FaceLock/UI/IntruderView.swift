import SwiftUI

struct IntruderView: View {
    @State private var events: [IntruderEvent] = []

    private let columns = [GridItem(.adaptive(minimum: 180), spacing: Tokens.m)]

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.l) {
            HStack(spacing: Tokens.m) {
                IconTile(systemName: "person.fill.viewfinder", size: 32, tint: .orange)
                Text("Intruder Log").font(.title2.weight(.semibold))
                Spacer()
                if !events.isEmpty {
                    Button("Clear") { IntruderLog.clear(); reload() }.buttonStyle(.glass)
                }
            }

            if events.isEmpty {
                VStack(spacing: Tokens.s) {
                    Image(systemName: "checkmark.shield").font(.largeTitle).foregroundStyle(.green)
                    Text("No intruders recorded.").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 240)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: Tokens.m) {
                        ForEach(events) { event in
                            GlassCard(padding: Tokens.s) {
                                VStack(alignment: .leading, spacing: Tokens.xs) {
                                    if let img = NSImage(contentsOf: event.imageURL) {
                                        Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
                                            .frame(height: 130).frame(maxWidth: .infinity)
                                            .clipShape(RoundedRectangle(cornerRadius: Tokens.rControl))
                                    }
                                    Text(event.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption.weight(.medium))
                                    Text(event.reason).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                        }
                    }
                    .padding(2)
                }
            }
        }
        .padding(Tokens.xl)
        .frame(width: 640, height: 540)
        .onAppear(perform: reload)
    }

    private func reload() { events = IntruderLog.events() }
}
