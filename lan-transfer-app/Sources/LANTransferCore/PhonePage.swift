import Foundation

public enum PhonePage {
    public static func html(
        snapshot: SharedSnapshot,
        token: String = "",
        maxUploadBytes: Int64 = LANServer.defaultMaximumUploadFileBytes
    ) -> String {
        let payload = PublicState.from(
            snapshot: snapshot,
            token: token,
            maxUploadBytes: maxUploadBytes
        ).encodedInlineJSONString()
        return PhonePageAssets.renderHTML(payloadJSON: payload)
    }
}
