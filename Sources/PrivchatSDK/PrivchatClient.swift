// swiftlint:disable all
import Foundation

/// Privchat SDK 客户端 - 符合 [SDK_API_CONTRACT](../privchat-sdk/docs/SDK_API_CONTRACT.md)
///
/// 基于 privchat_ffi 的 Thin Wrapper，对外暴露统一 API。
/// 使用 async/await，错误映射为 SdkError。
public final class PrivchatClient: Sendable {
    private let ffi: PrivchatSdk

    private init(ffi: PrivchatSdk) {
        self.ffi = ffi
    }

    private func wrap<T>(_ body: () throws -> T) throws -> T {
        do {
            return try body()
        } catch let e as PrivchatError {
            throw SdkError(e)
        } catch {
            throw SdkError.from(error)
        }
    }

    // MARK: - Client（连接与生命周期）
    /// 使用 sync connect()，内部调用 get_runtime().block_on，确保 Tokio 运行时上下文
    /// UniFFI 的 connectAsync 在 iOS 上无 reactor，会导致 "no reactor running" 错误
    public func connect() async throws {
        let f = ffi
        try await Task.detached(priority: .userInitiated) {
            do {
                try f.connect()
            } catch let e as PrivchatError {
                throw SdkError(e)
            } catch {
                throw SdkError.from(error)
            }
        }.value
    }

    public func disconnect() throws {
        try wrap { try ffi.disconnect() }
    }

    public func isConnected() -> Bool { ffi.isConnected() }
    public func connectionState() -> ConnectionState { ffi.connectionState() }
    public func currentUserId() -> UInt64? { ffi.currentUserId() }

    public func shutdown() throws {
        try wrap { try ffi.shutdown() }
    }

    // MARK: - Auth（账号与认证）
    public func register(username: String, password: String, deviceId: String) async throws -> AuthResult {
        let f = ffi
        return try await Task.detached(priority: .userInitiated) {
            do {
                return try f.register(username: username, password: password, deviceId: deviceId)
            } catch let e as PrivchatError {
                throw SdkError(e)
            } catch {
                throw SdkError.from(error)
            }
        }.value
    }

    public func login(username: String, password: String, deviceId: String) async throws -> AuthResult {
        let f = ffi
        return try await Task.detached(priority: .userInitiated) {
            do {
                return try f.login(username: username, password: password, deviceId: deviceId)
            } catch let e as PrivchatError {
                throw SdkError(e)
            } catch {
                throw SdkError.from(error)
            }
        }.value
    }

    public func authenticate(userId: UInt64, token: String, deviceId: String) async throws {
        let f = ffi
        try await Task.detached(priority: .userInitiated) {
            do {
                try f.authenticate(userId: userId, token: token, deviceId: deviceId)
            } catch let e as PrivchatError {
                throw SdkError(e)
            } catch {
                throw SdkError.from(error)
            }
        }.value
    }

    public func logout() throws {
        try wrap { try ffi.logout() }
    }

    // MARK: - Messaging（消息）
    /// 发送文本消息，channelType: 1=私聊, 2=群聊
    public func sendText(channelId: UInt64, channelType: Int32, text: String) throws -> UInt64 {
        try wrap { try ffi.sendMessage(content: text, channelId: channelId, channelType: channelType) }
    }

    public func sendText(channelId: UInt64, channelType: Int32, text: String, options: SendMessageOptions) throws -> UInt64 {
        try wrap { try ffi.sendMessageWithOptions(content: text, channelId: channelId, options: options) }
    }

    public func sendMedia(channelId: UInt64, filePath: String, options: SendMessageOptions?, progress: ProgressObserver?) throws -> (UInt64, AttachmentInfo) {
        let opts = options ?? SendMessageOptions(inReplyToMessageId: nil, mentions: [], silent: false, extraJson: nil)
        let result = try wrap { try ffi.sendAttachmentFromPath(channelId: channelId, filePath: filePath, options: opts, progress: progress) }
        return (result.id, result.attachment)
    }

    /// 重试发送失败消息。使用 message.id（本地消息主键），每次重试会生成新的 local_message_id 用于服务端去重。
    public func retryMessage(messageId: UInt64) throws {
        try wrap { try ffi.retryMessage(messageId: messageId) }
    }

    public func markAsRead(channelId: UInt64, messageId: UInt64) throws {
        try wrap { try ffi.markAsRead(channelId: channelId, messageId: messageId) }
    }

