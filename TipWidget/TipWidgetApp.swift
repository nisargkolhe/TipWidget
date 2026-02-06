//
//  TipWidgetApp.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import AVFoundation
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

@main
struct TipWidgetApp: App {
  @StateObject private var widgetLaunchData = WidgetLaunchData()

  // Only show onboarding in debug builds for now
  #if DEBUG
  @State private var showOnboarding = !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
  #else
  @State private var showOnboarding = false
  #endif

  var body: some Scene {
    WindowGroup {
      mainView
        .environmentObject(widgetLaunchData)
        .onOpenURL { url in
          handleWidgetURL(url)
        }
        #if DEBUG
        .fullScreenCover(isPresented: $showOnboarding) {
          OnboardingView(isPresented: $showOnboarding)
        }
        #endif
    }
  }

  @ViewBuilder
  private var mainView: some View {
    if DataScannerViewController.isSupported {
      // Camera-first flow: ContentView as bottom sheet over camera
      CameraSheetRootView()
    } else {
      // Fallback for devices without camera/DataScanner support
      ContentView(scannerMode: .disabled)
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

// MARK: - Camera Sheet Root View

/// Root view that displays camera in background with ContentView as a swipeable bottom sheet.
/// This is the new UX architecture where:
/// - Camera feed is always visible in background
/// - ContentView slides up/down as a sheet
/// - Sheet has collapsed state (scanning mode) and expanded state (calculator mode)
struct CameraSheetRootView: View {
  @EnvironmentObject var widgetLaunchData: WidgetLaunchData

  /// Camera permission status
  @State private var cameraPermission: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)

  /// The current scan state shared between camera and sheet
  @State private var scanState: ScanState = .scanning

  /// Reference to the scanner for image capture
  @State private var scannerController: DataScannerViewController?

  /// Captured receipt image (frozen when amount detected)
  @State private var capturedImage: UIImage?

  /// Whether camera is frozen (shows captured image instead of live feed)
  @State private var isCameraFrozen: Bool = false

  /// The sheet detent position
  @State private var sheetDetent: PresentationDetent = .collapsed

  /// Whether to show the full calculator (after confirmation or manual entry)
  @State private var showFullCalculator: Bool = false

  /// Bill amount to pass to calculator mode
  @State private var confirmedBillAmount: String?

  /// Animation states for scanner
  @State private var scannerPulse: Bool = false

  /// Debouncing for text recognition
  @State private var lastUpdateTime: Date = .distantPast
  @State private var parseTask: Task<Void, Never>?
  @State private var timeoutTask: Task<Void, Never>?
  @State private var confirmationTask: Task<Void, Never>?
  @State private var stableAmount: Double?
  @State private var stableAmountTime: Date = .distantPast
  @State private var confirmationProgress: Double = 0
  @State private var showTimeoutHint: Bool = false

  /// Sheet presentation state (always true, sheet is always visible)
  @State private var isSheetPresented: Bool = true

  private let confirmationDuration: Double = 1.5
  private let timeoutDuration: UInt64 = 10_000_000_000 // 10 seconds
  private let stableThreshold: TimeInterval = 0.5

  /// Whether camera permission is granted
  private var hasCameraPermission: Bool {
    cameraPermission == .authorized
  }

  var body: some View {
    ZStack {
      // Background: Camera or captured image (only if permission granted)
      if hasCameraPermission {
        cameraLayer
          .ignoresSafeArea()
      } else {
        // Show gradient background when no camera permission
        Color(UIColor.systemBackground)
          .ignoresSafeArea()
      }

      // Scanning indicator (only during scanning state with permission)
      if hasCameraPermission, case .scanning = scanState, !showFullCalculator {
        scanningIndicator
      }

      // Permission request card (shown where scanning indicator would be)
      if !hasCameraPermission && !showFullCalculator {
        permissionRequestCard
      }
    }
    .sheet(isPresented: $isSheetPresented) {
      // ContentView as bottom sheet
      sheetContentView
        .presentationDetents([.collapsed, .expanded], selection: $sheetDetent)
        .presentationDragIndicator(.visible)
        .presentationBackgroundInteraction(.enabled(upThrough: .collapsed))
        .interactiveDismissDisabled()
    }
    .onAppear {
      checkCameraPermission()
    }
    .onDisappear {
      cancelAllTasks()
    }
    .onChange(of: widgetLaunchData.billAmount) { _, newValue in
      // When widget URL provides a bill amount, enter full calculator mode
      if newValue != nil {
        confirmedBillAmount = newValue
        showFullCalculator = true
        sheetDetent = .expanded
      }
    }
    .onChange(of: sheetDetent) { oldValue, newValue in
      // Detect user swiping down from expanded to collapsed
      if oldValue == .expanded && newValue == .collapsed {
        // If we were in full calculator mode, exit back to scanning
        if showFullCalculator {
          exitFullCalculator()
        }
      }
    }
  }

  // MARK: - Camera Permission

  private func checkCameraPermission() {
    cameraPermission = AVCaptureDevice.authorizationStatus(for: .video)

    switch cameraPermission {
    case .authorized:
      // Permission granted, start scanning
      startTimeoutTimer()
      startScannerAnimation()
    case .notDetermined:
      // Will show permission request card
      sheetDetent = .expanded
    case .denied, .restricted:
      // Permission denied, show expanded calculator
      showFullCalculator = true
      sheetDetent = .expanded
    @unknown default:
      sheetDetent = .expanded
    }
  }

  private func requestCameraPermission() {
    AVCaptureDevice.requestAccess(for: .video) { granted in
      DispatchQueue.main.async {
        cameraPermission = AVCaptureDevice.authorizationStatus(for: .video)
        if granted {
          // Permission granted, collapse to scanning mode
          showFullCalculator = false
          sheetDetent = .collapsed
          startTimeoutTimer()
          startScannerAnimation()
        } else {
          // Permission denied, stay in expanded calculator
          showFullCalculator = true
          sheetDetent = .expanded
        }
      }
    }
  }

  private func openAppSettings() {
    if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
      UIApplication.shared.open(settingsUrl)
    }
  }

  // MARK: - Sheet Content View

  @ViewBuilder
  private var sheetContentView: some View {
    // Determine if we should show scanner-related UI or full calculator
    let isExpandedManualEntry = !showFullCalculator && sheetDetent == .expanded

    ContentView(
      scannerMode: computedScannerMode,
      isSheetOverCamera: hasCameraPermission,  // Only use camera layout when permission granted
      initialBillAmount: confirmedBillAmount,
      onDismiss: (showFullCalculator || isExpandedManualEntry) ? { collapseToScanning() } : nil,
      sheetDetent: $sheetDetent
    )
    // Force view recreation only when confirmed bill amount changes from scanner
    .id(showFullCalculator ? (confirmedBillAmount ?? "calculator") : (hasCameraPermission ? "scanning" : "permission"))
    .environmentObject(widgetLaunchData)
  }

  /// Determines the scanner mode based on permission and state
  private var computedScannerMode: ScannerMode {
    // If in full calculator mode or no camera permission, always disabled
    // (Permission card is shown in camera area, not in sheet)
    if showFullCalculator || !hasCameraPermission {
      return .disabled
    }

    // Permission granted, show active scanner
    return .active(
      scanState: scanState,
      confirmationProgress: confirmationProgress,
      showTimeoutHint: showTimeoutHint,
      onUseAmount: { handleUseAmount() },
      onNotRight: { resetToScanning() },
      onManualEntry: { enterManualMode() }
    )
  }

  private func enterManualModeWithoutPermission() {
    showFullCalculator = true
    sheetDetent = .expanded
  }

  // MARK: - Camera Layer

  @ViewBuilder
  private var cameraLayer: some View {
    ZStack {
      // Live camera feed - always present to avoid recreation issues
      DataScannerRepresentable(
        onTextRecognized: handleRecognizedText,
        onScannerReady: { scanner in
          scannerController = scanner
        }
      )
      .opacity(isCameraFrozen ? 0 : 1)

      // Captured image overlay when frozen
      if isCameraFrozen, let image = capturedImage {
        GeometryReader { geometry in
          Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
      }
    }
  }

  // MARK: - Scanning Indicator Animation

  private var scanningIndicator: some View {
    let theme = TipDataManager.shared.colorTheme

    return VStack {
      Spacer()

      // Viewfinder-style scanning animation
      ZStack {
        // Pulsing rounded rectangle outline
        RoundedRectangle(cornerRadius: 16, style: .continuous)
          .strokeBorder(theme.accentColor, lineWidth: 3)
          .frame(width: 200, height: 120)
          .opacity(scannerPulse ? 0.3 : 0.8)

        // Corner brackets
        ScannerCorners(color: theme.accentColor, opacity: scannerPulse ? 0.5 : 1.0)
          .frame(width: 200, height: 120)

        // Scanning line
        Rectangle()
          .fill(
            LinearGradient(
              colors: [.clear, theme.accentColor.opacity(0.6), .clear],
              startPoint: .leading,
              endPoint: .trailing
            )
          )
          .frame(width: 180, height: 2)
          .offset(y: scannerPulse ? -50 : 50)
      }

      Spacer()
      Spacer() // Push indicator above the sheet
    }
    .padding(.bottom, 280) // Offset from sheet
  }

  private func startScannerAnimation() {
    withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
      scannerPulse = true
    }
  }

  // MARK: - Permission Request Card

  private var permissionRequestCard: some View {
    let theme = TipDataManager.shared.colorTheme

    return VStack {
      Spacer()

      VStack(spacing: 16) {
        Image(systemName: "camera.fill")
          .font(.system(size: 40))
          .foregroundStyle(theme.accentColor)

        Text("Camera Access Required")
          .font(.system(size: 18, weight: .semibold, design: .rounded))
          .foregroundStyle(.primary)

        Text("Enable camera access to scan receipts with AI and instantly calculate tips.")
          .font(.system(size: 14, weight: .regular, design: .rounded))
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)

        Button {
          if cameraPermission == .notDetermined {
            requestCameraPermission()
          } else {
            openAppSettings()
          }
        } label: {
          Text(cameraPermission == .notDetermined ? "Enable Camera" : "Open Settings")
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(theme.accentColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }

        Button {
          enterManualModeWithoutPermission()
        } label: {
          HStack(spacing: 6) {
            Image(systemName: "keyboard")
              .font(.system(size: 14))
            Text("Continue without camera")
              .font(.system(size: 15, weight: .medium, design: .rounded))
          }
          .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
      }
      .padding(24)
      .frame(maxWidth: 300)
      .background {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
          .fill(.ultraThinMaterial)
          .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
      }

      Spacer()
      Spacer()
    }
    .padding(.bottom, 280) // Offset from sheet, same as scanningIndicator
  }

  // MARK: - Text Recognition & State Machine

  private func handleRecognizedText(_ items: [RecognizedItem]) {
    guard !showFullCalculator else { return }

    let now = Date()
    guard now.timeIntervalSince(lastUpdateTime) >= 0.3 else { return }
    lastUpdateTime = now

    let textItems: [RecognizedTextItem] = items.compactMap {
      switch $0 {
      case .text(let text):
        let bounds = text.bounds
        let midY = (bounds.topLeft.y + bounds.bottomLeft.y) / 2
        return RecognizedTextItem(text: text.transcript, midY: midY)
      default:
        return nil
      }
    }

    parseTask?.cancel()
    parseTask = Task {
      if let amount = await ReceiptTextParser.extractTotal(from: textItems) {
        await MainActor.run {
          handleDetectedAmount(amount)
        }
      }
    }
  }

  private func handleDetectedAmount(_ amount: Double) {
    // Cancel timeout timer since we detected something
    timeoutTask?.cancel()
    showTimeoutHint = false

    let now = Date()

    // Check if this is the same amount as before (debounce for stability)
    if let stable = stableAmount, abs(stable - amount) < 0.01 {
      // Same amount, check if it's been stable long enough
      if now.timeIntervalSince(stableAmountTime) >= stableThreshold {
        // Amount is stable, transition to confirming if not already
        if case .scanning = scanState {
          withAnimation {
            scanState = .detected(amount)
          }
          // Only capture and freeze when starting confirmation (after stability check passes)
          captureAndFreeze()
          startConfirmation(for: amount)
        } else if case .detected = scanState {
          // Already detected, start confirming - capture if not already frozen
          if !isCameraFrozen {
            captureAndFreeze()
          }
          startConfirmation(for: amount)
        }
      }
    } else {
      // New amount detected, update stable tracking
      stableAmount = amount
      stableAmountTime = now

      // Show detected state but DON'T freeze camera yet - wait for stability
      if case .scanning = scanState {
        withAnimation {
          scanState = .detected(amount)
        }
        // Don't captureAndFreeze() here - camera stays live until amount is stable
      } else if case .detected(let oldAmount) = scanState, abs(oldAmount - amount) >= 0.01 {
        // Amount changed, reset confirmation and update
        confirmationTask?.cancel()
        confirmationProgress = 0
        // Unfreeze camera since amount changed - need fresh capture when stable
        isCameraFrozen = false
        capturedImage = nil
        withAnimation {
          scanState = .detected(amount)
        }
      }
    }
  }

  private func captureAndFreeze() {
    guard let scanner = scannerController else { return }

    Task {
      do {
        let photo = try await scanner.capturePhoto()
        await MainActor.run {
          capturedImage = photo
          isCameraFrozen = true
        }
      } catch {
        // Fallback: snapshot from view
        await MainActor.run {
          let renderer = UIGraphicsImageRenderer(bounds: scanner.view.bounds)
          let snapshot = renderer.image { _ in
            scanner.view.drawHierarchy(in: scanner.view.bounds, afterScreenUpdates: false)
          }
          capturedImage = snapshot
          isCameraFrozen = true
        }
      }
    }
  }

  private func startConfirmation(for amount: Double) {
    confirmationTask?.cancel()
    confirmationProgress = 0

    withAnimation {
      scanState = .confirming(amount)
    }

    // The progress bar animates itself via ConfirmationProgressBar's internal state.
    // We just need to wait for the confirmation duration, then auto-confirm.
    // No need to update confirmationProgress repeatedly - that caused view flashing.
    confirmationTask = Task {
      try? await Task.sleep(nanoseconds: UInt64(confirmationDuration * 1_000_000_000))

      // Auto-confirm after duration completes
      guard !Task.isCancelled else { return }
      await MainActor.run {
        handleUseAmount()
      }
    }
  }

  private func handleUseAmount() {
    confirmationTask?.cancel()

    var amount: Double = 0
    switch scanState {
    case .detected(let a), .confirming(let a):
      amount = a
    default:
      return
    }

    let formatted = amount.truncatingRemainder(dividingBy: 1) == 0
      ? String(Int(amount))
      : String(format: "%.2f", amount)

    // Update state synchronously before animation
    confirmedBillAmount = formatted
    showFullCalculator = true

    // Keep camera frozen with captured image visible
    // isCameraFrozen and capturedImage already set during detection

    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
      sheetDetent = .expanded
    }
  }

  private func resetToScanning() {
    confirmationTask?.cancel()
    stableAmount = nil
    stableAmountTime = .distantPast
    confirmationProgress = 0
    isCameraFrozen = false
    capturedImage = nil

    withAnimation {
      scanState = .scanning
      showTimeoutHint = false
    }

    startTimeoutTimer()
  }

  private func enterManualMode() {
    confirmationTask?.cancel()
    stableAmount = nil
    stableAmountTime = .distantPast
    confirmationProgress = 0
    timeoutTask?.cancel()

    // Don't change showFullCalculator - just expand the sheet
    // The sheet will show calculator mode because detent is expanded
    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
      scanState = .scanning  // Reset scan state so we're not showing detected amount
      sheetDetent = .expanded
    }
  }

