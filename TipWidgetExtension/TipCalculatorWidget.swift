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

// MARK: - Color Theme (duplicated for widget target)
enum ColorTheme: String, Codable, CaseIterable, Identifiable, AppEnum {
  case defaultTheme = "default"
  case green
  case blue
  case purple
  case orange
  case pink
  case teal
  case blush
  case graphite

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Color Theme"

  static var caseDisplayRepresentations: [ColorTheme: DisplayRepresentation] = [
    .defaultTheme: "Default",
    .green: "Mint",
    .blue: "Ocean",
    .purple: "Lavender",
    .orange: "Sunset",
    .pink: "Rose",
    .teal: "Teal",
    .blush: "Blush",
    .graphite: "Graphite",
  ]

  var id: String { rawValue }

  var displayName: String {
    switch self {
    case .defaultTheme: return "Default"
    case .green: return "Mint"
    case .blue: return "Ocean"
    case .purple: return "Lavender"
    case .orange: return "Sunset"
    case .pink: return "Rose"
    case .teal: return "Teal"
    case .blush: return "Blush"
    case .graphite: return "Graphite"
    }
  }

  var accentColor: Color {
    switch self {
    case .defaultTheme: return Color.purple
    case .green: return Color.green
    case .blue: return Color.blue
    case .purple: return Color.purple
    case .orange: return Color.orange
    case .pink: return Color.pink
    case .teal: return Color.teal
    case .blush: return Color(red: 0.95, green: 0.55, blue: 0.65)
    case .graphite: return Color.gray
    }
  }

  var widgetBackgroundColor: Color {
    if self == .defaultTheme {
      return Color(UIColor.secondarySystemBackground)
    }
    return accentColor.opacity(0.15)
  }

