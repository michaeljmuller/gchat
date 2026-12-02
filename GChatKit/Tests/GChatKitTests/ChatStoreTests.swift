import Foundation
import Testing
@testable import GChatKit

@MainActor
@Suite struct ChatStoreTests {
    private let chat = FakeChat()
    private let now = Date()
    private let defaults: UserDefaults

    init() {
        let suite = "GChatKitTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    private func message(_ id: String, in space: String, from user: String, at time: Date) -> Message {
        Message(name: "\(space)/messages/\(id)", sender: User(name: user, type: "HUMAN"), createTime: time, text: id)
    }

    /// Two conversations: a team space with one unread message and a direct message that is read.
    private func makeStore() async -> ChatStore {
        let earlier = now.addingTimeInterval(-600)
        chat.update { state in
            state.spaces = [
                Space(name: "spaces/team", spaceType: "SPACE", displayName: "Team", lastActiveTime: earlier),
                Space(name: "spaces/dm", spaceType: "DIRECT_MESSAGE", lastActiveTime: earlier.addingTimeInterval(-60)),
            ]
            state.messages["spaces/team"] = [message("t1", in: "spaces/team", from: "users/ann", at: earlier)]
            state.readTimes["spaces/team"] = earlier.addingTimeInterval(-30)
            state.readTimes["spaces/dm"] = earlier
            state.members["spaces/dm"] = [
                Membership(member: User(name: "users/me-id", type: "HUMAN")),
                Membership(member: User(name: "users/ann", type: "HUMAN")),
            ]
        }
        let store = ChatStore(chat: chat, people: FakePeople(), defaults: defaults)
        store.selection = nil
        await store.refreshSpaces()
        return store
    }

    @Test func loadsSpacesTitlesAndUnreadState() async throws {
        let store = await makeStore()
        #expect(store.phase == .ready)
        #expect(store.spaces.map(\.name) == ["spaces/team", "spaces/dm"])
        #expect(await eventually { store.unreadCount == 1 })
        let dm = try #require(store.space(named: "spaces/dm"))
        #expect(await eventually { store.title(for: dm) == "Ann Example" })
        #expect(store.partner(of: dm)?.user == "users/ann")
        #expect(store.isUnread(try #require(store.space(named: "spaces/team"))))
    }

    @Test func titlesFollowRenamesOnTheNextLaunch() async throws {
        let first = await makeStore()
        let dm = try #require(first.space(named: "spaces/dm"))
        #expect(await eventually { first.title(for: dm) == "Ann Example" })

        // A new launch with the same stored data, after Ann was renamed.
        let second = ChatStore(chat: chat, people: FakePeople(annName: "Ann Renamed"), defaults: defaults)
        #expect(second.title(for: dm) == "Ann Example")
        await second.refreshSpaces()
        #expect(await eventually { second.title(for: dm) == "Ann Renamed" })
    }

    @Test func deletedUsersAreNamedInTitles() async throws {
        let human = { (id: String) in Membership(member: User(name: id, type: "HUMAN")) }
        chat.update { state in
            state.spaces = [
                Space(name: "spaces/gone-dm", spaceType: "DIRECT_MESSAGE", lastActiveTime: now),
                Space(name: "spaces/left-dm", spaceType: "DIRECT_MESSAGE", lastActiveTime: now),
                Space(name: "spaces/group", spaceType: "GROUP_CHAT", lastActiveTime: now),
            ]
            state.members["spaces/gone-dm"] = [human("users/me-id"), human("users/gone")]
            state.members["spaces/left-dm"] = [human("users/me-id")]
            state.members["spaces/group"] = [human("users/me-id"), human("users/gone"), human("users/ann")]
        }
        let store = ChatStore(chat: chat, people: FakePeople(), defaults: defaults)
        await store.refreshSpaces()

        func title(_ name: String) -> String { store.title(for: store.space(named: name)!) }
        #expect(await eventually { title("spaces/gone-dm") == "Deleted User" })
        #expect(await eventually { title("spaces/left-dm") == "Deleted User" })
        #expect(await eventually { title("spaces/group") == "Ann, Deleted User" })
        #expect(store.name(for: User(name: "users/gone", type: "HUMAN")) == "Deleted User")
    }

