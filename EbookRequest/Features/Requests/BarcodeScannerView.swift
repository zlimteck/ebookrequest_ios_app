import SwiftUI
import VisionKit

/// Live camera barcode scanner for ISBN lookup — wraps VisionKit's `DataScannerViewController`
/// (native live camera feed with system-drawn highlight boxes, no custom AVFoundation plumbing).
/// Restricted to EAN-13/UPC-A/EAN-8, the symbologies books are actually printed with.
struct BarcodeScannerView: UIViewControllerRepresentable {
    var onScan: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
            qualityLevel: .balanced,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        controller.delegate = context.coordinator
        try? controller.startScanning()
        return controller
    }

    func updateUIViewController(_ uiViewController: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ uiViewController: DataScannerViewController, coordinator: Coordinator) {
        uiViewController.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onScan: onScan)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onScan: (String) -> Void
        private var didScan = false

        init(onScan: @escaping (String) -> Void) {
            self.onScan = onScan
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !didScan else { return }
            guard case let .barcode(barcode) = addedItems.first, let payload = barcode.payloadStringValue else { return }
            didScan = true
            onScan(payload)
        }
    }
}

/// Full-screen scanner sheet: camera preview plus a "Fermer" button and a scan hint,
/// since `DataScannerViewController` itself has no chrome of its own.
struct BarcodeScannerSheet: View {
    @Environment(\.dismiss) private var dismiss
    var onScan: (String) -> Void

    var body: some View {
        ZStack(alignment: .top) {
            if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                BarcodeScannerView { code in
                    onScan(code)
                    dismiss()
                }
                .ignoresSafeArea()

                VStack {
                    Spacer()
                    Text("Visez le code-barres ISBN au dos du livre")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.black.opacity(0.6), in: .capsule)
                        .padding(.bottom, 40)
                }
            } else {
                ZStack {
                    DashboardBackground()
                    ContentUnavailableView(
                        "Scanner indisponible",
                        systemImage: "barcode.viewfinder",
                        description: Text("La lecture de code-barres n'est pas prise en charge sur cet appareil.")
                    )
                }
            }

            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.5))
                }
                .padding()
            }
        }
    }
}