  var widgetBackgroundGradient: LinearGradient {
    if self == .defaultTheme || self == .graphite {
      // No gradient for default theme - use plain system background
      return LinearGradient(
        colors: [Color(UIColor.systemBackground)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
    }
    return LinearGradient(
      colors: [
        accentColor.opacity(0.25),
        accentColor.opacity(0.08)
      ],
      startPoint: .topLeading,
      endPoint: .bottomTrailing
    )
  }

  var numpadButtonColor: Color {
    if self == .defaultTheme {
      return Color(UIColor.secondarySystemBackground)
    }
    return accentColor.opacity(0.12)
  }

  var numpadButtonHighlight: Color {
    if self == .defaultTheme {
      return Color(UIColor.tertiarySystemBackground)
    }
    return accentColor.opacity(0.25)
  }

  var numpadButtonBorderColor: Color {
    if self == .defaultTheme {
      return Color(UIColor.separator)
    }
    return accentColor.opacity(0.3)
  }

  var primaryTextColor: Color {
    Color.primary
  }

  var secondaryTextColor: Color {
    Color.secondary
  }

  var numpadTextColor: Color {
    if self == .defaultTheme {
      return Color.primary
    }
    return accentColor
  }
}

// MARK: - Tip Preset Type
enum TipPresetType: String, Codable, CaseIterable, AppEnum {
  case percentage = "percentage"
  case fixed = "fixed"

  static var typeDisplayRepresentation: TypeDisplayRepresentation {
    "Tip Type"
  }

  static var caseDisplayRepresentations: [TipPresetType: DisplayRepresentation] {
    [
      .percentage: "Percentage (%)",
      .fixed: "Fixed Amount ($)",
    ]
  }
}

// MARK: - Configurable Tip Preset
struct ConfigurableTipPreset: Identifiable, Hashable, Codable {
  var id: Int
  var type: TipPresetType
  var value: Double  // percentage (e.g., 18) or dollars (e.g., 5.50 for $5.50)

  var label: String {
    switch type {
    case .percentage:
      return value.isWholeNumber ? "\(Int(value))%" : String(format: "%.1f%%", value)
    case .fixed:
      return "$\(value.formattedAsIntOrDecimal)"
    }
  }

  func tipAmount(for billAmount: Double) -> Double {
    switch type {
    case .percentage:
      return billAmount * (value / 100.0)
    case .fixed:
      return value
    }
  }
}

// Default presets
let defaultTipPresets: [ConfigurableTipPreset] = [
  ConfigurableTipPreset(id: 0, type: .percentage, value: 15.0),
  ConfigurableTipPreset(id: 1, type: .percentage, value: 18.0),
  ConfigurableTipPreset(id: 2, type: .percentage, value: 20.0),
  ConfigurableTipPreset(id: 3, type: .percentage, value: 22.0),
  ConfigurableTipPreset(id: 4, type: .percentage, value: 25.0),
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

  var selectedTipType: String {
    get { defaults?.string(forKey: "selectedTipType") ?? "percentage" }
    set {
      defaults?.set(newValue, forKey: "selectedTipType")
      WidgetCenter.shared.reloadAllTimelines()
    }
  }

  var selectedTipValue: Double {
    get {
      let value = defaults?.double(forKey: "selectedTipValue")
      return value == 0 ? 18.0 : value ?? 18.0
    }
    set {
      defaults?.set(newValue, forKey: "selectedTipValue")
      WidgetCenter.shared.reloadAllTimelines()
    }
  }

  // MARK: - Preset Storage (synced with app)
  var tipPresets: [ConfigurableTipPreset] {
    get {
      guard let data = defaults?.data(forKey: "tipPresets"),
        let presets = try? JSONDecoder().decode([ConfigurableTipPreset].self, from: data)
      else {
        return defaultTipPresets
      }
      return presets
    }
    set {
      if let data = try? JSONEncoder().encode(newValue) {
        defaults?.set(data, forKey: "tipPresets")
        WidgetCenter.shared.reloadAllTimelines()
      }
    }
  }

  // MARK: - Color Theme
  var colorTheme: ColorTheme {
    get {
      guard let rawValue = defaults?.string(forKey: "colorTheme"),
        let theme = ColorTheme(rawValue: rawValue)
      else {
        return .green
      }
      return theme
    }
    set {
      defaults?.set(newValue.rawValue, forKey: "colorTheme")
      WidgetCenter.shared.reloadAllTimelines()
    }
  }

  /// Tracks the last theme set via widget configuration to detect changes
  var lastWidgetConfigTheme: ColorTheme? {
    get {
      guard let rawValue = defaults?.string(forKey: "lastWidgetConfigTheme"),
        let theme = ColorTheme(rawValue: rawValue)
      else {
        return nil
      }
      return theme
    }
    set {
      if let theme = newValue {
        defaults?.set(theme.rawValue, forKey: "lastWidgetConfigTheme")
      } else {
        defaults?.removeObject(forKey: "lastWidgetConfigTheme")
      }
    }
  }
}

// MARK: - Number Formatting Helpers
extension Double {
  var isWholeNumber: Bool { truncatingRemainder(dividingBy: 1) == 0 }

  var formattedAsIntOrDecimal: String {
    isWholeNumber ? String(Int(self)) : String(format: "%.2f", self)
  }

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

    if isWholeNumber {
      formatter.minimumFractionDigits = 0
      formatter.maximumFractionDigits = 0
    }

    return formatter.string(from: NSNumber(value: self)) ?? "$0"
  }
}

// MARK: - Widget Configuration Intent
struct TipWidgetConfigurationIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Configure Widget"
  static var description = IntentDescription("Customize the widget appearance and tip presets")

  @Parameter(title: "Theme", default: .defaultTheme)
  var theme: ColorTheme

  @Parameter(title: "Preset 1 Type", default: .percentage)
  var preset1Type: TipPresetType

  @Parameter(title: "Preset 1 Value", default: 15.0)
  var preset1Value: Double

  @Parameter(title: "Preset 2 Type", default: .percentage)
  var preset2Type: TipPresetType

  @Parameter(title: "Preset 2 Value", default: 18.0)
  var preset2Value: Double

  @Parameter(title: "Preset 3 Type", default: .percentage)
  var preset3Type: TipPresetType

  @Parameter(title: "Preset 3 Value", default: 20.0)
  var preset3Value: Double

