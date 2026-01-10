//
//  TipCalculator.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import Foundation
import SwiftUI
import WidgetKit

// MARK: - App Group for Widget Communication
let appGroupIdentifier = "group.com.tipwidget.shared"

// MARK: - Tip Preset Type
enum TipPresetType: String, Codable, CaseIterable {
  case percentage
  case fixed
}

// MARK: - Configurable Tip Preset
struct ConfigurableTipPreset: Identifiable, Hashable, Codable {
  var id: Int
  var type: TipPresetType
  var value: Double  // percentage (e.g., 18) or dollars (e.g., 5.00)

  var label: String {
    switch type {
    case .percentage:
      if value.truncatingRemainder(dividingBy: 1) == 0 {
        return "\(Int(value))%"
      }
      return String(format: "%.1f%%", value)
    case .fixed:
      if value.truncatingRemainder(dividingBy: 1) == 0 {
        return "$\(Int(value))"
      }
      return String(format: "$%.2f", value)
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
  ConfigurableTipPreset(id: 0, type: .percentage, value: 15),
  ConfigurableTipPreset(id: 1, type: .percentage, value: 18),
  ConfigurableTipPreset(id: 2, type: .percentage, value: 20),
  ConfigurableTipPreset(id: 3, type: .percentage, value: 22),
  ConfigurableTipPreset(id: 4, type: .percentage, value: 25),
]

// MARK: - Color Theme
enum ColorTheme: String, Codable, CaseIterable, Identifiable {
  case green
  case blue
  case purple
  case orange
  case pink
  case teal

  var id: String { rawValue }

  var displayName: String {
    switch self {
    case .green: return "Mint"
    case .blue: return "Ocean"
    case .purple: return "Lavender"
    case .orange: return "Sunset"
    case .pink: return "Rose"
    case .teal: return "Teal"
    }
  }

  var accentColor: Color {
    switch self {
    case .green: return Color.green
    case .blue: return Color.blue
    case .purple: return Color.purple
    case .orange: return Color.orange
    case .pink: return Color.pink
    case .teal: return Color.teal
    }
  }

  var backgroundGradientStart: Color {
    switch self {
    case .green: return Color(red: 0.08, green: 0.08, blue: 0.14)
    case .blue: return Color(red: 0.06, green: 0.08, blue: 0.16)
    case .purple: return Color(red: 0.10, green: 0.06, blue: 0.16)
    case .orange: return Color(red: 0.14, green: 0.08, blue: 0.06)
    case .pink: return Color(red: 0.14, green: 0.06, blue: 0.10)
    case .teal: return Color(red: 0.06, green: 0.10, blue: 0.12)
    }
  }

  var backgroundGradientEnd: Color {
    switch self {
    case .green: return Color(red: 0.04, green: 0.04, blue: 0.10)
    case .blue: return Color(red: 0.03, green: 0.04, blue: 0.12)
    case .purple: return Color(red: 0.06, green: 0.03, blue: 0.12)
    case .orange: return Color(red: 0.10, green: 0.04, blue: 0.03)
    case .pink: return Color(red: 0.10, green: 0.03, blue: 0.06)
    case .teal: return Color(red: 0.03, green: 0.06, blue: 0.08)
    }
  }

  var decorativeBlurColor: Color {
    accentColor.opacity(0.15)
  }
}

// MARK: - Shared User Defaults Keys
enum SharedKeys {
  static let billAmount = "billAmount"
  static let selectedTipPercentage = "selectedTipPercentage"
  static let splitCount = "splitCount"
  static let tipPresets = "tipPresets"
  static let lastPresetType = "lastPresetType"
  static let lastPresetValue = "lastPresetValue"
  static let colorTheme = "colorTheme"
}

// MARK: - Shared Data Manager
class TipDataManager {
  static let shared = TipDataManager()

  private let defaults: UserDefaults?

  private init() {
    defaults = UserDefaults(suiteName: appGroupIdentifier)
  }

  var billAmount: Double {
    get { defaults?.double(forKey: SharedKeys.billAmount) ?? 0 }
    set { defaults?.set(newValue, forKey: SharedKeys.billAmount) }
  }

  var selectedTipPercentage: Int {
    get { defaults?.integer(forKey: SharedKeys.selectedTipPercentage).nonZero ?? 18 }
    set { defaults?.set(newValue, forKey: SharedKeys.selectedTipPercentage) }
  }

  var splitCount: Int {
    get { defaults?.integer(forKey: SharedKeys.splitCount).nonZero ?? 1 }
    set { defaults?.set(newValue, forKey: SharedKeys.splitCount) }
  }

  // MARK: - Preset Storage
  var tipPresets: [ConfigurableTipPreset] {
    get {
      guard let data = defaults?.data(forKey: SharedKeys.tipPresets),
        let presets = try? JSONDecoder().decode([ConfigurableTipPreset].self, from: data)
      else {
        return defaultTipPresets
      }
      return presets
    }
    set {
      if let data = try? JSONEncoder().encode(newValue) {
        defaults?.set(data, forKey: SharedKeys.tipPresets)
        WidgetCenter.shared.reloadAllTimelines()
      }
    }
  }

  func updatePreset(at index: Int, with preset: ConfigurableTipPreset) {
    var presets = tipPresets
    guard index >= 0 && index < presets.count else { return }
    presets[index] = preset
    tipPresets = presets
  }

  // MARK: - Last Selected Preset
  var lastPresetType: TipPresetType {
    get {
      guard let rawValue = defaults?.string(forKey: SharedKeys.lastPresetType),
        let type = TipPresetType(rawValue: rawValue)
      else {
        return .percentage
      }
      return type
    }
    set {
      defaults?.set(newValue.rawValue, forKey: SharedKeys.lastPresetType)
    }
  }

  var lastPresetValue: Double {
    get {
      let value = defaults?.double(forKey: SharedKeys.lastPresetValue) ?? 0
      return value == 0 ? 18 : value  // Default to 18%
    }
    set {
      defaults?.set(newValue, forKey: SharedKeys.lastPresetValue)
    }
  }

  func saveLastPreset(type: TipPresetType, value: Double) {
    lastPresetType = type
    lastPresetValue = value
  }

  // MARK: - Color Theme
  var colorTheme: ColorTheme {
    get {
      guard let rawValue = defaults?.string(forKey: SharedKeys.colorTheme),
        let theme = ColorTheme(rawValue: rawValue)
      else {
        return .green
      }
      return theme
    }
    set {
      defaults?.set(newValue.rawValue, forKey: SharedKeys.colorTheme)
    }
  }
}

// MARK: - Helper Extensions
extension Int {
  var nonZero: Int? {
    self == 0 ? nil : self
  }
}

// MARK: - Tip Calculation
struct TipCalculation {
  let billAmount: Double
  let tipPercentage: Int
  let splitCount: Int

  var tipAmount: Double {
    billAmount * (Double(tipPercentage) / 100.0)
  }

  var totalAmount: Double {
    billAmount + tipAmount
  }

  var perPersonAmount: Double {
    guard splitCount > 0 else { return totalAmount }
    return totalAmount / Double(splitCount)
  }

  var perPersonTip: Double {
    guard splitCount > 0 else { return tipAmount }
    return tipAmount / Double(splitCount)
  }
}

// MARK: - Currency Formatter
extension Double {
  var asCurrency: String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.locale = Locale.current
    return formatter.string(from: NSNumber(value: self)) ?? "$0.00"
  }
}
