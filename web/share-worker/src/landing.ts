// The landing page (#215), in English at / and French at /fr/: the app in the order of its user journeys (docs/user-journeys.md), with
// the App Store screenshots (`scripts/site-assets`). Its copy follows the store listing
// (docs/store/app-store.md): when a feature goes or changes there, change it here too.
import { spiritPagesIn } from "./catalog.ts";
import { copy, localized, type Lang } from "./i18n.ts";
import { escape, getTheApp, render } from "./layout.ts";
import { appSchema, jsonLD, SITE } from "./seo.ts";

const styles = `
.hero h1 { font-size: clamp(56px, 18.4vw, 120px); line-height: .88; text-wrap: wrap; }
.hero .intro { display: grid; gap: 20px; margin: 24px 0 40px; }
.hero .intro > p:first-child { font-size: 20px; line-height: 1.45; max-width: 34em; margin: 0; }
/* The bar every glass and phone on the page stands on. */
.stands { border-bottom: 1px solid var(--line); }
.glasses img { width: 100%; }
.journey { padding-top: 72px; }
.journey h2, .more h2, .get h2 { font-size: clamp(42px, 11vw, 64px); line-height: .94; margin-bottom: 16px; }
.journey .copy p { max-width: 36em; }
.shots { display: flex; align-items: flex-start; gap: 16px; margin: 32px calc(var(--gutter) * -1) 0;
  padding: 0 var(--gutter); height: 470px; overflow: auto hidden; scroll-snap-type: x mandatory;
  scroll-padding: 0 var(--gutter); scrollbar-width: none; }
.shots::-webkit-scrollbar { display: none; }
.phone { flex: none; width: 270px; border: 7px solid #1f1e25; border-radius: 44px; overflow: hidden;
  background: #000; box-shadow: 0 0 0 1px #5a5764; margin-top: 1px; scroll-snap-align: start; }
.phone img { width: 100%; }
.lock { flex: none; width: 320px; border-radius: 24px; margin-top: 96px; scroll-snap-align: end;
  border: 1px solid #3a322b; }
.more { padding-top: 72px; }
.more dl { display: grid; gap: 28px 48px; margin: 24px 0 0; }
.more dt { font-weight: 600; }
.more dd { margin: 4px 0 0; color: var(--muted); max-width: 34em; }
.get { margin-top: 80px; }
.get .muted { margin: 16px 0 0; }
@media (min-width: 900px) {
  .top { min-height: 88px; }
  .hero h1 { font-size: min(14.2vw, 160px); max-width: 7.2em; }
  .hero .intro { grid-template-columns: 1fr auto; align-items: end; gap: 48px; margin: 32px 0 64px; }
  .journey { display: grid; grid-template-columns: 1fr 602px; gap: 56px; align-items: center; padding-top: 112px; }
  .shots { margin: 0; padding: 0 1px; height: 580px; gap: 32px; overflow: hidden; }
  .phone { width: 284px; border-radius: 50px; border-width: 8px; }
  .phone + .phone { margin-top: 72px; }
  .phone:only-child { margin-inline: auto; }
  .lock { width: 316px; margin-left: -32px; margin-top: 150px; }
  .more { padding-top: 112px; }
  .more dl { grid-template-columns: 1fr 1fr; }
  .get { margin-top: 112px; }
}
`;

const phone = (file: string, alt: string, eager = false) =>
  `<div class="phone"><img src="/screens/${file}.webp" width="660" height="1434" alt="${escape(alt)}"${eager ? "" : ' loading="lazy"'}></div>`;

const lock = (alt: string) =>
  `<img class="lock" src="/screens/lock-screen.webp" width="720" height="285" loading="lazy" alt="${escape(alt)}">`;

/** The landing page in a language: the layout here, the words in copy/<lang>.ts. */
export function landingPage(live: boolean, lang: Lang = "en"): string {
  const words = copy[lang].landing;
  const journeys = words.journeys.map(({ title, copy: text, shots }, i) => {
    const pictures = Object.entries(shots)
      .map(([file, alt], j) => (file === "lock-screen" ? lock(alt) : phone(file, alt, i === 0 && j === 0)))
      .join("");
    return `
<section class="wrap journey">
<div class="copy"><h2>${escape(title)}</h2>${text}</div>
<div class="shots stands" tabindex="0" role="group" aria-label="${escape(words.screenshots)}">${pictures}</div>
</section>`;
  });
  const shelf = spiritPagesIn(lang)
    .map((s) => `<a href="${localized(`/cocktails/${s.slug}`, lang)}">${escape(s.short)}</a>`)
    .join("");
  const body = `<main>
<section class="hero">
<div class="wrap">
<h1>${escape(words.heading)}</h1>
<div class="intro">
<p>${words.intro}</p>
${getTheApp(live, lang)}
</div>
</div>
<div class="glasses stands"><div class="wrap"><picture>
<source media="(min-width: 700px)" srcset="/drinks-wide.webp" width="3250" height="560">
<img src="/drinks.webp" width="1269" height="560" alt="${escape(words.glassesAlt)}" fetchpriority="high">
</picture></div></div>
</section>
${journeys.join("\n")}
<section class="wrap more">
<h2>${escape(words.recipesTitle)}</h2>
<p>${escape(words.recipesText)}</p>
<nav class="shelf" aria-label="${escape(copy[lang].cocktails.home)}"><a href="${localized("/cocktails", lang)}">${escape(words.allCocktails)}</a>${shelf}</nav>
</section>
<section class="wrap more">
<h2>${escape(words.goodToKnow)}</h2>
<dl>
${words.facts.map(({ dt, dd }) => `<div><dt>${escape(dt)}</dt>\n<dd>${dd}</dd></div>`).join("\n")}
</dl>
</section>
<section class="wrap get">
<h2>${escape(words.get)}</h2>
${getTheApp(live, lang)}
</section>
</main>`;
  return render(
    {
      lang,
      alternates: { en: "/", fr: localized("/", "fr") },
      title: words.title,
      description: words.description,
      path: localized("/", lang),
      social: { image: { url: `${SITE}/landing.jpg`, alt: words.socialAlt } },
      banner: {},
      schema: jsonLD(appSchema(live, lang)),
      action: `<a class="pill" href="${localized("/cocktails", lang)}">${escape(words.action)}</a>`,
      styles,
      body,
    },
    live,
  );
}
