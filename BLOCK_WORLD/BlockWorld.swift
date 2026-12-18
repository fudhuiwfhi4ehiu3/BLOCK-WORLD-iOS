import Foundation
import SceneKit
import UIKit

enum BlockType: Int, CaseIterable {
    case grass, dirt, stone, wood, leaves, sand

    var title: String {
        switch self {
        case .grass: return "Трава"
        case .dirt: return "Земля"
        case .stone: return "Камень"
        case .wood: return "Дерево"
        case .leaves: return "Листва"
        case .sand: return "Песок"
        }
    }

    var color: UIColor {
        switch self {
        case .grass: return UIColor(red: 0.25, green: 0.68, blue: 0.24, alpha: 1)
        case .dirt: return UIColor(red: 0.48, green: 0.29, blue: 0.14, alpha: 1)
        case .stone: return .gray
        case .wood: return UIColor(red: 0.48, green: 0.30, blue: 0.13, alpha: 1)
        case .leaves: return UIColor(red: 0.12, green: 0.48, blue: 0.16, alpha: 1)
        case .sand: return UIColor(red: 0.83, green: 0.75, blue: 0.48, alpha: 1)
        }
    }
}

struct BlockRecord: Codable {
    let x: Int
    let y: Int
    let z: Int
    let type: Int
}

final class BlockWorld {
    let scene = SCNScene()
    let root = SCNNode()
    private(set) var blocks: [String: (BlockType, SCNNode)] = [:]
    private let saveKey = "BLOCK_WORLD_SAVE_V1"

    init() {
        scene.rootNode.addChildNode(root)
        scene.background.contents = UIColor(red: 0.48, green: 0.72, blue: 0.96, alpha: 1)

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 650
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        let sun = SCNLight()
        sun.type = .directional
        sun.intensity = 850
        let sunNode = SCNNode()
        sunNode.light = sun
        sunNode.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 4, 0)
        scene.rootNode.addChildNode(sunNode)

        generateTerrain()
        load()
    }

    func addBlock(x: Int, y: Int, z: Int, type: BlockType) {
        let key = "\(x),\(y),\(z)"
        blocks[key]?.1.removeFromParentNode()
        let box = SCNBox(width: 1, height: 1, length: 1, chamferRadius: 0)
        let material = SCNMaterial()
        material.diffuse.contents = type.color
        material.lightingModel = .lambert
        box.materials = [material]
        let node = SCNNode(geometry: box)
        node.position = SCNVector3(Float(x), Float(y), Float(z))
        node.name = key
        root.addChildNode(node)
        blocks[key] = (type, node)
    }

    @discardableResult
    func removeBlock(x: Int, y: Int, z: Int) -> Bool {
        let key = "\(x),\(y),\(z)"
        guard let block = blocks.removeValue(forKey: key) else { return false }
        block.1.removeFromParentNode()
        return true
    }

    private func generateTerrain() {
        for x in -12...12 {
            for z in -12...12 {
                let height = 1 + Int((sin(Double(x) * 0.22) + cos(Double(z) * 0.19)) * 1.2)
                for y in 0...max(1, height) {
                    let kind: BlockType = y == height ? .grass : (y >= height - 2 ? .dirt : .stone)
                    addBlock(x: x, y: y, z: z, type: kind)
                }
                if (x * 7 + z * 11) % 83 == 0 {
                    for y in (height + 1)...(height + 3) {
                        addBlock(x: x, y: y, z: z, type: .wood)
                    }
                    for dx in -1...1 {
                        for dz in -1...1 {
                            addBlock(x: x + dx, y: height + 3, z: z + dz, type: .leaves)
                        }
                    }
                }
            }
        }
    }

    func save() {
        let records = blocks.compactMap { key, value -> BlockRecord? in
            let parts = key.split(separator: ",").compactMap { Int($0) }
            guard parts.count == 3 else { return nil }
            return BlockRecord(x: parts[0], y: parts[1], z: parts[2], type: value.0.rawValue)
        }
        if let data = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(data, forKey: saveKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let records = try? JSONDecoder().decode([BlockRecord].self, from: data) else { return }
        for block in blocks.values { block.1.removeFromParentNode() }
        blocks.removeAll()
        for record in records {
            guard let type = BlockType(rawValue: record.type) else { continue }
            addBlock(x: record.x, y: record.y, z: record.z, type: type)
        }
    }
}
