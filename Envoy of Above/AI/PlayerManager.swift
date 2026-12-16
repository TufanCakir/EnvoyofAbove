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

    // MARK: - Modification

    func update(
        _ changes: (inout PlayerStatus) -> Void
    ) {

        var updated = status

        changes(&updated)

        updated.normalize()

        status = updated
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
    }
}
