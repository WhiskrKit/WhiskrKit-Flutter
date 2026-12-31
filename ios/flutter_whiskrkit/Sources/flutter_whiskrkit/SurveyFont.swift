import CoreText
import Flutter
import SwiftUI
import UIKit

/// A bundled font for the survey text. SwiftUI finds a custom font by the
/// PostScript name of one face, so this picks the face closest to each weight.
struct SurveyFont {
  struct Face: Equatable {
    let postScriptName: String
    /// On the scale of `UIFont.Weight`: regular is 0, bold is 0.4.
    let weight: CGFloat
  }

  let faces: [Face]

  /// `nil` when there is no usable face; surveys then keep the system font.
  init?(faces: [Face]) {
    guard !faces.isEmpty else { return nil }
    self.faces = faces
  }

  /// The font at `size`, growing with Dynamic Type like `textStyle` does.
  func font(size: CGFloat, weight: UIFont.Weight, relativeTo textStyle: Font.TextStyle) -> Font {
    .custom(face(closestTo: weight).postScriptName, size: size, relativeTo: textStyle)
  }

  func face(closestTo weight: UIFont.Weight) -> Face {
    faces.min { abs($0.weight - weight.rawValue) < abs($1.weight - weight.rawValue) }!
  }
}

extension SurveyFont {
  /// Registers the font files the Dart side sends (`asset` and `weight`) with
  /// iOS, which only knows about the fonts in `Info.plist` by itself.
  init?(flutterAssets files: [[String: Any]]) {
    var faces: [Face] = []
    for file in files {
      guard let asset = file["asset"] as? String, let url = Self.url(forAsset: asset) else {
        NSLog("[WhiskrKit] Font file not found: \(file["asset"] ?? "")")
        continue
      }
      // Fails harmlessly when an earlier setTheme registered the file.
      CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
      let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] ?? []
      if descriptors.isEmpty { NSLog("[WhiskrKit] Not a font iOS can read: \(asset)") }
      for descriptor in descriptors {
        guard let name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String else { continue }
        // A variable font lists several faces, each with its own weight.
        // Otherwise the weight in pubspec.yaml decides, as it does in Flutter.
        let traits = CTFontDescriptorCopyAttribute(descriptor, kCTFontTraitsAttribute) as? [CFString: Any]
        let ownWeight = (traits?[kCTFontWeightTrait] as? NSNumber).map { CGFloat($0.doubleValue) }
        let declared = Self.weight(css: (file["weight"] as? NSNumber)?.intValue ?? 400)
        faces.append(Face(
          postScriptName: name,
          weight: descriptors.count > 1 ? ownWeight ?? declared : declared
        ))
      }
    }
    self.init(faces: faces)
  }

  private static func url(forAsset asset: String) -> URL? {
    // The font manifest may percent-encode names that are not encoded on disk.
    [asset, asset.removingPercentEncoding ?? asset]
      .map { Bundle.main.bundleURL.appendingPathComponent(FlutterDartProject.lookupKey(forAsset: $0)) }
      .first { FileManager.default.fileExists(atPath: $0.path) }
  }

  static func weight(css: Int) -> CGFloat {
    let weights: [UIFont.Weight] = [
      .ultraLight, .thin, .light, .regular, .medium, .semibold, .bold, .heavy, .black,
    ]
    return weights[min(max(css / 100, 1), 9) - 1].rawValue
  }
}
