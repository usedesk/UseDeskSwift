//
//  UDSocketResponse.swift
//  UseDesk_SDK_Swift

import Foundation
import UIKit
import MarkdownKit
import SwiftSoup

private let kSocketEventInited = "@@chat/current/INITED"
private let kSocketEventCallbackAnswer = "@@chat/current/CALLBACK_ANSWER"
private let kSocketEventChangeMessage = "@@chat/current/CHANGE_MESSAGE"

class UDSocketResponse {
    
    // MARK: - Public Methods
    public class func actionItited(_ data: [Any]?, model: UseDeskModel, historyMessagesBlock: @escaping ([UDMessage]) -> Void, serverTokenBlock: @escaping (String) -> Void, setClientBlock: @escaping () -> Void) {
        let dicServer = data?[0] as? [AnyHashable : Any]
        
        var serverToken = ""
        let setup = dicServer?["setup"] as? [AnyHashable : Any]
        
        if dicServer?["token"] != nil {
            serverToken = dicServer?["token"] as? String ?? ""
            serverTokenBlock(serverToken)
        }
        
        if setup != nil {
            let historyMessages = getHistoryMessages(data: setup!, model: model)
            historyMessagesBlock(historyMessages)
            setClientBlock()
        }
    }
    
    public class func isNoOperators(_ data: [Any]?) -> Bool {
        let dicServer = data?[0] as? [AnyHashable : Any]

        let setup = dicServer?["setup"] as? [AnyHashable : Any]
        if setup != nil {
            let noOperators = setup?["noOperators"]
            if let noOperatorsBool = noOperators as? Bool {
                if noOperatorsBool == true {
                    return true
                }
            } else if let noOperatorsInt = noOperators as? Int {
                if noOperatorsInt == 1 {
                    return true
                }
            }
            let message = dicServer?["message"] as? [AnyHashable : Any]
            if message != nil {
                let payload = message?["payload"] as? [AnyHashable : Any]
                if payload != nil {
                    let noOperators = payload?["noOperators"]
                    if noOperators != nil {
                        return true
                    }
                }
            }
        }
        return false
    }
    
    public class func actionItitedCallbackSettings(_ data: [Any]?, callbackSettingsBlock: @escaping (UDCallbackSettings) -> Void) -> UDCallbackSettings {
        let callbackSettings = UDCallbackSettings()
        let dicServer = data?[0] as? [AnyHashable : Any]
        let setup = dicServer?["setup"] as? [AnyHashable : Any]
        if setup != nil {
            if let callback_settings = setup!["callback_settings"] as? [AnyHashable : Any] {
                if let work_type = callback_settings["work_type"] as? String {
                    callbackSettings.typeString = work_type
                    if callbackSettings.type == .always_and_chat {
                        if let ticket = setup!["ticket"] as? [AnyHashable : Any] {
                            if let statusNumber = ticket["status_id"] as? Int {
                                if statusNumber == 1 || statusNumber == 5 || statusNumber == 6 || statusNumber == 8 {
                                    callbackSettings.typeString = "NEVER"
                                }
                            }
                        }
                    }
                }
                if let callback_title = callback_settings["callback_title"] as? String {
                    callbackSettings.title = callback_title
                }
                if let callback_greeting = callback_settings["callback_greeting"] as? String {
                    callbackSettings.greeting = callback_greeting
                }
                if let topics_title = callback_settings["topics_title"] as? String {
                    callbackSettings.titleTopics = topics_title
                }
                if let topics = callback_settings["topics"] as? [Any] {
                    for topicItem in topics {
                        if let topic = topicItem as? [String : Any] {
                            let callbackTopic = UDCallbackTopic()
                            if let text = topic["text"] as? String {
                                callbackTopic.text = text
                            }
                            if let checked = topic["checked"] as? Int {
                                if checked == 1 {
                                    callbackTopic.isChecked = true
                                }
                            }
                            callbackSettings.topics.append(callbackTopic)
                        }
                    }
                }
                if let topics_required = callback_settings["topics_required"] as? Int {
                    callbackSettings.isRequiredTopic = topics_required == 1 ? true : false
                }
                if let custom_fields = callback_settings["custom_fields"] as? [Any] {
                    for (index, custom_fieldItem) in custom_fields.enumerated() {
                        if let custom_field = custom_fieldItem as? [String : Any] {
                            let сallbackCustomField = UDCallbackCustomField()
                            сallbackCustomField.key = "custom_field_\(index)"
                            if let placeholder = custom_field["placeholder"] as? String {
                                сallbackCustomField.title = placeholder
                            }
                            if let placeholder = custom_field["required"] as? Int {
                                if placeholder == 1 {
                                    сallbackCustomField.isRequired = true
                                }
                            }
                            if let checked = custom_field["checked"] as? Int {
                                if checked == 1 {
                                    сallbackCustomField.isChecked = true
                                }
                            }
                            callbackSettings.customFields.append(сallbackCustomField)
                        }
                    }
                }
                callbackSettingsBlock(callbackSettings)
            }
        }
        return callbackSettings
    }
    
