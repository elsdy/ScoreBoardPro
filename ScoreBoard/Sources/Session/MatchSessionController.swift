import SwiftUI
import Combine
import ScoreCore

enum SessionRole: Equatable {
    /// No match running.
    case idle
    /// Single-device play, no networking.
    case local
    /// This iPhone created the session and is the source of truth.
    case host
    /// Joined someone else's session.
    case participant
}

/// A nearby hosted session found while browsing.
struct DiscoveredSession: Identifiable, Equatable {
    let id: String
    let hostName: String
    let sportName: String
}

/// Central hub for the running match. All UI surfaces (iPhone screen,
/// external display, watch bridge) observe this single object.
@MainActor
final class MatchSessionController: ObservableObject {
    static let shared = MatchSessionController()

    // MARK: - Published state

    @Published private(set) var match: Match?
    @Published private(set) var state: MatchState?
    @Published private(set) var role: SessionRole = .idle
    @Published private(set) var claimedSide: TeamSide?
    @Published private(set) var slots: [SlotAssignment] = []
    @Published private(set) var connectedPeerNames: [String] = []
    @Published private(set) var discovered: [DiscoveredSession] = []
    @Published private(set) var isWatchReachable = false
    @Published var skin: SkinDefinition?
    @Published var preset: SportPreset?

    /// Called when the match transitions to finished (for history recording).
    var onMatchFinished: ((Match) -> Void)?

    // MARK: - Internals

    let deviceID: UUID
    private var hostModel: HostSessionModel?
    private var participantModel: ParticipantSessionModel?
    private var transport: MultipeerTransport?
    private lazy var watchBridge = PhoneWatchBridge(controller: self)
    private var wasFinished = false

    private init() {
        let key = "deviceID"
        if let stored = UserDefaults.standard.string(forKey: key), let id = UUID(uuidString: stored) {
            deviceID = id
        } else {
            let id = UUID()
            UserDefaults.standard.set(id.uuidString, forKey: key)
            deviceID = id
        }
        watchBridge.activate()
    }

    // MARK: - Session lifecycle

    func startLocalMatch(config: MatchConfig, preset: SportPreset, skin: SkinDefinition?) {
        endSession()
        match = Match(config: config)
        role = .local
        claimedSide = .a
        self.preset = preset
        self.skin = skin
        refreshDerivedState()
    }

    func hostSession(config: MatchConfig, preset: SportPreset, skin: SkinDefinition?) {
        endSession()
        let newMatch = Match(config: config)
        hostModel = HostSessionModel(hostDeviceID: deviceID, match: newMatch)
        hostModel?.claimSlot(deviceID: deviceID, side: .a)
        match = newMatch
        role = .host
        claimedSide = .a
        self.preset = preset
        self.skin = skin

        let transport = MultipeerTransport(displayName: UIDevice.current.name)
        configure(transport: transport)
        transport.startHosting(sportName: preset.displayName.resolved())
        self.transport = transport
        pushSlots()
        refreshDerivedState()
    }

    func startBrowsing() {
        if role == .idle && transport == nil {
            let transport = MultipeerTransport(displayName: UIDevice.current.name)
            configure(transport: transport)
            self.transport = transport
        }
        transport?.startBrowsing()
    }

    func stopBrowsing() {
        guard role != .host else { return }
        transport?.stopBrowsing()
        discovered = []
    }

    func join(_ session: DiscoveredSession) {
        guard let transport else { return }
        role = .participant
        transport.invite(peerWithID: session.id)
    }

    func claimSlot(_ side: TeamSide) {
        switch role {
        case .host:
            guard hostModel?.claimSlot(deviceID: deviceID, side: side) == true else { break }
            claimedSide = side
            pushSlots()
        case .participant:
            transport?.sendToHost(.claimSlot(deviceID: deviceID, side: side))
        case .local:
            claimedSide = side
        case .idle:
            break
        }
        refreshDerivedState()
    }

    func endSession() {
        if role == .host {
            transport?.broadcast(.sessionEnded)
        }
        transport?.stop()
        transport = nil
        hostModel = nil
        participantModel = nil
        match = nil
        state = nil
        role = .idle
        claimedSide = nil
        slots = []
        connectedPeerNames = []
        discovered = []
        wasFinished = false
        preset = nil
        skin = nil
        pushStateToWatch()
    }

    // MARK: - Scoring (from phone UI or watch)

    func scorePoint(side: TeamSide) {
        submit(.pointScored(side: side))
    }

    func scorePointForMySide() {
        guard let side = claimedSide else { return }
        submit(.pointScored(side: side))
    }

    func undo() {
        submit(.undo)
    }

    func timeout(side: TeamSide) {
        submit(.timeout(side: side))
    }

    private func submit(_ event: MatchEvent) {
        switch role {
        case .idle:
            return
        case .local:
            match?.append(event)
        case .host:
            guard var model = hostModel else { return }
            let proposal = EventEnvelope(
                sessionID: model.sessionID, seq: nil, senderID: deviceID, event: event
            )
            if let confirmed = model.confirm(proposal) {
                transport?.broadcast(.confirm(confirmed))
            }
            hostModel = model
            match = model.match
        case .participant:
            guard var model = participantModel else { return }
            let proposal = model.propose(event)
            participantModel = model
            match = model.match
            transport?.sendToHost(.propose(proposal))
        }
        refreshDerivedState()
    }

