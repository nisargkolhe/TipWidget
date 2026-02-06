//
//  ReceiptTextParser.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-02-01.
//

import Foundation
import FoundationModels

/// A recognized text fragment with its vertical position for spatial grouping.
struct RecognizedTextItem: Sendable {
  let text: String
  let midY: CGFloat
}

// MARK: - Foundation Models structured output

@Generable
struct ReceiptExtraction {
  @Guide(description: "The final total amount on the receipt that the customer needs to pay, before any tip. This is the amount after tax has been added to the subtotal. Do NOT use the subtotal. Set to 0 if no clear total is found.")
  var total: Double

  @Guide(description: "Confidence level from 0.0 to 1.0 that this is the correct receipt total. Use 1.0 if there's a clear 'TOTAL' line with a dollar amount. Use 0.7-0.9 if the total is inferred. Use 0.0-0.5 if uncertain or if the text doesn't look like a receipt.")
  var confidence: Double
}

// MARK: - Parser

struct ReceiptTextParser {

  /// Uses Apple Foundation Models to extract the bill total from receipt text.
  /// Falls back to regex-based extraction if the model is unavailable.
  static func extractTotal(from items: [RecognizedTextItem]) async -> Double? {
    let lines = groupIntoLines(items)
    let receiptText = lines.joined(separator: "\n")

    // Try Foundation Models first
    if let aiResult = await extractWithFoundationModel(receiptText) {
      return aiResult
    }

    // Fallback to regex
    return extractTotalRegex(fromLines: lines)
  }

  /// Minimum confidence threshold for accepting AI-extracted totals
  private static let confidenceThreshold: Double = 0.7

  private static func extractWithFoundationModel(_ text: String) async -> Double? {
    guard SystemLanguageModel.default.isAvailable else { return nil }
    do {
      let session = LanguageModelSession()
      let prompt = """
        Analyze this text and extract the receipt total if this appears to be a restaurant/store receipt.

        Rules:
        1. Look for a line with "TOTAL", "Amount Due", "Grand Total", or "Balance Due" followed by a dollar amount
        2. The total should be AFTER tax (not subtotal)
        3. Ignore tip lines, suggested tip amounts, or blank total lines meant for tips
        4. If this doesn't look like a receipt (random text, menu items without prices, etc.), set confidence to 0
        5. Only return high confidence (0.8+) if there's a clear labeled total

        Text to analyze:
        \(text)
        """
      let response = try await session.respond(to: prompt, generating: ReceiptExtraction.self)
      let amount = response.content.total
      let confidence = response.content.confidence

      // Reject low confidence results
      guard confidence >= confidenceThreshold else { return nil }
      guard amount > 0, amount < 100_000 else { return nil }

      return amount
    } catch {
      return nil
    }
  }

  // MARK: - Spatial line grouping

  private static func groupIntoLines(_ items: [RecognizedTextItem]) -> [String] {
    guard !items.isEmpty else { return [] }
    let sorted = items.sorted { $0.midY < $1.midY }
    var lines: [String] = []
    var currentLineItems: [RecognizedTextItem] = [sorted[0]]

    for i in 1..<sorted.count {
      let item = sorted[i]
      let prevY = currentLineItems.last!.midY
      if abs(item.midY - prevY) < 15 {
        currentLineItems.append(item)
      } else {
        lines.append(currentLineItems.map(\.text).joined(separator: " "))
        currentLineItems = [item]
      }
    }
    lines.append(currentLineItems.map(\.text).joined(separator: " "))
    return lines
  }

  // MARK: - Regex fallback

  private static func extractTotalRegex(fromLines lines: [String]) -> Double? {
    // Keywords that indicate we should skip this line entirely
    let skipKeywords = ["tip", "gratuity", "suggested", "change", "cash", "card", "visa", "mastercard", "amex", "debit", "credit"]

    // Strong indicators of a receipt total (these MUST be present for high confidence)
    let totalKeywords = ["total", "amount due", "grand total", "balance due", "total due"]

    // Subtotal is acceptable but less preferred
    let subtotalKeywords = ["subtotal", "sub total", "sub-total"]

    var totalAmount: Double?
    var subtotalAmount: Double?

    for line in lines {
      let lower = line.lowercased()
      let hasTotalKeyword = totalKeywords.contains(where: { lower.contains($0) })
      let hasSubtotalKeyword = subtotalKeywords.contains(where: { lower.contains($0) })
      let hasSkipKeyword = skipKeywords.contains(where: { lower.contains($0) })

      // Skip lines with tip/payment method keywords unless they also have "total"
      if hasSkipKeyword && !hasTotalKeyword {
        continue
      }

      guard let amount = extractDollarAmount(from: line) else { continue }
      guard amount > 0, amount < 10_000 else { continue }

      // Only accept amounts that have an explicit total keyword
      if hasTotalKeyword && !hasSubtotalKeyword {
        totalAmount = amount
      } else if hasSubtotalKeyword {
        subtotalAmount = amount
      }
      // Do NOT fall back to "largest amount" - this causes random values
    }

    // Only return a result if we found an explicit total or subtotal keyword
    // This prevents returning random prices from menu items, etc.
    return totalAmount ?? subtotalAmount
  }

  private static func extractDollarAmount(from text: String) -> Double? {
    let pattern = #"\$\s*(\d{1,3}(?:,\d{3})*\.\d{1,2}|\d+\.\d{1,2})"#
    guard let regex = try? NSRegularExpression(pattern: pattern),
          let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
          let range = Range(match.range(at: 1), in: text)
    else {
      let fallback = #"(\d{1,3}(?:,\d{3})*\.\d{2})"#
      guard let fbRegex = try? NSRegularExpression(pattern: fallback),
            let fbMatch = fbRegex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
            let fbRange = Range(fbMatch.range(at: 1), in: text)
      else { return nil }
      let numberString = String(text[fbRange]).replacingOccurrences(of: ",", with: "")
      guard let value = Double(numberString), value > 0 else { return nil }
      return value
    }

    let numberString = String(text[range]).replacingOccurrences(of: ",", with: "")
    guard let value = Double(numberString), value > 0 else { return nil }
    return value
  }
}