    /// Google's list calls some old group chats direct messages. A request
    /// for the one conversation gives the real type.
    @Test func groupChatsListedAsDirectMessagesMoveToGroups() async throws {
        let human = { (id: String, name: String?) in
            Membership(member: User(name: id, displayName: name, type: "HUMAN"))
        }
        let me = human("users/me-id", nil)
        chat.update { state in
            state.spaces = [
                // The real direct message with Ann.
                Space(name: "spaces/ann", spaceType: "DIRECT_MESSAGE", lastActiveTime: now,
                      spaceThreadingState: "THREADED_MESSAGES"),
                // A group chat whose other members were deleted: only Ann is listed.
                Space(name: "spaces/old-group", spaceType: "DIRECT_MESSAGE", lastActiveTime: now,
                      spaceThreadingState: "THREADED_MESSAGES"),
                // A group chat with two other members, without threading.
                Space(name: "spaces/three", spaceType: "DIRECT_MESSAGE", lastActiveTime: now,
                      spaceThreadingState: "UNTHREADED_MESSAGES"),
                // A direct message that needs no request.
                Space(name: "spaces/bob", spaceType: "DIRECT_MESSAGE", lastActiveTime: now,
                      spaceThreadingState: "THREADED_MESSAGES"),
            ]
            state.members["spaces/ann"] = [me, human("users/ann", "Ann Example")]
            state.members["spaces/old-group"] = [me, human("users/ann", "Ann Example")]
            state.members["spaces/three"] = [me, human("users/ann", "Ann Example"), human("users/bob", "Bob Other")]
            state.members["spaces/bob"] = [me, human("users/bob", "Bob Other")]
            state.details["spaces/old-group"] = Space(name: "spaces/old-group", spaceType: "GROUP_CHAT")
            state.details["spaces/three"] = Space(name: "spaces/three", spaceType: "GROUP_CHAT")
        }
        let store = ChatStore(chat: chat, people: FakePeople(), defaults: defaults)
        await store.refreshSpaces()

        func title(_ name: String) -> String { store.title(for: store.space(named: name)!) }
        #expect(await eventually { store.groupChats.map(\.name).sorted() == ["spaces/old-group", "spaces/three"] })
        #expect(store.directMessages.map(\.name).sorted() == ["spaces/ann", "spaces/bob"])
        #expect(title("spaces/ann") == "Ann Example")
        #expect(await eventually { title("spaces/old-group") == "Ann" })
        #expect(await eventually { title("spaces/three") == "Ann, Bob" })
        // Only the candidates cost a request: the two with the same other member, and the one without threading.
        #expect(chat.update { $0.detailCalls.sorted() } == ["spaces/ann", "spaces/old-group", "spaces/three"])

        // The answers are kept: the next list, and the next launch, ask nothing.
        await store.refreshSpaces()
        let second = ChatStore(chat: chat, people: FakePeople(), defaults: defaults)
        await second.refreshSpaces()
        #expect(second.groupChats.map(\.name).sorted() == ["spaces/old-group", "spaces/three"])
        #expect(chat.update { $0.detailCalls.count } == 3)
    }

    @Test func appConversationsAreNamedFromTheirMessages() async throws {
        chat.update { state in
            state.spaces = [
                Space(name: "spaces/bot", spaceType: "DIRECT_MESSAGE", lastActiveTime: now, singleUserBotDm: true),
            ]
            state.members["spaces/bot"] = [Membership(member: User(name: "users/me-id", type: "HUMAN"))]
            state.messages["spaces/bot"] = [
                Message(
                    name: "spaces/bot/messages/1",
                    sender: User(name: "users/bot1", displayName: "Drive Bot", type: "BOT"),
                    createTime: now, text: "A file was shared"),
            ]
        }
        let store = ChatStore(chat: chat, people: FakePeople(), defaults: defaults)
        await store.refreshSpaces()
        let space = try #require(store.space(named: "spaces/bot"))
        #expect(store.title(for: space) == "App")
        #expect(await eventually { store.title(for: space) == "Drive Bot" })
        #expect(!store.isWithDeletedUser(space))
    }

