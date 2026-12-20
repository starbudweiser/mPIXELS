import Foundation
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers

/// Planche de poses : un personnage validé sert de référence, les poses sont dessinées par lots
/// dans une même image (ce qui tient le personnage), puis découpées une à une.
public enum PoseSheet {
    public struct Pose: Sendable, Identifiable, Hashable {
        public let id: String      // clé de traduction : pose.<id>
        let prompt: String
        let bust: Bool             // expression : on recadre le haut du corps
    }

    public static let poses: [Pose] = [
        Pose(id: "walk", prompt: "walking in mid-stride, seen exactly from the side in full profile, one leg far forward and the other far back, both feet apart, arms swinging", bust: false),
        Pose(id: "run", prompt: "running fast, seen from the side", bust: false),
        Pose(id: "back", prompt: "seen from behind, standing", bust: false),
        Pose(id: "sit", prompt: "sitting on a wooden crate, hands on knees", bust: false),
        Pose(id: "pickup", prompt: "crouching to pick up a small key from the floor", bust: false),
        Pose(id: "push", prompt: "pushing a heavy door with both hands", bust: false),
        Pose(id: "point", prompt: "one arm stretched straight forward with the index finger pointing, the other arm hanging down at the side, arms not crossed, determined frown", bust: false),
        Pose(id: "surprise", prompt: "jumping back in surprise, both arms raised, mouth open", bust: false),
        Pose(id: "angry", prompt: "furious, teeth clenched, fists raised", bust: true),
        Pose(id: "sad", prompt: "very sad, tears, eyes looking down", bust: true),
        Pose(id: "happy", prompt: "winking with a broad smile, one arm raised with the thumb up, the other arm on the hip, arms not crossed", bust: true),
        Pose(id: "think", prompt: "thinking, exactly two arms: one arm bent with the hand on the chin, the other arm hanging down at the side, arms not crossed, eyes looking up", bust: true)
    ]

    /// Vrai si la description du personnage indique un bas du visage caché.
    static func hasCoveredFace(_ traits: String) -> Bool {
        let t = traits.lowercased()
        let keys = ["balaclava", "hood", "mask", "masked", "veil", "visor", "helmet", "bandana", "scarf over", "faceless", "covered face", "cagoule", "masque", "casque", "voile"]
        return keys.contains { t.contains($0) }
    }

    /// Même pose, sans bouche visible : l'expression passe par les yeux, les sourcils et le corps.
    static func eyesOnly(_ pose: Pose) -> String {
        switch pose.id {
        case "surprise": return "jumping back in surprise, both arms raised, eyes wide open, eyebrows high, no mouth visible"
        case "angry": return "furious, fists raised, eyes narrowed, eyebrows slanted low, no mouth visible"
        case "sad": return "very sad, eyes looking down, eyebrows tilted up, shoulders slumped, no mouth visible"
        case "happy": return "delighted, one eye winking and the other eye shaped like a happy crescent, eyebrows raised, one arm raised with the thumb up and the other arm on the hip, arms not crossed, the lower face is plain smooth black fabric with no mouth line, no smile, no teeth"
        case "think": return "thinking, exactly two arms: one arm bent with the hand on the chin, the other arm hanging down at the side, arms not crossed, eyes looking up, one eyebrow raised, no mouth visible"
        case "point": return "one arm stretched straight forward with the index finger pointing, the other arm hanging down at the side, arms not crossed, determined narrowed gaze, no mouth visible"
        default: return pose.prompt
        }
    }

    /// Lots de trois au plus (au-delà, les personnages se touchent), dans l'ordre de la liste.
    public static func lots(_ selection: [Pose]) -> [[Pose]] {
        stride(from: 0, to: selection.count, by: 3).map { Array(selection[$0..<min($0 + 3, selection.count)]) }
    }

    public static func folder(for reference: String) -> URL {
        let ref = URL(fileURLWithPath: reference)
        return ref.deletingLastPathComponent().appendingPathComponent("poses-\(ref.deletingPathExtension().lastPathComponent)", isDirectory: true)
    }

