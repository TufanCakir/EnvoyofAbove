//
//  EnvoyGameplay.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated struct EnvoyGameMusicState: Sendable {
    var combatIntensity = 0.0
    var enemyCount = 0
    var bossPhase = 0
    var playerHealth = 1.0
    var exploration = 0.0
    var dangerLevel = 0.0
    var cinematic = false

    var intensity: Double {
        let tension =
            combatIntensity * 0.53 + dangerLevel * 0.22 + (1 - playerHealth)
            * 0.12
        let pressure =
            min(0.25, Double(enemyCount) * 0.024) + Double(bossPhase) * 0.12
        return min(1, max(0, tension + pressure - exploration * 0.16))
    }
}
