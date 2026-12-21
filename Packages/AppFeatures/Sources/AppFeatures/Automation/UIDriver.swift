import UIKit

#if DEBUG || AUTOMATION

/// Drives the UI in-process before `scripts/shot` captures: `--do "tap:Gin"`,
/// `--do "type:search=lime"`, `--do "wait:0.5"`, `--do dismiss` (close menus and the keyboard),
/// `--do "scroll:catalog.owned"` (scroll the target to the top of its scroll view),
/// `--do "touch:recipes.title"` (a tap that first checks a finger would reach the target),
/// `--do "expect:artStyle.sheet"` (fails unless the target is on screen). Targets match an
/// accessibility identifier first, then an exact accessibility label. Each step waits for the
/// screen to go idle.
@MainActor
enum UIDriver {
  struct Failure: Error, CustomStringConvertible {
    var description: String
  }

  enum Action: Equatable {
    case tap(String)
    /// A tap that first hit-tests the target's centre like a finger: it fails if the touch
    /// would land on something else (an overlay, a view that swallows it). `tap` activates
    /// through accessibility, which reaches a target no finger can (#176).
    case touch(String)
    /// Fails unless the target is on screen (within the usual 2 s).
    case expect(String)
    /// Scrolls the target's scroll view so the target sits near its top.
    case scroll(String)
    /// Target nil: the focused text field, or the only one on screen.
    case type(target: String?, text: String)
    case wait(Double)
    case dismiss

    init(_ spec: String) throws {
      if spec == "dismiss" {
        self = .dismiss
        return
      }
      guard let colon = spec.firstIndex(of: ":") else {
        throw Failure(
          description:
            "bad action '\(spec)': use tap:<target>, touch:<target>, expect:<target>,"
            + " scroll:<target>, type:<target>=<text>, wait:<s>, dismiss")
      }
      let verb = spec[..<colon]
      let rest = String(spec[spec.index(after: colon)...])
      switch verb {
      case "tap": self = .tap(rest)
      case "touch": self = .touch(rest)
      case "expect": self = .expect(rest)
      case "scroll": self = .scroll(rest)
      case "type":
        if let equals = rest.firstIndex(of: "=") {
          let target = String(rest[..<equals])
          self = .type(
            target: target.isEmpty ? nil : target, text: String(rest[rest.index(after: equals)...]))
        } else {
          self = .type(target: nil, text: rest)
        }
      case "wait":
        guard let seconds = Double(rest) else { throw Failure(description: "bad wait '\(spec)'") }
        self = .wait(seconds)
      default:
        throw Failure(
          description:
            "unknown action '\(verb)' in '\(spec)': use tap, touch, expect, scroll, type, wait"
            + " or dismiss")
      }
    }
  }

  static func run(_ specs: [String]) async throws {
    let actions = try specs.map(Action.init)
    for action in actions {
      try await perform(action)
      await ScreenshotReadiness.shared.idle()
    }
  }

