//
//  TipOverlayView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-02-06.
//

import SwiftUI

/// Displays the captured receipt image with tip calculator controls below.
/// Uses a simple fixed layout: receipt image at top, calculator controls at bottom.
/// This mirrors ContentView's calculator UI but with the receipt context visible.
struct TipOverlayView: View {
  @Environment(\.colorScheme) private var colorScheme

  /// The captured receipt image to display
  let capturedImage: UIImage?

  /// The detected/entered bill amount
  let billAmount: String

  /// The current color theme
  let theme: ColorTheme

  /// Tip presets for quick selection (all 5 from user config)
  let tipPresets: [ConfigurableTipPreset]

  /// Callback to return to the camera scanner
  let onRedoScan: () -> Void

  /// Callback to dismiss to the calculator view
  let onDismiss: () -> Void

  // MARK: - Tip Calculator State (mirrors ContentView)

  /// The bill amount as editable string
  @State private var billAmountString: String = ""

  /// Current tip percentage (0-100 range like ContentView)
  @State private var tipPercentage: Double = 18

  /// Custom tip amount string (for fixed dollar tip entry)
  @State private var customTipAmount: String = ""

  /// Whether using custom tip amount vs percentage
  @State private var useCustomTipAmount: Bool = false

  /// Which field is being edited
  @State private var editingField: EditingField = .bill

  /// Number of people for split
  @State private var numberOfPeople: Int = 1

  /// Slider dragging state (to avoid animation flashing)
  @State private var isSliderDragging: Bool = false

  /// Cursor blink state
  @State private var cursorVisible: Bool = true

  /// Whether numpad is visible
  @State private var showNumpad: Bool = false

  // MARK: - Computed Properties

  private var billValue: Double {
    Double(billAmountString) ?? 0
  }

  private var displayBillAmount: String {
    billAmountString.isEmpty ? "0" : billAmountString
  }

  private var tipAmount: Double {
    if useCustomTipAmount {
      return Double(customTipAmount.filter { $0.isNumber || $0 == "." }) ?? 0
    }
    return billValue * (tipPercentage / 100.0)
  }

  private var totalAmount: Double {
    billValue + tipAmount
  }

  private var perPersonAmount: Double {
    guard numberOfPeople > 1 else { return totalAmount }
    return totalAmount / Double(numberOfPeople)
  }

  private var displayCustomTipAmount: String {
    customTipAmount.isEmpty ? "0" : customTipAmount
  }

  private var currentString: String {
    switch editingField {
    case .bill: return billAmountString
    case .tip: return customTipAmount
    }
  }

  private var hasDecimal: Bool {
    currentString.contains(".")
  }

  // MARK: - Body

