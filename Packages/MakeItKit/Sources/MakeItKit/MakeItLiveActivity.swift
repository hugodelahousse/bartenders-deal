import ActivityKit
import SwiftUI
import WidgetKit

/// The "Make it" Live Activity widget. The extension's bundle just lists it.
public struct MakeItLiveActivity: Widget {
  public init() {}

  public var body: some WidgetConfiguration {
    ActivityConfiguration(for: MakeItActivityAttributes.self) { context in
      MakeItLockScreenView(.init(context.attributes, context.state))
        .activityBackgroundTint(MakeItStyle.background.opacity(0.92))
        .activitySystemActionForegroundColor(MakeItStyle.primary)
    } dynamicIsland: { context in
      let content = MakeItActivityContent(context.attributes, context.state)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) { MakeItIsland.ExpandedLeading(content) }
        DynamicIslandExpandedRegion(.trailing) { MakeItIsland.ExpandedTrailing(content) }
        DynamicIslandExpandedRegion(.bottom) { MakeItIsland.ExpandedBottom(content) }
      } compactLeading: {
        MakeItIsland.CompactLeading(content)
      } compactTrailing: {
        MakeItIsland.CompactTrailing(content)
      } minimal: {
        MakeItIsland.Minimal(content)
      }
      .keylineTint(MakeItStyle.accent)
    }
  }
}
