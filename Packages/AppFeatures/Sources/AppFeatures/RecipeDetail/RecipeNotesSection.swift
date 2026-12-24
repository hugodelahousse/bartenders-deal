import RecipeKit
import SwiftUI

/// Notes on a recipe ("a bit more lime"): newest first, each with its date. "Add note" opens an
/// inline field with the keyboard up; tap a note to edit it, its menu deletes it.
struct RecipeNotesSection: View {
  let recipeID: RecipeID
  let library: RecipeLibrary

  /// What the field is editing: a new note, or an existing one by ID.
  enum Draft: Hashable {
    case new
    case existing(UUID)
  }

  @State private var draft: Draft?
  @State private var text = ""
  @FocusState private var isFocused: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize

  init(recipeID: RecipeID, library: RecipeLibrary, startEditing draft: Draft? = nil) {
    self.recipeID = recipeID
    self.library = library
    _draft = State(initialValue: draft)
  }

  var body: some View {
    let notes = library.notes(for: recipeID)
    VStack(alignment: .leading, spacing: 0) {
      // At the accessibility sizes the buttons go under the title, where they fit on one line.
      let line =
        typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.s))
        : AnyLayout(HStackLayout(alignment: .lastTextBaseline))
      line {
        SectionHeader(
          String(localized: "Notes", comment: "Recipe page section: the user's notes"),
          eyebrow: notes.isEmpty ? nil : String(localized: "\(notes.count) notes"))
        if !typeSize.isAccessibilitySize { Spacer(minLength: Theme.Space.m) }
        if draft != nil {
          // Above the field, so the keyboard never covers them.
          HStack(spacing: Theme.Space.l) {
            Button("Cancel") { end() }
              .buttonStyle(.textAction)
            Button(draft == .new ? "Add" : "Save") { commit() }
              .buttonStyle(.textAction)
              .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
              .accessibilityIdentifier("detail.save-note")
          }
        } else {
          Button {
            begin(.new, text: "")
          } label: {
            Label("Add note", systemImage: "plus")
          }
          .buttonStyle(.textAction)
          .accessibilityIdentifier("detail.add-note")
        }
      }
      .padding(.bottom, Theme.Space.xs)
      if draft == .new { editor }
      ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
        if draft == .existing(note.id) {
          editor
        } else {
          row(note, showsDivider: index < notes.count - 1)
        }
      }
      if notes.isEmpty && draft == nil {
        Text("Keep tweaks here: a bit more lime, a different vermouth, who liked it.")
          .textStyle(.body)
          .foregroundStyle(.textSecondary)
          .padding(.vertical, Theme.Space.s)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.section)
    .onAppear { if draft != nil { isFocused = true } }
  }

  private func row(_ note: RecipeNote, showsDivider: Bool) -> some View {
    HStack(alignment: .top, spacing: Theme.Space.m) {
      Button {
        begin(.existing(note.id), text: note.text)
      } label: {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
          Text(note.text)
            .textStyle(.body)
            .foregroundStyle(.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
          Text(Self.dateText(note))
            .textStyle(.meta)
            .foregroundStyle(.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint("Edits this note")
      Menu {
        Button("Edit", systemImage: "pencil") { begin(.existing(note.id), text: note.text) }
        Button("Delete", systemImage: "trash", role: .destructive) { delete(note) }
      } label: {
        Image(systemName: "ellipsis")
          .foregroundStyle(.textSecondary)
          .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("Note options")
      .padding(.trailing, -Theme.Space.m)
    }
    .padding(.vertical, Theme.Space.m)
    .overlay(alignment: .bottom) {
      if showsDivider { Rectangle().fill(Color.hairline).frame(height: 0.5) }
    }
    .contextMenu {
      Button("Edit", systemImage: "pencil") { begin(.existing(note.id), text: note.text) }
      Button("Delete", systemImage: "trash", role: .destructive) { delete(note) }
    }
  }

  private var editor: some View {
    TextField("A bit more lime…", text: $text, axis: .vertical)
      .textStyle(.body)
      .foregroundStyle(.textPrimary)
      .lineLimit(1...8)
      .focused($isFocused)
      .padding(Theme.Space.m)
      .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.dsSurface))
      .accessibilityIdentifier("detail.note-field")
      .padding(.vertical, Theme.Space.s)
  }

  private func begin(_ draft: Draft, text: String) {
    withAnimation(motion) {
      self.text = text
      self.draft = draft
    }
    isFocused = true
  }

  private func commit() {
    do {
      switch draft {
      case .new: try library.addNote(text, to: recipeID)
      case .existing(let id): try library.updateNote(id, text: text)
      case nil: break
      }
    } catch {
      return  // Empty text: Save is disabled, so this doesn't happen from the UI.
    }
    end()
  }

  private func delete(_ note: RecipeNote) {
    withAnimation(motion) { try? library.deleteNote(note.id) }
  }

  private func end() {
    isFocused = false
    withAnimation(motion) {
      draft = nil
      text = ""
    }
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }

  /// "Dec 8, 2026", plus "· edited" once changed. Absolute, so routes render the same any day.
  static func dateText(_ note: RecipeNote) -> String {
    let date = note.createdAt.formatted(.dateTime.month(.abbreviated).day().year())
    return note.isEdited
      ? String(localized: "\(date) · edited", comment: "Note date, once the note was changed")
      : date
  }
}
