import SwiftUI

@main
struct HelloSwiftUIApp: App {
    var body: some Scene {
        WindowGroup {
            CounterView()
        }
    }
}

struct CounterView: View {
    @State private var count = 0

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundColor(.green)
            Text("SwiftUI on Ubuntu")
                .font(.title2.bold())
            Text("ARM64 · iOS 15+")
                .foregroundColor(.secondary)
            Text("\(count)")
                .font(.system(size: 64, weight: .semibold, design: .rounded))
                .accessibilityLabel("Count")
            Button("Tap +1") { count += 1 }
                .buttonStyle(.borderedProminent)
            Button("Reset") { count = 0 }
        }
        .padding()
    }
}
