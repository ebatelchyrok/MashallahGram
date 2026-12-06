import Foundation
import UIKit
import AsyncDisplayKit

/// M3 Expressive linear loading indicator: a sine wave that travels along a
/// rounded track. Used for indeterminate loading surfaces when the M3 theme is
/// active (empty states); determinate progress keeps the stock radial node.
public final class M3WavyProgressNode: ASDisplayNode {
    /// Proportions tuned to the M3 expressive wavy specimen (thin stroke, one
    /// wave per ~28pt, low amplitude). Exact specimen metrics are verified
    /// against simulator frames (see the M3 checklist), not unit tests.
    private static let strokeWidth: CGFloat = 2.5
    private static let wavelength: CGFloat = 28.0
    private static let maxAmplitude: CGFloat = 4.0
    private static let phaseStep: CGFloat = 0.18
    private static let trackAlpha: CGFloat = 0.25

    private let trackLayer = CAShapeLayer()
    private let waveLayer = CAShapeLayer()
    private var displayLink: CADisplayLink?
    private var linkTarget: M3WavyLinkTarget?
    private var phase: CGFloat = 0.0

    /// Line color. Defaults to the tint color of the hosting view.
    public var lineColor: UIColor = .clear {
        didSet {
            self.waveLayer.strokeColor = self.lineColor.cgColor
            self.updateTrackColor()
        }
    }

    /// Track color (nil hides the track). Set to a surface-container tone by
    /// owners so the active wave reads as a segment of the M3 linear
    /// indicator rather than a free-floating sine.
    public var trackColor: UIColor? {
        didSet {
            self.updateTrackColor()
        }
    }

    public override init() {
        super.init()

        self.isOpaque = false
        self.trackLayer.fillColor = nil
        self.trackLayer.lineWidth = M3WavyProgressNode.strokeWidth
        self.trackLayer.lineCap = .round
        self.waveLayer.fillColor = nil
        self.waveLayer.lineWidth = M3WavyProgressNode.strokeWidth
        self.waveLayer.lineCap = .round
        self.layer.addSublayer(self.trackLayer)
        self.layer.addSublayer(self.waveLayer)
    }

    deinit {
        self.displayLink?.invalidate()
    }

    public override func didLoad() {
        super.didLoad()

        self.waveLayer.strokeColor = self.lineColor.cgColor
        self.updateTrackColor()
    }

    public override func layout() {
        super.layout()

        self.trackLayer.frame = self.bounds
        self.waveLayer.frame = self.bounds
        self.updatePath()
    }

    private func updateTrackColor() {
        if let trackColor = self.trackColor {
            self.trackLayer.strokeColor = trackColor.cgColor
        } else {
            self.trackLayer.strokeColor = self.lineColor.withAlphaComponent(M3WavyProgressNode.trackAlpha).cgColor
        }
    }

    private func updatePath() {
        let width = self.bounds.width
        let height = self.bounds.height
        guard width > 0.0 && height > 0.0 else {
            self.trackLayer.path = nil
            self.waveLayer.path = nil
            return
        }
        let midY = height / 2.0
        let trackPath = UIBezierPath()
        trackPath.move(to: CGPoint(x: M3WavyProgressNode.strokeWidth / 2.0, y: midY))
        trackPath.addLine(to: CGPoint(x: width - M3WavyProgressNode.strokeWidth / 2.0, y: midY))
        self.trackLayer.path = trackPath.cgPath

        let amplitude = min(M3WavyProgressNode.maxAmplitude, height / 2.0 - 1.0)
        let path = UIBezierPath()
        var x: CGFloat = 0.0
        var first = true
        while x <= width {
            let y = midY + amplitude * sin((x / M3WavyProgressNode.wavelength) * 2.0 * CGFloat.pi + self.phase)
            if first {
                path.move(to: CGPoint(x: x, y: y))
                first = false
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
            x += 2.0
        }
        self.waveLayer.path = path.cgPath
    }

    public func startAnimating() {
        guard self.displayLink == nil, !self.isHidden else {
            return
        }
        let target = M3WavyLinkTarget(node: self)
        let link = CADisplayLink(target: target, selector: #selector(M3WavyLinkTarget.tick))
        link.add(to: .main, forMode: .common)
        self.linkTarget = target
        self.displayLink = link
    }

    public func stopAnimating() {
        self.displayLink?.invalidate()
        self.displayLink = nil
        self.linkTarget = nil
    }

    fileprivate func tick() {
        self.phase += M3WavyProgressNode.phaseStep
        self.updatePath()
    }

    public override func willEnterHierarchy() {
        super.willEnterHierarchy()

        // Hidden (stock-path) owners keep the node in the tree: don't burn
        // frames until it is actually visible.
        if !self.isHidden {
            self.startAnimating()
        }
    }

    public override func didExitHierarchy() {
        super.didExitHierarchy()

        self.stopAnimating()
    }
}

/// CADisplayLink retains its target, so pointing it at the node would pin the
/// node for the link's lifetime. This proxy breaks the cycle: the link holds
/// the proxy, the proxy holds the node weakly, and the node drops both on stop.
private final class M3WavyLinkTarget: NSObject {
    weak var node: M3WavyProgressNode?

    init(node: M3WavyProgressNode) {
        self.node = node
    }

    @objc func tick() {
        self.node?.tick()
    }
}