  private func exitFullCalculator() {
    showFullCalculator = false
    confirmedBillAmount = nil
    resetToScanning()

    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
      sheetDetent = .collapsed
    }
  }

  private func collapseToScanning() {
    // If we were in full calculator mode with a confirmed amount, exit completely
    if showFullCalculator {
      exitFullCalculator()
    } else {
      // Just collapse back to scanning mode (manual entry -> back to scan)
      withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
        sheetDetent = .collapsed
      }
      // Restart timeout timer for scanning
      startTimeoutTimer()
    }
  }

  // MARK: - Timer Management

  private func startTimeoutTimer() {
    timeoutTask?.cancel()
    timeoutTask = Task {
      try? await Task.sleep(nanoseconds: timeoutDuration)
      guard !Task.isCancelled else { return }
      await MainActor.run {
        if case .scanning = scanState, !showFullCalculator {
          withAnimation(.easeInOut(duration: 0.3)) {
            showTimeoutHint = true
          }
        }
      }
    }
  }

  private func cancelAllTasks() {
    parseTask?.cancel()
    timeoutTask?.cancel()
    confirmationTask?.cancel()
  }
}

// MARK: - Custom Detents

extension PresentationDetent {
  /// Collapsed detent: shows only the calculationDisplayCard (~220pt)
  static let collapsed = PresentationDetent.height(220)

  /// Expanded detent: shows full calculator with numpad
  static let expanded = PresentationDetent.large
}
