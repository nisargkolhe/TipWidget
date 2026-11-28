//
//  ContentView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import SwiftUI
import VisionKit
import WidgetKit

// MARK: - Animation Constants
private extension Animation {
  static let tippr = Animation.spring(response: 0.3, dampingFraction: 0.7)
}

enum EditingField {
  case bill
  case tip
}

// MARK: - Scanner Mode

/// Defines how ContentView interacts with the scanner.
/// When active, calculationDisplayCard shows scanning UI.
/// When disabled, shows normal calculator.
enum ScannerMode {
  case disabled
  case active(
    scanState: ScanState,
    confirmationProgress: Double,
    showTimeoutHint: Bool,
    onUseAmount: () -> Void,
    onNotRight: () -> Void,
    onManualEntry: () -> Void
  )
  case needsPermission(
    onRequestPermission: () -> Void,
    onManualEntry: () -> Void
  )

  var isActive: Bool {
    if case .active = self { return true }
    return false
  }

  var isNeedsPermission: Bool {
    if case .needsPermission = self { return true }
    return false
  }

  var scanState: ScanState? {
    if case .active(let state, _, _, _, _, _) = self { return state }
    return nil
  }

  var confirmationProgress: Double {
    if case .active(_, let progress, _, _, _, _) = self { return progress }
    return 0
  }

  var showTimeoutHint: Bool {
    if case .active(_, _, let hint, _, _, _) = self { return hint }
    return false
  }
}

// MARK: - Falling Emoji View
struct FallingEmoji: Identifiable {
  let id = UUID()
  let emoji: String
  let startX: CGFloat
  let duration: Double
  let delay: Double
  let size: CGFloat
}

struct FallingEmojiView: View {
  let emojis: [FallingEmoji]
  @State private var animate = false

  var body: some View {
    GeometryReader { geo in
      ZStack {
        ForEach(emojis) { emoji in
          Text(emoji.emoji)
            .font(.system(size: emoji.size))
            .position(
              x: emoji.startX * geo.size.width,
              y: animate ? geo.size.height + 50 : -50
            )
            .animation(
              .easeIn(duration: emoji.duration).delay(emoji.delay),
              value: animate
            )
        }
      }
    }
    .onAppear {
      animate = true
    }
    .allowsHitTesting(false)
  }
}

// MARK: - Confirmation Progress Bar
/// A progress bar that animates smoothly from 0 to 1 when it appears.
/// Uses internal @State to drive a single smooth animation, avoiding
/// the flashing that occurs when external state updates the view repeatedly.
struct ConfirmationProgressBar: View {
  let progress: Double
  let accentColor: Color

  /// Internal animated progress - starts at 0, animates to target
  @State private var animatedProgress: Double = 0

  /// Duration for the progress animation (matches confirmation duration)
  private let animationDuration: Double = 1.5

  var body: some View {
    VStack(spacing: 4) {
      GeometryReader { geometry in
        ZStack(alignment: .leading) {
          RoundedRectangle(cornerRadius: 2)
            .fill(Color.gray.opacity(0.3))
            .frame(height: 4)

          RoundedRectangle(cornerRadius: 2)
            .fill(accentColor)
            .frame(width: geometry.size.width * animatedProgress, height: 4)
        }
      }
      .frame(height: 4)

      Text("Confirming...")
        .font(.system(size: 12, weight: .medium, design: .rounded))
        .foregroundStyle(.secondary)
    }
    .onAppear {
      // Start with 0, then animate to 1 over the duration
      animatedProgress = 0
      withAnimation(.linear(duration: animationDuration)) {
        animatedProgress = 1.0
      }
    }
    .onChange(of: progress) { _, newProgress in
      // If external progress resets to 0, restart animation
      if newProgress < 0.1 {
        animatedProgress = 0
        withAnimation(.linear(duration: animationDuration)) {
          animatedProgress = 1.0
        }
      }
    }
  }
}

struct ContentView: View {
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var widgetLaunchData: WidgetLaunchData

  // Scanner mode configuration
  let scannerMode: ScannerMode

  // Whether this view is presented as a sheet over camera (vs standalone full screen)
  let isSheetOverCamera: Bool

  // Navigation from camera
  let onDismiss: (() -> Void)?

  // Sheet detent binding (for swipe gestures)
  @Binding var sheetDetent: PresentationDetent

  @State private var billAmountString: String
  @State private var tipPercentage: Double = TipDataManager.shared.lastPresetValue
  @State private var customTipAmount: String = {
    let manager = TipDataManager.shared
    if manager.lastPresetType == .fixed {
      return manager.lastPresetValue.formattedAsIntOrDecimal
    }
    return ""
  }()
  @State private var useCustomTipAmount: Bool = TipDataManager.shared.lastPresetType == .fixed
  @State private var editingField: EditingField = .bill
  @State private var cursorVisible: Bool = true
  @Namespace private var cursorAnimation

  // Preset editing
  @State private var tipPresets: [ConfigurableTipPreset] = TipDataManager.shared.tipPresets
  @State private var editingPreset: ConfigurableTipPreset? = nil

  // Money rain animation
  @State private var showMoneyRain: Bool = false
  @State private var fallingEmojis: [FallingEmoji] = []

  // Slider dragging state (to avoid constant animation flashing)
  @State private var isSliderDragging: Bool = false

  // Split calculation
  @State private var numberOfPeople: Int = 1

  // Color theme
  @State private var selectedTheme: ColorTheme = TipDataManager.shared.colorTheme
  @State private var showThemePicker: Bool = false

  // Receipt scanner (legacy, for devices without camera-first)
  @State private var showReceiptScanner: Bool = false

  // Internal sheet presentation state
  @State private var internalSheetPresented: Bool = true

  // Sheet width, used to switch to the two-column layout on wide screens
  @State private var sheetWidth: CGFloat = 0

  // Track initial bill amount for onChange detection
  private let initialBillAmountValue: String?

