//
//  IconWorkspace.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct IconWorkspace: View {
    let editor: IconEditor
    @State private var initialZoom: Double?
    @GestureState private var dragging = false

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let scaled = side * editor.zoom
            ZStack {
                Color.black
                ZStack {
                    Canvas { g, _ in
                        let step = scaled / 16
                        for row in 0..<16 {
                            for col in 0..<16
                            where (row + col).isMultiple(of: 2) {
                                let rect = CGRect(
                                    x: CGFloat(col) * step,
                                    y: CGFloat(row) * step,
                                    width: step,
                                    height: step
                                )
                                g.fill(
                                    Path(rect),
                                    with: .color(.white.opacity(0.055))
                                )
                            }
                        }
                    }
                    IconCanvas(icon: editor.icon)
                    Canvas { g, _ in
                        g.scaleBy(x: scaled / 64, y: scaled / 64)
                        let pixel = 64 / scaled
                        if editor.grid {
                            var grid = Path()
                            for n in stride(
                                from: 0.0,
                                through: 64,
                                by: editor.gridStep
                            ) {
                                grid.move(to: CGPoint(x: n, y: 0))
                                grid.addLine(to: CGPoint(x: n, y: 64))
                                grid.move(to: CGPoint(x: 0, y: n))
                                grid.addLine(to: CGPoint(x: 64, y: n))
                            }
                            g.stroke(
                                grid,
                                with: .color(.white.opacity(0.17)),
                                lineWidth: pixel * 0.6
                            )
                        }
                        if let item = editor.selection, item.visible,
                            editor.icon.layers[editor.layer].visible
                        {
                            let box = item.path.boundingRect.insetBy(
                                dx: -pixel * 3,
                                dy: -pixel * 3
                            )
                            g.stroke(
                                Path(box),
                                with: .color(.cyan),
                                style: StrokeStyle(
                                    lineWidth: pixel,
                                    dash: [4 * pixel]
                                )
                            )
                            if item.tool == .bezier {
                                let points = item.points.map {
                                    $0.applying(item.transform)
                                }
                                var handles = Path()
                                handles.addLines(points)
                                g.stroke(
                                    handles,
                                    with: .color(.cyan.opacity(0.6)),
                                    lineWidth: pixel
                                )
                                for p in points {
                                    let dot = CGRect(
                                        x: p.x - 4 * pixel,
                                        y: p.y - 4 * pixel,
                                        width: 8 * pixel,
                                        height: 8 * pixel
                                    )
                                    g.fill(
                                        Path(ellipseIn: dot),
                                        with: .color(.cyan)
                                    )
                                }
                            }
                        }
                    }
                }
                .frame(width: scaled, height: scaled)
                .background(Color.white.opacity(0.04))
                .offset(editor.pan)
            }
            .frame(width: side, height: side)
            .clipped()
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($dragging) { _, state, _ in state = true }
                    .onChanged {
                        if initialZoom == nil { editor.drag($0, side: side) }
                    }
                    .onEnded { _ in editor.finish() }
            )
            .simultaneousGesture(
                MagnifyGesture()
                    .onChanged { value in
                        if initialZoom == nil {
                            editor.finish(cancel: true)
                            initialZoom = editor.zoom
                        }
                        editor.zoom = min(
                            6,
                            max(1, (initialZoom ?? 1) * value.magnification)
                        )
                    }
                    .onEnded { _ in initialZoom = nil }
            )
            .onChange(of: dragging) { _, active in
                if !active { editor.finish() }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
