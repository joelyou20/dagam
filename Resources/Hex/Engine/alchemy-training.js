"use strict";
/* Item-card rules are installed only in the active meadow table. */
globalThis.HexAlchemy = (() => {
  const id = (n) => "IT-" + String(n).padStart(3, "0");
  const ids = Array.from({ length: 36 }, (_, n) => id(n + 1));
  const active = (g) => !!g.context?.alchemy;
  const job = (owner, op, extra = {}) => ({ kind: "item", owner, op, ...extra });
  const original = {
    options: hexArcanaOptions,
    spell: hexArcanaSpell,
    entry: hexEntry,
    execute: hexExecuteTask,
    death: hexDeathTriggers,
    stats: hexStats,
    refresh: hexRefresh,
    start: hexStartEffect,
    draw: hexDraw,
    reset: hexResetInstance,
    ready: hexReady,
    targets: hexLegalTargets,
    damage: hexDamageBatch,
    actions: hexActiveOptions,
    swap: hexSwap,
    label: hexTypeLabel,
    bot: hexArcanaBotScore,
    view: hexAscendedView,
    choice: hexBotChoiceScore,
  };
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
  function clean(g, c) {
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
    hexHeal(g, c, hexStats(g, c).maxHp);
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
  function install(definitions) {
    const cards = definitions
      .filter((c) => ids.includes(c.id))
      .map((c) => ({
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
        keywords: (c.id === id(9)
          ? ["sprint"]
          : c.id === id(21)
            ? ["aerial"]
            : c.id === id(24)
              ? ["large"]
              : c.id === id(27)
                ? ["recycle"]
                : c.id === id(32)
                  ? ["recycle", "expendable"]
                  : []
        ).map((id) => ({ id, value: 1 })),
      }));
    if (cards.length !== 36) throw Error("Incomplete item roster");
    for (const card of cards) HEX_CARD[card.id] = card;
    const starter = [4, 5, 6, 7, 8, 9, 13, 19, 1, 2].flatMap((n) => [id(n), id(n)]);
    const enemy = [4, 5, 6, 9, 13, 18, 19, 20, 3, 15].flatMap((n) => [id(n), id(n)]);
    const base = Hex;
    hexTypeLabel = (card) =>
      ids.includes(typeof card === "string" ? card : card?.id)
        ? hexDef(card).display_type +
          (hexType(card, "Creature") ? " · " + hexTypes(card).join(" · ") : "")
        : original.label(card);
    hexStats = function (g, c, skip = false) {
      const result = original.stats(g, c, skip);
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
        (c.eq?.id === id(15) ? 2 : 0) +
        (c.itemGear || []).filter((gear) => gear.id === id(15)).length * 2;
      if (c.slot >= hexColumns(g) && own.board[c.slot - hexColumns(g)]?.id === id(7)) bonus++;
      if (g.field?.id === id(16) && hexHasType(c, "Insect")) bonus++;
      if (c.id === id(20)) bonus += otherFriendlyFlowers(g, c);
      if (c.id === id(21)) bonus += own.discard.filter((a) => hexType(a, "Creature")).length;
      return { ...result, attack: Math.max(0, rawAttack + bonus) };
    };
    hexRefresh = function (g) {
      original.refresh(g);
      if (!active(g)) return;
      for (const c of hexAll(g)) {
        if (c.itemSleep && !sleepRemaining(g, c)) delete c.itemSleep;
        if (c.id !== id(20)) continue;
        const count = otherFriendlyFlowers(g, c);
        const delta = count - (c.itemFlowerCount || 0);
        c.itemFlowerCount = count;
        if (delta > 0) hexShield(g, c, delta);
        else if (delta < 0) c.shield = Math.max(0, (c.shield || 0) + delta);
      }
      plates(g);
    };
    hexArcanaOptions = function (g, p, card) {
      if (!active(g) || !ids.includes(card.id)) return original.options(g, p, card);
      if (card.id === id(17))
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
      if (![1, 2, 11, 14].map(id).includes(card.id)) return [];
      return hexAll(g)
        .filter((c) => hexSpellTargetable(c) && (card.id !== id(1) || c.owner !== p))
        .map((c) => ({ target: c.uid, label: hexName(c) }));
    };
    hexArcanaSpell = function (g, p, card, option) {
      if (!active(g) || !ids.includes(card.id)) return original.spell(g, p, card, option);
      if (card.id === id(17)) {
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
      if (card.id === id(1)) hexAbilityDamage(g, p, target.uid, 1, card, { special: true });
      if (card.id === id(2))
        hexAffect(g, p, target, () => hexHeal(g, target, 1), true, card, false);
      if (card.id === id(11))
        hexAffect(g, p, target, () => hexBuff(g, target, 1), true, card, false);
      if (card.id === id(14))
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
    };
    hexEntry = function (g, card) {
      original.entry(g, card);
      if (!active(g) || !hexFind(g, card.uid)) return;
      const allies = g.players[card.owner].board.filter(Boolean);
      if (hexHasType(card, "Fish"))
        for (const c of allies) if (c.id === id(5) && c.uid !== card.uid) hexShield(g, c, 1);
      if (card.id === id(6)) for (const c of allies) if (c.slot < hexColumns(g)) hexShield(g, c, 2);
      if (card.id === id(4))
        hexAsk(
          g,
          card.owner,
          "Lily · restore a unit",
          unitChoices(g, card.owner, "clean", 0, card),
        );
      if (card.id === id(19)) hexDraw(g, card.owner);
    };
    hexStartEffect = function (g, c) {
      original.start(g, c);
      if (!active(g) || c.id !== id(3) || !g.players[c.owner].deck.length) return;
      const top = g.players[c.owner].deck[0];
      hexAsk(g, c.owner, "Flower · " + hexName(top), [
        { label: "Leave on top", task: { kind: "noop", owner: c.owner }, preview: top.id },
        { label: "Put on bottom", task: { kind: "bottomOne", owner: c.owner }, preview: top.id },
      ]);
    };
    hexDraw = function (g, p, amount = 1) {
      const before = g.players[p].hand.length;
      original.draw(g, p, amount);
      if (!active(g)) return;
      for (let n = 0; n < g.players[p].hand.length - before; n++) {
        for (const trinket of g.players[p].artifacts.filter(Boolean)) {
          if (![id(10), id(12)].includes(trinket.id)) continue;
          hexAsk(
            g,
            p,
            hexName(trinket),
            unitChoices(g, p, trinket.id === id(10) ? "heal" : "buff", 1, trinket),
          );
        }
      }
    };
    hexDeathTriggers = function (g, c) {
      original.death(g, c);
      if (active(g) && c.id === id(13) && g.winner === null) hexDraw(g, c.owner, 2);
    };
    hexActiveOptions = function (g, p) {
      const options = original.actions(g, p);
      if (
        !active(g) ||
        g.active !== p ||
        !["pre", "combat", "post"].includes(g.phase) ||
        g.stack.length ||
        g.choice ||
        g.winner !== null
      )
        return options;
      for (const worm of g.players[p].board.filter((c) => c?.id === id(18))) {
        for (const fish of g.players[p].discard.filter((c) => hexHasType(c, "Fish")))
          options.push({
            label: "Sacrifice Worm · return " + hexName(fish),
            task: job(p, "worm", { source: worm.uid, targetCard: fish.uid }),
          });
      }
      return options;
    };
    hexAscendedView = function (g, side) {
      const view = original.view(g, side);
      if (active(g)) {
        view.context.alchemy = true;
        for (const zone of ["hand", "deck"])
          for (const card of view.players[1 - side][zone]) card.id = id(1);
      }
      return view;
    };
    hexBotChoiceScore = function (g, option) {
      const task = option.task || {},
        target = hexFind(g, task.target);
      if (!active(g) || task.kind !== "item") return original.choice(g, option);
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
    };
    hexExecuteTask = function (g, j) {
      if (active(g) && j.kind === "item") {
        const c = hexFind(g, j.target);
        if (j.op === "heal" && c) hexHeal(g, c, j.amount);
        if (j.op === "buff" && c) hexBuff(g, c, j.amount);
        if (j.op === "clean" && c) clean(g, c);
        if (j.op === "worm") {
          const worm = hexFind(g, j.source),
            pile = g.players[j.owner].discard;
          const fish = pile.find((c) => c.uid === j.targetCard && hexHasType(c, "Fish"));
          if (!worm || worm.id !== id(18) || !fish) return;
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
      const result = original.execute(g, j);
      if (active(g)) hexRefresh(g);
      return result;
    };
    hexSwap = function (g, p, a, b) {
      const result = original.swap(g, p, a, b);
      if (active(g) && result) hexRefresh(g);
      return result;
    };
    hexReady = (g, c) => original.ready(g, c) && (!active(g) || !sleepRemaining(g, c));
    hexLegalTargets = function (g, attacker) {
      if (!active(g)) return original.targets(g, attacker);
      const aerial = !!hexKeyword(attacker, "aerial"),
        ranged = !!hexKeyword(attacker, "ranged");
      let options = original.targets(g, attacker);
      if (aerial)
        options = g.players[1 - attacker.owner].board.filter((c) => c && hexSpellTargetable(c));
      return options.filter((c) => !hexKeyword(c, "aerial") || aerial || ranged);
    };
    hexDamageBatch = function (g, hits) {
      const before = new Map(hexAll(g).map((c) => [c.uid, c.hp]));
      const result = original.damage(g, hits);
      if (active(g))
        for (const c of hexAll(g)) if (c.itemSleep && c.hp < before.get(c.uid)) delete c.itemSleep;
      return result;
    };
    hexResetInstance = function (c) {
      original.reset(c);
      delete c.itemSleep;
      delete c.itemFlowerCount;
    };
    hexArcanaBotScore = function (g, p, c, o) {
      if (!active(g) || !ids.includes(c.id)) return original.bot(g, p, c, o);
      const target = hexFind(g, o.target);
      if (c.id === id(17)) return o.side !== p ? 7 : 1;
      if (!target) return 0;
      if (c.id === id(1)) return 4 + (target.hp <= 1 ? 7 : 0);
      if (c.id === id(2))
        return (target.owner === p ? 1 : -1) * (hexStats(g, target).maxHp - target.hp) * 3;
      if (c.id === id(11)) return target.owner === p ? 4 : -5;
      if (c.id === id(14)) return target.owner !== p ? hexStats(g, target).attack + 3 : -8;
      return 0;
    };
    function validDeck(deck) {
      const counts = {};
      return (
        Array.isArray(deck) &&
        deck.length === 20 &&
        deck.every((c) => ids.includes(c) && (counts[c] = (counts[c] || 0) + 1) <= 2)
      );
    }
    globalThis.Hex = {
      starter,
      dispatch(command) {
        if (command.op === "catalog")
          return {
            cards,
            keywords: [
              ...base.dispatch({ op: "catalog" }).keywords,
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
          return base.dispatch({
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
        const result = base.dispatch(command);
        if (result.state) {
          const saved = base.dispatch({ op: "save" }).game;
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
      },
    };
    HexItemExpansion.install();
    return "alchemy-ready";
  }
  return { install, ids };
})();