    @Test func cacheFromAnotherAccountIsDiscarded() async throws {
        // Left behind by a different signed-in user.
        defaults.set("users/someone-else", forKey: "cacheOwner")
        defaults.set(["spaces/dm": "Old Title"], forKey: "spaceTitles")
        defaults.set(["spaces/dm": "users/stranger"], forKey: "spacePartners")
        defaults.set(
            try JSONEncoder().encode(["users/stranger": Profile(user: "users/stranger", displayName: "Stranger")]),
            forKey: "profiles")

        let store = await makeStore()
        let dm = try #require(store.space(named: "spaces/dm"))
        #expect(await eventually { store.title(for: dm) == "Ann Example" })
        #expect(store.profile(for: "users/stranger") == nil)
        #expect(defaults.string(forKey: "cacheOwner") == "users/me-id")

        // The same account again keeps its cache.
        let again = ChatStore(chat: chat, people: FakePeople(), defaults: defaults)
        #expect(again.title(for: dm) == "Ann Example")
    }

    @Test func namesFromChatAreUsedWhenPeopleLookupsReturnNone() async throws {
        chat.update { state in
            state.spaces = [Space(name: "spaces/dm", spaceType: "DIRECT_MESSAGE", lastActiveTime: now)]
            state.members["spaces/dm"] = [
                Membership(member: User(name: "users/me-id", type: "HUMAN")),
                Membership(member: User(name: "users/cy", displayName: "Cy Example", type: "HUMAN")),
            ]
        }
        let store = ChatStore(chat: chat, people: FakePeople(hidesNames: true), defaults: defaults)
        await store.refreshSpaces()
        let dm = try #require(store.space(named: "spaces/dm"))

        #expect(await eventually { store.title(for: dm) == "Cy Example" })
        #expect(await eventually { store.isDirectoryBlocked })
        // The fallback list for new conversations has the person, with the name from Chat.
        #expect(await eventually { store.contacts.map(\.displayName) == ["Cy Example"] })
        #expect(store.name(for: User(name: "users/cy", type: "HUMAN")) == "Cy Example")
    }

    @Test func tooManyRequestsIsReportedAndClearsAfterSuccess() async throws {
        let store = await makeStore()
        chat.update { $0.throttled = true }
        await store.refreshSpaces()
        #expect(store.connectionError?.hasPrefix("Google asked GChat to slow down") == true)
        // The conversation list from before stays.
        #expect(store.spaces.count == 2)

        chat.update { $0.throttled = false }
        await store.refreshSpaces()
        #expect(store.connectionError == nil)
    }

    @Test func aPushNoticeFetchesAndReportsTheNewMessage() async throws {
        let store = await makeStore()
        var reported: [String] = []
        store.onIncoming = { _, messages in reported += messages.compactMap(\.text) }
        let later = Date().addingTimeInterval(5)
        chat.update { state in
            state.spaces[1].lastActiveTime = later
            state.messages["spaces/dm"] = [message("hello", in: "spaces/dm", from: "users/ann", at: later)]
        }
        await store.handlePush(
            type: "google.workspace.chat.message.v1.created",
            subject: "//chat.googleapis.com/spaces/dm", resource: "spaces/dm/messages/hello")
        #expect(reported == ["hello"])
        #expect(store.spaces.first?.name == "spaces/dm")

        // The same notice again, as Pub/Sub can deliver twice, reports nothing new.
        await store.handlePush(
            type: "google.workspace.chat.message.v1.created",
            subject: "//chat.googleapis.com/spaces/dm", resource: "spaces/dm/messages/hello")
        #expect(reported == ["hello"])
    }

    @Test func aPushNoticeAnnouncesOnlyTheMessageItNames() async throws {
        let store = await makeStore()
        var reported: [String] = []
        store.onIncoming = { _, messages in reported += messages.compactMap(\.text) }
        // The conversation's last known message is from Ann, at exactly the
        // last activity time. The person then sends "mine" from another device.
        let earlier = try #require(store.space(named: "spaces/dm")?.lastActiveTime)
        chat.update { state in
            state.messages["spaces/dm"] = [
                message("previous", in: "spaces/dm", from: "users/ann", at: earlier),
                message("mine", in: "spaces/dm", from: "users/me-id", at: Date()),
            ]
        }
        await store.handlePush(
            type: "google.workspace.chat.message.v1.created",
            subject: "//chat.googleapis.com/spaces/dm", resource: "spaces/dm/messages/mine")
        #expect(reported.isEmpty)
    }

