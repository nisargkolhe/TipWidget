//
//  ContentView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import SwiftUI
import WidgetKit

struct ContentView: View {
    @State private var billAmountText: String = ""
    @State private var selectedTipPercentage: Int = 18
    @State private var splitCount: Int = 1
    @FocusState private var isInputFocused: Bool

    private var billAmount: Double {
        Double(billAmountText.filter { $0.isNumber || $0 == "." }) ?? 0
    }

    private var calculation: TipCalculation {
        TipCalculation(
            billAmount: billAmount,
            tipPercentage: selectedTipPercentage,
            splitCount: splitCount
        )
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background gradient
                LinearGradient(
                    colors: [
                        Color(red: 0.1, green: 0.1, blue: 0.2),
                        Color(red: 0.05, green: 0.05, blue: 0.15)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                // Decorative blur circles
                Circle()
                    .fill(Color.blue.opacity(0.3))
                    .frame(width: 300, height: 300)
                    .blur(radius: 100)
                    .offset(x: -100, y: -200)

                Circle()
                    .fill(Color.purple.opacity(0.3))
                    .frame(width: 250, height: 250)
                    .blur(radius: 80)
                    .offset(x: 150, y: 100)

                Circle()
                    .fill(Color.teal.opacity(0.2))
                    .frame(width: 200, height: 200)
                    .blur(radius: 60)
                    .offset(x: -50, y: 300)

                ScrollView {
                    VStack(spacing: 24) {
                        // Header
                        Text("Tip Calculator")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.top, 20)

                        // MARK: - Bill Amount Input (HUGE)
                        billInputCard

                        // MARK: - Live Tip Previews
                        tipPreviewsCard

                        // MARK: - Split Bill Section
                        splitBillCard

                        // MARK: - Total Summary
                        totalSummaryCard

                        Spacer(minLength: 100)
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
        .onTapGesture {
            isInputFocused = false
        }
        .onChange(of: billAmount) { _, newValue in
            saveToSharedData()
        }
        .onChange(of: selectedTipPercentage) { _, newValue in
            saveToSharedData()
        }
        .onChange(of: splitCount) { _, newValue in
            saveToSharedData()
        }
    }

    // MARK: - Bill Input Card
    private var billInputCard: some View {
        VStack(spacing: 16) {
            Text("Bill Amount")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))

            HStack(alignment: .center, spacing: 4) {
                Text("$")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                TextField("0", text: $billAmountText)
                    .font(.system(size: 72, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .focused($isInputFocused)
                    .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        }
        .padding(24)
        .background {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.3), .white.opacity(0.1)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
        }
        .glassBackgroundEffect()
    }

    // MARK: - Tip Previews Card
    private var tipPreviewsCard: some View {
        VStack(spacing: 16) {
            Text("Select Tip")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))

            HStack(spacing: 12) {
                ForEach(tipPresets) { preset in
                    TipPresetButton(
                        preset: preset,
                        tipAmount: billAmount * preset.decimal,
                        isSelected: selectedTipPercentage == preset.percentage,
                        action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                selectedTipPercentage = preset.percentage
                            }
                        }
                    )
                }
            }
        }
        .padding(24)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.2), .white.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
        }
        .glassBackgroundEffect()
    }

    // MARK: - Split Bill Card
    private var splitBillCard: some View {
        VStack(spacing: 16) {
            Text("Split Bill")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))

            HStack(spacing: 24) {
                // Decrease button
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        if splitCount > 1 {
                            splitCount -= 1
                        }
                    }
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background {
                            Circle()
                                .fill(.ultraThinMaterial)
                                .overlay {
                                    Circle()
                                        .stroke(.white.opacity(0.2), lineWidth: 1)
                                }
                        }
                }
                .disabled(splitCount <= 1)
                .opacity(splitCount <= 1 ? 0.5 : 1)

                // Person count
                VStack(spacing: 4) {
                    Text("\(splitCount)")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())

                    Text(splitCount == 1 ? "person" : "people")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .frame(minWidth: 100)

                // Increase button
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        splitCount += 1
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background {
                            Circle()
                                .fill(.ultraThinMaterial)
                                .overlay {
                                    Circle()
                                        .stroke(.white.opacity(0.2), lineWidth: 1)
                                }
                        }
                }
            }
            .padding(.vertical, 8)
        }
        .padding(24)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.2), .white.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
        }
        .glassBackgroundEffect()
    }

    // MARK: - Total Summary Card
    private var totalSummaryCard: some View {
        VStack(spacing: 20) {
            // Per person (if splitting)
            if splitCount > 1 {
                VStack(spacing: 8) {
                    Text("Per Person")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))

                    Text(calculation.perPersonAmount.asCurrency)
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())

                    Text("(includes \(calculation.perPersonTip.asCurrency) tip)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .padding(.bottom, 8)

                Divider()
                    .background(.white.opacity(0.2))
            }

            // Total breakdown
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tip Amount")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                    Text(calculation.tipAmount.asCurrency)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.green)
                        .contentTransition(.numericText())
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("Total")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                    Text(calculation.totalAmount.asCurrency)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                }
            }
        }
        .padding(28)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.blue.opacity(0.3),
                            Color.purple.opacity(0.2)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(.ultraThinMaterial)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.4), .white.opacity(0.1)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                }
        }
        .glassBackgroundEffect()
    }

    // MARK: - Save to Shared Data
    private func saveToSharedData() {
        TipDataManager.shared.billAmount = billAmount
        TipDataManager.shared.selectedTipPercentage = selectedTipPercentage
        TipDataManager.shared.splitCount = splitCount
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - Tip Preset Button
struct TipPresetButton: View {
    let preset: TipPreset
    let tipAmount: Double
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(preset.label)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.8))

                Text(tipAmount.asCurrency)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(isSelected ? .white.opacity(0.9) : .white.opacity(0.5))
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isSelected ?
                          AnyShapeStyle(LinearGradient(
                            colors: [Color.blue, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                          )) :
                          AnyShapeStyle(Color.white.opacity(0.1))
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(
                                isSelected ? Color.white.opacity(0.4) : Color.white.opacity(0.15),
                                lineWidth: isSelected ? 2 : 1
                            )
                    }
            }
            .scaleEffect(isSelected ? 1.02 : 1.0)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

// MARK: - Glass Background Effect (iOS 26)
extension View {
    @ViewBuilder
    func glassBackgroundEffect() -> some View {
        // Glass effect will be applied on iOS 26+
        // For now, the ultraThinMaterial provides a similar glassmorphism look
        self
    }
}

#Preview {
    ContentView()
}