    public class func isAddInit(_ data: [Any]?) -> Bool {
        
        let dicServer = data?[0] as? [AnyHashable : Any]
        
        let type = dicServer?["type"] as? String
        if type == nil {
            return false
        }
        if (type == kSocketEventInited) {
            return true
        }
        return false
    }
    
    public class func actionFeedbackAnswer(_ data: [Any]?, feedbackAnswerMessageBlock: UDFeedbackAnswerMessageBlock?) {
        let dicServer = data?[0] as? [AnyHashable : Any]
        
        let type = dicServer?["type"] as? String
        if type == nil {
            return
        }
        if !(type == kSocketEventCallbackAnswer) {
            return
        }
        
        let answer = dicServer?["answer"] as? [AnyHashable : Any]
        if (feedbackAnswerMessageBlock != nil) {
            feedbackAnswerMessageBlock!(answer?["status"] as! Bool)
        }
    }
    
    public class func actionAddMessage(_ data: [Any]?, newMessageBlock: UDMessageBlock?, feedbackMessageBlock: UDFeedbackMessageBlock?, sendAdditionalFieldsBlock: () -> Void, isSendedAdditionalField: Bool,  model: UseDeskModel) {
        let dicServer = data?[0] as? [AnyHashable : Any]
        let type = dicServer?["type"] as? String
        if type == nil || type == kSocketEventChangeMessage {
            return
        }

        let message = dicServer?["message"] as? [AnyHashable : Any]

        if message != nil {
            if (message?["chat"] is NSNull) {
                return
            }
            var parsedMessage: UDMessage? = nil
            var messageFile: UDMessage? = nil
            var messagesImageLink: [UDMessage] = []
            var textWithoutLinkImage: String? = nil
            var linksImage: [String] = []
            if var text = message!["text"] as? String {
                (linksImage, textWithoutLinkImage) = parseText(text)
                for index in 0..<linksImage.count {
                    text = text.replacingOccurrences(of: linksImage[index], with: "")
                    if let messageImageLink = UDSocketResponse.parseFileMessageDic(message, withImageUrl: linksImage[index], numberImageUrl: index) {
                        messagesImageLink.append(messageImageLink)
                    }
                }
            }
            if (message!["file"] as? [AnyHashable : Any] ) != nil {
                messageFile = parseFileMessageDic(message)
            }
            parsedMessage = parseMessageDic(message, textWithoutLinkImage: textWithoutLinkImage, model: model)

            var isAddMessage = false
            if parsedMessage != nil {
                if parsedMessage?.type == UD_TYPE_Feedback && (feedbackMessageBlock != nil) {
                    feedbackMessageBlock!(parsedMessage)
                    isAddMessage = true
                    return
                } else {
                    if newMessageBlock != nil && parsedMessage!.text != "​" {
                        newMessageBlock?(parsedMessage)
                        isAddMessage = true
                    }
                }
            }
            if messageFile != nil {
                newMessageBlock!(messageFile!)
                isAddMessage = true
            }
            for imageMessage in messagesImageLink {
                newMessageBlock!(imageMessage)
                isAddMessage = true
            }
            if isAddMessage && model.token.count > 0 && !isSendedAdditionalField {
                sendAdditionalFieldsBlock()
            }
        }
    }
    
