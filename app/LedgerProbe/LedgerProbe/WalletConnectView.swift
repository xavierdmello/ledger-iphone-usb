// WalletConnect screen: scan or paste a wc: link, approve dApps, see and end sessions.

import AVFoundation
import ReownWalletKit
import SwiftUI

struct WalletConnectView: View {
    @ObservedObject var service: WalletConnectService
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var scanning = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { scanning = true } label: { Label("Scan QR code", systemImage: "qrcode.viewfinder") }
                    HStack {
                        TextField("Paste a wc: link", text: $link)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Connect") { service.pair(link); link = "" }
                            .disabled(link.isEmpty)
                    }
                    if service.isPairing { HStack { ProgressView(); Text("Connecting…") } }
                } footer: {
                    Text("On any dApp, choose WalletConnect and scan its QR code. Every request is approved on your Ledger.")
                }

                Section("Connected dApps") {
                    if service.sessions.isEmpty {
                        Text("None yet").foregroundColor(.secondary)
                    }
                    ForEach(service.sessions, id: \.topic) { s in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.peer.name).font(.headline)
                            Text(s.peer.url).font(.caption).foregroundColor(.secondary)
                        }
                        .swipeActions {
                            Button("Disconnect", role: .destructive) { Task { await service.disconnect(s) } }
                        }
                    }
                }
            }
            .navigationTitle("WalletConnect")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(isPresented: $scanning) {
                QRScannerView { code in
                    scanning = false
                    service.pair(code)
                }
                .ignoresSafeArea()
            }
            .alert("WalletConnect", isPresented: Binding(get: { service.lastError != nil }, set: { if !$0 { service.lastError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(service.lastError ?? "")
            }
        }
        .onAppear { service.start() }
    }
}

/// Approval card for a dApp's session proposal.
struct WalletConnectProposalView: View {
    @ObservedObject var service: WalletConnectService
    let proposal: Session.Proposal
    @State private var working = false

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "link.circle.fill").font(.system(size: 44)).foregroundColor(.blue)
            Text("Connect to \(proposal.proposer.name)?").font(.headline).multilineTextAlignment(.center)
            Text(proposal.proposer.url).font(.subheadline).foregroundColor(.secondary)
            Text("The dApp will see your Ledger's address. Every transaction and signature still needs approval on the Ledger.")
                .font(.footnote).foregroundColor(.secondary).multilineTextAlignment(.center)
            HStack {
                Button("Reject", role: .cancel) { Task { await service.reject(proposal) } }
                    .buttonStyle(.bordered)
                Button("Connect") {
                    working = true
                    Task { await service.approve(proposal); working = false }
                }
                .buttonStyle(.borderedProminent)
                .disabled(working)
            }
            if working { ProgressView() }
        }
        .padding(24)
        .presentationDetents([.medium])
    }
}

/// Camera QR scanner using AVFoundation.
struct QRScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> ScannerController {
        let vc = ScannerController()
        vc.onCode = onCode
        return vc
    }

    func updateUIViewController(_ uiViewController: ScannerController, context: Context) {}

    final class ScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
        var onCode: ((String) -> Void)?
        private let session = AVCaptureSession()
        private var delivered = false

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .black
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
                let label = UILabel()
                label.text = "Camera unavailable"
                label.textColor = .white
                label.frame = view.bounds
                label.textAlignment = .center
                view.addSubview(label)
                return
            }
            session.addInput(input)
            let output = AVCaptureMetadataOutput()
            guard session.canAddOutput(output) else { return }
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)
            output.metadataObjectTypes = [.qr]
            let preview = AVCaptureVideoPreviewLayer(session: session)
            preview.videoGravity = .resizeAspectFill
            preview.frame = view.layer.bounds
            view.layer.addSublayer(preview)
            DispatchQueue.global(qos: .userInitiated).async { [session] in session.startRunning() }
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            view.layer.sublayers?.compactMap { $0 as? AVCaptureVideoPreviewLayer }.forEach { $0.frame = view.bounds }
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            DispatchQueue.global(qos: .userInitiated).async { [session] in session.stopRunning() }
        }

        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
                            from connection: AVCaptureConnection) {
            guard !delivered, let code = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
            delivered = true
            onCode?(code)
        }
    }
}
