//
//  TipCalculatorWidget.swift
//  TipWidgetExtension
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Shared Constants
let widgetAppGroupIdentifier = "group.com.tipwidget.shared"

struct WidgetTipPreset: Identifiable, Hashable {
  let id = UUID()
  let percentage: Int
  let label: String

  var decimal: Double {
    Double(percentage) / 100.0
  }
}

let widgetTipPresets: [WidgetTipPreset] = [
  WidgetTipPreset(percentage: 15, label: "15%"),
  WidgetTipPreset(percentage: 18, label: "18%"),
  WidgetTipPreset(percentage: 20, label: "20%"),
]

// MARK: - Widget Data Manager
class WidgetDataManager {
  static let shared = WidgetDataManager()

  private let defaults: UserDefaults?

  private init() {
    defaults = UserDefaults(suiteName: widgetAppGroupIdentifier)
  }

  // Store bill as string for digit-by-digit entry
  var billAmountString: String {
    get { defaults?.string(forKey: "billAmountString") ?? "" }
    set {
      defaults?.set(newValue, forKey: "billAmountString")
      // Also update the numeric value for the main app
      defaults?.set(Double(newValue) ?? 0, forKey: "billAmount")
      WidgetCenter.shared.reloadAllTimelines()
    }
  }

  var billAmount: Double {
    get { Double(billAmountString) ?? 0 }
    set {
      billAmountString = newValue > 0 ? String(format: "%.2f", newValue) : ""
    }
  }

  var selectedTipPercentage: Int {
    get {
      let value = defaults?.integer(forKey: "selectedTipPercentage") ?? 0
      return value == 0 ? 18 : value
    }
    set {
      defaults?.set(newValue, forKey: "selectedTipPercentage")
      WidgetCenter.shared.reloadAllTimelines()
    }
  }
}

// MARK: - Currency Extension
extension Double {
  var widgetCurrency: String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.locale = Locale.current
    return formatter.string(from: NSNumber(value: self)) ?? "$0.00"
  }

  /// Returns currency string without decimals for whole numbers (e.g., "$15" instead of "$15.00")
  var widgetCurrencyCompact: String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.locale = Locale.current

    // Check if the value is a whole number (no cents)
    if self.truncatingRemainder(dividingBy: 1) == 0 {
      formatter.minimumFractionDigits = 0
      formatter.maximumFractionDigits = 0
    }

    return formatter.string(from: NSNumber(value: self)) ?? "$0"
  }
}

// MARK: - Timeline Provider
struct TipWidgetProvider: TimelineProvider {
  func placeholder(in context: Context) -> TipWidgetEntry {
    TipWidgetEntry(date: Date(), billAmountString: "50.00", tipPercentage: 18)
  }

  func getSnapshot(in context: Context, completion: @escaping (TipWidgetEntry) -> Void) {
    let entry = TipWidgetEntry(
      date: Date(),
      billAmountString: WidgetDataManager.shared.billAmountString,
      tipPercentage: WidgetDataManager.shared.selectedTipPercentage
    )
    completion(entry)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<TipWidgetEntry>) -> Void) {
    let entry = TipWidgetEntry(
      date: Date(),
      billAmountString: WidgetDataManager.shared.billAmountString,
      tipPercentage: WidgetDataManager.shared.selectedTipPercentage
    )
    let timeline = Timeline(entries: [entry], policy: .never)
    completion(timeline)
  }
}

// MARK: - Widget Entry
struct TipWidgetEntry: TimelineEntry {
  let date: Date
  let billAmountString: String
  let tipPercentage: Int

  var billAmount: Double {
    Double(billAmountString) ?? 0
  }

  var displayAmount: String {
    if billAmountString.isEmpty {
      return "0"
    }
    return billAmountString
  }

  var tipAmount: Double {
    billAmount * (Double(tipPercentage) / 100.0)
  }

  var totalAmount: Double {
    billAmount + tipAmount
  }
}

// MARK: - Numpad AppIntents

struct AppendDigitIntent: AppIntent {
  static var title: LocalizedStringResource = "Append Digit"
  static var description = IntentDescription("Append a digit to the bill amount")

  @Parameter(title: "Digit")
  var digit: String

