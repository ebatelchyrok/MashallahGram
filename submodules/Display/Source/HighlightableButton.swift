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
                // A live reset during an active press must also drop the
                // pill morph: otherwise the resting radius hangs around for
                // the next press cycle.
                if let resting = self.pressRestingCornerRadius {
                    self.pressRestingCornerRadius = nil
                    self.layer.cornerRadius = resting
                }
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
    /// Guards the fade-out completion against a re-press that reuses the
    /// overlay; corner radius before the M3 press morph (nil = pill already).
    private var pressOverlayToken = 0
    private var pressRestingCornerRadius: CGFloat?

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
        // This path only runs with an M3 overlay color (stock uses alpha).
        self.pressOverlayToken += 1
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
            overlay.layer.cornerRadius = self.layer.cornerRadius
            overlay.layer.removeAnimation(forKey: "opacity")
            overlay.alpha = 1.0
            overlay.layer.animateAlpha(from: 0.0, to: 1.0, duration: 0.2)
            // M3 shape morphing: ease an explicitly shaped container toward
            // the pill while pressed (0.2 s = M3 short4, with the state fade).
            // The overlay morphs in the same block so its radius never lags
            // the button on morph frames (layoutSubviews alone would trail by
            // the full 0.2 s).
            let pill = floor(self.bounds.height / 2.0)
            if self.layer.cornerRadius > 0.0 && self.layer.cornerRadius < pill {
                self.pressRestingCornerRadius = self.layer.cornerRadius
                UIView.animate(withDuration: 0.2, animations: {
                    self.layer.cornerRadius = pill
                    overlay.layer.cornerRadius = pill
                })
            }
        } else if let overlay = self.pressOverlayView {
            let token = self.pressOverlayToken
            if let resting = self.pressRestingCornerRadius {
                self.pressRestingCornerRadius = nil
                UIView.animate(withDuration: 0.2, animations: {
                    self.layer.cornerRadius = resting
                    overlay.layer.cornerRadius = resting
                })
            }
            overlay.layer.animateAlpha(from: 1.0, to: 0.0, duration: 0.2, completion: { [weak self, weak overlay] _ in
                guard let self, self.pressOverlayToken == token else {
                    return
                }
                if self.pressOverlayView === overlay {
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
                // Same live-reset rule as the view variant: drop the pill
                // morph together with the overlay.
                if let resting = self.m3PressRestingCornerRadius {
                    self.m3PressRestingCornerRadius = nil
                    self.cornerRadius = resting
                }
                self.pressOverlayNode.removeFromSupernode()
            }
        }
    }
    private let pressOverlayNode = ASDisplayNode()
    /// Guards the fade-out completion against a re-press that reuses the
    /// overlay; corner radius before the M3 press morph (nil = pill already).
    private var m3PressToken = 0
    private var m3PressRestingCornerRadius: CGFloat?
    
    private let pointerStyle: PointerStyle?
    public var pointerInteraction: PointerInteraction?
    
    public init(pointerStyle: PointerStyle? = nil) {
        self.pointerStyle = pointerStyle
        super.init()
        
        self.pressOverlayNode.isUserInteractionEnabled = false
    }
    
    /// Applies `m3PressOverlayColor` for `highlighted` (no-op when nil).
    /// M3 mode also morphs an explicitly shaped container toward the pill.
    public func setM3PressOverlayVisible(_ highlighted: Bool) {
        guard let color = self.m3PressOverlayColor else {
            return
        }
        self.m3PressToken += 1
        // 0.2 s = M3 short4, with the state-layer fade.
        let morph = ContainedViewLayoutTransition.animated(duration: 0.2, curve: .easeInOut)
        if highlighted {
            if self.pressOverlayNode.supernode == nil {
                self.insertSubnode(self.pressOverlayNode, at: 0)
            }
            self.pressOverlayNode.backgroundColor = color
            self.pressOverlayNode.frame = self.bounds
            self.pressOverlayNode.layer.removeAnimation(forKey: "opacity")
            self.pressOverlayNode.alpha = 1.0
            self.pressOverlayNode.layer.animateAlpha(from: 0.0, to: 1.0, duration: 0.2)
            let pill = floor(self.bounds.height / 2.0)
            if self.cornerRadius > 0.0 && self.cornerRadius < pill {
                self.m3PressRestingCornerRadius = self.cornerRadius
                morph.updateCornerRadius(node: self, cornerRadius: pill)
                morph.updateCornerRadius(node: self.pressOverlayNode, cornerRadius: pill)
            } else {
                self.pressOverlayNode.cornerRadius = self.cornerRadius
            }
        } else if self.pressOverlayNode.supernode != nil {
            let token = self.m3PressToken
            if let resting = self.m3PressRestingCornerRadius {
                self.m3PressRestingCornerRadius = nil
                morph.updateCornerRadius(node: self, cornerRadius: resting)
                morph.updateCornerRadius(node: self.pressOverlayNode, cornerRadius: resting)
            }
            self.pressOverlayNode.layer.animateAlpha(from: 1.0, to: 0.0, duration: 0.2, completion: { [weak self] _ in
                guard let self, self.m3PressToken == token else {
                    return
                }
                self.pressOverlayNode.removeFromSupernode()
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
