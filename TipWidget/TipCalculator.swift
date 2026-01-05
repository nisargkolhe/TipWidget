//
//  TipCalculator.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import Foundation
import SwiftUI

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

// MARK: - Shared User Defaults Keys
enum SharedKeys {
  static let billAmount = "billAmount"
  static let selectedTipPercentage = "selectedTipPercentage"
  static let splitCount = "splitCount"
  static let tipPresets = "tipPresets"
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
      }
    }
  }

  func updatePreset(at index: Int, with preset: ConfigurableTipPreset) {
    var presets = tipPresets
    guard index >= 0 && index < presets.count else { return }
    presets[index] = preset
    tipPresets = presets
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
