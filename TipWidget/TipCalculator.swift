//
//  TipCalculator.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import Foundation
import SwiftUI

// MARK: - Shared Constants
struct TipPreset: Identifiable, Hashable {
    let id = UUID()
    let percentage: Int
    let label: String

    var decimal: Double {
        Double(percentage) / 100.0
    }
}

let tipPresets: [TipPreset] = [
    TipPreset(percentage: 15, label: "15%"),
    TipPreset(percentage: 18, label: "18%"),
    TipPreset(percentage: 20, label: "20%")
]

// MARK: - App Group for Widget Communication
let appGroupIdentifier = "group.com.tipwidget.shared"

// MARK: - Shared User Defaults Keys
enum SharedKeys {
    static let billAmount = "billAmount"
    static let selectedTipPercentage = "selectedTipPercentage"
    static let splitCount = "splitCount"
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
