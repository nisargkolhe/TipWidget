//
//  ContentView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import SwiftUI
import WidgetKit

enum EditingField {
  case bill
  case tip
}

struct ContentView: View {
  @State private var billAmountString: String = ""
  @State private var tipPercentage: Double = 18
  @State private var customTipAmount: String = ""
  @State private var useCustomTipAmount: Bool = false
  @State private var editingField: EditingField = .bill
  @State private var cursorVisible: Bool = true
  @Namespace private var cursorAnimation

  private var billAmount: Double {
    Double(billAmountString) ?? 0
  }

  private var displayBillAmount: String {
    billAmountString.isEmpty ? "0" : billAmountString
  }

  private var tipAmount: Double {
    if useCustomTipAmount {
      return Double(customTipAmount.filter { $0.isNumber || $0 == "." }) ?? 0
    }
    return billAmount * (tipPercentage / 100.0)
  }

  private var totalAmount: Double {
    billAmount + tipAmount
  }

  private var displayCustomTipAmount: String {
    customTipAmount.isEmpty ? "0" : customTipAmount
  }

  // MARK: - Blinking Cursor
  private var blinkingCursor: some View {
    Rectangle()
      .fill(Color.green)
      .frame(width: 2, height: 28)
      .opacity(cursorVisible ? 1 : 0)
  }

