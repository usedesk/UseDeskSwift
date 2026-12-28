//
//  UDTextView.swift
//  UseDesk_SDK_Swift

import Foundation
import UIKit
class UDTextView: UITextView {
    
    var isNeedCustomTextContainerInset = false
    var customTextContainerInset: UIEdgeInsets = .zero
    
    override func layoutSubviews() {
        if isNeedCustomTextContainerInset {
            self.textContainerInset = customTextContainerInset
            self.textContainer.lineFragmentPadding = 0
            self.contentInset.top = customTextContainerInset.top
        }
    }
}
