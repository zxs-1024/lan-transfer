import Foundation

public enum PhonePage {
    public static func html(snapshot: SharedSnapshot, token: String = "") -> String {
        let payload = PublicState.from(snapshot: snapshot, token: token).encodedInlineJSONString()
        return PhonePageAssets.renderHTML(payloadJSON: payload)
    }
}