  var presets: [ConfigurableTipPreset] {
    [
      ConfigurableTipPreset(id: 0, type: preset1Type, value: preset1Value),
      ConfigurableTipPreset(id: 1, type: preset2Type, value: preset2Value),
      ConfigurableTipPreset(id: 2, type: preset3Type, value: preset3Value),
    ]
  }
}

// MARK: - Timeline Provider
struct TipWidgetProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> TipWidgetEntry {
    TipWidgetEntry(
      date: Date(),
      billAmountString: "50.00",
      selectedTipType: "percentage",
      selectedTipValue: 18.0,
      presets: defaultTipPresets,
      colorTheme: .defaultTheme
    )
  }

  func snapshot(for configuration: TipWidgetConfigurationIntent, in context: Context) async
    -> TipWidgetEntry
  {
    // Sync widget configuration to shared storage
    syncConfigurationToStorage(configuration)

    return TipWidgetEntry(
      date: Date(),
      billAmountString: WidgetDataManager.shared.billAmountString,
      selectedTipType: WidgetDataManager.shared.selectedTipType,
      selectedTipValue: WidgetDataManager.shared.selectedTipValue,
      presets: WidgetDataManager.shared.tipPresets,
      colorTheme: WidgetDataManager.shared.colorTheme
    )
  }

  func timeline(for configuration: TipWidgetConfigurationIntent, in context: Context) async
    -> Timeline<TipWidgetEntry>
  {
    // Sync widget configuration to shared storage
    syncConfigurationToStorage(configuration)

    let entry = TipWidgetEntry(
      date: Date(),
      billAmountString: WidgetDataManager.shared.billAmountString,
      selectedTipType: WidgetDataManager.shared.selectedTipType,
      selectedTipValue: WidgetDataManager.shared.selectedTipValue,
      presets: WidgetDataManager.shared.tipPresets,
      colorTheme: WidgetDataManager.shared.colorTheme
    )
    return Timeline(entries: [entry], policy: .never)
  }

  /// Syncs widget configuration to shared storage
  private func syncConfigurationToStorage(_ configuration: TipWidgetConfigurationIntent) {
    // Sync theme only if it changed in widget settings (not from app)
    // Compare with last known widget config theme to detect user change
    let lastConfigTheme = WidgetDataManager.shared.lastWidgetConfigTheme
    if lastConfigTheme != configuration.theme {
      // User changed theme in widget settings - sync to shared storage
      WidgetDataManager.shared.colorTheme = configuration.theme
      WidgetDataManager.shared.lastWidgetConfigTheme = configuration.theme
    }

    // Sync first 3 presets from widget configuration
    var currentPresets = WidgetDataManager.shared.tipPresets
    let configPresets = configuration.presets
    for (index, configPreset) in configPresets.enumerated() {
      if index < currentPresets.count {
        currentPresets[index] = configPreset
      }
    }

    WidgetDataManager.shared.tipPresets = currentPresets
  }
}

// MARK: - Widget Entry
struct TipWidgetEntry: TimelineEntry {
  let date: Date
  let billAmountString: String
  let selectedTipType: String
  let selectedTipValue: Double
  let presets: [ConfigurableTipPreset]
  let colorTheme: ColorTheme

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
    if selectedTipType == "fixed" {
      return selectedTipValue
    }
    // Percentage calculation
    return billAmount * (selectedTipValue / 100.0)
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

struct SelectTipPresetIntent: AppIntent {
  static var title: LocalizedStringResource = "Select Tip Preset"
  static var description = IntentDescription("Select a tip preset")

  @Parameter(title: "Preset ID")
  var presetId: Int

  @Parameter(title: "Type")
  var presetType: String

  @Parameter(title: "Value")
  var value: Double

  init() {
    self.presetId = 0
    self.presetType = "percentage"
    self.value = 18.0
  }

  init(preset: ConfigurableTipPreset) {
    self.presetId = preset.id
    self.presetType = preset.type.rawValue
    self.value = preset.value
  }