  init(
    scannerMode: ScannerMode = .disabled,
    isSheetOverCamera: Bool = false,
    initialBillAmount: String? = nil,
    onDismiss: (() -> Void)? = nil,
    sheetDetent: Binding<PresentationDetent>? = nil
  ) {
    self.scannerMode = scannerMode
    self.isSheetOverCamera = isSheetOverCamera
    self.initialBillAmountValue = initialBillAmount
    self._billAmountString = State(initialValue: initialBillAmount ?? "")
    self.onDismiss = onDismiss
    self._sheetDetent = sheetDetent ?? .constant(.collapsed)
  }

  private let moneyEmojis = ["🤑", "💰", "💵", "💸"]

  private func triggerCascadingHaptics() {
    let styles: [(UIImpactFeedbackGenerator.FeedbackStyle, TimeInterval)] = [
      (.heavy, 0), (.medium, 0.1), (.light, 0.2)
    ]
    for (style, delay) in styles {
      DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
      }
    }
  }

  private func triggerMoneyRain() {
    // Generate random falling emojis
    fallingEmojis = (0..<20).map { _ in
      FallingEmoji(
        emoji: moneyEmojis.randomElement()!,
        startX: CGFloat.random(in: 0.05...0.95),
        duration: Double.random(in: 1.5...2.5),
        delay: Double.random(in: 0...0.5),
        size: CGFloat.random(in: 24...40)
      )
    }
    showMoneyRain = true
    triggerCascadingHaptics()

    // Hide after animation completes
    DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
      showMoneyRain = false
    }
  }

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

  private var splitAmount: Double {
    guard numberOfPeople > 0 else { return totalAmount }
    return totalAmount / Double(numberOfPeople)
  }

  private var displayCustomTipAmount: String {
    customTipAmount.isEmpty ? "0" : customTipAmount
  }

  // MARK: - Blinking Cursor
  private var blinkingCursor: some View {
    Rectangle()
      .fill(selectedTheme.accentColor)
      .frame(width: 2, height: 28)
      .opacity(cursorVisible ? 1 : 0)
  }

  private func startCursorBlink() {
    Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
      Task { @MainActor in
        withAnimation(.easeInOut(duration: 0.1)) {
          cursorVisible.toggle()
        }
      }
    }
  }

  // Computed: whether we're in scanning mode (collapsed sheet over camera)
  private var isInScanningMode: Bool {
    (scannerMode.isActive || scannerMode.isNeedsPermission) && sheetDetent == .collapsed
  }

  // Computed: whether calculator content should be visible (expanded or no scanner)
  private var showCalculatorContent: Bool {
    (!scannerMode.isActive && !scannerMode.isNeedsPermission) || sheetDetent == .expanded
  }

  // MARK: - Wide Layout (iPhone Duo unfolded)

  /// Width beyond any non-foldable iPhone in portrait; the unfolded iPhone Duo exceeds it
  private static let wideLayoutMinWidth: CGFloat = 600

  private func usesWideLayout(_ size: CGSize) -> Bool {
    size.width > size.height || size.width >= Self.wideLayoutMinWidth
  }

  // Sheet keeps the vertical layout in phone landscape; only unfolded-width sheets go two-column
  private var usesWideSheetLayout: Bool {
    sheetWidth >= Self.wideLayoutMinWidth
  }

  var body: some View {
    if scannerMode.isActive || scannerMode.isNeedsPermission || isSheetOverCamera {
      // Sheet mode: presented over camera (presentation modifiers applied by parent)
      // Always use vertical layout in sheet mode
      sheetContent
    } else {
      // Standalone mode: full screen calculator (supports landscape)
      standaloneContent
    }
  }

  // MARK: - Sheet Content (for camera overlay mode)

  private var sheetContent: some View {
    ZStack {
      // Background: semi-transparent when over camera to show captured receipt image
      if isSheetOverCamera {
        // Semi-transparent overlay so receipt image shows through
//        Color.black.opacity(isInScanningMode ? 0 : 0.4)
//          .ignoresSafeArea()
      } else {
        // Full gradient for standalone mode
        LinearGradient(
          colors: [
            selectedTheme.backgroundGradientStart(for: colorScheme),
            selectedTheme.backgroundGradientEnd(for: colorScheme),
          ],
          startPoint: .topLeading,
          endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
      }

      if showCalculatorContent && usesWideSheetLayout {
        // Wide sheet (iPhone Duo unfolded): Left (calc + tip) | Right (numpad)
        HStack(spacing: 12) {
          VStack(spacing: 12) {
            calculationDisplayCard
            tipControlCard
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

          numpadView
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .transition(.opacity)
      } else {
        VStack(spacing: 0) {
          // Calculation display card (always visible, content changes based on scan state)
          calculationDisplayCard
            .padding(.horizontal, 16)
            .padding(.top, 8)

          // Additional content only in expanded mode
          if showCalculatorContent {
            VStack(spacing: 12) {
              tipControlCard
                .layoutPriority(1)

              numpadView
                .frame(maxHeight: .infinity)
                .layoutPriority(1)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .padding(.top, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
          }
        }
      }
    }
    .onGeometryChange(for: CGFloat.self) { proxy in
      proxy.size.width
    } action: { width in
      sheetWidth = width
    }
    .overlay {
      if showMoneyRain {
        FallingEmojiView(emojis: fallingEmojis)
          .ignoresSafeArea()
      }
    }
    .onChange(of: billAmount) { _, _ in saveToSharedData() }
    .onChange(of: tipPercentage) { oldValue, newValue in
      saveToSharedData()
      // Trigger money rain when reaching 100%
      if newValue >= 100 && oldValue < 100 {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
          triggerMoneyRain()
        }
      }
    }
    .onChange(of: useCustomTipAmount) { _, isCustom in
      withAnimation(.tippr) {
        if isCustom {
          editingField = .tip
        } else {
          editingField = .bill
        }
      }
    }
    .sheet(item: $editingPreset) { preset in
      PresetEditorSheet(
        preset: preset,
        theme: selectedTheme,
        onUpdate: { updatedPreset in
          savePreset(updatedPreset, at: preset.id)
        },
        onDismiss: {
          editingPreset = nil
        }
      )
      .presentationDetents([.height(320)])
      .presentationDragIndicator(.visible)
    }
    .sheet(isPresented: $showThemePicker) {
      ThemePickerSheet(
        selectedTheme: $selectedTheme,
        onDismiss: {
          showThemePicker = false
        }
      )
      .presentationDetents([.height(360)])
      .presentationDragIndicator(.visible)
    }
    .onChange(of: scenePhase) { _, newPhase in
      if newPhase == .active {
        tipPresets = TipDataManager.shared.tipPresets
        selectedTheme = TipDataManager.shared.colorTheme
      }
    }
    .onChange(of: widgetLaunchData.billAmount) { _, newValue in
      if let bill = newValue {
        billAmountString = bill
        widgetLaunchData.billAmount = nil
      }
    }
    .onChange(of: widgetLaunchData.tipType) { _, newType in
      guard let tipType = newType else { return }
      if tipType == "fixed" {
        useCustomTipAmount = true
        if let tipValue = widgetLaunchData.tipValue {
          customTipAmount = tipValue.formattedAsIntOrDecimal
        }
      } else {
        useCustomTipAmount = false
        if let tipValue = widgetLaunchData.tipValue {
          tipPercentage = tipValue
        }
      }
      widgetLaunchData.tipType = nil
      widgetLaunchData.tipValue = nil
    }
  }

  // MARK: - Standalone Content (fallback when no camera)

  private var standaloneContent: some View {
    ZStack {
      // Background gradient
      LinearGradient(
        colors: [
          selectedTheme.backgroundGradientStart(for: colorScheme),
          selectedTheme.backgroundGradientEnd(for: colorScheme),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
      .ignoresSafeArea()

      // Decorative blur circles
      Circle()
        .fill(selectedTheme.decorativeBlurColor(for: colorScheme))
        .frame(width: 300, height: 300)
        .blur(radius: 100)
        .offset(x: -100, y: -300)

      Circle()
        .fill(Color.blue.opacity(0.1))
        .frame(width: 250, height: 250)
        .blur(radius: 80)
        .offset(x: 150, y: 200)

      GeometryReader { geo in
        let isWide = usesWideLayout(geo.size)

        VStack(spacing: 0) {
          // Toolbar
          toolbarView
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

          if isWide {
            // Landscape or wide (iPhone Duo unfolded): Left (calc + tip) | Right (numpad)
            HStack(spacing: 12) {
              // Left side
              VStack(spacing: 12) {
                calculationDisplayCard
                tipControlCard
              }
              .frame(width: geo.size.width * 0.5 - 20)

              // Right side - Numpad
              numpadView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
          } else {
            // Portrait: Vertical stack
            VStack(spacing: 12) {
              calculationDisplayCard
                .layoutPriority(0)

              tipControlCard
                .layoutPriority(1)

              numpadView
                .frame(height: geo.size.height * 0.35)
                .layoutPriority(1)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
          }
        }
      }
    }
    .overlay {
      if showMoneyRain {
        FallingEmojiView(emojis: fallingEmojis)
          .ignoresSafeArea()
      }
    }
    .onChange(of: billAmount) { _, _ in saveToSharedData() }
    .onChange(of: tipPercentage) { oldValue, newValue in
      saveToSharedData()
      // Trigger money rain when reaching 100%
      if newValue >= 100 && oldValue < 100 {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
          triggerMoneyRain()
        }
      }
    }
    .onChange(of: useCustomTipAmount) { _, isCustom in
      withAnimation(.tippr) {
        if isCustom {
          editingField = .tip
        } else {
          editingField = .bill
        }
      }
    }
    .sheet(item: $editingPreset) { preset in
      PresetEditorSheet(
        preset: preset,
        theme: selectedTheme,
        onUpdate: { updatedPreset in
          savePreset(updatedPreset, at: preset.id)
        },
        onDismiss: {
          editingPreset = nil
        }
      )
      .presentationDetents([.height(320)])
      .presentationDragIndicator(.visible)
    }
    .sheet(isPresented: $showThemePicker) {
      ThemePickerSheet(
        selectedTheme: $selectedTheme,
        onDismiss: {
          showThemePicker = false
        }
      )
      .presentationDetents([.height(360)])
      .presentationDragIndicator(.visible)
    }
    .fullScreenCover(isPresented: $showReceiptScanner) {
      ReceiptScannerView(
        tipPresets: tipPresets,
        theme: selectedTheme,
        onAmountSelected: { amount in
          billAmountString = amount
          editingField = .bill
          showReceiptScanner = false
        },
        onDismiss: {
          showReceiptScanner = false
        }
      )
    }
    .onChange(of: scenePhase) { _, newPhase in
      if newPhase == .active {
        // Reload presets and theme when app becomes active
        tipPresets = TipDataManager.shared.tipPresets
        selectedTheme = TipDataManager.shared.colorTheme
      }
    }
    .onChange(of: widgetLaunchData.billAmount) { _, newValue in
      if let bill = newValue {
        billAmountString = bill
        widgetLaunchData.billAmount = nil
      }
    }
    .onChange(of: widgetLaunchData.tipType) { _, newType in
      guard let tipType = newType else { return }
      if tipType == "fixed" {
        useCustomTipAmount = true
        if let tipValue = widgetLaunchData.tipValue {
          customTipAmount = tipValue.formattedAsIntOrDecimal
        }
      } else {
        useCustomTipAmount = false
        if let tipValue = widgetLaunchData.tipValue {
          tipPercentage = tipValue
        }
      }
      widgetLaunchData.tipType = nil
      widgetLaunchData.tipValue = nil
    }
  }

  // MARK: - Toolbar View
  private var toolbarView: some View {
    HStack {
      Text("tippr.")
        .font(.system(size: 28, weight: .bold, design: .rounded))
        .foregroundStyle(selectedTheme.primaryTextColor(for: colorScheme))

      Spacer()

      // Show "Scan" button to return to camera when presented from camera-first flow
      if let dismiss = onDismiss {
        Button {
          dismiss()
        } label: {
          Label("Scan", systemImage: "camera.viewfinder")
            .labelStyle(.iconOnly)
            .foregroundStyle(selectedTheme.accentColor)
            .frame(width: 44, height: 44)
        }
        .buttonStyle(.borderless)
      } else if DataScannerViewController.isSupported {
        // Legacy: show receipt scanner button when not in camera-first flow
        Button {
          showReceiptScanner = true
        } label: {
          Label("Scan Receipt", systemImage: "camera.viewfinder")
            .labelStyle(.iconOnly)
            .foregroundStyle(selectedTheme.accentColor)
            .frame(width: 44, height: 44)
        }
        .buttonStyle(.borderless)
      }

      Button {
        showThemePicker = true
      } label: {
          Label("Home", systemImage: "paintpalette.fill")
                             .labelStyle(.iconOnly)
                    .foregroundStyle(selectedTheme.accentColor)
                    .frame(width: 44, height: 44)
      }
      .buttonStyle(.borderless)
    }
  }

  // MARK: - Calculation Display (adapts to scanner mode)
  private var calculationDisplayCard: some View {
    Group {
      if isInScanningMode {
        // Scanning mode: show scanner-specific content in the card
        scannerDisplayCard
      } else {
        // Normal calculator mode
        normalCalculatorCard
              .padding(.top)
      }
    }
  }

  // MARK: - Scanner Display Card (for collapsed sheet over camera)

  private var scannerDisplayCard: some View {
    VStack(spacing: 12) {
      // Check for permission request first
      if case .needsPermission(let onRequestPermission, let onManualEntry) = scannerMode {
        permissionRequestContent(onRequestPermission: onRequestPermission, onManualEntry: onManualEntry)
      } else {
        // Normal scanning states
        switch scannerMode.scanState {
        case .scanning, .none:
          scanningStateContent

        case .detected(let amount), .confirming(let amount):
          let isConfirming = if case .confirming = scannerMode.scanState { true } else { false }
          detectedStateContent(amount: amount, isConfirming: isConfirming)
        }
      }
    }
    .padding(20)
    // Force re-render when scan state or progress changes
    .id(scannerStateIdentifier)
    .animation(.easeInOut(duration: 0.2), value: scannerMode.scanState)
    .onAppear {
      startCursorBlink()
    }
  }

  // MARK: - Permission Request Content

  private func permissionRequestContent(onRequestPermission: @escaping () -> Void, onManualEntry: @escaping () -> Void) -> some View {
    VStack(spacing: 12) {
      Image(systemName: "camera.fill")
        .font(.system(size: 32))
        .foregroundStyle(selectedTheme.accentColor)

      Text("Camera Access Required")
        .font(.system(size: 17, weight: .semibold, design: .rounded))
        .foregroundStyle(.primary)

      Text("Enable camera to scan receipts with AI")
        .font(.system(size: 14, weight: .regular, design: .rounded))
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)

      Button {
        onRequestPermission()
      } label: {
        Text("Enable Camera")
          .font(.system(size: 17, weight: .semibold, design: .rounded))
          .foregroundStyle(.white)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 14)
          .background(selectedTheme.accentColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      }

      Button {
        onManualEntry()
      } label: {
        HStack(spacing: 6) {
          Image(systemName: "keyboard")
            .font(.system(size: 14))
          Text("Enter manually")
            .font(.system(size: 15, weight: .medium, design: .rounded))
        }
        .foregroundStyle(.secondary)
        .padding(.top, 4)
      }
      .buttonStyle(.plain)
    }
  }

  /// Unique identifier for scanner state to force view updates
  /// NOTE: Progress is NOT included here - only state transitions should change the ID
  /// Progress updates should animate the progress bar, not recreate the entire view
  private var scannerStateIdentifier: String {
    if scannerMode.isNeedsPermission {
      return "permission"
    }
    switch scannerMode.scanState {
    case .scanning:
      return "scanning"
    case .detected(let amount), .confirming(let amount):
      return "amount-\(amount)"
    case .none:
      return "none"
    }
  }

  private var scanningStateContent: some View {
    VStack(spacing: 12) {
      // Scanning hint
      HStack(spacing: 8) {
        Image(systemName: "viewfinder")
          .font(.system(size: 20))
          .foregroundStyle(selectedTheme.accentColor)
        Text("Point camera at your receipt")
          .font(.system(size: 17, weight: .medium, design: .rounded))
          .foregroundStyle(.secondary)
      }
      .padding(.vertical, 8)

      // Timeout hint
      if scannerMode.showTimeoutHint {
        Text("Having trouble? Try moving closer or tap Enter manually")
          .font(.system(size: 14, weight: .regular, design: .rounded))
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
          .transition(.opacity.combined(with: .scale(scale: 0.95)))
      }

      // Manual entry button
      if case .active(_, _, _, _, _, let onManualEntry) = scannerMode {
        Button {
          onManualEntry()
        } label: {
          HStack(spacing: 6) {
            Image(systemName: "keyboard")
              .font(.system(size: 14))
            Text("Enter manually")
              .font(.system(size: 15, weight: .medium, design: .rounded))
          }
          .foregroundStyle(.secondary)
          .padding(.top, 4)
        }
        .buttonStyle(.plain)
      }
    }
  }

  private func detectedStateContent(amount: Double, isConfirming: Bool) -> some View {
    VStack(spacing: 12) {
      // Bill amount with confirmation indicator
      HStack {
        Text("Bill")
          .font(.system(size: 16, weight: .medium, design: .rounded))
          .foregroundStyle(.secondary)
        Spacer()
        HStack(spacing: 8) {
          if isConfirming {
            Image(systemName: "checkmark.circle.fill")
              .font(.system(size: 20))
              .foregroundStyle(.green)
              .transition(.scale.combined(with: .opacity))
          }
          Text(amount.asCurrencyCompact)
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .foregroundStyle(isConfirming ? .green : .primary)
            .blur(radius: isConfirming ? 0 : 3)
        }
      }

      // Confirmation progress bar (only during confirming state)
      if isConfirming {
        ConfirmationProgressBar(
          progress: scannerMode.confirmationProgress,
          accentColor: selectedTheme.accentColor
        )
        .transition(.opacity.combined(with: .move(edge: .top)))
      }

      Divider()

      // Use This Amount button
      if case .active(_, _, _, let onUseAmount, _, _) = scannerMode {
        Button {
          onUseAmount()
        } label: {
          Text("Use This Amount")
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(selectedTheme.accentColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
      }

      // Not right? and Enter manually buttons
      HStack {
        if case .active(_, _, _, _, let onNotRight, _) = scannerMode {
          Button {
            onNotRight()
          } label: {
            Text("Not right?")
              .font(.system(size: 14, weight: .medium, design: .rounded))
              .foregroundStyle(selectedTheme.accentColor)
          }
          .buttonStyle(.plain)
        }

        Spacer()

        if case .active(_, _, _, _, _, let onManualEntry) = scannerMode {
          Button {
            onManualEntry()
          } label: {
            HStack(spacing: 6) {
              Image(systemName: "keyboard")
                .font(.system(size: 14))
              Text("Enter manually")
                .font(.system(size: 15, weight: .medium, design: .rounded))
            }
            .foregroundStyle(.secondary)
          }
          .buttonStyle(.plain)
        }
      }
      .padding(.top, 4)
    }
    .animation(.easeOut(duration: 0.4), value: isConfirming)
  }

  // MARK: - Normal Calculator Card (Vertical Receipt Style)
  private var normalCalculatorCard: some View {
    GeometryReader { geo in
      let height = geo.size.height
      // Use larger base height when showing per-person line to fit all content
      let baseHeight: CGFloat = numberOfPeople > 1 ? 300 : 220
      let scale = min(max(height / baseHeight, 0.5), 1.3)
      let amountSize = 36 * scale
      let totalSize = 44 * scale
      let labelSize = 16 * scale
      let cursorHeight = 32 * scale
      let verticalPadding = 6 * scale

      VStack(spacing: 0) {
        // Header with dismiss button (when in sheet mode over camera)
        if isSheetOverCamera, let dismiss = onDismiss {
          HStack {
            Text("tippr.")
              .font(.system(size: 24 * scale, weight: .bold, design: .rounded))
              .foregroundStyle(selectedTheme.primaryTextColor(for: colorScheme))
            Spacer()
            Button {
              dismiss()
            } label: {
              Label("Back to Scan", systemImage: "camera.viewfinder")
                .labelStyle(.iconOnly)
                .foregroundStyle(selectedTheme.accentColor)
                .frame(width: 36, height: 36)
            }
            .buttonStyle(.borderless)

            Button {
              showThemePicker = true
            } label: {
              Label("Theme", systemImage: "paintpalette.fill")
                .labelStyle(.iconOnly)
                .foregroundStyle(selectedTheme.accentColor)
                .frame(width: 36, height: 36)
            }
            .buttonStyle(.borderless)
          }
          .padding(.bottom, 8)
        }

        // Bill row
        HStack {
          Text("Bill")
            .font(.system(size: labelSize, weight: .medium, design: .rounded))
            .foregroundStyle(editingField == .bill ? selectedTheme.secondaryTextColor(for: colorScheme) : selectedTheme.tertiaryTextColor(for: colorScheme))
          Spacer()
          Text("$\(displayBillAmount)")
            .font(.system(size: amountSize, weight: .bold, design: .rounded))
            .foregroundStyle(editingField == .bill ? selectedTheme.primaryTextColor(for: colorScheme) : selectedTheme.secondaryTextColor(for: colorScheme))
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .contentTransition(.numericText())
          if editingField == .bill {
            Rectangle()
              .fill(selectedTheme.accentColor)
              .frame(width: 2, height: cursorHeight)
              .opacity(cursorVisible ? 1 : 0)
              .matchedGeometryEffect(id: "cursor", in: cursorAnimation)
          }
        }
        .padding(.vertical, verticalPadding)
        .contentShape(Rectangle())
        .onTapGesture {
          withAnimation(.tippr) {
            editingField = .bill
          }
        }
        .contextMenu {
          Button {
            UIPasteboard.general.string = displayBillAmount
          } label: {
            Label("Copy Bill", systemImage: "doc.on.doc")
          }
        }

        // Tip row
        HStack {
          Text("Tip")
            .font(.system(size: labelSize, weight: .medium, design: .rounded))
            .foregroundStyle(
              editingField == .tip && useCustomTipAmount ? selectedTheme.secondaryTextColor(for: colorScheme) : selectedTheme.tertiaryTextColor(for: colorScheme)
            )
          Spacer()
          Text("+")
            .font(.system(size: amountSize, weight: .bold, design: .rounded))
            .foregroundStyle(selectedTheme.tertiaryTextColor(for: colorScheme))
          if useCustomTipAmount {
            Text("$\(displayCustomTipAmount)")
              .font(.system(size: amountSize, weight: .bold, design: .rounded))
              .foregroundStyle(editingField == .tip ? selectedTheme.accentColor : selectedTheme.accentColor.opacity(0.6))
              .minimumScaleFactor(0.5)
              .lineLimit(1)
              .contentTransition(.numericText())
              .animation(
                isSliderDragging ? nil : .default,
                value: tipAmount)
          } else {
            Text(tipAmount.asCurrencyCompact)
              .font(.system(size: amountSize, weight: .bold, design: .rounded))
              .foregroundStyle(selectedTheme.accentColor.opacity(0.8))
              .minimumScaleFactor(0.5)
              .lineLimit(1)
              .contentTransition(.numericText())
              .animation(
                isSliderDragging ? nil : .default,
                value: tipAmount)
          }
          if editingField == .tip && useCustomTipAmount {
            Rectangle()
              .fill(selectedTheme.accentColor)
              .frame(width: 2, height: cursorHeight)
              .opacity(cursorVisible ? 1 : 0)
              .matchedGeometryEffect(id: "cursor", in: cursorAnimation)
          }
        }
        .padding(.vertical, verticalPadding)
        .contentShape(Rectangle())
        .onTapGesture {
          withAnimation(.tippr) {
            if !useCustomTipAmount {
              // Convert current percentage tip to custom amount
              let currentTip = tipAmount
              customTipAmount = currentTip > 0 ? currentTip.formattedAsIntOrDecimal : ""
              useCustomTipAmount = true
            }
            editingField = .tip
          }
        }
        .contextMenu {
          Button {
            UIPasteboard.general.string =
              useCustomTipAmount ? displayCustomTipAmount : tipAmount.asNumberCompact
          } label: {
            Label("Copy Tip", systemImage: "doc.on.doc")
          }
        }

        // Divider line
        Rectangle()
          .fill(selectedTheme.dividerColor(for: colorScheme))
          .frame(height: 2)
          .padding(.vertical, 8 * scale)

        // Total row
        HStack {
          Text("Total")
            .font(.system(size: labelSize, weight: .semibold, design: .rounded))
            .foregroundStyle(selectedTheme.secondaryTextColor(for: colorScheme))
          Spacer()
          Text(totalAmount.asCurrencyCompact)
            .font(.system(size: totalSize, weight: .heavy, design: .rounded))
            .foregroundStyle(selectedTheme.primaryTextColor(for: colorScheme))
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .contentTransition(.numericText())
            .animation(
              isSliderDragging ? nil : .default,
              value: tipAmount)
        }
        .padding(.vertical, verticalPadding)
        .contextMenu {
          Button {
            UIPasteboard.general.string = totalAmount.asNumberCompact
          } label: {
            Label("Copy Total", systemImage: "doc.on.doc")
          }
        }

        // Split section (only show when splitting)
        if numberOfPeople > 1 {
          Rectangle()
            .fill(selectedTheme.dividerColor(for: colorScheme))
            .frame(height: 1)
            .padding(.vertical, 4 * scale)

          HStack {
            Text("Per Person")
              .font(.system(size: labelSize, weight: .medium, design: .rounded))
              .foregroundStyle(selectedTheme.secondaryTextColor(for: colorScheme))
            Spacer()
            Text(splitAmount.asCurrencyCompact)
              .font(.system(size: amountSize, weight: .bold, design: .rounded))
              .foregroundStyle(selectedTheme.accentColor)
              .minimumScaleFactor(0.5)
              .lineLimit(1)
              .contentTransition(.numericText())
          }
          .padding(.vertical, verticalPadding)
          .contextMenu {
            Button {
              UIPasteboard.general.string = splitAmount.asNumberCompact
            } label: {
              Label("Copy Per Person", systemImage: "doc.on.doc")
            }
          }
        } else {
            Spacer()
        }

        // Split controls
        HStack(spacing: 10 * scale) {
          Button {
            if numberOfPeople > 1 {
              withAnimation(.tippr) {
                numberOfPeople -= 1
              }
            }
          } label: {
            Image(systemName: "minus")
              .font(.system(size: 14 * scale, weight: .bold))
              .foregroundStyle(numberOfPeople > 1 ? selectedTheme.accentColor : selectedTheme.tertiaryTextColor(for: colorScheme))
              .frame(width: 28 * scale, height: 28 * scale)
              .background {
                Circle()
                  .fill(selectedTheme.buttonBackgroundColor(for: colorScheme))
              }
          }
          .buttonStyle(.plain)
          .disabled(numberOfPeople <= 1)

          HStack(spacing: 3 * scale) {
            Image(systemName: "person.fill")
              .font(.system(size: 10 * scale))
              .foregroundStyle(selectedTheme.tertiaryTextColor(for: colorScheme))
            Text("\(numberOfPeople)")
              .font(.system(size: 14 * scale, weight: .semibold, design: .rounded))
              .foregroundStyle(selectedTheme.primaryTextColor(for: colorScheme))
              .contentTransition(.numericText())
          }
          .frame(minWidth: 40 * scale)

          Button {
            if numberOfPeople < 99 {
              withAnimation(.tippr) {
                numberOfPeople += 1
              }
            }
          } label: {
            Image(systemName: "plus")
              .font(.system(size: 14 * scale, weight: .bold))
              .foregroundStyle(numberOfPeople < 99 ? selectedTheme.accentColor : selectedTheme.tertiaryTextColor(for: colorScheme))
              .frame(width: 28 * scale, height: 28 * scale)
              .background {
                Circle()
                  .fill(selectedTheme.buttonBackgroundColor(for: colorScheme))
              }
          }
          .buttonStyle(.plain)
          .disabled(numberOfPeople >= 99)
        }
        .padding(.top, 2 * scale)

        Spacer()
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 8)
    }
    .background {
      RoundedRectangle(cornerRadius: 20, style: .continuous)
        .fill(selectedTheme.cardBackgroundColor(for: colorScheme))
        .overlay {
          RoundedRectangle(cornerRadius: 20, style: .continuous)
            .stroke(selectedTheme.cardBorderColor(for: colorScheme), lineWidth: 1)
        }
    }
    .onAppear {
      startCursorBlink()
    }
  }

  // MARK: - Tip Control Card
  private var tipControlCard: some View {
    VStack(spacing: 10) {
      // Toggle between percentage and custom amount
      Picker("", selection: $useCustomTipAmount) {
        Text("Percentage").tag(false)
        Text("Custom $").tag(true)
      }
      .pickerStyle(.segmented)
      .colorScheme(selectedTheme.isLightAppearance(for: colorScheme) ? .light : .dark)

      if useCustomTipAmount {
        // Custom tip hint
        Text("Enter a fixed tip above.")
          .font(.system(size: 14, weight: .medium, design: .rounded))
          .foregroundStyle(selectedTheme.tertiaryTextColor(for: colorScheme))
          .frame(maxWidth: .infinity, minHeight: 31)
      } else {
        // Percentage display and slider
        HStack(spacing: 0) {
          Slider(value: $tipPercentage, in: 0...100, step: 1) { editing in
            isSliderDragging = editing
          }
          .tint(selectedTheme.accentColor)

          if tipPercentage >= 100 {
            Text("🤑")
              .font(.system(size: 24))
              .frame(width: 30, alignment: .trailing)
              .transition(.scale.combined(with: .opacity))
          } else if tipPercentage <= 0 {
            Text("😔")
              .font(.system(size: 24))
              .frame(width: 30, alignment: .trailing)
          } else {
            Text("\(Int(tipPercentage))%")
              .font(.system(size: 24, weight: .bold, design: .rounded))
              .foregroundStyle(selectedTheme.accentColor)
              .frame(width: 60, alignment: .trailing)
              .contentTransition(.numericText())
          }
        }
      }

      // Quick presets (long-press to edit) - always visible
      HStack(spacing: 6) {
        ForEach(Array(tipPresets.enumerated()), id: \.element.id) { index, preset in
          let isSelected = isPresetSelected(preset)
          Button {
            isSliderDragging = false
            withAnimation(.tippr) {
              selectPreset(preset)
            }
          } label: {
            Text(preset.label)
              .font(.system(size: 13, weight: .semibold, design: .rounded))
              .foregroundStyle(isSelected ? .white : selectedTheme.secondaryTextColor(for: colorScheme))
              .frame(maxWidth: .infinity)
              .padding(.vertical, 12)
              .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                  .fill(isSelected ? selectedTheme.accentColor : selectedTheme.buttonBackgroundColor(for: colorScheme))
              }
          }
          .buttonStyle(.plain)
          .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5)
              .onEnded { _ in
                editingPreset = preset
              }
          )
        }
      }
    }
    .padding(12)
    .background {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .fill(selectedTheme.cardBackgroundColor(for: colorScheme))
        .overlay {
          RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(selectedTheme.cardBorderColor(for: colorScheme), lineWidth: 1)
        }
    }
  }

  // MARK: - Numpad
  private var numpadView: some View {
    VStack(spacing: 6) {
      HStack(spacing: 6) {
        numpadButton("1")
        numpadButton("2")
        numpadButton("3")
      }
      HStack(spacing: 6) {
        numpadButton("4")
        numpadButton("5")
        numpadButton("6")
      }
      HStack(spacing: 6) {
        numpadButton("7")
        numpadButton("8")
        numpadButton("9")
      }
      HStack(spacing: 6) {
        decimalOrClearButton
        numpadButton("0")
        backspaceButton
      }
    }
  }

  private func numpadButton(_ digit: String) -> some View {
    Button {
      isSliderDragging = false
      appendDigit(digit)
    } label: {
      Text(digit)
        .font(.system(size: 24, weight: .semibold, design: .rounded))
        .foregroundStyle(selectedTheme.primaryTextColor(for: colorScheme))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(selectedTheme.buttonBackgroundColor(for: colorScheme))
        }
    }
    .buttonStyle(.plain)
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
            .font(.system(size: 24, weight: .semibold, design: .rounded))
        } else {
          Text(".")
            .font(.system(size: 28, weight: .bold, design: .rounded))
        }
      }
      .foregroundStyle(hasDecimal ? .orange : selectedTheme.primaryTextColor(for: colorScheme))
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .fill(hasDecimal ? Color.orange.opacity(0.15) : selectedTheme.buttonBackgroundColor(for: colorScheme))
      }
    }
    .buttonStyle(.plain)
  }

  private var backspaceButton: some View {
    Button {
      deleteLastDigit()
    } label: {
      Image(systemName: "delete.left.fill")
        .font(.system(size: 20, weight: .medium))
        .foregroundStyle(selectedTheme.primaryTextColor(for: colorScheme))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color.orange.opacity(0.3))
        }
    }
    .buttonStyle(.plain)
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
    withAnimation(.spring(response: 0.3, dampingFraction: 0.8, blendDuration: 2)) {
      switch editingField {
      case .bill:
        billAmountString = value
      case .tip:
        customTipAmount = value
      }
    }
  }

  private func clearCurrentField() {
    updateCurrentString("")
  }

  private func clearAll() {
    withAnimation(.tippr) {
      billAmountString = ""
      customTipAmount = ""
      tipPercentage = 18
      useCustomTipAmount = false
      editingField = .bill
    }
  }

  // MARK: - Preset Helpers
  private func isPresetSelected(_ preset: ConfigurableTipPreset) -> Bool {
    if useCustomTipAmount { return false }
    return preset.type == .percentage && Int(preset.value) == Int(tipPercentage)
  }

  private func selectPreset(_ preset: ConfigurableTipPreset) {
    switch preset.type {
    case .percentage:
      tipPercentage = preset.value
      useCustomTipAmount = false
    case .fixed:
      customTipAmount = preset.value.formattedAsIntOrDecimal
      useCustomTipAmount = true
    }
    // Persist the selected preset
    TipDataManager.shared.saveLastPreset(type: preset.type, value: preset.value)
  }

  private func savePreset(_ preset: ConfigurableTipPreset, at index: Int) {
    var updatedPreset = preset
    updatedPreset.id = index
    tipPresets[index] = updatedPreset
    TipDataManager.shared.tipPresets = tipPresets
    WidgetCenter.shared.reloadAllTimelines()
  }

  // MARK: - Save to Shared Data
  private func saveToSharedData() {
    TipDataManager.shared.billAmount = billAmount
    TipDataManager.shared.selectedTipPercentage = Int(tipPercentage)
    WidgetCenter.shared.reloadAllTimelines()
  }
}

