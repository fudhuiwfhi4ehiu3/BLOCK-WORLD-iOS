import UIKit
import SceneKit

final class GameViewController: UIViewController, UIGestureRecognizerDelegate, SCNSceneRendererDelegate {
    private let sceneView = SCNView()
    private let cameraNode = SCNNode()
    private var world: BlockWorld!
    private var yaw: Float = 0
    private var pitch: Float = -0.15
    private var selected: BlockType = .wood
    private var moveX: Float = 0
    private var moveZ: Float = 0
    private var lastTime: TimeInterval = 0
    private let message = UILabel()

    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        world = BlockWorld()

        sceneView.frame = view.bounds
        sceneView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sceneView.scene = world.scene
        sceneView.delegate = self
        sceneView.antialiasingMode = .multisampling2X
        sceneView.isPlaying = true
        view.addSubview(sceneView)

        let camera = SCNCamera()
        camera.fieldOfView = 72
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 4, 8)
        world.scene.rootNode.addChildNode(cameraNode)
        cameraNode.look(at: SCNVector3(0, 1, 0))

        makeHUD()
        let pan = UIPanGestureRecognizer(target: self, action: #selector(lookAround(_:)))
        pan.delegate = self
        pan.maximumNumberOfTouches = 1
        sceneView.addGestureRecognizer(pan)
    }

    private func makeHUD() {
        let title = UILabel(frame: CGRect(x: 14, y: 14, width: 240, height: 30))
        title.text = "BLOCK WORLD  •  Творческий режим"
        title.textColor = .white
        title.font = .boldSystemFont(ofSize: 13)
        title.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        title.layer.cornerRadius = 7
        title.clipsToBounds = true
        view.addSubview(title)

        message.frame = CGRect(x: 14, y: 48, width: 220, height: 24)
        message.textColor = .white
        message.font = .systemFont(ofSize: 12, weight: .medium)
        view.addSubview(message)

        let crosshair = UILabel(frame: CGRect(x: view.bounds.midX - 18, y: view.bounds.midY - 18, width: 36, height: 36))
        crosshair.text = "+"
        crosshair.textAlignment = .center
        crosshair.textColor = .white
        crosshair.font = .boldSystemFont(ofSize: 28)
        crosshair.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin, .flexibleTopMargin, .flexibleBottomMargin]
        view.addSubview(crosshair)

        addButton("↑", x: 30, y: -150, action: #selector(moveForward))
        addButton("↓", x: 30, y: -82, action: #selector(moveBackward))
        addButton("←", x: 98, y: -82, action: #selector(moveLeft))
        addButton("→", x: 166, y: -82, action: #selector(moveRight))
        addButton("⛏", x: -142, y: -150, action: #selector(breakBlock))
        addButton("＋", x: -74, y: -150, action: #selector(placeBlock))
        addButton("СОХРАНИТЬ", x: -132, y: 14, width: 118, action: #selector(saveWorld))

        let bar = UIStackView()
        bar.axis = .horizontal
        bar.spacing = 5
        bar.distribution = .fillEqually
        bar.frame = CGRect(x: view.bounds.midX - 130, y: view.bounds.height - 48, width: 260, height: 38)
        bar.autoresizingMask = [.flexibleTopMargin, .flexibleLeftMargin, .flexibleRightMargin]
        for type in [BlockType.grass, .stone, .wood, .leaves, .sand] {
            let button = UIButton(type: .system)
            button.backgroundColor = type.color
            button.layer.cornerRadius = 6
            button.setTitle(type.title, for: .normal)
            button.setTitleColor(.white, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 9, weight: .bold)
            button.addAction(UIAction { [weak self] _ in self?.selected = type }, for: .touchUpInside)
            bar.addArrangedSubview(button)
        }
        view.addSubview(bar)
    }

    private func addButton(_ title: String, x: CGFloat, y: CGFloat, width: CGFloat = 58, action: Selector) {
        let button = UIButton(type: .system)
        let actualY = y < 0 ? view.bounds.height + y : y
        let actualX = x < 0 ? view.bounds.width + x : x
        button.frame = CGRect(x: actualX, y: actualY, width: width, height: 54)
        button.autoresizingMask = [.flexibleTopMargin, .flexibleLeftMargin]
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .boldSystemFont(ofSize: 19)
        button.tintColor = .white
        button.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        button.layer.cornerRadius = 10
        button.addTarget(self, action: action, for: .touchUpInside)
        view.addSubview(button)
    }

    @objc private func lookAround(_ gesture: UIPanGestureRecognizer) {
        let point = gesture.location(in: view)
        if point.x < view.bounds.width * 0.38 { return }
        let delta = gesture.translation(in: view)
        yaw -= Float(delta.x) * 0.006
        pitch = max(-1.0, min(1.0, pitch - Float(delta.y) * 0.004))
        gesture.setTranslation(.zero, in: view)
        cameraNode.eulerAngles = SCNVector3(pitch, yaw, 0)
    }

    @objc private func moveForward() { moveZ = -1; stepMove() }
    @objc private func moveBackward() { moveZ = 1; stepMove() }
    @objc private func moveLeft() { moveX = -1; stepMove() }
    @objc private func moveRight() { moveX = 1; stepMove() }

    private func stepMove() {
        let speed: Float = 1.2
        let forward = SCNVector3(-sin(yaw), 0, -cos(yaw))
        let right = SCNVector3(cos(yaw), 0, -sin(yaw))
        cameraNode.position.x += (forward.x * moveZ + right.x * moveX) * speed
        cameraNode.position.z += (forward.z * moveZ + right.z * moveX) * speed
        moveX = 0
        moveZ = 0
    }

    @objc private func breakBlock() {
        guard let target = aimedBlock() else { message.text = "Наведи прицел на блок"; return }
        world.removeBlock(x: target.0, y: target.1, z: target.2)
    }

    @objc private func placeBlock() {
        guard let target = aimedBlock() else { message.text = "Рядом нет блока"; return }
        let direction = cameraNode.presentation.worldFront
        let offsets: (Int, Int, Int)
        if abs(direction.x) > abs(direction.y) && abs(direction.x) > abs(direction.z) {
            offsets = (direction.x > 0 ? -1 : 1, 0, 0)
        } else if abs(direction.y) > abs(direction.z) {
            offsets = (0, direction.y > 0 ? -1 : 1, 0)
        } else {
            offsets = (0, 0, direction.z > 0 ? -1 : 1)
        }
        world.addBlock(x: target.0 + offsets.0, y: target.1 + offsets.1, z: target.2 + offsets.2, type: selected)
    }

    private func aimedBlock() -> (Int, Int, Int)? {
        let origin = cameraNode.presentation.worldPosition
        let direction = cameraNode.presentation.worldFront
        let end = SCNVector3(origin.x + direction.x * 5, origin.y + direction.y * 5, origin.z + direction.z * 5)
        let hits = sceneView.hitTestWithSegment(from: origin, to: end, options: [.rootNode: world.root])
        guard let name = hits.first?.node.name else { return nil }
        let parts = name.split(separator: ",").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return (parts[0], parts[1], parts[2])
    }

    @objc private func saveWorld() {
        world.save()
        message.text = "Мир сохранён!"
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let delta = min(0.05, time - (lastTime == 0 ? time : lastTime))
        lastTime = time
        _ = delta
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        world.save()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}