    @discardableResult
    public class func actionChangeMessage(_ data: [Any]?, model: UseDeskModel, editedMessageBlock: (Int, UDMessage?) -> Void, deletedMessageBlock: (Int) -> Void) -> Bool {
        guard let dicServer = data?[0] as? [AnyHashable : Any],
              dicServer["type"] as? String == kSocketEventChangeMessage else { return false }
        guard let message = dicServer["message"] as? [AnyHashable : Any],
              let id = message["id"] as? Int, id != 0 else { return true }

        switch message["status"] as? String {
        case "edited":
            guard let text = message["text"] as? String else { return true }
            let dic: [AnyHashable : Any] = ["id": id, "text": text, "type": "operator_to_client"]
            let (_, textWithoutLinkImage) = parseText(text)
            editedMessageBlock(id, parseMessageDic(dic, textWithoutLinkImage: textWithoutLinkImage, model: model))
        case "deleted":
            deletedMessageBlock(id)
        default:
            break
        }
        return true
    }
    
    public class func getHistoryMessages(data: [AnyHashable : Any], model: UseDeskModel) -> [UDMessage] {
        guard let messages = data["messages"] as? [Any] else {return []}
        return parseMessages(messages, model: model)
    }
    
    public class func parseMessages(_ messagesJson: [Any], model: UseDeskModel) -> [UDMessage] {
        var messages: [UDMessage] = []
        let fileMessageIds = messageIdsForSeparateFiles(messagesJson)
        for (indexMess, mess) in messagesJson.enumerated() {
            var parsedMessage: UDMessage? = nil
            var messageFile: UDMessage? = nil
            var messagesImageLink: [UDMessage] = []
            if let message = mess as? [AnyHashable : Any] {
                var textWithoutLinkImage: String? = nil
                var linksImage: [String] = []
                if var text = message["text"] as? String {
                    (linksImage, textWithoutLinkImage) = parseText(text)
                    for index in 0..<linksImage.count {
                        text = text.replacingOccurrences(of: linksImage[index], with: "")
                        if let messageImageLink = UDSocketResponse.parseFileMessageDic(message, withImageUrl: linksImage[index], numberImageUrl: index) {
                            messagesImageLink.append(messageImageLink)
                        }
                    }
                }
                if (message["file"] as? [AnyHashable : Any] ) != nil {
                    messageFile = UDSocketResponse.parseFileMessageDic(message)
                    if let messageId = fileMessageIds[indexMess] {
                        messageFile?.id = messageId
                    }
                }
                parsedMessage = UDSocketResponse.parseMessageDic(message, textWithoutLinkImage: textWithoutLinkImage, model: model)
            }
            if parsedMessage != nil && parsedMessage!.text != "​" {
                messages.append(parsedMessage!)
            }
            for imageMessage in messagesImageLink {
                messages.append(imageMessage)
            }
            if messageFile != nil {
                messages.append(messageFile!)
            }
        }
        
        return messages
    }
    
    // MARK: - Private Methods
    private class func messageIdsForSeparateFiles(_ messagesJson: [Any]) -> [Int : Int] {
        let items = messagesJson.map { $0 as? [AnyHashable : Any] }
        func isSeparateFile(_ item: [AnyHashable : Any]?) -> Bool {
            guard let file = item?["file"] as? [AnyHashable : Any], let id = item?["id"] as? Int else { return false }
            return id == file["fileId"] as? Int
        }
        var result: [Int : Int] = [:]
        for index in items.indices where isSeparateFile(items[index]) {
            var indexNext = index + 1
            while indexNext < items.count && isSeparateFile(items[indexNext]) {
                indexNext += 1
            }
            guard indexNext < items.count,
                  let file = items[index], let next = items[indexNext],
                  let messageId = next["id"] as? Int, messageId != 0,
                  next["type"] as? String == file["type"] as? String,
                  isCloseDates(file["createdAt"] as? String, next["createdAt"] as? String) else { continue }
            result[index] = messageId
        }
        return result
    }
    
