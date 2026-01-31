import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class CaptureViewModel: ObservableObject {
    @Published var windows: [WindowInfo] = []
    @Published var selectedWindowId: UInt32?
    @Published var status: String = "Ready"
    @Published var isCapturing: Bool = false
    @Published var previewImage: NSImage?
    @Published var countdown: Int = 0

    @Published var scrollPixels: Int = 600
    @Published var delayMs: Int = 150
    @Published var maxShots: Int = 20
    @Published var stopDiffThreshold: Double = 2.0
    @Published var applyCrop: Bool = true
    @Published var cropTop: Int = 0
    @Published var cropBottom: Int = 0
    @Published var cropLeft: Int = 0
    @Published var cropRight: Int = 0
    @Published var canExport: Bool = false

    private let permissions = PermissionManager()
    private let picker = WindowPicker()
    private let capturer = CaptureManager()
    private let scroller = ScrollController()
    private let stitcher = Stitcher()
    private let exporter = ExportManager()
    private let hotKey = HotKeyManager()

    private var captureTask: Task<Void, Never>?
    private var stitchedImage: CGImage?
    private var lastExportURL: URL?

    init() {
        hotKey.registerStopShortcut { [weak self] in
            Task { @MainActor in
                self?.stopCapture()
            }
        }
    }

    func loadWindows() {
        windows = picker.listWindows()
        if selectedWindowId == nil {
            selectedWindowId = windows.first?.id
        }
        status = windows.isEmpty ? "No windows found" : "Loaded \(windows.count) windows"
    }

    func startCapture() {
        guard !isCapturing else { return }
        guard let win = selectedWindow else {
            status = "Please select a window"
            return
        }

        let screenAllowed = permissions.requestScreenRecordingIfNeeded()
        let accessibilityAllowed = permissions.checkAccessibility()
        if !screenAllowed {
            status = "Screen recording permission denied"
            return
        }
        if !accessibilityAllowed {
            status = "Accessibility permission not granted"
            return
        }

        isCapturing = true
        status = "Starting in 3 seconds..."
        previewImage = nil
        stitchedImage = nil
        canExport = false
        countdown = 3

        let config = Stitcher.Config(
            stripHeight: 120,
            searchHeight: 400,
            sampleStep: 2,
            maxDiffThreshold: 8.0,
            stopDiffThreshold: stopDiffThreshold
        )
        stitcher.updateConfig(config)

        captureTask = Task { [weak self] in
            await self?.runCountdownAndCapture(window: win)
        }
    }

    func stopCapture() {
        captureTask?.cancel()
        captureTask = nil
        isCapturing = false
        countdown = 0
        status = "Stopped"
    }

    func exportAs() {
        guard let image = exportImage() else {
            status = "No image to export"
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = ExportManager.defaultOutputURL().lastPathComponent
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try self?.exporter.savePNG(image: image, url: url)
                self?.lastExportURL = url
                self?.status = "Saved to \(url.lastPathComponent)"
            } catch {
                self?.status = "Save failed: \(error.localizedDescription)"
            }
        }
    }

    func refreshPreview() {
        guard let stitchedImage else { return }
        previewImage = NSImage(cgImage: exportImage(base: stitchedImage) ?? stitchedImage, size: .zero)
    }

    private var selectedWindow: WindowInfo? {
        windows.first { $0.id == selectedWindowId }
    }

    private func runCountdownAndCapture(window: WindowInfo) async {
        while countdown > 0 {
            if Task.isCancelled { return }
            status = "Starting in \(countdown) seconds... (click target window)"
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            countdown -= 1
        }
        await captureLoop(window: window)
    }

    private func captureLoop(window: WindowInfo) async {
        var stitched: CGImage?
        var lastFrame: CGImage?

        for index in 0..<maxShots {
            if Task.isCancelled { break }

            if let img = capturer.captureWindow(windowId: window.id) {
                if let previous = stitched ?? lastFrame {
                    let (merged, diff) = stitcher.merge(top: previous, bottom: img)
                    stitched = merged ?? previous

                    if diff < stopDiffThreshold {
                        status = "Reached end (diff: \(String(format: "%.2f", diff)))"
                        break
                    }
                } else {
                    stitched = img
                }

                lastFrame = img
                let baseImage = stitched ?? img
                stitchedImage = baseImage
                canExport = true
                let previewBase = exportImage(base: baseImage) ?? baseImage
                previewImage = NSImage(cgImage: previewBase, size: .zero)
                status = "Captured \(index + 1) / \(maxShots)"
            } else {
                status = "Failed to capture window"
                break
            }

            scroller.scrollDown(pixels: scrollPixels)
            try? await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)
        }

        if stitched != nil {
            status = "Capture finished. Ready to export."
        }

        isCapturing = false
    }

    private func exportImage() -> CGImage? {
        guard let stitchedImage else { return nil }
        return exportImage(base: stitchedImage)
    }

    private func exportImage(base: CGImage) -> CGImage? {
        guard applyCrop else { return base }

        let left = max(0, cropLeft)
        let right = max(0, cropRight)
        let top = max(0, cropTop)
        let bottom = max(0, cropBottom)
        let width = base.width
        let height = base.height

        let croppedWidth = width - left - right
        let croppedHeight = height - top - bottom
        guard croppedWidth > 0, croppedHeight > 0 else { return base }

        guard let ctx = CGContext(
            data: nil,
            width: croppedWidth,
            height: croppedHeight,
            bitsPerComponent: base.bitsPerComponent,
            bytesPerRow: 0,
            space: base.colorSpace ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: base.bitmapInfo.rawValue
        ) else { return base }

        ctx.draw(base, in: CGRect(
            x: -left,
            y: -bottom,
            width: width,
            height: height
        ))

        return ctx.makeImage() ?? base
    }
}
