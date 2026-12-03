import SwiftUI
import AppKit

/// Genuine AppKit NSDraggingSource overlay so dragging the chip onto macOS System Settings
/// delivers a real Finder file:// URL with Keynap's AppIcon as the drag preview.
private struct FileDragOverlay: NSViewRepresentable {
    let fileURL: URL
    @Binding var isDragging: Bool

    func makeNSView(context: Context) -> DragSourceView {
        let view = DragSourceView()
        view.fileURL = fileURL
        view.onDragStateChange = { dragging in
            DispatchQueue.main.async {
                self.isDragging = dragging
            }
        }
        return view
    }

    func updateNSView(_ nsView: DragSourceView, context: Context) {
        nsView.fileURL = fileURL
    }

    final class DragSourceView: NSView, NSDraggingSource {
        var fileURL: URL?
        var onDragStateChange: ((Bool) -> Void)?
        private var mouseDownEvent: NSEvent?

        override func mouseDown(with event: NSEvent) {
            mouseDownEvent = event
        }

        override func mouseDragged(with event: NSEvent) {
            guard let url = fileURL, let downEvent = mouseDownEvent else { return }
            let dx = event.locationInWindow.x - downEvent.locationInWindow.x
            let dy = event.locationInWindow.y - downEvent.locationInWindow.y
            guard hypot(dx, dy) >= 4 else { return }

            mouseDownEvent = nil

            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = NSSize(width: 48, height: 48)
            let localPt = convert(event.locationInWindow, from: nil)
            let dragFrame = NSRect(x: localPt.x - 24, y: localPt.y - 24, width: 48, height: 48)
            item.setDraggingFrame(dragFrame, contents: icon)

            onDragStateChange?(true)
            beginDraggingSession(with: [item], event: downEvent, source: self)
        }

        override func mouseUp(with event: NSEvent) {
            mouseDownEvent = nil
        }

        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            .copy
        }

        func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            onDragStateChange?(false)
        }
    }
}

/// Tactile card that users can drag directly into macOS System Settings.
struct DraggableAppChip: View {
    @State private var isHovering: Bool = false
    @State private var isDragging: Bool = false

    private var appBundleURL: URL {
        Bundle.main.bundleURL
    }

    private var appDisplayFileName: String {
        appBundleURL.lastPathComponent.hasSuffix(".app") ? appBundleURL.lastPathComponent : "Keynap.app"
    }

    var body: some View {
        ZStack {
            HStack(spacing: 10) {
                BrandMarkView(size: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(appDisplayFileName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(QPColor.textPrimary)
                        .lineLimit(1)
                    Text(L10n.dragChipSubtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(QPColor.brandPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 6)

                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(QPColor.textMuted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                    .fill(isDragging ? QPColor.brandSurface : QPColor.bgSubtle.opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                    .stroke(
                        isDragging || isHovering ? QPColor.brandPrimary : QPColor.divider,
                        style: StrokeStyle(lineWidth: isDragging ? 1.5 : 1.0, dash: isHovering && !isDragging ? [4, 3] : [])
                    )
            )
            .scaleEffect(isDragging && !QPAnimation.reduceMotion ? 0.985 : 1.0)

            FileDragOverlay(fileURL: appBundleURL, isDragging: $isDragging)
        }
        .frame(height: 52)
        .onHover { hovering in
            withAnimation(QPAnimation.hover) {
                isHovering = hovering
            }
            if hovering {
                NSCursor.openHand.push()
            } else {
                NSCursor.pop()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(appDisplayFileName), \(L10n.dragChipSubtitle)")
    }
}
