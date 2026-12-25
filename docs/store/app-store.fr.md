# App Store listing, French (France)

The French copy for App Store Connect (#247), for Hugo's review. Same layout as
[`app-store.md`](app-store.md): each field's text is the fenced block under its heading, pasted
as is into the French (France) localization. `store/listing.test.ts` checks it with the same
rules as the English listing, plus a French list of stock phrases and the French typography of
`docs/l10n/fr-style.md`. The French screenshot captions are the `fr` blocks in `store/frames.json`.

Rules the copy follows, on top of the English listing's (every claim ships, no "IBA", no brands):
- `docs/l10n/fr-style.md`: vous, cl, the trade words (shaker, bitters, twist, top), no space
  before ":", a no-break space before "?" and inside « », ASCII apostrophes.
- The app's own French words: Faisable, Préparer, Variante, Décrire, liste de courses, écran
  verrouillé. A feature named here is named as the app names it.
- Written for enthusiasts, plainly: no "sans effort", "en quelques secondes", "révolutionnaire",
  "incontournable" and the like (the test bans them).
- Search indexes the name, subtitle and keywords together, and folds plurals: a word in one is
  wasted in another. Keywords are capped at 100 bytes here, so an accented letter costs two.

## Name (≤30)

```text
Last Word: Recettes cocktails
```

The app's name stays; "recettes cocktails" is how French searches for the category.

## Subtitle (≤30)

```text
Ce soir, selon vos bouteilles
```

Journey 1 (what can I make tonight?), and it carries "soir" and "bouteilles".

## Keywords (≤100)

```text
mixologie,barman,bar,maison,apéro,alcool,spiritueux,shaker,soirée,classique,guide,gin,rhum,boisson
```

Not repeated from the name or subtitle. The craft (mixologie, barman, shaker), "bar" and
"maison" for "bar maison" (Apple combines keywords across fields), what's in the bottle (alcool,
spiritueux, the two commonest spirits), and the occasion (apéro, soirée, classique, guide).
Left out, as in English: "martini", "IBA", any brand.

## Promotional text (≤170)

The main journeys in order: what can I make, find a drink, make it, explore by taste.

```text
Voyez ce que vos bouteilles permettent de faire. Retrouvez un cocktail par son nom, suivez sa recette pas à pas, puis découvrez ceux qui vont à vos goûts.
```

## Description (≤4000)

The first paragraph shows before "plus". Section labels in capitals keep their accents, as French
typesetting does. The last line is the health warning French law (loi Évin) asks of anything
that promotes alcohol.

```text
Last Word est une app de recettes de cocktails pour votre bar maison. Cochez les bouteilles que vous avez: l'app liste les cocktails faisables ce soir, puis guide la recette étape par étape.

Plus de 180 cocktails classiques, dont le Negroni et le Daiquiri, chacun avec ses doses exactes et son propre dessin.

QUE FAIRE CE SOIR ?
Choisissez vos bouteilles dans la liste, partez d'une sélection toute prête, ou scannez votre étagère avec l'appareil photo. Last Word liste les cocktails faisables tout de suite, les plus proches de vos goûts en premier. Viennent ensuite ceux qu'un substitut rend possibles (« Bourbon au lieu de Rye »), puis ceux à une bouteille près. Vous pouvez tenir plusieurs bars, le vôtre et celui d'un ami par exemple.

RECHERCHE
Cherchez par nom ou par ingrédient. Chaque résultat indique si le cocktail est faisable, ou ce qui manque. Vous pouvez aussi décrire ce qui vous tente: « comme un Negroni, mais plus léger ».

PRÉPARATION
Chaque étape occupe l'écran, avec ses doses, pour un verre ou plusieurs, en cl ou en oz. Les étapes au verre à mélange ou au shaker ont un minuteur. L'étape en cours s'affiche aussi sur l'écran verrouillé et dans la Dynamic Island: inutile de déverrouiller l'iPhone les mains mouillées.

VOS GOÛTS
Last Word cerne vos goûts d'après vos favoris et les cocktails que vous préparez, et vous en propose d'autres qui devraient vous plaire. L'app indique aussi la prochaine bouteille à acheter: celle qui ajoute le plus de cocktails à votre goût. Les bouteilles manquantes vont sur une liste de courses.

VOS RECETTES
Ajoutez à vos favoris les cocktails que vous aimez et prenez des notes. Faites une variante d'un classique pour garder votre version. Pour ajouter une recette, tapez-la, collez-la ou dictez-la avec vos mots, ou photographiez une carte de cocktails. Last Word la lit sur votre iPhone et remplit la fiche, qu'il ne vous reste qu'à vérifier.

PARTAGE
Envoyez une recette, ou tous vos favoris, sous forme de lien avec un aperçu. Vos amis qui ont l'app peuvent l'ajouter à leurs recettes. Les autres la lisent dans un navigateur.

SPOTLIGHT
Chaque recette est dans Spotlight. Cherchez un cocktail ou un ingrédient depuis l'écran d'accueil et ouvrez la recette de là.

Remplir une recette d'après une description, scanner une étagère et chercher avec vos propres mots fonctionnent au mieux sur un iPhone compatible avec Apple Intelligence.

Last Word s'adresse aux adultes en âge légal de consommer de l'alcool. L'abus d'alcool est dangereux pour la santé, à consommer avec modération.
```

## What's New

Comes from `CHANGELOG.fr.md`: `scripts/whats-new --lang fr <version>` prints the version's
section ready to paste. Keep it in step with `CHANGELOG.md`, one French line per English line
(the listing test checks that the sections and their line counts match).

## Category, URLs, ratings

As in [`app-store.md`](app-store.md): the categories, the URLs and the rating prompt are the same
for every language.
