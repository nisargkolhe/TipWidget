//
//  TipOverlayView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-02-06.
//

import SwiftUI

/// Displays the captured receipt image as a static background with tip controls overlay.
/// This view is shown after the user confirms a scanned bill amount.
struct TipOverlayView: View {
  /// The captured receipt image to display as background
  let capturedImage: UIImage?

  /// The detected/entered bill amount
  let billAmount: String

  /// The current color theme
  let theme: ColorTheme

  /// Tip presets for quick selection
  let tipPresets: [ConfigurableTipPreset]

  /// Callback to return to the camera scanner
  let onRedoScan: () -> Void

  /// Callback to dismiss to the calculator view
  let onDismiss: () -> Void

  /// Parsed bill amount as Double
  private var billValue: Double {
    Double(billAmount) ?? 0
  }

  var body: some View {
    ZStack {
      // Background: Captured receipt image or fallback gradient
      backgroundView

      // Semi-transparent overlay for readability
      Color.black.opacity(0.4)
        .ignoresSafeArea()

      // Main content overlay
      VStack {
        Spacer()

        overlayCard
          .padding(.horizontal, 16)
          .padding(.bottom, 16)
      }
    }
  }

  // MARK: - Background View

  @ViewBuilder
  private var backgroundView: some View {
    if let image = capturedImage {
      Image(uiImage: image)
        .resizable()
        .aspectRatio(contentMode: .fill)
        .ignoresSafeArea()
    } else {
      // Fallback gradient when no image is available
      LinearGradient(
        colors: [Color.gray.opacity(0.3), Color.gray.opacity(0.5)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
      .ignoresSafeArea()
    }
  }

  // MARK: - Overlay Card

  private var overlayCard: some View {
    VStack(spacing: 16) {
      // Bill amount display
      HStack {
        Text("Bill")
          .font(.system(size: 16, weight: .medium, design: .rounded))
          .foregroundStyle(.secondary)
        Spacer()
        Text(billValue.asCurrencyCompact)
          .font(.system(size: 28, weight: .bold, design: .rounded))
          .foregroundStyle(.primary)
      }

      Divider()

      // Tip preset previews
      HStack(spacing: 6) {
        ForEach(tipPresets) { preset in
          let tip = preset.tipAmount(for: billValue)
          let total = billValue + tip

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
      }

      // Placeholder for future tip controls
      Text("Tip controls coming in next plan")
        .font(.system(size: 14, weight: .regular, design: .rounded))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background {
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Color.gray.opacity(0.2))
        }

      // Action buttons
      HStack(spacing: 12) {
        // Redo scan button
        Button {
          onRedoScan()
        } label: {
          HStack(spacing: 6) {
            Image(systemName: "arrow.counterclockwise")
              .font(.system(size: 14, weight: .medium))
            Text("Redo scan")
              .font(.system(size: 15, weight: .medium, design: .rounded))
          }
          .foregroundStyle(theme.accentColor)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 14)
          .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .stroke(theme.accentColor, lineWidth: 2)
          }
        }
        .buttonStyle(.plain)

        // Use calculator button
        Button {
          onDismiss()
        } label: {
          HStack(spacing: 6) {
            Image(systemName: "keyboard")
              .font(.system(size: 14, weight: .medium))
            Text("Calculator")
              .font(.system(size: 15, weight: .medium, design: .rounded))
          }
          .foregroundStyle(.white)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 14)
          .background(theme.accentColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
      }
    }
    .padding(20)
    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
  }
}

// MARK: - Preview

#Preview("With Image") {
  TipOverlayView(
    capturedImage: nil,
    billAmount: "45.67",
    theme: .green,
    tipPresets: defaultTipPresets,
    onRedoScan: {},
    onDismiss: {}
  )
}

#Preview("Without Image") {
  TipOverlayView(
    capturedImage: nil,
    billAmount: "123",
    theme: .purple,
    tipPresets: defaultTipPresets,
    onRedoScan: {},
    onDismiss: {}
  )
}