    private class func isCloseDates(_ first: String?, _ second: String?) -> Bool {
        guard let first = first, let second = second else { return false }
        if first == second { return true }
        let formatter = ISO8601DateFormatter()
        guard let firstDate = formatter.date(from: first), let secondDate = formatter.date(from: second) else { return false }
        return abs(firstDate.timeIntervalSince(secondDate)) <= 10
    }
    
    private class func parseFileMessageDic(_ mess: [AnyHashable : Any]?, withImageUrl imageUrl: String? = nil, numberImageUrl: Int? = nil) -> UDMessage? {
        let fileMessage = UDMessage(text: "", incoming: false)
        fileMessage.statusSend = UD_STATUS_SEND_SUCCEED
        let createdAt = mess?["createdAt"] as? String ?? ""
        let dateFormatter = DateFormatter()
        dateFormatter.locale = .current
        dateFormatter.timeZone = TimeZone.current
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        if dateFormatter.date(from: createdAt) == nil {
            dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        }
        if createdAt != "" {
            if dateFormatter.date(from: createdAt) != nil {
                fileMessage.date = dateFormatter.date(from: createdAt)!
            } else {
                dateFormatter.locale = Locale(identifier: "en_US_POSIX")
                if dateFormatter.date(from: createdAt) != nil {
                    fileMessage.date = dateFormatter.date(from: createdAt)!
                }
            }
        }
        if let type = mess?["type"] as? String {
            fileMessage.typeSenderMessageString = type
        }
        fileMessage.incoming = (fileMessage.typeSenderMessage == .operator_to_client || fileMessage.typeSenderMessage == .bot_to_client) ? true : false
        fileMessage.name = mess?["name"] as? String ?? ""
        if fileMessage.typeSenderMessage == .operator_to_client {
            if let operatorId = mess?["type"] as? Int {
                fileMessage.operatorId = operatorId
            }
        }
        if let payload = mess?["payload"] as? [AnyHashable : Any] {
            if let avatar = payload["avatar"] as? String {
                fileMessage.avatar = avatar
            }
            if payload["message_id"] != nil {
                fileMessage.loadingMessageId = payload["message_id"] as? String ?? ""
            }
        }
        fileMessage.id = mess?["id"] as? Int ?? 0
        let fileDic = mess?["file"] as? [AnyHashable : Any]
        if let url = imageUrl, let numberImage = numberImageUrl {
            let imageUrlLowercased = imageUrl!.lowercased()
            if imageUrlLowercased.contains(".png") || imageUrlLowercased.contains(".gif") || imageUrlLowercased.contains(".jpg") || imageUrlLowercased.contains(".jpeg") || imageUrlLowercased.contains(".heic") || imageUrlLowercased.contains(".webp") {
                fileMessage.type = UD_TYPE_PICTURE
                let file = UDFile()
                file.urlFile = url
                file.id = fileMessage.id + numberImage
                fileMessage.file = file
            } else {
                return nil
            }
        } else if fileDic != nil {
            let file = UDFile()
            file.urlFile = fileDic?["content"] as! String
            file.name = fileDic?["name"] as! String
            let typeFileString = fileDic?["type"] as! String
            file.typeString = typeFileString
            switch typeFileString {
            case "image":
                file.type = .image
            case "video":
                file.type = .video
            default:
                file.type = .file
            }
            file.size = fileDic?["size"] as? String ?? ""
            file.id = fileDic?["fileId"] as? Int ?? 0
            fileMessage.file = file
            fileMessage.status = UD_STATUS_LOADING
            var type = ""
            if (fileDic?["file_name"] as? String ?? "") != "" {
                type = URL.init(string: fileDic?["file_name"] as? String ?? "")?.pathExtension ?? ""
            }
            if (fileDic?["fullLink"] as? String ?? "") != "" {
                type = URL.init(string: fileDic?["fullLink"] as? String ?? "")?.pathExtension ?? ""
            }
            if typeFileString.contains("image") || isImage(of: type) || isImage(of: typeFileString) {
                fileMessage.type = UD_TYPE_PICTURE
            } else if typeFileString.contains("video") || isVideo(of: type) || isVideo(of: typeFileString) {
                fileMessage.type = UD_TYPE_VIDEO
                fileMessage.file.typeExtension = type
                file.type = .video
            } else {
                fileMessage.type = UD_TYPE_File
            }
        } else {
            return nil
        }
        return fileMessage
    }
        
