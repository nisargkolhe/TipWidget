//
//  ReceiptScannerView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-02-01.
//

import SwiftUI
import VisionKit

// MARK: - CameraScannerView (Root View for Camera-First Launch)
/// The primary camera scanner view that serves as the app's home screen.
/// Users can scan receipts or tap "Enter manually" to access the calculator.
struct CameraScannerView: View {
  let tipPresets: [ConfigurableTipPreset]
  let theme: ColorTheme
  let onAmountSelected: (String) -> Void
  let onManualEntry: () -> Void

  @State private var detectedAmount: Double?
  @State private var lastUpdateTime: Date = .distantPast
  @State private var parseTask: Task<Void, Never>?

  var body: some View {
    ZStack(alignment: .bottom) {
      DataScannerRepresentable(onTextRecognized: handleRecognizedText)
        .ignoresSafeArea()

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

        // Manual entry button (always visible when amount detected)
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
      } else {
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