// MARK: - Preset Editor Sheet
struct PresetEditorSheet: View {
  @Environment(\.colorScheme) private var colorScheme
  @State private var presetType: TipPresetType
  @State private var presetValue: String
  @FocusState private var isValueFocused: Bool
  let presetId: Int
  let theme: ColorTheme
  let onUpdate: (ConfigurableTipPreset) -> Void
  let onDismiss: () -> Void

  init(
    preset: ConfigurableTipPreset,
    theme: ColorTheme,
    onUpdate: @escaping (ConfigurableTipPreset) -> Void,
    onDismiss: @escaping () -> Void
  ) {
    self.presetId = preset.id
    self.theme = theme
    self._presetType = State(initialValue: preset.type)
    self._presetValue = State(
      initialValue: preset.value.isWholeNumber
        ? String(Int(preset.value))
        : String(format: "%.1f", preset.value))
    self.onUpdate = onUpdate
    self.onDismiss = onDismiss
  }

  private var currentPreset: ConfigurableTipPreset {
    ConfigurableTipPreset(
      id: presetId,
      type: presetType,
      value: Double(presetValue) ?? 0
    )
  }

  var body: some View {
    NavigationStack {
      VStack(spacing: 24) {
        // Live button preview
        Text(currentPreset.label)
          .font(.system(size: 18, weight: .bold, design: .rounded))
          .foregroundStyle(.white)
          .frame(width: 80, height: 44)
          .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .fill(theme.accentColor)
          }
          .animation(.spring(response: 0.2), value: currentPreset.label)

        // Type picker
        Picker("Type", selection: $presetType) {
          Text("Percentage (%)").tag(TipPresetType.percentage)
          Text("Fixed Amount ($)").tag(TipPresetType.fixed)
        }
        .pickerStyle(.segmented)

        // Value input
        HStack {
          Text(presetType == .percentage ? "%" : "$")
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .foregroundStyle(theme.accentColor)
            .frame(width: 40)

          TextField("0", text: $presetValue)
            .font(.system(size: 40, weight: .bold, design: .rounded))
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.center)
            .focused($isValueFocused)
        }
        .padding()
        .background(theme.cardBackgroundColor(for: colorScheme))
        .cornerRadius(12)
        .overlay {
          RoundedRectangle(cornerRadius: 12)
            .stroke(theme.cardBorderColor(for: colorScheme), lineWidth: 1)
        }

        Spacer()
      }
      .padding()
      .navigationTitle("Edit Preset")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") {
            onDismiss()
          }
          .fontWeight(.semibold)
          .foregroundStyle(theme.accentColor)
        }
      }
      .onChange(of: presetType) { _, _ in
        onUpdate(currentPreset)
      }
      .onChange(of: presetValue) { _, _ in
        onUpdate(currentPreset)
      }
      .onAppear {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
          isValueFocused = true
        }
      }
    }
  }
}