    /// Dessine un lot et le découpe. Renvoie un fichier par pose.
    public static func draw(_ lot: [Pose], reference: String, style: String, traits: String, seed: Int, into dir: URL) throws -> [URL] {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // Visage couvert (cagoule, masque, casque) : les expressions passent par les yeux et les sourcils, la bouche ne réapparaît jamais
        let covered = hasCoveredFace(traits)
        let listing = lot.enumerated().map { "\($0.offset + 1)) \(covered ? eyesOnly($0.element) : $0.element.prompt)" }.joined(separator: "; ")
        let coverClause = covered ? " The lower face stays fully covered by smooth fabric or mask in every drawing: no mouth, no teeth, no nose, no tongue, no skin and no beard is ever visible, whatever the emotion. Emotions show only through the eyes, eyebrows and body language." : ""
        let who = traits.isEmpty ? "" : " The character: \(traits)"
        let art = style.isEmpty ? "Same drawing style as the reference image." : "\(style). Same drawing style as the reference image."
        let prompt = "\(art) Character model sheet: \(lot.count) full-body drawings side by side with a very wide empty gap between them, nothing touching, of one single character, the exact same one as in the reference image.\(who) From left to right: \(listing). Each drawing has its own body pose, clearly different from the pose of the reference image, arms and legs as described. Identical face, clothes, colors and accessories everywhere. Correct anatomy in every drawing: exactly two arms and two legs, never a third arm; the arms are NOT crossed unless the pose says so, whatever the reference image shows.\(coverClause) Completely flat uniform bright green screen background (#22B562), no floor, no shadow, no text."
        let sheet = dir.appendingPathComponent("planche-\(lot.map(\.id).joined(separator: "-")).png")
        try? FileManager.default.removeItem(at: sheet)
        try GenerationEngine.renderLocal(prompt: prompt, references: [reference], width: 1792, height: 1024, seed: seed, outputURL: sheet)
        return try split(sheet, lot: lot, into: dir)
    }

    public static func split(_ sheet: URL, lot: [Pose], into dir: URL) throws -> [URL] {
        let fail = NSError(domain: "mPIXELS", code: 60, userInfo: [NSLocalizedDescriptionKey: "Découpage de la planche impossible."])
        guard !lot.isEmpty else { throw fail }
        guard let src = CGImageSourceCreateWithURL(sheet as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { throw fail }
        let w = image.width, h = image.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        try px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: info) else { throw fail }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }

        // Fond : la couleur la plus courante sur le pourtour
        var counts: [Int: Int] = [:]
        func key(_ i: Int) -> Int { (Int(px[i]) >> 4) << 8 | (Int(px[i + 1]) >> 4) << 4 | Int(px[i + 2]) >> 4 }
        for x in 0..<w { counts[key(x * 4), default: 0] += 1; counts[key(((h - 1) * w + x) * 4), default: 0] += 1 }
        for y in 0..<h { counts[key(y * w * 4), default: 0] += 1; counts[key((y * w + w - 1) * 4), default: 0] += 1 }
        let k = counts.max { $0.value < $1.value }?.key ?? 0
        let bg = ((k >> 8) * 16 + 8, ((k >> 4) & 15) * 16 + 8, (k & 15) * 16 + 8)
        func isBackground(_ p: Int) -> Bool {
            let i = p * 4
            return abs(Int(px[i]) - bg.0) + abs(Int(px[i + 1]) - bg.1) + abs(Int(px[i + 2]) - bg.2) < 90
        }

        // Transparence : seul le fond relié au bord est retiré (un vêtement vert reste intact)
        var outside = [Bool](repeating: false, count: w * h)
        var stack: [Int] = []
        func visit(_ p: Int) { if !outside[p] && isBackground(p) { outside[p] = true; stack.append(p) } }
        for x in 0..<w { visit(x); visit((h - 1) * w + x) }
        for y in 0..<h { visit(y * w); visit(y * w + w - 1) }
        while let p = stack.popLast() {
            let x = p % w
            if x > 0 { visit(p - 1) }
            if x < w - 1 { visit(p + 1) }
            if p >= w { visit(p - w) }
            if p < w * (h - 1) { visit(p + w) }
        }
        var filled = [Int](repeating: 0, count: w)
        for p in 0..<(w * h) {
            if outside[p] { let i = p * 4; px[i] = 0; px[i + 1] = 0; px[i + 2] = 0; px[i + 3] = 0 }
            else { filled[p % w] += 1 }
        }

