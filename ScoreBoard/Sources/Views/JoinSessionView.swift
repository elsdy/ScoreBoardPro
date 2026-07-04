import SwiftUI
import ScoreCore

/// Browse nearby hosted sessions, join one, and claim a player slot.
struct JoinSessionView: View {
    let onJoined: () -> Void

    @EnvironmentObject private var session: MatchSessionController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if session.role == .participant {
                    slotPicker
                } else {
                    browser
                }
            }
            .navigationTitle("Join Match")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        session.endSession()
                        dismiss()
                    }
                }
            }
        }
        .onAppear { session.startBrowsing() }
        .onDisappear {
            if session.role != .participant {
                session.stopBrowsing()
            }
        }
    }

    private var browser: some View {
        List {
            Section {
                if session.discovered.isEmpty {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Looking for nearby matches…")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(session.discovered) { found in
                        Button {
                            session.join(found)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(found.hostName)
                                    .font(.headline)
                                Text(found.sportName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } footer: {
                Text("Both iPhones need Wi-Fi or Bluetooth enabled and the host must have started a nearby session.")
            }
        }
    }

    private var slotPicker: some View {
        VStack(spacing: 24) {
            if session.match == nil {
                ProgressView("Syncing match…")
            } else {
                Text("Pick your player slot")
                    .font(.system(.title3, design: .rounded, weight: .bold))

                HStack(spacing: 16) {
                    slotButton(.a)
                    slotButton(.b)
                }
                .padding(.horizontal)

                Button {
                    onJoined()
                } label: {
                    Text("Enter Scoreboard")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .disabled(session.claimedSide == nil)
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 40)
    }

    private func slotButton(_ side: TeamSide) -> some View {
        let name = session.match?.config.players[side].name ?? (side == .a ? "Player 1" : "Player 2")
        let takenByOther = session.slots.contains {
            $0.side == side && $0.deviceID != session.deviceID
        }
        let isMine = session.claimedSide == side
        return Button {
            session.claimSlot(side)
        } label: {
            VStack(spacing: 8) {
                Image(systemName: isMine ? "person.fill.checkmark" : "person")
                    .font(.system(size: 30))
                Text(name)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                if takenByOther {
                    Text("Taken")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isMine ? Color.accentColor.opacity(0.25) : Color.white.opacity(0.06))
            )
        }
        .buttonStyle(.plain)
        .disabled(takenByOther)
    }
}

#Preview {
    JoinSessionView(onJoined: {})
        .environmentObject(MatchSessionController.shared)
        .preferredColorScheme(.dark)
}
