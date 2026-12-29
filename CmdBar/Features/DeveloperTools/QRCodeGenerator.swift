import AppKit
import CoreGraphics
import CoreImage
import Foundation

nonisolated enum QRCorrectionLevel: String, CaseIterable, Identifiable, Sendable {
    case low = "L"
    case medium = "M"
    case quartile = "Q"
    case high = "H"

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .low: return "Low (7%)"
        case .medium: return "Medium (15%)"
        case .quartile: return "Quartile (25%)"
        case .high: return "High (30%)"
        }
    }

    var badgeTitle: String {
        "Level \(rawValue)"
    }
}

nonisolated struct QRCodeOutput: Sendable {
    let pngData: Data
    let pixelSize: Int
    let byteCount: Int
    let correctionLevel: QRCorrectionLevel
}

nonisolated enum QRCodeGenerator {
    static let title = "QR Code Generator"
    static let subtitle = "Generate a scannable QR code from text or a URL"
    static let symbolName = "qrcode"
    static let searchPlaceholder = "Text or URL to encode…"
    static let maxAutoFillLength = 1_500
    static let defaultPixelSize = 1024
    static let keywords = [
        "qr", "qrcode", "qr code", "barcode", "scan", "url", "link", "encode", "generate",
    ]

    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    static func sanitizedAutoFill(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= maxAutoFillLength else { return nil }
        return trimmed
    }

    /// Generates a crisp nearest-neighbor-scaled PNG QR code with a white quiet zone.
    static func generate(
        text: String,
        correctionLevel: QRCorrectionLevel = .medium,
        pixelSize: Int = defaultPixelSize
    ) -> Result<QRCodeOutput, QRCodeError> {
        guard !text.isEmpty else {
            return .failure(.emptyInput)
        }

        let payload = Data(text.utf8)
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else {
            return .failure(.renderFailed)
        }
        filter.setValue(payload, forKey: "inputMessage")
        filter.setValue(correctionLevel.rawValue, forKey: "inputCorrectionLevel")

        guard let outputImage = filter.outputImage,
              outputImage.extent.width > 0,
              outputImage.extent.height > 0 else {
            return .failure(.payloadTooLarge(correctionLevel))
        }

        guard let rawCGImage = ciContext.createCGImage(outputImage, from: outputImage.extent) else {
            return .failure(.renderFailed)
        }

        guard let renderedCGImage = renderCrispQRCode(
            from: rawCGImage,
            targetPixelSize: max(128, pixelSize)
        ) else {
            return .failure(.renderFailed)
        }

        let rep = NSBitmapImageRep(cgImage: renderedCGImage)
        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            return .failure(.renderFailed)
        }

        return .success(QRCodeOutput(
            pngData: pngData,
            pixelSize: renderedCGImage.width,
            byteCount: payload.count,
            correctionLevel: correctionLevel
        ))
    }

    private static func renderCrispQRCode(from source: CGImage, targetPixelSize: Int) -> CGImage? {
        let moduleCount = max(source.width, source.height)
        guard moduleCount > 0 else { return nil }

        // Add a 4-module white quiet zone on each side per QR specification.
        let quietModules = 4
        let totalModules = moduleCount + quietModules * 2
        let pixelsPerModule = max(1, targetPixelSize / totalModules)
        let canvasSize = totalModules * pixelsPerModule

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: canvasSize,
                  height: canvasSize,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }

        ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: canvasSize, height: canvasSize))

        ctx.interpolationQuality = .none
        let inset = CGFloat(quietModules * pixelsPerModule)
        let drawSize = CGFloat(moduleCount * pixelsPerModule)
        ctx.draw(source, in: CGRect(x: inset, y: inset, width: drawSize, height: drawSize))

        return ctx.makeImage()
    }
}

nonisolated enum QRCodeError: Error, Equatable, Sendable {
    case emptyInput
    case payloadTooLarge(QRCorrectionLevel)
    case renderFailed

    var message: String {
        switch self {
        case .emptyInput:
            return "Type or paste text to generate a QR code"
        case .payloadTooLarge(let level):
            return "Input is too long for a QR code at level \(level.rawValue)"
        case .renderFailed:
            return "Could not render QR code"
        }
    }
}