    // MARK: - Transport wiring

    private func configure(transport: MultipeerTransport) {
        transport.onMessage = { [weak self] message, peer in
            Task { @MainActor in
                self?.handle(message, from: peer)
            }
        }
        transport.onPeersChanged = { [weak self] peers in
            Task { @MainActor in
                guard let self else { return }
                self.connectedPeerNames = peers.map(\.id)
                if self.role == .participant {
                    // Reconnected (or first connect): pull the full log.
                    self.transport?.sendToHost(.hello(device: DeviceIdentity(
                        id: self.deviceID, name: UIDevice.current.name
                    )))
                }
            }
        }
        transport.onDiscoveredChanged = { [weak self] sessions in
            Task { @MainActor in
                self?.discovered = sessions
            }
        }
    }

    private func handle(_ message: SyncMessage, from peer: SyncPeer) {
        switch role {
        case .host:
            handleAsHost(message, from: peer)
        case .participant:
            handleAsParticipant(message)
        case .local, .idle:
            break
        }
    }

    private func handleAsHost(_ message: SyncMessage, from peer: SyncPeer) {
        guard var model = hostModel else { return }
        switch message {
        case .hello, .requestSnapshot:
            transport?.send(.snapshot(model.snapshot), to: peer)
            transport?.send(.slots(model.slotAssignments), to: peer)
        case .propose(let envelope):
            if let confirmed = model.confirm(envelope) {
                transport?.broadcast(.confirm(confirmed))
            } else {
                // Rejected: resync the sender so its optimistic state rolls back.
                transport?.send(.snapshot(model.snapshot), to: peer)
            }
            hostModel = model
            match = model.match
        case .claimSlot(let claimingDevice, let side):
            model.claimSlot(deviceID: claimingDevice, side: side)
            hostModel = model
            pushSlots()
        case .confirm, .snapshot, .slots, .sessionEnded:
            break
        }
        refreshDerivedState()
    }

    private func handleAsParticipant(_ message: SyncMessage) {
        switch message {
        case .snapshot(let snapshot):
            if participantModel == nil || participantModel?.sessionID != snapshot.sessionID {
                participantModel = ParticipantSessionModel(snapshot: snapshot, deviceID: deviceID)
            } else {
                participantModel?.apply(snapshot: snapshot)
            }
            match = participantModel?.match
        case .confirm(let envelope):
            participantModel?.receiveConfirmation(envelope)
            match = participantModel?.match
        case .slots(let assignments):
            participantModel?.apply(slots: assignments)
            slots = assignments
            claimedSide = assignments.first { $0.deviceID == deviceID }?.side
        case .sessionEnded:
            endSession()
        case .hello, .propose, .requestSnapshot, .claimSlot:
            break
        }
        refreshDerivedState()
    }

    private func pushSlots() {
        guard let model = hostModel else { return }
        slots = model.slotAssignments
        transport?.broadcast(.slots(model.slotAssignments))
    }

    // MARK: - Derived state fan-out

    private func refreshDerivedState() {
        if role == .participant, let model = participantModel {
            claimedSide = model.claimedSide
        }
        let newState = match?.state
        state = newState

        if let match, let newState, newState.phase.isFinished, !wasFinished {
            wasFinished = true
            onMatchFinished?(match)
        }
        if newState?.phase.isFinished == false {
            wasFinished = false
        }
        pushStateToWatch()
    }

    // MARK: - Watch bridge

    func watchReachabilityChanged(_ reachable: Bool) {
        isWatchReachable = reachable
        if reachable {
            pushStateToWatch()
        }
    }

    func handleWatchCommand(_ command: WatchCommand) {
        switch command {
        case .scorePoint(let side):
            if let side {
                scorePoint(side: side)
            } else {
                scorePointForMySide()
            }
        case .undo:
            undo()
        case .requestState:
            pushStateToWatch()
        }
    }

    private func pushStateToWatch() {
        watchBridge.push(state: currentWatchState())
    }

    private func currentWatchState() -> WatchStateUpdate {
        guard let match, let state else { return .idle }
        let advantage: Bool
        let pointDisplays: SidePair<String>
        switch match.config.scoringSystem {
        case .tennisStyle(let rules):
            advantage = rules.advantageScoring
            pointDisplays = SidePair(
                a: state.tennisCallout(for: .a, advantageScoring: advantage),
                b: state.tennisCallout(for: .b, advantageScoring: advantage)
            )
        case .pointBased:
            pointDisplays = SidePair(a: String(state.points.a), b: String(state.points.b))
        }
        var winner: TeamSide?
        if case .finished(let side) = state.phase {
            winner = side
        }
        return WatchStateUpdate(
            isMatchActive: true,
            mySide: claimedSide ?? .a,
            playerNames: SidePair(a: match.config.players.a.name, b: match.config.players.b.name),
            accentHexes: SidePair(a: match.config.players.a.colorHex, b: match.config.players.b.colorHex),
            pointDisplays: pointDisplays,
            gamesWon: state.gamesWon,
            server: state.server,
            isFinished: state.phase.isFinished,
            winner: winner,
            canUndo: match.canUndo,
            completedGamesCount: state.completedGames.count,
            sportName: preset?.displayName.resolved() ?? ""
        )
    }
}
