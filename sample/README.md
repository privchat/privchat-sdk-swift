# Privchat SDK Swift Sample

SwiftUI 示例，4 页面结构（与 Android 一致），支持 **iOS** 和 **macOS**。

## 页面结构（4 页）

1. **登录/注册页**：服务器地址、账号、密码
2. **主界面**：底部 Tab 切换「会话」和「好友」
3. **会话列表页**：点击进入聊天
4. **好友列表页**：点击创建/进入私聊
5. **会话详情页**：消息列表 + 输入框

## 标准流程

1. 使用输入的服务器地址初始化 SDK
2. connect
3. 登录或注册
4. 使用返回 token 做 authenticate
5. bootstrap sync
6. list sessions
7. 选择对话：send text / send image / upload progress / retry
8. 网络连接状态监听（断连 UI 感知）
9. 断网后自动 reconnect
10. 好友列表

## 运行

```bash
# 1. 先构建 XCFramework（在 privchat-sdk-swift 根目录）
./scripts/build_xcframework.sh

# 2. 用 Xcode 打开示例工程并运行
# 打开 sample/SampleApp.xcworkspace，选择 SampleApp scheme，Run（支持 iOS / macOS）
```
