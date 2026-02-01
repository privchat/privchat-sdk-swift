import SwiftUI
import PrivchatSDK

/// Privchat SDK Sample - 4 页面结构
/// 1. 登录/注册页 2. 会话列表页 3. 会话详情页 4. 好友列表页
@main
struct SampleApp: App {
    var body: some Scene {
        WindowGroup {
            SampleRootView()
        }
    }
}

// MARK: - 导航枚举
enum SampleRoute: Hashable {
    case login
    case main
    case chat(channelId: UInt64, channelType: Int32, channelName: String)
}

// MARK: - 根视图（导航容器）
struct SampleRootView: View {
    @State private var path = NavigationPath()
    @State private var serverUrl = "quic://127.0.0.1:8082"
    @State private var username = ""
    @State private var password = ""
    @State private var status = ""
    @State private var connectionState = "未连接"
    @State private var client: PrivchatClient?
    @State private var channels: [ChannelListEntry] = []
    @State private var friends: [FriendEntry] = []
    @State private var selectedChannel: ChannelListEntry?
    @State private var messages: [MessageEntry] = []
    @State private var inputText = ""

    private let deviceId: String = {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("privchat_sample")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("device_id")
        if let existing = try? String(contentsOf: file) { return existing.trimmingCharacters(in: .whitespacesAndNewlines) }
        let id = UUID().uuidString
        try? id.write(to: file, atomically: true, encoding: .utf8)
        return id
    }()

    private var dataDir: String {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("privchat_sample_data")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.path
    }

    private func ensureClient() -> PrivchatClient? {
        if let c = client { return c }
        do {
            let builder = try PrivchatConfigBuilder()
                .dataDir(path: dataDir)
                .serverUrl(url: serverUrl)
                .connectionTimeout(seconds: 30)
                .heartbeatInterval(seconds: 30)
                .debugMode(enabled: true)
            let c = try PrivchatClient.create(builder: builder)
            client = c
            c.setDelegate(delegate: SampleDelegate(
                onState: { s in Task { @MainActor in connectionState = s } },
                onMessage: { _ in
                    Task { @MainActor in
                        if let ch = selectedChannel, let c = client {
                            messages = (try? c.getMessages(channelId: ch.channelId, limit: 50, beforeSeq: nil)) ?? []
                        }
                    }
                }
            ))
            return c
        } catch {
            status = "初始化失败: \(error)"
            return nil
        }
    }

    private func doLogin() {
        guard !username.isEmpty, !password.isEmpty else { status = "请输入账号和密码"; return }
        guard let c = ensureClient() else { status = "无效的服务器地址"; return }
        status = "登录中..."
        Task {
            do {
                try await c.connect()
                let auth = try await c.login(username: username, password: password, deviceId: deviceId)
                try await c.authenticate(userId: auth.userId, token: auth.token, deviceId: deviceId)
                try c.runBootstrapSync()
                let chs = try c.getChannels(limit: 100, offset: 0)
                let frs = try c.getFriends(limit: 100, offset: nil)
                await MainActor.run {
                    channels = chs
                    friends = frs
                    status = "登录成功"
                    path.append(SampleRoute.main)
                }
            } catch {
                await MainActor.run { status = "登录失败: \(error)" }
            }
        }
    }

    private func doRegister() {
        guard !username.isEmpty, !password.isEmpty else { status = "请输入账号和密码"; return }
        guard let c = ensureClient() else { status = "无效的服务器地址"; return }
        status = "注册中..."
        Task {
            do {
                try await c.connect()
                let auth = try await c.register(username: username, password: password, deviceId: deviceId)
                try await c.authenticate(userId: auth.userId, token: auth.token, deviceId: deviceId)
                try c.runBootstrapSync()
                let chs = try c.getChannels(limit: 100, offset: 0)
                let frs = try c.getFriends(limit: 100, offset: nil)
                await MainActor.run {
                    channels = chs
                    friends = frs
                    status = "注册成功"
                    path.append(SampleRoute.main)
                }
            } catch {
                await MainActor.run { status = "注册失败: \(error)" }
            }
        }
    }

    private func disconnect() {
        try? client?.disconnect()
        client = nil
        channels = []
        friends = []
        messages = []
        selectedChannel = nil
        connectionState = "未连接"
        path = NavigationPath()
    }

