//
//  TipOverlayView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-02-06.
//

import SwiftUI

/// Tracks which field the numpad is currently editing
private enum InputMode: Equatable {
  case none           // No field selected, numpad hidden
  case billAmount     // Editing the bill amount
  case customTip      // Editing a custom tip amount
}

/// Displays the captured receipt image with a draggable bottom sheet for tip controls.
/// The sheet can be swiped up to expand, revealing a numpad for direct input.
/// Collapsed state shows tip controls; expanded state adds the numpad.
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

  /// Sheet height detents (simplified: collapsed shows controls, expanded adds numpad)
  private enum SheetDetent: CGFloat {
    case collapsed = 400    // Controls only, no numpad
    case expanded = 700     // Full height with numpad visible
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

  /// Current input mode (which field numpad edits)
  @State private var inputMode: InputMode = .none

  /// Custom tip amount string (for fixed dollar tip entry)
  @State private var customTipString: String = ""

  /// Whether using custom tip amount vs percentage
  @State private var useCustomTip: Bool = false

  // MARK: - Computed Properties

  /// Parsed bill amount as Double
  private var billValue: Double {
    Double(billAmountString) ?? 0
  }

  /// Tip amount calculated from bill and percentage (or custom amount)
  private var tipAmount: Double {
    if useCustomTip {
      return Double(customTipString) ?? 0
    }
    return billValue * (tipPercentage / 100.0)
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

  /// Numpad opacity - fades in as sheet expands past 50%
  private var numpadOpacity: CGFloat {
    let threshold: CGFloat = 0.3
    guard expansionProgress > threshold else { return 0 }
    return (expansionProgress - threshold) / (1 - threshold)
  }

  /// Whether sheet is in expanded state (showing numpad)
  private var isExpanded: Bool {
    sheetHeight >= SheetDetent.expanded.rawValue - 50
  }

  /// The string currently being edited by numpad
  private var currentEditingString: String {
    switch inputMode {
    case .none: return ""
    case .billAmount: return billAmountString
    case .customTip: return customTipString
    }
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
        startCursorBlink()
      }
    }
    .ignoresSafeArea(.container, edges: .bottom)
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

      // Content - tip controls always visible
      VStack(spacing: 12) {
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

        // Action button (just redo scan, calculator button removed)
        redoScanButton
      }
      .padding(.horizontal, 20)

      // Numpad - only visible when expanded
      if numpadOpacity > 0 {
        numpadView
          .opacity(numpadOpacity)
          .padding(.horizontal, 20)
          .padding(.top, 12)
          .transition(.opacity.combined(with: .move(edge: .bottom)))
      }

      Spacer(minLength: 0)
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
        let midPoint = (SheetDetent.collapsed.rawValue + SheetDetent.expanded.rawValue) / 2

        withAnimation(.interactiveSpring(response: 0.35, dampingFraction: 0.75)) {
          // Simplified two-detent logic
          if velocity < -100 {
            // Fast swipe up - expand
            sheetHeight = SheetDetent.expanded.rawValue
            // Keep input mode if already editing, otherwise stay none
          } else if velocity > 100 {
            // Fast swipe down - collapse and exit edit mode
            sheetHeight = SheetDetent.collapsed.rawValue
            inputMode = .none
          } else {
            // Snap to nearest detent
            if newHeight > midPoint {
              sheetHeight = SheetDetent.expanded.rawValue
            } else {
              sheetHeight = SheetDetent.collapsed.rawValue
              inputMode = .none
            }
          }
        }
      }
  }

  // MARK: - Bill Amount Row

  private var billAmountRow: some View {
    let isEditing = inputMode == .billAmount

    return HStack {
      Text("Bill")
        .font(.system(size: 16, weight: .medium, design: .rounded))
        .foregroundStyle(isEditing ? theme.accentColor : .secondary)
      Spacer()

      HStack(spacing: 2) {
        Text(billValue.asCurrencyCompact)
          .font(.system(size: 28, weight: .bold, design: .rounded))
          .foregroundStyle(Color.primary.opacity(isEditing ? 1.0 : 0.8))
          .contentTransition(.numericText())

        // Blinking cursor when editing
        if isEditing {
          Rectangle()
            .fill(theme.accentColor)
            .frame(width: 2, height: 24)
            .opacity(cursorOpacity)
        }
      }
    }
    .padding(.vertical, 8)
    .padding(.horizontal, 12)
    .background {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(isEditing ? theme.accentColor.opacity(0.15) : Color.clear)
    }
    .contentShape(Rectangle())
    .onTapGesture {
      withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
        inputMode = .billAmount
        // Auto-expand to reveal numpad
        sheetHeight = SheetDetent.expanded.rawValue
      }
    }
  }

  /// Cursor blink state
  @State private var cursorOpacity: Double = 1.0

  // MARK: - Tip Row

  private var tipRow: some View {
    let isEditing = inputMode == .customTip

    return HStack {
      Text("+Tip")
        .font(.system(size: 16, weight: .medium, design: .rounded))
        .foregroundStyle(isEditing ? theme.accentColor : .secondary)
      Spacer()

      HStack(spacing: 4) {
        Text(tipAmount.asCurrencyCompact)
          .font(.system(size: 24, weight: .bold, design: .rounded))
          .foregroundStyle(theme.accentColor)
          .contentTransition(.numericText())

        // Blinking cursor when editing custom tip
        if isEditing {
          Rectangle()
            .fill(theme.accentColor)
            .frame(width: 2, height: 20)
            .opacity(cursorOpacity)
        }

        // Show percentage badge when using percentage mode
        if !useCustomTip {
          Text("\(Int(tipPercentage))%")
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background {
              Capsule()
                .fill(Color.white.opacity(0.2))
            }
        } else {
          // Show "custom" badge when using custom tip
          Text("custom")
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background {
              Capsule()
                .fill(Color.white.opacity(0.2))
            }
        }
      }
    }
    .padding(.vertical, 6)
    .padding(.horizontal, 12)
    .background {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(isEditing ? theme.accentColor.opacity(0.15) : Color.clear)
    }
    .contentShape(Rectangle())
    .onTapGesture {
      withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
        // Switch to custom tip mode and start editing
        useCustomTip = true
        inputMode = .customTip
        // Auto-expand to reveal numpad
        sheetHeight = SheetDetent.expanded.rawValue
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
        .onChange(of: tipPercentage) { _, _ in
          // Switch to percentage mode when slider is used
          if useCustomTip {
            useCustomTip = false
          }
          // Exit custom tip edit mode if active
          if inputMode == .customTip {
            inputMode = .none
          }
        }

      Text("\(Int(tipPercentage))%")
        .font(.system(size: 18, weight: .bold, design: .rounded))
        .foregroundStyle(useCustomTip ? .secondary : theme.accentColor)
        .frame(width: 50, alignment: .trailing)
        .contentTransition(.numericText())
    }
    .opacity(useCustomTip ? 0.5 : 1.0)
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

  // MARK: - Redo Scan Button

  private var redoScanButton: some View {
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
      .padding(.vertical, 12)
      .background {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .stroke(theme.accentColor, lineWidth: 2)
      }
    }
    .buttonStyle(.plain)
  }

  // MARK: - Numpad View

  private var numpadView: some View {
    VStack(spacing: 8) {
      // Done button to collapse sheet
      HStack {
        Spacer()
        Button {
          withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            inputMode = .none
            sheetHeight = SheetDetent.collapsed.rawValue
          }
        } label: {
          Text("Done")
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(theme.accentColor)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background {
              Capsule()
                .fill(theme.accentColor.opacity(0.15))
            }
        }
        .buttonStyle(.plain)
      }
      .padding(.bottom, 4)

      // Numpad grid
      VStack(spacing: 8) {
        HStack(spacing: 8) {
          numpadButton("1")
          numpadButton("2")
          numpadButton("3")
        }
        HStack(spacing: 8) {
          numpadButton("4")
          numpadButton("5")
          numpadButton("6")
        }
        HStack(spacing: 8) {
          numpadButton("7")
          numpadButton("8")
          numpadButton("9")
        }
        HStack(spacing: 8) {
          decimalButton
          numpadButton("0")
          backspaceButton
        }
      }
    }
    .padding(.bottom, 20)
  }

  // MARK: - Numpad Button

  private func numpadButton(_ digit: String) -> some View {
    Button {
      appendDigit(digit)
    } label: {
      Text(digit)
        .font(.system(size: 28, weight: .semibold, design: .rounded))
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity)
        .frame(height: 54)
        .background {
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.15))
        }
    }
    .buttonStyle(.plain)
  }

  private var decimalButton: some View {
    Button {
      appendDecimal()
    } label: {
      Text(".")
        .font(.system(size: 28, weight: .bold, design: .rounded))
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity)
        .frame(height: 54)
        .background {
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.15))
        }
    }
    .buttonStyle(.plain)
  }

  private var backspaceButton: some View {
    Button {
      deleteLastDigit()
    } label: {
      Image(systemName: "delete.left.fill")
        .font(.system(size: 22, weight: .medium))
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity)
        .frame(height: 54)
        .background {
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.orange.opacity(0.3))
        }
    }
    .buttonStyle(.plain)
    .simultaneousGesture(
      LongPressGesture(minimumDuration: 0.5)
        .onEnded { _ in
          clearCurrentField()
        }
    )
  }

  // MARK: - Numpad Actions

  private func appendDigit(_ digit: String) {
    withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
      switch inputMode {
      case .none:
        // If no mode selected, default to bill amount
        inputMode = .billAmount
        billAmountString = digit
      case .billAmount:
        if billAmountString.count < 10 {
          // Check decimal places limit
          if let decimalIndex = billAmountString.firstIndex(of: ".") {
            let afterDecimal = billAmountString[billAmountString.index(after: decimalIndex)...]
            if afterDecimal.count < 2 {
              billAmountString.append(digit)
            }
          } else {
            billAmountString.append(digit)
          }
        }
      case .customTip:
        if customTipString.count < 8 {
          // Check decimal places limit
          if let decimalIndex = customTipString.firstIndex(of: ".") {
            let afterDecimal = customTipString[customTipString.index(after: decimalIndex)...]
            if afterDecimal.count < 2 {
              customTipString.append(digit)
            }
          } else {
            customTipString.append(digit)
          }
        }
      }
    }
  }

  private func appendDecimal() {
    withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
      switch inputMode {
      case .none:
        inputMode = .billAmount
        billAmountString = "0."
      case .billAmount:
        if !billAmountString.contains(".") {
          if billAmountString.isEmpty {
            billAmountString = "0."
          } else {
            billAmountString.append(".")
          }
        }
      case .customTip:
        if !customTipString.contains(".") {
          if customTipString.isEmpty {
            customTipString = "0."
          } else {
            customTipString.append(".")
          }
        }
      }
    }
  }

  private func deleteLastDigit() {
    withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
      switch inputMode {
      case .none:
        break
      case .billAmount:
        if !billAmountString.isEmpty {
          billAmountString.removeLast()
        }
      case .customTip:
        if !customTipString.isEmpty {
          customTipString.removeLast()
        }
      }
    }
  }

  private func clearCurrentField() {
    withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
      switch inputMode {
      case .none:
        break
      case .billAmount:
        billAmountString = ""
      case .customTip:
        customTipString = ""
      }
    }
  }

  // MARK: - Preset Helpers

  private func isPresetSelected(_ preset: ConfigurableTipPreset) -> Bool {
    // If using custom tip, no preset is selected
    if useCustomTip { return false }
    guard preset.type == .percentage else { return false }
    return Int(preset.value) == Int(tipPercentage)
  }

  private func selectPreset(_ preset: ConfigurableTipPreset) {
    // Exit edit mode when selecting a preset
    if inputMode == .customTip {
      inputMode = .none
    }

    switch preset.type {
    case .percentage:
      useCustomTip = false
      tipPercentage = min(preset.value, 30)  // Clamp to slider max
    case .fixed:
      // For fixed presets, switch to custom tip mode
      useCustomTip = true
      customTipString = preset.value.formattedAsIntOrDecimal
    }
  }

  // MARK: - Cursor Blink Timer

  private func startCursorBlink() {
    Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
      withAnimation(.easeInOut(duration: 0.1)) {
        cursorOpacity = cursorOpacity == 1.0 ? 0.0 : 1.0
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