    @Test func pollingDoesNotAnnounceTheLastKnownMessageAgain() async throws {
        let store = await makeStore()
        var reported: [String] = []
        store.onIncoming = { _, messages in reported += messages.compactMap(\.text) }
        let earlier = try #require(store.space(named: "spaces/dm")?.lastActiveTime)
        let later = Date().addingTimeInterval(5)
        chat.update { state in
            state.listsFromAfterInclusive = true
            state.spaces[1].lastActiveTime = later
            state.messages["spaces/dm"] = [
                message("previous", in: "spaces/dm", from: "users/ann", at: earlier),
                message("new", in: "spaces/dm", from: "users/ann", at: later),
            ]
        }
        await store.refreshSpaces()
        #expect(reported == ["new"])
    }

    @Test func pushNoticesUpdateAndDeleteLoadedMessages() async throws {
        let store = await makeStore()
        store.selection = "spaces/team"
        await store.open("spaces/team")
        #expect(store.transcript(for: "spaces/team").messages.map(\.text) == ["t1"])

        chat.update { $0.messages["spaces/team"]?[0].text = "t1 edited" }
        await store.handlePush(
            type: "google.workspace.chat.message.v1.updated",
            subject: "//chat.googleapis.com/spaces/team", resource: "spaces/team/messages/t1")
        #expect(store.transcript(for: "spaces/team").messages.map(\.text) == ["t1 edited"])

        await store.handlePush(
            type: "google.workspace.chat.message.v1.deleted",
            subject: "//chat.googleapis.com/spaces/team", resource: "spaces/team/messages/t1")
        #expect(store.transcript(for: "spaces/team").messages.isEmpty)
    }

    @Test func reactionsShowWhoReactedAndToggle() async throws {
        let store = await makeStore()
        store.selection = "spaces/team"
        let thumbs = Emoji(unicode: "👍")
        chat.update { state in
            state.reactions["spaces/team/messages/t1"] = [
                Reaction(name: "spaces/team/messages/t1/reactions/ann", user: User(name: "users/ann"), emoji: thumbs),
            ]
            state.setReactionCount(of: "spaces/team/messages/t1")
        }
        await store.open("spaces/team")
        var message = try #require(store.transcript(for: "spaces/team").messages.first)
        #expect(store.reactions(on: message).map(\.count) == [1])
        #expect(store.reactions(on: message).first?.users.isEmpty == true)

        await store.loadReactions(on: message)
        #expect(store.reactions(on: message).first?.users.map(\.name) == ["users/ann"])
        #expect(store.reactions(on: message).first?.isMine == false)
        // Known for these counts: no second request.
        await store.loadReactions(on: message)
        #expect(chat.update { $0.reactionCalls } == ["list spaces/team/messages/t1"])

        await store.toggleReaction(thumbs, on: message)
        message = try #require(store.transcript(for: "spaces/team").messages.first)
        #expect(store.reactions(on: message).first?.count == 2)
        #expect(store.reactions(on: message).first?.isMine == true)

        await store.toggleReaction(thumbs, on: message)
        message = try #require(store.transcript(for: "spaces/team").messages.first)
        #expect(store.reactions(on: message).first?.count == 1)
        #expect(store.reactions(on: message).first?.isMine == false)
        #expect(chat.update { $0.reactions["spaces/team/messages/t1"]?.count } == 1)
    }

    @Test func aReactionNoticeReloadsItsMessage() async throws {
        let store = await makeStore()
        store.selection = "spaces/team"
        await store.open("spaces/team")
        var reported = 0
        store.onIncoming = { _, _ in reported += 1 }
        chat.update { state in
            state.reactions["spaces/team/messages/t1"] = [
                Reaction(name: "spaces/team/messages/t1/reactions/ann", user: User(name: "users/ann"),
                         emoji: Emoji(unicode: "🎉")),
            ]
            state.setReactionCount(of: "spaces/team/messages/t1")
        }
        await store.handlePush(
            type: WorkspaceEventsAPI.reactionCreated,
            subject: "//chat.googleapis.com/spaces/team", resource: "spaces/team/messages/t1/reactions/ann")
        let message = try #require(store.transcript(for: "spaces/team").messages.first)
        #expect(store.reactions(on: message).map(\.emoji.label) == ["🎉"])
        #expect(reported == 0)
    }