  func perform() async throws -> some IntentResult {
    // Store type and value separately
    WidgetDataManager.shared.selectedTipType = presetType
    WidgetDataManager.shared.selectedTipValue = value
    return .result()
  }
}

// MARK: - Interactive Widget
struct TipCalculatorInteractiveWidget: Widget {
  let kind: String = "TipCalculatorInteractiveWidget"

  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: kind, intent: TipWidgetConfigurationIntent.self, provider: TipWidgetProvider()
    ) { entry in
      InteractiveTipWidgetView(entry: entry)
        .containerBackground(for: .widget) {
          entry.colorTheme.widgetBackgroundGradient
        }
    }
    .configurationDisplayName("Tip Calculator")
    .description("Calculate tips directly from your home screen with a full numpad.")
    .supportedFamilies([.systemLarge])
  }
}

// MARK: - Interactive Widget View
struct InteractiveTipWidgetView: View {
  var entry: TipWidgetEntry
  @Environment(\.widgetRenderingMode) var widgetRenderingMode

  /// Whether the widget is in glass mode (clear or tinted glass on iOS 26+)
  private var isGlassMode: Bool {
    if #available(iOS 26.0, *) {
      return widgetRenderingMode == .accented
    }
    return false
  }

  /// URL to pass widget state to the app when tapped
  private var widgetURL: URL? {
    var components = URLComponents()
    components.scheme = "tipwidget"
    components.host = "open"
    components.queryItems = [
      URLQueryItem(name: "bill", value: entry.billAmountString),
      URLQueryItem(name: "tipType", value: entry.selectedTipType),
      URLQueryItem(name: "tipValue", value: String(entry.selectedTipValue)),
    ]
    return components.url
  }

  var body: some View {
    VStack(spacing: 6) {
<<<<<<< HEAD
=======
      // Camera indicator - shows widget taps open camera
      HStack(spacing: 4) {
        Image(systemName: "camera.viewfinder")
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(isGlassMode ? .primary.opacity(0.5) : entry.colorTheme.accentColor.opacity(0.7))
        Text("Tap to scan")
          .font(.system(size: 11, weight: .medium, design: .rounded))
          .foregroundStyle(.secondary.opacity(0.8))
        Spacer()
      }
      .padding(.horizontal, 12)
      .accessibilityLabel("This widget supports receipt scanning with camera")

>>>>>>> f12caa0 (feat: complete camera-first tip calculator with widget support)
      // Bill + Tip = Total Display
      calculationDisplayView

      // Tip Selection
      tipSelectionView

      // Numpad - expands to fill remaining space
      numpadView
        .frame(maxHeight: .infinity)
    }
    .widgetURL(widgetURL)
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
            .foregroundStyle(entry.colorTheme.primaryTextColor)
            .contentTransition(.numericText())
          Text("Bill")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(entry.colorTheme.secondaryTextColor)
        }

        // Tip row with + prefix
        HStack(spacing: 6) {
          Text("+")
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .foregroundStyle(entry.colorTheme.secondaryTextColor)
          Text(entry.tipAmount.widgetCurrencyCompact)
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .foregroundStyle(entry.colorTheme.accentColor)
            .contentTransition(.numericText())
          Text("Tip")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(entry.colorTheme.secondaryTextColor)
        }
      }
      .minimumScaleFactor(0.5)
      .lineLimit(1)
      .frame(maxWidth: .infinity, alignment: .trailing)

      // Equals sign
      Text("=")
        .font(.system(size: 28, weight: .bold, design: .rounded))
        .foregroundStyle(entry.colorTheme.secondaryTextColor)

      // Right side: Big Total
      VStack(spacing: 2) {
        Text("Total")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(entry.colorTheme.secondaryTextColor)
        Text(entry.totalAmount.widgetCurrencyCompact)
          .font(.system(size: 36, weight: .heavy, design: .rounded))
          .foregroundStyle(entry.colorTheme.primaryTextColor)
          .minimumScaleFactor(0.5)
          .lineLimit(1)
          .contentTransition(.numericText())
      }
      .frame(maxWidth: .infinity, alignment: .center)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 12)
    .background(calculationDisplayBackground)
    .clipShape(RoundedRectangle(cornerRadius: 12))
  }

  @ViewBuilder
  private var calculationDisplayBackground: some View {
    if isGlassMode {
      // Glass mode: transparent with subtle border
      Color.clear
        .overlay(
          RoundedRectangle(cornerRadius: 12)
            .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    } else {
      // Full color mode: themed background
      entry.colorTheme.widgetBackgroundColor
    }
  }

  // MARK: - Tip Selection (show first 3 presets for widget space)
  private var tipSelectionView: some View {
    HStack(spacing: 4) {
      ForEach(entry.presets.prefix(3)) { preset in
        let isSelected = isPresetSelected(preset)
        let tipAmount = preset.tipAmount(for: entry.billAmount)
        // Hide tip amount for fixed presets or when percentage tip is $0
        let showTipAmount = preset.type == .percentage && tipAmount > 0

        Button(intent: SelectTipPresetIntent(preset: preset)) {
          VStack(spacing: 1) {
            Text(preset.label)
              .font(.caption)
              .fontWeight(.bold)
              .foregroundStyle(tipPresetTextColor(isSelected: isSelected))
              .minimumScaleFactor(0.8)
            if showTipAmount {
              Text(tipAmount.widgetCurrencyCompact)
                .font(.caption2)
                .foregroundStyle(tipPresetSecondaryTextColor(isSelected: isSelected))
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText())
            }
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(tipPresetBackground(isSelected: isSelected))
        }
        .buttonStyle(.plain)
      }
    }
    .frame(height: 44)
  }

  // MARK: - Glass Mode Helpers for Tip Presets
  private func tipPresetTextColor(isSelected: Bool) -> Color {
    if isGlassMode {
      return isSelected ? .primary : entry.colorTheme.accentColor
    }
    return isSelected ? .white : entry.colorTheme.accentColor
  }

  private func tipPresetSecondaryTextColor(isSelected: Bool) -> Color {
    if isGlassMode {
      return isSelected ? .primary.opacity(0.8) : .secondary
    }
    return isSelected ? .white.opacity(0.8) : .secondary
  }

  @ViewBuilder
  private func tipPresetBackground(isSelected: Bool) -> some View {
    if isGlassMode {
      // Glass mode: transparent background with prominent border for selected
      RoundedRectangle(cornerRadius: 10)
        .fill(Color.clear)
        .overlay(
          RoundedRectangle(cornerRadius: 10)
            .stroke(entry.colorTheme.accentColor, lineWidth: isSelected ? 3 : 1)
        )
    } else {
      // Full color mode: filled background for selected
      RoundedRectangle(cornerRadius: 10)
        .fill(isSelected ? entry.colorTheme.accentColor : entry.colorTheme.numpadButtonColor)
        .overlay(
          RoundedRectangle(cornerRadius: 10)
            .stroke(entry.colorTheme.accentColor.opacity(isSelected ? 0 : 0.3), lineWidth: 1)
        )
    }
  }

  private func isPresetSelected(_ preset: ConfigurableTipPreset) -> Bool {
    return entry.selectedTipType == preset.type.rawValue && entry.selectedTipValue == preset.value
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
        .foregroundStyle(isGlassMode ? .primary : entry.colorTheme.numpadTextColor)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(numpadButtonBackground())
    }
    .buttonStyle(.plain)
  }

  @ViewBuilder
  private func numpadButtonBackground() -> some View {
    if isGlassMode {
      // Glass mode: transparent with subtle border
      RoundedRectangle(cornerRadius: 10)
        .fill(Color.clear)
        .overlay(
          RoundedRectangle(cornerRadius: 10)
            .stroke(Color.primary.opacity(0.3), lineWidth: 1)
        )
    } else {
      // Full color mode: themed background
      RoundedRectangle(cornerRadius: 10)
        .fill(entry.colorTheme.numpadButtonColor)
        .overlay(
          RoundedRectangle(cornerRadius: 10)
            .stroke(entry.colorTheme.numpadButtonBorderColor, lineWidth: 1)
        )
    }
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
          .foregroundStyle(.red)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(
            RoundedRectangle(cornerRadius: 10)
              .fill(isGlassMode ? Color.clear : Color.red.opacity(0.15))
              .overlay(
                RoundedRectangle(cornerRadius: 10)
                  .stroke(Color.red.opacity(isGlassMode ? 0.5 : 0.3), lineWidth: isGlassMode ? 1.5 : 1)
              )
          )
      }
      .buttonStyle(.plain)
    } else {
      // Show Decimal button
      Button(intent: AppendDecimalIntent()) {
        Text(".")
          .font(.title)
          .fontWeight(.bold)
          .foregroundStyle(isGlassMode ? .primary : entry.colorTheme.numpadTextColor)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(numpadButtonBackground())
      }
      .buttonStyle(.plain)
    }
  }

  private var backspaceButton: some View {
    Button(intent: DeleteDigitIntent()) {
      Image(systemName: "delete.left.fill")
        .font(.title3)
        .foregroundStyle(.orange)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
          RoundedRectangle(cornerRadius: 10)
            .fill(isGlassMode ? Color.clear : Color.orange.opacity(0.15))
            .overlay(
              RoundedRectangle(cornerRadius: 10)
                .stroke(Color.orange.opacity(isGlassMode ? 0.5 : 0.3), lineWidth: isGlassMode ? 1.5 : 1)
            )
        )
    }
    .buttonStyle(.plain)
  }
}

