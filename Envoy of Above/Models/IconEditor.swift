//
//  IconEditor.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

@Observable
final class IconEditor {
    var icon = VectorIcon()
    var layer = 0
    var selected: UUID?
    var tool = IconTool.pen
    var defaults = IconPaint()
    var sides = 6
    var snap = false
    var grid = true
    var zoom = 1.0
    var pan = CGSize.zero
    var panning = false
    private(set) var undoStack: [VectorIcon] = []
    private(set) var redoStack: [VectorIcon] = []
    private var original: VectorIcon?
    private var handle: Int?
    private var start = CGPoint.zero
    private var initialPan = CGSize.zero
    private var baseOffset = CGPoint.zero

    var index: Int? {
        icon.layers[layer].shapes.firstIndex { $0.id == selected }
    }

    var selection: IconShape? {
        guard let index else { return nil }
        return icon.layers[layer].shapes[index]
    }

    var paint: IconPaint {
        get { selection?.paint ?? defaults }
        set {
            defaults = newValue
            if let index { icon.layers[layer].shapes[index].paint = newValue }
        }
    }

    private var sliderStart: VectorIcon?

    func sliding(_ active: Bool) {
        if active {
            sliderStart = icon
        } else if let before = sliderStart {
            sliderStart = nil
            record(before)
        }
    }

    func record(_ before: VectorIcon) {
        guard sliderStart == nil else { return }
        guard before != icon else { return }
        undoStack.append(before)
        if undoStack.count > 60 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    func edit(_ change: () -> Void) {
        let before = icon
        change()
        record(before)
    }

    func replace(_ value: VectorIcon) {
        icon = value
        layer = icon.layers.count - 1
        selected = nil
        zoom = 1
        pan = .zero
        tool = value.layers.allSatisfy { $0.shapes.isEmpty } ? .pen : .select
        panning = false
    }

    private func restore(_ value: VectorIcon) {
        icon = value
        layer = min(layer, icon.layers.count - 1)
        if index == nil { selected = nil }
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(icon)
        restore(previous)
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(icon)
        restore(next)
    }

    var gridStep: Double { 64 / Double(min(icon.size, 32)) }

    func point(_ position: CGPoint, side: Double) -> CGPoint {
        func coordinate(_ v: Double, _ shift: Double) -> Double {
            let value = 32 + (v - side / 2 - shift) * 64 / (side * zoom)
            return snap ? (value / gridStep).rounded() * gridStep : value
        }
        return CGPoint(
            x: coordinate(position.x, pan.width),
            y: coordinate(position.y, pan.height)
        )
    }

    private func hit(_ p: CGPoint) -> (Int, Int)? {
        for l in icon.layers.indices.reversed() where icon.layers[l].visible {
            if let i = icon.layers[l].shapes.lastIndex(where: {
                $0.visible && $0.contains(p)
            }) {
                return (l, i)
            }
        }
        return nil
    }

    func drag(_ value: DragGesture.Value, side: CGFloat) {
        let p = point(value.location, side: side)
        if original == nil {
            original = icon
            initialPan = pan
            start = point(value.startLocation, side: side)
            if !panning { begin() }
        }
        if panning {
            pan = CGSize(
                width: initialPan.width + value.translation.width,
                height: initialPan.height + value.translation.height
            )
            return
        }
        if tool == .eraser {
            if let (l, i) = hit(p) { icon.layers[l].shapes.remove(at: i) }
            return
        }
        guard let index, var shape = selection else { return }
        switch tool {
        case .select:
            if let handle {
                // Bake the current transform before changing a control point.
                shape.points[handle] = p
            } else {
                shape.offset = CGPoint(
                    x: baseOffset.x + p.x - start.x,
                    y: baseOffset.y + p.y - start.y
                )
            }
        case .pen:
            if shape.points.last != p { shape.points.append(p) }
        default:
            shape.points = vertices(to: p)
        }
        icon.layers[layer].shapes[index] = shape
    }

    private func begin() {
        guard tool == .select else {
            selected = nil
            guard tool != .eraser, icon.layers[layer].visible else { return }
            let item = IconShape(tool: tool, points: [start], paint: defaults)
            selected = item.id
            icon.layers[layer].shapes.append(item)
            return
        }
        if let index, var curve = selection, curve.tool == .bezier {
            let transform = curve.transform
            let points = curve.points.map { $0.applying(transform) }
            if let i = points.firstIndex(where: {
                hypot($0.x - start.x, $0.y - start.y) < 2.4 / zoom
            }) {
                handle = i
                curve.points = points
                curve.offset = .zero
                curve.angle = 0
                curve.scale = 1
                curve.flipX = false
                curve.flipY = false
                icon.layers[layer].shapes[index] = curve
                return
            }
        }
        selected = nil
        if let (l, i) = hit(start) {
            layer = l
            let shape = icon.layers[l].shapes[i]
            selected = shape.id
            baseOffset = shape.offset
        }
    }

    private func vertices(to p: CGPoint) -> [CGPoint] {
        let dx = p.x - start.x
        let dy = p.y - start.y
        switch tool {
        case .circle:
            let d = max(abs(dx), abs(dy))
            return [
                start,
                CGPoint(
                    x: start.x + (dx < 0 ? -d : d),
                    y: start.y + (dy < 0 ? -d : d)
                ),
            ]
        case .triangle:
            return [
                CGPoint(x: start.x + dx / 2, y: start.y),
                CGPoint(x: start.x, y: p.y), p,
            ]
        case .polygon:
            return (0..<sides).map { i in
                let t = Double(i) * 2 * .pi / Double(sides)
                return CGPoint(
                    x: start.x + dx * (1 + sin(t)) / 2,
                    y: start.y + dy * (1 - cos(t)) / 2
                )
            }
        case .bezier:
            let bow = hypot(dx, dy) * 0.35
            return [
                start, CGPoint(x: start.x + dx / 3, y: start.y - bow),
                CGPoint(x: p.x - dx / 3, y: p.y + bow), p,
            ]
        default: return [start, p]
        }
    }

    func finish(cancel: Bool = false) {
        guard let original else { return }
        if cancel {
            icon = original
            pan = initialPan
            selected = nil
        } else {
            if !panning, tool != .select, let index, let shape = selection,
                Set(shape.points.map { $0.x }).count == 1
                    && Set(shape.points.map { $0.y }).count == 1
            {
                icon.layers[layer].shapes.remove(at: index)
                selected = nil
            }
            record(original)
            if tool == .bezier { tool = .select }
        }
        self.original = nil
        handle = nil
    }
}
