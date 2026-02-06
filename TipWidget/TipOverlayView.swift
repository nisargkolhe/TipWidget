//
//  TipOverlayView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-02-06.
//

import SwiftUI

/// Displays the captured receipt image with a draggable bottom sheet for tip controls.
/// The sheet can be swiped up to expand, causing the receipt image to shrink and fade.
struct TipOverlayView: View {
  /// The captured receipt image to display above the sheet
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

  // MARK: - Sheet State

  /// Sheet height detents
  private enum SheetDetent: CGFloat {
    case collapsed = 360    // Minimum height showing basic controls
    case medium = 500       // Mid-point
    case expanded = 680     // Full controls visible
  }

  /// Current sheet height
  @State private var sheetHeight: CGFloat = SheetDetent.collapsed.rawValue

  /// Drag gesture offset
  @GestureState private var dragOffset: CGFloat = 0

  /// Safe area insets for layout calculations
  @State private var safeAreaBottom: CGFloat = 0

  // MARK: - Tip Calculator State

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

  /// Current effective sheet height including drag
  private var effectiveSheetHeight: CGFloat {
    let height = sheetHeight - dragOffset
    return min(max(height, SheetDetent.collapsed.rawValue), SheetDetent.expanded.rawValue)
  }

  /// Progress from collapsed (0) to expanded (1)
  private var expansionProgress: CGFloat {
    let range = SheetDetent.expanded.rawValue - SheetDetent.collapsed.rawValue
    let progress = (effectiveSheetHeight - SheetDetent.collapsed.rawValue) / range
    return min(max(progress, 0), 1)
  }

  /// Image scale based on sheet expansion
  private var imageScale: CGFloat {
    1.0 - (expansionProgress * 0.7)  // Scale from 1.0 to 0.3
  }

  /// Image opacity based on sheet expansion
  private var imageOpacity: CGFloat {
    1.0 - expansionProgress  // Fade from 1.0 to 0.0
  }

  // MARK: - Body

  var body: some View {
    GeometryReader { geometry in
      let screenHeight = geometry.size.height
      let availableImageHeight = screenHeight - effectiveSheetHeight + safeAreaBottom

      ZStack(alignment: .bottom) {
        // Background color
        Color.black
          .ignoresSafeArea()

        // Receipt image (fits above the sheet)
        VStack {
          if availableImageHeight > 50 {
            imageView
              .frame(height: max(availableImageHeight - 20, 100))
              .scaleEffect(imageScale)
              .opacity(imageOpacity)
              .clipped()
          }
          Spacer()
        }

        // Draggable bottom sheet
        bottomSheet
          .frame(height: effectiveSheetHeight)
          .gesture(dragGesture)
      }
      .onAppear {
        safeAreaBottom = geometry.safeAreaInsets.bottom
        billAmountString = billAmount
      }
    }
    .ignoresSafeArea(.container, edges: .bottom)
    .onTapGesture {
      // Dismiss keyboard when tapping outside
      isBillFieldFocused = false
      isEditingBillAmount = false
    }
  }

  // MARK: - Image View

  @ViewBuilder
  private var imageView: some View {
    if let image = capturedImage {
      Image(uiImage: image)
        .resizable()
        .aspectRatio(contentMode: .fit)
        .cornerRadius(16)
        .padding(.horizontal, 16)
        .padding(.top, 16)
    } else {
      // Fallback when no image
      RoundedRectangle(cornerRadius: 16)
        .fill(Color.gray.opacity(0.3))
        .overlay {
          VStack(spacing: 12) {
            Image(systemName: "doc.text.viewfinder")
              .font(.system(size: 48))
              .foregroundStyle(.secondary)
            Text("Receipt")
              .font(.system(size: 16, weight: .medium, design: .rounded))
              .foregroundStyle(.secondary)
          }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }
  }

  // MARK: - Bottom Sheet

  private var bottomSheet: some View {
    VStack(spacing: 0) {
      // Drag handle
      dragHandle

      // Content
      ScrollView {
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
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
      }
      .scrollDisabled(effectiveSheetHeight < SheetDetent.medium.rawValue)
    }
    .background {
      RoundedRectangle(cornerRadius: 24, style: .continuous)
        .fill(.ultraThinMaterial)
        .shadow(color: .black.opacity(0.3), radius: 20, y: -5)
    }
  }

  // MARK: - Drag Handle

  private var dragHandle: some View {
    VStack(spacing: 8) {
      Capsule()
        .fill(Color.white.opacity(0.4))
        .frame(width: 40, height: 5)
        .padding(.top, 10)
    }
    .padding(.bottom, 8)
  }

  // MARK: - Drag Gesture

  private var dragGesture: some Gesture {
    DragGesture()
      .updating($dragOffset) { value, state, _ in
        state = value.translation.height
      }
      .onEnded { value in
        let velocity = value.predictedEndTranslation.height - value.translation.height
        let newHeight = sheetHeight - value.translation.height

        withAnimation(.interactiveSpring(response: 0.35, dampingFraction: 0.75)) {
          // Determine target detent based on velocity and position
          if velocity < -100 {
            // Fast swipe up - go to next detent
            if sheetHeight <= SheetDetent.collapsed.rawValue {
              sheetHeight = SheetDetent.medium.rawValue
            } else {
              sheetHeight = SheetDetent.expanded.rawValue
            }
          } else if velocity > 100 {
            // Fast swipe down - go to previous detent
            if sheetHeight >= SheetDetent.expanded.rawValue {
              sheetHeight = SheetDetent.medium.rawValue
            } else {
              sheetHeight = SheetDetent.collapsed.rawValue
            }
          } else {
            // Snap to nearest detent
            let detents: [CGFloat] = [
              SheetDetent.collapsed.rawValue,
              SheetDetent.medium.rawValue,
              SheetDetent.expanded.rawValue
            ]
            sheetHeight = detents.min(by: { abs($0 - newHeight) < abs($1 - newHeight) }) ?? SheetDetent.collapsed.rawValue
          }
        }
      }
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
        // Expand sheet when editing
        sheetHeight = SheetDetent.expanded.rawValue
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
