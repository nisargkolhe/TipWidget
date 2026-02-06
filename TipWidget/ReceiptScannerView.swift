//
//  ReceiptScannerView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-02-01.
//

import SwiftUI
import VisionKit

// MARK: - Scan State Machine
/// Represents the current state of the receipt scanner
enum ScanState: Equatable {
  case scanning
  case detected(Double)
  case confirming(Double)

  static func == (lhs: ScanState, rhs: ScanState) -> Bool {
    switch (lhs, rhs) {
    case (.scanning, .scanning):
      return true
    case (.detected(let a), .detected(let b)):
      return a == b
    case (.confirming(let a), .confirming(let b)):
      return a == b
    default:
      return false
    }
  }
}

// MARK: - CameraScannerView (Root View for Camera-First Launch)
/// The primary camera scanner view that serves as the app's home screen.
/// Users can scan receipts or tap "Enter manually" to access the calculator.
struct CameraScannerView: View {
  let tipPresets: [ConfigurableTipPreset]
  let theme: ColorTheme
  let onAmountSelected: (String, UIImage?) -> Void
  let onManualEntry: () -> Void

  @State private var scanState: ScanState = .scanning
  @State private var showTimeoutHint: Bool = false
  @State private var confirmationProgress: Double = 0
  @State private var lastUpdateTime: Date = .distantPast
  @State private var parseTask: Task<Void, Never>?
  @State private var timeoutTask: Task<Void, Never>?
  @State private var confirmationTask: Task<Void, Never>?
  @State private var stableAmount: Double?
  @State private var stableAmountTime: Date = .distantPast
  @State private var capturedImage: UIImage? = nil

  // Animation states
  @State private var scannerPulse: Bool = false

  // Reference to scanner for image capture
  @State private var scannerController: DataScannerViewController?

  private let confirmationDuration: Double = 1.5
  private let timeoutDuration: UInt64 = 10_000_000_000 // 10 seconds in nanoseconds
  private let stableThreshold: TimeInterval = 0.5

  var body: some View {
    ZStack(alignment: .bottom) {
      DataScannerRepresentable(
        onTextRecognized: handleRecognizedText,
        onScannerReady: { scanner in
          scannerController = scanner
        }
      )
      .ignoresSafeArea()

      // Scanning indicator overlay (only during scanning state)
      if case .scanning = scanState {
        scanningIndicator
      }

      overlayCard
        .transition(.move(edge: .bottom))
    }
    .onAppear {
      startTimeoutTimer()
    }
    .onDisappear {
      cancelAllTasks()
    }
  }

