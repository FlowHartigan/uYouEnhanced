import SwiftUI
import UIKit

@objc(YTHeaderView)
final class FixtureYTHeaderView: UIView {
    private var titleSlot: UIView?

    @objc(setCustomTitleView:)
    dynamic func installCustomTitle(_ title: UIView?) {
        titleSlot?.removeFromSuperview()
        titleSlot = title
        if let title { addSubview(title) }
    }

    @objc(customTitleView)
    dynamic func liveCustomTitle() -> UIView? { titleSlot }

    @objc(setTitle:)
    dynamic func installTextTitle(_ title: String?) {
        let label = UILabel(frame: CGRect(x: 18, y: 12, width: 140, height: 24))
        label.text = title
        label.accessibilityIdentifier = "fixture-native-text"
        _ = perform(NSSelectorFromString("setCustomTitleView:"), with: label)
    }
}

@main
struct WordmarkHarnessApp: App {
    var body: some Scene { WindowGroup { FixtureHost().ignoresSafeArea(edges: .bottom) } }
}

struct FixtureHost: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> FixtureController { FixtureController() }
    func updateUIViewController(_ controller: FixtureController, context: Context) {}
}

final class FixtureController: UIViewController {
    private var header: FixtureYTHeaderView?
    private var logo: UIImageView?
    private var cycle = 0
    private var lifecycleScenario: Bool {
        ProcessInfo.processInfo.arguments.contains("--first-then-anonymous")
    }
    private lazy var anonymousLogo: Bool = {
        guard lifecycleScenario else { return false }
        let files = FileManager.default
        let marker = files.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("wordmark-harness-has-launched")
        if ProcessInfo.processInfo.arguments.contains("--reset-launch-history") {
            try? files.removeItem(at: marker)
        }
        let hasLaunched = files.fileExists(atPath: marker.path)
        if !hasLaunched { try? Data([1]).write(to: marker, options: .atomic) }
        return hasLaunched
    }()
    private var textTitle: Bool { ProcessInfo.processInfo.arguments.contains("--text-title") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let recreate = UIButton(type: .system)
        recreate.setTitle("Recreate header", for: .normal)
        recreate.accessibilityIdentifier = "recreate"
        recreate.addTarget(self, action: #selector(rebuild), for: .touchUpInside)
        let reload = UIButton(type: .system)
        reload.setTitle("Host replaces logo", for: .normal)
        reload.accessibilityIdentifier = "reload-logo"
        reload.addTarget(self, action: #selector(restoreOriginal), for: .touchUpInside)
        let inspect = UIButton(type: .system)
        inspect.setTitle("Check rendered badge", for: .normal)
        inspect.accessibilityIdentifier = "inspect"
        inspect.addTarget(self, action: #selector(checkRenderedBadge(_:)), for: .touchUpInside)
        let mode = UILabel()
        mode.accessibilityIdentifier = "fixture-mode"
        mode.text = anonymousLogo ? "Anonymous title after relaunch" : "Named title on first launch"
        let actions = UIStackView(arrangedSubviews: [recreate, reload, inspect, mode])
        actions.axis = .vertical
        actions.spacing = 16
        actions.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(actions)
        NSLayoutConstraint.activate([
            actions.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            actions.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
        rebuild()
    }

    @objc private func rebuild() {
        header?.removeFromSuperview()
        let current = FixtureYTHeaderView()
        current.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(current)
        NSLayoutConstraint.activate([
            current.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            current.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            current.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            current.heightAnchor.constraint(equalToConstant: 70),
        ])
        let logo = UIImageView(frame: CGRect(x: 18, y: 12, width: 96, height: 24))
        logo.isAccessibilityElement = true
        logo.accessibilityIdentifier = "fixture-logo"
        let other = UIImageView(frame: CGRect(x: 244, y: 12, width: 96, height: 24))
        other.image = anonymousLogo ? anonymousNativeLogo() : synthetic()
        other.accessibilityLabel = "Unrelated image"
        other.accessibilityIdentifier = "unrelated"
        other.isAccessibilityElement = true
        current.addSubview(other)
        if textTitle {
            _ = current.perform(NSSelectorFromString("setTitle:"), with: "YouTube" as NSString)
        } else if lifecycleScenario {
            let slot = UIView(frame: CGRect(x: 18, y: 12, width: 96, height: 24))
            logo.frame = slot.bounds
            slot.addSubview(logo)
            _ = current.perform(NSSelectorFromString("setCustomTitleView:"), with: slot)
        } else {
            current.addSubview(logo)
        }
        self.header = current
        self.logo = logo
        // Model the async logo assignment seen on the real Home screen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self, weak logo] in
            guard let self, let logo, logo === self.logo else { return }
            logo.image = self.anonymousLogo ? self.anonymousNativeLogo() : UIImage(named: "youtube_logo")
        }
    }

    @objc private func restoreOriginal() {
        // Once recognized, even a new unnamed/freshly rendered image can arrive.
        logo?.accessibilityLabel = "Native replacement"
        logo?.image = anonymousLogo ? anonymousNativeLogo() : synthetic()
        cycle += 1
        view.accessibilityValue = String(cycle)
    }

    @objc private func checkRenderedBadge(_ sender: UIButton) {
        // Sample inside the red badge (away from the white triangle).
        guard let image = logo?.image?.cgImage,
              let point = image.cropping(to: CGRect(
                  x: CGFloat(image.width / 16), y: CGFloat(image.height / 2), width: 1, height: 1
              )) else {
            sender.accessibilityValue = "missing image"
            return
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        pixel.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            let context = CGContext(data: bytes.baseAddress, width: 1, height: 1,
                                    bitsPerComponent: 8, bytesPerRow: 4,
                                    space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(point, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        sender.accessibilityValue = pixel[0] > 230 && pixel[1] < 125 && pixel[2] < 140
            ? "red badge" : "native image"
    }

    private func anonymousNativeLogo() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 96, height: 24)).image { _ in
            UIColor(red: 0.75, green: 0, blue: 0.08, alpha: 1).setFill()
            UIBezierPath(roundedRect: CGRect(x: 0, y: 4, width: 25, height: 16), cornerRadius: 4).fill()
            UIColor.white.setFill()
            let play = UIBezierPath()
            play.move(to: CGPoint(x: 10, y: 8))
            play.addLine(to: CGPoint(x: 10, y: 16))
            play.addLine(to: CGPoint(x: 17, y: 12))
            play.close()
            play.fill()
            ("YouTube" as NSString).draw(at: CGPoint(x: 29, y: 3), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 15), .foregroundColor: UIColor.black
            ])
        }
    }

    private func synthetic() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 96, height: 24)).image { ctx in
            UIColor.blue.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 96, height: 24))
        }
    }
}