  private static func perform(_ action: Action) async throws {
    switch action {
    case .wait(let seconds):
      try? await Task.sleep(for: .seconds(seconds))
    case .dismiss:
      dismissMenus()
      for view in allViews() where view.isFirstResponder { view.resignFirstResponder() }
    case .tap(let target):
      let element = try await find(target)
      if activate(element) || select(element) { return }
      throw Failure(
        description:
          "'\(target)' doesn't respond to a tap (\(type(of: element)) in \(ancestry(element)))")
    case .touch(let target):
      let element = try await find(target)
      try checkReachable(element, target: target)
      if activate(element) || select(element) { return }
      throw Failure(description: "'\(target)' doesn't respond to a tap")
    case .expect(let target):
      _ = try await find(target)
    case .scroll(let target):
      let element = try await find(target)
      let frame = element.accessibilityFrame
      // The front-most vertical scroll view in the target's column (the target itself may be
      // below the screen).
      guard
        let scrollView = allViews().compactMap({ $0 as? UIScrollView }).last(where: {
          let column = screenFrame($0)
          return $0.contentSize.height > $0.bounds.height
            && (column.minX...column.maxX).contains(frame.midX)
        })
      else { throw Failure(description: "'\(target)' isn't in a scroll view") }
      let top = scrollView.convert(frame.origin, from: nil).y - scrollView.adjustedContentInset.top
      let maxY =
        scrollView.contentSize.height - scrollView.bounds.height
        + scrollView.adjustedContentInset.bottom
      let y = min(max(top - 16, -scrollView.adjustedContentInset.top), maxY)
      scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x, y: y), animated: false)
    case .type(let target, let text):
      let field = try await textInput(target)
      if !field.isFirstResponder { field.becomeFirstResponder() }
      (field as? UIKeyInput)?.insertText(text)
    }
  }

  /// Throws unless a touch at the element's centre would reach it: the window's hit test must
  /// land on the view that holds the element, or inside it.
  private static func checkReachable(_ element: NSObject, target: String) throws {
    let frame = element.accessibilityFrame
    let center = CGPoint(x: frame.midX, y: frame.midY)
    guard let view = containerView(element), let window = view.window else {
      throw Failure(description: "'\(target)' isn't in a window")
    }
    let hit = window.hitTest(window.convert(center, from: nil), with: nil)
    guard let hit, hit === view || hit.isDescendant(of: view) else {
      throw Failure(
        description:
          "a touch on '\(target)' at \(center) lands on \(hit.map { ancestry($0) } ?? "nothing"),"
          + " not on it (\(ancestry(view)))")
    }
  }

  /// The view that holds an accessibility element: the element itself, or its nearest view
  /// container.
  private static func containerView(_ element: NSObject) -> UIView? {
    var current: NSObject? = element
    let getter = NSSelectorFromString("accessibilityContainer")
    for _ in 0..<32 {
      guard let object = current else { return nil }
      if let view = object as? UIView { return view }
      guard object.responds(to: getter) else { return nil }
      current = object.perform(getter)?.takeUnretainedValue() as? NSObject
    }
    return nil
  }

  /// Accessibility activation on the element, else on the nearest ancestor view that accepts it
  /// (a menu row's label isn't activatable, its cell is).
  private static func activate(_ element: NSObject) -> Bool {
    if element.accessibilityActivate() { return true }
    var view =
      ((element as? UIView)
      ?? ((element as? UIAccessibilityElement)?.accessibilityContainer as? UIView))?.superview
    while let current = view {
      if current.accessibilityActivate() { return true }
      view = current.superview
    }
    return false
  }

  /// Fallback when accessibility activation does nothing: the nearest control fires its action;
  /// a list or menu row (UIKit context menus are collection views) is selected via its delegate.
  private static func select(_ element: NSObject) -> Bool {
    var view =
      (element as? UIView)
      ?? ((element as? UIAccessibilityElement)?.accessibilityContainer as? UIView)
    while let current = view {
      if let control = current as? UIControl {
        control.sendActions(for: .touchUpInside)
        return true
      }
      if let cell = current as? UICollectionViewCell,
        let list = sequence(first: cell.superview, next: { $0?.superview }).lazy
          .compactMap({ $0 as? UICollectionView }).first,
        let indexPath = list.indexPath(for: cell)
      {
        // A UIKit menu (SwiftUI Menu, context menus) row: perform its action directly, then close
        // the menu as UIKit would, unless the action keeps it open.
        if let leaf = item(in: list, at: indexPath) as? UIMenuLeaf {
          leaf.performWithSender(nil, target: nil)
          if !((leaf as? UIAction)?.attributes.contains(.keepsMenuPresented) ?? false) {
            dismissMenus()
          }
          return true
        }
        guard let delegate = list.delegate else { return false }
        list.selectItem(at: indexPath, animated: false, scrollPosition: [])
        delegate.collectionView?(list, didSelectItemAt: indexPath)
        return true
      }
      if let cell = current as? UITableViewCell,
        let table = sequence(first: cell.superview, next: { $0?.superview }).lazy
          .compactMap({ $0 as? UITableView }).first,
        let indexPath = table.indexPath(for: cell)
      {
        table.selectRow(at: indexPath, animated: false, scrollPosition: .none)
        table.delegate?.tableView?(table, didSelectRowAt: indexPath)
        return true
      }
      view = current.superview
    }
    return false
  }

  /// The diffable data source's item for a row (UIKit's menu lists hold their UIMenuElements).
  private static func item(in list: UICollectionView, at indexPath: IndexPath) -> AnyObject? {
    let selector = NSSelectorFromString("itemIdentifierForIndexPath:")
    guard let source = list.dataSource as AnyObject?, source.responds(to: selector) else {
      return nil
    }
    return source.perform(selector, with: indexPath)?.takeUnretainedValue()
  }

  private static func dismissMenus() {
    for view in allViews() {
      for case let interaction as UIContextMenuInteraction in view.interactions {
        interaction.dismissMenu()
      }
    }
  }

  // MARK: Finding elements

  /// Polls for up to 2 s: the target may appear after the previous step.
  private static func find(_ target: String) async throws -> NSObject {
    for _ in 0..<40 {
      let elements = allElements()
      if let match = elements.first(where: { identifier($0) == target })
        ?? elements.first(where: { $0.accessibilityLabel == target })
      {
        return match
      }
      try? await Task.sleep(for: .milliseconds(50))
    }
    throw Failure(description: "no element '\(target)' on screen. \(inventory())")
  }

  private static func textInput(_ target: String?) async throws -> UIView {
    let inputs = allViews().filter { $0 is UITextField || $0 is UITextView }
    guard let target else {
      if let focused = inputs.first(where: \.isFirstResponder) { return focused }
      if inputs.count == 1 { return inputs[0] }
      throw Failure(
        description:
          "\(inputs.count) text fields on screen; name one: type:<target>=<text>. \(inventory())")
    }
    if let direct = inputs.first(where: { $0.accessibilityIdentifier == target }) { return direct }
    // SwiftUI puts identifiers/labels on its accessibility element, not the UITextField: match
    // the field under the element's frame.
    let element = try await find(target)
    let center = CGPoint(x: element.accessibilityFrame.midX, y: element.accessibilityFrame.midY)
    if let field = inputs.first(where: { screenFrame($0).insetBy(dx: -8, dy: -8).contains(center) })
    {
      return field
    }
    if inputs.count == 1 { return inputs[0] }
    throw Failure(description: "'\(target)' isn't a text field")
  }

  private static var windows: [UIWindow] {
    UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
      .filter { !$0.isHidden }
  }

  private static func allViews() -> [UIView] {
    var result: [UIView] = []
    func visit(_ view: UIView) {
      guard !view.isHidden, view.alpha > 0 else { return }
      result.append(view)
      view.subviews.forEach(visit)
    }
    windows.forEach(visit)
    return result
  }

  /// Every accessibility element on screen, front-most windows last, depth-first.
  private static func allElements() -> [NSObject] {
    var result: [NSObject] = []
    var seen = Set<ObjectIdentifier>()
    func visit(_ object: NSObject, depth: Int) {
      guard depth < 64, seen.insert(ObjectIdentifier(object)).inserted else { return }
      if let view = object as? UIView, view.isHidden || view.alpha == 0 { return }
      if object.isAccessibilityElement || identifier(object) != nil { result.append(object) }
      for child in children(of: object) { visit(child, depth: depth + 1) }
    }
    windows.forEach { visit($0, depth: 0) }
    return result
  }

  private static func children(of object: NSObject) -> [NSObject] {
    var children: [NSObject] = []
    if let elements = object.accessibilityElements as? [NSObject] {
      children += elements
    } else {
      let count = object.accessibilityElementCount()
      if count != NSNotFound, count > 0 {
        children += (0..<count).compactMap { object.accessibilityElement(at: $0) as? NSObject }
      }
    }
    if let view = object as? UIView { children += view.subviews }
    return children
  }

  static func identifier(_ object: NSObject) -> String? {
    let id: String?
    if let element = object as? UIAccessibilityIdentification {
      id = element.accessibilityIdentifier
    } else {
      // SwiftUI accessibility nodes can expose the getter without conforming to the protocol.
      let getter = NSSelectorFromString("accessibilityIdentifier")
      id =
        object.responds(to: getter)
        ? object.perform(getter)?.takeUnretainedValue() as? String : nil
    }
    return id?.isEmpty == false ? id : nil
  }

  private static func ancestry(_ object: NSObject) -> String {
    var names: [String] = []
    var view =
      (object as? UIView)
      ?? ((object as? UIAccessibilityElement)?.accessibilityContainer as? UIView)
    while let v = view, names.count < 12 {
      names.append(String(describing: type(of: v))); view = v.superview
    }
    return names.joined(separator: " < ")
  }

  private static func screenFrame(_ view: UIView) -> CGRect {
    view.convert(view.bounds, to: nil)
  }

  /// What a failing target could have been: identifiers and labels currently on screen.
  private static func inventory() -> String {
    let elements = allElements()
    let ids = elements.compactMap(identifier)
    let labels = elements.compactMap(\.accessibilityLabel).filter { !$0.isEmpty }
    func list(_ items: [String]) -> String {
      var seen = Set<String>()
      let unique = items.filter { seen.insert($0).inserted }
      return unique.isEmpty
        ? "(none)" : unique.prefix(60).map { "\"\($0)\"" }.joined(separator: ", ")
    }
    return "Identifiers: \(list(ids)). Labels: \(list(labels))."
  }
}

#endif
