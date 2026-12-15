export const maxClientNameWords = 200;
export const maxSearchWordLength = 15;

const arabicDiacriticsAndTatweel = /[\u064B-\u065F\u0670\u0640]/g;
const alefWithHamzaOrMadda = /[\u0622\u0623\u0625]/g;
const plainAlef = '\u0627';
const taMarbuta = /\u0629/g;
const ha = '\u0647';
const alefMaqsura = /\u0649/g;
const ya = '\u064A';
const whitespaceRun = /\s+/g;
const wordSeparators = /[\s\-.,'/()_\u060C\u2019]+/;
const arabicDefiniteArticle = '\u0627\u0644';
const latinArticles = ['el', 'al'];

export function clientNameSearchKey(clientName) {
  return clientName
    .replace(arabicDiacriticsAndTatweel, '')
    .replace(alefWithHamzaOrMadda, plainAlef)
    .replace(taMarbuta, ha)
    .replace(alefMaqsura, ya)
    .toLowerCase()
    .replace(whitespaceRun, ' ')
    .trim();
}

export function searchWordsOf(text) {
  return clientNameSearchKey(text)
    .split(wordSeparators)
    .filter((word) => word.length > 0)
    .map((word) => word.substring(0, maxSearchWordLength));
}

export function clientNameWords(clientName) {
  const words = new Set();
  for (const word of searchWordsOf(clientName)) {
    for (const prefix of prefixesOf(word)) words.add(prefix);
    const withoutArticle = withoutLeadingArticle(word);
    if (withoutArticle !== null) {
      for (const prefix of prefixesOf(withoutArticle)) words.add(prefix);
    }
  }
  return [...words].slice(0, maxClientNameWords);
}

function prefixesOf(word) {
  const prefixes = [];
  for (let length = 1; length <= word.length; length++) {
    prefixes.push(word.substring(0, length));
  }
  return prefixes;
}

function withoutLeadingArticle(word) {
  if (word.startsWith(arabicDefiniteArticle) && word.length >= 4) {
    return word.substring(arabicDefiniteArticle.length);
  }
  for (const article of latinArticles) {
    if (word.startsWith(article) && word.length >= article.length + 3) {
      return word.substring(article.length);
    }
  }
  return null;
}
