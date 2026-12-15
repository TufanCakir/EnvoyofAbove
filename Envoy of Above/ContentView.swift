//
//  ContentView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

struct ContentView: View {

    var body: some View {

        ZStack {

            background

            VStack {

                Spacer()

                title

                Spacer()

                startButton

                Spacer()

            }
        }
    }

    private var startButton: some View {
        Button(action: {
            print("Game started")
        }) {
            Text("PRESS TO START")
                .font(.system(size: 20, weight: .black, design: .serif))
                .tracking(4)
                .foregroundStyle(
                    LinearGradient.envoyOfAboveText
                )

        }
    }

    private var title: some View {
        Text("ENVOY OF ABOVE")
            .font(.system(size: 30, weight: .black, design: .serif))
            .tracking(4)
            .foregroundStyle(
                LinearGradient.envoyOfAboveText
            )

    }

    private var background: some View {
        LinearGradient.envoyOfAboveBackground
            .ignoresSafeArea()
    }
}

#Preview {
    ContentView()
}
