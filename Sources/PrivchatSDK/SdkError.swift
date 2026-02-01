// swiftlint:disable all
import Foundation

/// 统一 SDK 错误模型，符合 [SDK_API_CONTRACT](docs/SDK_API_CONTRACT.md)
/// 与 FFI PrivchatError 一一对应，业务层使用此类型
public enum SdkError: Error, LocalizedError, Sendable {
    case generic(message: String)
    case database(message: String)
    case network(message: String, code: Int32)
    case authentication(reason: String)
    case invalidParameter(field: String, message: String)
    case timeout(timeoutSecs: UInt64)
    case disconnected
    case notInitialized
    case uploadFailed(message: String)
    case permissionDenied(message: String)

    public var errorDescription: String? {
        switch self {
        case .generic(let msg): return "Generic: \(msg)"
        case .database(let msg): return "Database: \(msg)"
        case .network(let msg, let code): return "Network: \(msg) (code: \(code))"
        case .authentication(let reason): return "Authentication: \(reason)"
        case .invalidParameter(let field, let msg): return "InvalidParameter \(field): \(msg)"
        case .timeout(let secs): return "Timeout after \(secs)s"
        case .disconnected: return "Disconnected"
        case .notInitialized: return "Not initialized"
        case .uploadFailed(let msg): return "Upload failed: \(msg)"
        case .permissionDenied(let msg): return "Permission denied: \(msg)"
        }
    }
}

extension SdkError {
    /// 从 FFI PrivchatError 转换（FFI 使用 PascalCase）
    public init(_ ffi: PrivchatError) {
        switch ffi {
        case .Generic(let msg): self = .generic(message: msg)
        case .Database(let msg): self = .database(message: msg)
        case .Network(let msg, let code): self = .network(message: msg, code: code)
        case .Authentication(let reason): self = .authentication(reason: reason)
        case .InvalidParameter(let field, let msg): self = .invalidParameter(field: field, message: msg)
        case .Timeout(let timeoutSecs): self = .timeout(timeoutSecs: timeoutSecs)
        case .Disconnected: self = .disconnected
        case .NotInitialized: self = .notInitialized
        }
    }

    /// 从任意 Error 转换（兜底）
    public static func from(_ error: Error) -> SdkError {
        if let ffi = error as? PrivchatError {
            return SdkError(ffi)
        }
        return .generic(message: error.localizedDescription)
    }
}