    public func markFullyReadAt(channelId: UInt64, messageId: UInt64) throws {
        try wrap { try ffi.markFullyReadAt(channelId: channelId, messageId: messageId) }
    }

    public func revokeMessage(messageId: UInt64) throws {
        try wrap { try ffi.revokeMessage(messageId: messageId) }
    }

    public func editMessage(messageId: UInt64, newContent: String) throws {
        try wrap { try ffi.editMessage(messageId: messageId, newContent: newContent) }
    }

    public func addReaction(messageId: UInt64, emoji: String) throws {
        try wrap { try ffi.addReaction(messageId: messageId, emoji: emoji) }
    }

    public func removeReaction(messageId: UInt64, emoji: String) throws {
        try wrap { try ffi.removeReaction(messageId: messageId, emoji: emoji) }
    }

    public func reactions(channelId: UInt64, messageId: UInt64) throws -> [ReactionChip] {
        try wrap { try ffi.reactions(channelId: channelId, messageId: messageId) }
    }

    public func reactionsBatch(channelId: UInt64, messageIds: [UInt64]) throws -> [UInt64: [ReactionChip]] {
        try wrap { try ffi.reactionsBatch(channelId: channelId, messageIds: messageIds) }
    }

    public func isEventReadBy(channelId: UInt64, messageId: UInt64, userId: UInt64) throws -> Bool {
        try wrap { try ffi.isEventReadBy(channelId: channelId, messageId: messageId, userId: userId) }
    }

    public func seenByForEvent(channelId: UInt64, messageId: UInt64, limit: UInt32?) throws -> [SeenByEntry] {
        try wrap { try ffi.seenByForEvent(channelId: channelId, messageId: messageId, limit: limit) }
    }

    public func searchMessages(query: String, channelId: String?) throws -> [MessageEntry] {
        try wrap { try ffi.searchMessages(query: query, channelId: channelId) }
    }

    // MARK: - Storage（存储与查询）
    public func getMessages(channelId: UInt64, limit: UInt32, beforeSeq: UInt64?) throws -> [MessageEntry] {
        try wrap { try ffi.getMessageHistory(channelId: channelId, limit: limit, beforeMessageId: beforeSeq) }
    }

    public func getMessageById(messageId: UInt64) throws -> MessageEntry? {
        try wrap { try ffi.getMessageById(messageId: messageId) }
    }

    public func paginateBack(channelId: UInt64, beforeSeq: UInt64, limit: UInt32) throws -> [MessageEntry] {
        try wrap { try ffi.paginateBack(channelId: channelId, beforeId: beforeSeq, count: limit) }
    }

    public func paginateForward(channelId: UInt64, afterSeq: UInt64, limit: UInt32) throws -> [MessageEntry] {
        try wrap { try ffi.paginateForward(channelId: channelId, afterId: afterSeq, count: limit) }
    }

    public func getChannels(limit: UInt32, offset: UInt32) throws -> [ChannelListEntry] {
        try wrap { try ffi.getChannels(limit: limit, offset: offset) }
    }

    public func getFriends(limit: UInt32?, offset: UInt32?) throws -> [FriendEntry] {
        try wrap { try ffi.getFriends(limit: limit, offset: offset) }
    }

    public func getGroups(limit: UInt32?, offset: UInt32?) throws -> [GroupEntry] {
        try wrap { try ffi.getGroups(limit: limit, offset: offset) }
    }

    public func getGroupMembers(groupId: UInt64, limit: UInt32?, offset: UInt32?) throws -> [GroupMemberEntry] {
        try wrap { try ffi.getGroupMembers(groupId: groupId, limit: limit, offset: offset) }
    }

    // MARK: - Sync（同步）
    public func runBootstrapSync() throws {
        try wrap { try ffi.runBootstrapSync() }
    }

    public func runBootstrapSyncInBackground() {
        ffi.runBootstrapSyncInBackground()
    }

    public func isBootstrapCompleted() throws -> Bool {
        try wrap { try ffi.isBootstrapCompleted() }
    }

    public func syncEntities(type: String, scope: String?) throws -> UInt32 {
        try wrap { try ffi.syncEntities(entityType: type, scope: scope) }
    }

    public func syncChannel(channelId: UInt64, channelType: UInt8) throws -> SyncStateEntry {
        try wrap { try ffi.syncChannel(channelId: channelId, channelType: channelType) }
    }

    public func syncAllChannels() throws -> [SyncStateEntry] {
        try wrap { try ffi.syncAllChannels() }
    }