    class func parseMessageDic(_ mess: [AnyHashable : Any]?, textWithoutLinkImage: String? = nil, model: UseDeskModel) -> UDMessage? {
        let parsedMessage = UDMessage(text: "", incoming: false)
        parsedMessage.statusSend = UD_STATUS_SEND_SUCCEED
        let createdAt = mess?["createdAt"] as? String ?? ""
        let dateFormatter = DateFormatter()
        dateFormatter.locale = .current
        dateFormatter.timeZone = TimeZone.current
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        if dateFormatter.date(from: createdAt) == nil {
            dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        }
        if createdAt != "" {
            if let date = dateFormatter.date(from: createdAt) {
                parsedMessage.date = date
            } else {
                dateFormatter.locale = Locale(identifier: "en_US_POSIX")
                if let date = dateFormatter.date(from: createdAt) {
                    parsedMessage.date = date
                }
            }
        }
        if mess?["id"] != nil {
            parsedMessage.id = mess?["id"] as? Int ?? 0
        }
        if let type = mess?["type"] as? String {
            parsedMessage.typeSenderMessageString = type
        }
        parsedMessage.incoming = (parsedMessage.typeSenderMessage == .operator_to_client || parsedMessage.typeSenderMessage == .bot_to_client) ? true : false
        if parsedMessage.typeSenderMessage == .operator_to_client {
            if let operatorId = mess?["type"] as? Int {
                parsedMessage.operatorId = operatorId
            }
        }
        parsedMessage.text = textWithoutLinkImage != nil ? textWithoutLinkImage! : mess?["text"] as? String ?? ""
        if parsedMessage.incoming {
            //Buttons
            let stringsFromButtons = parseMessageFromButtons(text: parsedMessage.text)
            for stringFromButton in stringsFromButtons {
                let button = buttonFromString(stringButton: stringFromButton)
                var textButton = ""
                if button != nil {
                    parsedMessage.buttons.append(button!)
                    if button!.visible {
                        textButton = parsedMessage.text.count > 0 ? " " : ""
                        textButton += button!.title
                    }
                }
                parsedMessage.text = parsedMessage.text.replacingOccurrences(of: stringFromButton, with: textButton)
            }
            //Forms
            let (textWithForms, forms) = UDFormMessageManager.parseForms(from: parsedMessage.text)
            if forms.count > 0 {
                parsedMessage.text = textWithForms.udRemoveFirstAndLastLineBreaksAndSpaces()
                parsedMessage.forms = forms
            }
            //Name
            parsedMessage.name = mess?["name"] as? String ?? ""
        }
        parsedMessage.text = parsedMessage.text.udRemoveMultipleLineBreaks()
        parsedMessage.text = parsedMessage.text.udRemoveFirstAndLastLineBreaksAndSpaces()
        if parsedMessage.text == "" && parsedMessage.buttons.count == 0 && parsedMessage.forms.count == 0 {
            return nil
        }

        if parsedMessage.buttons.count != 0 || parsedMessage.forms.count != 0 {
            parsedMessage.text += "\n"
        }

        if let payload = mess?["payload"] as? [AnyHashable : Any] {
            if let avatar = payload["avatar"] as? String {
                parsedMessage.avatar = avatar
            }
            if let dicCsi = payload["buttons_csi"] as? [AnyHashable : Any], let csi = UDCsi(dic: dicCsi) {
                parsedMessage.type = UD_TYPE_Feedback
                parsedMessage.csi = csi
                if let button = csiButton(userRating: payload["userRating"], csi: csi) {
                    parsedMessage.feedbackRatingId = button.id
                    parsedMessage.text = model.stringFor("CSIReviewSended")
                }
            }
            if payload["message_id"] != nil {
                parsedMessage.loadingMessageId = payload["message_id"] as? String ?? ""
            }
        }
        return parsedMessage
    }
        