<<<<<<< HEAD
=======
// MARK: - Quick Capture Widget (Small)

struct QuickCaptureProvider: TimelineProvider {
  func placeholder(in context: Context) -> QuickCaptureEntry {
    QuickCaptureEntry(date: Date(), colorTheme: .defaultTheme)
  }

  func getSnapshot(in context: Context, completion: @escaping (QuickCaptureEntry) -> Void) {
    completion(QuickCaptureEntry(date: Date(), colorTheme: WidgetDataManager.shared.colorTheme))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<QuickCaptureEntry>) -> Void) {
    let entry = QuickCaptureEntry(date: Date(), colorTheme: WidgetDataManager.shared.colorTheme)
    completion(Timeline(entries: [entry], policy: .never))
  }
}

struct QuickCaptureEntry: TimelineEntry {
  let date: Date
  let colorTheme: ColorTheme
}

struct QuickCaptureWidgetView: View {
  let entry: QuickCaptureEntry

  var body: some View {
    VStack(spacing: 6) {
      Spacer()

      // App icon per locked decision: "App icon + camera indicator"
      Image("AppIconSmall")
        .resizable()
        .aspectRatio(contentMode: .fit)
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

      // Camera indicator
      HStack(spacing: 4) {
        Image(systemName: "camera.viewfinder")
          .font(.system(size: 14, weight: .medium))
          .foregroundStyle(entry.colorTheme.accentColor)
        Text("Scan Receipt")
          .font(.system(size: 13, weight: .semibold, design: .rounded))
          .foregroundStyle(.secondary)
      }

      Spacer()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityLabel("Scan receipt with camera")
    .widgetURL(URL(string: "tipwidget://camera")!)
  }
}

struct QuickCaptureWidget: Widget {
  let kind: String = "QuickCaptureWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: QuickCaptureProvider()) { entry in
      QuickCaptureWidgetView(entry: entry)
        .containerBackground(for: .widget) {
          entry.colorTheme.widgetBackgroundGradient
        }
    }
    .configurationDisplayName("Quick Capture")
    .description("Tap to scan a receipt with your camera.")
    .supportedFamilies([.systemSmall])
  }
}

>>>>>>> f12caa0 (feat: complete camera-first tip calculator with widget support)
// MARK: - Preview
#Preview("Large Interactive", as: .systemLarge) {
  TipCalculatorInteractiveWidget()
} timeline: {
  TipWidgetEntry(
    date: Date(),
    billAmountString: "85.50",
    selectedTipType: "percentage",
    selectedTipValue: 18.0,
    presets: defaultTipPresets,
    colorTheme: .defaultTheme
  )
  TipWidgetEntry(
    date: Date(),
    billAmountString: "85.50",
    selectedTipType: "percentage",
    selectedTipValue: 18.0,
    presets: defaultTipPresets,
    colorTheme: .green
  )
  TipWidgetEntry(
    date: Date(),
    billAmountString: "42",
    selectedTipType: "fixed",
    selectedTipValue: 10.0,
    presets: defaultTipPresets,
    colorTheme: .purple
  )
}