    var body: some View {
        NavigationStack(path: $path) {
            LoginScreenView(
                serverUrl: $serverUrl,
                username: $username,
                password: $password,
                status: status,
                connectionState: connectionState,
                onLogin: { doLogin() },
                onRegister: { doRegister() }
            )
            .navigationDestination(for: SampleRoute.self) { route in
                switch route {
                case .login:
                    EmptyView()
                case .main:
                    MainTabView(
                        channels: channels,
                        friends: friends,
                        connectionState: connectionState,
                        onChannelClick: { ch in
                            selectedChannel = ch
                            if let c = client {
                                Task {
                                    messages = (try? c.getMessages(channelId: ch.channelId, limit: 50, beforeSeq: nil)) ?? []
                                }
                            }
                            path.append(SampleRoute.chat(channelId: ch.channelId, channelType: Int32(ch.channelType), channelName: ch.name))
                        },
                        onFriendClick: { f in
                            guard let c = client else { return }
                            Task {
                                do {
                                    let result = try c.getOrCreateDirectChannel(peerUserId: f.userId)
                                    await MainActor.run {
                                        let ch = ChannelListEntry(
                                            channelId: result.channelId,
                                            channelType: 1,
                                            name: f.nickname ?? f.username,
                                            lastTs: 0,
                                            notifications: 0,
                                            messages: 0,
                                            mentions: 0,
                                            markedUnread: false,
                                            isFavourite: false,
                                            isLowPriority: false,
                                            avatarUrl: nil,
                                            isDm: true,
                                            isEncrypted: false,
                                            memberCount: 0,
                                            topic: nil,
                                            latestEvent: nil
                                        )
                                        if result.created { channels.append(ch) }
                                        selectedChannel = ch
                                        messages = (try? c.getMessages(channelId: ch.channelId, limit: 50, beforeSeq: nil)) ?? []
                                        path.append(SampleRoute.chat(channelId: ch.channelId, channelType: Int32(ch.channelType), channelName: ch.name))
                                    }
                                } catch {
                                    await MainActor.run { status = "创建对话失败: \(error)" }
                                }
                            }
                        },
                        onDisconnect: { disconnect() }
                    )
                case .chat(let channelId, let channelType, let channelName):
                    ChatScreenView(
                        channelName: channelName,
                        channelId: channelId,
                        channelType: channelType,
                        messages: messages,
                        inputText: $inputText,
                        onSend: {
                            guard !inputText.isEmpty, let c = client else { return }
                            let text = inputText
                            inputText = ""
                            Task {
                                _ = try? c.sendText(channelId: channelId, channelType: channelType, text: text)
                                messages = (try? c.getMessages(channelId: channelId, limit: 50, beforeSeq: nil)) ?? []
                            }
                        },
                        onBack: { path.removeLast() }
                    )
                }
            }
        }
    }
}

// MARK: - 1. 登录/注册页
struct LoginScreenView: View {
    @Binding var serverUrl: String
    @Binding var username: String
    @Binding var password: String
    let status: String
    let connectionState: String
    let onLogin: () -> Void
    let onRegister: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("Privchat Sample").font(.largeTitle).bold()
            
            GroupBox("服务器") {
                TextField("quic://host:port", text: $serverUrl)
                    .textFieldStyle(.roundedBorder)
                    .autocapitalization(.none)
            }
            
            GroupBox("账号") {
                TextField("用户名", text: $username)
                    .textFieldStyle(.roundedBorder)
                    .autocapitalization(.none)
                SecureField("密码", text: $password)
                    .textFieldStyle(.roundedBorder)
            }
            
            HStack(spacing: 16) {
                Button("登录") { onLogin() }
                    .buttonStyle(.borderedProminent)
                Button("注册") { onRegister() }
                    .buttonStyle(.bordered)
            }
            
            if !status.isEmpty {
                Text(status).foregroundColor(.secondary).font(.caption)
            }
            Text("连接状态: \(connectionState)").font(.caption2).foregroundStyle(.secondary)
            
            Spacer()
        }
        .padding()
        .navigationTitle("登录")
    }
}

