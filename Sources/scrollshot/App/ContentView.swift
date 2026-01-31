import SwiftUI

struct ContentView: View {
    @StateObject private var model = CaptureViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Button("Load Windows") {
                    model.loadWindows()
                }
                Button(model.isCapturing ? "Stop" : "Start Capture") {
                    model.isCapturing ? model.stopCapture() : model.startCapture()
                }
                .disabled(model.selectedWindowId == nil && !model.isCapturing)

                Button("Export As...") {
                    model.exportAs()
                }
                .disabled(!model.canExport)

                Spacer()
            }

            GroupBox("Window") {
                if model.windows.isEmpty {
                    Text("No windows loaded. Click \"Load Windows\" to refresh.")
                        .foregroundStyle(.secondary)
                } else {
                    List(selection: $model.selectedWindowId) {
                        ForEach(model.windows) { win in
                            Text("\(win.ownerName) - \(win.title.isEmpty ? "(Untitled)" : win.title)")
                                .tag(win.id)
                        }
                    }
                    .frame(height: 180)
                }
            }

            GroupBox("Capture Settings") {
                HStack(spacing: 16) {
                    LabeledValue(label: "Scroll Step", value: $model.scrollPixels)
                    LabeledValue(label: "Delay (ms)", value: $model.delayMs)
                    LabeledValue(label: "Max Shots", value: $model.maxShots)
                    LabeledValueDouble(label: "Stop Diff", value: $model.stopDiffThreshold)
                }
            }

            GroupBox("Crop") {
                HStack(spacing: 16) {
                    Toggle("Apply Crop", isOn: $model.applyCrop)
                        .toggleStyle(.switch)
                    LabeledValue(label: "Top", value: $model.cropTop)
                    LabeledValue(label: "Bottom", value: $model.cropBottom)
                    LabeledValue(label: "Left", value: $model.cropLeft)
                    LabeledValue(label: "Right", value: $model.cropRight)
                }
            }

            GroupBox("Preview") {
                if let image = model.previewImage {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 220)
                } else {
                    Text("No preview yet")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 120, alignment: .center)
                }
            }

            GroupBox("Status") {
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.status)
                    if model.countdown > 0 {
                        Text("Starting in \(model.countdown)s — click the target window now.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Hotkey: Command + Shift + S to stop capture")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(minWidth: 720, minHeight: 700)
        .onAppear {
            model.loadWindows()
        }
        .onChange(of: model.applyCrop) { _ in
            model.refreshPreview()
        }
        .onChange(of: model.cropTop) { _ in
            model.refreshPreview()
        }
        .onChange(of: model.cropBottom) { _ in
            model.refreshPreview()
        }
        .onChange(of: model.cropLeft) { _ in
            model.refreshPreview()
        }
        .onChange(of: model.cropRight) { _ in
            model.refreshPreview()
        }
    }
}

private struct LabeledValue: View {
    let label: String
    @Binding var value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("", value: $value, formatter: NumberFormatter.intFormatter)
                .frame(width: 90)
        }
    }
}

private struct LabeledValueDouble: View {
    let label: String
    @Binding var value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("", value: $value, formatter: NumberFormatter.decimalFormatter)
                .frame(width: 90)
        }
    }
}

private extension NumberFormatter {
    static let intFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.allowsFloats = false
        return formatter
    }()

    static let decimalFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 1
        formatter.maximumFractionDigits = 2
        return formatter
    }()
}
