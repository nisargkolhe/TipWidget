//
//  TipWidgetApp.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import SwiftUI
import VisionKit

/// Shared state for passing widget data to the app
class WidgetLaunchData: ObservableObject {
  @Published var billAmount: String?
  @Published var tipType: String?
  @Published var tipValue: Double?

  func reset() {
    billAmount = nil
    tipType = nil
    tipValue = nil
  }
}

/// Represents the calculator presentation state with the bill amount.
/// Using an Identifiable struct ensures SwiftUI's fullScreenCover(item:) receives
/// the current value at presentation time, not a stale captured value.
private struct CalculatorPresentation: Identifiable {
  let id = UUID()
  let billAmount: String?
}

@main
struct TipWidgetApp: App {
  @StateObject private var widgetLaunchData = WidgetLaunchData()
  @State private var showOnboarding = !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
  @State private var calculatorPresentation: CalculatorPresentation? = nil

  var body: some Scene {
    WindowGroup {
      mainView
        .environmentObject(widgetLaunchData)
        .onOpenURL { url in
          handleWidgetURL(url)
        }
        .fullScreenCover(isPresented: $showOnboarding) {
          OnboardingView(isPresented: $showOnboarding)
        }
        .onChange(of: widgetLaunchData.billAmount) { _, newValue in
          // When widget URL provides a bill amount, show the calculator
          if newValue != nil {
            calculatorPresentation = CalculatorPresentation(billAmount: nil)
          }
        }
    }
  }

  @ViewBuilder
  private var mainView: some View {
    if DataScannerViewController.isSupported {
      // Camera-first flow: CameraScannerView is the root
      CameraScannerView(
        tipPresets: TipDataManager.shared.tipPresets,
        theme: TipDataManager.shared.colorTheme,
        onAmountSelected: { amount in
          // Create presentation with the scanned amount - fullScreenCover(item:)
          // ensures this value is passed at presentation time, not captured earlier
          calculatorPresentation = CalculatorPresentation(billAmount: amount)
        },
        onManualEntry: {
          calculatorPresentation = CalculatorPresentation(billAmount: nil)
        }
      )
      .fullScreenCover(item: $calculatorPresentation) { presentation in
        // The presentation item is passed directly at presentation time,
        // ensuring the bill amount is current (fixes auto-navigation bug)
        ContentView(
          initialBillAmount: presentation.billAmount,
          onDismiss: {
            calculatorPresentation = nil
          }
        )
        .environmentObject(widgetLaunchData)
      }
    } else {
      // Fallback for devices without camera/DataScanner support
      ContentView(initialBillAmount: nil, onDismiss: nil)
    }
  }

  private func handleWidgetURL(_ url: URL) {
    guard url.scheme == "tipwidget",
      url.host == "open",
      let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
      let queryItems = components.queryItems
    else { return }

    for item in queryItems {
      switch item.name {
      case "bill":
        widgetLaunchData.billAmount = item.value
      case "tipType":
        widgetLaunchData.tipType = item.value
      case "tipValue":
        if let value = item.value, let doubleValue = Double(value) {
          widgetLaunchData.tipValue = doubleValue
        }
      default:
        break
      }
    }
  }
}