// MARK: - 2/4. 主界面（底部 Tab：会话 | 好友）
struct MainTabView: View {
    let channels: [ChannelListEntry]
    let friends: [FriendEntry]
    let connectionState: String
    let onChannelClick: (ChannelListEntry) -> Void
    let onFriendClick: (FriendEntry) -> Void
    let onDisconnect: () -> Void

    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            if selectedTab == 0 {
                SessionsScreenView(channels: channels, connectionState: connectionState, onChannelClick: onChannelClick, onDisconnect: onDisconnect)
            } else {
                FriendsScreenView(friends: friends, connectionState: connectionState, onFriendClick: onFriendClick, onDisconnect: onDisconnect)
            }
            Divider()
            HStack {
                TabButton(title: "会话", isSelected: selectedTab == 0) { selectedTab = 0 }
                TabButton(title: "好友", isSelected: selectedTab == 1) { selectedTab = 1 }
            }
            .padding(.vertical, 8)
        }
        .navigationBarBackButtonHidden(true)
    }
}

struct TabButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundColor(isSelected ? .blue : .gray)
                .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - 会话列表页
struct SessionsScreenView: View {
    let channels: [ChannelListEntry]
    let connectionState: String
    let onChannelClick: (ChannelListEntry) -> Void
    let onDisconnect: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("会话").font(.title2).bold()
                Spacer()
                Button("断开") { onDisconnect() }.foregroundColor(.red)
            }
            .padding()
            Text("连接状态: \(connectionState)").font(.caption).foregroundStyle(.secondary).padding(.horizontal)
            if channels.isEmpty {
                Spacer()
                Text("暂无会话").foregroundColor(.secondary).frame(maxWidth: .infinity)
                Spacer()
            } else {
                List(channels, id: \.channelId) { ch in
                    Button { onChannelClick(ch) } label: {
                        VStack(alignment: .leading) {
                            Text(ch.name).font(.headline)
                            if let latest = ch.latestEvent {
                                Text(latest.content).font(.caption).foregroundColor(.secondary).lineLimit(1)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }
}

// MARK: - 好友列表页
struct FriendsScreenView: View {
    let friends: [FriendEntry]
    let connectionState: String
    let onFriendClick: (FriendEntry) -> Void
    let onDisconnect: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("好友").font(.title2).bold()
                Spacer()
                Button("断开") { onDisconnect() }.foregroundColor(.red)
            }
            .padding()
            Text("连接状态: \(connectionState)").font(.caption).foregroundStyle(.secondary).padding(.horizontal)
            if friends.isEmpty {
                Spacer()
                Text("暂无好友").foregroundColor(.secondary).frame(maxWidth: .infinity)
                Spacer()
            } else {
                List(friends, id: \.userId) { f in
                    Button { onFriendClick(f) } label: {
                        VStack(alignment: .leading) {
                            Text(f.nickname ?? f.username).font(.headline)
                            Text("@\(f.username)").font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }
}

// MARK: - 3. 会话详情（聊天）页
struct ChatScreenView: View {
    let channelName: String
    let channelId: UInt64
    let channelType: Int32
    let messages: [MessageEntry]
    @Binding var inputText: String
    let onSend: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            List(messages, id: \.id) { msg in
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(msg.fromUid)").font(.caption).foregroundColor(.secondary)
                    Text(msg.content).font(.body)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(msg.status == .failed ? Color.red.opacity(0.2) : Color.clear)
            }
            Divider()
            HStack(spacing: 8) {
                TextField("输入消息...", text: $inputText)
                    .textFieldStyle(.roundedBorder)
                Button("发送") { onSend() }
            }
            .padding()
        }
        .navigationTitle(channelName)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { onBack() } label: {
                    Image(systemName: "chevron.left")
                }
            }
        }
    }
}

// MARK: - Delegate
private class SampleDelegate: PrivchatDelegate {
    let onState: (String) -> Void
    let onMessage: (MessageEntry) -> Void

    init(onState: @escaping (String) -> Void, onMessage: @escaping (MessageEntry) -> Void) {
        self.onState = onState
        self.onMessage = onMessage
    }

    func onMessageReceived(message: MessageEntry) { onMessage(message) }
    func onConnectionStateChanged(state: ConnectionState) {
        let text: String
        switch state {
        case .connected: text = "已连接"
        case .connecting: text = "连接中"
        case .disconnected: text = "未连接"
        case .reconnecting: text = "重连中"
        case .failed: text = "连接失败"
        }
        onState(text)
    }
    func onNetworkStatusChanged(oldStatus: NetworkStatus, newStatus: NetworkStatus) {}
    func onEvent(event: SdkEvent) {}
}
