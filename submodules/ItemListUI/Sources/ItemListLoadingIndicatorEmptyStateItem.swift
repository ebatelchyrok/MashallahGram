import Foundation
import UIKit
import AsyncDisplayKit
import Display
import TelegramPresentationData
import ActivityIndicator

public final class ItemListLoadingIndicatorEmptyStateItem: ItemListControllerEmptyStateItem {
    let theme: PresentationTheme
    
    public init(theme: PresentationTheme) {
        self.theme = theme
    }
    
    public func isEqual(to: ItemListControllerEmptyStateItem) -> Bool {
        if let to = to as? ItemListLoadingIndicatorEmptyStateItem {
            // A fresh theme object with the same M3 gate and indicator tones
            // is the same empty state; identity alone would keep a stale
            // spinner/wavy and stale accent on a live seed/gate toggle (the
            // controller reuses the node without `node()` when equal).
            return self.theme.m3Active == to.theme.m3Active && self.theme.list.itemAccentColor.isEqual(to.theme.list.itemAccentColor) && self.theme.list.itemBlocksBackgroundColor.isEqual(to.theme.list.itemBlocksBackgroundColor)
        } else {
            return false
        }
    }
    
    public func node(current: ItemListControllerEmptyStateItemNode?) -> ItemListControllerEmptyStateItemNode {
        if let current = current as? ItemListLoadingIndicatorEmptyStateItemNode {
            current.theme = self.theme
            return current
        } else {
            return ItemListLoadingIndicatorEmptyStateItemNode(theme: self.theme)
        }
    }
}

public final class ItemListLoadingIndicatorEmptyStateItemNode: ItemListControllerEmptyStateItemNode {
    public var theme: PresentationTheme {
        didSet {
            self.indicator.type = .custom(self.theme.list.itemAccentColor, 40.0, 2.0, false)
            self.wavy.lineColor = self.theme.list.itemAccentColor
            self.wavy.trackColor = self.theme.list.itemBlocksBackgroundColor
            self.updateIndicatorVisibility()
        }
    }
    private let indicator: ActivityIndicator
    private let wavy: M3WavyProgressNode
    
    private var validLayout: (ContainerViewLayout, CGFloat)?
    
    public init(theme: PresentationTheme) {
        self.theme = theme
        self.indicator = ActivityIndicator(type: .custom(theme.list.itemAccentColor, 22.0, 2.0, false))
        self.wavy = M3WavyProgressNode()
        self.wavy.lineColor = theme.list.itemAccentColor
        self.wavy.trackColor = theme.list.itemBlocksBackgroundColor
        
        super.init()
        
        self.addSubnode(self.indicator)
        self.addSubnode(self.wavy)
        self.updateIndicatorVisibility()
    }
    
    private func updateIndicatorVisibility() {
        let m3 = self.theme.m3Active
        self.indicator.isHidden = m3
        self.wavy.isHidden = !m3
        if m3 {
            // Pre-hierarchy the link would tick on detached layers:
            // willEnterHierarchy starts it once the node is on screen.
            if self.wavy.isNodeLoaded {
                self.wavy.startAnimating()
            }
        } else {
            self.wavy.stopAnimating()
        }
    }
    
    override public func updateLayout(layout: ContainerViewLayout, navigationBarHeight: CGFloat, transition: ContainedViewLayoutTransition) {
        self.validLayout = (layout, navigationBarHeight)
        
        var insets = layout.insets(options: [.statusBar])
        insets.top += navigationBarHeight
        
        let size = CGSize(width: 22.0, height: 22.0)
        transition.updateFrame(node: self.indicator, frame: CGRect(origin: CGPoint(x: layout.safeInsets.left + floor((layout.size.width - layout.safeInsets.left - layout.safeInsets.right - size.width) / 2.0), y: insets.top + floor((layout.size.height - insets.top - insets.bottom - size.height) / 2.0)), size: size))
        let wavySize = CGSize(width: 72.0, height: 12.0)
        transition.updateFrame(node: self.wavy, frame: CGRect(origin: CGPoint(x: layout.safeInsets.left + floor((layout.size.width - layout.safeInsets.left - layout.safeInsets.right - wavySize.width) / 2.0), y: insets.top + floor((layout.size.height - insets.top - insets.bottom - wavySize.height) / 2.0)), size: wavySize))
    }
}
