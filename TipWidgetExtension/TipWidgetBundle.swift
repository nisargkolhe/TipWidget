//
//  TipWidgetBundle.swift
//  TipWidgetExtension
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import WidgetKit
import SwiftUI

@main
struct TipWidgetBundle: WidgetBundle {
    var body: some Widget {
        TipCalculatorInteractiveWidget()
        QuickCaptureWidget()
    }
}
