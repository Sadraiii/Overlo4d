import AVFoundation
import SwiftUI
import Overlo4dKit
import VisionKit

/// Camera barcode scanner, with typing the number as a fallback.
struct BarcodeScannerSheet: View {
    let onScan: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var typed = ""
    @State private var scanned = false
    /// Changes once the camera question is answered, so `canScan` is read again.
    @State private var cameraAnswered = false

    private var canScan: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if access == .notDetermined {
                    EmptyView()
                } else if canScan {
                    BarcodeScannerView { code in
                        guard !scanned else { return }
                        scanned = true
                        onScan(code)
                    }
                    .ignoresSafeArea()
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(.white.opacity(0.85), lineWidth: 3)
                        .frame(width: 280, height: 150)
                        .allowsHitTesting(false)
                } else if cameraAnswered || AVCaptureDevice.authorizationStatus(for: .video) != .notDetermined {
                    VStack(spacing: 10) {
                        Image(systemName: "camera.fill").font(.system(size: 32))
                        Text(access == .denied ? "Camera access is off" : "Camera not available")
                            .font(Typo.body(16, .semibold))
                        Text(access == .denied
                             ? "Allow camera access for Overlo4d in Settings, or type the number under the barcode."
                             : "Type the number under the barcode instead.")
                            .font(Typo.body(14))
                            .multilineTextAlignment(.center)
                            .opacity(0.7)
                        if access == .denied {
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                            }
                            .buttonStyle(.smallPrimary)
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(32)
                }
            }
            // The scanner isn't available until camera access is given, so ask for it here.
            .task {
                guard AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined else { return }
                _ = await AVCaptureDevice.requestAccess(for: .video)
                cameraAnswered = true
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 8) {
                    TextField("Or type the barcode", text: $typed)
                        .keyboardType(.numberPad)
                        .font(Typo.body(16))
                        .monospacedDigit()
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Theme.card, in: .rect(cornerRadius: 12))
                    Button("Look up") { onScan(typed) }
                        .buttonStyle(.smallPrimary)
                        .disabled(typed.filter(\.isNumber).count < 8)
                }
                .padding(16)
                .background(.ultraThinMaterial)
            }
            .keyboardDoneButton()
            .task {
                guard access == .notDetermined else { return }
                _ = await AVCaptureDevice.requestAccess(for: .video)
                access = AVCaptureDevice.authorizationStatus(for: .video)
            }
            .navigationTitle("Scan barcode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }
}

/// VisionKit's live scanner, reporting the first food barcode it sees.
private struct BarcodeScannerView: UIViewControllerRepresentable {
    let onScan: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onScan = onScan
        if !scanner.isScanning { try? scanner.startScanning() }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onScan: onScan) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onScan: (String) -> Void

        init(onScan: @escaping (String) -> Void) {
            self.onScan = onScan
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let barcode) = item, let payload = barcode.payloadStringValue {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    onScan(payload)
                    return
                }
            }
        }
    }
}
