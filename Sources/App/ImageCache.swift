import AppKit
import ImageIO

/// Cache mémoire borné (NSCache) + génération de vignettes matérielles ImageIO
/// pour éviter de décoder des PNG 2048×2048 sur le thread principal à chaque rafraîchissement SwiftUI.
final class ImageCache {
    static let shared = ImageCache()

    private let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 90
        c.totalCostLimit = 96 * 1024 * 1024 // 96 Mo max
        return c
    }()

    /// Charge une image depuis le disque (mise en cache par chemin + date de modification + taille cible).
    /// Passer maxPixelSize > 0 (ex. 256 ou 768) pour éviter d'allouer une bitmap 2048² inutilement.
    func image(at path: String, maxPixelSize: Int = 0) -> NSImage? {
        guard !path.isEmpty else { return nil }
        let mtime: TimeInterval = {
            if let attrs = try? FileManager.default.attributesOfItem(atPath: path),
               let d = attrs[.modificationDate] as? Date {
                return d.timeIntervalSince1970
            }
            return 0
        }()
        let key = "\(path)|\(Int(mtime * 10))|\(maxPixelSize)" as NSString
        if let hit = cache.object(forKey: key) {
            return hit
        }

        let url = URL(fileURLWithPath: path)
        let img: NSImage?
        if maxPixelSize > 0, let src = CGImageSourceCreateWithURL(url as CFURL, nil) {
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]
            if let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) {
                img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
            } else {
                img = NSImage(contentsOfFile: path)
            }
        } else {
            img = NSImage(contentsOfFile: path)
        }

        guard let loaded = img else { return nil }
        let cost = max(4096, Int(loaded.size.width * loaded.size.height * 4))
        cache.setObject(loaded, forKey: key, cost: cost)
        return loaded
    }

    func invalidateAll() {
        cache.removeAllObjects()
    }
}
