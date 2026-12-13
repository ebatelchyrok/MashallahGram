import Foundation
import Postbox
        
public class ForwardOptionsMessageAttribute: MessageAttribute {
    public let hideNames: Bool
    public let hideCaptions: Bool
    // Extera (SAM-15.1): additive optionals, nil = stock behavior.
    public let hideSender: Bool?
    public let sendWithoutQuote: Bool?
    public let editedCaption: String?
    
    public init(hideNames: Bool, hideCaptions: Bool, hideSender: Bool? = nil, sendWithoutQuote: Bool? = nil, editedCaption: String? = nil) {
        self.hideNames = hideNames
        self.hideCaptions = hideCaptions
        self.hideSender = hideSender
        self.sendWithoutQuote = sendWithoutQuote
        self.editedCaption = editedCaption
    }
    
    required public init(decoder: PostboxDecoder) {
        self.hideNames = decoder.decodeBoolForKey("hideNames", orElse: false)
        self.hideCaptions = decoder.decodeBoolForKey("hideCaptions", orElse: false)
        self.hideSender = decoder.decodeOptionalBoolForKey("exHideSender")
        self.sendWithoutQuote = decoder.decodeOptionalBoolForKey("exNoQuote")
        self.editedCaption = decoder.decodeOptionalStringForKey("exCaption")
    }
    
    public func encode(_ encoder: PostboxEncoder) {
        encoder.encodeBool(self.hideNames, forKey: "hideNames")
        encoder.encodeBool(self.hideCaptions, forKey: "hideCaptions")
        if let hideSender = self.hideSender {
            encoder.encodeBool(hideSender, forKey: "exHideSender")
        } else {
            encoder.encodeNil(forKey: "exHideSender")
        }
        if let sendWithoutQuote = self.sendWithoutQuote {
            encoder.encodeBool(sendWithoutQuote, forKey: "exNoQuote")
        } else {
            encoder.encodeNil(forKey: "exNoQuote")
        }
        if let editedCaption = self.editedCaption {
            encoder.encodeString(editedCaption, forKey: "exCaption")
        } else {
            encoder.encodeNil(forKey: "exCaption")
        }
    }
}
