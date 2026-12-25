# Last Word in French: copy review

Every string the app shows, English next to French, by screen, most-seen first. Generated from `App/Localizable.xcstrings` by `scripts/l10n review`; recipes and ingredients have their own documents.

**How to review:** comment on a row in the pull request, or rewrite its French (*Suggest changes* works) and commit. `scripts/l10n apply` then copies the French column back into the catalog. Leave the first column alone: it ties the row to its string. The *Note* column is free text and is kept.

`%@` stands for a name or a phrase, `%lld` for a number. Keep each one (French may move it). `%1$@`, `%2$@`… are numbered when a line has several. Plurals have a row per form: `.one` (0 or 1 in French) and `.other`.

695 of 695 strings translated.

## Recipes: what can I make tonight

*Journey 1, the first screen.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `9fb109` | Recipes | Recettes | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L95), [HomeView](../../Packages/AppFeatures/Sources/AppFeatures/HomeView.swift#L94) +3<br>*Shared Favorites page: list of drinks* |  |
| `a36ef8` | Light | Léger | [BrowseQuery](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseQuery.swift#L269), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L183)<br>*Strength filter value: low-alcohol drinks* |  |
| `cf8468` | Strong | Fort | [BrowseQuery](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseQuery.swift#L271), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L184)<br>*Strength filter value: boozy drinks* |  |
| `f53c48` | New recipe | Nouvelle recette | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L515), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L131) +1 |  |
| `6b90b6` | Favorite | Favori | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L548), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L605) +2<br>*VoiceOver value of a favorite drink* |  |
| `07b3e4` | Favorites | Favoris | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L583), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L179)<br>*Mood chip on Recipes: favorite drinks* |  |
| `322444` | Any | Tous | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L772), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L177)<br>*VoiceOver value of a filter chip with no selection* |  |
| `e8e9bc` | Added %@ to %@ | Ajouté à %2$@: %1$@ | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L331), [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L233) +4<br>*Undo toast: an ingredient, then a bar* |  |
| `bf3cca` | Not in your bar | Pas dans votre bar | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L346), [Content](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/Content.swift#L55) +1<br>*Ingredient page toggle: not owned* |  |
| `1543ed` | Removed %@ from your list | Retiré de votre liste: %@ | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L384), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L433) +4<br>*Undo toast* |  |
| `75534f` | Added %@ to your list | Ajouté à votre liste: %@ | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L385), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L434) +3<br>*Undo toast* |  |
| `a8910f` | Can make with a substitute | Faisable avec un substitut | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L491), [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L121)<br>*Search result: the current bar makes it with a stand-in* |  |
| `dc484b` | One ingredient away | À un ingrédient près | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L495), [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L243) +2<br>*Under a drink card* |  |
| `50517f` | Sour | Acidulé | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L237), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L181) +1<br>*Flavour profile, as a filter chip* |  |
| `0a7590` | Bitter | Amer | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L239), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L180) +1<br>*Flavour profile, as a filter chip* |  |
| `df6572` | Fruity | Fruité | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L241), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L182) +1<br>*Flavour profile, as a filter chip* |  |
| `f43495` | Can make it at %@ | Faisable: %@ | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L286), [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L292) +1<br>*Recipe page status; the bar's name* |  |
| `2ebb77` | From your %@ | Avec votre %@ | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L39)<br>*Caption under a recipe ingredient made from owned ones; a list* |  |
| `c5c644` | Your %@ works | Votre %@ convient | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L44)<br>*Caption under a recipe ingredient: an owned kind of it does the job* |  |
| `c2dc9b` | in a pinch | à défaut | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L50)<br>*Caption fragment after a last-resort substitute's name, between · separators* |  |
| `85d9b0` | Use %@ instead | Utilisez plutôt %@ | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L57)<br>*VoiceOver: a substitute to use* |  |
| `322b68` | In a pinch, use %@ | À défaut, utilisez %@ | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L59)<br>*VoiceOver: a last-resort substitute to use* |  |
| `905fc0` | %@ for %@ | %@ au lieu de %@ | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L87)<br>*A substitution: the ingredient you pour, then the one it replaces* |  |
| `daafcf` | %@ instead of %@ | %@ au lieu de %@ | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L107)<br>*VoiceOver: the ingredient you pour, then the one it replaces* |  |
| `a77e11` | Can make | Faisable | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L118), [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L265)<br>*Search result: the current bar makes it* |  |
| `2880b0` | Missing: %@ | Manque: %@ | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L126), [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L153) +1<br>*Search result, recipe status: what the bar lacks, comma-separated* |  |
| `5fbb64.one` | Missing %lld ingredient | Il manque %lld ingrédient | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L128)<br>*Search result* |  |
| `5fbb64.other` | Missing %lld ingredients | Il manque %lld ingrédients | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L128) |  |
| `e9d551` | Can make it with %@ | Faisable avec %@ | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L145), [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L148)<br>*Recipe page status; the substitutions it uses* |  |
| `c2d49b` | Perfect swap | Équivalent | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L163)<br>*How good a substitute is: equivalent* |  |
| `12197a` | Close match | Très proche | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L164)<br>*How good a substitute is: close* |  |
| `bb3869` | Works | Convient | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L165)<br>*How good a substitute is: workable* |  |
| `7502c5` | In a pinch | À défaut | [CoverageText](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/CoverageText.swift#L167)<br>*How good a substitute is: last resort* |  |
| `7ef6f2` | Quick | Rapide | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L186)<br>*Mood chip on Recipes: drinks made in two minutes* |  |
| `e2797b` | No favorites yet. Swipe right on a drink, or tap ♥ on its page. | Pas encore de favoris. Balayez un cocktail vers la droite, ou appuyez sur ♥ sur sa page. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L277) |  |
| `440c16` | Add what you own in Ingredients to see which you can make. | Ajoutez ce que vous avez dans Ingrédients pour voir ce que vous pouvez faire. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L280) |  |
| `454201` | None of your favorites on hand. Here's what they need. | Aucun de vos favoris n'est faisable. Voici ce qu'il leur manque. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L282) |  |
| `51c6c1` | Nothing yet. Add what you own in Ingredients. | Rien pour l'instant. Ajoutez ce que vous avez dans Ingrédients. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L284) |  |
| `7cacbf` | Nothing any on hand. | Rien de faisable pour l'instant. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L288)<br>*Recipes, Can make: nothing in the bar* |  |
| `5a4eab` | Nothing bitter on hand. | Aucun cocktail amer faisable. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L290)<br>*Recipes, Can make, Bitter mood: empty* |  |
| `44bc88` | Nothing sour on hand. | Aucun cocktail acidulé faisable. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L292)<br>*Recipes, Can make, Sour mood: empty* |  |
| `d72aaf` | Nothing fruity on hand. | Aucun cocktail fruité faisable. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L294)<br>*Recipes, Can make, Fruity mood: empty* |  |
| `770b4a` | Nothing light on hand. | Aucun cocktail léger faisable. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L296)<br>*Recipes, Can make, Light mood: empty* |  |
| `1f3e51` | Nothing strong on hand. | Aucun cocktail fort faisable. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L298)<br>*Recipes, Can make, Strong mood: empty* |  |
| `57419a` | Nothing quick on hand. | Aucun cocktail rapide faisable. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L300)<br>*Recipes, Can make, Quick mood: empty* |  |
| `5b7276` | Missing more | Il en manque plusieurs | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L314)<br>*Recipes section under Favorites: two or more bottles away* |  |
| `fc670e` | With substitutes | Avec des substituts | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L333), [SiriSnippets](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriSnippets.swift#L24)<br>*Recipes section: drinks the bar makes with stand-ins* |  |
| `babc9f.one` | %@: makes %lld more drink, %@ | %@: %lld cocktail de plus, %@ | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L414)<br>*VoiceOver: an ingredient, how many drinks it unlocks, their names* |  |
| `babc9f.other` | %@: makes %lld more drinks, %@ | %@: %lld cocktails de plus, %@ | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L414) |  |
| `6a6fd1` | Hides the drinks | Masque les cocktails | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L419)<br>*VoiceOver hint on a One away row* |  |
| `31d755` | Shows the drinks | Affiche les cocktails | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L420)<br>*VoiceOver hint on a One away row* |  |
| `40d89a` | Remove %@ from the shopping list | Retirer %@ de la liste de courses | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L426) |  |
| `cd00eb` | Add %@ to the shopping list | Ajouter %@ à la liste de courses | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L427), [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L351) |  |
| `be3c3b` | Pick a set to start with. Fine-tune it in Ingredients any time. | Choisissez une sélection pour commencer. Vous l'ajusterez à tout moment dans Ingrédients. | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L454) |  |
| `f05192` | Pick bottles one by one | Choisir les bouteilles une à une | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L461) |  |
| `196ccc` | Start your bar | Montez votre bar | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L469)<br>*Recipes section for an empty bar* |  |
| `55ee4f.one` | %lld bottle · %@ | %lld bouteille · %@ | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L512)<br>*Starter kit row: how many bottles, then the drinks it makes* |  |
| `55ee4f.other` | %lld bottles · %@ | %lld bouteilles · %@ | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L512) |  |
| `829535.one` | %@: makes %lld drink, %@ | %@: %lld cocktail possible, %@ | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L536)<br>*VoiceOver: a starter kit, how many drinks it makes, their names* |  |
| `829535.other` | %@: makes %lld drinks, %@ | %@: %lld cocktails possibles, %@ | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L536) |  |
| `122ed3` | Adds %@ to your bar | Ajoute %@ à votre bar | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L541)<br>*VoiceOver: the bottles in a starter kit, comma-separated* |  |
| `c259ea` | Makes %@ | De quoi faire %@ | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L554)<br>*The drinks a starter kit makes: one or two names* |  |
| `98319b.one` | Makes %@, %@ and %lld more | De quoi faire %@, %@ et %lld autre | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L558)<br>*The drinks a starter kit makes: two names, then how many others* |  |
| `98319b.other` | Makes %@, %@ and %lld more | De quoi faire %@, %@ et %lld autres | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L558) |  |
| `ae1b2d` | Popular drinks | Cocktails populaires | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L576)<br>*Recipes section: well-known drinks* |  |
| `de9bba` | Unfavorite | Retirer des favoris | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L604)<br>*Swipe action: remove from favorites* |  |
| `387b38` | Needs: %@ | Il faut: %@ | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L620)<br>*Under a drink: the ingredients it takes, comma-separated* |  |
| `b61908` | %lld min | %lld min | [RecipesView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/RecipesView.swift#L646)<br>*Minutes it takes to make a drink* |  |

## Everywhere: tabs, amounts, methods, glasses

*Shared words, seen on most screens.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `e9b450` | Done | Terminé | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L121), [ArtStylePicker](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/ArtStylePicker.swift#L49) +7<br>*Live Activity: the drink is made* |  |
| `596416` | Unknown route “%@” | Route inconnue « %@ » | [AppRoot](../../Packages/AppFeatures/Sources/AppFeatures/AppRoot.swift#L21) |  |
| `f9e84e` | Ingredients | Ingrédients | [BookPageView](../../Packages/AppFeatures/Sources/AppFeatures/Book/BookPageView.swift#L40), [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L428) +6<br>*Section of a recipe: what goes in it* |  |
| `d42af7` | Mine | Mes recettes | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L589), [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L595) +1<br>*Recipe source: recipes the user wrote* |  |
| `b942fd.one` | %lld drink | %lld cocktail | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L661), [Controls](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/Controls.swift#L141) +1<br>*Result count on Browse* |  |
| `b942fd.other` | %lld drinks | %lld cocktails | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L661), [Controls](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/Controls.swift#L141) +1 |  |
| `e46d1c` | Syncing with iCloud | Synchronisé avec iCloud | [CloudSync](../../Packages/AppFeatures/Sources/AppFeatures/Data/CloudSync.swift#L29) |  |
| `e3543e` | iCloud off | iCloud désactivé | [CloudSync](../../Packages/AppFeatures/Sources/AppFeatures/Data/CloudSync.swift#L30)<br>*Settings: iCloud sync is turned off* |  |
| `41a5b0` | iCloud unavailable | iCloud indisponible | [CloudSync](../../Packages/AppFeatures/Sources/AppFeatures/Data/CloudSync.swift#L31) |  |
| `87222e` | Saved on this device | Enregistré sur cet appareil | [CloudSync](../../Packages/AppFeatures/Sources/AppFeatures/Data/CloudSync.swift#L39)<br>*Settings: recipes aren't synced* |  |
| `d690d6` | A few %@ %@ | Quelques %@ %@ | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L25)<br>*Ingredient line: unit (plural), then ingredient, e.g. A few drops Saline. In French the ingredient comes with its "de" or "d'"* |  |
| `cf18b4` | A few %@ | Quelques %@ | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L31)<br>*Ingredient line* |  |
| `822688` | A splash of %@ | Un filet %@ | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L35)<br>*Ingredient line. In French the ingredient comes with its "de" or "d'"* |  |
| `4b68ec` | %@, to top up | %@, en top | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L39), [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L207)<br>*Ingredient line: the ingredient fills the glass to the top* |  |
| `5c0e81` | %@, to taste | %@, selon le goût | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L41), [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L211)<br>*Siri: an ingredient added to taste* |  |
| `bf4b14` | %@ (optional) | %@ (facultatif) | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L47)<br>*Ingredient line, marked as optional* |  |
| `e182c7` | bar spoons | cuillères de bar | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L86)<br>*Recipe unit, plural: 2 bar spoons* |  |
| `a493bf` | bar spoon | cuillère de bar | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L87)<br>*Recipe unit, singular: 1 bar spoon* |  |
| `414eea` | teaspoons | cuillères à café | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L90)<br>*Recipe unit, plural: 2 teaspoons* |  |
| `2283cf` | teaspoon | cuillère à café | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L91)<br>*Recipe unit, singular: 1 teaspoon* |  |
| `550e98` | tablespoons | cuillères à soupe | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L94)<br>*Recipe unit, plural: 2 tablespoons* |  |
| `825b63` | tablespoon | cuillère à soupe | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L95)<br>*Recipe unit, singular: 1 tablespoon* |  |
| `13830c` | dashes | traits | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L98)<br>*Recipe unit, plural: 2 dashes* |  |
| `f33199` | dash | trait | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L99)<br>*Recipe unit, singular: 1 dash* |  |
| `daae1d` | drops | gouttes | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L102)<br>*Recipe unit, plural: 2 drops* |  |
| `aa20c3` | drop | goutte | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L103)<br>*Recipe unit, singular: 1 drop* |  |
| `e91789` | pieces | pièces | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L106)<br>*Recipe unit, plural: 2 pieces* |  |
| `b0a94b` | piece | pièce | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L107)<br>*Recipe unit, singular: 1 piece* |  |
| `8ad447` | cubes | morceaux | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L110)<br>*Recipe unit, plural: 2 cubes* |  |
| `55f7d1` | cube | morceau | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L111)<br>*Recipe unit, singular: 1 cube* |  |
| `841117` | leaves | feuilles | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L114)<br>*Recipe unit, plural: 2 leaves* |  |
| `987982` | leaf | feuille | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L115)<br>*Recipe unit, singular: 1 leaf* |  |
| `7d2698` | sprigs | brins | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L118)<br>*Recipe unit, plural: 2 sprigs* |  |
| `5881ce` | sprig | brin | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L119)<br>*Recipe unit, singular: 1 sprig* |  |
| `fd7c91` | slices | rondelles | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L122)<br>*Recipe unit, plural: 2 slices* |  |
| `0a5228` | slice | rondelle | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L123)<br>*Recipe unit, singular: 1 slice* |  |
| `7700c2` | wedges | quartiers | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L126)<br>*Recipe unit, plural: 2 wedges* |  |
| `fdf311` | wedge | quartier | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L127)<br>*Recipe unit, singular: 1 wedge* |  |
| `441c47` | pinches | pincées | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L130)<br>*Recipe unit, plural: 2 pinches* |  |
| `fae641` | pinch | pincée | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L131)<br>*Recipe unit, singular: 1 pinch* |  |
| `571b61` | Gin | Gin | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L138)<br>*Base spirit: filter chip, subtitle* |  |
| `5328e4` | Vodka | Vodka | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L140)<br>*Base spirit: filter chip, subtitle* |  |
| `04e81b` | Rum | Rhum | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L142)<br>*Base spirit: filter chip, subtitle* |  |
| `b2bcef` | Rhum agricole | Rhum agricole | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L144)<br>*Base spirit: filter chip, subtitle* |  |
| `fa40fe` | Cachaça | Cachaça | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L146)<br>*Base spirit: filter chip, subtitle* |  |
| `1e943f` | Tequila | Tequila | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L148)<br>*Base spirit: filter chip, subtitle* |  |
| `c8072a` | Mezcal | Mezcal | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L150)<br>*Base spirit: filter chip, subtitle* |  |
| `087c98` | Whiskey | Whisky | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L152)<br>*Base spirit: filter chip, subtitle* |  |
| `2e00d5` | Scotch | Scotch | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L154)<br>*Base spirit: filter chip, subtitle* |  |
| `730edb` | Brandy | Brandy | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L156)<br>*Base spirit: filter chip, subtitle* |  |
| `023e77` | Pisco | Pisco | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L158)<br>*Base spirit: filter chip, subtitle* |  |
| `016116` | Grappa | Grappa | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L160)<br>*Base spirit: filter chip, subtitle* |  |
| `e021d8` | Aguardiente | Aguardiente | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L162)<br>*Base spirit: filter chip, subtitle* |  |
| `253e73` | Bitter/liqueur | Amer ou liqueur | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L164)<br>*Base spirit: filter chip, subtitle* |  |
| `80ed14` | Wine | Vin | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L166), [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L222)<br>*Base spirit: filter chip, subtitle* |  |
| `130cd7` | Classic | Classique | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L175)<br>*Recipe source: a classic not on the IBA list* |  |
| `1cee99` | Shake | Shaker | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L183)<br>*Technique, as a noun or verb: how the drink is mixed* |  |
| `bfc0e4` | Stir | Verre à mélange | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L185)<br>*Technique, as a noun or verb: how the drink is mixed* |  |
| `bbd80c` | Build | Au verre | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L187)<br>*Technique, as a noun or verb: how the drink is mixed* |  |
| `7a358c` | Blend | Blender | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L189)<br>*Technique, as a noun or verb: how the drink is mixed* |  |
| `3a7ca0` | Swizzle | Swizzle | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L191)<br>*Technique, as a noun or verb: how the drink is mixed* |  |
| `4c2bc2` | Muddle | Pilon | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L193)<br>*Technique, as a noun or verb: how the drink is mixed* |  |
| `9920e0` | Shaken | Shaker | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L201)<br>*Technique, past participle: card eyebrow* |  |
| `bed527` | Stirred | Remué | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L203)<br>*Technique, past participle: card eyebrow* |  |
| `a6ad3f` | Built | Au verre | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L205)<br>*Technique, past participle: card eyebrow* |  |
| `5236f4` | Blended | Au blender | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L207)<br>*Technique, past participle: card eyebrow* |  |
| `c5a37c` | Swizzled | Swizzlé | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L209)<br>*Technique, past participle: card eyebrow* |  |
| `341eb2` | Muddled | Pilé | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L211)<br>*Technique, past participle: card eyebrow* |  |
| `f6ea6d` | Cocktail glass | Verre à cocktail | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L217), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L179)<br>*Glass a drink is served in* |  |
| `c5e27b` | Rocks glass | Verre old fashioned | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L218)<br>*Glass a drink is served in* |  |
| `a7aa62` | Double rocks | Double old fashioned | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L219), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L181)<br>*Glass a drink is served in* |  |
| `0e6016` | Highball | Highball | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L220), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L182)<br>*Glass a drink is served in* |  |
| `f5854d` | Flute | Flûte | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L221), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L183)<br>*Glass a drink is served in* |  |
| `f0f203` | Goblet | Verre à pied | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L223), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L185)<br>*Glass a drink is served in* |  |
| `08a7c2` | Hurricane | Hurricane | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L224), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L186)<br>*Glass a drink is served in* |  |
| `7cade6` | Copo | Copo | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L225), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L187)<br>*Glass a drink is served in* |  |
| `eb51f5` | Tiki | Tiki | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L226), [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L58)<br>*Glass a drink is served in* |  |
| `6fbcc4` | Julep cup | Timbale à julep | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L227), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L189)<br>*Glass a drink is served in* |  |
| `ccc91c` | Copper mug | Mug en cuivre | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L228), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L190)<br>*Glass a drink is served in* |  |
| `3d7a2e` | Irish coffee glass | Verre à irish coffee | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L230), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L192)<br>*Glass a drink is served in* |  |
| `3a5fb7` | Clay cup | Gobelet en terre | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L231), [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L193)<br>*Glass a drink is served in* |  |
| `ea7c9c` | Sweet | Sucré | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L238), [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L137)<br>*Flavour profile, as a filter chip* |  |
| `f56f84` | Herbal | Herbacé | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L240), [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L141)<br>*Flavour profile, as a filter chip* |  |
| `07f57d` | Citrus | Agrumes | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L242)<br>*Flavour profile, as a filter chip* |  |
| `e2c695` | Tropical | Tropical | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L243)<br>*Flavour profile, as a filter chip* |  |
| `799956` | Creamy | Crémeux | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L244)<br>*Flavour profile, as a filter chip* |  |
| `8a59ef` | Spicy | Épicé | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L245)<br>*Flavour profile, as a filter chip* |  |
| `22a702` | Smoky | Fumé | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L246)<br>*Flavour profile, as a filter chip* |  |
| `bb4dd4` | Coffee | Café | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L247)<br>*Flavour profile, as a filter chip* |  |
| `cecd9e` | Floral | Floral | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L248)<br>*Flavour profile, as a filter chip* |  |
| `3f207b` | Spirit-forward | Corsé | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L250)<br>*Flavour profile, as a filter chip* |  |
| `505ddd` | Refreshing | Rafraîchissant | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L251)<br>*Flavour profile, as a filter chip* |  |
| `98e32d` | Sparkling | Pétillant | [RecipeFormatting](../../Packages/AppFeatures/Sources/AppFeatures/Data/RecipeFormatting.swift#L252)<br>*Flavour profile, as a filter chip* |  |
| `05e8d1` | Trademarks | Marques | [TrademarkNotice](../../Packages/AppFeatures/Sources/AppFeatures/Data/TrademarkNotice.swift#L8)<br>*About screen: heading of the trademark notice* |  |
| `5242e8` | Product and brand names are trademarks of their respective owners and are used only to describe ingredients. Last Word is not affiliated with, sponsored or endorsed by any of them, or by the International Bartenders Association, whose published specs the IBA recipes follow. | Les noms de produits et de marques appartiennent à leurs propriétaires respectifs et ne servent qu'à décrire les ingrédients. Last Word n'est ni affilié à l'un d'eux, ni sponsorisé ou approuvé par eux, ni par l'International Bartenders Association, dont les recettes IBA suivent les fiches publiées. | [TrademarkNotice](../../Packages/AppFeatures/Sources/AppFeatures/Data/TrademarkNotice.swift#L13) |  |
| `96bcf2` | Art Style | Style graphique | [ArtStylePicker](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/ArtStylePicker.swift#L11), [ArtStylePicker](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/ArtStylePicker.swift#L27) +1 |  |
| `f2a08d` | Step %lld. %@ | Étape %lld. %@ | [Content](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/Content.swift#L164), [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L710) |  |
| `e7c9aa` | Fewer | Moins | [Controls](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/Controls.swift#L152)<br>*Servings stepper: one drink less* |  |
| `4bab2d` | More | Plus | [Controls](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/Controls.swift#L161), [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L80)<br>*Servings stepper: one drink more* |  |
| `772a72` | Servings | Verres | [Controls](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/Controls.swift#L169), [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L319) |  |
| `feec40` | Search drinks, spirits, moods | Cocktails, alcools, envies | [Controls](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/Controls.swift#L251) |  |
| `67300d` | Clear search | Effacer la recherche | [Controls](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Components/Controls.swift#L277) |  |
| `225c37` | Engraved | Gravure | [Appearance](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Tokens/Appearance.swift#L20)<br>*Art style: fine engraved linework* |  |
| `c2e310` | Riso | Riso | [Appearance](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Tokens/Appearance.swift#L21)<br>*Art style: risograph print look* |  |
| `aea497` | Garnish | Décoration | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L435), [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L392) +3<br>*Recipe page section: the garnishes* |  |
| `bce064` | Search | Rechercher | [HomeView](../../Packages/AppFeatures/Sources/AppFeatures/HomeView.swift#L106)<br>*Title of the Search tab* |  |
| `092652` | Top up with %@ (about %@) | Top %@ (environ %@) | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L55)<br>*Ingredient line: fill the glass with the mixer; the amount is a guide, e.g. 6 oz* |  |
| `f73891` | A few | Quelques | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L85)<br>*Ingredient amount column, e.g. A few drops* |  |
| `76ce31` | Splash | Un filet | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L89)<br>*Ingredient amount column: a splash of it* |  |
| `4f540d` | To taste | Selon le goût | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L95)<br>*Ingredient amount column* |  |
| `91d42a` | Top up | Top | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L121)<br>*Ingredient amount column: fill the glass with it* |  |
| `822196` | tsp | c. à c. | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L162)<br>*Unit abbreviation: teaspoon(s)* |  |
| `186fe6` | tbsp | c. à s. | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L163)<br>*Unit abbreviation: tablespoon(s)* |  |
| `554df0` | Rocks | Old fashioned | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L180)<br>*Glass a drink is served in* |  |
| `61f915` | Wine glass | Verre à vin | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L184)<br>*Glass a drink is served in* |  |
| `1c734e` | Tiki mug | Mug tiki | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L188)<br>*Glass a drink is served in* |  |
| `2038bd` | Up | Sans glace | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L199)<br>*Ice: served without ice* |  |
| `dc86ab` | Cubed ice | Glaçons | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L200)<br>*How a drink is iced* |  |
| `56e784` | Crushed ice | Glace pilée | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L201)<br>*How a drink is iced* |  |
| `938bb1` | Cracked ice | Glace concassée | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L202)<br>*How a drink is iced* |  |
| `92d971` | Pebble ice | Glace en pépites | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L203)<br>*How a drink is iced* |  |
| `821d33` | About %@ | Environ %@ | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L210), [SiriSnippets](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriSnippets.swift#L99)<br>*Ingredient note: a guide amount, e.g. About 6 oz* |  |
| `0c6c41` | Optional | Facultatif | [IngredientQuantity](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/IngredientQuantity.swift#L214)<br>*Ingredient note: the ingredient can be left out* |  |

## A recipe's page

*Journey 2.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `883069` | Method | Préparation | [BookPageView](../../Packages/AppFeatures/Sources/AppFeatures/Book/BookPageView.swift#L50), [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L377) +2<br>*Recipe page section: the steps* |  |
| `6da13a` | Source | Source | [BrowseQuery](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseQuery.swift#L218), [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L597)<br>*Link to the page a recipe comes from* |  |
| `77dfd2` | Cancel | Annuler | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L83), [IngredientPicker](../../Packages/AppFeatures/Sources/AppFeatures/Editor/IngredientPicker.swift#L72) +7 |  |
| `efc007` | Save | Enregistrer | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L162), [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L76) +2<br>*Button: save the sharing name* |  |
| `eb322a` | Remix | Variante | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L330), [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L264)<br>*Editor title when remixing a recipe (noun)* |  |
| `e5f0d8` | Remix of %@ | Variante de %@ | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L341), [RemixViews](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RemixViews.swift#L12) +1 |  |
| `127482` | Units | Unités | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L324), [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L696) |  |
| `242d21` | A bit more lime… | Un peu plus de citron vert… | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L515), [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L124) |  |
| `f6fdbe` | Delete | Supprimer | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L117), [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L128) +2 |  |
| `e1b636` | Also called %@ | Aussi appelé %@ | [AliasText](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/AliasText.swift#L7) |  |
| `b0b7a8` | Share recipe | Partager la recette | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L247) |  |
| `530164` | Edit | Modifier | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L269), [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L102) +1 |  |
| `f011c8` | Delete Recipe | Supprimer la recette | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L273), [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L325) |  |
| `eb1926` | Recipe actions | Actions sur la recette | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L280) |  |
| `faaf2c` | Show in %@ | Afficher en %@ | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L298)<br>*Menu: show amounts in oz/ml* |  |
| `3d7bb0` | Delete “%@”? | Supprimer « %@ » ? | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L323) |  |
| `cc78ca` | Its notes are deleted too. This can't be undone. | Ses notes seront supprimées aussi. C'est définitif. | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L330) |  |
| `5618a8` | Add to list | Ajouter à la liste | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L399) |  |
| `edd4f4` | On your list | Sur votre liste | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L399), [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L283) |  |
| `da5fa1` | Make it | Préparer | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L421), [SiriSnippets](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriSnippets.swift#L106) |  |
| `88cf2b` | Like this, but… | Comme celui-ci, mais… | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L448) |  |
| `f9a0b7` | Lighter | Plus léger | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L468)<br>*Like this, but… chip: less alcohol* |  |
| `d3a394` | Stronger | Plus fort | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L469)<br>*Like this, but… chip: more alcohol* |  |
| `6cd444` | Drier | Plus sec | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L470)<br>*Like this, but… chip: less sweet* |  |
| `06d471` | Sweeter | Plus sucré | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L471)<br>*Like this, but… chip* |  |
| `a8055e` | Less bitter | Moins amer | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L472)<br>*Like this, but… chip* |  |
| `e0f9b0` | Less sour | Moins acide | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L473)<br>*Like this, but… chip* |  |
| `2b4814` | More bitter | Plus amer | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L474)<br>*Like this, but… chip* |  |
| `bc79b1.one` | %lld step | %lld étape | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L562)<br>*Over the recipe's method* |  |
| `bc79b1.other` | %lld steps | %lld étapes | [RecipeDetailView](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeDetailView.swift#L562) |  |
| `704400` | Notes | Notes | [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L38)<br>*Recipe page section: the user's notes* |  |
| `cd109d.one` | %lld note | %lld note | [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L39) |  |
| `cd109d.other` | %lld notes | %lld notes | [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L39) |  |
| `61cc55` | Add | Ajouter | [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L46) |  |
| `757092` | Add note | Ajouter une note | [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L55) |  |
| `2e8419` | Keep tweaks here: a bit more lime, a different vermouth, who liked it. | Notez vos ajustements ici: un peu plus de citron vert, un autre vermouth, qui a aimé. | [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L71) |  |
| `dfc2a0` | Edits this note | Modifie cette note | [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L100) |  |
| `5430d0` | Note options | Options de la note | [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L110) |  |
| `a353b1` | %@ · edited | %@ · modifiée | [RecipeNotesSection](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RecipeNotesSection.swift#L176)<br>*Note date, once the note was changed* |  |
| `805893` | Remixes | Variantes | [RemixViews](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RemixViews.swift#L34)<br>*Recipe page section: drinks remixed from this one* |  |
| `1e3155.one` | %lld remix | %lld variante | [RemixViews](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RemixViews.swift#L35) |  |
| `1e3155.other` | %lld remixes | %lld variantes | [RemixViews](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RemixViews.swift#L35) |  |
| `c96c83` | From %@ | De %@ | [RemixViews](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/RemixViews.swift#L75)<br>*Who shared the recipe* |  |
| `7b013a` | %@ (about %@) | %@ (environ %@) | [StepText](../../Packages/AppFeatures/Sources/AppFeatures/RecipeDetail/StepText.swift#L51)<br>*Ingredient in a method step, with a guide amount: soda (about 6 oz)* |  |

## Making it, step by step

*Journey 3, including the Live Activity.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `2c924e` | Note | Note | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L314), [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L528) |  |
| `dc416e` | Step | Étape | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L466), [MakeItIntents](../../Packages/MakeItKit/Sources/MakeItKit/MakeItIntents.swift#L17) +1 |  |
| `fcd761` | Again | À refaire | [MadeDrinks](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MadeDrinks.swift#L13)<br>*Make it, finish: I'd make this drink again* |  |
| `226d7e` | Fine | Bien | [MadeDrinks](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MadeDrinks.swift#L14)<br>*Make it, finish: the drink was all right* |  |
| `a501be` | Not for me | Pas pour moi | [MadeDrinks](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MadeDrinks.swift#L15)<br>*Make it, finish: didn't like it* |  |
| `ed29d1` | Replay step animation | Rejouer l'animation | [MakeItScene](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItScene.swift#L42) |  |
| `7e3520` | Leave | Quitter | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L274)<br>*Make it: close the screen* |  |
| `2c445d` | Before you start | Avant de commencer | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L282)<br>*Make it: checklist before step 1* |  |
| `3feed9` | Step %lld of %lld | Étape %lld sur %lld | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L283), [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L494) +2 |  |
| `c415f1.one` | %lld drink · %@ | %lld cocktail · %@ | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L328)<br>*Make it: servings · ml/oz* |  |
| `c415f1.other` | %lld drinks · %@ | %lld cocktails · %@ | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L328) |  |
| `2c4016` | Servings and units | Verres et unités | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L338) |  |
| `7ca5f1.one` | %lld drink, %@ | %lld cocktail, %@ | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L340)<br>*Servings, then ml/oz* |  |
| `7ca5f1.other` | %lld drinks, %@ | %lld cocktails, %@ | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L340) |  |
| `c4a8cc` | Pour | À verser | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L388)<br>*Make it checklist heading over the ingredients* |  |
| `73b3cc` | Made. Cheers. | C'est prêt. Santé. | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L458) |  |
| `aae35d` | How was it? | Qu'en avez-vous pensé ? | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L462) |  |
| `8e5103` | In your favorites | Dans vos favoris | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L472) |  |
| `da5705` | Previous step | Étape précédente | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L547), [MakeItActivityViews](../../Packages/MakeItKit/Sources/MakeItKit/Views/MakeItActivityViews.swift#L330) |  |
| `f9ee62` | Add a note | Ajouter une note | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L557) |  |
| `952f37` | Start | Commencer | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L583)<br>*Make it: go to step 1* |  |
| `b74bde` | Finish | Terminer | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L585), [MakeItActivityViews](../../Packages/MakeItKit/Sources/MakeItKit/Views/MakeItActivityViews.swift#L308)<br>*Live Activity button: complete the last step* |  |
| `bc9819` | Next | Suivant | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L586), [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L718) +1<br>*Onboarding button: to the next step* |  |
| `e38c79` | %lld s timer | Minuteur %lld s | [MakeItView](../../Packages/AppFeatures/Sources/AppFeatures/MakeIt/MakeItView.swift#L789)<br>*Step timer button, in seconds* |  |
| `1dcda8` | Recipe | Recette | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L146), [MakeItIntents](../../Packages/MakeItKit/Sources/MakeItKit/MakeItIntents.swift#L16) +1 |  |
| `530d5c` | Complete Step | Terminer l'étape | [MakeItIntents](../../Packages/MakeItKit/Sources/MakeItKit/MakeItIntents.swift#L12) |  |
| `38fdd1` | Previous Step | Étape précédente | [MakeItIntents](../../Packages/MakeItKit/Sources/MakeItKit/MakeItIntents.swift#L41) |  |
| `98b96f.one` | Pour %@ %@, %lld time | Verser %@ %@, %lld fois | [MakeItActivityViews](../../Packages/MakeItKit/Sources/MakeItKit/Views/MakeItActivityViews.swift#L129) |  |
| `98b96f.other` | Pour %@ %@, %lld times | Verser %@ %@, %lld fois | [MakeItActivityViews](../../Packages/MakeItKit/Sources/MakeItKit/Views/MakeItActivityViews.swift#L129) |  |
| `e3d08f` | Pour %@ %@ | Verser %@ %@ | [MakeItActivityViews](../../Packages/MakeItKit/Sources/MakeItKit/Views/MakeItActivityViews.swift#L130) |  |
| `d1c975` | Cheers. Your %@ is ready. | Santé. %@, c'est prêt. | [MakeItActivityViews](../../Packages/MakeItKit/Sources/MakeItKit/Views/MakeItActivityViews.swift#L191) |  |
| `f8eb32` | Cheers. | Santé. | [MakeItActivityViews](../../Packages/MakeItKit/Sources/MakeItKit/Views/MakeItActivityViews.swift#L221) |  |
| `7fd90f` | Your %@ is ready. | %@, c'est prêt. | [MakeItActivityViews](../../Packages/MakeItKit/Sources/MakeItKit/Views/MakeItActivityViews.swift#L224) |  |
| `5500ee` | Next step | Étape suivante | [MakeItActivityViews](../../Packages/MakeItKit/Sources/MakeItKit/Views/MakeItActivityViews.swift#L309) |  |

## Search and Explore

*Journeys 2 and 6.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `fe1e1f` | Spirit | Alcool | [BrowseQuery](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseQuery.swift#L217)<br>*Filter chip on Browse: base spirit* |  |
| `a3c686` | Category | Catégorie | [BrowseQuery](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseQuery.swift#L219)<br>*Filter chip on Browse: IBA category* |  |
| `51adc2` | Flavor | Saveur | [BrowseQuery](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseQuery.swift#L220)<br>*Filter chip on Browse: flavor profile* |  |
| `24d3e4` | Strength | Intensité | [BrowseQuery](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseQuery.swift#L222)<br>*Filter chip on Browse: how alcoholic a drink is* |  |
| `d40496` | Medium | Moyen | [BrowseQuery](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseQuery.swift#L270)<br>*Strength filter value: medium alcohol* |  |
| `b8100f` | Library | Bibliothèque | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L344)<br>*Title of the screen of every drink* |  |
| `ced39b` | Search drinks or ingredients | Cocktails ou ingrédients | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L404), [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L563) |  |
| `262fbe` | Like a Negroni, but lighter… | Comme un Negroni, mais plus léger… | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L405)<br>*Search tab's field prompt* |  |
| `ee164e` | All drinks | Tous les cocktails | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L443)<br>*Section on the Search tab* |  |
| `95bc68` | No favorites yet | Pas encore de favoris | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L456) |  |
| `ac39ab` | Tap the heart on a drink you love. Your favorites show here and in Recipes. | Appuyez sur le cœur d'un cocktail que vous aimez. Vos favoris s'affichent ici et dans Recettes. | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L459) |  |
| `8ca43a` | Show all drinks | Afficher tous les cocktails | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L460) |  |
| `ff892b` | Nothing on the menu | Rien à la carte | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L467)<br>*Title when a search finds nothing* |  |
| `d00892` | Clear search and filters | Effacer la recherche et les filtres | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L469) |  |
| `5aa61a` | Favorites %lld | Favoris %lld | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L576)<br>*Filter chip on Browse: favorites only, with how many there are* |  |
| `5ab736` | Shows only recipes you wrote or remixed | Affiche seulement vos recettes et vos variantes | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L597) |  |
| `8045d9` | Reading your search | Analyse de votre recherche | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L616) |  |
| `c64e1d` | Search as keywords | Chercher par mots-clés | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L623) |  |
| `412226` | Clear filters | Effacer les filtres | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L628) |  |
| `09ca55` | Share | Partager | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L647), [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L274)<br>*Button: share with the name just typed* |  |
| `3d19f7` | Share Favorites | Partager les favoris | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L652) |  |
| `285ae9.one` | %lld of %lld drink | %lld sur %lld cocktail | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L663)<br>*Result count on Browse: results of all drinks; the noun agrees with the total* |  |
| `285ae9.other` | %lld of %lld drinks | %lld sur %lld cocktails | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L663) |  |
| `6ca283` | No drinks fit all of that. Remove a filter or search as keywords. | Aucun cocktail ne réunit tout cela. Retirez un filtre ou cherchez par mots-clés. | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L670) |  |
| `7b35a2` | No drinks match “%@”. Try another spelling. | Aucun cocktail ne correspond à « %@ ». Essayez une autre orthographe. | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L674) |  |
| `59da00` | No drinks match “%@” with these filters. Try fewer filters. | Aucun cocktail ne correspond à « %@ » avec ces filtres. Essayez-en moins. | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L676) |  |
| `5e70d8` | No drinks match these filters. Try fewer filters. | Aucun cocktail ne correspond à ces filtres. Essayez-en moins. | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L677) |  |
| `16b674` | My recipe | Ma recette | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L714) |  |
| `f25b96` | Interpreted as | Compris comme | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L729) |  |
| `91fb91` | Removes this filter | Retire ce filtre | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L733) |  |
| `504820` | Any %@ | Peu importe: %@ | [BrowseView](../../Packages/AppFeatures/Sources/AppFeatures/Browse/BrowseView.swift#L752)<br>*Filter menu row that clears the facet, e.g. Any spirit* |  |
| `3576f5` | Not %@ | Pas %@ | [SearchInterpretation](../../Packages/AppFeatures/Sources/AppFeatures/Browse/SearchInterpretation.swift#L56)<br>*Search filter chip: a flavor the drink must not have, e.g. Not sweet* |  |
| `0b98b0` | No %@ | Sans %@ | [SearchInterpretation](../../Packages/AppFeatures/Sources/AppFeatures/Browse/SearchInterpretation.swift#L64)<br>*Search filter chip: an ingredient the drink must not have, e.g. No egg* |  |
| `659685` | Add to shopping list | Ajouter à la liste de courses | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L395), [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L283) |  |
| `6eef66` | None | Pas du tout | [TasteInput](../../Packages/AppFeatures/Sources/AppFeatures/Editor/TasteInput.swift#L122), [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L347)<br>*VoiceOver value of a taste bar: not at all* |  |
| `c73bd5` | A little | Un peu | [TasteInput](../../Packages/AppFeatures/Sources/AppFeatures/Editor/TasteInput.swift#L123), [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L348)<br>*VoiceOver value of a taste bar* |  |
| `4bbd11` | Clearly | Nettement | [TasteInput](../../Packages/AppFeatures/Sources/AppFeatures/Editor/TasteInput.swift#L124), [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L349)<br>*VoiceOver value of a taste bar* |  |
| `82ad69` | A lot | Beaucoup | [TasteInput](../../Packages/AppFeatures/Sources/AppFeatures/Editor/TasteInput.swift#L125), [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L350)<br>*VoiceOver value of a taste bar* |  |
| `c72fd7` | Buy next | À acheter ensuite | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L294), [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L241)<br>*Section on Explore: bottles worth buying next* |  |
| `06d984` | Your taste | Vos goûts | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L334), [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L141)<br>*Section on Explore: the taste profile* |  |
| `b525c5` | Adds it to your favorites | L'ajoute à vos favoris | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L378), [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L206) |  |
| `5dfbd9` | Add to Favorites | Ajouter aux favoris | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L258), [Favorites](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Favorites.swift#L11) |  |
| `9028e4` | Boozy | Corsé | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L140)<br>*Taste axis: how strong in alcohol a drink is* |  |
| `106fff` | lighter | plus léger | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L151)<br>*Taste comparison with another drink: less alcohol* |  |
| `8600a3` | stronger | plus fort | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L153)<br>*Taste comparison with another drink: more alcohol* |  |
| `0c77c4` | drier | plus sec | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L155)<br>*Taste comparison with another drink: less sweet* |  |
| `f3e66b` | sweeter | plus sucré | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L157)<br>*Taste comparison with another drink* |  |
| `5bd6a7` | less sour | moins acide | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L159)<br>*Taste comparison with another drink* |  |
| `4808b4` | more sour | plus acide | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L161)<br>*Taste comparison with another drink* |  |
| `c33dab` | less bitter | moins amer | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L163)<br>*Taste comparison with another drink* |  |
| `68d728` | more bitter | plus amer | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L165)<br>*Taste comparison with another drink* |  |
| `4fa2b4` | less herbal | moins herbacé | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L167)<br>*Taste comparison with another drink* |  |
| `9be462` | more herbal | plus herbacé | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L169)<br>*Taste comparison with another drink* |  |
| `a1645f` | less fruity | moins fruité | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L171)<br>*Taste comparison with another drink* |  |
| `9f97cd` | fruitier | plus fruité | [DrinkTaste](../../Packages/AppFeatures/Sources/AppFeatures/Taste/DrinkTaste.swift#L173)<br>*Taste comparison with another drink* |  |
| `91fea7` | Tap a few drinks you love and we'll learn what you like. | Sélectionnez quelques cocktails que vous aimez, et nous apprendrons vos goûts. | [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L148) |  |
| `c1bab8` | A first guess from your bar. Tap drinks you love to sharpen it. | Une première idée d'après votre bar. Sélectionnez les cocktails que vous aimez pour l'affiner. | [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L149) |  |
| `7deff0` | Tap drinks you already love | Sélectionnez les cocktails que vous aimez déjà | [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L163) |  |
| `386753` | You'd like | Pour vous | [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L215)<br>*Section on Explore: drinks suggested for you* |  |
| `f5a51d` | Unlocks %@ | De quoi faire %@ | [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L300)<br>*Under a bottle to buy: the drinks it lets you make* |  |
| `947409` | Unlocks %@, %@ and %lld more | De quoi faire %@, %@ et %lld de plus | [Explore](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Explore.swift#L304)<br>*Under a bottle to buy: two drinks it lets you make, then how many others* |  |
| `a08319` | Remove from Favorites | Retirer des favoris | [Favorites](../../Packages/AppFeatures/Sources/AppFeatures/Taste/Favorites.swift#L11) |  |

## Ingredients and the shopping list

*Journey 1.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `c82770` | %@ ABV | %@ vol. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L149) |  |
| `1cc48e` | Common Brands | Marques courantes | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L164)<br>*Ingredient page section: usual bottlings* |  |
| `b33d12` | Used In | Utilisé dans | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L183)<br>*Ingredient page section: drinks that use it* |  |
| `146836` | With a substitute | Avec un substitut | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L214)<br>*Under a drink card: made with a stand-in* |  |
| `f03a1c` | You can make it from your %@. | Faisable avec votre %@. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L219)<br>*Ingredient page: it's made from what you own; a list of ingredients* |  |
| `370a64` | Nothing you can make uses it yet. | Aucun cocktail faisable ne l'utilise pour l'instant. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L224) |  |
| `3bf2fe.one` | You can make %lld drink with it. | De quoi faire %lld cocktail. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L225) |  |
| `3bf2fe.other` | You can make %lld drinks with it. | De quoi faire %lld cocktails. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L225) |  |
| `845d14` | At %@ | Dans %@ | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L244)<br>*Ingredient page section: the current bar* |  |
| `cbb366` | Also Used In | Aussi utilisé dans | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L262)<br>*Ingredient page section: other drinks that use it, after the bar's* |  |
| `14f1e1` | Took %@ out of %@ | Retiré de %2$@: %1$@ | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L328), [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L260)<br>*Undo toast: an ingredient, then a bar* |  |
| `12c5e8` | In your bar | Dans votre bar | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L345)<br>*Ingredient page toggle: owned* |  |
| `b62ff5` | Owned | Dans votre bar | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L361), [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L333)<br>*VoiceOver value: the ingredient is in the bar* |  |
| `ffffb6` | Not owned | Pas dans votre bar | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L363), [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L335)<br>*VoiceOver value: the ingredient isn't in the bar* |  |
| `642b1c` | On your shopping list | Sur votre liste de courses | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L394), [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L411) |  |
| `5397e0` | Yes | Oui | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L414)<br>*VoiceOver value: on the shopping list* |  |
| `816c52` | No | Non | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L415)<br>*VoiceOver value: not on the shopping list* |  |
| `14dc85.one` | %lld more drink | %lld cocktail de plus | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L431)<br>*Ingredient page: how many new drinks adding it makes possible* |  |
| `14dc85.other` | %lld more drinks | %lld cocktails de plus | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L431) |  |
| `9c2987` | %@ with substitutes | %@, avec des substituts | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L438)<br>*Ingredient page: the new drinks, all with stand-ins* |  |
| `c82043` | %@ (%lld with substitutes) | %@ (dont %lld avec des substituts) | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L441)<br>*Ingredient page: the new drinks, then how many need stand-ins* |  |
| `3779ae.one` | %lld drink no longer needs a substitute | %lld cocktail n'aura plus besoin de substitut | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L447)<br>*Ingredient page: drinks adding it upgrades* |  |
| `3779ae.other` | %lld drinks no longer need a substitute | %lld cocktails n'auront plus besoin de substitut | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L447) |  |
| `fc5515` | Adding it lets you make %@ and means %@. | En l'ajoutant, vous pourrez faire %1$@, et %2$@. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L454)<br>*Ingredient page: the new drinks, then the upgraded ones* |  |
| `2e2c9b` | Adding it lets you make %@. | En l'ajoutant, vous pourrez faire %@. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L458)<br>*Ingredient page: the new drinks* |  |
| `6daaaf` | Adding it means %@. | En l'ajoutant, %@. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L461)<br>*Ingredient page: the upgraded drinks* |  |
| `bb97d0` | Adding it wouldn't change what you can make. | L'ajouter ne changerait rien à ce que vous pouvez faire. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L464) |  |
| `16f9d2.one` | No new drinks yet, but %lld gets closer. | Pas de nouveau cocktail pour l'instant, mais %lld se rapproche. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L466)<br>*Ingredient page: how many drinks adding it brings closer* |  |
| `16f9d2.other` | No new drinks yet, but %lld get closer. | Pas de nouveau cocktail pour l'instant, mais %lld se rapprochent. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L466) |  |
| `57b320.one` | %lld more gets closer. | %lld autre se rapproche. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L471)<br>*Ingredient page, after what adding it makes: how many others get closer* |  |
| `57b320.other` | %lld more get closer. | %lld autres se rapprochent. | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L471) |  |
| `fa9c35` | No substitute needed | Plus besoin de substitut | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L484)<br>*Under a drink card: no stand-in now* |  |
| `f2058b` | A better substitute | Un meilleur substitut | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L489)<br>*Under a drink card: a closer stand-in now* |  |
| `058fe6.one` | %lld ingredient away | À %lld ingrédient près | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L496)<br>*Under a drink card* |  |
| `058fe6.other` | %lld ingredients away | À %lld ingrédients près | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L496) |  |
| `2079be` | Item unavailable | Ingrédient indisponible | [CatalogItemDetailView](../../Packages/AppFeatures/Sources/AppFeatures/CatalogItemDetailView.swift#L521) |  |
| `2b8cb0` | %@. Undo available. | %@. Annulation possible. | [Edits](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/Edits.swift#L107)<br>*VoiceOver announcement after an undoable edit; what was done* |  |
| `39fc72` | Undo | Annuler | [Edits](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/Edits.swift#L148) |  |
| `ca3893` | Red bitter aperitif | Bitter rouge | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L230)<br>*Generic name of a branded bottle* |  |
| `f9b0d4` | Orange aperitif | Apéritif à l'orange | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L231)<br>*Generic name of a branded bottle* |  |
| `19cb5f` | Artichoke amaro | Amaro à l'artichaut | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L232)<br>*Generic name of a branded bottle* |  |
| `69df48` | Fernet | Fernet | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L233)<br>*Generic name of a branded bottle* |  |
| `fac1d8` | Grappa amaro | Amaro à la grappa | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L234)<br>*Generic name of a branded bottle* |  |
| `5424f6` | Sicilian amaro | Amaro sicilien | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L235)<br>*Generic name of a branded bottle* |  |
| `7d4f59` | Green herbal liqueur | Liqueur de plantes verte | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L237)<br>*Generic name of a branded bottle* |  |
| `176219` | Yellow herbal liqueur | Liqueur de plantes jaune | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L239)<br>*Generic name of a branded bottle* |  |
| `2ba695` | Herbal honey liqueur | Liqueur de plantes au miel | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L241)<br>*Generic name of a branded bottle* |  |
| `a5ebed` | Honey whisky liqueur | Liqueur de whisky au miel | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L243)<br>*Generic name of a branded bottle* |  |
| `f75a91` | Hazelnut liqueur | Liqueur de noisette | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L245)<br>*Generic name of a branded bottle* |  |
| `5d9383` | Vanilla & anise liqueur | Liqueur vanille et anis | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L247)<br>*Generic name of a branded bottle* |  |
| `9e26e5` | Gin fruit cup | Fruit cup au gin | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L248)<br>*Generic name of a branded bottle* |  |
| `ea5e0d` | Gentian aperitif | Apéritif à la gentiane | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L249)<br>*Generic name of a branded bottle* |  |
| `1de891` | White aperitif wine | Vin apéritif blanc | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L251)<br>*Generic name of a branded bottle* |  |
| `e14a3a` | Aromatic bitters | Bitters aromatiques | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L252)<br>*Generic name of a branded bottle* |  |
| `0ec8a3` | Creole bitters | Bitters créoles | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L253)<br>*Generic name of a branded bottle* |  |
| `27e4b2` | Grapefruit & cinnamon mix | Mélange pamplemousse et cannelle | [MyBarModel](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarModel.swift#L255)<br>*Generic name of a branded bottle* |  |
| `53052e` | Search ingredients | Rechercher un ingrédient | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L25) |  |
| `94dc83` | Scan bottles | Scanner les bouteilles | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L82), [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L96) |  |
| `3884cc` | Most used | Les plus utilisés | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L116)<br>*Ingredients shelf: the most needed ones* |  |
| `30eae2` | %lld in your bar | %lld dans votre bar | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L125)<br>*Shelf header detail: how many of its ingredients the bar holds* |  |
| `f7d8dc` | Not on the shelf | Pas sur l'étagère | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L132)<br>*Ingredients search found nothing* |  |
| `1941bf` | No ingredient matches “%@”. | Aucun ingrédient ne correspond à « %@ ». | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L133) |  |
| `43c677` | Empty the bar | Vider le bar | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L141) |  |
| `b8a549` | Emptied %@ | Bar vidé: %@ | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L144)<br>*Undo toast* |  |
| `91e124` | About Last Word | À propos de Last Word | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L158) |  |
| `66d714` | All in the basket | Tout est dans le panier | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L184)<br>*Shopping list row: everything on the list is ticked* |  |
| `d0edc4` | %lld in the basket, ready to add to %@ | %lld dans le panier, à ajouter à %@ | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L192) |  |
| `aebe81` | Opens the shopping list | Ouvre la liste de courses | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L208) |  |
| `44f44c` | Shopping list | Liste de courses | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L213), [ShoppingList](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingList.swift#L153) +2<br>*Title of the shared shopping list* |  |
| `e5b2b8.one` | Unlocks %lld drink | Débloque %lld cocktail | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L227), [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L315)<br>*Under an ingredient: how many drinks buying it makes possible* |  |
| `e5b2b8.other` | Unlocks %lld drinks | Débloque %lld cocktails | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L227), [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L315) |  |
| `c8b1e4` | Add %@ to bar | Ajouter %@ au bar | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L229)<br>*VoiceOver: button on a row* |  |
| `cda74f` | Opens its page | Ouvre sa page | [MyBarView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/MyBarView.swift#L311), [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L174) +1 |  |
| `b8a650` | Nothing to buy | Rien à acheter | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L24)<br>*Empty shopping list* |  |
| `39af3b` | Tap the cart on a drink that's missing something, and the bottle lands here. | Appuyez sur le chariot d'un cocktail incomplet, et la bouteille arrive ici. | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L27) |  |
| `83bf17` | To buy | À acheter | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L35)<br>*Shopping list section: not yet ticked* |  |
| `636da9` | In the basket | Dans le panier | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L38)<br>*Shopping list section: ticked* |  |
| `8a37d5` | Clear the shopping list? | Vider la liste de courses ? | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L50) |  |
| `dd949c.one` | Clear %lld item | Retirer %lld article | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L52) |  |
| `dd949c.other` | Clear %lld items | Retirer %lld articles | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L52) |  |
| `34914e` | Cleared your list | Liste vidée | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L54)<br>*Undo toast* |  |
| `80bb8c` | Share list | Partager la liste | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L73) |  |
| `3acc9a` | Untick all | Tout décocher | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L82) |  |
| `1b8a98` | Unticked everything | Tout est décoché | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L84)<br>*Undo toast* |  |
| `7135ee` | Clear list | Vider la liste | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L90) |  |
| `c6b606` | For %@. | Pour %@. | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L109)<br>*Shopping list summary: the bar it's for, nothing new* |  |
| `4290c4.one` | It lets you make %lld more drink at %@. | De quoi faire %lld cocktail de plus dans %@. | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L112)<br>*Shopping list summary, one item: how many drinks it unlocks, then the bar* |  |
| `4290c4.other` | It lets you make %lld more drinks at %@. | De quoi faire %lld cocktails de plus dans %@. | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L112) |  |
| `9a9e0e.one` | Everything here lets you make %lld more drink at %@. | Avec cette liste, %lld cocktail de plus dans %@. | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L115)<br>*Shopping list summary: how many drinks the list unlocks, then the bar* |  |
| `9a9e0e.other` | Everything here lets you make %lld more drinks at %@. | Avec cette liste, %lld cocktails de plus dans %@. | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L115) |  |
| `8151af` | %@ in the basket | %@ dans le panier | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L192) |  |
| `909d19` | Ticked | Coché | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L195)<br>*VoiceOver value: in the shopping basket* |  |
| `0fac66` | Not ticked | Non coché | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L196)<br>*VoiceOver value: not in the basket yet* |  |
| `d47a1b` | Untick | Décocher | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L207)<br>*Swipe action: take out of the basket* |  |
| `5b8027` | Got it | Au panier | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L208)<br>*Swipe action: tick into the basket* |  |
| `e96390` | Remove | Retirer | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L216) |  |
| `e2bd18` | Add to %@ now | Ajouter à %@ maintenant | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L227) |  |
| `23a976` | Remove from list | Retirer de la liste | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L239) |  |
| `db2e8a` | For %@ | Pour %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L258)<br>*Shopping list row: the drinks a bottle makes possible* |  |
| `34ce1d` | No substitute needed in %@ | Plus besoin de substitut pour %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L264)<br>*Shopping list row: drinks that no longer need a stand-in* |  |
| `a03770.one` | Gets %lld drink closer | %lld cocktail plus proche | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L269)<br>*Shopping list row: how many drinks need one bottle fewer* |  |
| `a03770.other` | Gets %lld drinks closer | %lld cocktails plus proches | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L269) |  |
| `bd8909.one` | In %lld drink | Dans %lld cocktail | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L277)<br>*Shopping list row: how many drinks use it* |  |
| `bd8909.other` | In %lld drinks | Dans %lld cocktails | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L277) |  |
| `48051e.one` | Added %lld bottle to %@ | %lld bouteille ajoutée à %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L374)<br>*Undo toast: how many bottles, then a bar* |  |
| `48051e.other` | Added %lld bottles to %@ | %lld bouteilles ajoutées à %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L374) |  |
| `62c78d` | Add %@ to %@ | Ajouter %@ à %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L384)<br>*Shopping list button: a ticked ingredient goes into a bar* |  |
| `8330e9.one` | Add %lld bottle to %@ | Ajouter %lld bouteille à %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L387)<br>*Shopping list button: how many ticked bottles go into a bar* |  |
| `8330e9.other` | Add %lld bottles to %@ | Ajouter %lld bouteilles à %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L387) |  |
| `54f518` | e.g. %@ | par ex. %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L406), [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L453)<br>*A usual brand to look for* |  |
| `456349` | %@ and %@ | %@ et %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L423), [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L228)<br>*Siri: a spoken list, the items before the last, then the last one* |  |
| `a6334a` | %@, %@ and %@ | %@, %@ et %@ | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L425)<br>*Three drink names* |  |
| `aae21d.one` | %@, %@ and %lld more | %@, %@ et %lld autre | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L428)<br>*Two drink names, then how many others* |  |
| `aae21d.other` | %@, %@ and %lld more | %@, %@ et %lld autres | [ShoppingListView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/ShoppingListView.swift#L428) |  |

## Bars

*Switching and managing bars.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `709a23` | Name | Nom | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L92), [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L96) +4 |  |
| `70f8bb` | Home | Mon bar | [BarStore](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarStore.swift#L81), [BarStore](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarStore.swift#L248)<br>*Name of the bar created on first launch* |  |
| `64a28a` | New bar | Nouveau bar | [BarStore](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarStore.swift#L117), [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L29) +1<br>*Name of a bar added without a name* |  |
| `5e68ad` | %@ copy | %@ (copie) | [BarStore](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarStore.swift#L132), [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L136)<br>*Default name of a duplicated bar* |  |
| `6293b7` | Rename bar | Renommer le bar | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L31)<br>*Title of the alert that renames a bar* |  |
| `ffa46d` | Duplicate bar | Dupliquer le bar | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L33)<br>*Title of the alert that copies a bar* |  |
| `969b36` | Each bar keeps its own ingredients. Tap one to switch; Ingredients edits the current bar. | Chaque bar a ses propres ingrédients. Sélectionnez-en un pour en changer ; Ingrédients modifie le bar actuel. | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L48) |  |
| `ad5fb3` | Bars | Bars | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L56) |  |
| `c245e7` | Emoji (optional) | Emoji (facultatif) | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L74) |  |
| `dcf1f8.one` | %lld ingredient | %lld ingrédient | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L84), [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L238) +1<br>*How many ingredients a bar holds* |  |
| `dcf1f8.other` | %lld ingredients | %lld ingrédients | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L84), [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L238) +1 |  |
| `814ce1.one` | makes %lld drink | %lld cocktail possible | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L86)<br>*Bars list: how many drinks a bar makes* |  |
| `814ce1.other` | makes %lld drinks | %lld cocktails possibles | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L86) |  |
| `972d57` | Duplicate | Dupliquer | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L119), [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L126) |  |
| `d3f4cb` | Rename | Renommer | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L123) |  |
| `d5a802` | Bar: %@ | Bar: %@ | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L195) |  |
| `e496fd` | Bar | Bar | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L201), [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L145) +3 |  |
| `514c6f` | Manage Bars… | Gérer les bars… | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L217) |  |
| `666213` | nothing in it yet | vide pour l'instant | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L234)<br>*After the bar's name: an empty bar* |  |
| `a1046f.one` | can make %lld | %lld faisable | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L240)<br>*After the bar's name: how many drinks it makes* |  |
| `a1046f.other` | can make %lld | %lld faisables | [BarsView](../../Packages/AppFeatures/Sources/AppFeatures/MyBar/BarsView.swift#L240) |  |

## First launch

*Onboarding.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `e863c7` | Starting out | Pour débuter | [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L32)<br>*Starter kit of bottles: a few spirits, citrus, mixers* |  |
| `e69a82` | Home bar | Bar maison | [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L40)<br>*Starter kit of bottles: a stocked home bar* |  |
| `0c3c24` | Bitter & stirred | Amers et remués | [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L48)<br>*Starter kit of bottles: Campari, vermouths, rye* |  |
| `275327` | Sours & margaritas | Sours et margaritas | [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L53)<br>*Starter kit of bottles: tequila, citrus* |  |
| `4c654c` | Spirits | Alcools | [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L86)<br>*Onboarding shelf* |  |
| `01cdf1` | Bitter & vermouth | Amers et vermouths | [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L93)<br>*Onboarding shelf* |  |
| `ec4d0c` | Liqueurs | Liqueurs | [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L97)<br>*Onboarding shelf* |  |
| `f65d32` | Fresh | Frais | [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L104)<br>*Onboarding shelf: citrus, mint, eggs* |  |
| `01abc7` | Sugar & mixers | Sucre et softs | [OnboardingModel](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingModel.swift#L108)<br>*Onboarding shelf* |  |
| `033ef7` | Stock my bar | Remplir mon bar | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L91)<br>*Onboarding welcome button* |  |
| `118417` | What can I make tonight? | Que puis-je faire ce soir ? | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L130) |  |
| `7672d7` | Tell us what's on your shelf. We'll show you what to pour. | Dites-nous ce qu'il y a sur votre étagère. Nous vous dirons quoi servir. | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L135) |  |
| `882e5f` | Your shelf | Votre étagère | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L158) |  |
| `2a2f6b` | More bottles | Plus de bouteilles | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L174) |  |
| `1cc607` | Show me drinks | Voir les cocktails | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L306)<br>*Onboarding's last button* |  |
| `3ed794` | Drinks you love | Les cocktails que vous aimez | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L311) |  |
| `9fe7c3` | Heart a few. They start your favorites. | Ajoutez-en quelques-uns avec ♥: ce seront vos premiers favoris. | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L340) |  |
| `b52b36` | Back | Retour | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L467) |  |
| `3da474` | Skip | Passer | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L471) |  |
| `378214` | drink you can make | cocktail faisable | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L512)<br>*After a big number: one drink* |  |
| `68ae56` | drinks you can make | cocktails faisables | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L513)<br>*After a big number: drinks* |  |
| `baf58f.one` | You can make %lld drink | Vous pouvez faire %lld cocktail | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L519) |  |
| `baf58f.other` | You can make %lld drinks | Vous pouvez faire %lld cocktails | [OnboardingView](../../Packages/AppFeatures/Sources/AppFeatures/Onboarding/OnboardingView.swift#L519) |  |

## Adding a recipe

*Editor, Describe It, links, menus.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `9ae0a5` | Write it the way you'd scribble it, dictate it, or paste a link to a recipe. It fills the fields you haven't. | Écrivez-la comme sur un coin de table, dictez-la ou collez le lien d'une recette. Les champs encore vides seront remplis. | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L41) |  |
| `ee9f2c` | Reading %@… | Lecture de %@… | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L67)<br>*Status while importing a recipe page; the placeholder is the site* |  |
| `2bcef8` | Reading your recipe… | Lecture de votre recette… | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L69) |  |
| `38f0ab` | Describe It | Décrire | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L79), [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L154) |  |
| `9c18e5` | Fill In | Remplir | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L91)<br>*Describe It sheet: fill the form from text* |  |
| `d6fbc9` | Import | Importer | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L92)<br>*Describe It sheet: import a pasted link* |  |
| `c912aa` | 2oz rye, ¾ sweet vermouth, couple dashes Angostura. Stir, coupe, cherry. | 6 cl de rye, 3 cl de vermouth rouge, 2 traits d'Angostura. Verre à mélange, coupe, cerise. | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L112) |  |
| `66980f` | Recipe text | Texte de la recette | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L122) |  |
| `b47c18` | Couldn't find any ingredients in that. Try listing them with their amounts. | Aucun ingrédient trouvé. Essayez de les lister avec leurs quantités. | [DescribeRecipeSheet](../../Packages/AppFeatures/Sources/AppFeatures/Editor/DescribeRecipeSheet.swift#L187) |  |
| `011040` | Search or type any ingredient | Cherchez ou saisissez un ingrédient | [IngredientPicker](../../Packages/AppFeatures/Sources/AppFeatures/Editor/IngredientPicker.swift#L39) |  |
| `81d822` | Use “%@” | Utiliser « %@ » | [IngredientPicker](../../Packages/AppFeatures/Sources/AppFeatures/Editor/IngredientPicker.swift#L51) |  |
| `7ddfd2` | Ingredient | Ingrédient | [IngredientPicker](../../Packages/AppFeatures/Sources/AppFeatures/Editor/IngredientPicker.swift#L69), [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L206) +2 |  |
| `35cb2d` | a few %@ | quelques %@ | [RecipeDraft](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraft.swift#L263)<br>*Editor unit menu; the placeholder is a plural unit, e.g. "a few dashes"* |  |
| `58455a` | a few | quelques | [RecipeDraft](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraft.swift#L266)<br>*Editor unit menu: an approximate amount* |  |
| `0d70a0` | a splash | un filet | [RecipeDraft](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraft.swift#L268)<br>*Editor unit menu: an approximate amount* |  |
| `d81569` | top up | top | [RecipeDraft](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraft.swift#L270)<br>*Editor unit menu: fill the glass with this mixer* |  |
| `3a17d6` | to taste | selon le goût | [RecipeDraft](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraft.swift#L272)<br>*Editor unit menu: an approximate amount* |  |
| `13836b` | no amount | sans quantité | [RecipeDraft](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraft.swift#L273)<br>*Editor unit menu: a line without amount* |  |
| `6ae999` | name | nom | [RecipeDraftFill](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraftFill.swift#L13)<br>*Editor notice: a part of the form kept as typed* |  |
| `bfbaf8` | method | préparation | [RecipeDraftFill](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraftFill.swift#L15)<br>*Editor notice: a part of the form kept as typed* |  |
| `170fd7` | glass | verre | [RecipeDraftFill](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraftFill.swift#L17)<br>*Editor notice: a part of the form kept as typed* |  |
| `d53b25` | ice | glace | [RecipeDraftFill](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraftFill.swift#L19)<br>*Editor notice: a part of the form kept as typed* |  |
| `dc6048` | ingredients | ingrédients | [RecipeDraftFill](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraftFill.swift#L21)<br>*Editor notice: a part of the form kept as typed* |  |
| `49c86e` | garnish | décoration | [RecipeDraftFill](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraftFill.swift#L23)<br>*Editor notice: a part of the form kept as typed* |  |
| `657891` | steps | étapes | [RecipeDraftFill](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraftFill.swift#L25)<br>*Editor notice: a part of the form kept as typed* |  |
| `51aac6` | Kept what you'd already filled in: %@. The rest is from your text. | Ce que vous aviez déjà rempli est conservé: %@. Le reste vient de votre texte. | [RecipeDraftFill](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeDraftFill.swift#L102)<br>*Editor notice; the placeholder lists form parts, e.g. "name, glass, ice"* |  |
| `30fc9e` | Short description (optional) | Description courte (facultative) | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L99) |  |
| `396c21` | Short description | Description courte | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L101) |  |
| `09ec8d` | Scan Menu | Scanner une carte | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L145), [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L152) |  |
| `4500a9` | Draft recipes from a photo of a cocktail menu | Ébaucher des recettes à partir de la photo d'une carte | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L148) |  |
| `b9aead` | Type, dictate or paste the recipe, or a link to it, to fill in the empty fields | Saisissez, dictez ou collez la recette, ou son lien, pour remplir les champs vides | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L158) |  |
| `4cd017` | Discard your changes? | Abandonner vos modifications ? | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L168) |  |
| `fa8fc0` | Discard changes | Abandonner les modifications | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L170) |  |
| `d4d9e3` | Keep editing | Continuer | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L171) |  |
| `3b89fc` | Couldn't save | Enregistrement impossible | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L174) |  |
| `9ce3bd` | OK | OK | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L177), [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L81) |  |
| `37fd1d` | Original menu entry | Texte d'origine de la carte | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L270) |  |
| `437057` | Filled in from your text. Check it before saving. | Rempli à partir de votre texte. Vérifiez avant d'enregistrer. | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L296) |  |
| `0e1cf1` | Filled in from your text. Check the highlighted fields before saving. | Rempli à partir de votre texte. Vérifiez les champs en surbrillance avant d'enregistrer. | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L297) |  |
| `5651c3` | Filled in from %@. Check it before saving. | Rempli à partir de %@. Vérifiez avant d'enregistrer. | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L302)<br>*Editor notice after importing a recipe page; the placeholder is the site's name* |  |
| `e2d2a4` | Filled in from %@. Check the highlighted fields before saving. | Rempli à partir de %@. Vérifiez les champs en surbrillance avant d'enregistrer. | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L305)<br>*Editor notice after importing a recipe page; the placeholder is the site's name* |  |
| `4d2023` | From your text | De votre texte | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L319)<br>*Editor section header: leftover text* |  |
| `b89b97` | From the page | De la page | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L320)<br>*Editor section header: leftover text* |  |
| `efb396` | Didn't fit a field. Saved as a note with the recipe; clear it to drop it. | Ne correspond à aucun champ. Enregistré en note avec la recette ; effacez-le pour l'abandonner. | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L322) |  |
| `a710f4` | New Recipe | Nouvelle recette | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L329) |  |
| `838f93` | Edit Recipe | Modifier la recette | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L331) |  |
| `db1ad6` | Your drink | Votre cocktail | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L359)<br>*Editor preview of a drink with no name yet* |  |
| `098ba2` | Drink | Cocktail | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L375) |  |
| `745b5a` | Glass | Verre | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L387)<br>*Editor picker: the drink's glass* |  |
| `0a2af3` | Ice | Glace | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L395)<br>*Editor picker: the drink's ice* |  |
| `6f0369` | Taste | Goût | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L408) |  |
| `4ca518` | Add ingredient | Ajouter un ingrédient | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L425) |  |
| `89f1e6` | Hold and drag to reorder. Swipe to delete. | Maintenez et faites glisser pour réordonner. Balayez pour supprimer. | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L430) |  |
| `2ea221` | Garnish, e.g. Orange peel | Décoration, par ex. zeste d'orange | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L437) |  |
| `1d8014` | Add garnish | Ajouter une décoration | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L448) |  |
| `54e9bc` | Step %lld | Étape %lld | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L469) |  |
| `2a4b94` | Add step | Ajouter une étape | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L481) |  |
| `6461a4` | Quantity of ingredient | Quantité d'ingrédient | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L612) |  |
| `acfa63` | Quantity of %@ | Quantité: %@ | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L613) |  |
| `f6b935` | Unit | Unité | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L616), [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L628) |  |
| `9eb472` | Choose ingredient | Choisir un ingrédient | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L633) |  |
| `737da6` | Choose from your bar's ingredients or type any name | Choisissez parmi les ingrédients de votre bar ou saisissez un nom | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L644) |  |
| `d4cabd` | Filled in automatically; check it | Rempli automatiquement ; à vérifier | [RecipeEditorView](../../Packages/AppFeatures/Sources/AppFeatures/Editor/RecipeEditorView.swift#L681) |  |
| `c3c665` | A guess from the ingredients. Tap to adjust. | Estimé d'après les ingrédients. Appuyez pour ajuster. | [TasteInput](../../Packages/AppFeatures/Sources/AppFeatures/Editor/TasteInput.swift#L56) |  |
| `b9fefb` | Looks right | C'est bon | [TasteInput](../../Packages/AppFeatures/Sources/AppFeatures/Editor/TasteInput.swift#L60) |  |
| `5342c2` | Tap to change how much | Appuyez pour ajuster l'intensité | [TasteInput](../../Packages/AppFeatures/Sources/AppFeatures/Editor/TasteInput.swift#L115) |  |
| `a5d426` | %@ Your text is in the description. | %@ Votre texte est dans la description. | [RecipeDraftFilling](../../Packages/AppFeatures/Sources/AppFeatures/Freeform/RecipeDraftFilling.swift#L21)<br>*Editor notice; the placeholder is why Apple Intelligence can't run* |  |
| `b361f9` | Couldn't find a recipe in that, so it's in the description. | Aucune recette trouvée, le texte est donc dans la description. | [RecipeDraftFilling](../../Packages/AppFeatures/Sources/AppFeatures/Freeform/RecipeDraftFilling.swift#L31) |  |
| `f09bc1` | Apple Intelligence couldn't read this, so it was filled in roughly. Check every field. | Apple Intelligence n'a pas pu lire ce texte, il a donc été rempli approximativement. Vérifiez chaque champ. | [RecipeDraftFilling](../../Packages/AppFeatures/Sources/AppFeatures/Freeform/RecipeDraftFilling.swift#L41) |  |
| `f43656` | Couldn't find a recipe in that text. | Aucune recette trouvée dans ce texte. | [RecipeDraftParser](../../Packages/AppFeatures/Sources/AppFeatures/Freeform/RecipeDraftParser.swift#L37) |  |
| `52059c` | Apple Intelligence doesn't support your language yet. | Apple Intelligence ne prend pas encore en charge votre langue. | [RecipeDraftParser](../../Packages/AppFeatures/Sources/AppFeatures/Freeform/RecipeDraftParser.swift#L98) |  |
| `4735bc` | This device doesn't support Apple Intelligence. | Cet appareil n'est pas compatible avec Apple Intelligence. | [RecipeDraftParser](../../Packages/AppFeatures/Sources/AppFeatures/Freeform/RecipeDraftParser.swift#L100) |  |
| `0d4fa5` | Apple Intelligence is turned off in Settings. | Apple Intelligence est désactivé dans Réglages. | [RecipeDraftParser](../../Packages/AppFeatures/Sources/AppFeatures/Freeform/RecipeDraftParser.swift#L102) |  |
| `0e3fd1` | Apple Intelligence is still getting ready. Try again in a little while. | Apple Intelligence est encore en préparation. Réessayez dans un moment. | [RecipeDraftParser](../../Packages/AppFeatures/Sources/AppFeatures/Freeform/RecipeDraftParser.swift#L106) |  |
| `db1c9d` | Apple Intelligence isn't available right now. | Apple Intelligence n'est pas disponible pour le moment. | [RecipeDraftParser](../../Packages/AppFeatures/Sources/AppFeatures/Freeform/RecipeDraftParser.swift#L108) |  |
| `fd2830` | Estimated from the menu. Check the ingredients, amounts and method before saving. | Estimé d'après la carte. Vérifiez les ingrédients, les quantités et la préparation avant d'enregistrer. | [MenuRecipe](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuRecipe.swift#L243) |  |
| `1155f0` | Reading menu | Lecture de la carte | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L41) |  |
| `e9765b` | Take Photo | Prendre une photo | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L44), [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L79) |  |
| `e2ba53` | Choose from Library | Choisir dans la photothèque | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L46), [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L87) |  |
| `6d3fa7` | Couldn’t read menu | Impossible de lire la carte | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L76) |  |
| `084ae2` | Try a closer photo that includes drink names and ingredients. | Essayez une photo plus rapprochée, avec les noms des cocktails et leurs ingrédients. | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L99) |  |
| `67842a` | Choose another photo or try again. | Choisissez une autre photo ou réessayez. | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L104) |  |
| `cd3fe5` | Drinks | Cocktails | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L122)<br>*Scan Menu: header over the drinks found* |  |
| `b23086` | Choose a drink to review its estimated recipe. | Choisissez un cocktail pour vérifier sa recette estimée. | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L124) |  |
| `c0ae8f` | Saved | Enregistré | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L138) |  |
| `17c168` | New Photo | Nouvelle photo | [MenuScanView](../../Packages/AppFeatures/Sources/AppFeatures/MenuScan/MenuScanView.swift#L160), [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L30) |  |
| `22f34b` | That doesn't look like a link to a web page. | Cela ne ressemble pas à un lien vers une page web. | [RecipeURLImporter](../../Packages/AppFeatures/Sources/AppFeatures/URLImport/RecipeURLImporter.swift#L31) |  |
| `7625be` | %@ doesn't let apps read its pages. Copy the recipe's text from the page and paste it here instead. | %@ ne laisse pas les apps lire ses pages. Copiez plutôt le texte de la recette sur la page, et collez-le ici. | [RecipeURLImporter](../../Packages/AppFeatures/Sources/AppFeatures/URLImport/RecipeURLImporter.swift#L35)<br>*Link import error; the placeholder is the site, e.g. punchdrink.com* |  |
| `9378f1` | Couldn't open that page. Check the link and your connection. | Impossible d'ouvrir cette page. Vérifiez le lien et votre connexion. | [RecipeURLImporter](../../Packages/AppFeatures/Sources/AppFeatures/URLImport/RecipeURLImporter.swift#L38) |  |
| `95424c` | That link isn't a web page. | Ce lien n'est pas une page web. | [RecipeURLImporter](../../Packages/AppFeatures/Sources/AppFeatures/URLImport/RecipeURLImporter.swift#L39) |  |
| `6818d0` | That page is too big to read. Copy the recipe's text and paste it here instead. | Cette page est trop lourde à lire. Copiez plutôt le texte de la recette, et collez-le ici. | [RecipeURLImporter](../../Packages/AppFeatures/Sources/AppFeatures/URLImport/RecipeURLImporter.swift#L43) |  |
| `f86f6f` | Couldn't find a recipe on that %@ page. Copy the ingredients and method from it and paste them here instead. | Aucune recette trouvée sur cette page %@. Copiez-en plutôt les ingrédients et la préparation, et collez-les ici. | [RecipeURLImporter](../../Packages/AppFeatures/Sources/AppFeatures/URLImport/RecipeURLImporter.swift#L47)<br>*Link import error; the placeholder is the site, e.g. punchdrink.com* |  |
| `220c31.one` | The page's amounts were for %lld drink. | Les quantités de la page étaient prévues pour %lld verre. | [WebRecipeReader](../../Packages/AppFeatures/Sources/AppFeatures/URLImport/WebRecipeReader.swift#L59)<br>*Note on an imported recipe whose page gave amounts for a batch* |  |
| `220c31.other` | The page's amounts were for %lld drinks. | Les quantités de la page étaient prévues pour %lld verres. | [WebRecipeReader](../../Packages/AppFeatures/Sources/AppFeatures/URLImport/WebRecipeReader.swift#L59) |  |

## Scanning your shelf

*Bar scan.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `f72369` | Couldn't read that photo. Try another one. | Impossible de lire cette photo. Essayez-en une autre. | [BarScanModel](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanModel.swift#L103) |  |
| `69cbf7` | Scan Your Bar | Scanner votre bar | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L22) |  |
| `73d5f3` | Couldn't read the photo | Impossible de lire la photo | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L57) |  |
| `a92d5f` | Photograph your shelf | Photographiez votre étagère | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L67) |  |
| `908a9e` | Line the bottles up with their labels facing you. They're read on this device and matched to the catalog; you choose what goes into %@. | Alignez les bouteilles, étiquettes face à vous. Elles sont lues sur cet appareil et comparées au catalogue ; vous choisissez ce qui va dans %@. | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L69)<br>*Scan Your Bar intro; the placeholder is the bar's name* |  |
| `443cc7` | Reading labels… | Lecture des étiquettes… | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L106) |  |
| `a77f65.one` | %lld bottle found | %lld bouteille trouvée | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L125)<br>*Scan Your Bar: bottles read in the photo* |  |
| `a77f65.other` | %lld bottles found | %lld bouteilles trouvées | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L125) |  |
| `c4af23` | Untick anything that's wrong. Only what's ticked goes into %@. | Décochez ce qui est faux. Seul ce qui est coché ira dans %@. | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L129) |  |
| `a4346c` | Couldn't place %@. Add those from Ingredients. | Non identifié: %@. Ajoutez-les depuis Ingrédients. | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L154) |  |
| `6fb1c6` | Everything here is already in %@. | Tout est déjà dans %@. | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L159) |  |
| `3aef57` | Nothing to Add | Rien à ajouter | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L174) |  |
| `5ec871` | Add %lld to %@ | Ajouter %lld à %@ | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L176)<br>*Scan Your Bar button: add this many bottles to the named bar* |  |
| `ace87b` | No bottles recognized | Aucune bouteille reconnue | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L192) |  |
| `13f2ac` | No label text in that photo. Get closer, with the labels facing the camera. | Aucun texte d'étiquette sur cette photo. Rapprochez-vous, étiquettes face à l'objectif. | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L195) |  |
| `5af000` | Read %@, but none of it matches the catalog. Try a closer photo, or add bottles from Ingredients. | Texte lu: %@, mais rien ne correspond au catalogue. Essayez une photo plus proche, ou ajoutez les bouteilles depuis Ingrédients. | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L197)<br>*Scan Your Bar; the placeholder is the quoted label text that was read* |  |
| `e4781b` | Try Another Photo | Essayer une autre photo | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L210) |  |
| `227fef` | Your photo | Votre photo | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L225) |  |
| `f21b52` | Best guess | Le plus probable | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L244) |  |
| `7550d5` | In %@ | Dans %@ | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L254) |  |
| `766692` | Already in %@ | Déjà dans %@ | [BarScanView](../../Packages/AppFeatures/Sources/AppFeatures/Scan/BarScanView.swift#L271) |  |
| `b09fa3` | Camera access is off | L'accès à l'appareil photo est désactivé | [CameraPicker](../../Packages/AppFeatures/Sources/AppFeatures/Scan/CameraPicker.swift#L38) |  |
| `dc4e18` | Turn on Camera for Last Word in Settings, or go back and choose a photo from your library. | Autorisez l'appareil photo pour Last Word dans Réglages, ou revenez en arrière et choisissez une photo de votre photothèque. | [CameraPicker](../../Packages/AppFeatures/Sources/AppFeatures/Scan/CameraPicker.swift#L40) |  |
| `134635` | Open Settings | Ouvrir Réglages | [CameraPicker](../../Packages/AppFeatures/Sources/AppFeatures/Scan/CameraPicker.swift#L44) |  |

## Sharing

*Share links and shared favorites.*

| | English | Français | Where | Note |
|---|---|---|---|---|
| `ab4229` | Your name | Votre nom | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L179), [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L270) |  |
| `6c0bda` | SHARED BY %@ · %@ | PARTAGÉ PAR %@ · %@ | [ShareCardView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareCardView.swift#L103)<br>*Footer of a shared recipe's preview image: who shared it, then the app's name* |  |
| `458597` | + %lld more | + %lld | [ShareCardView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareCardView.swift#L143), [SiriSnippets](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriSnippets.swift#L70)<br>*Last line of a list: how many others* |  |
| `57d53f` | Top up with %@ | Top %@ | [ShareContent](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareContent.swift#L91)<br>*Shared recipe's ingredient line: poured to fill the glass* |  |
| `de3623` | Favorite Cocktails | Cocktails favoris | [ShareContent](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareContent.swift#L127)<br>*Title of shared Favorites* |  |
| `b56524` | %@’s Favorites | Les favoris de %@ | [ShareContent](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareContent.swift#L129)<br>*Title of someone's shared Favorites* |  |
| `093dbc` | Shared by %@ | Partagé par %@ | [ShareContent](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareContent.swift#L134) |  |
| `72f2b0` | Shared with you | Partagé avec vous | [ShareContent](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareContent.swift#L135) |  |
| `3ebbcd.one` | %lld cocktail | %lld cocktail | [ShareContent](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareContent.swift#L139), [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L17)<br>*How many drinks shared Favorites hold* |  |
| `3ebbcd.other` | %lld cocktails | %lld cocktails | [ShareContent](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareContent.swift#L139), [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L17) |  |
| `305b02` | %@ and %lld more | %@ et %lld de plus | [ShareContent](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareContent.swift#L147)<br>*Drinks in shared Favorites: the first few names, then how many others* |  |
| `ad68c9` | Check your connection, then open the link again. | Vérifiez votre connexion, puis rouvrez le lien. | [ShareImportModel](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportModel.swift#L49) |  |
| `e4d136` | Couldn't save the recipes. %@ | Impossible d'enregistrer les recettes. %@ | [ShareImportModel](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportModel.swift#L81) |  |
| `bbfa77` | Close | Fermer | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L19) |  |
| `abbab3` | Opening link… | Ouverture du lien… | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L39) |  |
| `7b0e16` | Can't Open This Link | Impossible d'ouvrir ce lien | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L42) |  |
| `d64b72` | %@ · Added to Favorites | %@ · Ajoutés aux favoris | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L126)<br>*Shared Favorites after adding them: how many drinks, then what happened* |  |
| `e8cb39` | %lld new to you | Nouveaux pour vous: %lld | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L133)<br>*Shared Favorites: how many drinks aren't in your library* |  |
| `17aeb2` | %lld updated | Mis à jour: %lld | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L137)<br>*Shared Favorites: how many drinks are newer than your copy* |  |
| `b68734` | Added | Ajouté | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L182)<br>*Badge on a shared drink: it was just added* |  |
| `6403f2` | New | Nouveau | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L183)<br>*Badge on a shared drink: not in your library* |  |
| `f2f857` | Updated | À jour | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L189)<br>*Badge on a shared drink: now up to date* |  |
| `fb91e2` | Update | Mise à jour | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L190)<br>*Badge on a shared drink: newer than your copy* |  |
| `d89f01` | In library | En bibliothèque | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L194)<br>*Badge on a shared drink you have* |  |
| `4d9ea7` | Added to My Recipes. | Ajouté à Mes recettes. | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L206) |  |
| `378fe7` | Your copy is up to date. | Votre copie est à jour. | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L207) |  |
| `4b8f0a` | You added this before. The shared version is newer. | Vous l'avez déjà ajouté. La version partagée est plus récente. | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L209) |  |
| `f9773a` | Already in your recipes. | Déjà dans vos recettes. | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L212) |  |
| `48f0cd` | Already in your library. | Déjà dans votre bibliothèque. | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L213) |  |
| `004357` | Add to My Recipes | Ajouter à Mes recettes | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L232) |  |
| `b71a92` | Update My Copy | Mettre à jour ma copie | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L236) |  |
| `cd2d66` | Keep Mine | Garder la mienne | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L239) |  |
| `0204da` | Already in Favorites | Déjà dans les favoris | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L258) |  |
| `7df5bd` | Open Recipe | Ouvrir la recette | [ShareImportView](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareImportView.swift#L285) |  |
| `cbfe50` | This link doesn't exist or was removed. | Ce lien n'existe pas ou a été supprimé. | [ShareService](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareService.swift#L49) |  |
| `9fa8b8` | The share service answered %lld. | Le service de partage a répondu %lld. | [ShareService](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareService.swift#L52)<br>*Error opening a shared link; the number is an HTTP status code* |  |
| `d7a08c` | This was shared from a newer version of Last Word. Update the app to open it. | Ce lien vient d'une version plus récente de Last Word. Mettez l'app à jour pour l'ouvrir. | [ShareService](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareService.swift#L102) |  |
| `3cd296` | This link doesn't contain a recipe the app can read. | Ce lien ne contient pas de recette lisible par l'app. | [ShareService](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/ShareService.swift#L104) |  |
| `b27436` | Couldn't create a link. Check your connection, or share the recipe as text. | Impossible de créer un lien. Vérifiez votre connexion, ou partagez la recette en texte. | [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L152) |  |
| `717d34` | Who's Sharing? | Qui partage ? | [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L264) |  |
| `f0090f` | Your Sharing Name | Votre nom de partage | [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L264) |  |
| `b1e535` | Not Now | Plus tard | [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L283) |  |
| `265dc2` | Sam | Sam | [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L290)<br>*An example first name, for a shared title* |  |
| `0f680f` | Friends see it on what you share, like “%@”. Change it any time in About, at the foot of Ingredients. | Vos amis le verront sur ce que vous partagez, comme « %@ ». Modifiable à tout moment dans À propos, en bas d'Ingrédients. | [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L292) |  |
| `6b3d42` | Couldn't Share Link | Impossible de partager le lien | [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L301) |  |
| `317d06` | Share as Text | Partager en texte | [Sharer](../../Packages/AppFeatures/Sources/AppFeatures/Sharing/Sharer.swift#L306) |  |

## Siri and Spotlight

| | English | Français | Where | Note |
|---|---|---|---|---|
| `04c49d.one` | Nothing exactly as written at %@, but with substitutes you can make one drink, like the %@. | Rien de faisable à la lettre dans %@, mais avec des substituts, vous pouvez faire un cocktail: %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L105)<br>*Siri: the bar makes no drink as written; the list names a few drinks* |  |
| `04c49d.other` | Nothing exactly as written at %@, but with substitutes you can make %lld drinks, like the %@. | Rien de faisable à la lettre dans %@, mais avec des substituts, vous pouvez faire %lld cocktails, dont %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L105) |  |
| `98c133` | There's nothing you can make at %@ yet. Add a few bottles in Ingredients. | Il n'y a encore rien de faisable dans %@. Ajoutez quelques bouteilles dans Ingrédients. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L113) |  |
| `0c5e73` | %@ needs %@ | %2$@ pour %1$@ | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L117)<br>*Siri: a drink and the one ingredient it lacks, e.g. Negroni needs Campari* |  |
| `04519c.one` | Nothing yet at %@, but one drink is one ingredient away: %@. | Rien pour l'instant dans %@, mais il ne manque qu'un ingrédient à un cocktail: %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L124)<br>*Siri: the bar makes nothing; the list says what each close drink lacks* |  |
| `04519c.other` | Nothing yet at %@, but %lld drinks are one ingredient away: %@. | Rien pour l'instant dans %@, mais il ne manque qu'un ingrédient à %lld cocktails: %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L124) |  |
| `b443c7` | At %@ you can make one drink: the %@. | Dans %@, vous pouvez faire un cocktail: %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L128) |  |
| `afff5b.one` | At %@ you can make %lld drink, including the %@. | Dans %@, vous pouvez faire %lld cocktail, dont %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L135)<br>*Siri: how many drinks the bar makes, naming the first few* |  |
| `afff5b.other` | At %@ you can make %lld drinks, including the %@. | Dans %@, vous pouvez faire %lld cocktails, dont %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L135) |  |
| `5f7bba.one` | At %@ you can make %lld drink, the %@. | Dans %@, vous pouvez faire %lld cocktail: %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L138)<br>*Siri: how many drinks the bar makes, naming them all* |  |
| `5f7bba.other` | At %@ you can make %lld drinks, the %@. | Dans %@, vous pouvez faire %lld cocktails: %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L138) |  |
| `11c432.one` | With a substitute or two, one more. | Avec un substitut ou deux, un de plus. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L149)<br>*Siri: how many more drinks the bar makes with stand-in ingredients* |  |
| `11c432.other` | With a substitute or two, %lld more. | Avec un substitut ou deux, %lld de plus. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L149) |  |
| `4aacb9` | For %@, you need %@. | %@: il vous faut %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L163)<br>*Siri: a drink's ingredients, e.g. For a Negroni, you need 30 ml Gin, …* |  |
| `63005c` | %@, served in %@, garnished with %@. | %@, servi en %@. Décoration: %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L170)<br>*Siri: how a drink is made and served, e.g. Stirred, served in a rocks glass, …* |  |
| `9c5dee` | %@, served in %@. | %@, servi en %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L175)<br>*Siri: how a drink is made and served, e.g. Shaken, served in a coupe.* |  |
| `e4771c` | an %@ | %@ | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L190)<br>*Siri: a drink, glass or garnish after 'an' (English: before a vowel)* |  |
| `ccadc3` | a %@ | %@ | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L193)<br>*Siri: a drink, glass or garnish after 'a' (English: before a consonant)* |  |
| `7b49a1` | about %@ %@ to top up | %2$@ en top, environ %1$@ | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L201)<br>*Siri: an ingredient poured to fill the glass, e.g. about 4 oz Soda water* |  |
| `7d5cad` | a splash of %@ | un filet de %@ | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L214)<br>*Siri: a splash of an ingredient* |  |
| `0a9b36` | %@ is already in %@. | %@ est déjà dans %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L253)<br>*Siri: adding an ingredient the bar already has* |  |
| `c7207f` | %@ wasn't in %@. | %@ n'était pas dans %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L257)<br>*Siri: removing an ingredient the bar doesn't have* |  |
| `f4e397` | Added %@ to %@. | J'ai ajouté %@ à %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L260) |  |
| `b685b8.one` | That's %lld more drink. | Soit %lld cocktail de plus. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L264)<br>*Siri, after adding an ingredient to a bar: how many more drinks it makes* |  |
| `b685b8.other` | That's %lld more drinks. | Soit %lld cocktails de plus. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L264) |  |
| `6170bf` | Removed %@ from %@. | J'ai retiré %@ de %@. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L267) |  |
| `448964.one` | You can't make %lld drink there now. | Soit %lld cocktail en moins. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L271)<br>*Siri, after removing an ingredient from a bar: how many drinks it loses* |  |
| `448964.other` | You can't make %lld drinks there now. | Soit %lld cocktails en moins. | [SiriAnswers](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriAnswers.swift#L271) |  |
| `caf2aa` | Cocktail | Cocktail | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L17), [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L58) +2 |  |
| `0e3320` | Also Called | Autres noms | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L23) |  |
| `55f8eb` | Description | Description | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L24) |  |
| `99a0ef` | Style | Style | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L26) |  |
| `4b5674` | My Recipe | Ma recette | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L28) |  |
| `3925b2` | cocktail | cocktail | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L54)<br>*Spotlight search keyword* |  |
| `7ca7a4` | drink | boisson | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L55)<br>*Spotlight search keyword* |  |
| `e2a227` | recipe | recette | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L56)<br>*Spotlight search keyword* |  |
| `5c05d1.one` | %lld bar | %lld bar | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L145) |  |
| `5c05d1.other` | %lld bars | %lld bars | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L145) |  |
| `4fc0e2` | Current | Actuel | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L151) |  |
| `32b301` | Current bar | Bar actuel | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L156) |  |
| `e00ac2` | Kind | Type | [SiriEntities](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriEntities.swift#L211) |  |
| `846206` | What Can I Make? | Que puis-je faire ? | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L18) |  |
| `0dc22d` | Lists the drinks you can make with what's in a bar, or the ones a single ingredient away. | Liste les cocktails faisables avec ce qu'il y a dans un bar, ou ceux à un ingrédient près. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L21) |  |
| `e0f36d` | Your current bar if you don't say. | Votre bar actuel, si vous ne précisez pas. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L24), [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L179) +1 |  |
| `12d3e3` | How Do I Make… | Comment faire… | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L52) |  |
| `9bff05` | Reads out a cocktail's ingredients and how it's made, with a button to start making it. | Lit les ingrédients d'un cocktail et sa préparation, avec un bouton pour commencer à le préparer. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L55) |  |
| `118cfb` | Which cocktail? | Quel cocktail ? | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L58), [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L91) |  |
| `562037` | Start Making… | Préparer… | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L85) |  |
| `80da07` | Opens Make it for a cocktail and starts its step-by-step Live Activity. | Ouvre Préparer pour un cocktail et lance son activité en direct, étape par étape. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L88) |  |
| `b4d3b9` | Open Cocktail | Ouvrir un cocktail | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L117) |  |
| `a11dfa` | Opens a cocktail's recipe in the app. | Ouvre la recette d'un cocktail dans l'app. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L118) |  |
| `6b8882` | Add a Cocktail | Ajouter un cocktail | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L139) |  |
| `e1f11a` | Dictate a recipe the way you'd scribble it, then review it in the editor before saving. | Dictez une recette comme vous la noteriez, puis relisez-la dans l'éditeur avant de l'enregistrer. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L142) |  |
| `f979de` | What's the recipe? | Quelle est la recette ? | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L147) |  |
| `316f58` | Here it is to review. | La voici, à relire. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L164) |  |
| `4edc4e` | Here's your %@ to review. | Voici %@, à relire. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L164) |  |
| `1488e5` | Add to My Bar | Ajouter à mon bar | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L171) |  |
| `98f7ac` | Adds an ingredient to a bar and says how many more drinks that makes. | Ajoute un ingrédient à un bar et dit combien de cocktails de plus il permet. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L174) |  |
| `190cc5` | What did you get? | Qu'avez-vous acheté ? | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L177) |  |
| `ba24dd` | Remove from My Bar | Retirer de mon bar | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L203) |  |
| `cdca09` | Takes an ingredient you've run out of out of a bar. | Retire d'un bar un ingrédient épuisé. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L206) |  |
| `91df3f` | What are you out of? | Qu'est-ce qui vous manque ? | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L209) |  |
| `7d7926` | I couldn't find that cocktail. | Je n'ai pas trouvé ce cocktail. | [SiriIntents](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriIntents.swift#L242) |  |
| `cbed70` | Needs %@ | Il manque %@ | [SiriSnippets](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriSnippets.swift#L35)<br>*Siri snippet row: the one ingredient a drink lacks* |  |
| `42f0ea` | Nothing to make yet | Rien de faisable pour l'instant | [SiriSnippets](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriSnippets.swift#L41) |  |
| `43e275` | Add a few bottles in Ingredients. | Ajoutez quelques bouteilles dans Ingrédients. | [SiriSnippets](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriSnippets.swift#L42) |  |
| `9c025f.one` | %@ · %lld drink | %@ · %lld cocktail | [SiriSnippets](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriSnippets.swift#L53)<br>*Siri snippet eyebrow: the bar, then how many drinks it makes* |  |
| `9c025f.other` | %@ · %lld drinks | %@ · %lld cocktails | [SiriSnippets](../../Packages/AppFeatures/Sources/AppFeatures/Siri/SiriSnippets.swift#L53) |  |

## About and settings

| | English | Français | Where | Note |
|---|---|---|---|---|
| `6d90ba` | Last Word | Last Word | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L49), [ShareExtensionController](../../Packages/ShareInboxKit/Sources/ShareInboxKit/ShareExtensionController.swift#L123) |  |
| `e8194e` | Version %@ | Version %@ | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L52) |  |
| `237047` | Sharing & iCloud | Partage et iCloud | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L68) |  |
| `70884d` | Friends see your name on the drinks and favorites you share. | Vos amis voient votre nom sur les cocktails et les favoris que vous partagez. | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L71) |  |
| `9db108` | Privacy Policy | Politique de confidentialité | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L79) |  |
| `f32d5a` | Support | Assistance | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L81) |  |
| `977384` | Terms of Use | Conditions d'utilisation | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L83) |  |
| `e68904` | Specs for the IBA official cocktails follow the International Bartenders Association's list. Descriptions and methods are written for Last Word. | Les recettes des cocktails officiels de l'IBA suivent la liste de l'International Bartenders Association. Les descriptions et les préparations sont écrites pour Last Word. | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L88) |  |
| `56db2a` | IBA Official Cocktails | Cocktails officiels de l'IBA | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L93) |  |
| `c59603` | %@ · SIL Open Font License 1.1 | %@ · SIL Open Font License 1.1 | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L102) |  |
| `cf10df` | SIL Open Font License | SIL Open Font License | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L109) |  |
| `b0ebcf` | Acknowledgements | Remerciements | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L111) |  |
| `6b21fb` | About | À propos | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L116) |  |
| `b7246c` | Sharing name | Nom de partage | [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L175), [AboutView](../../Packages/AppFeatures/Sources/AppFeatures/About/AboutView.swift#L187) |  |

## Other

| | English | Français | Where | Note |
|---|---|---|---|---|
| `9fb762` | Ready to review | À relire | [ShareExtensionController](../../Packages/ShareInboxKit/Sources/ShareInboxKit/ShareExtensionController.swift#L109) |  |
| `0f2080` | Open Last Word to check the recipe from %@ and save it. | Ouvrez Last Word pour vérifier la recette de %@ et l'enregistrer. | [ShareExtensionController](../../Packages/ShareInboxKit/Sources/ShareInboxKit/ShareExtensionController.swift#L111) |  |
| `99e2da` | Couldn't read that | Lecture impossible | [ShareExtensionController](../../Packages/ShareInboxKit/Sources/ShareInboxKit/ShareExtensionController.swift#L115) |  |
| `ad886d` | Share a recipe's web page, or copy its text into Describe It in Last Word. | Partagez la page web d'une recette, ou copiez son texte dans Décrire, dans Last Word. | [ShareExtensionController](../../Packages/ShareInboxKit/Sources/ShareInboxKit/ShareExtensionController.swift#L116) |  |
