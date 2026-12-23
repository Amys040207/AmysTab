import Cocoa

/// The puppy sitting on the Quit button of the Settings window. Clicking it cheers it up.
class SettingsPuppy: PuppyView {
    private static let scale = CGFloat(0.85)
    private static let treats: [PuppyMood] = [.love, .excited, .playful, .curious]
    private var clicks = 0
    private var calmDown: DispatchWorkItem?

    override var mouseDownCanMoveWindow: Bool { false }

    convenience init() {
        self.init(mirrored: false)
        setDrawingScale(Self.scale)
        translatesAutoresizingMaskIntoConstraints = false
        fit(Self.canvas.width * Self.scale, Self.canvas.height * Self.scale)
        setAccessibilityElement(false)
        refreshVisibility()
    }

    /// How far below its top edge the puppy's seat goes.
    static var seatDepth: CGFloat { edgeY * scale - 6 }

    func refreshVisibility() { isHidden = !Preferences.puppyShown }

    func dress() { wear(PuppyCloset.outfit(onLeft: false), turned: PuppyCloset.turned(onLeft: false)) }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        dress()
        show(.happy, animated: isAnimated)
    }

    override func mouseDown(with event: NSEvent) {
        let mood = Self.treats[clicks % Self.treats.count]
        clicks += 1
        show(mood, animated: isAnimated)
        if isAnimated { hop(clicks % 2 == 0 ? 1 : -1) }
        calmDown?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            show(.happy, animated: isAnimated)
        }
        calmDown = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
    }

    private var isAnimated: Bool { !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
}
