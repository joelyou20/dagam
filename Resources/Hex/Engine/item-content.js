"use strict";
/* Definition-backed identity and supported behavior boundary for the active roster. */
const HexItemContent = (() => {
  const behaviors = new Map([["vanilla", "core"]]);
  let byBehavior = new Map();
  let installed = false;
  function declare(pack, keys) {
    for (const key of keys) {
      if (typeof key !== "string" || !key || behaviors.has(key))
        throw Error("Duplicate or invalid battle behavior: " + key);
      behaviors.set(key, pack);
    }
  }
  function install(definitions) {
    if (installed) throw Error("Item content is already installed");
    if (!Array.isArray(definitions) || !definitions.length) throw Error("Empty item catalog");
    const ids = new Set();
    const candidate = new Map();
    for (const card of definitions) {
      if (!card || typeof card.id !== "string" || ids.has(card.id))
        throw Error("Duplicate or invalid card ID");
      if (!behaviors.has(card.battle_behavior))
        throw Error("Unsupported battle behavior: " + card.battle_behavior + " (" + card.id + ")");
      ids.add(card.id);
      if (!candidate.has(card.battle_behavior)) candidate.set(card.battle_behavior, card.id);
    }
    byBehavior = candidate;
    installed = true;
  }
  function cardId(key) {
    return byBehavior.get(key);
  }
  function behavior(card) {
    return card ? hexDef(card)?.battle_behavior : undefined;
  }
  function has(card, key) {
    return card != null && behavior(card) === key;
  }
  return { declare, install, cardId, behavior, has };
})();
