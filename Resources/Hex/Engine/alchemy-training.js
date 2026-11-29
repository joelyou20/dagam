"use strict";
/* Installed only for the active Foundations practice table. The archived engine
 * remains unchanged in its own sessions; all new effects use saved rule data. */
globalThis.HexAlchemy = (() => {
  const ids = [27, 28, 32, 33, 36, 40, 43, 47, 48, 49, 50, 54].map(
    (n) => "FD-" + String(n).padStart(3, "0"),
  );
  const id = (n) => "FD-" + String(n).padStart(3, "0");
  const active = (g) => !!g.context?.alchemy;
  const task = (owner, op, extra = {}) => ({ kind: "alchemy", owner, op, ...extra });
  const original = {
    options: hexArcanaOptions,
    spell: hexArcanaSpell,
    entry: hexEntry,
    execute: hexExecuteTask,
    death: hexDeathTriggers,
    hit: hexCombatHit,
    damage: hexDamageBatch,
    reset: hexResetInstance,
  };

  function install(definitions) {
    const cards = definitions
      .filter((card) => ids.includes(card.id))
      .map((card) => ({
        ...card,
        types: card.card_type === "Creature" ? card.subtype.split(" · ") : [],
        keywords:
          card.id === id(43)
            ? [
                { id: "ward", value: 1 },
                { id: "shield", value: 1 },
              ]
            : [],
      }));
    if (cards.length !== ids.length) throw Error("Incomplete training roster");
    for (const card of cards) HEX_CARD[card.id] = card;
    const starter = [28, 33, 32, 43, 47, 54, 27, 36, 40, 49].flatMap((n) => [id(n), id(n)]);
    const enemy = [
      33, 33, 32, 32, 43, 43, 47, 47, 54, 54, 48, 48, 50, 50, 36, 36, 49, 49, 27, 27,
    ].map(id);
    const base = Hex;

    hexArcanaOptions = function (g, p, card) {
      if (!active(g) || !ids.includes(card.id)) return original.options(g, p, card);
      const all = hexAll(g).filter(hexSpellTargetable);
      if ([id(27), id(36), id(49)].includes(card.id))
        return all.map((target) => ({ target: target.uid, label: hexName(target) }));
      if (card.id === id(40))
        return g.players[p].discard.map((target) => ({
          target: target.uid,
          label: hexName(target),
        }));
      return [];
    };

    hexArcanaSpell = function (g, p, card, option) {
      if (!active(g) || !ids.includes(card.id)) return original.spell(g, p, card, option);
      if (card.id === id(40)) {
        const discard = g.players[p].discard;
        const index = discard.findIndex((entry) => entry.uid === option.target);
        if (index >= 0) {
          const recovered = discard.splice(index, 1)[0];
          hexResetInstance(recovered);
          g.players[p].hand.push(recovered);
        }
        return;
      }
      const target = hexFind(g, option.target);
      if (!target) return;
      if (card.id === id(36))
        hexAffect(g, p, target, () => hexHeal(g, target, 2), true, card, false);
      if (card.id === id(49))
        hexAffect(g, p, target, () => hexShield(g, target, 2), true, card, false);
      if (card.id === id(27))
        hexAffect(
          g,
          p,
          target,
          () => {
            const until = g.turn + (g.active === target.owner ? 2 : 3);
            target.stoneUntil = until;
            target.stunUntil = Math.max(target.stunUntil || 0, until);
            hexVisualEvent(g, "status", {
              ...hexVisualCard(target),
              text: "Encased",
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
      if (!active(g)) return;
      if (hexHasType(card, "Plant")) {
        for (const ally of g.players[card.owner].board.filter(Boolean)) {
          if (ally.uid !== card.uid && ally.id === id(32)) {
            ally.mods.push({ attack: 1, maxHp: 1, until: 999999 });
            hexRefresh(g);
          }
        }
      }
      if (card.id === id(47) && g.players[card.owner].deck.length)
        hexAsk(g, card.owner, "Tox · " + hexName(g.players[card.owner].deck[0]), [
          { label: "Leave on top", task: { kind: "noop", owner: card.owner } },
          { label: "Put on bottom", task: { kind: "bottomOne", owner: card.owner } },
        ]);
    };

    hexExecuteTask = function (g, job) {
      if (active(g) && job.kind === "alchemy") {
        const target = hexFind(g, job.target);
        if (job.op === "heal" && target) hexHeal(g, target, job.amount);
        return;
      }
      const result = original.execute(g, job);
      if (active(g) && job.kind === "draw") {
        for (const card of g.players[job.owner].board.filter(Boolean))
          if (card.id === id(48)) card.supply = (card.supply || 0) + 1;
      }
      return result;
    };

    hexDeathTriggers = function (g, card) {
      original.death(g, card);
      if (!active(g) || g.winner !== null) return;
      if (card.id === id(50)) {
        const slot = g.players[card.owner].board.findIndex((entry) => !entry);
        if (slot >= 0) hexElderSummon(g, card.owner, id(48), slot);
      }
      if (card.id === id(48) && card.supply > 0) {
        const targets = hexAll(g).filter((target) => target.hp < hexStats(g, target).maxHp);
        hexAsk(
          g,
          card.owner,
          "Nibbling Stripetail · restore " + card.supply + " HP",
          targets.map((target) => ({
            label: hexName(target),
            task: task(card.owner, "heal", {
              target: target.uid,
              amount: card.supply,
              visualSource: hexVisualCard(card),
            }),
          })),
        );
      }
    };

    hexCombatHit = function (g, event) {
      original.hit(g, event);
      if (!active(g) || event.source?.id !== id(54)) return;
      const target = hexFind(g, event.target);
      if (target && event.actual > 0)
        hexAffect(g, event.source.owner, target, () => hexBuff(g, target, -1, 999999));
    };

    hexDamageBatch = function (g, hits) {
      return original.damage(
        g,
        active(g)
          ? hits.map((hit) => {
              const target = hexFind(g, hit.target);
              return target?.stoneUntil >= g.turn
                ? { ...hit, amount: Math.ceil(hit.amount / 2) }
                : hit;
            })
          : hits,
      );
    };

    hexResetInstance = function (card) {
      original.reset(card);
      delete card.stoneUntil;
      delete card.supply;
    };

    function validDeck(deck) {
      const counts = {};
      return (
        Array.isArray(deck) &&
        deck.length === 20 &&
        deck.every((card) => ids.includes(card) && (counts[card] = (counts[card] || 0) + 1) <= 2)
      );
    }
    globalThis.Hex = {
      starter,
      dispatch(command) {
        if (command.op === "catalog")
          return {
            cards,
            keywords: base.dispatch({ op: "catalog" }).keywords,
            archetypes: [],
            starter,
            enemies: [{ id: "meadow-rival", name: "Meadow Rival", rank: "Apprentice" }],
          };
        if (command.op === "new") {
          const deck = command.deck || starter;
          if (!validDeck(deck))
            throw Error("Training decks require 20 supported cards, at most two of each.");
          const game = hexNewGame(deck, enemy, command.seed ?? Date.now(), {
            format: "standard",
            interactiveCoin: true,
            context: {
              alchemy: true,
              opponentAI: "ascended",
              playerDeck: [...deck],
              encounter: command.encounter || null,
            },
          });
          return base.dispatch({ op: "load", game });
        }
        if (command.op === "load") {
          if (!command.game?.context?.alchemy)
            throw Error("This is not an Alchemy practice match.");
          for (const player of command.game.players)
            if (
              [
                ...player.hand,
                ...player.deck,
                ...player.board,
                ...player.discard,
                ...(player.exile || []),
              ]
                .filter(Boolean)
                .some((card) => !ids.includes(card.id))
            )
              throw Error("Archived cards cannot enter this practice table.");
        }
        return base.dispatch(command);
      },
    };
    return "alchemy-ready";
  }
  return { install, ids };
})();
