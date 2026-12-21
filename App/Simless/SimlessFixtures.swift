#if SIMLESS
import AppFeatures
import SwiftUI

/// Every route in `Routes.all`, so simless renders what `scripts/shot` does.
@MainActor
func simlessFixtures(_ r: SimlessRegistry) {
  for route in Routes.all {
    r.add(route.id) { route.makeView() }
  }
}
#endif