  init() {
    self.digit = "0"
  }

  init(digit: String) {
    self.digit = digit
  }

  func perform() async throws -> some IntentResult {
    var current = WidgetDataManager.shared.billAmountString

    // Limit to reasonable length (max 7 digits before decimal + 2 after = 10 chars)
    if current.count >= 10 {
      return .result()
    }

    // Check decimal places - only allow 2 digits after decimal
    if let decimalIndex = current.firstIndex(of: ".") {
      let afterDecimal = current[current.index(after: decimalIndex)...]
      if afterDecimal.count >= 2 {
        return .result()
      }
    }

    current.append(digit)
    WidgetDataManager.shared.billAmountString = current
    return .result()
  }
}

struct AppendDecimalIntent: AppIntent {
  static var title: LocalizedStringResource = "Append Decimal"
  static var description = IntentDescription("Append a decimal point to the bill amount")

  func perform() async throws -> some IntentResult {
    var current = WidgetDataManager.shared.billAmountString

    // Don't allow multiple decimals
    if current.contains(".") {
      return .result()
    }

    // If empty, start with "0."
    if current.isEmpty {
      current = "0"
    }

    current.append(".")
    WidgetDataManager.shared.billAmountString = current
    return .result()
  }
}

struct DeleteDigitIntent: AppIntent {
  static var title: LocalizedStringResource = "Delete Digit"
  static var description = IntentDescription("Delete the last digit from the bill amount")

  func perform() async throws -> some IntentResult {
    var current = WidgetDataManager.shared.billAmountString

    if !current.isEmpty {
      current.removeLast()
    }

    WidgetDataManager.shared.billAmountString = current
    return .result()
  }
}

struct ClearBillIntent: AppIntent {
  static var title: LocalizedStringResource = "Clear Bill"
  static var description = IntentDescription("Clear the current bill amount")

  func perform() async throws -> some IntentResult {
    WidgetDataManager.shared.billAmountString = ""
    return .result()
  }
}

struct SelectTipPercentageIntent: AppIntent {
  static var title: LocalizedStringResource = "Select Tip Percentage"
  static var description = IntentDescription("Select the tip percentage")

  @Parameter(title: "Percentage")
  var percentage: Int

  init() {
    self.percentage = 18
  }

  init(percentage: Int) {
    self.percentage = percentage
  }

  func perform() async throws -> some IntentResult {
    WidgetDataManager.shared.selectedTipPercentage = percentage
    return .result()
  }
}

// MARK: - Interactive Widget
struct TipCalculatorInteractiveWidget: Widget {
  let kind: String = "TipCalculatorInteractiveWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: TipWidgetProvider()) { entry in
      InteractiveTipWidgetView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Tip Calculator")
    .description("Calculate tips directly from your home screen with a full numpad.")
    .supportedFamilies([.systemLarge])
  }
}

// MARK: - Interactive Widget View
struct InteractiveTipWidgetView: View {
  var entry: TipWidgetEntry

  var body: some View {
    VStack(spacing: 6) {
      // Bill + Tip = Total Display
      calculationDisplayView

      // Tip Selection
      tipSelectionView

      // Numpad - expands to fill remaining space
      numpadView
        .frame(maxHeight: .infinity)
    }
  }

  // MARK: - Calculation Display: Bill + Tip = Total
  private var calculationDisplayView: some View {
    HStack(spacing: 12) {
      // Left stack: Bill and Tip vertically (right-aligned)
      VStack(alignment: .trailing, spacing: 4) {
        // Bill row
        HStack(spacing: 6) {
          Text("$\(entry.displayAmount)")
            .font(.system(size: 24, weight: .bold, design: .rounded))
          Text("Bill")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
        }

        // Tip row with + prefix
        HStack(spacing: 6) {
          Text("+")
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .foregroundStyle(.secondary)
          Text(entry.tipAmount.widgetCurrencyCompact)
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .foregroundStyle(.green)
          Text("Tip")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
        }
      }
      .minimumScaleFactor(0.5)
      .lineLimit(1)
      .frame(maxWidth: .infinity, alignment: .trailing)

      // Equals sign
      Text("=")
        .font(.system(size: 28, weight: .bold, design: .rounded))
        .foregroundStyle(.secondary)

      // Right side: Big Total
      VStack(spacing: 2) {
        Text("Total")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(.secondary)
        Text(entry.totalAmount.widgetCurrencyCompact)
          .font(.system(size: 36, weight: .heavy, design: .rounded))
          .minimumScaleFactor(0.5)
          .lineLimit(1)
      }
      .frame(maxWidth: .infinity, alignment: .center)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 12)
    .background(Color.primary.opacity(0.05))
    .clipShape(RoundedRectangle(cornerRadius: 12))
  }

