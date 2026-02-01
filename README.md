# Privchat SDK Swift

Apple 平台（iOS / macOS，未来 watchOS / visionOS）的 Privchat SDK，基于 [privchat-ffi](../privchat-sdk) UniFFI 绑定。纯 Swift API，不暴露 UIKit/AppKit，基于 async/await。

**产物**：XCFramework（详见 [ARTIFACT_CONTRACT](../privchat-sdk/docs/ARTIFACT_CONTRACT.md)）

## 前置要求

- Xcode 15+
- Rust + iOS targets:
  ```bash
  rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios
  ```

## 构建 XCFramework

首次使用或 privchat-ffi 更新后需执行：

```bash
# 确保 privchat-sdk 可构建
cd ../privchat-sdk
cargo build -p privchat-ffi --release

# 构建 XCFramework
cd ../privchat-sdk-swift
chmod +x scripts/build_xcframework.sh
./scripts/build_xcframework.sh
```

## 使用

### Swift Package Manager

```swift
dependencies: [
    .package(path: "../privchat-sdk-swift")
]
```

### Sample

```bash
swift run Sample   # macOS
```

源码在 `Sources/Sample`，详见 [sample/README.md](sample/README.md)。功能最小集：connect • bootstrap sync • list sessions • send text • send image • upload progress • retry • reconnect

### 示例

```swift
import PrivchatSDK

let builder = PrivchatConfigBuilder()
    .dataDir(path: "/path/to/data")
    .assetsDir(path: "/path/to/privchat-sdk/assets")
    .serverEndpoint(endpoint: ServerEndpoint(
        protocol: .webSocket,
        host: "127.0.0.1",
        port: 8081,
        path: "/",
        useTls: false
    ))

let client = try PrivchatClient.create(builder: builder)
try client.connect()
try client.runBootstrapSync()
```

## API 契约

遵循 [SDK_API_CONTRACT](../privchat-sdk/docs/SDK_API_CONTRACT.md)。

## 命名与设计原则

- **命名**：`privchat-sdk-swift` 表示语言/生态（Swift / Apple 平台），不按具体 OS（ios/macos）命名，与 supabase-swift、aws-sdk-swift 等一致。
- **API 不暴露 UIKit/AppKit**：业务 API 使用平台无关类型，平台差异由 App 层处理。
- **Swift Concurrency**：公开 API 使用 `async/await`，不引入 Combine 作为必选依赖。
- **多平台一级公民**：不写 iOS-only 假设，重要 API 不依赖 app 生命周期，便于 watchOS / visionOS 扩展。
