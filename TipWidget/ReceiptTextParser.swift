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
  @Guide(description: "The final total amount on the receipt that the customer needs to pay, before any tip. This is the amount after tax has been added to the subtotal. Do NOT use the subtotal.")
  var total: Double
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

  private static func extractWithFoundationModel(_ text: String) async -> Double? {
    guard SystemLanguageModel.default.isAvailable else { return nil }
    do {
      let session = LanguageModelSession()
      let prompt = """
        Extract the final total from this receipt text. \
        The total is the amount the customer pays after tax, NOT the subtotal. \
        If there is a line labeled "TOTAL" with a dollar amount, use that. \
        Ignore any blank tip or second total line meant for adding a tip.

        Receipt:
        \(text)
        """
      let response = try await session.respond(to: prompt, generating: ReceiptExtraction.self)
      let amount = response.content.total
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
    let skipKeywords = ["tax", "tip", "gratuity", "discount", "change", "cash", "card", "visa", "mastercard", "amex"]
    let totalKeywords = ["total", "amount due", "grand total", "balance due"]
    let subtotalKeywords = ["subtotal", "sub total", "sub-total"]

    var totalAmount: Double?
    var subtotalAmount: Double?
    var largestAmount: Double?

    for line in lines {
      let lower = line.lowercased()
      let hasTotalKeyword = totalKeywords.contains(where: { lower.contains($0) })
      let hasSubtotalKeyword = subtotalKeywords.contains(where: { lower.contains($0) })

      if skipKeywords.contains(where: { lower.contains($0) }) && !hasTotalKeyword {
        continue
      }

      guard let amount = extractDollarAmount(from: line) else { continue }
      guard amount < 10_000 else { continue }

      if hasTotalKeyword && !hasSubtotalKeyword {
        totalAmount = amount
      } else if hasSubtotalKeyword {
        subtotalAmount = amount
      } else {
        if largestAmount == nil || amount > largestAmount! {
          largestAmount = amount
        }
      }
    }

    return totalAmount ?? subtotalAmount ?? largestAmount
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