  var body: some View {
    GeometryReader { geometry in
      ZStack {
        // Dark background
        Color.black
          .ignoresSafeArea()

        VStack(spacing: 0) {
          // Top section: Receipt image (shrinks when numpad visible)
          if !showNumpad {
            receiptImageView
              .frame(height: geometry.size.height * 0.35)
              .transition(.opacity.combined(with: .scale(scale: 0.95)))
          }

          // Calculator controls (scrollable)
          ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
              // Calculation display
              calculationDisplayCard

              // Tip controls
              tipControlCard

              // Numpad (visible when editing)
              if showNumpad {
                numpadView
                  .transition(.move(edge: .bottom).combined(with: .opacity))
              }

              // Action buttons
              actionButtonsView
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 20)
          }
        }
      }
      .onAppear {
        billAmountString = billAmount
        startCursorBlink()
      }
      .animation(.easeInOut(duration: 0.25), value: showNumpad)
    }
  }

  // MARK: - Receipt Image View

  private var receiptImageView: some View {
    Group {
      if let image = capturedImage {
        Image(uiImage: image)
          .resizable()
          .aspectRatio(contentMode: .fit)
          .cornerRadius(16)
          .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
          .padding(.horizontal, 20)
          .padding(.top, 16)
      } else {
        // Fallback when no image
        RoundedRectangle(cornerRadius: 16)
          .fill(Color.gray.opacity(0.2))
          .overlay {
            VStack(spacing: 12) {
              Image(systemName: "doc.text.viewfinder")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
              Text("Receipt")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
            }
          }
          .padding(.horizontal, 20)
          .padding(.top, 16)
      }
    }
  }

  // MARK: - Calculation Display Card (matches ContentView)

  private var calculationDisplayCard: some View {
    VStack(spacing: 0) {
      // Bill row
      HStack {
        Text("Bill")
          .font(.system(size: 14, weight: .medium, design: .rounded))
          .foregroundStyle(editingField == .bill ? .secondary : Color.white.opacity(0.5))
        Spacer()
        HStack(spacing: 2) {
          Text("$\(displayBillAmount)")
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .foregroundStyle(editingField == .bill ? .white : Color.white.opacity(0.7))
            .contentTransition(.numericText())
          if editingField == .bill && showNumpad {
            blinkingCursor
          }
        }
      }
      .padding(.vertical, 8)
      .padding(.horizontal, 12)
      .background {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .fill(editingField == .bill && showNumpad ? theme.accentColor.opacity(0.2) : Color.clear)
      }
      .contentShape(Rectangle())
      .onTapGesture {
        withAnimation(.easeInOut(duration: 0.2)) {
          editingField = .bill
          showNumpad = true
        }
      }

      // Tip row
      HStack {
        Text("Tip")
          .font(.system(size: 14, weight: .medium, design: .rounded))
          .foregroundStyle(editingField == .tip && useCustomTipAmount ? .secondary : Color.white.opacity(0.5))
        Spacer()
        HStack(spacing: 4) {
          Text("+")
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.4))
          if useCustomTipAmount {
            Text("$\(displayCustomTipAmount)")
              .font(.system(size: 24, weight: .bold, design: .rounded))
              .foregroundStyle(editingField == .tip ? theme.accentColor : theme.accentColor.opacity(0.7))
              .contentTransition(.numericText())
          } else {
            Text(tipAmount.asCurrencyCompact)
              .font(.system(size: 24, weight: .bold, design: .rounded))
              .foregroundStyle(theme.accentColor.opacity(0.9))
              .contentTransition(.numericText())
              .animation(isSliderDragging ? nil : .default, value: tipAmount)
          }
          if editingField == .tip && useCustomTipAmount && showNumpad {
            blinkingCursor
          }
        }
      }
      .padding(.vertical, 6)
      .padding(.horizontal, 12)
      .background {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .fill(editingField == .tip && useCustomTipAmount && showNumpad ? theme.accentColor.opacity(0.2) : Color.clear)
      }
      .contentShape(Rectangle())
      .onTapGesture {
        withAnimation(.easeInOut(duration: 0.2)) {
          if !useCustomTipAmount {
            let currentTip = tipAmount
            customTipAmount = currentTip > 0 ? currentTip.formattedAsIntOrDecimal : ""
            useCustomTipAmount = true
          }
          editingField = .tip
          showNumpad = true
        }
      }

      // Divider
      Rectangle()
        .fill(Color.white.opacity(0.2))
        .frame(height: 1)
        .padding(.vertical, 8)

      // Total row
      HStack {
        Text("Total")
          .font(.system(size: 16, weight: .semibold, design: .rounded))
          .foregroundStyle(.secondary)
        Spacer()
        Text(totalAmount.asCurrencyCompact)
          .font(.system(size: 32, weight: .heavy, design: .rounded))
          .foregroundStyle(.white)
          .contentTransition(.numericText())
          .animation(isSliderDragging ? nil : .default, value: totalAmount)
      }
      .padding(.vertical, 4)

      // Per person row (when splitting)
      if numberOfPeople > 1 {
        Rectangle()
          .fill(Color.white.opacity(0.1))
          .frame(height: 1)
          .padding(.vertical, 4)

        HStack {
          Text("Per Person")
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
          Spacer()
          Text(perPersonAmount.asCurrencyCompact)
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .foregroundStyle(theme.accentColor)
            .contentTransition(.numericText())
        }
      }

      // Split controls
      splitControls
        .padding(.top, 8)
    }
    .padding(16)
    .background {
      RoundedRectangle(cornerRadius: 20, style: .continuous)
        .fill(.ultraThinMaterial)
        .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
    }
  }

  // MARK: - Split Controls (matches ContentView)

  private var splitControls: some View {
    HStack(spacing: 10) {
      Button {
        if numberOfPeople > 1 {
          withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            numberOfPeople -= 1
          }
        }
      } label: {
        Image(systemName: "minus")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(numberOfPeople > 1 ? theme.accentColor : .secondary)
          .frame(width: 32, height: 32)
          .background {
            Circle()
              .fill(Color.white.opacity(0.15))
          }
      }
      .buttonStyle(.plain)
      .disabled(numberOfPeople <= 1)

      HStack(spacing: 4) {
        Image(systemName: "person.fill")
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
        Text("\(numberOfPeople)")
          .font(.system(size: 15, weight: .semibold, design: .rounded))
          .foregroundStyle(.white)
          .contentTransition(.numericText())
      }
      .frame(minWidth: 44)

      Button {
        if numberOfPeople < 99 {
          withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            numberOfPeople += 1
          }
        }
      } label: {
        Image(systemName: "plus")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(numberOfPeople < 99 ? theme.accentColor : .secondary)
          .frame(width: 32, height: 32)
          .background {
            Circle()
              .fill(Color.white.opacity(0.15))
          }
      }
      .buttonStyle(.plain)
      .disabled(numberOfPeople >= 99)

      Spacer()
    }
  }

  // MARK: - Tip Control Card (matches ContentView)

  private var tipControlCard: some View {
    VStack(spacing: 12) {
      // Toggle between percentage and custom amount
      Picker("", selection: $useCustomTipAmount) {
        Text("Percentage").tag(false)
        Text("Custom $").tag(true)
      }
      .pickerStyle(.segmented)
      .onChange(of: useCustomTipAmount) { _, isCustom in
        withAnimation(.easeInOut(duration: 0.2)) {
          if isCustom {
            editingField = .tip
          } else {
            editingField = .bill
          }
        }
      }

      if useCustomTipAmount {
        // Custom tip hint
        Text("Enter a fixed tip above.")
          .font(.system(size: 14, weight: .medium, design: .rounded))
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, minHeight: 31)
      } else {
        // Percentage slider (0-100% like ContentView)
        HStack(spacing: 0) {
          Slider(value: $tipPercentage, in: 0...100, step: 1) { editing in
            isSliderDragging = editing
          }
          .tint(theme.accentColor)

          if tipPercentage >= 100 {
            Text("🤑")
              .font(.system(size: 24))
              .frame(width: 30, alignment: .trailing)
          } else if tipPercentage <= 0 {
            Text("😔")
              .font(.system(size: 24))
              .frame(width: 30, alignment: .trailing)
          } else {
            Text("\(Int(tipPercentage))%")
              .font(.system(size: 22, weight: .bold, design: .rounded))
              .foregroundStyle(theme.accentColor)
              .frame(width: 60, alignment: .trailing)
              .contentTransition(.numericText())
          }
        }
      }

      // Quick presets (all 5 like ContentView)
      HStack(spacing: 6) {
        ForEach(tipPresets) { preset in
          let isSelected = isPresetSelected(preset)
          Button {
            isSliderDragging = false
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
              selectPreset(preset)
            }
          } label: {
            Text(preset.label)
              .font(.system(size: 13, weight: .semibold, design: .rounded))
              .foregroundStyle(isSelected ? .white : .secondary)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 12)
              .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                  .fill(isSelected ? theme.accentColor : Color.white.opacity(0.15))
              }
          }
          .buttonStyle(.plain)
        }
      }
    }
    .padding(12)
    .background {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .fill(.ultraThinMaterial)
        .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
    }
  }

  // MARK: - Numpad View (matches ContentView)

  private var numpadView: some View {
    VStack(spacing: 8) {
      // Done button
      HStack {
        Spacer()
        Button {
          withAnimation(.easeInOut(duration: 0.2)) {
            showNumpad = false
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
      VStack(spacing: 6) {
        HStack(spacing: 6) {
          numpadButton("1")
          numpadButton("2")
          numpadButton("3")
        }
        HStack(spacing: 6) {
          numpadButton("4")
          numpadButton("5")
          numpadButton("6")
        }
        HStack(spacing: 6) {
          numpadButton("7")
          numpadButton("8")
          numpadButton("9")
        }
        HStack(spacing: 6) {
          decimalOrClearButton
          numpadButton("0")
          backspaceButton
        }
      }
    }
    .padding(12)
    .background {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .fill(.ultraThinMaterial)
        .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
    }
  }

  private func numpadButton(_ digit: String) -> some View {
    Button {
      isSliderDragging = false
      appendDigit(digit)
    } label: {
      Text(digit)
        .font(.system(size: 24, weight: .semibold, design: .rounded))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .background {
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color.white.opacity(0.15))
        }
    }
    .buttonStyle(.plain)
  }

  private var decimalOrClearButton: some View {
    Button {
      if hasDecimal {
        clearCurrentField()
      } else {
        appendDecimal()
      }
    } label: {
      Group {
        if hasDecimal {
          Text("C")
            .font(.system(size: 24, weight: .semibold, design: .rounded))
        } else {
          Text(".")
            .font(.system(size: 28, weight: .bold, design: .rounded))
        }
      }
      .foregroundStyle(hasDecimal ? .orange : .white)
      .frame(maxWidth: .infinity)
      .frame(height: 52)
      .background {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .fill(hasDecimal ? Color.orange.opacity(0.2) : Color.white.opacity(0.15))
      }
    }
    .buttonStyle(.plain)
  }

  private var backspaceButton: some View {
    Button {
      deleteLastDigit()
    } label: {
      Image(systemName: "delete.left.fill")
        .font(.system(size: 20, weight: .medium))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .background {
          RoundedRectangle(cornerRadius: 10, style: .continuous)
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

  // MARK: - Action Buttons

  private var actionButtonsView: some View {
    Button {
      onRedoScan()
    } label: {
      HStack(spacing: 6) {
        Image(systemName: "arrow.counterclockwise")
          .font(.system(size: 14, weight: .medium))
        Text("Redo Scan")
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
  }

  // MARK: - Blinking Cursor

  private var blinkingCursor: some View {
    Rectangle()
      .fill(theme.accentColor)
      .frame(width: 2, height: 24)
      .opacity(cursorVisible ? 1 : 0)
  }

  private func startCursorBlink() {
    Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
<<<<<<< HEAD
      withAnimation(.easeInOut(duration: 0.1)) {
        cursorVisible.toggle()
=======
      Task { @MainActor in
        withAnimation(.easeInOut(duration: 0.1)) {
          cursorVisible.toggle()
        }
>>>>>>> f12caa0 (feat: complete camera-first tip calculator with widget support)
      }
    }
  }

  // MARK: - Numpad Actions

  private func appendDigit(_ digit: String) {
    var targetString = currentString

    // Limit length
    if targetString.count >= 10 { return }

    // Check decimal places
    if let decimalIndex = targetString.firstIndex(of: ".") {
      let afterDecimal = targetString[targetString.index(after: decimalIndex)...]
      if afterDecimal.count >= 2 { return }
    }

    targetString.append(digit)
    updateCurrentString(targetString)
  }

  private func appendDecimal() {
    var targetString = currentString

    if targetString.contains(".") { return }
    if targetString.isEmpty {
      targetString = "0"
    }
    targetString.append(".")
    updateCurrentString(targetString)
  }

  private func deleteLastDigit() {
    var targetString = currentString
    if !targetString.isEmpty {
      targetString.removeLast()
      updateCurrentString(targetString)
    }
  }

  private func updateCurrentString(_ value: String) {
    withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
      switch editingField {
      case .bill:
        billAmountString = value
      case .tip:
        customTipAmount = value
      }
    }
  }

  private func clearCurrentField() {
    updateCurrentString("")
  }

  // MARK: - Preset Helpers

  private func isPresetSelected(_ preset: ConfigurableTipPreset) -> Bool {
    if useCustomTipAmount { return false }
    return preset.type == .percentage && Int(preset.value) == Int(tipPercentage)
  }

  private func selectPreset(_ preset: ConfigurableTipPreset) {
    switch preset.type {
    case .percentage:
      tipPercentage = preset.value
      useCustomTipAmount = false
    case .fixed:
      customTipAmount = preset.value.formattedAsIntOrDecimal
      useCustomTipAmount = true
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
