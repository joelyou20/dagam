"use strict";
/* Extra item-card rules share the standard engine; archived matches never install them. */
globalThis.HexItemExpansion = (() => {
  const id = (key) => HexItemContent.cardId(key);
  HexItemContent.declare("item-expansion", [
    "log",
    "wolf-spider",
    "tarantula",
    "orb-weaver",
    "spiderling",
    "maggot",
    "ladybug",
    "seagull",
    "trash",
    "garbage-can",
    "black-fly",
    "book",
    "backpack",
    "ale",
    "alley-cat",
    "tomcat",
  ]);
  const active = (g) => !!g.context?.alchemy;
  const task = (owner, op, extra = {}) => ({ kind: "item", owner, op, ...extra });
  const gear = (c) => [c?.eq, ...(c?.itemGear || [])].filter(Boolean);
  const capacity = (cards, g) =>
    1 +
    2 * cards.filter((c) => HexItemContent.has(c, "backpack")).length +
    HexItemExpansion.capacityBonus(g);
  const lane = (g, slot) => slot % hexColumns(g);
  const large = (c) => HexItemContent.has(c, "tarantula");
  function fits(g, side, slot, card) {
    return !g.players[side].board.some(
      (other) =>
        other &&
        other.uid !== card.uid &&
        lane(g, other.slot) === lane(g, slot) &&
        (large(card) || large(other)),
    );
  }
  function exile(g, card) {
    for (const p of g.players)
      for (const zone of ["hand", "deck", "discard"])
        p[zone] = p[zone].filter((c) => c.uid !== card.uid);
    hexRemoveFromGame(g, card);
  }
  function flushRecycled(g) {
    for (const p of g.players) for (const c of [...p.discard]) if (c.itemRecycled) exile(g, c);
  }
  function destroy(g, target, noLoss = false) {
    target.hp = 0;
    for (const dead of hexDeaths(g, noLoss ? [target.uid] : []))
      if (g.winner === null) hexDeathTriggers(g, dead);
  }
  function choices(g, p, op, source, predicate = () => true) {
    return hexAll(g)
      .filter((c) => predicate(c) && hexSpellTargetable(c))
      .map((c) => ({
        label: hexName(c),
        task: task(p, op, {
          target: c.uid,
          source: source.uid,
          visualSource: hexVisualCard(source),
        }),
      }));
  }
  function recover(g, p, source) {
    const pile = g.players[p].discard;
    hexAsk(
      g,
      p,
      "Return a card",
      pile.map((c) => ({
        label: hexName(c),
        task: task(p, "recoverItem", { target: c.uid, visualSource: source }),
      })),
    );
  }
  function install() {
    for (const keyword of [
      {
        id: "large",
        name: "Large",
        description: "Requires an empty friendly lane. No other unit can enter that lane.",
      },
      {
        id: "recycle",
        name: "Recycle",
        description:
          "May be played from discard. A recycled spell is removed after resolving; a recycled unit is removed when it leaves play.",
      },
      {
        id: "expendable",
        name: "Expendable",
        description: "This unit does not count as a Loss when destroyed or sacrificed.",
      },
      {
        id: "destroy",
        name: "Destroy X",
        description: "Destroy X units without adding to their controller's Loss total.",
      },
    ])
      if (!HEX_KEYWORDS.some((k) => k.id === keyword.id)) HEX_KEYWORDS.push(keyword);
    HexRuleHooks.register("item-expansion", "hexPlayOptions", 20, function (next, g, p, card) {
      let result = next(g, p, card);
      if (!active(g)) return result;
      if (hexType(card, "Creature")) return result.filter((o) => fits(g, p, o.slot, card));
      if (hexDef(card).subtype !== "Equipment" || !result.length) return result;
      return g.players[p].board.filter(Boolean).flatMap((unit) => {
        const current = gear(unit),
          added = [...current, card];
        if (added.length <= capacity(added, g))
          return [{ label: "Gear " + hexName(unit), target: unit.uid }];
        return current.flatMap((replaced) => {
          const next = current.filter((c) => c.uid !== replaced.uid).concat(card);
          return next.length <= capacity(next, g)
            ? [
                {
                  label: "Gear " + hexName(unit) + " · replace " + hexName(replaced),
                  target: unit.uid,
                  gearReplace: replaced.uid,
                },
              ]
            : [];
        });
      });
    });
    HexRuleHooks.register("item-expansion", "hexArcanaOptions", 20, function (next, g, p, card) {
      if (!active(g)) return next(g, p, card);
      if (["maggot", "ale"].some((n) => HexItemContent.has(card, n)))
        return hexAll(g)
          .filter(hexSpellTargetable)
          .map((c) => ({ label: hexName(c), target: c.uid }));
      if (HexItemContent.has(card, "book")) return [{ label: "Draw 2 cards" }];
      return next(g, p, card);
    });
    HexRuleHooks.register(
      "item-expansion",
      "hexArcanaSpell",
      20,
      function (next, g, p, card, option) {
        if (!active(g)) return next(g, p, card, option);
        const target = hexFind(g, option?.target);
        if (HexItemContent.has(card, "book")) {
          hexDraw(g, p, 2);
          return;
        }
        if (HexItemContent.has(card, "maggot")) {
          if (target) hexAffect(g, p, target, () => hexBuff(g, target, -3), true, card, true);
          return;
        }
        if (HexItemContent.has(card, "ale")) {
          if (target)
            hexAffect(
              g,
              p,
              target,
              () => {
                target.mods.push({ attack: 2, maxHp: -1, until: g.turn });
                target.hp = Math.max(0, target.hp - 1);
                hexVisualEvent(g, "status", {
                  ...hexVisualCard(target),
                  text: "+2 ATK · −1 HP",
                  positive: true,
                });
                hexRefresh(g);
                for (const dead of hexDeaths(g)) if (g.winner === null) hexDeathTriggers(g, dead);
              },
              true,
              card,
              true,
            );
          return;
        }
        return next(g, p, card, option);
      },
    );
    HexRuleHooks.register("item-expansion", "hexEntry", 20, function (next, g, card) {
      next(g, card);
      if (!active(g) || !hexFind(g, card.uid)) return;
      const p = card.owner;
      if (hexHasType(card, "Insect")) {
        const logs = g.players[p].artifacts.filter((c) => HexItemContent.has(c, "log")).length;
        if (logs) hexShield(g, card, logs);
      }
      if (HexItemContent.has(card, "wolf-spider"))
        hexAsk(g, p, "Destroy 1", choices(g, p, "destroyOne", card));
      if (HexItemContent.has(card, "seagull"))
        hexAsk(
          g,
          p,
          "Seagull · remove a Fish",
          g.players[p].discard
            .filter((c) => hexType(c, "Creature") && hexHasType(c, "Fish"))
            .map((c) => ({
              label: hexName(c),
              task: task(p, "seagull", {
                target: c.uid,
                source: card.uid,
                visualSource: hexVisualCard(card),
              }),
            })),
          true,
        );
    });
    HexRuleHooks.register("item-expansion", "hexDeathTriggers", 20, function (next, g, card) {
      next(g, card);
      if (!active(g) || !HexItemContent.has(card, "ladybug") || g.winner !== null) return;
      const trinkets = g.players.flatMap((p) => p.artifacts).filter(Boolean);
      hexAsk(
        g,
        card.owner,
        "Destroy a Trinket",
        trinkets.map((c) => ({
          label: hexName(c),
          task: task(card.owner, "destroyTrinket", {
            target: c.uid,
            visualSource: hexVisualCard(card),
          }),
        })),
      );
    });
    HexRuleHooks.register("item-expansion", "hexDeaths", 20, function (next, g, noLoss = []) {
      if (!active(g)) return next(g, noLoss);
      const extras = new Map(hexAll(g).map((c) => [c.uid, gear(c)]));
      const expendable = hexAll(g)
        .filter((c) => hexKeyword(c, "expendable") && c.hp <= 0)
        .map((c) => c.uid);
      const result = next(g, [...noLoss, ...expendable]);
      for (const c of result) {
        for (const equipment of extras.get(c.uid) || []) {
          for (const player of g.players)
            player.discard = player.discard.filter((c) => c.uid !== equipment.uid);
          g.players[hexOriginalOwner(equipment, c.owner)].discard.push(equipment);
        }
        delete c.itemGear;
      }
      flushRecycled(g);
      return result;
    });
    HexRuleHooks.register("item-expansion", "hexLegalTargets", 20, function (next, g, attacker) {
      let result = next(g, attacker);
      if (
        active(g) &&
        g.players[1 - attacker.owner].board.some(
          (c) => HexItemContent.has(c, "orb-weaver") && lane(g, c.slot) === lane(g, attacker.slot),
        )
      )
        result = result.filter((c) => lane(g, c.slot) === lane(g, attacker.slot));
      return result;
    });
    HexRuleHooks.register("item-expansion", "hexSwap", 20, function (next, g, p, a, b) {
      if (active(g)) {
        const board = [...g.players[p].board];
        [board[a], board[b]] = [board[b], board[a]];
        if (
          board.some(
            (c, slot) =>
              large(c) &&
              board.some(
                (other, otherSlot) =>
                  other && slot !== otherSlot && lane(g, slot) === lane(g, otherSlot),
              ),
          )
        )
          return false;
      }
      return next(g, p, a, b);
    });
    HexRuleHooks.register("item-expansion", "hexReturn", 20, function (next, g, c) {
      if (!active(g) || !c) return next(g, c);
      const extras = gear(c),
        recycled = c.itemRecycled;
      next(g, c);
      for (const equipment of extras) {
        for (const player of g.players)
          player.discard = player.discard.filter((c) => c.uid !== equipment.uid);
        g.players[hexOriginalOwner(equipment, c.owner)].discard.push(equipment);
      }
      if (recycled) exile(g, c);
    });
    HexRuleHooks.register("item-expansion", "hexResetInstance", 20, function (next, c) {
      next(c);
      delete c.itemGear;
    });
    HexRuleHooks.register("item-expansion", "hexActiveOptions", 20, function (next, g, p) {
      const result = next(g, p);
      if (
        !active(g) ||
        g.active !== p ||
        !["pre", "post"].includes(g.phase) ||
        g.stack.length ||
        g.choice ||
        g.winner !== null
      )
        return result;
      for (const can of g.players[p].artifacts.filter(
        (c) => HexItemContent.has(c, "garbage-can") && c.itemGarbageTurn !== g.turn,
      ))
        for (const unit of g.players[p].board.filter(Boolean))
          result.push({
            label: "Garbage Can · sacrifice " + hexName(unit),
            task: task(p, "garbageStart", {
              source: can.uid,
              target: unit.uid,
              visualSource: hexVisualCard(can),
            }),
          });
      for (const card of g.players[p].discard.filter((c) => hexKeyword(c, "recycle")))
        for (const [index, option] of hexPlayOptions(g, p, card).entries())
          result.push({
            label: "Recycle · " + hexName(card),
            preview: card.id,
            task: task(p, "recycle", {
              cardUid: card.uid,
              option: index,
              visualSource: hexVisualCard(card),
              ...option,
            }),
          });
      return result;
    });
    HexRuleHooks.register("item-expansion", "hexExecuteTask", 20, function (next, g, j) {
      if (!active(g)) return next(g, j);
      const p = j.owner,
        pl = g.players[p],
        target = hexFind(g, j.target);
      if (j.kind === "draw" && !j.skip && HexItemContent.has(g.field, "trash") && pl.deck.length) {
        const milled = pl.deck.shift();
        pl.discard.push(milled);
        hexVisualEvent(g, "discard", { ...hexVisualCard(milled), owner: p });
      }
      if (j.kind === "play" && hexDef(j.card).subtype === "Equipment") {
        const unit = hexFind(g, j.option.target);
        if (!unit || unit.owner !== p) {
          pl.discard.push(j.card);
          return;
        }
        const current = gear(unit),
          replaced = current.find((c) => c.uid === j.option.gearReplace);
        const next = current.filter((c) => !replaced || c.uid !== replaced.uid).concat(j.card);
        if (next.length > capacity(next, g)) {
          pl.hand.push(j.card);
          return;
        }
        if (replaced) g.players[hexOriginalOwner(replaced, p)].discard.push(replaced);
        unit.eq = next[0] || null;
        unit.itemGear = next.slice(1);
        j.card.owner = p;
        hexVisualEvent(g, "status", { ...hexVisualCard(unit), text: "Geared", positive: true });
        hexRefresh(g);
        return;
      }
      if (j.kind === "play" && hexType(j.card, "Creature") && !fits(g, p, j.option.slot, j.card)) {
        pl.hand.push(j.card);
        return;
      }
      if (j.kind === "item") {
        if (j.op === "destroyOne") {
          if (target)
            hexAffect(g, p, target, () => destroy(g, target, true), true, j.visualSource, true);
          return;
        }
        if (j.op === "destroyTrinket") {
          for (const player of g.players) {
            const index = player.artifacts.findIndex((c) => c?.uid === j.target);
            if (index >= 0) {
              const c = player.artifacts[index];
              player.artifacts[index] = null;
              g.players[hexOriginalOwner(c, c.owner)].discard.push(c);
              hexVisualEvent(g, "destroy", hexVisualCard(c));
            }
          }
          return;
        }
        if (j.op === "seagull") {
          const source = hexFind(g, j.source),
            fish = pl.discard.find(
              (c) => c.uid === j.target && hexType(c, "Creature") && hexHasType(c, "Fish"),
            );
          if (HexItemContent.has(source, "seagull") && source.owner === p && fish) {
            exile(g, fish);
            source.attackBonus = (source.attackBonus || 0) + 2;
            hexVisualEvent(g, "status", {
              ...hexVisualCard(source),
              text: "+2 ATK",
              positive: true,
            });
          }
          return;
        }
        if (j.op === "garbageStart") {
          const can = pl.artifacts.find(
            (c) => c?.uid === j.source && HexItemContent.has(c, "garbage-can"),
          );
          if (
            !can ||
            can.itemGarbageTurn === g.turn ||
            !target ||
            target.owner !== p ||
            !["pre", "post"].includes(g.phase)
          )
            return;
          can.itemGarbageTurn = g.turn;
          hexVisualEvent(g, "sacrifice", hexVisualCard(target));
          destroy(g, target);
          if (g.winner === null)
            g.tasks.push(task(p, "garbageRecover", { visualSource: hexVisualCard(can) }));
          return;
        }
        if (j.op === "garbageRecover") {
          recover(g, p, j.visualSource);
          return;
        }
        if (j.op === "recoverItem") {
          const index = pl.discard.findIndex((c) => c.uid === j.target);
          if (index >= 0) {
            const c = pl.discard.splice(index, 1)[0];
            hexResetInstance(c);
            c.owner = p;
            pl.hand.push(c);
          }
          return;
        }
        if (j.op === "recycle") {
          const index = pl.discard.findIndex(
            (c) => c.uid === j.cardUid && hexKeyword(c, "recycle"),
          );
          if (index < 0) return;
          const card = pl.discard[index];
          if (!hexPlayOptions(g, p, card)[j.option]) return;
          pl.discard.splice(index, 1);
          card.itemRecycled = true;
          pl.hand.push(card);
          if (!hexPlay(g, p, card.uid, j.option)) {
            pl.hand = pl.hand.filter((c) => c.uid !== card.uid);
            delete card.itemRecycled;
            pl.discard.splice(index, 0, card);
          }
          return;
        }
      }
      const result = next(g, j);
      if (
        j.kind === "play" &&
        hexType(j.card, "Creature") &&
        j.card.itemRecycled &&
        !hexFind(g, j.card.uid)
      )
        exile(g, j.card);
      flushRecycled(g);
      return result;
    });
    HexRuleHooks.register("item-expansion", "hexBotChoiceScore", 20, function (next, g, option) {
      const j = option.task || {},
        target = hexFind(g, j.target);
      if (!active(g) || j.kind !== "item") return next(g, option);
      if (j.op === "destroyOne")
        return target
          ? (target.owner !== j.owner ? 1 : -1) * (hexStats(g, target).attack + target.hp + 5)
          : -100;
      if (j.op === "destroyTrinket") {
        const c = g.players.flatMap((p) => p.artifacts).find((c) => c?.uid === j.target);
        return c ? (c.owner !== j.owner ? 8 : -8) : -100;
      }
      if (j.op === "seagull") return 4;
      if (j.op === "recoverItem") {
        const c = g.players[j.owner].discard.find((c) => c.uid === j.target);
        return c ? hexBotCardValue(g, c) : -100;
      }
      if (j.op === "recycle") {
        const c = g.players[j.owner].discard.find((c) => c.uid === j.cardUid);
        return c
          ? hexType(c, "Spell")
            ? hexArcanaBotScore(g, j.owner, c, j)
            : hexBotCardValue(g, c) - 2
          : -100;
      }
      if (j.op === "garbageStart")
        return target
          ? HexItemContent.has(target, "black-fly")
            ? 8
            : HexItemContent.has(target, "crate")
              ? 6
              : -5
          : -100;
      return next(g, option);
    });
    HexRuleHooks.register("item-expansion", "hexArcanaBotScore", 20, function (next, g, p, c, o) {
      if (!active(g)) return next(g, p, c, o);
      const target = hexFind(g, o.target);
      if (HexItemContent.has(c, "book")) return g.players[p].deck.length >= 2 ? 8 : -100;
      if (HexItemContent.has(c, "maggot"))
        return target
          ? (target.owner !== p ? 1 : -1) * Math.min(3, hexStats(g, target).attack) * 3
          : 0;
      if (HexItemContent.has(c, "ale"))
        return target
          ? target.owner === p
            ? target.hp > 1
              ? 5
              : -15
            : target.hp <= 1
              ? 12
              : -8
          : 0;
      return next(g, p, c, o);
    });

    HexRuleHooks.register("item-expansion", "dispatch", 20, function (next, command) {
      const result = next(command);
      if (result.state)
        for (const p of result.state.players)
          for (const c of p.board.filter(Boolean)) {
            c.large = !!hexKeyword(c, "large");
            if (
              result.state.players[1 - c.owner].board.some(
                (unit) => HexItemContent.has(unit, "orb-weaver") && unit.slot % 3 === c.slot % 3,
              )
            )
              c.statuses.push({
                id: "web",
                name: "Webbed lane",
                description: "Can attack only the opposing lane.",
                value: 0,
              });
            const count = gear(c).length;
            if (count)
              c.statuses.push({
                id: "gear",
                name: "Gear",
                description: gear(c).map(hexName).join(", "),
                value: count,
              });
            if (c.itemRecycled)
              c.statuses.push({
                id: "recycle",
                name: "Recycled",
                description: "Removed from the game when this unit leaves play.",
                value: 0,
              });
            if (HexItemContent.has(c, "tarantula"))
              c.statuses.push({
                id: "large",
                name: "Large",
                description: "Occupies its friendly lane.",
                value: 0,
              });
            if (HexItemContent.has(c, "black-fly"))
              c.statuses.push({
                id: "expendable",
                name: "Expendable",
                description: "Does not count as a Loss.",
                value: 0,
              });
          }
      return result;
    });
  }
  return { install, gear, capacityBonus: (g) => HexRuleHooks.invoke("gearCapacity", [g]) };
})();