    public func getChannelSyncState(channelId: UInt64, channelType: UInt8) throws -> SyncStateEntry {
        try wrap { try ffi.getChannelSyncState(channelId: channelId, channelType: channelType) }
    }

    public func needsSync(channelId: UInt64, channelType: UInt8) throws -> Bool {
        try wrap { try ffi.needsSync(channelId: channelId, channelType: channelType) }
    }

    public func startSupervisedSync(observer: SyncObserver) throws {
        try wrap { try ffi.startSupervisedSync(observer: observer) }
    }

    public func stopSupervisedSync() throws {
        try wrap { try ffi.stopSupervisedSync() }
    }

    // MARK: - Channels（会话操作）
    public func markChannelRead(channelId: UInt64, channelType: Int32) throws {
        try wrap { try ffi.markChannelRead(channelId: channelId, channelType: channelType) }
    }

    public func pinChannel(channelId: UInt64, pin: Bool) throws -> Bool {
        try wrap { try ffi.pinChannel(channelId: channelId, pin: pin) }
    }

    public func hideChannel(channelId: UInt64) throws -> Bool {
        try wrap { try ffi.hideChannel(channelId: channelId) }
    }

    public func muteChannel(channelId: UInt64, muted: Bool) throws -> Bool {
        try wrap { try ffi.muteChannel(channelId: channelId, muted: muted) }
    }

    public func channelUnreadStats(channelId: UInt64) throws -> UnreadStats {
        try wrap { try ffi.channelUnreadStats(channelId: channelId) }
    }

    public func ownLastRead(channelId: UInt64) throws -> LastReadPosition {
        try wrap { try ffi.ownLastRead(channelId: channelId) }
    }

    public func setChannelNotificationMode(channelId: UInt64, mode: NotificationMode) throws {
        try wrap { try ffi.setChannelNotificationMode(channelId: channelId, mode: mode) }
    }

    public func getOrCreateDirectChannel(peerUserId: UInt64) throws -> GetOrCreateDirectChannelResult {
        try wrap { try ffi.getOrCreateDirectChannel(peerUserId: peerUserId, source: nil, sourceId: nil) }
    }

    // MARK: - Friends & Groups
    public func searchUsers(query: String) throws -> [UserEntry] {
        try wrap { try ffi.searchUsers(query: query) }
    }

    public func sendFriendRequest(toUserId: UInt64, remark: String?, searchSessionId: String?) throws -> UInt64 {
        let json = try wrap { try ffi.sendFriendRequest(toUserId: toUserId, remark: remark, searchSessionId: searchSessionId) }
        if let data = json.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let id = obj["request_id"] as? UInt64 ?? (obj["request_id"] as? Int).map({ UInt64($0) }) {
            return id
        }
        return 0
    }

    public func acceptFriendRequest(fromUserId: UInt64) throws -> UInt64 {
        try wrap { try ffi.acceptFriendRequest(fromUserId: fromUserId) }
    }

    public func rejectFriendRequest(fromUserId: UInt64) throws -> Bool {
        try wrap { try ffi.rejectFriendRequest(fromUserId: fromUserId) }
    }

    public func deleteFriend(userId: UInt64) throws -> Bool {
        try wrap { try ffi.deleteFriend(userId: userId) }
    }

    public func listFriendPendingRequests() throws -> [FriendPendingEntry] {
        try wrap { try ffi.listFriendPendingRequests() }
    }

    public func createGroup(name: String, memberIds: [UInt64]) throws -> GroupCreateResult {
        try wrap { try ffi.createGroup(name: name, memberIds: memberIds) }
    }

    public func inviteToGroup(groupId: UInt64, userIds: [UInt64]) throws -> Bool {
        try wrap { try ffi.inviteToGroup(groupId: groupId, userIds: userIds) }
    }

    public func removeGroupMember(groupId: UInt64, userId: UInt64) throws -> Bool {
        try wrap { try ffi.removeGroupMember(groupId: groupId, userId: userId) }
    }

    public func leaveGroup(groupId: UInt64) throws -> Bool {
        try wrap { try ffi.leaveGroup(groupId: groupId) }
    }

    public func joinGroupByQrcode(qrcode: String) throws -> GroupQrCodeJoinResult {
        try wrap { try ffi.joinGroupByQrcode(qrKey: qrcode, token: nil, message: nil) }
    }

    // MARK: - Presence & Typing
    public func subscribePresence(userIds: [UInt64]) throws -> [PresenceEntry] {
        try wrap { try ffi.subscribePresence(userIds: userIds) }
    }