  // MARK: - Scanning Indicator Animation
  private var scanningIndicator: some View {
    VStack {
      Spacer()

      // Viewfinder-style scanning animation
      ZStack {
        // Pulsing rounded rectangle outline
        RoundedRectangle(cornerRadius: 16, style: .continuous)
          .strokeBorder(theme.accentColor, lineWidth: 3)
          .frame(width: 200, height: 120)
          .opacity(scannerPulse ? 0.3 : 0.8)

        // Corner brackets
        ScannerCorners(color: theme.accentColor, opacity: scannerPulse ? 0.5 : 1.0)
          .frame(width: 200, height: 120)

        // Scanning line
        Rectangle()
          .fill(
            LinearGradient(
              colors: [.clear, theme.accentColor.opacity(0.6), .clear],
              startPoint: .leading,
              endPoint: .trailing
            )
          )
          .frame(width: 180, height: 2)
          .offset(y: scannerPulse ? -50 : 50)
      }
      .onAppear {
        withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
          scannerPulse = true
        }
      }

      Spacer()
      Spacer() // Push indicator above the overlay card
    }
    .padding(.bottom, 180) // Offset from bottom overlay card
  }

  // MARK: - Overlay Card
  private var overlayCard: some View {
    VStack(spacing: 12) {
      switch scanState {
      case .scanning:
        scanningCard

      case .detected(let bill), .confirming(let bill):
        detectedCard(bill: bill)
      }
    }
    .padding(20)
    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    .padding(.horizontal, 16)
    .padding(.bottom, 16)
    .animation(.easeInOut(duration: 0.3), value: scanState)
  }

  // MARK: - Scanning State Card
  private var scanningCard: some View {
    VStack(spacing: 12) {
      // Scanning hint
      HStack(spacing: 8) {
        Image(systemName: "viewfinder")
          .font(.system(size: 20))
          .foregroundStyle(theme.accentColor)
        Text("Point camera at your receipt")
          .font(.system(size: 17, weight: .medium, design: .rounded))
          .foregroundStyle(.secondary)
      }
      .padding(.vertical, 8)

      // Timeout hint (appears after ~10 seconds)
      if showTimeoutHint {
        Text("Having trouble? Try moving closer or tap Enter manually")
          .font(.system(size: 14, weight: .regular, design: .rounded))
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
          .transition(.opacity.combined(with: .scale(scale: 0.95)))
      }

      // Manual entry button (always visible)
      Button {
        onManualEntry()
      } label: {
        HStack(spacing: 6) {
          Image(systemName: "keyboard")
            .font(.system(size: 14))
          Text("Enter manually")
            .font(.system(size: 15, weight: .medium, design: .rounded))
        }
        .foregroundStyle(.secondary)
        .padding(.top, 4)
      }
      .buttonStyle(.plain)
    }
  }

  // MARK: - Detected Amount Card
  private func detectedCard(bill: Double) -> some View {
    let isConfirming = if case .confirming = scanState { true } else { false }

    return VStack(spacing: 12) {
      // Bill amount with confirmation indicator
      HStack {
        Text("Bill")
          .font(.system(size: 16, weight: .medium, design: .rounded))
          .foregroundStyle(.secondary)
        Spacer()
        HStack(spacing: 8) {
          if isConfirming {
            Image(systemName: "checkmark.circle.fill")
              .font(.system(size: 20))
              .foregroundStyle(.green)
          }
          Text(bill.asCurrencyCompact)
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .foregroundStyle(isConfirming ? .green : .primary)
        }
      }

      // Confirmation progress bar (only during confirming state)
      if isConfirming {
        VStack(spacing: 4) {
          GeometryReader { geometry in
            ZStack(alignment: .leading) {
              RoundedRectangle(cornerRadius: 2)
                .fill(Color.gray.opacity(0.3))
                .frame(height: 4)

              RoundedRectangle(cornerRadius: 2)
                .fill(theme.accentColor)
                .frame(width: geometry.size.width * confirmationProgress, height: 4)
            }
          }
          .frame(height: 4)

          Text("Confirming...")
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
      }

      Divider()

      // Preset tip previews
      HStack(spacing: 6) {
        ForEach(tipPresets) { preset in
          let tip = preset.tipAmount(for: bill)
          let total = bill + tip
          Button {
            confirmImmediately(bill: bill)
          } label: {
            VStack(spacing: 4) {
              Text(preset.label)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
              Text(tip.asCurrencyCompact)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(theme.accentColor)
              Text(total.asCurrencyCompact)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background {
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(.ultraThinMaterial)
            }
          }
          .buttonStyle(.plain)
        }
      }

      // Use This Amount button (tapping immediately confirms)
      Button {
        confirmImmediately(bill: bill)
      } label: {
        Text("Use This Amount")
          .font(.system(size: 17, weight: .semibold, design: .rounded))
          .foregroundStyle(.white)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 14)
          .background(theme.accentColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      }

      // Not right? and Enter manually buttons
      HStack {
        Button {
          resetToScanning()
        } label: {
          Text("Not right?")
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundStyle(theme.accentColor)
        }
        .buttonStyle(.plain)

        Spacer()

        Button {
          onManualEntry()
        } label: {
          HStack(spacing: 6) {
            Image(systemName: "keyboard")
              .font(.system(size: 14))
            Text("Enter manually")
              .font(.system(size: 15, weight: .medium, design: .rounded))
          }
          .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
      }
      .padding(.top, 4)
    }
  }

  // MARK: - Timer and Task Management
  private func startTimeoutTimer() {
    timeoutTask?.cancel()
    timeoutTask = Task {
      try? await Task.sleep(nanoseconds: timeoutDuration)
      guard !Task.isCancelled else { return }
      await MainActor.run {
        if case .scanning = scanState {
          withAnimation(.easeInOut(duration: 0.3)) {
            showTimeoutHint = true
          }
        }
      }
    }
  }

  private func startConfirmation(for amount: Double) {
    confirmationTask?.cancel()
    confirmationProgress = 0

    withAnimation {
      scanState = .confirming(amount)
    }

    // Animate the progress bar
    let steps = 30
    let stepDuration = confirmationDuration / Double(steps)

    confirmationTask = Task {
      for i in 1...steps {
        try? await Task.sleep(nanoseconds: UInt64(stepDuration * 1_000_000_000))
        guard !Task.isCancelled else { return }
        await MainActor.run {
          withAnimation(.linear(duration: stepDuration)) {
            confirmationProgress = Double(i) / Double(steps)
          }
        }
      }

      // Auto-navigate after confirmation completes
      guard !Task.isCancelled else { return }
      await MainActor.run {
        confirmImmediately(bill: amount)
      }
    }
  }

  private func confirmImmediately(bill: Double) {
    confirmationTask?.cancel()
    let formatted = bill.truncatingRemainder(dividingBy: 1) == 0
      ? String(Int(bill))
      : String(format: "%.2f", bill)

    // Capture the current frame before navigating
    if let scanner = scannerController {
      captureFrame(from: scanner) { image in
        onAmountSelected(formatted, image)
      }
    } else {
      onAmountSelected(formatted, nil)
    }
  }

  private func captureFrame(from scanner: DataScannerViewController, completion: @escaping (UIImage?) -> Void) {
    // Use capturePhoto for high-quality capture
    Task {
      do {
        let photo = try await scanner.capturePhoto()
        await MainActor.run {
          completion(photo)
        }
      } catch {
        // Fallback: try to get a snapshot from the view
        await MainActor.run {
          let renderer = UIGraphicsImageRenderer(bounds: scanner.view.bounds)
          let snapshot = renderer.image { context in
            scanner.view.drawHierarchy(in: scanner.view.bounds, afterScreenUpdates: false)
          }
          completion(snapshot)
        }
      }
    }
  }

  private func resetToScanning() {
    confirmationTask?.cancel()
    stableAmount = nil
    stableAmountTime = .distantPast
    confirmationProgress = 0

    withAnimation {
      scanState = .scanning
      showTimeoutHint = false
    }

    startTimeoutTimer()
  }

  private func cancelAllTasks() {
    parseTask?.cancel()
    timeoutTask?.cancel()
    confirmationTask?.cancel()
  }

  private func handleRecognizedText(_ items: [RecognizedItem]) {
    let now = Date()
    guard now.timeIntervalSince(lastUpdateTime) >= 0.3 else { return }
    lastUpdateTime = now

    let textItems: [RecognizedTextItem] = items.compactMap {
      switch $0 {
      case .text(let text):
        let bounds = text.bounds
        let midY = (bounds.topLeft.y + bounds.bottomLeft.y) / 2
        return RecognizedTextItem(text: text.transcript, midY: midY)
      default:
        return nil
      }
    }

    parseTask?.cancel()
    parseTask = Task {
      if let amount = await ReceiptTextParser.extractTotal(from: textItems) {
        await MainActor.run {
          handleDetectedAmount(amount)
        }
      }
    }
  }

  private func handleDetectedAmount(_ amount: Double) {
    // Cancel timeout timer since we detected something
    timeoutTask?.cancel()
    showTimeoutHint = false

    let now = Date()

    // Check if this is the same amount as before (debounce for stability)
    if let stable = stableAmount, abs(stable - amount) < 0.01 {
      // Same amount, check if it's been stable long enough
      if now.timeIntervalSince(stableAmountTime) >= stableThreshold {
        // Amount is stable, transition to confirming if not already
        if case .scanning = scanState {
          withAnimation {
            scanState = .detected(amount)
          }
          startConfirmation(for: amount)
        } else if case .detected = scanState {
          // Already detected, start confirming
          startConfirmation(for: amount)
        }
      }
    } else {
      // New amount detected, update stable tracking
      stableAmount = amount
      stableAmountTime = now

      // Show detected state but don't start confirmation yet
      if case .scanning = scanState {
        withAnimation {
          scanState = .detected(amount)
        }
      } else if case .detected(let oldAmount) = scanState, abs(oldAmount - amount) >= 0.01 {
        // Amount changed, reset confirmation and update
        confirmationTask?.cancel()
        confirmationProgress = 0
        withAnimation {
          scanState = .detected(amount)
        }
      }
    }
  }
}

// MARK: - Scanner Corner Brackets
struct ScannerCorners: View {
  let color: Color
  let opacity: Double

  var body: some View {
    ZStack {
      // Top-left corner
      CornerBracket(rotation: 0, color: color, opacity: opacity)
        .position(x: 20, y: 20)

      // Top-right corner
      CornerBracket(rotation: 90, color: color, opacity: opacity)
        .position(x: 180, y: 20)

      // Bottom-right corner
      CornerBracket(rotation: 180, color: color, opacity: opacity)
        .position(x: 180, y: 100)

      // Bottom-left corner
      CornerBracket(rotation: 270, color: color, opacity: opacity)
        .position(x: 20, y: 100)
    }
  }
}

struct CornerBracket: View {
  let rotation: Double
  let color: Color
  let opacity: Double

  var body: some View {
    Path { path in
      path.move(to: CGPoint(x: 0, y: 15))
      path.addLine(to: CGPoint(x: 0, y: 0))
      path.addLine(to: CGPoint(x: 15, y: 0))
    }
    .stroke(color.opacity(opacity), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    .frame(width: 15, height: 15)
    .rotationEffect(.degrees(rotation))
  }
}

// MARK: - ReceiptScannerView (Legacy Modal Scanner - kept for backward compatibility)
/// Modal version of the scanner with dismiss button, used when scanner is presented as a sheet/cover.
struct ReceiptScannerView: View {
  let tipPresets: [ConfigurableTipPreset]
  let theme: ColorTheme
  let onAmountSelected: (String) -> Void
  let onDismiss: () -> Void

  @State private var detectedAmount: Double?
  @State private var lastUpdateTime: Date = .distantPast
  @State private var parseTask: Task<Void, Never>?

  var body: some View {
    ZStack(alignment: .bottom) {
      DataScannerRepresentable(onTextRecognized: handleRecognizedText)
        .ignoresSafeArea()

      // Close button
      VStack {
        HStack {
          Spacer()
          Button {
            onDismiss()
          } label: {
            Image(systemName: "xmark.circle.fill")
              .font(.system(size: 32))
              .foregroundStyle(.white.opacity(0.9))
              .shadow(radius: 4)
          }
          .padding(20)
        }
        Spacer()
      }

      overlayCard
        .transition(.move(edge: .bottom))
    }
  }

  private var overlayCard: some View {
    VStack(spacing: 12) {
      if let bill = detectedAmount {
        // Bill amount
        HStack {
          Text("Bill")
            .font(.system(size: 16, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
          Spacer()
          Text(bill.asCurrencyCompact)
            .font(.system(size: 24, weight: .bold, design: .rounded))
        }

        Divider()

        // Preset tip previews
        HStack(spacing: 6) {
          ForEach(tipPresets) { preset in
            let tip = preset.tipAmount(for: bill)
            let total = bill + tip
            Button {
              let formatted = bill.truncatingRemainder(dividingBy: 1) == 0
                ? String(Int(bill))
                : String(format: "%.2f", bill)
              onAmountSelected(formatted)
            } label: {
              VStack(spacing: 4) {
                Text(preset.label)
                  .font(.system(size: 12, weight: .semibold, design: .rounded))
                  .foregroundStyle(.secondary)
                Text(tip.asCurrencyCompact)
                  .font(.system(size: 14, weight: .bold, design: .rounded))
                  .foregroundStyle(theme.accentColor)
                Text(total.asCurrencyCompact)
                  .font(.system(size: 11, weight: .medium, design: .rounded))
                  .foregroundStyle(.secondary)
              }
              .frame(maxWidth: .infinity)
              .padding(.vertical, 8)
              .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                  .fill(.ultraThinMaterial)
              }
            }
            .buttonStyle(.plain)
          }
        }

        Button {
          let formatted = bill.truncatingRemainder(dividingBy: 1) == 0
            ? String(Int(bill))
            : String(format: "%.2f", bill)
          onAmountSelected(formatted)
        } label: {
          Text("Use This Amount")
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(theme.accentColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
      } else {
        HStack(spacing: 8) {
          Image(systemName: "viewfinder")
            .font(.system(size: 20))
            .foregroundStyle(theme.accentColor)
          Text("Point camera at your receipt")
            .font(.system(size: 17, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
      }
    }
    .padding(20)
    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    .padding(.horizontal, 16)
    .padding(.bottom, 16)
    .animation(.easeInOut(duration: 0.3), value: detectedAmount)
  }

  private func handleRecognizedText(_ items: [RecognizedItem]) {
    let now = Date()
    guard now.timeIntervalSince(lastUpdateTime) >= 0.3 else { return }
    lastUpdateTime = now

    let textItems: [RecognizedTextItem] = items.compactMap {
      switch $0 {
      case .text(let text):
        let bounds = text.bounds
        let midY = (bounds.topLeft.y + bounds.bottomLeft.y) / 2
        return RecognizedTextItem(text: text.transcript, midY: midY)
      default:
        return nil
      }
    }

    parseTask?.cancel()
    parseTask = Task {
      if let amount = await ReceiptTextParser.extractTotal(from: textItems) {
        await MainActor.run {
          withAnimation {
            detectedAmount = amount
          }
        }
      }
    }
  }
}

// MARK: - DataScanner UIViewControllerRepresentable
struct DataScannerRepresentable: UIViewControllerRepresentable {
  let onTextRecognized: ([RecognizedItem]) -> Void
  var onScannerReady: ((DataScannerViewController) -> Void)?

  func makeUIViewController(context: Context) -> DataScannerViewController {
    let scanner = DataScannerViewController(
      recognizedDataTypes: [.text()],
      qualityLevel: .balanced,
      recognizesMultipleItems: true,
      isHighFrameRateTrackingEnabled: false,
      isHighlightingEnabled: true
    )
    scanner.delegate = context.coordinator
    try? scanner.startScanning()

    // Notify parent that scanner is ready
    DispatchQueue.main.async {
      onScannerReady?(scanner)
    }

    return scanner
  }

  func updateUIViewController(_ uiViewController: DataScannerViewController, context: Context) {}

  func makeCoordinator() -> Coordinator {
    Coordinator(onTextRecognized: onTextRecognized)
  }

  static func dismantleUIViewController(_ uiViewController: DataScannerViewController, coordinator: Coordinator) {
    uiViewController.stopScanning()
  }

  class Coordinator: NSObject, DataScannerViewControllerDelegate {
    let onTextRecognized: ([RecognizedItem]) -> Void

    init(onTextRecognized: @escaping ([RecognizedItem]) -> Void) {
      self.onTextRecognized = onTextRecognized
    }

    func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {}

    func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
      onTextRecognized(allItems)
    }

    func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
      onTextRecognized(allItems)
    }

    func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) {
      onTextRecognized(allItems)
    }

    func dataScannerDidZoom(_ dataScanner: DataScannerViewController) {}

    func dataScanner(_ dataScanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {}
  }
}