    @Test func aReactionToMyMessageIsReportedOnce() async throws {
        let store = await makeStore()
        var reported: [String] = []
        store.onReaction = { _, message, reaction in
            reported.append("\(reaction.user?.name ?? "") \(reaction.emoji.label) \(message.text ?? "")")
        }
        let mine = "spaces/team/messages/mine"
        chat.update { state in
            state.messages["spaces/team"]?.append(message("mine", in: "spaces/team", from: "users/me-id", at: now))
            state.reactions[mine] = [
                Reaction(name: "\(mine)/reactions/ann", user: User(name: "users/ann"), emoji: Emoji(unicode: "👍")),
                Reaction(name: "\(mine)/reactions/me", user: User(name: "users/me-id"), emoji: Emoji(unicode: "👍")),
            ]
            state.reactions["spaces/team/messages/t1"] = [
                Reaction(name: "spaces/team/messages/t1/reactions/bob", user: User(name: "users/bob"),
                         emoji: Emoji(unicode: "🎉")),
            ]
        }
        let created = WorkspaceEventsAPI.reactionCreated
        let subject = "//chat.googleapis.com/spaces/team"
        await store.handlePush(type: created, subject: subject, resource: "\(mine)/reactions/ann")
        // Delivered twice by Pub/Sub.
        await store.handlePush(type: created, subject: subject, resource: "\(mine)/reactions/ann")
        // The person's own reaction, and a reaction to someone else's message.
        await store.handlePush(type: created, subject: subject, resource: "\(mine)/reactions/me")
        await store.handlePush(type: created, subject: subject, resource: "spaces/team/messages/t1/reactions/bob")
        #expect(reported == ["users/ann 👍 mine"])

        // Not while the conversation is on screen.
        store.selection = "spaces/team"
        chat.update { state in
            state.reactions[mine]?.append(
                Reaction(name: "\(mine)/reactions/cy", user: User(name: "users/cy"), emoji: Emoji(unicode: "❤️")))
        }
        await store.handlePush(type: created, subject: subject, resource: "\(mine)/reactions/cy")
        #expect(reported.count == 1)
    }

    @Test func aPushNoticeForAnUnknownConversationRefreshesTheList() async throws {
        let store = await makeStore()
        chat.update { state in
            state.spaces.append(Space(name: "spaces/new", spaceType: "SPACE", displayName: "New", lastActiveTime: Date()))
        }
        await store.handlePush(
            type: "google.workspace.chat.message.v1.created",
            subject: "//chat.googleapis.com/spaces/new", resource: "spaces/new/messages/1")
        #expect(store.space(named: "spaces/new") != nil)
    }

    @Test func pollingWaitGrowsSlowlyToItsLimit() {
        #expect(ChatStore.nextWait(after: 2) == 2.2)
        #expect(ChatStore.nextWait(after: 590) == 600)
        #expect(ChatStore.nextWait(after: 600) == 600)
        #expect(ChatStore.nextWait(after: 0) == 2.2)

        // Minutes of checks that find nothing before the wait reaches a value.
        func minutes(toReach target: Double) -> Double {
            var wait = 2.0
            var elapsed = 0.0
            while wait < target {
                elapsed += wait
                wait = ChatStore.nextWait(after: wait)
            }
            return elapsed / 60
        }
        #expect((4...6).contains(minutes(toReach: 30)))
        #expect((8...12).contains(minutes(toReach: 60)))
        #expect((90...110).contains(minutes(toReach: 600)))
    }

    @Test func checkNowChecksAndStartsTheWaitsAgain() async throws {
        let store = await makeStore()
        var activity = 0
        store.onActivity = { activity += 1 }
        let calls = chat.update { $0.listCalls }
        await store.checkNow()
        #expect(chat.update { $0.listCalls } == calls + 1)
        #expect(store.pollWait == 2)
        #expect(activity == 1)
        let next = try #require(store.nextPollAt)
        #expect(next.timeIntervalSinceNow <= 2.1)
    }

    @Test func sendingAndReceivingCountAsActivity() async throws {
        let store = await makeStore()
        var activity = 0
        store.onActivity = { activity += 1 }
        store.selection = "spaces/team"
        await store.open("spaces/team")
        #expect(activity == 0)

        await store.send("hi", to: "spaces/team")
        #expect(activity == 1)
        #expect(store.pollWait == 2)

        let later = Date().addingTimeInterval(5)
        chat.update { state in
            state.spaces[1].lastActiveTime = later
            state.messages["spaces/dm"] = [message("hello", in: "spaces/dm", from: "users/ann", at: later)]
        }
        await store.refreshSpaces()
        #expect(activity == 2)
        // Nothing new: no activity.
        await store.refreshSpaces()
        #expect(activity == 2)
    }

