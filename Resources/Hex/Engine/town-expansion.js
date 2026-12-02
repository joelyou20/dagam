"use strict";
/* Town cards use serializable tasks and the standard battle event/choice lifecycle. */
globalThis.HexTownExpansion = (() => {
  const id = (key) => HexItemContent.cardId(key);
  HexItemContent.declare("town-expansion", [
    "lynx",
    "ocelot",
    "cat-tree",
    "catnip",
    "mosquito",
    "dragonfly",
    "tombstone",
    "empty-grave",
    "shovel",
    "catfish",
    "fishing-pole",
    "wooden-stool",
    "wagon-wheel",
    "saddle",
    "brick",
    "turnip",
    "turnip-seeds",
    "melon",
    "melon-seeds",
  ]);
  const active = (g) => !!g.context?.alchemy;
  const task = (owner, op, extra = {}) => ({ kind: "town", owner, op, ...extra });
  const gear = (c) => HexItemExpansion.gear(c);
  const trinkets = (g, p, n) => g.players[p].artifacts.filter((c) => HexItemContent.has(c, n));
  const units = (g, test = () => true) => hexAll(g).filter((c) => hexSpellTargetable(c) && test(c));
  function chooseUnit(g, p, source, op, extra = {}, test = () => true, optional = false) {
    hexAsk(
      g,
      p,
      hexName(source),
      units(g, test).map((c) => ({
        label: hexName(c),
        task: task(p, op, {
          source: source.uid,
          target: c.uid,
          visualSource: hexVisualCard(source),
          ...extra,
        }),
      })),
      optional,
    );
  }
  function exile(g, c) {
    for (const player of g.players)
      for (const zone of ["hand", "deck", "discard"])
        player[zone] = player[zone].filter((card) => card.uid !== c.uid);
    hexRemoveFromGame(g, c);
  }
  function emptyGrave(g, wasActive = false) {
    if (!wasActive && !HexItemContent.has(g.field, "empty-grave")) return;
    for (const player of g.players) for (const card of [...player.discard]) exile(g, card);
  }
  function addStack(g, c, name, amount = 1) {
    c.itemStacks ||= {};
    for (let i = 0; i < amount; i++) {
      c.itemStacks[name] = (c.itemStacks[name] || 0) + 1;
      if (name === "hearty")
        for (const seed of trinkets(g, c.owner, "turnip-seeds")) hexHeal(g, c, c.itemStacks.hearty);
    }
    hexVisualEvent(g, "status", {
      ...hexVisualCard(c),
      text: name + " +" + amount,
      positive: true,
    });
  }
  function stackChoices(g, p, seed) {
    return units(g).flatMap((c) =>
      Object.entries(c.itemStacks || {})
        .filter(([, n]) => n > 0)
        .map(([name]) => ({
          label: hexName(c) + " · " + name,
          task: task(p, "increaseStack", {
            target: c.uid,
            name,
            visualSource: hexVisualCard(seed),
          }),
        })),
    );
  }
  function recordSpell(g, p, c) {
    if (g.townSpells?.turn !== g.turn) g.townSpells = { turn: g.turn, count: 0 };
    g.townSpells.count++;
    c.townCountedTurn = g.turn;
    for (const seed of trinkets(g, p, "melon-seeds"))
      hexAsk(g, p, "Melon Seeds", stackChoices(g, p, seed), true);
  }
  function stripGear(g, bearer, equipment) {
    if (bearer.eq?.uid === equipment.uid) bearer.eq = null;
    bearer.itemGear = (bearer.itemGear || []).filter((c) => c.uid !== equipment.uid);
    exile(g, equipment);
  }
  function shovel(g, source, equipment) {
    stripGear(g, source, equipment);
    hexAsk(
      g,
      source.owner,
      "Shovel · recover an Insect",
      g.players[source.owner].discard
        .filter((c) => hexType(c, "Creature") && hexHasType(c, "Insect"))
        .map((c) => ({
          label: hexName(c),
          task: task(source.owner, "recover", {
            target: c.uid,
            visualSource: hexVisualCard(equipment),
          }),
        })),
    );
  }
  function install() {
    for (const k of [
      {
        id: "inanimate",
        name: "Inanimate",
        description: "Cannot attack; can still retaliate when attacked.",
      },
      { id: "doomed", name: "Doomed", description: "Sacrifice this unit at end of turn." },
    ])
      if (!HEX_KEYWORDS.some((entry) => entry.id === k.id)) HEX_KEYWORDS.push(k);
    HexRuleHooks.register("town-expansion", "hexReady", 30, function (next, g, c) {
      return next(g, c) && (!active(g) || !hexKeyword(c, "inanimate"));
    });
    HexRuleHooks.register("town-expansion", "hexStats", 30, function (next, g, c, skip = false) {
      const value = next(g, c, skip);
      if (!active(g)) return value;
      const bonus = Math.max(hexKeyword(c, "stalwart"), hexElderKeyword(g, c, "stalwart"));
      return {
        ...value,
        attack:
          value.attack +
          (bonus &&
          !g.players[c.owner].board.some(
            (other) =>
              other && other.uid !== c.uid && other.slot % hexColumns(g) === c.slot % hexColumns(g),
          )
            ? bonus
            : 0),
      };
    });
    HexRuleHooks.register("town-expansion", "hexRefresh", 30, function (next, g) {
      if (active(g))
        for (const c of hexAll(g)) {
          const present = gear(c)
            .filter((equipment) => hexDef(equipment).ward_grant > 0)
            .map((equipment) => equipment.uid);
          c.townWardGear ||= {};
          for (const [uid, remaining] of Object.entries(c.townWardGear))
            if (!present.includes(uid)) {
              c.wardRemaining = Math.max(0, hexWardRemaining(c) - remaining);
              delete c.townWardGear[uid];
            }
          for (const uid of present)
            if (!(uid in c.townWardGear)) {
              const amount = hexDef(gear(c).find((equipment) => equipment.uid === uid)).ward_grant;
              c.wardRemaining = hexWardRemaining(c) + amount;
              c.townWardGear[uid] = amount;
            }
        }
      return next(g);
    });
    HexRuleHooks.register(
      "town-expansion",
      "hexAffect",
      30,
      function (
        next,
        g,
        owner,
        target,
        effect,
        special = false,
        source = g.effectSource,
        harmful = owner !== target?.owner,
      ) {
        const before = target ? hexWardRemaining(target) : 0;
        const result = next(g, owner, target, effect, special, source, harmful);
        if (active(g) && target && before > hexWardRemaining(target)) {
          const uid = Object.keys(target.townWardGear || {}).find(
            (key) => target.townWardGear[key] > 0,
          );
          if (uid) target.townWardGear[uid]--;
        }
        return result;
      },
    );
    HexRuleHooks.register("town-expansion", "hexArcanaCast", 30, function (next, g, p, c, option) {
      const result = next(g, p, c, option);
      if (active(g)) recordSpell(g, p, c);
      return result;
    });
    HexRuleHooks.register("town-expansion", "hexEntry", 30, function (next, g, c) {
      next(g, c);
      if (!active(g) || !hexFind(g, c.uid)) return;
      const allies = g.players[c.owner].board.filter((other) => other && other.uid !== c.uid);
      if (HexItemContent.has(c, "tomcat") && allies.some((other) => hexHasType(other, "Cat")))
        hexElderGrant(g, c, "sprint", 1, 1000000000);
      if (HexItemContent.has(c, "dragonfly")) c.sacrificeAtEnd = g.turn;
      if (HexItemContent.has(c, "catfish")) {
        if (allies.some((other) => hexHasType(other, "Cat")))
          c.attackBonus = (c.attackBonus || 0) + 2;
        if (allies.some((other) => hexHasType(other, "Fish"))) hexShield(g, c, 2);
      }
      if (HexItemContent.has(c, "ocelot"))
        hexAsk(
          g,
          c.owner,
          "Ocelot · find a Cat",
          g.players[c.owner].deck
            .filter((card) => hexType(card, "Creature") && hexHasType(card, "Cat"))
            .flatMap((card) =>
              hexPlayOptions(g, c.owner, card).map((option) => ({
                label: hexName(card),
                preview: card.id,
                task: task(c.owner, "putCat", {
                  target: card.uid,
                  slot: option.slot,
                  source: c.uid,
                  visualSource: hexVisualCard(c),
                }),
              })),
            ),
        );
    });
    HexRuleHooks.register("town-expansion", "hexArcanaOptions", 30, function (next, g, p, c) {
      if (!active(g)) return next(g, p, c);
      if (["catnip", "brick", "turnip", "melon"].some((n) => HexItemContent.has(c, n)))
        return units(g, (unit) => !HexItemContent.has(c, "catnip") || hexHasType(unit, "Cat")).map(
          (unit) => ({
            target: unit.uid,
            label: hexName(unit),
          }),
        );
      if (HexItemContent.has(c, "wagon-wheel")) return [{ label: "Both players draw a new hand" }];
      return next(g, p, c);
    });
    HexRuleHooks.register("town-expansion", "hexArcanaSpell", 30, function (next, g, p, c, option) {
      if (!active(g)) return next(g, p, c, option);
      if (HexItemContent.has(c, "wagon-wheel")) {
        for (const player of g.players) {
          player.discard.push(...player.hand);
          player.hand = [];
        }
        emptyGrave(g);
        hexDraw(g, 0, 5);
        hexDraw(g, 1, 5);
        return;
      }
      const target = hexFind(g, option?.target);
      if (["catnip", "brick", "turnip", "melon"].some((n) => HexItemContent.has(c, n))) {
        if (!target) return;
        hexAffect(
          g,
          p,
          target,
          () => {
            if (HexItemContent.has(c, "catnip")) {
              hexBuff(g, target, hexStats(g, target).attack);
              target.townCatnipDue = g.turn;
            }
            if (HexItemContent.has(c, "brick")) hexShield(g, target, 1);
            if (HexItemContent.has(c, "turnip")) {
              addStack(g, target, "hearty");
              hexShield(g, target, target.itemStacks.hearty);
            }
            if (HexItemContent.has(c, "melon"))
              hexElderGrant(g, target, "stalwart", g.townSpells?.count || 1, g.turn);
          },
          true,
          c,
          false,
        );
        return;
      }
      return next(g, p, c, option);
    });
    HexRuleHooks.register("town-expansion", "hexDamageBatch", 30, function (next, g, hits) {
      if (!active(g)) return next(g, hits);
      const split = hits.flatMap((hit) => {
        const target = hexFind(g, hit.target);
        const back =
          target &&
          target.slot < hexColumns(g) &&
          g.players[target.owner].board[target.slot + hexColumns(g)];
        if (
          target &&
          back &&
          gear(target).some((c) => HexItemContent.has(c, "saddle")) &&
          !hit.townSplit
        ) {
          const amount = Math.floor(hit.amount / 2);
          return [
            { ...hit, amount, townSplit: true },
            { ...hit, amount, target: back.uid, townSplit: true },
          ];
        }
        return [hit];
      });
      const events = next(g, split);
      if (g.winner === null)
        for (const event of events)
          if (event.combat && HexItemContent.has(event.source, "mosquito") && event.actual > 0)
            chooseUnit(g, event.source.owner, event.source, "heal", { amount: event.actual });
      return events;
    });
    HexRuleHooks.register("town-expansion", "hexDeaths", 30, function (next, g, noLoss = []) {
      if (!active(g)) return next(g, noLoss);
      const sources = new Map(
        hexAll(g).map((c) => [c.uid, { ...c, itemGear: [...(c.itemGear || [])] }]),
      );
      const dead = next(g, noLoss);
      emptyGrave(g);
      for (const c of dead) {
        for (const tomb of trinkets(g, c.owner, "tombstone")) addStack(g, tomb, "rip");
        const source = sources.get(c.lastSource);
        if (source && source.owner !== c.owner && g.winner === null)
          for (const tool of gear(source).filter((equipment) =>
            HexItemContent.has(equipment, "shovel"),
          )) {
            const live = hexFind(g, source.uid) || source;
            shovel(g, live, tool);
          }
      }
      return dead;
    });
    HexRuleHooks.register("town-expansion", "hexActiveOptions", 30, function (next, g, p) {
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
      for (const c of trinkets(g, p, "tombstone").filter(
        (card) => (card.itemStacks?.rip || 0) >= 3,
      ))
        result.push({
          label: "Tombstone · draw a card",
          preview: c.id,
          task: task(p, "tombstone", { source: c.uid }),
        });
      return result;
    });
    HexRuleHooks.register("town-expansion", "hexExecuteTask", 30, function (next, g, j) {
      if (!active(g)) return next(g, j);
      const hadGrave = HexItemContent.has(g.field, "empty-grave");
      const p = j.owner,
        pl = g.players[p];
      try {
        if (j.kind === "play" && hexType(j.card, "Spell")) {
          if (j.card.townCountedTurn !== g.turn) recordSpell(g, p, j.card);
          const target = hexFind(g, j.option?.target);
          const trees =
            target && target.owner !== p && hexHasType(target, "Cat")
              ? trinkets(g, target.owner, "cat-tree").filter(
                  (c) => (c.itemStacks?.scratch || 0) > 0,
                )
              : [];
          if (!j.townScratchDecision && trees.length) {
            const options = trees.map((tree) => ({
              label: "Cat Tree · ignore the Spell",
              task: task(target.owner, "scratch", {
                source: tree.uid,
                original: { ...j, townScratchDecision: true },
                visualSource: hexVisualCard(tree),
              }),
            }));
            options.push({
              label: "Let the Spell resolve",
              task: { ...j, townScratchDecision: true },
            });
            hexAsk(g, target.owner, "Protect " + hexName(target) + "?", options);
            return;
          }
        }
        if (j.kind === "endTurn")
          for (const c of hexAll(g))
            if (c.townCatnipDue === g.turn) {
              hexStun(g, c);
              c.stunUntil = Math.max(c.stunUntil || 0, hexNextOwnerEnd(g, c.owner));
              delete c.townCatnipDue;
            }
        if (j.kind === "attackTrigger") {
          const c = hexFind(g, j.attacker);
          if (c)
            for (const pole of gear(c).filter((equipment) =>
              HexItemContent.has(equipment, "fishing-pole"),
            ))
              chooseUnit(
                g,
                c.owner,
                pole,
                "returnFish",
                {},
                (unit) => hexHasType(unit, "Fish"),
                true,
              );
        }
        if (j.kind === "town") {
          const source = hexFind(g, j.source) || hexArtifact(g, j.source);
          const target = hexFind(g, j.target);
          if (j.op === "scratch") {
            if (HexItemContent.has(source, "cat-tree") && (source.itemStacks?.scratch || 0) > 0) {
              source.itemStacks.scratch--;
              g.players[j.original.owner].discard.push(j.original.card);
              hexVisualEvent(g, "counter", {
                source: hexVisualCard(source),
                target: hexVisualCard(j.original.card),
              });
            } else g.tasks.unshift(j.original);
            return;
          }
          if (j.op === "tombstone") {
            if (source?.owner === p && (source.itemStacks?.rip || 0) >= 3) {
              source.itemStacks.rip -= 3;
              hexDraw(g, p);
            }
            return;
          }
          if (j.op === "putCat") {
            const index = pl.deck.findIndex(
              (c) => c.uid === j.target && hexType(c, "Creature") && hexHasType(c, "Cat"),
            );
            const c = pl.deck[index];
            if (
              index >= 0 &&
              !pl.board[j.slot] &&
              hexPlayOptions(g, p, c).some((option) => option.slot === j.slot)
            ) {
              pl.deck.splice(index, 1);
              hexExecuteTask(g, { kind: "play", owner: p, card: c, option: { slot: j.slot } });
              pl.deck = hexShuffle(g, pl.deck);
            }
            return;
          }
          if (j.op === "recover") {
            const index = pl.discard.findIndex(
              (c) => c.uid === j.target && hexType(c, "Creature") && hexHasType(c, "Insect"),
            );
            if (index >= 0) {
              const c = pl.discard.splice(index, 1)[0];
              hexResetInstance(c);
              c.owner = p;
              pl.hand.push(c);
            }
            return;
          }
          if (j.op === "returnFish") {
            if (target && hexHasType(target, "Fish"))
              hexAffect(g, p, target, () => hexReturn(g, target), true, j.visualSource);
            return;
          }
          if (j.op === "heal") {
            if (target)
              hexAffect(
                g,
                p,
                target,
                () => hexHeal(g, target, j.amount),
                true,
                j.visualSource,
                false,
              );
            return;
          }
          if (j.op === "increaseStack") {
            if (target && target.itemStacks?.[j.name] > 0)
              hexAffect(
                g,
                p,
                target,
                () => addStack(g, target, j.name),
                true,
                j.visualSource,
                false,
              );
            return;
          }
        }
        const recycled =
          j.kind === "item" && j.op === "recycle"
            ? pl.discard.find((c) => c.uid === j.cardUid)
            : null;
        const result = next(g, j);
        if (recycled?.itemRecycled && !pl.discard.some((c) => c.uid === recycled.uid))
          for (const cat of pl.board.filter((c) => HexItemContent.has(c, "alley-cat"))) {
            cat.attackBonus = (cat.attackBonus || 0) + 1;
            hexVisualEvent(g, "status", { ...hexVisualCard(cat), text: "+1 ATK", positive: true });
          }
        if (
          j.kind === "play" &&
          HexItemContent.has(j.card, "cat-tree") &&
          pl.artifacts.some((c) => c?.uid === j.card.uid)
        )
          j.card.itemStacks = { scratch: 3 };
        return result;
      } finally {
        emptyGrave(g, hadGrave);
      }
    });
    HexRuleHooks.register("town-expansion", "hexResetInstance", 30, function (next, c) {
      next(c);
      for (const key of ["itemStacks", "townCatnipDue", "townWardGear", "townCountedTurn"])
        delete c[key];
    });
    HexRuleHooks.register(
      "town-expansion",
      "hexArcanaBotScore",
      30,
      function (next, g, p, c, option) {
        if (!active(g)) return next(g, p, c, option);
        const target = hexFind(g, option?.target);
        if (["catnip", "brick", "turnip", "melon"].some((n) => HexItemContent.has(c, n)))
          return target
            ? (target.owner === p ? 1 : -1) *
                (HexItemContent.has(c, "catnip") ? hexStats(g, target).attack : 4)
            : -100;
        if (HexItemContent.has(c, "wagon-wheel"))
          return g.players[p].hand.length < 3 && g.players[p].deck.length >= 5 ? 8 : -6;
        return next(g, p, c, option);
      },
    );
    HexRuleHooks.register("town-expansion", "hexBotChoiceScore", 30, function (next, g, option) {
      const j = option.task;
      if (!active(g) || j?.kind !== "town") return next(g, option);
      const c = hexFind(g, j.target);
      if (j.op === "heal")
        return c
          ? (c.owner === j.owner ? 1 : -1) * Math.min(j.amount, hexStats(g, c).maxHp - c.hp)
          : -100;
      if (j.op === "returnFish")
        return c ? (c.owner !== j.owner ? hexBotCardValue(g, c) : c.hp < 2 ? 3 : -5) : -100;
      if (j.op === "increaseStack") return c ? (c.owner === j.owner ? 5 : -8) : -100;
      if (j.op === "putCat") {
        const card = g.players[j.owner].deck.find((c) => c.uid === j.target);
        return card ? hexBotCardValue(g, card) : -100;
      }
      if (j.op === "tombstone") return 8;
      if (j.op === "scratch") {
        const original = j.original;
        return hexArcanaBotScore(g, original.owner, original.card, original.option) > 0 ? 8 : -8;
      }
      if (j.op === "recover") return 7;
      return next(g, option);
    });

    HexRuleHooks.register("town-expansion", "dispatch", 30, function (next, command) {
      const result = next(command);
      if (result.state)
        for (const player of result.state.players)
          for (const c of [...player.board, ...player.artifacts].filter(Boolean)) {
            c.statuses ||= [];
            for (const [name, value] of Object.entries(c.itemStacks || {}))
              if (value > 0)
                c.statuses.push({
                  id: "stack-" + name,
                  name: name === "rip" ? "RIP" : name[0].toUpperCase() + name.slice(1),
                  value,
                  description:
                    name === "hearty"
                      ? "Increases Turnip Shield and Turnip Seeds healing."
                      : name === "scratch"
                        ? "Cat Tree can consume a stack to ignore an enemy Spell targeting a friendly Cat."
                        : "Consume three stacks to draw a card.",
                });
            if (c.townCatnipDue != null)
              c.statuses.push({
                id: "catnip",
                name: "Catnip",
                description: "Will gain Stun at end of turn.",
                value: 0,
              });
          }
      return result;
    });
  }
  return { install, addStack, emptyGrave };
})();
