// Upload validation and storage for shares. No Workers-only APIs here, so Node's test runner can
// import it directly (test/*.test.ts).

/** What the app uploads: the canonical payload, a text preview for the web page, a card image. */
export interface Upload {
  payload: SharePayload;
  preview: Preview;
  /** Base64 JPEG, 1200×630: the link preview image (og:image), rendered by the app. */
  card?: string;
}

/** The app's share format (RecipeKit `SharePayload`). The Worker only checks its envelope: the
 * app validates every field when it imports. */
export interface SharePayload {
  format: "bartendersdeal.share";
  version: number;
  kind: "recipe" | "book";
  recipes: unknown[];
  book?: { title: string; entries: string[] };
  /** The sender's display name, if they set one. A label, not an account. */
  sharedBy?: string;
  sharedAt: string;
}

export interface Section {
  heading: string;
  lines: string[];
  numbered?: boolean;
}

/** A recipe (or a book's title and list of drinks) as text. */
export interface RecipeText {
  title: string;
  subtitle: string;
  description: string;
  sections: Section[];
}

/** Display text for the web page, formatted by the app (amounts, units, step text). */
export interface Preview extends RecipeText {
  /** A book's drinks in full (#215). Missing in shares from older apps. */
  recipes?: RecipeText[];
}

/** What a share id points at in KV (`share:<id>`); the card is stored at `card:<id>`. */
export interface StoredShare {
  payload: SharePayload;
  preview: Preview;
  hasCard: boolean;
  createdAt: string;
}

export const limits = {
  uploadBytes: 1_500_000,
  payloadBytes: 512 * 1024,
  previewBytes: 512 * 1024,
  cardBytes: 800_000,
  shortText: 200,
  name: 40,
  longText: 2_000,
  sections: 12,
  lines: 400,
};

export class UploadError extends Error {}

function check(condition: unknown, message: string): asserts condition {
  if (!condition) throw new UploadError(message);
}

function isText(value: unknown, max: number): value is string {
  return typeof value === "string" && value.length <= max;
}

/** Checks a recipe's (or book's) text and keeps only the fields the page shows. */
function cleanText(text: RecipeText, missing: string): RecipeText {
  check(text && typeof text === "object", missing);
  check(isText(text.title, limits.shortText) && text.title.trim() !== "", "bad title");
  check(isText(text.subtitle, limits.shortText), "bad subtitle");
  check(isText(text.description, limits.longText), "bad description");
  check(Array.isArray(text.sections) && text.sections.length <= limits.sections, "bad sections");
  let lineCount = 0;
  for (const section of text.sections) {
    check(section && isText(section.heading, limits.shortText), "bad section heading");
    check(Array.isArray(section.lines) && section.lines.every((l) => isText(l, limits.longText)), "bad lines");
    lineCount += section.lines.length;
  }
  check(lineCount <= limits.lines, "too many lines");
  return {
    title: text.title,
    subtitle: text.subtitle,
    description: text.description,
    sections: text.sections.map((s) => ({ heading: s.heading, lines: s.lines, numbered: s.numbered === true })),
  };
}

/** Parses an upload body, or throws `UploadError` with a reason safe to return to the client. */
export function parseUpload(body: string): { share: Omit<StoredShare, "createdAt" | "hasCard">; card?: Uint8Array } {
  check(body.length <= limits.uploadBytes, "too large");
  let upload: Upload;
  try {
    upload = JSON.parse(body);
  } catch {
    throw new UploadError("not JSON");
  }
  check(upload && typeof upload === "object", "not an object");

  const { payload, preview } = upload;
  check(payload && typeof payload === "object", "missing payload");
  check(payload.format === "bartendersdeal.share", "unknown format");
  check(Number.isInteger(payload.version) && payload.version >= 1, "bad version");
  check(payload.kind === "recipe" || payload.kind === "book", "bad kind");
  check(Array.isArray(payload.recipes) && payload.recipes.length > 0, "no recipes");
  check(payload.kind !== "recipe" || payload.recipes.length === 1, "recipe share has one recipe");
  check(payload.kind !== "book" || (payload.book && Array.isArray(payload.book.entries)), "missing book");
  check(payload.sharedBy === undefined || payload.sharedBy === null || isText(payload.sharedBy, limits.name), "bad sharedBy");
  check(new TextEncoder().encode(JSON.stringify(payload)).length <= limits.payloadBytes, "payload too large");

  const cleanPreview: Preview = cleanText(preview, "missing preview");
  if (preview.recipes !== undefined && preview.recipes !== null) {
    check(payload.kind === "book" && Array.isArray(preview.recipes), "bad preview recipes");
    check(preview.recipes.length <= payload.recipes.length, "too many preview recipes");
    cleanPreview.recipes = preview.recipes.map((r) => cleanText(r, "bad preview recipe"));
  }
  check(new TextEncoder().encode(JSON.stringify(cleanPreview)).length <= limits.previewBytes, "preview too large");

  let card: Uint8Array | undefined;
  if (upload.card !== undefined) {
    check(typeof upload.card === "string", "bad card");
    try {
      card = Uint8Array.from(atob(upload.card), (c) => c.charCodeAt(0));
    } catch {
      throw new UploadError("card is not base64");
    }
    check(card.length <= limits.cardBytes, "card too large");
    check(card[0] === 0xff && card[1] === 0xd8 && card[2] === 0xff, "card is not a JPEG");
  }
  return { share: { payload, preview: cleanPreview }, card };
}

const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";

/** A short random share id: 8 characters from an alphabet without look-alikes (0/O, 1/l/I). */
export function newShareID(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(8));
  return Array.from(bytes, (b) => alphabet[b % alphabet.length]).join("");
}

export function isShareID(value: string): boolean {
  return /^[A-Za-z0-9]{8}$/.test(value);
}
