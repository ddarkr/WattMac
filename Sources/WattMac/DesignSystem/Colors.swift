import AppKit
import SwiftUI

enum Ink {
    static let use = pair(0x006F73, 0x60E2D9)
    static let input = pair(0x5055AE, 0xAEB3FF)
    static let charge = pair(0x137943, 0x69DB98)
    static let drain = pair(0xA65008, 0xFFB465)
    static let chip = use
    static let display = pair(0x247BB2, 0x72C7FF)
    static let usb = pair(0x7754AF, 0xC6A4FF)
    static let other = pair(0x667D91, 0x94ABBD)
    static let canvas = pair(0xFCFDFC, 0x222527)
    static let dashboard = pair(0xF5F6F8, 0x191B1E)
    static let panel = pair(0xFFFFFF, 0x23262A)
    static let rule = pair(0xD9DFE1, 0x454B4E)
    static let muted = pair(0x57656D, 0xB1BEC5)

    private static func pair(_ light: Int, _ dark: Int) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                let rgb = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
                return NSColor(
                    srgbRed: CGFloat(rgb >> 16) / 255,
                    green: CGFloat((rgb >> 8) & 255) / 255,
                    blue: CGFloat(rgb & 255) / 255, alpha: 1
                )
            }
        )
    }
}