        // Fond d'incrustation enfermé (entre un bras et le corps) : retiré aussi, avec une tolérance serrée
        if bg.1 > 140 && bg.1 > bg.0 + 60 && bg.1 > bg.2 + 40 {
            for p in 0..<(w * h) where !outside[p] {
                let i = p * 4
                if abs(Int(px[i]) - bg.0) + abs(Int(px[i + 1]) - bg.1) + abs(Int(px[i + 2]) - bg.2) < 70 {
                    outside[p] = true; px[i] = 0; px[i + 1] = 0; px[i + 2] = 0; px[i + 3] = 0
                }
            }
        }

        // Bords : les pixels du sujet à 2 px du fond gardent un mélange de vert (liseré). Les plus verts
        // partent, les autres perdent leur excès de vert (même règle que le détourage des lots).
        if bg.1 > bg.0 + 40 && bg.1 > bg.2 + 20 {
            var near = [Bool](repeating: false, count: w * h)
            for p in 0..<(w * h) where outside[p] {
                let x = p % w, y = p / w
                for dy in -2...2 { for dx in -2...2 {
                    let nx = x + dx, ny = y + dy
                    if nx >= 0, nx < w, ny >= 0, ny < h { near[ny * w + nx] = true }
                } }
            }
            for p in 0..<(w * h) where near[p] && !outside[p] {
                let i = p * 4
                let r = Int(px[i]), g = Int(px[i + 1]), b = Int(px[i + 2])
                let excess = g - max(r, b)
                if excess > 45 { outside[p] = true; px[i] = 0; px[i + 1] = 0; px[i + 2] = 0; px[i + 3] = 0 }
                else if excess > 6 { px[i + 1] = UInt8(max(r, b) + 6) }
            }
        }

        // Chaque forme d'un seul tenant va à la pose où tombe son centre : une botte ne déborde plus chez la voisine
        let slot = w / lot.count
        // Si deux poses se touchent, on les sépare à la colonne la plus étroite près de la frontière
        var cuts = [0]
        for n in 1..<max(lot.count, 1) {
            let middle = n * w / lot.count, reach = w / (lot.count * 3)
            let best = (max(0, middle - reach)..<min(w, middle + reach)).min {
                (filled[$0], abs($0 - middle)) < (filled[$1], abs($1 - middle))
            }
            cuts.append(best ?? middle)
        }
        var owner = [Int](repeating: -1, count: w * h)
        var seen = outside
        for start in 0..<(w * h) where !seen[start] {
            var shape = [start], next = 0, sumX = 0, low = w, high = 0
            seen[start] = true
            while next < shape.count {
                let p = shape[next], x = p % w
                next += 1; sumX += x; low = min(low, x); high = max(high, x)
                for q in [x > 0 ? p - 1 : -1, x < w - 1 ? p + 1 : -1, p - w, p + w] where q >= 0 && q < w * h && !seen[q] {
                    seen[q] = true; shape.append(q)
                }
            }
            if shape.count < 80 { continue }          // poussières
            let joined = high - low > slot * 13 / 10   // deux poses qui se touchent : coupe à la frontière
            let whole = min(lot.count - 1, (sumX / shape.count) / max(slot, 1))
            for p in shape { owner[p] = joined ? (cuts.lastIndex { $0 <= p % w } ?? 0) : whole }
        }

        var files: [URL] = []
        for (n, pose) in lot.enumerated() {
            var minX = w, maxX = -1, minY = h, maxY = -1
            var mine = [UInt8](repeating: 0, count: w * h * 4)
            for p in 0..<(w * h) where owner[p] == n {
                let x = p % w, y = p / w
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
                mine.replaceSubrange(p * 4..<p * 4 + 4, with: px[p * 4..<p * 4 + 4])
            }
            guard maxX > minX, maxY > minY else { continue }
            var rect = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
            if pose.bust { rect.size.height = (rect.height * 0.5).rounded() }
            let part: CGImage? = try mine.withUnsafeMutableBytes { buf in
                guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: info)
                else { throw fail }
                return ctx.makeImage()?.cropping(to: rect)
            }
            guard let part else { continue }
            let url = dir.appendingPathComponent("\(pose.id).png")
            guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { throw fail }
            CGImageDestinationAddImage(dest, part, nil)
            guard CGImageDestinationFinalize(dest) else { throw fail }
            files.append(url)
        }
        guard !files.isEmpty else { throw fail }
        return files
    }
}
