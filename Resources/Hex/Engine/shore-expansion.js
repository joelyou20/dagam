"use strict";
/* Shore and homestead cards use saved tasks for costs, choices, marks and summons. */
globalThis.HexShoreExpansion = (() => {
  const id = (n) => "IT-" + String(n).padStart(3, "0");
  const active = (g) => !!g.context?.alchemy;
  const task = (owner, op, extra = {}) => ({ kind: "shore", owner, op, ...extra });
  const trinkets = (g, p, n) => (g.players[p]?.artifacts || []).filter((c) => c?.id === id(n));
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
    const old = {
      entry: hexEntry,
      options: hexArcanaOptions,
      spell: hexArcanaSpell,
      execute: hexExecuteTask,
      actions: hexActiveOptions,
      keyword: hexElderKeyword,
      canHit: hexElderCanHit,
      stats: hexStats,
      draw: hexDraw,
      pre: hexElderPre,
      combat: hexPlaneCombat,
      deaths: hexDeaths,
      stun: hexStun,
      reset: hexResetInstance,
      refresh: hexRefresh,
      choice: hexBotChoiceScore,
      bot: hexArcanaBotScore,
    };
    HexItemExpansion.capacityBonus = (g) => (active(g) && g.field?.id === id(74) ? 1 : 0);
    hexElderKeyword = function (g, c, key) {
      let value = old.keyword(g, c, key);
      if (!active(g)) return value;
      if (key === "ambush" && g.field?.id === id(61) && hexType(c, "Creature"))
        value = Math.max(value, 1);
      if (key === "reflect" && g.field?.id === id(63) && c.shield > 0) value = Math.max(value, 1);
      if (key === "resilient" && hexHasType(c, "Crustacean") && trinkets(g, c.owner, 70).length)
        value = Math.max(value, 1);
      return value;
    };
    hexStats = function (g, c, skip = false) {
      const result = old.stats(g, c, skip);
      if (active(g) && g.shoreLilyPads?.[c.owner]?.includes(c.slot) && hexHasType(c, "Amphibean"))
        result.attack++;
      return result;
    };
    hexStun = function (g, c) {
      if (active(g) && c?.id === id(76) && mine(g, c.owner).some((a) => a.id === id(77))) return;
      return old.stun(g, c);
    };
    hexElderCanHit = function (g, hit, target) {
      if (active(g) && g.field?.id === id(62) && hit.combat && hit.amount < 2) return false;
      return old.canHit(g, hit, target);
    };
    hexEntry = function (g, c) {
      old.entry(g, c);
      if (!active(g) || !hexFind(g, c.uid)) return;
      if (c.id === id(67))
        chooseUnit(
          g,
          c.owner,
          c,
          "frog",
          (t) => t.owner === c.owner && t.uid !== c.uid && hexHasType(t, "Insect"),
          true,
        );
      if (c.id === id(68)) mark(g, c);
      if (c.id === id(78))
        for (const ally of mine(g, c.owner))
          if (ally.uid !== c.uid && ally.slot >= hexColumns(g))
            ally.attackBonus = (ally.attackBonus || 0) + 1;
      // A Snail played into an empty enemy field chooses once an enemy arrives.
      for (const snail of hexAll(g).filter((a) => a.id === id(68) && !a.shoreMark)) mark(g, snail);
    };
    hexDeaths = function (g, noLoss = []) {
      const dead = old.deaths(g, noLoss);
      if (active(g))
        for (const snail of hexAll(g).filter((c) => c.id === id(68)))
          if (dead.some((c) => c.uid === snail.shoreMark)) {
            delete snail.shoreMark;
            mark(g, snail);
          }
      return dead;
    };
    hexElderPre = function (g, p) {
      old.pre(g, p);
      if (!active(g)) return;
      for (const c of trinkets(g, p, 73)) g.tasks.push(sourceTask(p, "sign", c));
      for (const c of trinkets(g, p, 75)) {
        const options = hexPlayOptions(g, p, { id: id(76) });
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
    };
    hexPlaneCombat = function (g, p) {
      old.combat(g, p);
      if (!active(g)) return;
      for (const c of mine(g, p)) {
        if (c.id === id(68)) stack(g, c, "inevitable");
        if (c.id === id(76) && coin(g, c)) hexStun(g, c);
      }
    };
    hexDraw = function (g, p, amount = 1) {
      const before = g.players[p].deck.length;
      old.draw(g, p, amount);
      if (!active(g)) return;
      if (g.shoreDrawTurn !== g.turn) {
        g.shoreDrawTurn = g.turn;
        g.shoreDrawCounts = [0, 0];
      }
      const prior = g.shoreDrawCounts[p];
      g.shoreDrawCounts[p] += before - g.players[p].deck.length;
      if (p === g.active && prior < 2 && g.shoreDrawCounts[p] >= 2)
        for (const well of trinkets(g, 1 - p, 79)) g.tasks.push(sourceTask(1 - p, "well", well));
    };
    hexArcanaOptions = function (g, p, c) {
      if (!active(g)) return old.options(g, p, c);
      if (c.id === id(58) || c.id === id(59))
        return units(g, (t) => c.id !== id(58) || t.owner === p).map((t) => ({
          target: t.uid,
          label: hexName(t),
        }));
      if (c.id === id(66))
        return g.players[p].board.map((_, slot) => ({ slot, label: "Lily Pad" }));
      return old.options(g, p, c);
    };
    hexArcanaSpell = function (g, p, c, option) {
      if (!active(g)) return old.spell(g, p, c, option);
      const target = hexFind(g, option.target);
      if (c.id === id(58)) {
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
      if (c.id === id(59)) {
        if (target)
          hexAffect(g, p, target, () => HexAlchemy.clean(g, target, false), true, c, false);
        return;
      }
      if (c.id === id(66)) {
        if (Number.isInteger(option.slot) && option.slot >= 0 && option.slot < hexRules(g).slots) {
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
      return old.spell(g, p, c, option);
    };
    hexActiveOptions = function (g, p) {
      const result = old.actions(g, p);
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
      for (const c of trinkets(g, p, 57))
        if (main && c.shoreUsed !== g.turn && g.players[p].hand.length)
          for (const t of units(g))
            result.push({
              label: "Wooden Fence · " + hexName(t),
              task: sourceTask(p, "fence", c, { target: t.uid }),
            });
      for (const c of mine(g, p)) {
        if (main && c.id === id(60)) {
          const other = g.players[p].board[(c.slot + hexColumns(g)) % hexRules(g).slots];
          if (other)
            result.push({
              label: "Redberry Bush · harvest",
              task: sourceTask(p, "berries", c, { target: other.uid }),
            });
        }
        if (
          c.id === id(68) &&
          (c.itemStacks?.inevitable || 0) >= 3 &&
          hexFind(g, c.shoreMark)?.owner === 1 - p
        )
          result.push({
            label: "Snail · inevitable",
            task: sourceTask(p, "inevitable", c, { target: c.shoreMark }),
          });
      }
      for (const c of trinkets(g, p, 72))
        for (const t of units(g))
          result.push({
            label: "Sand Dollar · " + hexName(t),
            task: sourceTask(p, "dollar", c, { target: t.uid }),
          });
      return result;
    };
    hexExecuteTask = function (g, j) {
      if (!active(g)) return old.execute(g, j);
      const hadGrave = g.field?.id === id(45);
      try {
        const p = j.owner,
          pl = g.players[p];
        if (j.kind === "draw")
          for (const c of mine(g, p)) if (c.id === id(60)) stack(g, c, "berry");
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
            if (c && hexPlayOptions(g, p, { id: id(76) }).some((o) => o.slot === j.slot))
              hexElderSummon(g, p, id(76), j.slot);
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
              c.id === id(60) &&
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
        const result = old.execute(g, j);
        if (
          equipped &&
          hexHasType(equipped, "Crustacean") &&
          HexItemExpansion.gear(equipped).some((a) => a.uid === j.card.uid)
        )
          for (const shell of trinkets(g, p, 71)) hexDraw(g, p);
        return result;
      } finally {
        HexTownExpansion.emptyGrave(g, hadGrave);
      }
    };
    hexResetInstance = function (c) {
      old.reset(c);
      for (const key of ["shoreUsed", "shoreMark", "shoreMarkPending"]) delete c[key];
    };
    hexBotChoiceScore = function (g, option) {
      const j = option.task;
      if (!active(g) || j?.kind !== "shore") return old.choice(g, option);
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
    };
    hexArcanaBotScore = function (g, p, c, option) {
      if (!active(g)) return old.bot(g, p, c, option);
      const target = hexFind(g, option.target);
      if (c.id === id(58))
        return target && target.owner === p
          ? Math.min(3, hexStats(g, target).maxHp - target.hp) - 1
          : -100;
      if (c.id === id(59))
        return target &&
          target.owner === p &&
          ["stunUntil", "burn", "itemSleep"].some((k) => target[k])
          ? 5
          : -3;
      if (c.id === id(66)) return plPadScore(g, p, option.slot);
      return old.bot(g, p, c, option);
    };
    const base = Hex;
    globalThis.Hex = {
      ...base,
      dispatch(command) {
        const result = base.dispatch(command);
        if (!result.state) return result;
        const cards = result.state.players.flatMap((player) => player.board.filter(Boolean));
        for (const c of cards) {
          if (c.id === id(68) && c.shoreMark) {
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
      },
    };
  }
  function plPadScore(g, p, slot) {
    const c = g.players[p].board[slot];
    return (
      (g.shoreLilyPads?.[p]?.includes(slot) ? -5 : 1) + (c && hexHasType(c, "Amphibean") ? 4 : 0)
    );
  }
  return { install };
})();
