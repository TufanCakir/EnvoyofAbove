//
//  PlayerManager.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation
import Observation

@MainActor
@Observable
final class PlayerManager {

    private(set) var status = PlayerStatus()

    private let defaults: UserDefaults
    private let saveKey = "envoy.pact.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let campaign = try? Campaign.bundled.get() else { return }
        if let data = defaults.data(forKey: saveKey),
            let saved = try? JSONDecoder().decode(PlayerStatus.self, from: data)
        {
            status = saved
            status.normalize()
        }
        status.availableCards = max(
            0,
            campaign.pact.capacity - status.usedCards
        )
    }

    private func save() {
        if let data = try? JSONEncoder().encode(status) {
            defaults.set(data, forKey: saveKey)
        }
    }

    // MARK: - Modification

    func update(
        _ changes: (inout PlayerStatus) -> Void
    ) {

        var updated = status

        changes(&updated)

        updated.normalize()

        status = updated
        save()
    }

    // MARK: - Loading

    func load(_ status: PlayerStatus) {

        var validated = status

        validated.normalize()

        self.status = validated
    }

    // MARK: - Reset

    func reset() {

        status = PlayerStatus()
        status.availableCards = (try? Campaign.bundled.get().pact.capacity) ?? 0
        save()
    }
}
