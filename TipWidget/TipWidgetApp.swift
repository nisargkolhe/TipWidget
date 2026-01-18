//
//  TipWidgetApp.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import SwiftUI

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

@main
struct TipWidgetApp: App {
  @StateObject private var widgetLaunchData = WidgetLaunchData()
  #if DEBUG
  @State private var showOnboarding = !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
  #else
  @State private var showOnboarding = false
  #endif

  var body: some Scene {
    WindowGroup {
      ContentView()
        .environmentObject(widgetLaunchData)
        .onOpenURL { url in
          handleWidgetURL(url)
        }
        .fullScreenCover(isPresented: $showOnboarding) {
          OnboardingView(isPresented: $showOnboarding)
        }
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
