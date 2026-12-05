import SwiftUI

struct ContentView: View {

    @State private var settings = Settings()

    var body: some View {
        HStack(spacing: 0) {
            MetalView(settings: settings)
                .overlay(alignment: .bottomLeading) { stripLabels }
            panel
                .frame(width: 290)
        }
        .frame(minWidth: 900, minHeight: 680)
    }

    private var panel: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 10) {
            ColorPicker("Color A", selection: $settings.colorA, supportsOpacity: false)
            ColorPicker("Color B", selection: $settings.colorB, supportsOpacity: false)

            Divider()
            ForEach(MixMode.allCases) { mode in
                Toggle(isOn: isOn(mode)) {
                    HStack(spacing: 6) {
                        Circle().fill(color(mode.lineColor)).frame(width: 10, height: 10)
                        Text(mode.title)
                    }
                }
            }
            Toggle("Color curves by their own color", isOn: $settings.ownColor)
            Toggle("Cube axes: linear RGB", isOn: $settings.linearAxes)

            Divider()
            Text("t = \(settings.t, specifier: "%.2f")")
            Slider(value: $settings.t, in: 0...1)
            coordinates

            Divider()
            Text("Drag to rotate. Drag with ⌥ or the right button to pan. Scroll to zoom. Double-click to reset.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding()
        }
    }

    private func isOn(_ mode: MixMode) -> Binding<Bool> {
        Binding(
            get: { settings.modes.contains(mode) },
            set: { on in
                if on { settings.modes.insert(mode) } else { settings.modes.remove(mode) }
            })
    }

    private func color(_ c: SIMD3<Float>) -> Color {
        Color(red: Double(c.x), green: Double(c.y), blue: Double(c.z))
    }

    private var stripLabels: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(settings.activeModes) { mode in
                Text(mode.title)
                    .font(.caption)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.5), in: Capsule())
                    .padding(.leading, 8)
                    .frame(height: Layout.stripHeight)
            }
        }
        .allowsHitTesting(false)
    }

    private var coordinates: some View {
        let a = settings.colorA.rgb, b = settings.colorB.rgb
        return VStack(alignment: .leading, spacing: 6) {
            row("A", a)
            row("B", b)
            ForEach(settings.activeModes) { mode in
                row(mode.title, mixColors(a, b, settings.t, mode))
            }
        }
    }

    private func row(_ title: String, _ c: SIMD3<Float>) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(color(c)).frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                let p = settings.place(c)
                Text(String(format: "x %.3f   y %.3f   z %.3f", p.x, p.y, p.z))
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
            }
        }
    }
}
