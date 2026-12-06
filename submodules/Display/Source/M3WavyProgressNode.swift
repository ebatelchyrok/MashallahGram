import Foundation
import UIKit
import AsyncDisplayKit

/// M3 Expressive linear loading indicator: a sine wave that travels along its
/// width. Used for indeterminate loading surfaces when the M3 theme is active
/// (empty states); determinate progress keeps the stock radial node.
public final class M3WavyProgressNode: ASDisplayNode {
    private let waveLayer = CAShapeLayer()
    private var displayLink: CADisplayLink?
    private var phase: CGFloat = 0.0
    
    /// Line color. Defaults to the tint color of the hosting view.
    public var lineColor: UIColor = .clear {
        didSet {
            self.waveLayer.strokeColor = self.lineColor.cgColor
        }
    }
    
    public override init() {
        super.init()
        
        self.isOpaque = false
        self.waveLayer.fillColor = nil
        self.waveLayer.lineWidth = 2.5
        self.waveLayer.lineCap = .round
        self.layer.addSublayer(self.waveLayer)
    }
    
    public override func didLoad() {
        super.didLoad()
        
        self.waveLayer.strokeColor = self.lineColor.cgColor
    }
    
    public override func layout() {
        super.layout()
        
        self.waveLayer.frame = self.bounds
        self.updatePath()
    }
    
    private func updatePath() {
        let width = self.bounds.width
        let height = self.bounds.height
        guard width > 0.0 && height > 0.0 else {
            self.waveLayer.path = nil
            return
        }
        let midY = height / 2.0
        let amplitude = min(4.0, height / 2.0 - 1.0)
        let wavelength: CGFloat = 28.0
        let path = UIBezierPath()
        var x: CGFloat = 0.0
        var first = true
        while x <= width {
            let y = midY + amplitude * sin((x / wavelength) * 2.0 * CGFloat.pi + self.phase)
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
        guard self.displayLink == nil else {
            return
        }
        let link = CADisplayLink(target: self, selector: #selector(self.tick))
        link.add(to: .main, forMode: .common)
        self.displayLink = link
    }
    
    public func stopAnimating() {
        self.displayLink?.invalidate()
        self.displayLink = nil
    }
    
    @objc private func tick() {
        self.phase += 0.18
        self.updatePath()
    }
    
    public override func willEnterHierarchy() {
        super.willEnterHierarchy()
        
        self.startAnimating()
    }
    
    public override func didExitHierarchy() {
        super.didExitHierarchy()
        
        self.stopAnimating()
    }
}
