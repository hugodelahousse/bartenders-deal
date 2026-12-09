import SwiftUI

/// Placeholder screens that exercise the tooling. Feature issues replace them.
struct HomeView: View {
  let items: [DemoData.Item]

  var body: some View {
    NavigationStack {
      List(items) { item in
        NavigationLink(value: item) {
          ItemRow(item: item)
        }
      }
      .navigationTitle("Bartenders Deal")
      .navigationDestination(for: DemoData.Item.self) { DemoDetailView(item: $0) }
    }
  }
}

struct ItemRow: View {
  let item: DemoData.Item

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: item.symbol)
        .font(.title3)
        .frame(width: 32)
        .foregroundStyle(.tint)
      VStack(alignment: .leading, spacing: 2) {
        Text(item.name).font(.headline)
        Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
      }
    }
    .padding(.vertical, 4)
  }
}

struct DemoDetailView: View {
  let item: DemoData.Item

  var body: some View {
    VStack(spacing: 16) {
      Image(systemName: item.symbol)
        .font(.system(size: 72))
        .foregroundStyle(.tint)
      Text(item.name).font(.largeTitle.bold())
      Text(item.detail).foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .navigationTitle(item.name)
    .navigationBarTitleDisplayMode(.inline)
  }
}
