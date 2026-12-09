# CatalogKit

The bar catalog: every bottle and ingredient the recipes call for, labeled by category, with
bottle art. Pure Foundation, no SwiftData: `cd Packages/CatalogKit && swift test`.

## Model

```
Catalog                      Resources/catalog.json
├─ categories: [CategoryInfo]    display order
│    ├─ id: CatalogCategory      spirit, liqueur, bitters, amaro, fortified, wine,
│    │                           syrup, juice, mixer, dairy, produce, pantry
│    └─ subcategories            spirit → vodka, gin, rum, agave, whiskey…
└─ items: [CatalogItem]
     ├─ id                       "cat.gin.london-dry" (stable, namespaced)
     ├─ name, summary
     ├─ category, subcategory
     ├─ abv?                     typical %, alcoholic categories only
     ├─ references               real products that fit ("Tito's Handmade Vodka")
     └─ ingredients              recipe ingredient names it satisfies
```

- `catalog.items(forIngredient:)` maps a recipe line to items. "Or" lines return several
  ("Bourbon or rye whiskey" → bourbon, rye). Matching ignores case and diacritics.
- A test checks that every ingredient in the RecipeKit IBA seed maps to an item. When the
  seed gains an ingredient, add it to an item's `ingredients` (or add an item).
- `references` are text for shopping and search. The art in `Assets/catalog/<id>.jpg` uses
  original labels inspired by those bottles, never real logos or trade dress.