    @Test func openingMarksRead() async throws {
        let store = await makeStore()
        #expect(await eventually { store.unreadCount == 1 })
        store.selection = "spaces/team"
        await store.open("spaces/team")

        #expect(store.transcript(for: "spaces/team").messages.map(\.text) == ["t1"])
        #expect(store.unreadCount == 0)
        #expect(chat.markedRead == ["spaces/team"])
    }

    @Test func newMessagesFromOthersAreReported() async throws {
        let store = await makeStore()
        var reported: [(String, [String])] = []
        store.onIncoming = { space, messages in
            reported.append((space.name, messages.compactMap(\.text)))
        }
        chat.update { state in
            state.spaces[1].lastActiveTime = now
            state.messages["spaces/dm"] = [
                message("mine", in: "spaces/dm", from: "users/me-id", at: now.addingTimeInterval(-1)),
                message("hello", in: "spaces/dm", from: "users/ann", at: now),
            ]
        }
        await store.refreshSpaces()

        #expect(reported.count == 1)
        #expect(reported.first?.0 == "spaces/dm")
        #expect(reported.first?.1 == ["hello"])
        #expect(store.spaces.first?.name == "spaces/dm")
        #expect(store.isUnread(try #require(store.space(named: "spaces/dm"))))

        // Nothing changed, so nothing is reported again.
        await store.refreshSpaces()
        #expect(reported.count == 1)
    }

    @Test func newMessagesInTheOpenConversationAreMarkedRead() async throws {
        let store = await makeStore()
        store.selection = "spaces/team"
        await store.open("spaces/team")
        var reported = 0
        store.onIncoming = { _, _ in reported += 1 }

        // Later than the read marker that opening the conversation just set.
        let later = Date().addingTimeInterval(5)
        chat.update { state in
            state.spaces[0].lastActiveTime = later
            state.messages["spaces/team"]?.append(message("t2", in: "spaces/team", from: "users/ann", at: later))
        }
        await store.refreshSpaces()

        #expect(reported == 0)
        #expect(store.transcript(for: "spaces/team").messages.map(\.text) == ["t1", "t2"])
        #expect(store.unreadCount == 0)
        #expect(chat.markedRead == ["spaces/team", "spaces/team"])
    }

    @Test func directoryLeavesOutMeAndExistingConversationsAreReused() async throws {
        let store = await makeStore()
        #expect(await eventually { store.directory.map(\.user) == ["users/ann", "users/bob", "users/zed"] })
        let dm = try #require(store.space(named: "spaces/dm"))
        #expect(await eventually { store.partner(of: dm) != nil })

        // Ann already has a direct message in the list, so it is selected, not created.
        let ann = try #require(store.directory.first { $0.user == "users/ann" })
        await store.startConversation(with: [ann])
        #expect(store.selection == "spaces/dm")
        #expect(chat.update { $0.created }.isEmpty)
    }

    @Test func severalPeopleStartAGroupChatOnce() async throws {
        let store = await makeStore()
        #expect(await eventually { store.directory.count == 3 })
        let people = store.directory.filter { $0.user != "users/ann" }

        await store.startConversation(with: people)
        #expect(chat.update { $0.created } == ["users/bob+users/zed"])
        let space = try #require(store.space(named: "spaces/new-1"))
        #expect(store.groupChats == [space])
        #expect(store.title(for: space) == "Bob, Zed")
        #expect(store.selection == "spaces/new-1")

        // The same people again, in another order, reopen the same group chat.
        store.selection = nil
        await store.startConversation(with: people.reversed())
        #expect(store.selection == "spaces/new-1")
        #expect(chat.update { $0.created }.count == 1)
    }

    @Test func anEmptyGroupChatIsKeptAcrossLaunches() async throws {
        let first = await makeStore()
        #expect(await eventually { first.directory.count == 3 })
        let people = first.directory.filter { $0.user != "users/ann" }
        await first.startConversation(with: people)
        #expect(first.selection == "spaces/new-1")

        // The server does not list it, and would refuse to create it again.
        chat.update { $0.createGroupError = APIError(status: 400, message: "Invalid membership state") }
        let second = ChatStore(chat: chat, people: FakePeople(), defaults: defaults)
        await second.refreshSpaces()
        #expect(second.space(named: "spaces/new-1") != nil)
        await second.startConversation(with: people)
        #expect(second.selection == "spaces/new-1")
        #expect(second.alertMessage == nil)
    }

