import Testing

@testable import RecipeKit

/// Steps written in French (#247) drive the drawings and Make it like English ones.
struct PreparationFrenchTests {
  @Test(arguments: [
    "Frapper tous les ingrédients avec de la glace.", "Secouez énergiquement au shaker.",
    "Shaker avec des glaçons.", "Agiter vigoureusement 10 secondes.",
  ])
  func shakes(_ step: String) {
    let instruction = PreparationInstruction(step)
    #expect(instruction.shake, "\(step)")
    #expect(!instruction.stir, "\(step)")
  }

  @Test(arguments: [
    "Remuer au verre à mélange.", "Mélanger délicatement à la cuillère de bar.",
    "Remuez avec de la glace jusqu'à ce que le verre soit bien froid.",
  ])
  func stirs(_ step: String) {
    let instruction = PreparationInstruction(step)
    #expect(instruction.stir, "\(step)")
    #expect(!instruction.shake, "\(step)")
  }

  @Test func mixingGlassIsAVessel() {
    let step = PreparationInstruction("Verser le gin et le vermouth dans un verre à mélange.")
    #expect(step.mixingGlass)
    #expect(!step.serve)
  }

  @Test(arguments: [
    "Filtrer dans un verre refroidi.", "Double filtrer dans une coupe.",
    "Passer au chinois dans un verre rempli de glace.", "Verser le mélange dans un tumbler.",
  ])
  func strainsIntoTheGlass(_ step: String) {
    #expect(PreparationInstruction(step).serve, "\(step)")
  }

  @Test func muddles() {
    #expect(PreparationInstruction("Piler la menthe avec le sucre.").muddle)
    #expect(PreparationInstruction("Écraser délicatement les feuilles de menthe.").muddle)
    // "Pilée" is the ice, not the action.
    let crushed = PreparationInstruction("Remplir le verre de glace pilée.")
    #expect(crushed.crushed && crushed.ice && !crushed.muddle)
  }

  @Test func garnishes() {
    #expect(PreparationInstruction("Décorer d'un zeste d'orange.").garnish)
    #expect(PreparationInstruction("Garnir d'un brin de menthe.").garnish)
    #expect(PreparationInstruction("Ajouter un twist de citron.").garnish)
  }

  @Test func ice() {
    #expect(PreparationInstruction("Ajouter des glaçons.").ice)
    #expect(PreparationInstruction("Servir sur glace.").ice)
    let more = PreparationInstruction("Ajouter encore de la glace pilée.")
    #expect(more.topUp)
  }

  @Test func negationIsScoped() {
    let stir = PreparationInstruction("Ne pas frapper : remuer.")
    #expect(stir.stir && !stir.shake)
    let around = PreparationInstruction("Ne secouez pas, remuez.")
    #expect(around.stir && !around.shake)
    let dry = PreparationInstruction("Frapper sans glace.")
    #expect(dry.shake && !dry.ice)
  }

  @Test func rimAndRinse() {
    #expect(PreparationInstruction("Givrer le bord du verre avec du sel.").rim)
    #expect(PreparationInstruction("Givrer la moitié du bord avec du sucre.").halfRim)
    #expect(
      PreparationInstruction("Réchauffer le verre à l'eau chaude, puis jeter l'eau.").warmRinse)
  }

  @Test func sidesStrawsAndCollective() {
    #expect(PreparationInstruction("Servir l'eau gazeuse à côté.").onSide)
    #expect(PreparationInstruction("Ajouter deux pailles.").straws)
    #expect(PreparationInstruction("Ajouter tous les ingrédients dans le shaker.").collective)
    #expect(PreparationInstruction("Ajouter le reste des ingrédients.").collective)
  }

  @Test func topsAndBuilds() {
    // Compléter is the top, not a garnish or a shake.
    let top = PreparationInstruction("Compléter d'eau gazeuse.")
    #expect(!top.shake && !top.garnish && !top.ice)
    #expect(PreparationInstruction("Mixer avec de la glace pilée.").blend)
  }

  @Test func englishIsUnchanged() {
    #expect(PreparationInstruction("Add the mixer.").blend == false)
    #expect(PreparationInstruction("Pour into the shaker.").transferToTin == false)
    #expect(PreparationInstruction("Strain into the shaker.").transferToTin)
    #expect(!PreparationInstruction("Garnish with a glacé cherry.").ice)
    #expect(PreparationInstruction("Shake hard with ice.").shake)
  }
}
