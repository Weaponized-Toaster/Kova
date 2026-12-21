// Finds sensitive words. Used by kova.js, so the website and the submission robot block the same things.
// The words are in ROT13 so that nobody has to read them here. To add one, scramble it on any ROT13 website.
//   word    only that word, and with s or es after it
//   word*   also when it is part of a longer word, so only for letters that never appear in innocent ones
//   a_b     words in a row

const WORDS = {
  "sexual words": `frk frkl frkhny frkgvat cbea* uragnv* ahqr ahqvgl anxrq cravf intvan obbo gvgf gvggvrf gvggl qvpx qvpxurnq pbpx
    pbpxfhpxre chffl chffvrf oybjwbo* unaqwbo* znfgheong* betnfz* qvyqb* phz phzzvat phzfubg ubeal rebgvp rebgvpn srgvfu afsj
    encr encrq encvat encvfg zbyrfg* crqb crqbcuvyr* cnrqbcuvyr* ybyv ybyvpba vaprfg oqfz zvys baylsnaf* nany nahf fgevccre
    fgevc_pyho ubbxre cebfgvghg* frzra wvmm obare orfgvnyvgl wrex_bss fyhg* juber*`,
  "hateful words": `avttre avttn avtyrg snttbg* snt genaal genaavrf ergneq ergneqrq xvxr fcvp tbbx puvax jrgonpx enturnq gbjryurnq
    ornare anmv uvgyre* fjnfgvxn* fvrt_urvy xh_xyhk juvgr_fhcerznpl ubybpnhfg`,
  "strong swearing": "shpx* shx spx sipx fuvg fuvggl fuvggvat ohyyfuvg* ovgpu* nff nffubyr* qhzonff* onfgneq phag jnaxre gjng",
  "words about self-harm": "fhvpvqr* fhvpvqny xvyy_lbhefrys xlf frys_unez phg_lbhefrys unat_lbhefrys",
  "words about drugs": "pbpnvar urebva zrgu znevwhnan pnaanovf sragnaly xrgnzvar",
};

const rot13 = s => s.replace(/[a-z]/g, c => String.fromCharCode((c.charCodeAt(0) - 84) % 26 + 97));
const LOOKALIKES = { a: "4@", b: "8", e: "3", g: "9", i: "1!|", l: "1|", o: "0", s: "5$", t: "7+" };
const letter = (c, stars) => `[${c}${LOOKALIKES[c] ?? ""}${stars && "aeiou".includes(c) ? "*" : ""}]{1,3}`;
const compile = stars => Object.entries(WORDS).map(([kind, words]) => {
  const list = words.trim().split(/\s+/).map(w => {
    const part = w.endsWith("*"), spell = [...rot13(w.replace("*", ""))].map(c => c === "_" ? "[^a-z0-9]{0,3}" : letter(c, stars)).join("");
    return part ? spell : `(?<![a-z])${spell}(?:e?s)?(?![a-z])`;
  });
  return [kind, new RegExp(list.join("|"), "g")];
});
const STRICT = compile(true), NORMAL = compile(false);

// Other alphabets' letters that look like ours.
const TWINS = Object.fromEntries("аaеeоoрpсcхxуyіiкkѕsαaοoεeιiκkνvυu".match(/../gu).map(p => [...p]));

/**
 * Returns [{ kind, line }] for the sensitive words in some text. strict is for text that everyone sees, such as titles:
 * it also catches words with most letters swapped for digits or stars, which in code are usually just numbers and sums.
 */
export function sensitive(text, strict = false) {
  text = text.normalize("NFKD").replace(/[\u0300-\u036f\u00ad\u200b-\u200f\u2060\ufeff]/g, "").replace(/[^\x00-\x7f]/g, c => TWINS[c.toLowerCase()] ?? c)
    .replace(/[A-Za-z0-9+\/=]{60,}/g, " ")  // packed data, not words
    .replace(/(\S)\1{2,}/g, "$1$1");        // looong words
  const apart = /(?<![A-Za-z0-9])[A-Za-z0-9@$!](?:[ ._-]{1,2}[A-Za-z0-9@$!](?![A-Za-z0-9])){3,}/g; // s p a c e d words
  const found = [];
  for (const t of [text, text.replace(/([a-z])([A-Z])/g, "$1 $2"), text.replace(apart, m => m.replace(/[ ._-]/g, ""))]) {
    for (const [kind, words] of strict ? STRICT : NORMAL) {
      for (const m of t.toLowerCase().matchAll(words)) {
        const real = m[0].replace(/[^a-z]/g, "").length;
        if (!real || (!strict && real * 2 < m[0].length)) continue;
        const line = t.slice(0, m.index).split("\n").length;
        if (!found.some(f => f.kind === kind && f.line === line)) found.push({ kind, line });
      }
    }
  }
  return found;
}