    @Test func refusedGroupChatFindsTheExistingOne() async throws {
        func member(_ user: String) -> Membership { Membership(member: User(name: user, type: "HUMAN")) }
        chat.update { state in
            // Zed is only invited, and Google's member list left him out.
            state.members["spaces/group"] = [member("users/me-id"), member("users/bob")]
        }
        let store = await makeStore()
        chat.update { $0.spaces.append(Space(name: "spaces/group", spaceType: "GROUP_CHAT", lastActiveTime: now)) }
        await store.refreshSpaces()
        #expect(await eventually { store.directory.count == 3 })
        let group = try #require(store.space(named: "spaces/group"))
        #expect(await eventually { store.title(for: group) == "Bob" })

        chat.update { state in
            state.members["spaces/group"] = [member("users/me-id"), member("users/bob"), member("users/zed")]
            state.createGroupError = APIError(status: 400, message: "Invalid membership state")
        }
        let people = store.directory.filter { $0.user != "users/ann" }
        await store.startConversation(with: people)
        #expect(store.selection == "spaces/group")
        #expect(store.alertMessage == nil)
    }

    @Test func startingAConversationCreatesAndKeepsIt() async throws {
        let store = await makeStore()
        #expect(await eventually { store.directory.count == 3 })
        let bob = try #require(store.directory.first { $0.user == "users/bob" })

        await store.startConversation(with: [bob])
        #expect(chat.update { $0.created } == ["users/bob"])
        #expect(store.selection == "spaces/new-1")
        let space = try #require(store.space(named: "spaces/new-1"))
        #expect(store.title(for: space) == "Bob Example")

        // The server does not list a direct message without messages; it stays anyway.
        await store.refreshSpaces()
        #expect(store.space(named: "spaces/new-1") != nil)

        // An existing empty direct message is found, not created again.
        chat.update { $0.existingDMs["users/zed"] = Space(name: "spaces/zed-dm", spaceType: "DIRECT_MESSAGE") }
        let zed = try #require(store.directory.first { $0.user == "users/zed" })
        await store.startConversation(with: [zed])
        #expect(store.selection == "spaces/zed-dm")
        #expect(chat.update { $0.created } == ["users/bob"])
    }

    @Test func failedSendCanBeRetried() async throws {
        let store = await makeStore()
        store.selection = "spaces/team"
        await store.open("spaces/team")

        chat.update { $0.sendFails = true }
        await store.send("  hi there \n", to: "spaces/team")
        let pending = try #require(store.transcript(for: "spaces/team").pending.first)
        #expect(pending.text == "hi there")
        #expect(pending.error == "Server error")

        chat.update { $0.sendFails = false }
        await store.retry(pending, in: "spaces/team")
        let transcript = store.transcript(for: "spaces/team")
        #expect(transcript.pending.isEmpty)
        #expect(transcript.messages.last?.text == "hi there")
        #expect(store.isMine(try #require(transcript.messages.last)))
        #expect(store.unreadCount == 0)
    }

    @Test func anImageIsUploadedOnceAndSentWithTheText() async throws {
        let store = await makeStore()
        store.selection = "spaces/team"
        await store.open("spaces/team")
        let image = OutgoingFile(data: Data([1, 2, 3]), filename: "Pasted image.png", contentType: "image/png")

        chat.update { $0.sendFails = true }
        await store.send("look", file: image, to: "spaces/team")
        let pending = try #require(store.transcript(for: "spaces/team").pending.first)
        #expect(pending.file == image)
        #expect(pending.error != nil)

        chat.update { $0.sendFails = false }
        await store.retry(pending, in: "spaces/team")
        #expect(store.transcript(for: "spaces/team").pending.isEmpty)
        // Try Again used the upload from the first attempt.
        #expect(chat.update { $0.uploads } == ["Pasted image.png"])
        #expect(chat.update { $0.sentAttachments } == ["token-1"])
    }

    @Test func anImageCanBeSentWithoutText() async throws {
        let store = await makeStore()
        await store.open("spaces/team")
        let image = OutgoingFile(data: Data([1]), filename: "a.png", contentType: "image/png")
        await store.send("  ", file: image, to: "spaces/team")
        #expect(chat.update { $0.sentAttachments } == ["token-1"])
        await store.send("  ", to: "spaces/team")
        #expect(chat.update { $0.sentAttachments.count } == 1)
    }
}
