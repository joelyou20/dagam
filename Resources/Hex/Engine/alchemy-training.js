"use strict";
/* Item-card rules are installed only in the active meadow table. */
globalThis.HexAlchemy = (() => {
  const id = (key) => HexItemContent.cardId(key);
  HexItemContent.declare("alchemy-training", [
    "rock",
    "carrot",
    "flower",
    "lily",
    "carp",
    "sturgeon",
    "birch",
    "oak",
    "squirrel",
    "carrot-seeds",
    "wheat",
    "wheat-seeds",
    "crate",
    "bed",
    "mattock",
    "soil",
    "pressure-plate",
    "worm",
    "butterfly",
    "lily-sprite",
    "crow",
  ]);
  const ids = [];
  const active = (g) => !!g.context?.alchemy;
  const job = (owner, op, extra = {}) => ({ kind: "item", owner, op, ...extra });

  const sleepRemaining = (g, c) =>
    Math.max(0, Math.min(2, (c.itemSleep?.until ?? -1) - g.players[c.owner].turns + 1));
  const otherFriendlyFlowers = (g, source) =>
    g.players[source.owner].board.filter(
      (unit) => unit && unit.uid !== source.uid && hexHasType(unit, "Flower"),
    ).length;
  const unitChoices = (g, owner, op, amount, source) =>
    hexAll(g)
      .filter(hexSpellTargetable)
      .map((target) => ({
        label: hexName(target),
        task: job(owner, op, { target: target.uid, amount, visualSource: hexVisualCard(source) }),
      }));
  function clean(g, c, heal = true) {
    for (const key of [
      "stunUntil",
      "burn",
      "scars",
      "zeroAttackUntil",
      "noShieldUntil",
      "enraptureDue",
      "sacrificeAtEnd",
      "itemSleep",
    ])
      delete c[key];
    c.mods = (c.mods || []).filter((m) => !(m.attack < 0 || m.maxHp < 0));
    c.attackBonus = Math.max(0, c.attackBonus || 0);
    hexRefresh(g);
    if (heal) hexHeal(g, c, hexStats(g, c).maxHp);
  }
  function plates(g) {
    if (!active(g) || g.itemResolvingPlate || !g.itemPlates) return;
    const previous = g.itemPositions || {};
    const positions = {};
    const hits = [];
    for (const c of hexAll(g)) {
      const position = c.owner + "/" + c.slot;
      positions[c.uid] = position;
      const plate = g.itemPlates[c.owner]?.[c.slot];
      if (plate && previous[c.uid] !== position)
        hits.push({ target: c.uid, amount: 10, source: plate.source, special: true });
    }
    g.itemPositions = positions;
    if (hits.length) {
      g.itemResolvingPlate = true;
      try {
        hexDamage(g, hits);
      } finally {
        delete g.itemResolvingPlate;
      }
    }
  }
  function install(definitions, starter) {
    HexItemContent.install(definitions);
    ids.push(...definitions.map((card) => card.id));
    const cards = definitions.map((c) => ({
      ...c,
      display_type: c.card_type,
      number: 1000 + c.number,
      card_type:
        c.card_type === "Unit"
          ? "Creature"
          : ["Gear", "Trinket"].includes(c.card_type)
            ? "Item"
            : c.card_type,
      subtype:
        c.card_type === "Gear" ? "Equipment" : c.card_type === "Trinket" ? "Artifact" : c.subtype,
      types: c.unit_types || [],
      keywords: c.keywords || [],
    }));
    for (const card of cards) HEX_CARD[card.id] = card;
    const enemy = [
      "lily",
      "carp",
      "sturgeon",
      "squirrel",
      "crate",
      "worm",
      "butterfly",
      "lily-sprite",
      "flower",
      "mattock",
    ].flatMap((n) => [id(n), id(n)]);

    HexRuleHooks.register("alchemy-training", "hexTypeLabel", 10, function (next, card) {
      return ids.includes(typeof card === "string" ? card : card?.id)
        ? hexDef(card).display_type +
            (hexType(card, "Creature") ? " · " + hexTypes(card).join(" · ") : "")
        : next(card);
    });
    HexRuleHooks.register("alchemy-training", "hexStats", 10, function (next, g, c, skip = false) {
      const result = next(g, c, skip);
      if (!active(g)) return result;
      const own = g.players[c.owner];
      // Item modifiers are summed before clamping, so debuffs also cancel Gear and auras.
      const rawAttack =
        hexDailyBase(g, c).attack +
        (c.attackBonus || 0) +
        (c.mods || [])
          .filter((m) => m.until >= g.turn)
          .reduce((sum, m) => sum + (m.attack || 0), 0);
      let bonus =
        (HexItemContent.has(c.eq, "mattock") ? 2 : 0) +
        (c.itemGear || []).filter((gear) => HexItemContent.has(gear, "mattock")).length * 2;
      if (c.slot >= hexColumns(g) && HexItemContent.has(own.board[c.slot - hexColumns(g)], "birch"))
        bonus++;
      if (HexItemContent.has(g.field, "soil") && hexHasType(c, "Insect")) bonus++;
      if (HexItemContent.has(c, "lily-sprite")) bonus += otherFriendlyFlowers(g, c);
      if (HexItemContent.has(c, "crow"))
        bonus += own.discard.filter((a) => hexType(a, "Creature")).length;
      return { ...result, attack: Math.max(0, rawAttack + bonus) };
    });
    HexRuleHooks.register("alchemy-training", "hexRefresh", 10, function (next, g) {
      next(g);
      if (!active(g)) return;
      for (const c of hexAll(g)) {
        if (c.itemSleep && !sleepRemaining(g, c)) delete c.itemSleep;
        if (!HexItemContent.has(c, "lily-sprite")) continue;
        const count = otherFriendlyFlowers(g, c);
        const delta = count - (c.itemFlowerCount || 0);
        c.itemFlowerCount = count;
        if (delta > 0) hexShield(g, c, delta);
        else if (delta < 0) c.shield = Math.max(0, (c.shield || 0) + delta);
      }
      plates(g);
    });
    HexRuleHooks.register("alchemy-training", "hexArcanaOptions", 10, function (next, g, p, card) {
      if (!active(g) || !ids.includes(card.id)) return next(g, p, card);
      if (HexItemContent.has(card, "pressure-plate"))
        return g.players.flatMap((player, side) =>
          player.board.flatMap((c, slot) =>
            c
              ? []
              : [
                  {
                    side,
                    slot,
                    label: (side === p ? "Your" : "Enemy") + " empty slot " + (slot + 1),
                  },
                ],
          ),
        );
      if (!["rock", "carrot", "wheat", "bed"].includes(HexItemContent.behavior(card))) return [];
      return hexAll(g)
        .filter(
          (c) => hexSpellTargetable(c) && (!HexItemContent.has(card, "rock") || c.owner !== p),
        )
        .map((c) => ({ target: c.uid, label: hexName(c) }));
    });
    HexRuleHooks.register(
      "alchemy-training",
      "hexArcanaSpell",
      10,
      function (next, g, p, card, option) {
        if (!active(g) || !ids.includes(card.id)) return next(g, p, card, option);
        if (HexItemContent.has(card, "pressure-plate")) {
          if (g.players[option.side]?.board[option.slot]) return;
          g.itemPlates ||= [Array(6).fill(null), Array(6).fill(null)];
          g.itemPlates[option.side][option.slot] = { owner: p, source: { ...card } };
          hexVisualEvent(g, "status", {
            ...hexVisualCard(card),
            text: "Pressure Plate",
            positive: false,
            slot: option.slot,
            owner: option.side,
          });
          return;
        }
        const target = hexFind(g, option.target);
        if (!target) return;
        if (HexItemContent.has(card, "rock"))
          hexAbilityDamage(g, p, target.uid, 1, card, { special: true });
        if (HexItemContent.has(card, "carrot"))
          hexAffect(g, p, target, () => hexHeal(g, target, 1), true, card, false);
        if (HexItemContent.has(card, "wheat"))
          hexAffect(g, p, target, () => hexBuff(g, target, 1), true, card, false);
        if (HexItemContent.has(card, "bed"))
          hexAffect(
            g,
            p,
            target,
            () => {
              target.itemSleep = {
                until:
                  g.players[target.owner].turns +
                  (g.active === target.owner && g.phase === "pre" ? 1 : 2),
              };
              hexVisualEvent(g, "status", {
                ...hexVisualCard(target),
                text: "Sleep 2",
                positive: false,
              });
            },
            true,
            card,
            true,
          );
      },
    );
    HexRuleHooks.register("alchemy-training", "hexEntry", 10, function (next, g, card) {
      next(g, card);
      if (!active(g) || !hexFind(g, card.uid)) return;
      const allies = g.players[card.owner].board.filter(Boolean);
      if (hexHasType(card, "Fish"))
        for (const c of allies)
          if (HexItemContent.has(c, "carp") && c.uid !== card.uid) hexShield(g, c, 1);
      if (HexItemContent.has(card, "sturgeon"))
        for (const c of allies) if (c.slot < hexColumns(g)) hexShield(g, c, 2);
      if (HexItemContent.has(card, "lily"))
        hexAsk(
          g,
          card.owner,
          "Lily · restore a unit",
          unitChoices(g, card.owner, "clean", 0, card),
        );
      if (HexItemContent.has(card, "butterfly")) hexDraw(g, card.owner);
    });
    HexRuleHooks.register("alchemy-training", "hexStartEffect", 10, function (next, g, c) {
      next(g, c);
      if (!active(g) || !HexItemContent.has(c, "flower") || !g.players[c.owner].deck.length) return;
      const top = g.players[c.owner].deck[0];
      hexAsk(g, c.owner, "Flower · " + hexName(top), [
        { label: "Leave on top", task: { kind: "noop", owner: c.owner }, preview: top.id },
        { label: "Put on bottom", task: { kind: "bottomOne", owner: c.owner }, preview: top.id },
      ]);
    });
    HexRuleHooks.register("alchemy-training", "hexDraw", 10, function (next, g, p, amount = 1) {
      const before = g.players[p].hand.length;
      next(g, p, amount);
      if (!active(g)) return;
      for (let n = 0; n < g.players[p].hand.length - before; n++) {
        for (const trinket of g.players[p].artifacts.filter(Boolean)) {
          if (!["carrot-seeds", "wheat-seeds"].includes(HexItemContent.behavior(trinket))) continue;
          hexAsk(
            g,
            p,
            hexName(trinket),
            unitChoices(
              g,
              p,
              HexItemContent.has(trinket, "carrot-seeds") ? "heal" : "buff",
              1,
              trinket,
            ),
          );
        }
      }
    });
    HexRuleHooks.register("alchemy-training", "hexDeathTriggers", 10, function (next, g, c) {
      next(g, c);
      if (active(g) && HexItemContent.has(c, "crate") && g.winner === null) hexDraw(g, c.owner, 2);
    });
    HexRuleHooks.register("alchemy-training", "hexActiveOptions", 10, function (next, g, p) {
      const options = next(g, p);
      if (
        !active(g) ||
        g.active !== p ||
        !["pre", "combat", "post"].includes(g.phase) ||
        g.stack.length ||
        g.choice ||
        g.winner !== null
      )
        return options;
      for (const worm of g.players[p].board.filter((c) => HexItemContent.has(c, "worm"))) {
        for (const fish of g.players[p].discard.filter((c) => hexHasType(c, "Fish")))
          options.push({
            label: "Sacrifice Worm · return " + hexName(fish),
            task: job(p, "worm", { source: worm.uid, targetCard: fish.uid }),
          });
      }
      return options;
    });
    HexRuleHooks.register("alchemy-training", "hexAscendedView", 10, function (next, g, side) {
      const view = next(g, side);
      if (active(g)) {
        view.context.alchemy = true;
        for (const zone of ["hand", "deck"])
          for (const card of view.players[1 - side][zone]) card.id = id("rock");
      }
      return view;
    });
    HexRuleHooks.register("alchemy-training", "hexBotChoiceScore", 10, function (next, g, option) {
      const task = option.task || {},
        target = hexFind(g, task.target);
      if (!active(g) || task.kind !== "item") return next(g, option);
      if (task.op === "worm") {
        const fish = g.players[task.owner].discard.find((c) => c.uid === task.targetCard);
        return fish ? hexBotCardValue(g, fish) : -100;
      }
      if (!target) return -100;
      const friendly = target.owner === task.owner ? 1 : -1;
      if (task.op === "buff") return friendly * (hexReady(g, target) ? 6 : 1);
      return (
        friendly *
        ((hexStats(g, target).maxHp - target.hp) * 3 +
          (task.op === "clean" && (target.itemSleep || target.burn || target.stunUntil >= g.turn)
            ? 5
            : 0))
      );
    });
    HexRuleHooks.register("alchemy-training", "hexExecuteTask", 10, function (next, g, j) {
      if (active(g) && j.kind === "item") {
        const c = hexFind(g, j.target);
        if (j.op === "heal" && c) hexHeal(g, c, j.amount);
        if (j.op === "buff" && c) hexBuff(g, c, j.amount);
        if (j.op === "clean" && c) clean(g, c);
        if (j.op === "worm") {
          const worm = hexFind(g, j.source),
            pile = g.players[j.owner].discard;
          const fish = pile.find((c) => c.uid === j.targetCard && hexHasType(c, "Fish"));
          if (!worm || !HexItemContent.has(worm, "worm") || !fish) return;
          hexVisualEvent(g, "sacrifice", hexVisualCard(worm));
          worm.hp = 0;
          for (const dead of hexDeaths(g)) if (g.winner === null) hexDeathTriggers(g, dead);
          if (g.winner === null) {
            pile.splice(pile.indexOf(fish), 1);
            hexResetInstance(fish);
            g.players[j.owner].hand.push(fish);
          }
        }
        hexRefresh(g);
        return;
      }
      const result = next(g, j);
      if (active(g)) hexRefresh(g);
      return result;
    });
    HexRuleHooks.register("alchemy-training", "hexSwap", 10, function (next, g, p, a, b) {
      const result = next(g, p, a, b);
      if (active(g) && result) hexRefresh(g);
      return result;
    });
    HexRuleHooks.register("alchemy-training", "hexReady", 10, function (next, g, c) {
      return next(g, c) && (!active(g) || !sleepRemaining(g, c));
    });
    HexRuleHooks.register("alchemy-training", "hexLegalTargets", 10, function (next, g, attacker) {
      if (!active(g)) return next(g, attacker);
      const aerial = !!hexKeyword(attacker, "aerial"),
        ranged = !!hexKeyword(attacker, "ranged");
      let options = next(g, attacker);
      if (aerial)
        options = g.players[1 - attacker.owner].board.filter((c) => c && hexSpellTargetable(c));
      return options.filter((c) => !hexKeyword(c, "aerial") || aerial || ranged);
    });
    HexRuleHooks.register("alchemy-training", "hexDamageBatch", 10, function (next, g, hits) {
      const before = new Map(hexAll(g).map((c) => [c.uid, c.hp]));
      const result = next(g, hits);
      if (active(g))
        for (const c of hexAll(g)) if (c.itemSleep && c.hp < before.get(c.uid)) delete c.itemSleep;
      return result;
    });
    HexRuleHooks.register("alchemy-training", "hexResetInstance", 10, function (next, c) {
      next(c);
      delete c.itemSleep;
      delete c.itemFlowerCount;
    });
    HexRuleHooks.register("alchemy-training", "hexArcanaBotScore", 10, function (next, g, p, c, o) {
      if (!active(g) || !ids.includes(c.id)) return next(g, p, c, o);
      const target = hexFind(g, o.target);
      if (HexItemContent.has(c, "pressure-plate")) return o.side !== p ? 7 : 1;
      if (!target) return 0;
      if (HexItemContent.has(c, "rock")) return 4 + (target.hp <= 1 ? 7 : 0);
      if (HexItemContent.has(c, "carrot"))
        return (target.owner === p ? 1 : -1) * (hexStats(g, target).maxHp - target.hp) * 3;
      if (HexItemContent.has(c, "wheat")) return target.owner === p ? 4 : -5;
      if (HexItemContent.has(c, "bed"))
        return target.owner !== p ? hexStats(g, target).attack + 3 : -8;
      return 0;
    });
    function validDeck(deck) {
      const counts = {};
      return (
        Array.isArray(deck) &&
        deck.length === 20 &&
        deck.every((c) => ids.includes(c) && (counts[c] = (counts[c] || 0) + 1) <= 2)
      );
    }
    HexRuleHooks.register("alchemy-training", "dispatch", 10, function (next, command) {
      if (command.op === "catalog")
        return {
          cards,
          keywords: [
            ...next({ op: "catalog" }).keywords,
            {
              id: "aerial",
              name: "Aerial",
              description: "Can attack the back rank; only Aerial or Ranged units can attack it.",
            },
            {
              id: "sleep",
              name: "Sleep X",
              description: "Cannot attack for X owner turns. Taking HP damage wakes it.",
            },
          ],
          archetypes: [],
          starter,
          enemies: [{ id: "meadow-rival", name: "Meadow Rival", rank: "Apprentice" }],
        };
      if (command.op === "new") {
        const deck = command.deck || starter;
        if (!validDeck(deck)) throw Error("Decks require 20 item cards, at most two of each.");
        return next({
          op: "load",
          game: hexNewGame(deck, enemy, command.seed ?? Date.now(), {
            format: "standard",
            interactiveCoin: true,
            context: {
              alchemy: true,
              opponentAI: "ascended",
              playerDeck: [...deck],
              encounter: command.encounter || null,
            },
          }),
        });
      }
      if (command.op === "load") {
        if (!command.game?.context?.alchemy) throw Error("Not an item-card match.");
        for (const p of command.game.players)
          if (
            [
              ...p.hand,
              ...p.deck,
              ...p.board,
              ...p.discard,
              ...p.artifacts,
              ...(p.exile || []),
              ...(command.game.field ? [command.game.field] : []),
            ]
              .filter(Boolean)
              .some((c) => !ids.includes(c.id))
          )
            throw Error("Archived cards cannot enter this table.");
      }
      const result = next(command);
      if (result.state) {
        const saved = next({ op: "save" }).game;
        result.state.pressurePlates = saved.itemPlates || [[], []];
        for (const p of result.state.players)
          for (const c of p.board.filter(Boolean)) {
            const raw = hexFind(saved, c.uid),
              count = raw ? sleepRemaining(saved, raw) : 0;
            if (count)
              c.statuses.push({
                id: "sleep",
                name: "Sleep",
                description: "Cannot attack; wakes on HP damage.",
                value: count,
              });
          }
      }
      return result;
    });
    Hex.starter = starter;
    HexItemExpansion.install();
    HexTownExpansion.install();
    HexShoreExpansion.install();
    return "alchemy-ready";
  }
  return { install, ids, clean };
})();
