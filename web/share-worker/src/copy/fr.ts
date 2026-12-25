// The site's French copy (#247), key for key with copy/en.ts. It follows docs/l10n/fr-style.md:
// vous, cl, no space before ":", a no-break space (`nb`) before "; ? !" and inside « », ASCII
// apostrophes, and the trade words French bartenders use (shaker, bitters, twist, top).
import type { Copy, LegalHelpers, SpiritCopy } from "./en.ts";

const nb = " ";

export const fr: Copy = {
  lang: "fr",
  name: "Français",
  locale: "fr-FR",

  layout: {
    badgeAlt: "Télécharger dans l'App Store",
    soon: "Bientôt sur l'App Store",
    footerLabel: "Last Word",
    footer: { cocktails: "Cocktails", about: "L'app", support: "Assistance", privacy: "Confidentialité", terms: "Conditions" },
    responsibly: "L'abus d'alcool est dangereux pour la santé. À consommer avec modération.",
    switchLabel: "Langue",
  },

  landing: {
    title: "Last Word: recettes de cocktails pour votre bar",
    description:
      "Last Word est une app de recettes de cocktails pour votre bar. Cochez les bouteilles que vous avez, voyez ce que vous pouvez préparer ce soir, puis suivez la recette pas à pas. Pour iPhone.",
    socialAlt: "Des cocktails avec votre bar: une rangée de verres tels que l'app les dessine",
    schemaDescription:
      "Une app de recettes de cocktails pour votre bar: cochez les bouteilles que vous avez, voyez ce que vous pouvez préparer ce soir, et suivez chaque recette pas à pas.",
    action: "Cocktails",
    heading: "Des cocktails avec votre bar",
    intro: `Last Word est une app de recettes de cocktails pour iPhone. Cochez les bouteilles que vous
avez: elle vous montre ce que vous pouvez préparer ce soir, puis vous guide étape par étape.`,
    glassesAlt: "Des cocktails tels que l'app les dessine: un Mojito, un Negroni, un Paper Plane et un Hurricane",
    screenshots: "Captures d'écran",
    journeys: [
      {
        title: `Que faire ce soir${nb}?`,
        copy: `<p>Choisissez vos bouteilles dans la liste, partez d'un kit de base ou photographiez votre
étagère. Last Word vous montre les cocktails que vous pouvez faire tout de suite, les plus proches
de vos goûts en premier.</p>
<p class="muted">Viennent ensuite ceux qu'un substitut rend possibles, puis ceux auxquels il ne
manque qu'une bouteille. Vous pouvez tenir plusieurs bars, le vôtre et celui d'un ami par exemple.</p>`,
        shots: {
          tonight: "L'écran Recettes: les cocktails qu'un bar permet, chacun avec sa méthode, son temps et son goût",
          bar: "L'écran Ingrédients: citrons verts, citrons, gin et vodka cochés",
        },
      },
      {
        title: "Cherchez par nom ou par ingrédient",
        copy: `<p>Chaque résultat indique si vous pouvez le préparer, ou ce qui manque. Vous pouvez aussi
décrire ce que vous cherchez: «${nb}comme un Negroni, mais plus léger${nb}».</p>
<p class="muted">Chaque classique a ses mesures exactes, en cl ou en oz, et son propre dessin.</p>`,
        shots: {
          search: "Résultats de recherche pour le citron vert, chaque cocktail indiquant ce qui manque",
          recipe: "La recette du Mojito: un dessin du verre, puis chaque ingrédient avec sa mesure",
        },
      },
      {
        title: "Préparez-le pas à pas",
        copy: `<p>Chaque étape occupe tout l'écran, avec ses mesures, pour un verre ou plusieurs. Les étapes
où l'on remue ou frappe ont un minuteur.</p>
<p class="muted">L'étape en cours s'affiche aussi sur l'écran verrouillé et dans la Dynamic Island:
inutile de déverrouiller votre iPhone les mains mouillées.</p>`,
        shots: {
          "make-it": "Étape 1 d'un Mojito en grands caractères: presser légèrement 6 brins de menthe avec le sucre et le jus de citron vert",
          "lock-screen": "La même étape sur l'écran verrouillé, avec un bouton pour la suivante",
        },
      },
      {
        title: "Des cocktails à votre goût",
        copy: `<p>Last Word apprend vos goûts à partir de vos favoris et des cocktails que vous préparez, et
vous en suggère d'autres qui devraient vous plaire.</p>
<p class="muted">L'app vous indique aussi quelle bouteille acheter ensuite: celle qui ajoute le plus de
cocktails à votre goût. Les bouteilles manquantes vont sur une liste de courses.</p>`,
        shots: { taste: "Vos goûts, du sucré au fruité, puis des cocktails qui devraient vous plaire" },
      },
      {
        title: "Vos recettes, et celles de vos amis",
        copy: `<p>Tapez, collez ou dictez une recette, photographiez une carte de cocktails ou importez-la
depuis un lien. Last Word la lit sur votre iPhone et remplit la fiche, qu'il ne vous reste qu'à
vérifier.</p>
<p class="muted">Envoyez une recette, ou tous vos favoris, sous forme de lien. Vos amis qui ont l'app
peuvent l'ajouter à leurs recettes${nb}; les autres la lisent dans leur navigateur.</p>`,
        shots: {
          menu: "Une nouvelle recette remplie à partir de la photo d'une carte, prête à vérifier",
          share: "Les favoris de Sam: cinq cocktails partagés, prêts à ajouter",
        },
      },
    ],
    recipesTitle: "Les recettes, ici aussi",
    recipesText: "Les classiques de l'app ont aussi leur page sur ce site, avec leurs mesures en cl et en oz.",
    allCocktails: "Tous les cocktails",
    goodToKnow: "Bon à savoir",
    facts: [
      {
        dt: "Ni compte, ni publicité, ni pistage",
        dd: `Vos bars, vos recettes et vos notes restent sur votre iPhone et dans votre propre iCloud. La
<a href="/fr/privacy">politique de confidentialité</a> dit ce qui en sort: une recette que vous
choisissez de partager.`,
      },
      {
        dt: "Compatible avec Spotlight",
        dd: "Cherchez un cocktail ou un ingrédient depuis l'écran d'accueil et ouvrez la recette directement.",
      },
      {
        dt: "Pour iPhone, sous iOS 26 ou ultérieur",
        dd: `Remplir une recette à partir d'une description, scanner une étagère et chercher avec vos propres
mots fonctionnent au mieux sur un iPhone doté d'Apple Intelligence.`,
      },
      {
        dt: "Réservé aux adultes en âge légal de boire",
        dd: "Les recettes et les dosages sont indicatifs. Connaissez vos limites.",
      },
    ],
    get: "Obtenir Last Word",
  },

  legal: {
    titles: { privacy: "Politique de confidentialité", support: "Assistance", terms: "Conditions d'utilisation" },
    descriptions: {
      privacy: "Ce que Last Word fait de vos données: elles restent sur votre iPhone et dans votre iCloud, sans pistage.",
      support: "De l'aide pour Last Word, l'app de cocktails pour iPhone, et comment nous écrire.",
      terms: "Les conditions d'utilisation de Last Word et de ses liens de partage.",
    },
    bodies: {
      privacy: (h: LegalHelpers) => `
<h1>Politique de confidentialité</h1>
<p class="mono">Dernière mise à jour le ${h.date}</p>
<div class="panel">
<p><strong>En bref:</strong> ni compte, ni publicité, ni mesure d'audience, ni pistage. Ce que vous
mettez dans Last Word reste sur votre iPhone et dans votre propre iCloud. La seule chose qui en sort
est une recette que vous choisissez de partager sous forme de lien. Si vous importez une recette
depuis une page web, votre iPhone ouvre cette page directement.</p>
</div>

<h2>Qui nous sommes</h2>
<p>Last Word est conçu par ${h.developer} («${nb}nous${nb}»). Pour toute question sur cette politique:
${h.mail("Confidentialité")}.</p>

<h2>Sur votre iPhone</h2>
<p>Vos bars, vos recettes, vos notes, vos favoris, votre liste de courses, les cocktails que vous
avez préparés et vos goûts sont enregistrés sur votre iPhone. Nous ne les recevons pas.</p>

<h3>Appareil photo et photos</h3>
<p>Quand vous scannez une carte ou une étagère, la photo est lue sur votre iPhone. Elle n'est pas
envoyée, et elle n'est conservée ni avec la recette ni avec le bar.</p>

<h3>Apple Intelligence</h3>
<p>Transformer une description en recette, nommer les bouteilles d'une étagère scannée et chercher
avec vos propres mots («${nb}quelque chose d'amer avec du gin${nb}») utilisent le modèle d'Apple sur
l'appareil. Ce texte est traité sur votre iPhone, et Last Word ne l'envoie ni à nous ni à Apple.</p>

<h2>iCloud</h2>
<p>Si vous êtes connecté à iCloud, vos recettes, vos bars, vos favoris et vos préférences se
synchronisent entre vos appareils dans votre propre espace iCloud privé. Nous ne pouvons pas le lire.
iCloud relève des conditions d'Apple${nb}; vous pouvez le désactiver pour Last Word dans Réglages ›
votre nom › iCloud.</p>

<h2>Liens de partage</h2>
<p>Quand vous appuyez sur Partager, l'app envoie ce que vous partagez à notre service de partage, pour
que toute personne à qui vous envoyez le lien puisse l'ouvrir:</p>
<ul>
<li>la recette, ou vos favoris avec leurs recettes (nom, ingrédients, méthode, description, goût${nb};
jamais vos notes),</li>
<li>votre nom de partage, si vous en avez choisi un,</li>
<li>la date du partage. Les images de la page sont dessinées à partir de la recette.</li>
</ul>
<p>Le tout est conservé sous un lien aléatoire chez Cloudflare, qui héberge le service. Toute personne
qui a le lien peut le voir, comme un lien vers une photo${nb}; sa page demande aux moteurs de recherche
de ne pas la référencer. Il n'est lié à aucun compte ni à aucun appareil, et il reste en ligne
jusqu'à ce que vous nous demandiez de le retirer: écrivez à ${h.mail("Retirer un lien de partage")}
en joignant le lien.</p>
<p>Le service utilise votre adresse IP pour limiter la fréquence des envois depuis un appareil, sans
la conserver. Cloudflare garde quelques jours des journaux de requêtes courants (adresse IP, heure,
page) pour faire fonctionner et sécuriser le service.</p>
<p>Quand vous ouvrez un lien de partage, l'app le télécharge depuis ce même service.</p>

<h2>Importer une recette depuis un lien</h2>
<p>Quand vous donnez à l'app le lien d'une recette, votre iPhone ouvre cette page directement sur son
site et lit la recette sur l'appareil. Rien ne passe par nous, et nous ne savons pas quelles pages vous
importez. Le site voit une visite ordinaire (votre adresse IP et la page), selon sa propre politique
de confidentialité. Quand vous partagez une page vers Last Word depuis Safari, l'app lit la page que
Safari a déjà chargée${nb}; cette copie reste sur votre iPhone et est supprimée dès que la recette
s'ouvre. La recette enregistrée garde l'adresse de la page comme source.</p>

<h2>Ce que nous ne faisons pas</h2>
<ul>
<li>Ni mesure d'audience, ni publicité, ni pistage, et aucun SDK tiers qui en fasse.</li>
<li>Nous ne vendons ni ne louons de données, et nous ne les croisons pas avec d'autres.</li>
<li>Pas de compte, donc rien à créer ni à supprimer.</li>
</ul>

<h2>Âge</h2>
<p>Last Word parle de boissons alcoolisées. L'app s'adresse aux adultes en âge légal de boire là où
ils vivent, et non aux enfants.</p>

<h2>Vos choix et vos droits</h2>
<p>Supprimer l'app supprime ce qui se trouve sur votre iPhone${nb}; les données iCloud se suppriment
dans Réglages › votre nom › iCloud › Gérer le stockage. Pour faire retirer un lien de partage, ou pour
toute demande concernant vos données (accès, rectification, effacement, au titre du RGPD, du CCPA ou
de lois similaires), écrivez à ${h.mail("Confidentialité")}. Nous répondons sous 30 jours.</p>

<h2>Modifications</h2>
<p>Si cette politique change, nous la mettrons à jour ici et changerons la date ci-dessus. Si un
changement touche à ce qui sort de votre iPhone, l'app vous le dira d'abord.</p>`,

      support: (h: LegalHelpers) => `
<h1>Assistance</h1>
<p class="lede">Quelque chose ne fonctionne pas, une recette vous semble fausse, ou vous avez une
idée${nb}? Écrivez à ${h.mail("Assistance Last Word")}.</p>
<p class="muted">Indiquez si possible le modèle de votre iPhone, la version d'iOS et celle de Last Word
(dans l'app: Ingrédients › À propos de Last Word, tout en bas).</p>

<h2>Questions</h2>
<h3>Comment sait-elle ce que je peux préparer${nb}?</h3>
<p>Grâce aux bouteilles que vous cochez dans Ingrédients (ou ajoutez avec un kit de base ou un scan
d'étagère). Un cocktail réalisable avec une bouteille proche indique le remplacement, par exemple
«${nb}⇆ Bourbon au lieu de rye${nb}».</p>

<h3>Se synchronise-t-elle entre mes appareils${nb}?</h3>
<p>Oui, par iCloud, si vous êtes connecté sur chaque appareil. Vos recettes, vos bars, vos favoris et
vos préférences vous suivent${nb}; rien ne passe par nos serveurs.</p>

<h3>Fonctionne-t-elle hors connexion${nb}?</h3>
<p>Entièrement, sauf pour envoyer et ouvrir des liens de partage, et importer une recette depuis un
lien.</p>

<h3>Comment retirer une recette que j'ai partagée${nb}?</h3>
<p>Écrivez à ${h.mail("Retirer un lien de partage")} en joignant le lien, et nous la retirerons. Les
liens de partage ne sont liés à aucun compte, nous ne savons donc pas qui les a créés${nb}; toute
personne qui a le lien peut en faire la demande.</p>

<h3>D'où viennent les recettes${nb}?</h3>
<p>Des cocktails officiels de l'International Bartenders Association, et de grands classiques. Les
dosages suivent la liste de l'IBA${nb}; descriptions et méthodes sont écrites pour Last Word. Vous pouvez
ajouter les vôtres, créer une variante de n'importe quel cocktail ou scanner une carte.</p>

<h3>«${nb}Décrire${nb}» a mis mon texte dans la description</h3>
<p>Transformer une description en recette fonctionne au mieux avec Apple Intelligence, sur un iPhone
compatible où Apple Intelligence est activé dans Réglages. Sans elle, Last Word remplit ce qu'il peut
et laisse le reste de votre texte dans la description.</p>

<h2>Confidentialité</h2>
<p>Voir la <a href="/fr/privacy">politique de confidentialité</a>. En bref: ni compte, ni pistage, et
vos données restent sur votre iPhone et dans votre iCloud.</p>`,

      terms: (h: LegalHelpers) => `
<h1>Conditions d'utilisation</h1>
<p class="mono">Dernière mise à jour le ${h.date}</p>
<p>Last Word vous est concédé sous le
<a href="https://www.apple.com/legal/internet-services/itunes/dev/stdeula/">contrat de licence
utilisateur final standard</a> d'Apple. Ces conditions y ajoutent quelques points sur l'alcool et les
liens de partage.</p>

<h2>Consommez avec modération</h2>
<p>Last Word s'adresse aux adultes en âge légal de boire là où ils vivent. Les recettes et les dosages
sont indicatifs${nb}; connaissez vos limites, ne conduisez jamais après avoir bu, et vérifiez les
ingrédients en cas d'allergie.</p>

<h2>Liens de partage</h2>
<ul>
<li>Une recette partagée est visible par toute personne qui a son lien. Ne partagez que ce que vous
acceptez de rendre public et que vous avez le droit de partager.</li>
<li>N'utilisez pas les liens de partage pour un contenu illégal, haineux ou sans rapport avec les
cocktails. Nous pouvons retirer tout lien de partage, par exemple s'il nous est signalé à
${h.mail("Signaler un lien de partage")}.</li>
<li>Le service est fourni en l'état, et les liens peuvent cesser de fonctionner s'il change.</li>
</ul>

<h2>Recettes</h2>
<p>Les dosages des cocktails officiels de l'IBA suivent la
<a href="https://iba-world.com/cocktails/all-cocktails/">liste de l'International Bartenders Association</a>.
Descriptions et méthodes sont écrites pour Last Word, qui n'est ni affilié à l'IBA ni approuvé par elle.</p>

<h2>Marques</h2>
<p>Les marques citées dans l'app appartiennent à leurs propriétaires. Last Word n'est ni affilié à
elles ni approuvé par elles.</p>

<h2>Contact</h2>
<p>${h.mail("Conditions")}</p>`,
    },
  },

  cocktails: {
    home: "Cocktails",
    breadcrumb: "Fil d'Ariane",
    bySpirit: "Par alcool",
    allCocktails: "Tous les cocktails",
    getTheApp: "Obtenir l'app",
    metric: "cl",
    measuresIn: "Mesures en",
    axes: { sweet: "Sucré", sour: "Acidulé", bitter: "Amer", boozy: "Fort", herbal: "Herbacé", fruity: "Fruité" },
    levels: ["pas du tout", "un peu", "moyennement", "beaucoup"],
    drawn: (name: string) => `${name}, dessiné dans son verre`,
    alsoCalled: (names: string) => `Aussi appelé ${names}`,
    technique: "Technique",
    glass: "Verre",
    ice: "Glace",
    servedUp: "Sans glace",
    time: "Temps",
    minutes: (n: number) => `${n} min`,
    ingredients: "Ingrédients",
    garnish: "Décoration",
    method: "Méthode",
    taste: "Goût",
    keepTitle: "Que pouvez-vous faire d'autre${nb}?",
    keepText: `Last Word est une app pour iPhone avec cette recette et toutes les autres. Cochez les bouteilles
que vous avez: elle vous montre les cocktails qu'elles permettent. <a href="/fr/">Voir comment ça marche</a>`,
    similar: "Cocktails proches",
    pageTitle: (name: string, alias?: string) => `${name}${alias ? ` (${alias})` : ""}: la recette · Last Word`,
    pageDescription: (summary: string, measures: string) => `${summary} Recette: ${measures}.`,
    socialTitle: (name: string) => `${name}: la recette`,
    yield: "1 verre",
    spiritTitle: (title: string) => `${title}: les recettes · Last Word`,
    lineupAlt: (title: string) => `${title}: une rangée de verres tels que l'app les dessine`,
    anotherBottle: "Une autre bouteille",
    groups: {
      Bitter: "Amers",
      Strong: "Forts",
      "Fresh and sour": "Frais et acidulés",
      Easygoing: "Légers",
      "On the sweet side": "Plutôt sucrés",
      "And a few more": "Et quelques autres",
    },
    indexTitle: "Recettes de cocktails classiques · Last Word",
    indexHeading: "Recettes de cocktails",
    indexDescription:
      "Les grands classiques du cocktail, avec leurs mesures exactes en cl et en oz, la méthode, le verre et un dessin de chacun.",
    indexAlt: "Recettes de cocktails: une rangée de verres tels que l'app les dessine",
    popular: "Les plus demandés",
    allDrinks: "Les recettes en français",
    allLead: "Chaque classique avec ses mesures exactes en cl et en oz, sa méthode et son propre dessin.",
    untranslated: `Nous traduisons les recettes au fur et à mesure. Les autres classiques sont pour l'instant
en anglais: <a href="/cocktails" hreflang="en">toutes les recettes</a>.`,
    spirits: {
      gin: {
        title: "Cocktails au gin",
        short: "Gin",
        intro:
          "Le gin apporte ses propres aromates et demande peu d'aide: citron et sucre pour un Tom Collins, vermouth pour un Martini, Campari pour un Negroni. Un London dry convient à presque tous ces cocktails.",
        description: "Recettes de cocktails au gin avec leurs mesures exactes en cl et en oz: Negroni, Gimlet, gin tonic et d'autres, classés par goût.",
      },
      rum: {
        title: "Cocktails au rhum",
        short: "Rhum",
        intro:
          "Le rhum blanc fait le Daiquiri et le Mojito. Les rhums vieux et ambrés apportent le caramel et les épices des punchs et des cocktails tiki, parfois plusieurs dans un même verre. Dans tous les cas, prévoyez des citrons verts.",
        description: "Recettes de cocktails au rhum avec leurs mesures exactes en cl et en oz: Daiquiri, Mojito et d'autres, classés par goût.",
      },
      whiskey: {
        title: "Cocktails au whisky",
        short: "Whisky",
        intro:
          "Le bourbon est le plus rond, le rye le plus épicé, et le scotch peut apporter de la fumée. À eux trois, ils font l'Old Fashioned, le Manhattan et le Rob Roy. Remplacez l'un par l'autre et vous obtenez un autre cocktail, souvent réussi.",
        description: "Recettes de cocktails au whisky avec leurs mesures exactes en cl et en oz: Old Fashioned, Manhattan, Whiskey Sour et d'autres, classés par goût.",
      },
      vodka: {
        title: "Cocktails à la vodka",
        short: "Vodka",
        intro:
          "La vodka s'efface, et ces cocktails ont le goût de ce qui l'accompagne: citron vert et gingembre dans un Moscow Mule, café dans un Espresso Martini, tomate et épices dans un Bloody Mary. Un jus frais compte plus qu'une bouteille chère.",
        description: "Recettes de cocktails à la vodka avec leurs mesures exactes en cl et en oz, classées par goût.",
      },
      tequila: {
        title: "Cocktails à la tequila et au mezcal",
        short: "Tequila et mezcal",
        intro:
          "Tequila, liqueur d'orange et citron vert font la Margarita, et plusieurs de ces cocktails en partent. Le mezcal est son cousin fumé. Pour l'un comme pour l'autre, cherchez la mention 100\u00A0% agave.",
        description: "Recettes de cocktails à la tequila et au mezcal avec leurs mesures exactes en cl et en oz: Margarita et d'autres.",
      },
      brandy: {
        title: "Cocktails au brandy",
        short: "Brandy",
        intro:
          "Le cognac est le choix habituel, dans un Sidecar, un Alexander ou un Sazerac. L'eau-de-vie de pomme fait le Jack Rose. Le pisco, eau-de-vie de raisin du Pérou et du Chili, fait le Pisco Sour.",
        description: "Recettes de cocktails au brandy, au cognac et au pisco avec leurs mesures exactes en cl et en oz, classées par goût.",
      },
      wine: {
        title: "Cocktails au champagne et au vin",
        short: "Champagne et vin",
        intro:
          "Un vin effervescent donne les cocktails les plus rapides de ce site: un Bellini, un Mimosa ou un Spritz se versent, sans shaker. Le xérès, le vermouth et le porto sont aussi des vins, et portent un cocktail sans alcool fort.",
        description: "Recettes de cocktails au champagne, au prosecco et au vin avec leurs mesures exactes en cl et en oz: Spritz et d'autres, classés par goût.",
      },
    } as Record<string, SpiritCopy>,
  },

  share: {
    sharedBy: (name: string) => `Partagé par ${name}`,
    sharedWithYou: "Partagé avec vous",
    ingredients: "Ingrédients",
    garnish: "Décoration",
    method: "Méthode",
    howToMakeIt: (lines: string) => `La recette: ${lines}.`,
    keep: (one: boolean) => `${one ? "Gardez-la" : "Gardez-les"} dans Last Word`,
    pitch: `Last Word est une app pour iPhone qui vous montre les cocktails que permettent vos propres
bouteilles, puis vous guide étape par étape. <a href="/fr/">Voir ce qu'elle fait</a>`,
    have: (link: string, one: boolean) =>
      `Vous avez l'app${nb}? <a href="${link}">Ouvrez ${one ? "cette recette" : "ces recettes"} dans Last Word</a> pour ${one ? "la" : "les"} garder.`,
    pageTitle: (title: string, one: boolean) => `${title} · ${one ? "Recette de cocktail · " : ""}Last Word`,
    openInApp: "Ouvrir dans l'app",
  },

  notFound: {
    title: "Rien dans ce verre",
    share:
      "Ce lien ne mène à aucune recette. Elle a peut-être été retirée, ou une partie de l'adresse s'est perdue en chemin. Demandez un nouveau lien à la personne qui vous l'a envoyé.",
    page: "Il n'y a pas de page à cette adresse. Si vous cherchiez un cocktail, il est peut-être dans la liste.",
    allCocktails: "Tous les cocktails",
    whatItDoes: "Voir ce que fait Last Word",
    pageTitle: "Page introuvable · Last Word",
  },
};
