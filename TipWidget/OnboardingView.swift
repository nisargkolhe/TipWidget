//
//  OnboardingView.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-15.
//

import SwiftUI

struct OnboardingView: View {
  @Environment(\.colorScheme) private var colorScheme
  @Binding var isPresented: Bool
  @State private var currentPage = 0

  private let pages: [OnboardingPage] = [
    OnboardingPage(
      title: "Welcome to tippr",
      subtitle: "Calculate tips quickly and easily",
      systemImage: "dollarsign.circle.fill",
      description: "tippr helps you calculate tips in seconds. Enter your bill amount, select a tip percentage, and see your total instantly.",
      color: .green
    ),
    OnboardingPage(
      title: "Add the Widget",
      subtitle: "Quick access from your home screen",
      systemImage: "square.grid.2x2.fill",
      description: "Long-press on your home screen, tap the + button in the top corner, search for \"tippr\", and add the large widget for a full calculator experience.",
      color: .blue
    ),
    OnboardingPage(
      title: "Customize Presets",
      subtitle: "Set your favorite tip amounts",
      systemImage: "slider.horizontal.3",
      description: "Long-press any tip preset button to customize it. Choose between percentage or fixed dollar amounts to match your tipping style.",
      color: .orange
    ),
    OnboardingPage(
      title: "Choose Your Theme",
      subtitle: "Make it yours",
      systemImage: "paintpalette.fill",
      description: "Tap the palette icon in the top right to choose from 9 beautiful color themes. Your theme syncs to the widget too!",
      color: .purple
    )
  ]

  var body: some View {
    ZStack {
      // Background
      LinearGradient(
        colors: [
          pages[currentPage].color.opacity(colorScheme == .dark ? 0.3 : 0.15),
          Color(UIColor.systemBackground)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
      .ignoresSafeArea()

      VStack(spacing: 0) {
        // Skip button
        HStack {
          Spacer()
          Button("Skip") {
            completeOnboarding()
          }
          .font(.system(size: 16, weight: .medium))
          .foregroundStyle(.secondary)
          .padding()
        }

        // Page content
        TabView(selection: $currentPage) {
          ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
            OnboardingPageView(page: page)
              .tag(index)
          }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .animation(.easeInOut, value: currentPage)

        // Page indicator and button
        VStack(spacing: 24) {
          // Page dots
          HStack(spacing: 8) {
            ForEach(0..<pages.count, id: \.self) { index in
              Circle()
                .fill(index == currentPage ? pages[currentPage].color : Color.secondary.opacity(0.3))
                .frame(width: index == currentPage ? 10 : 8, height: index == currentPage ? 10 : 8)
                .animation(.spring(response: 0.3), value: currentPage)
            }
          }

          // Continue / Get Started button
          Button {
            if currentPage < pages.count - 1 {
              withAnimation {
                currentPage += 1
              }
            } else {
              completeOnboarding()
            }
          } label: {
            Text(currentPage < pages.count - 1 ? "Continue" : "Get Started")
              .font(.system(size: 18, weight: .semibold, design: .rounded))
              .foregroundStyle(.white)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 16)
              .background(pages[currentPage].color)
              .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
          }
          // Keep the button phone-sized on wide screens (iPhone Duo unfolded)
          .frame(maxWidth: 480)
          .padding(.horizontal, 24)
        }
        .padding(.bottom, 40)
      }
    }
  }

  private func completeOnboarding() {
    UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
      isPresented = false
    }
  }
}

// MARK: - Onboarding Page Model
struct OnboardingPage {
  let title: String
  let subtitle: String
  let systemImage: String
  let description: String
  let color: Color
}

// MARK: - Onboarding Page View
struct OnboardingPageView: View {
  let page: OnboardingPage
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    VStack(spacing: 24) {
      Spacer()

      // Icon
      ZStack {
        Circle()
          .fill(page.color.opacity(0.15))
          .frame(width: 140, height: 140)

        Image(systemName: page.systemImage)
          .font(.system(size: 64))
          .foregroundStyle(page.color)
      }

      // Title
      VStack(spacing: 8) {
        Text(page.title)
          .font(.system(size: 28, weight: .bold, design: .rounded))
          .foregroundStyle(.primary)

        Text(page.subtitle)
          .font(.system(size: 17, weight: .medium))
          .foregroundStyle(page.color)
      }

      // Description
      Text(page.description)
        .font(.system(size: 16, weight: .regular))
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .lineSpacing(4)
        .frame(maxWidth: 420)
        .padding(.horizontal, 32)
        .fixedSize(horizontal: false, vertical: true)

      Spacer()
      Spacer()
    }
  }
}

// MARK: - Preview
#Preview("Onboarding") {
  OnboardingView(isPresented: .constant(true))
}

#Preview("Onboarding Dark") {
  OnboardingView(isPresented: .constant(true))
    .preferredColorScheme(.dark)
}
