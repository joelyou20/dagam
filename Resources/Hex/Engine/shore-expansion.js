"use strict";
/* Shore and homestead cards use saved tasks for costs, choices, marks and summons. */
globalThis.HexShoreExpansion = (() => {
  const id = (key) => HexItemContent.cardId(key);
  HexItemContent.declare("shore-expansion", [
    "wooden-fence",
    "brown-mushroom",
    "redberry",
    "redberry-bush",
    "tall-grass",
    "thicket",
    "bramble",
    "lobster",
    "blue-lobster",
    "lily-pad",
    "frog",
    "snail",
    "snailshell-necklace",
    "oyster",
    "seashell",
    "sand-dollar",
    "wooden-sign",
    "simple-house",
    "chicken-coop",
    "chicken",
    "rooster",
    "firefly",
    "well",
  ]);
  const active = (g) => !!g.context?.alchemy;
  const task = (owner, op, extra = {}) => ({ kind: "shore", owner, op, ...extra });
  const trinkets = (g, p, n) =>
    (g.players[p]?.artifacts || []).filter((c) => HexItemContent.has(c, n));
  const mine = (g, p) => g.players[p].board.filter(Boolean);
  const units = (g, test = () => true) => hexAll(g).filter((c) => hexSpellTargetable(c) && test(c));
  const sourceTask = (p, op, c, extra = {}) =>
    task(p, op, { source: c.uid, visualSource: hexVisualCard(c), ...extra });
  function chooseUnit(g, p, c, op, test = () => true, optional = false) {
    hexAsk(
      g,
      p,
      hexName(c),
      units(g, test).map((t) => ({
        label: hexName(t),
        task: sourceTask(p, op, c, { target: t.uid }),
      })),
      optional,
    );
  }
  function destroy(g, c) {
    c.hp = 0;
    for (const dead of hexDeaths(g)) if (g.winner === null) hexDeathTriggers(g, dead);
  }
  function sacrificeTrinket(g, c) {
    const pl = g.players[c.owner],
      slot = pl.artifacts.findIndex((a) => a?.uid === c.uid);
    if (slot < 0) return false;
    pl.artifacts[slot] = null;
    if (c.itemRecycled) hexRemoveFromGame(g, c);
    else g.players[hexOriginalOwner(c, c.owner)].discard.push(c);
    hexVisualEvent(g, "sacrifice", hexVisualCard(c));
    return true;
  }
  function stack(g, c, name) {
    c.itemStacks ||= {};
    c.itemStacks[name] = (c.itemStacks[name] || 0) + 1;
    hexVisualEvent(g, "status", { ...hexVisualCard(c), text: name + " +1", positive: true });
  }
  function mark(g, c) {
    if (c.shoreMarkPending || !units(g, (t) => t.owner !== c.owner).length) return;
    c.shoreMarkPending = true;
    chooseUnit(g, c.owner, c, "mark", (t) => t.owner !== c.owner);
  }
  function coin(g, c) {
    const heads = hexRand(g) < 0.5;
    hexLog(g, hexName(c) + " · " + (heads ? "Heads" : "Tails"));
    hexVisualEvent(g, "status", {
      ...hexVisualCard(c),
      text: heads ? "Heads" : "Tails",
      positive: heads,
    });
    return heads;
  }
  function discardChoice(g, p, c, op = "discard", extra = {}) {
    hexAsk(
      g,
      p,
      hexName(c) + " · discard a card",
      g.players[p].hand.map((card) => ({
        label: hexName(card),
        task: sourceTask(p, op, c, { target: card.uid, ...extra }),
      })),
    );
  }
  function install() {
    HexRuleHooks.register("shore-expansion", "gearCapacity", 40, (_next, g) =>
      active(g) && HexItemContent.has(g.field, "simple-house") ? 1 : 0,
    );
    HexRuleHooks.register("shore-expansion", "hexElderKeyword", 40, function (next, g, c, key) {
      let value = next(g, c, key);
      if (!active(g)) return value;
      if (key === "ambush" && HexItemContent.has(g.field, "tall-grass") && hexType(c, "Creature"))
        value = Math.max(value, 1);
      if (key === "reflect" && HexItemContent.has(g.field, "bramble") && c.shield > 0)
        value = Math.max(value, 1);
      if (
        key === "resilient" &&
        hexHasType(c, "Crustacean") &&
        trinkets(g, c.owner, "oyster").length
      )
        value = Math.max(value, 1);
      return value;
    });
    HexRuleHooks.register("shore-expansion", "hexStats", 40, function (next, g, c, skip = false) {
      const result = next(g, c, skip);
      if (active(g) && g.shoreLilyPads?.[c.owner]?.includes(c.slot) && hexHasType(c, "Amphibean"))
        result.attack++;
      return result;
    });
    HexRuleHooks.register("shore-expansion", "hexStun", 40, function (next, g, c) {
      if (
        active(g) &&
        HexItemContent.has(c, "chicken") &&
        mine(g, c.owner).some((a) => HexItemContent.has(a, "rooster"))
      )
        return;
      return next(g, c);
    });
    HexRuleHooks.register("shore-expansion", "hexElderCanHit", 40, function (next, g, hit, target) {
      if (active(g) && HexItemContent.has(g.field, "thicket") && hit.combat && hit.amount < 2)
        return false;
      return next(g, hit, target);
    });
    HexRuleHooks.register("shore-expansion", "hexEntry", 40, function (next, g, c) {
      next(g, c);
      if (!active(g) || !hexFind(g, c.uid)) return;
      if (HexItemContent.has(c, "frog"))
        chooseUnit(
          g,
          c.owner,
          c,
          "frog",
          (t) => t.owner === c.owner && t.uid !== c.uid && hexHasType(t, "Insect"),
          true,
        );
      if (HexItemContent.has(c, "snail")) mark(g, c);
      if (HexItemContent.has(c, "firefly"))
        for (const ally of mine(g, c.owner))
          if (ally.uid !== c.uid && ally.slot >= hexColumns(g))
            ally.attackBonus = (ally.attackBonus || 0) + 1;
      // A Snail played into an empty enemy field chooses once an enemy arrives.
      for (const snail of hexAll(g).filter((a) => HexItemContent.has(a, "snail") && !a.shoreMark))
        mark(g, snail);
    });
    HexRuleHooks.register("shore-expansion", "hexDeaths", 40, function (next, g, noLoss = []) {
      const dead = next(g, noLoss);
      if (active(g))
        for (const snail of hexAll(g).filter((c) => HexItemContent.has(c, "snail")))
          if (dead.some((c) => c.uid === snail.shoreMark)) {
            delete snail.shoreMark;
            mark(g, snail);
          }
      return dead;
    });
    HexRuleHooks.register("shore-expansion", "hexElderPre", 40, function (next, g, p) {
      next(g, p);
      if (!active(g)) return;
      for (const c of trinkets(g, p, "wooden-sign")) g.tasks.push(sourceTask(p, "sign", c));
      for (const c of trinkets(g, p, "chicken-coop")) {
        const options = hexPlayOptions(g, p, { id: id("chicken") });
        hexAsk(
          g,
          p,
          "Chicken Coop",
          options.map((option) => ({
            label: option.label,
            task: sourceTask(p, "chicken", c, { slot: option.slot }),
          })),
        );
      }
    });
    HexRuleHooks.register("shore-expansion", "hexPlaneCombat", 40, function (next, g, p) {
      next(g, p);
      if (!active(g)) return;
      for (const c of mine(g, p)) {
        if (HexItemContent.has(c, "snail")) stack(g, c, "inevitable");
        if (HexItemContent.has(c, "chicken") && coin(g, c)) hexStun(g, c);
      }
    });
    HexRuleHooks.register("shore-expansion", "hexDraw", 40, function (next, g, p, amount = 1) {
      const before = g.players[p].deck.length;
      next(g, p, amount);
      if (!active(g)) return;
      if (g.shoreDrawTurn !== g.turn) {
        g.shoreDrawTurn = g.turn;
        g.shoreDrawCounts = [0, 0];
      }
      const prior = g.shoreDrawCounts[p];
      g.shoreDrawCounts[p] += before - g.players[p].deck.length;
      if (p === g.active && prior < 2 && g.shoreDrawCounts[p] >= 2)
        for (const well of trinkets(g, 1 - p, "well"))
          g.tasks.push(sourceTask(1 - p, "well", well));
    });
    HexRuleHooks.register("shore-expansion", "hexArcanaOptions", 40, function (next, g, p, c) {
      if (!active(g)) return next(g, p, c);
      if (HexItemContent.has(c, "brown-mushroom") || HexItemContent.has(c, "redberry"))
        return units(g, (t) => !HexItemContent.has(c, "brown-mushroom") || t.owner === p).map(
          (t) => ({
            target: t.uid,
            label: hexName(t),
          }),
        );
      if (HexItemContent.has(c, "lily-pad"))
        return g.players[p].board.map((_, slot) => ({ slot, label: "Lily Pad" }));
      return next(g, p, c);
    });
    HexRuleHooks.register(
      "shore-expansion",
      "hexArcanaSpell",
      40,
      function (next, g, p, c, option) {
        if (!active(g)) return next(g, p, c, option);
        const target = hexFind(g, option.target);
        if (HexItemContent.has(c, "brown-mushroom")) {
          if (target && target.owner === p) {
            const heads = coin(g, c);
            hexAffect(
              g,
              p,
              target,
              () => {
                if (heads) hexHeal(g, target, 3);
                else target.attackBonus = (target.attackBonus || 0) - 3;
              },
              true,
              c,
              !heads,
            );
          }
          return;
        }
        if (HexItemContent.has(c, "redberry")) {
          if (target)
            hexAffect(g, p, target, () => HexAlchemy.clean(g, target, false), true, c, false);
          return;
        }
        if (HexItemContent.has(c, "lily-pad")) {
          if (
            Number.isInteger(option.slot) &&
            option.slot >= 0 &&
            option.slot < hexRules(g).slots
          ) {
            g.shoreLilyPads ||= [[], []];
            if (!g.shoreLilyPads[p].includes(option.slot)) g.shoreLilyPads[p].push(option.slot);
            hexVisualEvent(g, "status", {
              source: hexVisualCard(c),
              owner: p,
              slot: option.slot,
              text: "Lily Pad",
              positive: true,
            });
          }
          return;
        }
        return next(g, p, c, option);
      },
    );
    HexRuleHooks.register("shore-expansion", "hexActiveOptions", 40, function (next, g, p) {
      const result = next(g, p);
      if (
        !active(g) ||
        g.active !== p ||
        g.winner !== null ||
        g.choice ||
        g.stack.length ||
        !["pre", "post", "combat"].includes(g.phase)
      )
        return result;
      const main = ["pre", "post"].includes(g.phase);
      for (const c of trinkets(g, p, "wooden-fence"))
        if (main && c.shoreUsed !== g.turn && g.players[p].hand.length)
          for (const t of units(g))
            result.push({
              label: "Wooden Fence · " + hexName(t),
              task: sourceTask(p, "fence", c, { target: t.uid }),
            });
      for (const c of mine(g, p)) {
        if (main && HexItemContent.has(c, "redberry-bush")) {
          const other = g.players[p].board[(c.slot + hexColumns(g)) % hexRules(g).slots];
          if (other)
            result.push({
              label: "Redberry Bush · harvest",
              task: sourceTask(p, "berries", c, { target: other.uid }),
            });
        }
        if (
          HexItemContent.has(c, "snail") &&
          (c.itemStacks?.inevitable || 0) >= 3 &&
          hexFind(g, c.shoreMark)?.owner === 1 - p
        )
          result.push({
            label: "Snail · inevitable",
            task: sourceTask(p, "inevitable", c, { target: c.shoreMark }),
          });
      }
      for (const c of trinkets(g, p, "sand-dollar"))
        for (const t of units(g))
          result.push({
            label: "Sand Dollar · " + hexName(t),
            task: sourceTask(p, "dollar", c, { target: t.uid }),
          });
      return result;
    });
    HexRuleHooks.register("shore-expansion", "hexExecuteTask", 40, function (next, g, j) {
      if (!active(g)) return next(g, j);
      const hadGrave = HexItemContent.has(g.field, "empty-grave");
      try {
        const p = j.owner,
          pl = g.players[p];
        if (j.kind === "draw")
          for (const c of mine(g, p))
            if (HexItemContent.has(c, "redberry-bush")) stack(g, c, "berry");
        if (j.kind === "shore") {
          const c = hexFind(g, j.source) || hexArtifact(g, j.source),
            target = hexFind(g, j.target);
          if (j.op === "well") {
            hexDraw(g, p);
            return;
          }
          if (j.op === "sign") {
            if (c) {
              hexDraw(g, p);
              discardChoice(g, p, c);
            }
            return;
          }
          if (j.op === "chicken") {
            if (c && hexPlayOptions(g, p, { id: id("chicken") }).some((o) => o.slot === j.slot))
              hexElderSummon(g, p, id("chicken"), j.slot);
            return;
          }
          if (j.op === "mark") {
            if (c) {
              delete c.shoreMarkPending;
              if (target && target.owner !== p) c.shoreMark = target.uid;
            }
            return;
          }
          if (j.op === "frog") {
            if (c && target && target.owner === p && hexHasType(target, "Insect")) {
              destroy(g, target);
              if (hexFind(g, c.uid)) c.attackBonus = (c.attackBonus || 0) + 2;
            }
            return;
          }
          if (j.op === "fence") {
            if (c && c.shoreUsed !== g.turn && target)
              discardChoice(g, p, c, "fencePay", { unit: target.uid });
            return;
          }
          if (j.op === "discard" || j.op === "fencePay") {
            const index = pl.hand.findIndex((a) => a.uid === j.target);
            if (index >= 0 && (j.op !== "fencePay" || (c && c.shoreUsed !== g.turn))) {
              const card = pl.hand.splice(index, 1)[0];
              pl.discard.push(card);
              hexVisualEvent(g, "discard", hexVisualCard(card));
              if (j.op === "fencePay") {
                c.shoreUsed = g.turn;
                const t = hexFind(g, j.unit);
                if (t) hexAffect(g, p, t, () => hexShield(g, t, 2), true, c, false);
              }
            }
            return;
          }
          if (j.op === "berries") {
            if (
              c &&
              HexItemContent.has(c, "redberry-bush") &&
              target &&
              target.owner === p &&
              target.slot % hexColumns(g) === c.slot % hexColumns(g)
            ) {
              const amount = c.itemStacks?.berry || 0;
              destroy(g, c);
              if (hexFind(g, target.uid)) target.attackBonus = (target.attackBonus || 0) + amount;
            }
            return;
          }
          if (j.op === "inevitable") {
            if (
              c &&
              (c.itemStacks?.inevitable || 0) >= 3 &&
              target &&
              target.uid === c.shoreMark &&
              target.owner !== p
            ) {
              c.itemStacks.inevitable -= 3;
              hexAffect(g, p, target, () => destroy(g, target), true, c, true);
            }
            return;
          }
          if (j.op === "dollar") {
            if (c && target && sacrificeTrinket(g, c))
              hexAffect(g, p, target, () => hexReturn(g, target), true, c, target.owner !== p);
            return;
          }
        }
        const equipped =
          j.kind === "play" && hexDef(j.card).subtype === "Equipment"
            ? hexFind(g, j.option.target)
            : null;
        const result = next(g, j);
        if (
          equipped &&
          hexHasType(equipped, "Crustacean") &&
          HexItemExpansion.gear(equipped).some((a) => a.uid === j.card.uid)
        )
          for (const shell of trinkets(g, p, "seashell")) hexDraw(g, p);
        return result;
      } finally {
        HexTownExpansion.emptyGrave(g, hadGrave);
      }
    });
    HexRuleHooks.register("shore-expansion", "hexResetInstance", 40, function (next, c) {
      next(c);
      for (const key of ["shoreUsed", "shoreMark", "shoreMarkPending"]) delete c[key];
    });
    HexRuleHooks.register("shore-expansion", "hexBotChoiceScore", 40, function (next, g, option) {
      const j = option.task;
      if (!active(g) || j?.kind !== "shore") return next(g, option);
      const target = hexFind(g, j.target);
      if (j.op === "frog") return target ? 3 - hexBotCardValue(g, target) : -100;
      if (j.op === "mark" || j.op === "inevitable") return target ? hexBotCardValue(g, target) : 0;
      if (j.op === "dollar")
        return target
          ? target.owner === j.owner
            ? -hexBotCardValue(g, target)
            : hexBotCardValue(g, target)
          : 0;
      if (j.op === "berries")
        return target ? 4 + (hexFind(g, j.source)?.itemStacks?.berry || 0) : 0;
      if (j.op === "fence") return target ? (target.owner === j.owner ? 4 : -8) : 0;
      if (j.op === "discard" || j.op === "fencePay") {
        const card = g.players[j.owner].hand.find((c) => c.uid === j.target);
        return card ? -hexBotCardValue(g, card) : 0;
      }
      return 2;
    });
    HexRuleHooks.register(
      "shore-expansion",
      "hexArcanaBotScore",
      40,
      function (next, g, p, c, option) {
        if (!active(g)) return next(g, p, c, option);
        const target = hexFind(g, option.target);
        if (HexItemContent.has(c, "brown-mushroom"))
          return target && target.owner === p
            ? Math.min(3, hexStats(g, target).maxHp - target.hp) - 1
            : -100;
        if (HexItemContent.has(c, "redberry"))
          return target &&
            target.owner === p &&
            ["stunUntil", "burn", "itemSleep"].some((k) => target[k])
            ? 5
            : -3;
        if (HexItemContent.has(c, "lily-pad")) return plPadScore(g, p, option.slot);
        return next(g, p, c, option);
      },
    );

    HexRuleHooks.register("shore-expansion", "dispatch", 40, function (next, command) {
      const result = next(command);
      if (!result.state) return result;
      const cards = result.state.players.flatMap((player) => player.board.filter(Boolean));
      for (const c of cards) {
        if (HexItemContent.has(c, "snail") && c.shoreMark) {
          const marked = cards.find((target) => target.uid === c.shoreMark);
          if (marked)
            c.statuses.push({
              id: "shore-mark",
              name: "Marked: " + hexName(marked),
              value: 0,
              description: "This is Snail’s selected enemy for its Inevitable ability.",
            });
        }
        for (const status of c.statuses || []) {
          if (status.id === "stack-berry")
            status.description =
              "Sacrifice Redberry Bush to grant its lane partner this much Attack.";
          if (status.id === "stack-inevitable")
            status.description = "Spend 3 to destroy Snail’s marked enemy.";
        }
      }
      return result;
    });
  }
  function plPadScore(g, p, slot) {
    const c = g.players[p].board[slot];
    return (
      (g.shoreLilyPads?.[p]?.includes(slot) ? -5 : 1) + (c && hexHasType(c, "Amphibean") ? 4 : 0)
    );
  }
  return { install };
})();
