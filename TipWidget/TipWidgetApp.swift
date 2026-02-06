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

/// Represents the calculator presentation state with the bill amount and optional captured image.
/// Using an Identifiable struct ensures SwiftUI's fullScreenCover(item:) receives
/// the current value at presentation time, not a stale captured value.
private struct CalculatorPresentation: Identifiable {
  let id = UUID()
  let billAmount: String?
  let capturedImage: UIImage?

  /// Whether this presentation should show the tip overlay (has image) vs calculator
  var hasCapturedImage: Bool {
    capturedImage != nil
  }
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
          // When widget URL provides a bill amount, show the calculator (no image)
          if newValue != nil {
            calculatorPresentation = CalculatorPresentation(billAmount: nil, capturedImage: nil)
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
        onAmountSelected: { amount, image in
          // Create presentation with the scanned amount and captured image
          // fullScreenCover(item:) ensures values are passed at presentation time
          calculatorPresentation = CalculatorPresentation(billAmount: amount, capturedImage: image)
        },
        onManualEntry: {
          // Manual entry goes directly to calculator (no image)
          calculatorPresentation = CalculatorPresentation(billAmount: nil, capturedImage: nil)
        }
      )
      .fullScreenCover(item: $calculatorPresentation) { presentation in
        if presentation.hasCapturedImage {
          // Show TipOverlayView when we have a captured receipt image
          TipOverlayView(
            capturedImage: presentation.capturedImage,
            billAmount: presentation.billAmount ?? "0",
            theme: TipDataManager.shared.colorTheme,
            tipPresets: TipDataManager.shared.tipPresets,
            onRedoScan: {
              // Return to camera scanner
              calculatorPresentation = nil
            },
            onDismiss: {
              // Transition to full calculator (keep bill amount, drop image)
              calculatorPresentation = CalculatorPresentation(
                billAmount: presentation.billAmount,
                capturedImage: nil
              )
            }
          )
        } else {
          // Show ContentView (calculator) for manual entry or when no image
          ContentView(
            initialBillAmount: presentation.billAmount,
            onDismiss: {
              calculatorPresentation = nil
            }
          )
          .environmentObject(widgetLaunchData)
        }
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
