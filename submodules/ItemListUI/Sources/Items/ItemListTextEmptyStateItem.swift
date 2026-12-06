import Foundation
import UIKit
import AsyncDisplayKit
import Display
import TelegramPresentationData

public final class ItemListTextEmptyStateItem: ItemListControllerEmptyStateItem {
    public let text: String
    public let theme: PresentationTheme
    
    public init(text: String, theme: PresentationTheme) {
        self.text = text
        self.theme = theme
    }
    
    public func isEqual(to: ItemListControllerEmptyStateItem) -> Bool {
        if let to = to as? ItemListTextEmptyStateItem {
            // A fresh theme object with the same M3 gate and supporting-text
            // color is the same empty state; identity alone would invalidate
            // the node on every repaint.
            return self.text == to.text && self.theme.m3Active == to.theme.m3Active && self.theme.list.itemSecondaryTextColor.isEqual(to.theme.list.itemSecondaryTextColor)
        } else {
            return false
        }
    }
    
    public func node(current: ItemListControllerEmptyStateItemNode?) -> ItemListControllerEmptyStateItemNode {
        let result: ItemListTextEmptyStateItemNode
        if let current = current as? ItemListTextEmptyStateItemNode {
            result = current
        } else {
            result = ItemListTextEmptyStateItemNode()
        }
        result.updateText(text: self.text, theme: self.theme)
        return result
    }
}

public final class ItemListTextEmptyStateItemNode: ItemListControllerEmptyStateItemNode {
    private let textNode: ASTextNode
    private var validLayout: (ContainerViewLayout, CGFloat)?
    
    private var text: String?
    private var theme: PresentationTheme?
    
    override public init() {
        self.textNode = ASTextNode()
        self.textNode.isUserInteractionEnabled = false
        
        super.init()
        
        self.addSubnode(self.textNode)
    }
    
    public func updateText(text: String, theme: PresentationTheme) {
        if self.text != text || self.theme !== theme {
            self.text = text
            self.theme = theme
            
            // M3 empty-state body = supporting text role at the bodyMedium
            // size (M3Type role binding); stock (.gray, 14) otherwise.
            let textColor = theme.m3Active ? theme.list.itemSecondaryTextColor : .gray
            let pointSize = theme.m3Active ? m3TypePointSize(.bodyMedium) : 14.0
            self.textNode.attributedText = NSAttributedString(string: text, font: Font.regular(pointSize), textColor: textColor, paragraphAlignment: .center)
            if let validLayout = self.validLayout {
                self.updateLayout(layout: validLayout.0, navigationBarHeight: validLayout.1, transition: .immediate)
            }
        }
    }
    
    override public func updateLayout(layout: ContainerViewLayout, navigationBarHeight: CGFloat, transition: ContainedViewLayoutTransition) {
        self.validLayout = (layout, navigationBarHeight)
        var insets = layout.insets(options: [.statusBar])
        insets.top += navigationBarHeight
        let textSize = self.textNode.measure(CGSize(width: layout.size.width - 40.0 - layout.safeInsets.left - layout.safeInsets.right - layout.intrinsicInsets.left - layout.intrinsicInsets.right, height: max(1.0, layout.size.height - insets.top - insets.bottom)))
        self.textNode.frame = CGRect(origin: CGPoint(x: layout.safeInsets.left + layout.intrinsicInsets.left + floor((layout.size.width - layout.safeInsets.left - layout.safeInsets.right - layout.intrinsicInsets.left - layout.intrinsicInsets.right - textSize.width) / 2.0), y: insets.top + floor((layout.size.height - insets.top - insets.bottom - textSize.height) / 2.0)), size: textSize)
    }
}