    public func unsubscribePresence(userIds: [UInt64]) {
        try? ffi.unsubscribePresence(userIds: userIds)
    }

    public func getPresence(userId: UInt64) -> PresenceEntry? {
        ffi.getPresence(userId: userId)
    }

    public func batchGetPresence(userIds: [UInt64]) -> [PresenceEntry] {
        ffi.batchGetPresence(userIds: userIds)
    }

    public func fetchPresence(userIds: [UInt64]) throws -> [PresenceEntry] {
        try wrap { try ffi.fetchPresence(userIds: userIds) }
    }

    public func sendTyping(channelId: UInt64) throws {
        try wrap { try ffi.sendTyping(channelId: channelId) }
    }

    public func stopTyping(channelId: UInt64) throws {
        try wrap { try ffi.stopTyping(channelId: channelId) }
    }

    // MARK: - File
    public func sendAttachmentFromPath(channelId: UInt64, path: String, options: SendMessageOptions?, progress: ProgressObserver?) throws -> (UInt64, AttachmentInfo) {
        let opts = options ?? SendMessageOptions(inReplyToMessageId: nil, mentions: [], silent: false, extraJson: nil)
        let result = try wrap { try ffi.sendAttachmentFromPath(channelId: channelId, filePath: path, options: opts, progress: progress) }
        return (result.id, result.attachment)
    }

    public func sendAttachmentBytes(channelId: UInt64, filename: String, mimeType: String, data: Data, options: SendMessageOptions?, progress: ProgressObserver?) throws -> (UInt64, AttachmentInfo) {
        let opts = options ?? SendMessageOptions(inReplyToMessageId: nil, mentions: [], silent: false, extraJson: nil)
        let result = try wrap { try ffi.sendAttachmentBytes(channelId: channelId, filename: filename, mimeType: mimeType, data: data, options: opts, progress: progress) }
        return (result.id, result.attachment)
    }

    public func downloadAttachmentToCache(fileId: String, fileUrl: String, progress: ProgressObserver?) throws -> String {
        try wrap { try ffi.downloadAttachmentToCache(fileId: fileId, fileUrl: fileUrl, progress: progress) }
    }

    public func downloadAttachmentToPath(fileUrl: String, outputPath: String, progress: ProgressObserver?) throws {
        try wrap { try ffi.downloadAttachmentToPath(fileUrl: fileUrl, outputPath: outputPath, progress: progress) }
    }

    // MARK: - Events & Observers
    // 以下 observer 方法当前 FFI 未导出，使用 setDelegate 接收事件
    // TODO: 当 FFI 导出 observeSends 等后启用
    /*
    public func observeSends(observer: SendObserver) -> UInt64 { ffi.observeSends(observer: observer) }
    public func unobserveSends(token: UInt64) { ffi.unobserveSends(token: token) }
    public func observeTimeline(channelId: UInt64, observer: TimelineObserver) -> UInt64 { ffi.observeTimeline(channelId: channelId, observer: observer) }
    public func unobserveTimeline(token: UInt64) { ffi.unobserveTimeline(token: token) }
    public func observeChannelList(observer: ChannelListObserver) -> UInt64 { ffi.observeChannelList(observer: observer) }
    public func unobserveChannelList(token: UInt64) { ffi.unobserveChannelList(token: token) }
    public func observeTyping(channelId: UInt64, observer: TypingObserver) -> UInt64 { ffi.observeTyping(channelId: channelId, observer: observer) }
    public func unobserveTyping(token: UInt64) { ffi.unobserveTyping(token: token) }
    public func observeReceipts(channelId: UInt64, observer: ReceiptsObserver) -> UInt64 { ffi.observeReceipts(channelId: channelId, observer: observer) }
    public func unobserveReceipts(token: UInt64) { ffi.unobserveReceipts(token: token) }
    */

    public func setDelegate(delegate: PrivchatDelegate) {
        ffi.setDelegate(delegate: delegate)
    }

    public func removeDelegate() {
        ffi.removeDelegate()
    }

    public func setVideoProcessHook(hook: VideoProcessHook?) {
        ffi.setVideoProcessHook(hook: hook)
    }

    public func removeVideoProcessHook() {
        ffi.removeVideoProcessHook()
    }

    // MARK: - Create
    public static func create(builder: PrivchatConfigBuilder) throws -> PrivchatClient {
        let config = try builder.build()
        let sdk = try PrivchatSdk(config: config)
        return PrivchatClient(ffi: sdk)
    }
}