  // MARK: - Tip Selection
  private var tipSelectionView: some View {
    HStack(spacing: 4) {
      ForEach(widgetTipPresets) { preset in
        let isSelected = entry.tipPercentage == preset.percentage
        Button(intent: SelectTipPercentageIntent(percentage: preset.percentage)) {
          VStack(spacing: 1) {
            Text(preset.label)
              .font(.caption)
              .fontWeight(.bold)
              .foregroundStyle(isSelected ? Color.blue : .primary)
            Text((entry.billAmount * preset.decimal).widgetCurrencyCompact)
              .font(.caption2)
              .foregroundStyle(isSelected ? Color.blue.opacity(0.8) : .secondary)
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 6)
          .background(
            RoundedRectangle(cornerRadius: 8)
              .fill(Color.primary.opacity(0.1))
              .overlay(
                RoundedRectangle(cornerRadius: 8)
                  .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
              )
          )
        }
        .buttonStyle(.plain)
      }
    }
  }

  // MARK: - Numpad
  private var numpadView: some View {
    VStack(spacing: 4) {
      // Row 1: 1, 2, 3
      HStack(spacing: 4) {
        numpadButton(digit: "1")
        numpadButton(digit: "2")
        numpadButton(digit: "3")
      }
      .frame(maxHeight: .infinity)
      // Row 2: 4, 5, 6
      HStack(spacing: 4) {
        numpadButton(digit: "4")
        numpadButton(digit: "5")
        numpadButton(digit: "6")
      }
      .frame(maxHeight: .infinity)
      // Row 3: 7, 8, 9
      HStack(spacing: 4) {
        numpadButton(digit: "7")
        numpadButton(digit: "8")
        numpadButton(digit: "9")
      }
      .frame(maxHeight: .infinity)
      // Row 4: ./C (context-aware), 0, backspace
      HStack(spacing: 4) {
        decimalOrClearButton
        numpadButton(digit: "0")
        backspaceButton
      }
      .frame(maxHeight: .infinity)
    }
  }

  private func numpadButton(digit: String) -> some View {
    Button(intent: AppendDigitIntent(digit: digit)) {
      Text(digit)
        .font(.title2)
        .fontWeight(.semibold)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.primary.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    .buttonStyle(.plain)
  }

  // Context-aware button: shows decimal if not yet used, clear if decimal exists
  @ViewBuilder
  private var decimalOrClearButton: some View {
    let hasDecimal = entry.billAmountString.contains(".")

    if hasDecimal {
      // Show Clear button
      Button(intent: ClearBillIntent()) {
        Text("C")
          .font(.title2)
          .fontWeight(.semibold)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(Color.red.opacity(0.2))
          .clipShape(RoundedRectangle(cornerRadius: 8))
      }
      .buttonStyle(.plain)
    } else {
      // Show Decimal button
      Button(intent: AppendDecimalIntent()) {
        Text(".")
          .font(.title)
          .fontWeight(.bold)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(Color.primary.opacity(0.1))
          .clipShape(RoundedRectangle(cornerRadius: 8))
      }
      .buttonStyle(.plain)
    }
  }

  private var backspaceButton: some View {
    Button(intent: DeleteDigitIntent()) {
      Image(systemName: "delete.left.fill")
        .font(.title3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.orange.opacity(0.2))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    .buttonStyle(.plain)
  }
}

// MARK: - Preview
#Preview("Large Interactive", as: .systemLarge) {
  TipCalculatorInteractiveWidget()
} timeline: {
  TipWidgetEntry(date: Date(), billAmountString: "85.50", tipPercentage: 18)
  TipWidgetEntry(date: Date(), billAmountString: "", tipPercentage: 18)
}
