import AppKit
import SwiftUI

struct EditorView: View {
    @ObservedObject var model: EditorModel
    var onDone: (NSImage) -> Void
    var onCancel: () -> Void

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.06, blue: 0.08)
                .ignoresSafeArea()

            // Centered canvas preserving aspect ratio
            GeometryReader { geo in
                let canvasFrame = fittedRect(imageSize: model.currentImage.size, inside: geo.size.insetBy(dx: 48, dy: 90))
                ZStack {
                    Image(nsImage: model.currentImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: canvasFrame.width, height: canvasFrame.height)
                        .shadow(color: .black.opacity(0.55), radius: 24, x: 0, y: 12)
                        .overlay(livePreviewOverlay(size: canvasFrame))
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let norm = normalize(point: value.location, in: canvasFrame)
                                    if !model.isDrawing {
                                        model.isDrawing = true
                                        model.startPoint = norm
                                        model.endPoint = norm
                                        model.freehandPoints = [norm]
                                    } else {
                                        model.endPoint = norm
                                        if model.tool == .pen || model.tool == .highlight {
                                            model.freehandPoints.append(norm)
                                        }
                                    }
                                }
                                .onEnded { _ in
                                    if model.isDrawing {
                                        model.commitStroke()
                                    }
                                }
                        )
                        .position(x: geo.size.width / 2, y: geo.size.height / 2 - 22)
                }
            }

            // Floating bottom dock
            VStack(spacing: 8) {
                Spacer()

                if model.tool == .blur {
                    blurModeBar
                }

                mainDock
            }
            .padding(.bottom, 22)
        }
    }

    // MARK: - Live Preview Overlay

    @ViewBuilder
    private func livePreviewOverlay(size: CGSize) -> some View {
        if model.isDrawing {
            Canvas { context, canvasSize in
                let p1 = CGPoint(x: model.startPoint.x * canvasSize.width, y: model.startPoint.y * canvasSize.height)
                let p2 = CGPoint(x: model.endPoint.x * canvasSize.width, y: model.endPoint.y * canvasSize.height)
                let swiftColor = Color(nsColor: model.currentColor)

                switch model.tool {
                case .blur:
                    let rect = CGRect(
                        x: min(p1.x, p2.x),
                        y: min(p1.y, p2.y),
                        width: abs(p2.x - p1.x),
                        height: abs(p2.y - p1.y)
                    )
                    context.fill(Path(rect), with: .color(model.blurMode == .blackout ? .black.opacity(0.8) : .white.opacity(0.18)))
                    context.stroke(
                        Path(rect),
                        with: .color(Color(red: 0.23, green: 0.51, blue: 0.96)),
                        style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                    )

                case .rect:
                    let rect = CGRect(
                        x: min(p1.x, p2.x),
                        y: min(p1.y, p2.y),
                        width: abs(p2.x - p1.x),
                        height: abs(p2.y - p1.y)
                    )
                    context.stroke(Path(rect), with: .color(swiftColor), lineWidth: model.strokeWidth)

                case .pen, .highlight:
                    guard model.freehandPoints.count >= 2 else { break }
                    var path = Path()
                    let first = model.freehandPoints[0]
                    path.move(to: CGPoint(x: first.x * canvasSize.width, y: first.y * canvasSize.height))
                    for pt in model.freehandPoints.dropFirst() {
                        path.addLine(to: CGPoint(x: pt.x * canvasSize.width, y: pt.y * canvasSize.height))
                    }
                    let color = model.tool == .highlight ? swiftColor.opacity(0.38) : swiftColor
                    let width = model.tool == .highlight ? max(12, model.strokeWidth * 3.8) : model.strokeWidth
                    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))

                case .arrow:
                    let dx = p2.x - p1.x
                    let dy = p2.y - p1.y
                    guard hypot(dx, dy) >= 2 else { break }
                    let head = 10.0 + model.strokeWidth * 1.6
                    let angle = atan2(dy, dx)
                    let shaftEnd = CGPoint(x: p2.x - cos(angle) * head * 0.65, y: p2.y - sin(angle) * head * 0.65)
                    var shaft = Path()
                    shaft.move(to: p1)
                    shaft.addLine(to: shaftEnd)
                    context.stroke(shaft, with: .color(swiftColor), style: StrokeStyle(lineWidth: model.strokeWidth, lineCap: .round))

                    var tip = Path()
                    tip.move(to: p2)
                    tip.addLine(to: CGPoint(x: p2.x - head * cos(angle - .pi / 6), y: p2.y - head * sin(angle - .pi / 6)))
                    tip.addLine(to: CGPoint(x: p2.x - head * cos(angle + .pi / 6), y: p2.y - head * sin(angle + .pi / 6)))
                    tip.closeSubpath()
                    context.fill(tip, with: .color(swiftColor))
                }
            }
            .allowsHitTesting(false)
        }
    }

    // MARK: - Blur Mode Pill

    private var blurModeBar: some View {
        HStack(spacing: 4) {
            ForEach(BlurMode.allCases) { mode in
                Button {
                    model.blurMode = mode
                } label: {
                    Text(mode.label)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(model.blurMode == mode ? Color.white : Color.white.opacity(0.68))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(model.blurMode == mode ? Color.white.opacity(0.18) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }

            Rectangle()
                .fill(Color.white.opacity(0.16))
                .frame(width: 1, height: 14)
                .padding(.horizontal, 4)

            Text("\(Int(model.blurStrength))")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.75))
                .frame(minWidth: 20)

            Slider(value: $model.blurStrength, in: 4...36, step: 1)
                .frame(width: 72)
                .tint(Color(red: 0.23, green: 0.51, blue: 0.96))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(Color(red: 0.06, green: 0.07, blue: 0.09).opacity(0.88))
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
        )
    }

    // MARK: - Main Dock

    private var mainDock: some View {
        HStack(spacing: 6) {
            // Tool buttons
            ForEach(EditorTool.allCases) { tool in
                Button {
                    model.tool = tool
                } label: {
                    Image(systemName: tool.systemImage)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(model.tool == tool ? Color.white : Color.white.opacity(0.72))
                        .frame(width: 34, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(model.tool == tool ? Color(red: 0.14, green: 0.45, blue: 0.92) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .help(tool.label)
            }

            dockSeparator

            // Color swatches
            HStack(spacing: 6) {
                ForEach(Array(EditorPalette.colors.enumerated()), id: \.offset) { idx, nsColor in
                    Button {
                        model.colorIndex = idx
                    } label: {
                        Circle()
                            .fill(Color(nsColor: nsColor))
                            .frame(width: 17, height: 17)
                            .overlay(
                                Circle()
                                    .stroke(model.colorIndex == idx ? Color.white : Color.white.opacity(0.2), lineWidth: model.colorIndex == idx ? 2.5 : 1)
                                    .padding(model.colorIndex == idx ? -3 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Color \(idx + 1)")
                }
            }
            .padding(.horizontal, 4)

            if model.tool != .blur {
                dockSeparator
                HStack(spacing: 4) {
                    Text("\(Int(model.strokeWidth))px")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.75))
                        .frame(minWidth: 30)
                    Slider(value: $model.strokeWidth, in: 2...20, step: 1)
                        .frame(width: 64)
                        .tint(Color(red: 0.23, green: 0.51, blue: 0.96))
                }
            }

            dockSeparator

            // Undo
            Button {
                model.undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(model.canUndo ? Color.white.opacity(0.9) : Color.white.opacity(0.3))
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)
            .disabled(!model.canUndo)
            .help("Undo (⌘Z)")

            // Cancel
            Button {
                onCancel()
            } label: {
                Text("Cancel")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.8))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            .help("Cancel (Esc)")

            // Done
            Button {
                onDone(model.currentImage)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11.5, weight: .bold))
                    Text("Done")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(Color(red: 0.14, green: 0.45, blue: 0.92))
                )
            }
            .buttonStyle(.plain)
            .help("Copy & Save (Enter)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(Color(red: 0.06, green: 0.07, blue: 0.09).opacity(0.9))
                .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                .shadow(color: .black.opacity(0.45), radius: 18, x: 0, y: 8)
        )
    }

    private var dockSeparator: some View {
        Rectangle()
            .fill(Color.white.opacity(0.15))
            .frame(width: 1, height: 20)
            .padding(.horizontal, 3)
    }

    // MARK: - Geometry Helpers

    private func fittedRect(imageSize: CGSize, inside bounds: CGSize) -> CGSize {
        guard imageSize.width > 0, imageSize.height > 0, bounds.width > 0, bounds.height > 0 else {
            return .zero
        }
        let scale = min(1.0, min(bounds.width / imageSize.width, bounds.height / imageSize.height))
        return CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
    }

    private func normalize(point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(
            x: max(0, min(1, point.x / max(1, size.width))),
            y: max(0, min(1, point.y / max(1, size.height)))
        )
    }
}

private extension CGSize {
    func insetBy(dx: CGFloat, dy: CGFloat) -> CGSize {
        CGSize(width: max(1, width - dx * 2), height: max(1, height - dy * 2))
    }
}
