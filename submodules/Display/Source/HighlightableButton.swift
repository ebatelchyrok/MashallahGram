import Foundation
import UIKit
import AsyncDisplayKit
import UIKitRuntimeUtils

open class HighlightableButton: HighlightTrackingButton {
    /// M3 pressed state layer: when set, highlight shows this color as an
    /// overlay instead of the stock 0.4 alpha dim (nil = stock behavior).
    public var m3PressOverlayColor: UIColor? {
        didSet {
            if self.m3PressOverlayColor == nil {
                self.pressOverlayView?.removeFromSuperview()
                self.pressOverlayView = nil
            } else if let overlay = self.pressOverlayView, let color = self.m3PressOverlayColor {
                overlay.backgroundColor = color
                overlay.frame = self.bounds
                overlay.layer.cornerRadius = self.layer.cornerRadius
            }
        }
    }
    private var pressOverlayView: UIView?

    override public func layoutSubviews() {
        super.layoutSubviews()
        if let overlay = self.pressOverlayView {
            overlay.frame = self.bounds
            overlay.layer.cornerRadius = self.layer.cornerRadius
        }
    }
    
    override public init(frame: CGRect) {
        super.init(frame: frame)
        
        self.legacyAdjustsImageWhenHighlighted = false
        self.legacyAdjustsImageWhenDisabled = false
        self.internalHighligthedChanged = { [weak self] highlighted in
            if let strongSelf = self {
                if let overlayColor = strongSelf.m3PressOverlayColor {
                    strongSelf.setPressOverlayVisible(highlighted, color: overlayColor)
                } else if highlighted {
                    strongSelf.layer.removeAnimation(forKey: "opacity")
                    strongSelf.alpha = 0.4
                } else {
                    strongSelf.alpha = 1.0
                    strongSelf.layer.animateAlpha(from: 0.4, to: 1.0, duration: 0.2)
                }
            }
        }
    }
    
    private func setPressOverlayVisible(_ visible: Bool, color: UIColor) {
        if visible {
            let overlay: UIView
            if let current = self.pressOverlayView {
                overlay = current
            } else {
                overlay = UIView()
                overlay.isUserInteractionEnabled = false
                overlay.layer.cornerRadius = self.layer.cornerRadius
                overlay.layer.masksToBounds = true
                self.pressOverlayView = overlay
                self.insertSubview(overlay, at: 0)
            }
            overlay.backgroundColor = color
            overlay.frame = self.bounds
            overlay.alpha = 1.0
        } else if let overlay = self.pressOverlayView {
            overlay.layer.animateAlpha(from: 1.0, to: 0.0, duration: 0.2, completion: { [weak self, weak overlay] _ in
                if self?.pressOverlayView === overlay {
                    overlay?.removeFromSuperview()
                    self?.pressOverlayView = nil
                }
            })
        }
    }
    
    required public init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

open class HighlightTrackingButtonNode: ASButtonNode {
    private var internalHighlighted = false
    
    public var highligthedChanged: (Bool) -> Void = { _ in }
    
    /// M3 pressed state layer: when set, highlight shows this color as an
    /// overlay instead of the stock alpha dim (nil = stock behavior).
    public var m3PressOverlayColor: UIColor? {
        didSet {
            guard self.pressOverlayNode.supernode != nil else {
                return
            }
            if let color = self.m3PressOverlayColor {
                self.pressOverlayNode.backgroundColor = color
                self.pressOverlayNode.frame = self.bounds
                self.pressOverlayNode.cornerRadius = self.cornerRadius
            } else {
                self.pressOverlayNode.removeFromSupernode()
            }
        }
    }
    private let pressOverlayNode = ASDisplayNode()
    
    private let pointerStyle: PointerStyle?
    public var pointerInteraction: PointerInteraction?
    
    public init(pointerStyle: PointerStyle? = nil) {
        self.pointerStyle = pointerStyle
        super.init()
        
        self.pressOverlayNode.isUserInteractionEnabled = false
    }
    
    /// Applies `m3PressOverlayColor` for `highlighted` (no-op when nil).
    public func setM3PressOverlayVisible(_ highlighted: Bool) {
        guard let color = self.m3PressOverlayColor else {
            return
        }
        if highlighted {
            if self.pressOverlayNode.supernode == nil {
                self.insertSubnode(self.pressOverlayNode, at: 0)
            }
            self.pressOverlayNode.backgroundColor = color
            self.pressOverlayNode.cornerRadius = self.cornerRadius
            self.pressOverlayNode.frame = self.bounds
            self.pressOverlayNode.alpha = 1.0
        } else if self.pressOverlayNode.supernode != nil {
            self.pressOverlayNode.layer.animateAlpha(from: 1.0, to: 0.0, duration: 0.2, completion: { [weak self] _ in
                self?.pressOverlayNode.removeFromSupernode()
            })
        }
    }
    
    open override func didLoad() {
        super.didLoad()
        
        if let pointerStyle = self.pointerStyle {
            self.pointerInteraction = PointerInteraction(node: self, style: pointerStyle)
        }
    }

    /// Keeps a visible press overlay glued to the node: resizes and corner
    /// changes during a press no longer leave a stale overlay behind.
    open override func layout() {
        super.layout()

        if self.pressOverlayNode.supernode != nil {
            self.pressOverlayNode.frame = self.bounds
            self.pressOverlayNode.cornerRadius = self.cornerRadius
        }
    }
    
    open override func beginTracking(with touch: UITouch, with event: UIEvent?) -> Bool {
        if !self.internalHighlighted {
            self.internalHighlighted = true
            self.highligthedChanged(true)
        }
        
        return super.beginTracking(with: touch, with: event)
    }
    
    open override func endTracking(with touch: UITouch?, with event: UIEvent?) {
        if self.internalHighlighted {
            self.internalHighlighted = false
            self.highligthedChanged(false)
        }
        
        super.endTracking(with: touch, with: event)
    }
    
    open override func cancelTracking(with event: UIEvent?) {
        if self.internalHighlighted {
            self.internalHighlighted = false
            self.highligthedChanged(false)
        }
        
        super.cancelTracking(with: event)
    }
    
    open override func touchesCancelled(_ touches: Set<UITouch>?, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        
        if self.internalHighlighted {
            self.internalHighlighted = false
            self.highligthedChanged(false)
        }
    }
}

open class HighlightableButtonNode: HighlightTrackingButtonNode {
    override public init(pointerStyle: PointerStyle? = nil) {
        super.init(pointerStyle: pointerStyle)
        
        self.highligthedChanged = { [weak self] highlighted in
            if let strongSelf = self, !strongSelf.isImplicitlyDisabled {
                if strongSelf.m3PressOverlayColor != nil {
                    strongSelf.setM3PressOverlayVisible(highlighted)
                } else if highlighted {
                    strongSelf.layer.removeAnimation(forKey: "opacity")
                    strongSelf.alpha = 0.4
                } else {
                    strongSelf.alpha = 1.0
                    strongSelf.layer.animateAlpha(from: 0.4, to: 1.0, duration: 0.2)
                }
            }
        }
    }
}