    private class func csiButton(userRating: Any?, csi: UDCsi) -> UDCsiButton? {
        var rating = ""
        if let ratingString = userRating as? String {
            rating = ratingString
        } else if let ratingInt = userRating as? Int {
            rating = String(ratingInt)
        }
        guard !rating.isEmpty else { return nil }
        if let button = csi.button(withId: rating) {
            return button
        }
        return csi.buttons.first(where: {$0.label.lowercased() == rating.lowercased()})
    }
    
    private class func parseMessageFromButtons(text: String) -> [String] {
        var results: [String] = []
        guard text.count > 2, text.contains("{{"), text.contains("}}") else { return results }

        var searchStart = text.startIndex
        let endIndex = text.endIndex

        while searchStart < endIndex {
            guard let startRange = text.range(of: "{{", range: searchStart..<endIndex) else { break }
            guard let endRange = text.range(of: "}}", range: startRange.upperBound..<endIndex) else { break }

            let candidate = String(text[startRange.lowerBound..<endRange.upperBound])
            if !UDFormMessageManager.isForm(string: candidate) {
                results.append(candidate)
            }
            searchStart = endRange.upperBound
        }
        
        return results
    }
    
    private class func parseText(_ textPars: String) -> ([String], String?) {
        var text = textPars
        text.udConverDoubleLinks()
        text = text.udRemoveFirstSymbol(with: "\u{200b}")
        text = text.udRemoveLastSymbol(with: "\u{200b}")
        text = text.udRemoveFirstSymbol(with: "\n")
        text = text.udRemoveMultipleLineBreaks()
        text = text.udRemoveLastSymbol(with: "\n")
        text.udConvertUrls()
        if text.udIsHtml() {
            do {
                let doc: Document = try SwiftSoup.parse(text)
                text = try doc.text()
            } catch {}
        }
        let textBeforeRemoveMarkdownUrls = text
        var textWithoutLinkImage: String? = nil
        let linksImage = text.udRemoveMarkdownUrlsAndReturnLinks()
        textWithoutLinkImage = text
        if linksImage.count == 0 {
            textWithoutLinkImage = textBeforeRemoveMarkdownUrls
        }
        return (linksImage, textWithoutLinkImage)
    }
    
    private class func buttonFromString(stringButton: String) -> UDMessageButton? {
        var stringsParameters = [String]()
        var charactersFromParameter = [Character]()
        var index = 9
        var isNameExists = true
        while (index < stringButton.count - 2) && isNameExists {
            let indexString = stringButton.index(stringButton.startIndex, offsetBy: index)
            if stringButton[indexString] == ";" || index == stringButton.count - 3 {
                // если первый параметр(имя) будет равно "" то не создавать кнопку
                if (stringsParameters.count == 0) && (charactersFromParameter.count == 0) {
                    isNameExists = false
                } else {
                    // если последний символ перед ковычками добавляем его в символы параметра
                    if index == stringButton.count - 3 {
                        charactersFromParameter.append(stringButton[indexString])
                    }
                    stringsParameters.append(String(charactersFromParameter))
                    charactersFromParameter = []
                    index += 1
                }
            } else {
                charactersFromParameter.append(stringButton[indexString])
                index += 1
            }
        }

        if isNameExists && (stringsParameters.count > 0) {
            stringsParameters.append(String(charactersFromParameter))
            let button = UDMessageButton()
            button.title = stringsParameters[0]
            if stringsParameters.count > 1 {
                button.url = stringsParameters[1]
            }
            if stringsParameters.count > 3 && stringsParameters[3] == "noshow" {
                button.visible = false
            }
            return button
        } else {
            return nil
        }
    }
    
    private class func isImage(of type: String) -> Bool {
        let typeLowercased = type.lowercased()
        let typesImage = ["gif", "xbm", "jpeg", "jpg", "pct", "bmpf", "ico", "tif", "tiff", "cur", "bmp", "png", "heic", "heif"]
        return typesImage.contains(typeLowercased)
    }
    
    private class func isVideo(of type: String) -> Bool {
        let typeLowercased = type.lowercased()
        let typesImage = ["mpeg", "mp4", "webm", "quicktime", "ogg", "mov", "mpe", "mpg", "mvc", "flv", "avi", "3g2", "3gp2", "vfw", "mpg", "mpeg"]
        return typesImage.contains(typeLowercased)
    }
}