  private func startCursorBlink() {
    Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
      withAnimation(.easeInOut(duration: 0.1)) {
        cursorVisible.toggle()
      }
    }
  }

  var body: some View {
    ZStack {
      // Background gradient
      LinearGradient(
        colors: [
          Color(red: 0.08, green: 0.08, blue: 0.14),
          Color(red: 0.04, green: 0.04, blue: 0.10),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
      .ignoresSafeArea()

      // Decorative blur circles
      Circle()
        .fill(Color.green.opacity(0.15))
        .frame(width: 300, height: 300)
        .blur(radius: 100)
        .offset(x: -100, y: -300)

      Circle()
        .fill(Color.blue.opacity(0.1))
        .frame(width: 250, height: 250)
        .blur(radius: 80)
        .offset(x: 150, y: 200)

      VStack(spacing: 16) {
        // Header
        //        Text("Tip Calculator")
        //          .font(.system(size: 28, weight: .bold, design: .rounded))
        //          .foregroundStyle(.white)
        //          .padding(.top, 8)

        // MARK: - Calculation Display (Widget Style)
        calculationDisplayCard

        // MARK: - Tip Control
        tipControlCard

        // MARK: - Numpad
        numpadView
          .padding(.top, 8)

        Spacer(minLength: 0)
      }
      .padding(.horizontal, 16)
      .padding(.bottom, 16)
    }
    .onChange(of: billAmount) { _, _ in saveToSharedData() }
    .onChange(of: tipPercentage) { _, _ in saveToSharedData() }
    .onChange(of: useCustomTipAmount) { _, isCustom in
      withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
        if isCustom {
          editingField = .tip
        } else {
          editingField = .bill
        }
      }
    }
  }

  // MARK: - Calculation Display (Vertical Receipt Style)
  private var calculationDisplayCard: some View {
    VStack(spacing: 0) {
      // Bill row
      HStack {
        Spacer()
        Text("$\(displayBillAmount)")
          .font(.system(size: 32, weight: .bold, design: .monospaced))
          .foregroundStyle(editingField == .bill ? .white : .white.opacity(0.6))
        if editingField == .bill {
          blinkingCursor
            .matchedGeometryEffect(id: "cursor", in: cursorAnimation)
        }
        Text("Bill")
          .font(.system(size: 14, weight: .medium))
          .foregroundStyle(editingField == .bill ? .white.opacity(0.7) : .white.opacity(0.4))
          .frame(width: 50, alignment: .leading)
          .padding(.leading, editingField == .bill ? 8 : 12)
      }
      .padding(.vertical, 8)
      .contentShape(Rectangle())
      .onTapGesture {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
          editingField = .bill
        }
      }

      // Tip row (only tappable/editable when in custom tip mode)
      HStack {
        Spacer()
        Text("+")
          .font(.system(size: 32, weight: .bold, design: .monospaced))
          .foregroundStyle(.white.opacity(0.4))
        if useCustomTipAmount {
          Text("$\(displayCustomTipAmount)")
            .font(.system(size: 32, weight: .bold, design: .monospaced))
            .foregroundStyle(editingField == .tip ? .green : .green.opacity(0.6))
        } else {
          Text(tipAmount.asCurrencyCompact)
            .font(.system(size: 32, weight: .bold, design: .monospaced))
            .foregroundStyle(.green.opacity(0.8))
        }
        if editingField == .tip && useCustomTipAmount {
          blinkingCursor
            .matchedGeometryEffect(id: "cursor", in: cursorAnimation)
        }
        Text("Tip")
          .font(.system(size: 14, weight: .medium))
          .foregroundStyle(
            editingField == .tip && useCustomTipAmount ? .white.opacity(0.7) : .white.opacity(0.4)
          )
          .frame(width: 50, alignment: .leading)
          .padding(.leading, (editingField == .tip && useCustomTipAmount) ? 8 : 12)
      }
      .padding(.vertical, 8)
      .contentShape(Rectangle())
      .onTapGesture {
        if useCustomTipAmount {
          withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            editingField = .tip
          }
        }
      }

      // Divider line
      Rectangle()
        .fill(.white.opacity(0.2))
        .frame(height: 2)
        .padding(.vertical, 12)

      // Total row
      HStack {
        Spacer()
        Text(totalAmount.asCurrencyCompact)
          .font(.system(size: 44, weight: .heavy, design: .monospaced))
          .foregroundStyle(.white)
          .minimumScaleFactor(0.6)
          .lineLimit(1)
        Text("Total")
          .font(.system(size: 14, weight: .semibold))
          .foregroundStyle(.white.opacity(0.6))
          .frame(width: 50, alignment: .leading)
          .padding(.leading, 12)
      }
      .padding(.vertical, 8)
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 16)
    .background {
      RoundedRectangle(cornerRadius: 20, style: .continuous)
        .fill(Color.white.opacity(0.06))
        .overlay {
          RoundedRectangle(cornerRadius: 20, style: .continuous)
            .stroke(.white.opacity(0.1), lineWidth: 1)
        }
    }
    .onAppear {
      startCursorBlink()
    }
  }

  // MARK: - Tip Control Card
  private var tipControlCard: some View {
    VStack(spacing: 14) {
      // Toggle between percentage and custom amount
      Picker("", selection: $useCustomTipAmount) {
        Text("Percentage").tag(false)
        Text("Custom $").tag(true)
      }
      .pickerStyle(.segmented)

      if useCustomTipAmount {
        // Custom tip hint
        Text("Tap the tip amount above to edit")
          .font(.system(size: 14, weight: .medium, design: .rounded))
          .foregroundStyle(.white.opacity(0.5))
          .frame(maxWidth: .infinity)
          .padding(.vertical, 16)
      } else {
        // Percentage display and slider
        HStack(spacing: 0) {
          // Slider
          Slider(value: $tipPercentage, in: 0...30, step: 1)
            .tint(.green)

          // Percentage display
          Text("\(Int(tipPercentage))%")
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .foregroundStyle(.green)
            .frame(width: 70, alignment: .trailing)
            .contentTransition(.numericText())
        }

        // Quick presets
        HStack(spacing: 8) {
          ForEach([10, 15, 18, 20, 25], id: \.self) { percent in
            Button {
              withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                tipPercentage = Double(percent)
              }
            } label: {
              Text("\(percent)%")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Int(tipPercentage) == percent ? .white : .white.opacity(0.7))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background {
                  RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Int(tipPercentage) == percent ? Color.green : Color.white.opacity(0.1))
                }
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
    .padding(16)
    .background {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .fill(Color.white.opacity(0.06))
        .overlay {
          RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(.white.opacity(0.1), lineWidth: 1)
        }
    }
  }

  // MARK: - Numpad
  private var numpadView: some View {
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
        decimalOrClearButton
        numpadButton("0")
        backspaceButton
      }
    }
  }

  private func numpadButton(_ digit: String) -> some View {
    Button {
      appendDigit(digit)
    } label: {
      Text(digit)
        .font(.system(size: 28, weight: .semibold, design: .rounded))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.1))
        }
    }
    .buttonStyle(.plain)
    .frame(height: 56)
  }

  private var hasDecimal: Bool {
    currentString.contains(".")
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
            .font(.system(size: 28, weight: .semibold, design: .rounded))
        } else {
          Text(".")
            .font(.system(size: 32, weight: .bold, design: .rounded))
        }
      }
      .foregroundStyle(hasDecimal ? .orange : .white)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .fill(hasDecimal ? Color.orange.opacity(0.15) : Color.white.opacity(0.1))
      }
    }
    .buttonStyle(.plain)
    .frame(height: 56)
  }

  private var backspaceButton: some View {
    Button {
      deleteLastDigit()
    } label: {
      Image(systemName: "delete.left.fill")
        .font(.system(size: 22, weight: .medium))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.orange.opacity(0.3))
        }
    }
    .buttonStyle(.plain)
    .frame(height: 56)
    .simultaneousGesture(
      LongPressGesture(minimumDuration: 0.5)
        .onEnded { _ in
          clearAll()
        }
    )
  }

  // MARK: - Numpad Actions
  private var currentString: String {
    switch editingField {
    case .bill:
      return billAmountString
    case .tip:
      return customTipAmount
    }
  }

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
    switch editingField {
    case .bill:
      billAmountString = value
    case .tip:
      customTipAmount = value
    }
  }

  private func clearCurrentField() {
    updateCurrentString("")
  }

  private func clearAll() {
    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
      billAmountString = ""
      customTipAmount = ""
      tipPercentage = 18
      useCustomTipAmount = false
      editingField = .bill
    }
  }

  // MARK: - Save to Shared Data
  private func saveToSharedData() {
    TipDataManager.shared.billAmount = billAmount
    TipDataManager.shared.selectedTipPercentage = Int(tipPercentage)
    WidgetCenter.shared.reloadAllTimelines()
  }
}

// MARK: - Compact Currency Formatter
extension Double {
  var asCurrencyCompact: String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.locale = Locale.current

    // Remove decimals for whole numbers
    if self.truncatingRemainder(dividingBy: 1) == 0 {
      formatter.minimumFractionDigits = 0
      formatter.maximumFractionDigits = 0
    }

    return formatter.string(from: NSNumber(value: self)) ?? "$0"
  }
}

#Preview {
  ContentView()
}