// MARK: - Theme Picker Sheet
struct ThemePickerSheet: View {
  @Binding var selectedTheme: ColorTheme
  let onDismiss: () -> Void

  private let columns = [
    GridItem(.flexible()),
    GridItem(.flexible()),
    GridItem(.flexible()),
  ]

  var body: some View {
    NavigationStack {
      VStack(spacing: 20) {
        LazyVGrid(columns: columns, spacing: 8) {
          ForEach(ColorTheme.allCases) { theme in
            let isSelected = selectedTheme == theme
            Button {
                selectedTheme = theme
                // Save immediately and sync widget
                TipDataManager.shared.colorTheme = theme
                WidgetCenter.shared.reloadAllTimelines()
            } label: {
              VStack(spacing: 8) {
                themeIcon(for: theme, isSelected: isSelected)

                Text(theme.displayName)
                  .font(.system(size: 14, weight: .medium, design: .rounded))
                  .foregroundStyle(isSelected ? theme.accentColor : .primary)
              }
              .padding(.vertical, 12)
              .frame(maxWidth: .infinity)
              .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                  .fill(isSelected ? theme.accentColor.opacity(0.15) : Color(.systemGray6))
              }
            }
            .buttonStyle(.plain)
          }
        }
        .padding(.top, 32)
        .padding(.horizontal)
      }
      .navigationTitle("Color Theme")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") {
            onDismiss()
          }
          .fontWeight(.semibold)
        }
      }
    }
  }

  @ViewBuilder
  private func themeIcon(for theme: ColorTheme, isSelected: Bool) -> some View {
    switch theme {
    case .defaultTheme:
      // Half light, half dark circle to represent system theme
      ZStack {
        Circle()
          .fill(LinearGradient(
            colors: [Color(red: 0.95, green: 0.95, blue: 0.97), Color(red: 0.15, green: 0.15, blue: 0.20)],
            startPoint: .leading,
            endPoint: .trailing
          ))
          .frame(width: 50, height: 50)
        Circle()
          .strokeBorder(Color.gray.opacity(0.3), lineWidth: 1)
          .frame(width: 50, height: 50)
        if isSelected {
          Image(systemName: "checkmark")
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(.green)
        } else {
          Image(systemName: "circle.lefthalf.filled")
            .font(.system(size: 22, weight: .medium))
            .foregroundStyle(.gray)
        }
      }
      .shadow(color: Color.gray.opacity(0.3), radius: isSelected ? 8 : 0)
    default:
      Circle()
        .fill(theme.accentColor)
        .frame(width: 50, height: 50)
        .overlay {
          if isSelected {
            Image(systemName: "checkmark")
              .font(.system(size: 20, weight: .bold))
              .foregroundStyle(.white)
          }
        }
        .shadow(color: theme.accentColor.opacity(0.4), radius: isSelected ? 8 : 0)
    }
  }
}

