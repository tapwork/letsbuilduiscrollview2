//
//  DemoViewControllers.swift
//  ScrollView
//
//  Three tabs to compare side by side: the 2019 variant (`ViewController`, unchanged),
//  the second variant with physics (`PhysicsScrollView`) and Apple's UIScrollView.
//  The last two show the same grid, wider and taller than the screen, so both axes scroll.
//

import UIKit

enum DemoContent {

    static let columns = 4
    static let rows = 50
    static let tileSize = CGSize(width: 200, height: 100)
    static let spacing: CGFloat = 10

    /// Adds the grid of labels to `view` and returns the size it needs.
    static func fill(_ view: UIView) -> CGSize {
        for row in 0..<rows {
            for column in 0..<columns {
                let label = UILabel()
                label.text = "\(row) · \(column)"
                label.textAlignment = .center
                label.backgroundColor = (row + column).isMultiple(of: 2) ? .systemRed : .systemOrange
                label.frame = CGRect(
                    x: spacing + CGFloat(column) * (tileSize.width + spacing),
                    y: spacing + CGFloat(row) * (tileSize.height + spacing),
                    width: tileSize.width,
                    height: tileSize.height
                )
                view.addSubview(label)
            }
        }
        return CGSize(
            width: spacing + CGFloat(columns) * (tileSize.width + spacing),
            height: spacing + CGFloat(rows) * (tileSize.height + spacing)
        )
    }

    static func tabs() -> UITabBarController {
        let original = ViewController()
        original.tabBarItem = UITabBarItem(title: "2019", image: UIImage(systemName: "clock"), tag: 0)

        let physics = PhysicsViewController()
        physics.tabBarItem = UITabBarItem(title: "Physics", image: UIImage(systemName: "wind"), tag: 1)

        let uiKit = UIKitScrollViewController()
        uiKit.tabBarItem = UITabBarItem(title: "UIScrollView", image: UIImage(systemName: "apple.logo"), tag: 2)

        let tabs = UITabBarController()
        tabs.viewControllers = [original, physics, uiKit]
        tabs.selectedIndex = 1
        return tabs
    }
}

/// Second variant: `PhysicsScrollView`.
final class PhysicsViewController: UIViewController {

    private let scrollView = PhysicsScrollView()

    override func loadView() {
        view = scrollView
        view.backgroundColor = .systemYellow
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        scrollView.contentSize = DemoContent.fill(scrollView)
    }
}

/// The original, for comparison. Safe area insets are off so both start at the same place.
final class UIKitScrollViewController: UIViewController {

    private let scrollView = UIScrollView()

    override func loadView() {
        view = scrollView
        view.backgroundColor = .systemYellow
        scrollView.contentInsetAdjustmentBehavior = .never
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        scrollView.contentSize = DemoContent.fill(scrollView)
    }
}
