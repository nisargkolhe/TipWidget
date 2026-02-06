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

  // MARK: - State Variables

  /// The bill amount as editable string
  @State private var billAmountString: String = ""

  /// Current tip percentage (0-30 range)
  @State private var tipPercentage: Double = 18

  /// Number of people for split (1 = no split, 2-10 for splitting)
  @State private var numberOfPeople: Int = 1

  /// Whether user is currently editing the bill amount
  @State private var isEditingBillAmount: Bool = false

  /// Focus state for bill amount text field
  @FocusState private var isBillFieldFocused: Bool

  // MARK: - Computed Properties

  /// Parsed bill amount as Double
  private var billValue: Double {
    Double(billAmountString) ?? 0
  }

  /// Tip amount calculated from bill and percentage
  private var tipAmount: Double {
    billValue * (tipPercentage / 100.0)
  }

  /// Total amount (bill + tip)
  private var totalAmount: Double {
    billValue + tipAmount
  }

  /// Per person amount when splitting
  private var perPersonAmount: Double {
    guard numberOfPeople > 1 else { return totalAmount }
    return totalAmount / Double(numberOfPeople)
  }

  /// Only show first 3 presets
  private var displayPresets: [ConfigurableTipPreset] {
    Array(tipPresets.prefix(3))
  }

  // MARK: - Body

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
    .onAppear {
      // Initialize bill amount string from passed value
      billAmountString = billAmount
    }
    .onTapGesture {
      // Dismiss keyboard when tapping outside
      isBillFieldFocused = false
      isEditingBillAmount = false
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
      // Bill amount display (tappable to edit)
      billAmountRow

      // Tip row
      tipRow

      // Divider
      Rectangle()
        .fill(Color.white.opacity(0.3))
        .frame(height: 1)

      // Total row
      totalRow

      // Per person row (only when splitting)
      if numberOfPeople > 1 {
        perPersonRow
      }

      // Tip presets (3 buttons)
      presetButtons

      // Tip slider
      tipSlider

      // Split stepper
      splitStepper

      // Action buttons
      actionButtons
    }
    .padding(20)
    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
  }

  // MARK: - Bill Amount Row

  private var billAmountRow: some View {
    HStack {
      Text("Bill")
        .font(.system(size: 16, weight: .medium, design: .rounded))
        .foregroundStyle(.secondary)
      Spacer()

      if isEditingBillAmount {
        HStack(spacing: 2) {
          Text("$")
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .foregroundStyle(.primary)
          TextField("0", text: $billAmountString)
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .foregroundStyle(.primary)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .focused($isBillFieldFocused)
            .frame(minWidth: 60)
        }
      } else {
        Text(billValue.asCurrencyCompact)
          .font(.system(size: 28, weight: .bold, design: .rounded))
          .foregroundStyle(.primary)
          .contentTransition(.numericText())
      }
    }
    .contentShape(Rectangle())
    .onTapGesture {
      withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
        isEditingBillAmount = true
        isBillFieldFocused = true
      }
    }
  }

  // MARK: - Tip Row

  private var tipRow: some View {
    HStack {
      Text("+Tip")
        .font(.system(size: 16, weight: .medium, design: .rounded))
        .foregroundStyle(.secondary)
      Spacer()
      Text(tipAmount.asCurrencyCompact)
        .font(.system(size: 24, weight: .bold, design: .rounded))
        .foregroundStyle(theme.accentColor)
        .contentTransition(.numericText())
      Text("\(Int(tipPercentage))%")
        .font(.system(size: 14, weight: .semibold, design: .rounded))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background {
          Capsule()
            .fill(Color.white.opacity(0.2))
        }
    }
  }

  // MARK: - Total Row

  private var totalRow: some View {
    HStack {
      Text("Total")
        .font(.system(size: 18, weight: .semibold, design: .rounded))
        .foregroundStyle(.primary)
      Spacer()
      Text(totalAmount.asCurrencyCompact)
        .font(.system(size: 32, weight: .heavy, design: .rounded))
        .foregroundStyle(.primary)
        .contentTransition(.numericText())
    }
  }

  // MARK: - Per Person Row

  private var perPersonRow: some View {
    HStack {
      HStack(spacing: 4) {
        Image(systemName: "person.fill")
          .font(.system(size: 12))
        Text("Per Person")
          .font(.system(size: 16, weight: .medium, design: .rounded))
      }
      .foregroundStyle(.secondary)
      Spacer()
      Text(perPersonAmount.asCurrencyCompact)
        .font(.system(size: 24, weight: .bold, design: .rounded))
        .foregroundStyle(theme.accentColor)
        .contentTransition(.numericText())
    }
  }

  // MARK: - Preset Buttons

  private var presetButtons: some View {
    HStack(spacing: 8) {
      ForEach(displayPresets) { preset in
        let isSelected = isPresetSelected(preset)
        let tip = preset.tipAmount(for: billValue)
        let total = billValue + tip

        Button {
          withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            selectPreset(preset)
          }
        } label: {
          VStack(spacing: 4) {
            Text(preset.label)
              .font(.system(size: 14, weight: .bold, design: .rounded))
              .foregroundStyle(isSelected ? .white : .primary)
            Text(tip.asCurrencyCompact)
              .font(.system(size: 12, weight: .semibold, design: .rounded))
              .foregroundStyle(isSelected ? .white.opacity(0.9) : theme.accentColor)
            Text(total.asCurrencyCompact)
              .font(.system(size: 10, weight: .medium, design: .rounded))
              .foregroundStyle(isSelected ? .white.opacity(0.7) : .secondary)
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 10)
          .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .fill(isSelected ? theme.accentColor : Color.white.opacity(0.15))
          }
        }
        .buttonStyle(.plain)
      }
    }
  }

  // MARK: - Tip Slider

  private var tipSlider: some View {
    HStack(spacing: 12) {
      Slider(value: $tipPercentage, in: 0...30, step: 1)
        .tint(theme.accentColor)

      Text("\(Int(tipPercentage))%")
        .font(.system(size: 18, weight: .bold, design: .rounded))
        .foregroundStyle(theme.accentColor)
        .frame(width: 50, alignment: .trailing)
        .contentTransition(.numericText())
    }
  }

  // MARK: - Split Stepper

  private var splitStepper: some View {
    HStack(spacing: 12) {
      // Minus button
      Button {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
          if numberOfPeople > 2 {
            numberOfPeople -= 1
          } else if numberOfPeople == 2 {
            // Going from 2 to 1 means "no split"
            numberOfPeople = 1
          }
        }
      } label: {
        Image(systemName: "minus")
          .font(.system(size: 16, weight: .bold))
          .foregroundStyle(numberOfPeople <= 1 ? .secondary : theme.accentColor)
          .frame(width: 36, height: 36)
          .background {
            Circle()
              .fill(Color.white.opacity(0.15))
          }
      }
      .buttonStyle(.plain)
      .disabled(numberOfPeople <= 1)

      // Person count display
      HStack(spacing: 4) {
        Image(systemName: "person.fill")
          .font(.system(size: 12))
          .foregroundStyle(.secondary)
        if numberOfPeople == 1 {
          Text("Split")
            .font(.system(size: 15, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
        } else {
          Text("\(numberOfPeople) people")
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(.primary)
            .contentTransition(.numericText())
        }
      }
      .frame(minWidth: 80)

      // Plus button
      Button {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
          if numberOfPeople == 1 {
            // Start splitting at 2
            numberOfPeople = 2
          } else if numberOfPeople < 10 {
            numberOfPeople += 1
          }
        }
      } label: {
        Image(systemName: "plus")
          .font(.system(size: 16, weight: .bold))
          .foregroundStyle(numberOfPeople >= 10 ? .secondary : theme.accentColor)
          .frame(width: 36, height: 36)
          .background {
            Circle()
              .fill(Color.white.opacity(0.15))
          }
      }
      .buttonStyle(.plain)
      .disabled(numberOfPeople >= 10)

      Spacer()
    }
  }

  // MARK: - Action Buttons

  private var actionButtons: some View {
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

  // MARK: - Preset Helpers

  private func isPresetSelected(_ preset: ConfigurableTipPreset) -> Bool {
    guard preset.type == .percentage else { return false }
    return Int(preset.value) == Int(tipPercentage)
  }

  private func selectPreset(_ preset: ConfigurableTipPreset) {
    switch preset.type {
    case .percentage:
      tipPercentage = min(preset.value, 30)  // Clamp to slider max
    case .fixed:
      // For fixed presets, calculate equivalent percentage
      if billValue > 0 {
        let equivalentPercentage = (preset.value / billValue) * 100
        tipPercentage = min(equivalentPercentage, 30)
      }
    }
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

#Preview("With Split") {
  TipOverlayView(
    capturedImage: nil,
    billAmount: "100",
    theme: .blue,
    tipPresets: defaultTipPresets,
    onRedoScan: {},
    onDismiss: {}
  )
}
