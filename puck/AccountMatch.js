function subsequence(word, text) {
  let i = 0;
  for (const c of text) if (c === word[i]) i++;
  return i === word.length;
}

function tier(word, name) {
  name = String(name || "").toLowerCase();
  if (name === word) return 3;
  if (name.startsWith(word)) return 2;
  return name[0] === word[0] && subsequence(word, name) ? 1 : 0;
}

function split(accounts, query) {
  const text = String(query || "").trim();
  const word = text.split(/\s+/)[0].toLowerCase();
  if (accounts.length < 2 || !word) return null;
  let best = 0;
  let picked = [];
  for (const a of accounts) {
    const t = tier(word, a.name);
    if (t > best) {
      best = t;
      picked = [a];
    } else if (t > 0 && t === best) {
      picked.push(a);
    }
  }
  return best > 0
    ? {
        accounts: picked,
        rest: text.slice(word.length).trim(),
      }
    : null;
}
