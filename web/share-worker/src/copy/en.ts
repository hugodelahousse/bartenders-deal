// The site's English copy (#247). copy/fr.ts has the same keys in French, in the same order, so
// the two read side by side. Text here is plain unless a key says HTML; plain text is escaped
// where it's used, HTML goes in as written.

/** What a legal page's text needs from the page. */
export interface LegalHelpers {
  /** A mailto link to the support address, with a subject. HTML. */
  mail: (subject?: string) => string;
  /** When the policy and terms last changed, in this language. */
  date: string;
  /** Who runs the app: the policy's "we". Escaped. */
  developer: string;
}

export interface SpiritCopy {
  /** "Gin cocktails" */
  title: string;
  /** "Gin" */
  short: string;
  intro: string;
  /** The search description. */
  description: string;
}

/** The plain words a share page or a cocktail page wraps around a recipe. */
export const en = {
  lang: "en" as const,
  /** The language's name in itself, for the switch on pages in the other language. */
  name: "English",
  locale: "en-US",

  layout: {
    badgeAlt: "Download on the App Store",
    soon: "Coming soon to the App Store",
    footerLabel: "Last Word",
    footer: { cocktails: "Cocktails", about: "About the app", support: "Support", privacy: "Privacy", terms: "Terms" },
    responsibly: "Please drink responsibly.",
    /** The link to this page in the other language, read in that language. */
    switchLabel: "Language",
  },

  landing: {
    title: "Last Word: Cocktail Recipes for Your Home Bar",
    description:
      "Last Word is a cocktail recipe app for your home bar. Tick the bottles you own, see which drinks you can make tonight, then make one a step at a time. For iPhone.",
    socialAlt: "Make drinks from your home bar: a row of cocktails as the app draws them",
    schemaDescription:
      "A cocktail recipe app for your home bar: tick the bottles you own, see which drinks you can make tonight, and make them a step at a time.",
    action: "Cocktails",
    heading: "Make drinks from your home bar",
    /** HTML */
    intro: `Last Word is a cocktail recipe app for iPhone. Tick the bottles you own and it lists the drinks
you can make tonight, then shows the recipe one step at a time.`,
    glassesAlt: "Cocktails as the app draws them: a Mojito, a Negroni, a Paper Plane and a Hurricane",
    screenshots: "Screenshots",
    /** Each: a title, then HTML paragraphs, then the screenshots' descriptions by file. */
    journeys: [
      {
        title: "What can I make tonight?",
        copy: `<p>Pick bottles from the list, add a starter kit, or scan your shelf with the camera. Last Word
lists the drinks you can make now, closest to your taste first.</p>
<p class="muted">Below those are the drinks a substitute covers, then the ones that are one bottle
away. You can keep more than one bar, say your own and a friend’s.</p>`,
        shots: {
          tonight: "The Recipes screen: the drinks a home bar can make, each with its method, time and taste",
          bar: "The Ingredients screen: limes, lemons, gin and vodka ticked as owned",
        } as Record<string, string>,
      },
      {
        title: "Search by name or ingredient",
        copy: `<p>Each result says whether you can make it, or what’s missing. You can also describe what you
want: “like a Negroni, but lighter”.</p>
<p class="muted">Every classic has exact measures, in ml or oz, and its own drawing.</p>`,
        shots: {
          search: "Search results for lime, each drink saying what’s missing to make it",
          recipe: "The Mojito recipe: a drawing of the drink, then each ingredient with its measure",
        } as Record<string, string>,
      },
      {
        title: "Learn how to make it",
        copy: `<p>Each step fills the screen and includes its measures, for one drink or several. Steps where
you stir or shake have a timer.</p>
<p class="muted">The current step also shows on your Lock Screen and in the Dynamic Island, so you
don’t have to unlock your phone with wet hands.</p>`,
        shots: {
          "make-it": "Step 1 of a Mojito in large type: lightly press 6 mint sprigs with 2 tsp sugar and 20 ml lime juice",
          "lock-screen": "The same step on the Lock Screen, with a button for the next one",
        } as Record<string, string>,
      },
      {
        title: "Drinks you’d like",
        copy: `<p>Last Word works out your taste from your favorites and the drinks you make, and suggests
others you’d probably like.</p>
<p class="muted">It also shows which bottle to buy next: the one that adds the most drinks you’d
like. Missing bottles go on a shopping list.</p>`,
        shots: { taste: "Your taste from sweet to fruity, then drinks you’d like" } as Record<string, string>,
      },
      {
        title: "Your recipes, and your friends’",
        copy: `<p>Type, paste or dictate a recipe, photograph a cocktail menu, or import one from a link. Last
Word reads it on your iPhone and fills in the recipe for you to check.</p>
<p class="muted">Send a recipe, or all your favorites, as a link. Friends with the app can add it
to their recipes. Anyone else can read it in a browser.</p>`,
        shots: {
          menu: "A new recipe filled in from a menu photo, ready to check",
          share: "Sam’s favorites, five shared cocktails ready to add",
        } as Record<string, string>,
      },
    ],
    recipesTitle: "Read the recipes here",
    recipesText: "Every classic in the app also has a page on this site, with its measures in ml and oz.",
    allCocktails: "All cocktails",
    goodToKnow: "Good to know",
    /** dd is HTML. */
    facts: [
      {
        dt: "No accounts, no ads, no tracking",
        dd: `Your bars, recipes and notes stay on your iPhone and in your own iCloud. The
<a href="/privacy">privacy policy</a> says what leaves it: a recipe you choose to share.`,
      },
      {
        dt: "Works with Spotlight",
        dd: "Search for a cocktail or an ingredient on your Home Screen and open the recipe from there.",
      },
      {
        dt: "For iPhone, on iOS 26 or later",
        dd: `Filling in a recipe from a description, scanning a shelf and searching in your own words work
best on an iPhone with Apple Intelligence.`,
      },
      { dt: "For adults of legal drinking age", dd: "Recipes and strengths are guides. Know your limits." },
    ],
    get: "Get Last Word",
  },

  legal: {
    titles: { privacy: "Privacy Policy", support: "Support", terms: "Terms of Use" },
    descriptions: {
      privacy: "How Last Word handles your data: on your iPhone and in your iCloud, no tracking.",
      support: "Help with Last Word, the iPhone cocktail app, and how to reach us.",
      terms: "The terms for using Last Word and its share links.",
    },
    /** HTML, one function per page. */
    bodies: {
    privacy: (h) => `
<h1>Privacy Policy</h1>
<p class="mono">Last updated ${h.date}</p>
<div class="panel">
<p><strong>In short:</strong> no accounts, no ads, no analytics, no tracking. What you put in Last
Word stays on your iPhone and in your own iCloud. The one thing that leaves is a recipe you choose
to share as a link. If you import a recipe from a web page, your iPhone opens that page directly.</p>
</div>

<h2>Who we are</h2>
<p>Last Word is made by ${h.developer} ("we"). Questions about this policy: ${h.mail("Privacy")}.</p>

<h2>On your iPhone</h2>
<p>Your bars, recipes, notes, favorites, shopping list, the drinks you've made and your taste
are stored on your iPhone. We don't receive them.</p>

<h3>Camera and photos</h3>
<p>When you scan a menu or a shelf, the photo is read on your iPhone. It isn't uploaded, and it
isn't kept with the recipe or the bar.</p>

<h3>Apple Intelligence</h3>
<p>Turning a description into a recipe, naming the bottles on a scanned shelf, and
plain-language search ("something bitter with gin") use Apple's on-device model. That text is processed on your
iPhone and isn't sent to us or to Apple by Last Word.</p>

<h2>iCloud</h2>
<p>If you're signed in to iCloud, your recipes, bars, favorites and preferences sync between your
devices through your own private iCloud storage. We can't read it. Apple's terms cover iCloud;
you can turn it off for Last Word in Settings › your name › iCloud.</p>

<h2>Share links</h2>
<p>When you tap Share, the app uploads what you're sharing to our share service, so anyone you
send the link to can open it:</p>
<ul>
<li>the recipe, or your favorites with their recipes (name, ingredients, method, description,
taste; never your notes),</li>
<li>your sharing name, if you set one,</li>
<li>the date you shared it. The pictures on the page are drawn from the recipe.</li>
</ul>
<p>It's stored under a random link on Cloudflare, which hosts the service. Anyone with the link
can see it, like a photo link; its page asks search engines not to list it. It isn't tied to an account or a device, and it stays until you
ask us to remove it: email ${h.mail("Remove a share link")} with the link.</p>
<p>The service uses your IP address to limit how often a device can upload, and doesn't store it.
Cloudflare keeps routine request logs (IP address, time, page) for a few days to run and secure
the service.</p>
<p>When you open a share link, the app downloads it from the same service.</p>

<h2>Importing a recipe from a link</h2>
<p>When you give the app a link to a recipe, your iPhone opens that page directly from its site
and reads the recipe on the device. Nothing goes through us, and we don't learn which pages you
import. The site sees an ordinary visit (your IP address and the page), under its own privacy
policy. When you share a page to Last Word from Safari, the app reads the page Safari already
loaded; that copy stays on your iPhone and is deleted once the recipe opens. The recipe you save
keeps the page's address as its source.</p>

<h2>What we don't do</h2>
<ul>
<li>No analytics, advertising or tracking, and no third-party SDKs that do them.</li>
<li>We don't sell or rent data, and we don't combine it with data from elsewhere.</li>
<li>No accounts, so there's nothing to sign up for or delete.</li>
</ul>

<h2>Age</h2>
<p>Last Word is about alcoholic drinks. It's for adults of legal drinking age where they live and
isn't directed at children.</p>

<h2>Your choices and rights</h2>
<p>Deleting the app deletes what's on your iPhone; iCloud data can be deleted in Settings ›
your name › iCloud › Manage Storage. To have a share link removed, or for any request about your
data (access, correction, deletion, under the GDPR, CCPA or similar laws), email
${h.mail("Privacy")}. We answer within 30 days.</p>

<h2>Changes</h2>
<p>If this policy changes, we'll update it here and change the date above. If a change affects
what leaves your iPhone, the app will say so first.</p>`,

    support: (h) => `
<h1>Support</h1>
<p class="lede">Something not working, a recipe that looks wrong, or an idea? Email
${h.mail("Last Word support")}.</p>
<p class="muted">It helps to include your iPhone model, iOS version and Last Word's version (in
the app: Ingredients › About Last Word, at the bottom).</p>

<h2>Questions</h2>
<h3>How does it know what I can make?</h3>
<p>From the bottles you mark in Ingredients (or add with a starter kit or a shelf scan). A drink
you can make with something close shows the swap, like "⇆ Bourbon for rye whiskey".</p>

<h3>Does it sync between my devices?</h3>
<p>Yes, through iCloud, if you're signed in on each device. Your recipes, bars, favorites and
preferences follow you; nothing goes through our servers.</p>

<h3>Does it work offline?</h3>
<p>Everything except sending and opening share links, and importing a recipe from a link.</p>

<h3>How do I remove a recipe I shared?</h3>
<p>Email ${h.mail("Remove a share link")} with the link and we'll take it down. Share links aren't
tied to an account, so we can't tell who made one; whoever has the link can ask.</p>

<h3>Where do the recipes come from?</h3>
<p>The International Bartenders Association's official cocktails, plus well-known classics. The
specs follow the IBA list; descriptions and methods are written for Last Word. You can add your
own, remix any drink, or scan a menu.</p>

<h3>"Describe it" put my text in the description</h3>
<p>Turning a description into a recipe works best with Apple Intelligence, on an iPhone that
supports it with Apple Intelligence turned on in Settings. Without it, Last Word fills in what it can and leaves the rest of your text in the description.</p>

<h2>Privacy</h2>
<p>See the <a href="/privacy">privacy policy</a>. In short: no accounts, no tracking, and your
data stays on your iPhone and in your iCloud.</p>`,

    terms: (h) => `
<h1>Terms of Use</h1>
<p class="mono">Last updated ${h.date}</p>
<p>Last Word is licensed to you under Apple's
<a href="https://www.apple.com/legal/internet-services/itunes/dev/stdeula/">standard end user
license agreement</a>. These terms add a few things about drinks and share links.</p>

<h2>Drink responsibly</h2>
<p>Last Word is for adults of legal drinking age where they live. Recipes and strengths are
guides; know your limits, never drink and drive, and check ingredients for allergies.</p>

<h2>Share links</h2>
<ul>
<li>A shared recipe is visible to anyone with its link. Only share what you're happy to make
public and have the right to share.</li>
<li>Don't use share links for anything unlawful, hateful or unrelated to drinks. We may remove any
share link, for example when it's reported to ${h.mail("Report a share link")}.</li>
<li>The service is provided as is, and links may stop working if it changes.</li>
</ul>

<h2>Recipes</h2>
<p>Specs for the IBA official cocktails follow the
<a href="https://iba-world.com/cocktails/all-cocktails/">International Bartenders Association's list</a>.
Descriptions and methods are written for Last Word, which isn't affiliated with or endorsed by the IBA.</p>

<h2>Brands</h2>
<p>Brand names mentioned in the app belong to their owners. Last Word isn't affiliated with or
endorsed by them.</p>

<h2>Contact</h2>
<p>${h.mail("Terms")}</p>`,
    } as Record<"privacy" | "support" | "terms", (h: LegalHelpers) => string>,
  },

  cocktails: {
    home: "Cocktails",
    breadcrumb: "Breadcrumb",
    bySpirit: "By spirit",
    allCocktails: "All cocktails",
    getTheApp: "Get the app",
    /** The metric unit's name on the ml/oz switch. */
    metric: "ml",
    measuresIn: "Measures in",
    axes: { sweet: "Sweet", sour: "Sour", bitter: "Bitter", boozy: "Boozy", herbal: "Herbal", fruity: "Fruity" } as Record<string, string>,
    levels: ["none", "a little", "some", "a lot"],
    drawn: (name: string) => `${name}, drawn in its glass`,
    alsoCalled: (names: string) => `Also called ${names}`,
    technique: "Technique",
    glass: "Glass",
    ice: "Ice",
    servedUp: "None, served up",
    time: "Time",
    minutes: (n: number) => `${n} min`,
    ingredients: "Ingredients",
    garnish: "Garnish",
    method: "Method",
    taste: "Taste",
    keepTitle: "What else can you make?",
    /** HTML */
    keepText: `Last Word is an iPhone app with this recipe and the rest. Tick the bottles you own and it lists
the drinks they make. <a href="/">See how it works</a>`,
    similar: "Similar drinks",
    pageTitle: (name: string, alias?: string) => `${name}${alias ? ` (${alias})` : ""} Recipe · Last Word`,
    pageDescription: (summary: string, measures: string) => `${summary} Recipe: ${measures}.`,
    socialTitle: (name: string) => `${name} recipe`,
    yield: "1 drink",
    spiritTitle: (title: string) => `${title}: Recipes · Last Word`,
    lineupAlt: (title: string) => `${title}: a row of them as the app draws them`,
    anotherBottle: "Another bottle",
    /** A spirit page's groups, by their English names (catalog.ts). */
    groups: {
      Bitter: "Bitter",
      Strong: "Strong",
      "Fresh and sour": "Fresh and sour",
      Easygoing: "Easygoing",
      "On the sweet side": "On the sweet side",
      "And a few more": "And a few more",
    } as Record<string, string>,
    indexTitle: "Classic Cocktail Recipes · Last Word",
    indexHeading: "Cocktail recipes",
    indexDescription:
      "Classic cocktail recipes with exact measures in ml and oz, the method, the glass and a drawing of each drink. Search by name, ingredient or taste.",
    indexAlt: "Cocktail recipes: a row of drinks as the app draws them",
    popular: "Popular drinks",
    allDrinks: "All drinks",
    allLead: "The classics, each with exact measures in ml and oz, the method and its own drawing.",
    /** Only where some recipes aren't in this language yet: a note and the link to the others. HTML. */
    untranslated: "",
    spirits: {
      gin: {
        title: "Gin cocktails",
        short: "Gin",
        intro:
          "Gin brings its own botanicals, so it needs little help: lemon and sugar for a Tom Collins, vermouth for a Martini, Campari for a Negroni. A London dry suits nearly every drink here.",
        description: "Gin cocktail recipes with exact measures in ml and oz: the Negroni, Dry Martini, Tom Collins, Gimlet and more, sorted by taste.",
      },
      rum: {
        title: "Rum cocktails",
        short: "Rum",
        intro:
          "White rum makes a Daiquiri or a Mojito. Aged and dark rums bring the caramel and spice that punches and tiki drinks are built on, sometimes several in one glass. Buy limes either way.",
        description: "Rum cocktail recipes with exact measures in ml and oz: the Daiquiri, Mojito, Mai Tai, Piña Colada and more, sorted by taste.",
      },
      whiskey: {
        title: "Whiskey cocktails",
        short: "Whiskey",
        intro:
          "Bourbon is the sweeter one, rye is spicier, and Scotch can bring smoke. Between them they make the Old Fashioned, the Manhattan and the Rob Roy. Swap one for another and you get a different drink, often a good one.",
        description: "Whiskey cocktail recipes with exact measures in ml and oz: the Old Fashioned, Manhattan, Whiskey Sour, Boulevardier and more, sorted by taste.",
      },
      vodka: {
        title: "Vodka cocktails",
        short: "Vodka",
        intro:
          "Vodka stays out of the way, so these taste of what goes with it: lime and ginger in a Moscow Mule, coffee in an Espresso Martini, tomato and spice in a Bloody Mary. Fresh juice matters more than an expensive bottle.",
        description: "Vodka cocktail recipes with exact measures in ml and oz: the Espresso Martini, Moscow Mule, Cosmopolitan, Bloody Mary and more, sorted by taste.",
      },
      tequila: {
        title: "Tequila and mezcal cocktails",
        short: "Tequila and mezcal",
        intro:
          "Tequila, orange liqueur and lime make a Margarita, and several of these drinks start from there. Mezcal is the smoky relative. Look for 100% agave on the label of either.",
        description: "Tequila and mezcal cocktail recipes with exact measures in ml and oz: the Margarita, Paloma, Tequila Sunrise, Naked and Famous and more.",
      },
      brandy: {
        title: "Brandy cocktails",
        short: "Brandy",
        intro:
          "Cognac is the usual choice, in a Sidecar, an Alexander or a Sazerac. Apple brandy makes a Jack Rose. Pisco, the grape brandy of Peru and Chile, makes the Pisco Sour.",
        description: "Brandy, Cognac and pisco cocktail recipes with exact measures in ml and oz: the Sidecar, Sazerac, Pisco Sour, Alexander and more, sorted by taste.",
      },
      wine: {
        title: "Champagne and wine cocktails",
        short: "Champagne and wine",
        intro:
          "Something sparkling makes the quickest drinks on this site: a Bellini, a Mimosa or a Spritz is poured, not shaken. Sherry, vermouth and port are wines too, and carry a drink without a strong spirit.",
        description: "Champagne, Prosecco and wine cocktail recipes with exact measures in ml and oz: the Spritz, Mimosa, Bellini, Sangria and more, sorted by taste.",
      },
    } as Record<string, SpiritCopy>,
  },

  share: {
    sharedBy: (name: string) => `Shared by ${name}`,
    sharedWithYou: "Shared with you",
    ingredients: "Ingredients",
    garnish: "Garnish",
    method: "Method",
    howToMakeIt: (lines: string) => `How to make it: ${lines}.`,
    keep: (one: boolean) => `Keep ${one ? "it" : "them"} in Last Word`,
    /** HTML */
    pitch: `Last Word is an iPhone app that shows which drinks your own bottles make, then walks you through
them a step at a time. <a href="/">See what it does</a>`,
    /** HTML: the link to open the share in the app. */
    have: (link: string, one: boolean) =>
      `Have the app? <a href="${link}">Open ${one ? "this recipe" : "these recipes"} in Last Word</a> to save ${one ? "it" : "them"}.`,
    pageTitle: (title: string, one: boolean) => `${title} · ${one ? "Cocktail recipe · " : ""}Last Word`,
    openInApp: "Open in app",
  },

  notFound: {
    title: "Nothing in this glass",
    share:
      "This link doesn’t lead to a recipe. It may have been removed, or part of the address got lost on the way. Ask whoever sent it for a new link.",
    page: "There’s no page at this address. If you were after a drink, it may be in the list.",
    allCocktails: "All cocktails",
    whatItDoes: "See what Last Word does",
    pageTitle: "Not found · Last Word",
  },
};

export type Copy = Omit<typeof en, "lang"> & { lang: "en" | "fr" };
