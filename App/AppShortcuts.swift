import AppFeatures
import AppIntents

/// Siri phrases that work with no setup, listed in the Shortcuts app. Every phrase names the app
/// (`.applicationName`); parameter phrases ("…at Steven's", "…a Negroni") are filled from the
/// entities' suggestions, refreshed with `updateAppShortcutParameters()` when they change.
struct BartendersDealShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: WhatCanIMakeIntent(),
      phrases: [
        "What can I make with \(.applicationName)",
        "What can I make in \(.applicationName)",
        "What drinks can I make with \(.applicationName)",
        "What can I make at \(\.$bar) with \(.applicationName)",
        "What can I make at \(\.$bar) in \(.applicationName)",
      ],
      shortTitle: "What Can I Make?", systemImageName: "wineglass")
    AppShortcut(
      intent: HowDoIMakeIntent(),
      phrases: [
        "How do I make a \(\.$recipe) in \(.applicationName)",
        "How do I make a \(\.$recipe) with \(.applicationName)",
        "How do I make \(\.$recipe) in \(.applicationName)",
        "\(.applicationName) recipe for \(\.$recipe)",
        "How do I make a cocktail in \(.applicationName)",
      ],
      shortTitle: "How Do I Make…", systemImageName: "list.bullet.rectangle")
    AppShortcut(
      intent: StartMakingIntent(),
      phrases: [
        "Start making a \(\.$recipe) in \(.applicationName)",
        "Start making \(\.$recipe) in \(.applicationName)",
        "Make a \(\.$recipe) with \(.applicationName)",
        "Start making a cocktail in \(.applicationName)",
      ],
      shortTitle: "Start Making…", systemImageName: "play.circle")
    AppShortcut(
      intent: AddRecipeByVoiceIntent(),
      phrases: [
        "Add a cocktail to \(.applicationName)",
        "Add a recipe to \(.applicationName)",
        "New cocktail in \(.applicationName)",
      ],
      shortTitle: "Add a Cocktail", systemImageName: "plus.circle")
    AppShortcut(
      intent: AddToBarIntent(),
      phrases: [
        "Add \(\.$ingredient) to my bar in \(.applicationName)",
        "Add \(\.$ingredient) to \(.applicationName)",
        "I bought \(\.$ingredient) in \(.applicationName)",
        "Add an ingredient to my bar in \(.applicationName)",
      ],
      shortTitle: "Add to My Bar", systemImageName: "plus.square.on.square")
    AppShortcut(
      intent: RemoveFromBarIntent(),
      phrases: [
        "I'm out of \(\.$ingredient) in \(.applicationName)",
        "I ran out of \(\.$ingredient) in \(.applicationName)",
        "Remove \(\.$ingredient) from my bar in \(.applicationName)",
        "I'm out of something in \(.applicationName)",
      ],
      shortTitle: "Out of Something", systemImageName: "minus.square")
  }
}