// MARK: - Compact Currency Formatter
extension Double {
  var asCurrencyCompact: String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.locale = Locale.current

    // Remove decimals for whole numbers
    if isWholeNumber {
      formatter.minimumFractionDigits = 0
      formatter.maximumFractionDigits = 0
    }

    return formatter.string(from: NSNumber(value: self)) ?? "$0"
  }

  var asNumberCompact: String {
    formattedAsIntOrDecimal
  }
}

#Preview("Default (Dark)") {
  ContentView(scannerMode: .disabled)
    .environmentObject(WidgetLaunchData())
}

#Preview("Default (Light)") {
  ContentView(scannerMode: .disabled)
    .environmentObject(WidgetLaunchData())
    .preferredColorScheme(.light)
}

#Preview("Mint Theme") {
  ContentView(scannerMode: .disabled)
    .environmentObject(WidgetLaunchData())
    .onAppear {
      TipDataManager.shared.colorTheme = .green
    }
}

#Preview("Ocean Theme") {
  ContentView(scannerMode: .disabled)
    .environmentObject(WidgetLaunchData())
    .onAppear {
      TipDataManager.shared.colorTheme = .blue
    }
}

#Preview("Lavender Theme") {
  ContentView(scannerMode: .disabled)
    .environmentObject(WidgetLaunchData())
    .onAppear {
      TipDataManager.shared.colorTheme = .purple
    }
}

#Preview("Sunset Theme") {
  ContentView(scannerMode: .disabled)
    .environmentObject(WidgetLaunchData())
    .onAppear {
      TipDataManager.shared.colorTheme = .orange
    }
}

#Preview("Rose Theme") {
  ContentView(scannerMode: .disabled)
    .environmentObject(WidgetLaunchData())
    .onAppear {
      TipDataManager.shared.colorTheme = .pink
    }
}

#Preview("Teal Theme") {
  ContentView(scannerMode: .disabled)
    .environmentObject(WidgetLaunchData())
    .onAppear {
      TipDataManager.shared.colorTheme = .teal
    }
}

#Preview("Blush Theme") {
  ContentView(scannerMode: .disabled)
    .environmentObject(WidgetLaunchData())
    .onAppear {
      TipDataManager.shared.colorTheme = .blush
    }
}
