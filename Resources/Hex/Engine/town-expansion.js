"use strict";
/* Town cards use serializable tasks and the standard battle event/choice lifecycle. */
globalThis.HexTownExpansion = (() => {
  const id = (n) => "IT-" + String(n).padStart(3, "0");
  const active = (g) => !!g.context?.alchemy;
  const task = (owner, op, extra = {}) => ({ kind: "town", owner, op, ...extra });
  const gear = (c) => HexItemExpansion.gear(c);
  const trinkets = (g, p, n) => g.players[p].artifacts.filter((c) => c?.id === id(n));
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
    if (!wasActive && g.field?.id !== id(45)) return;
    for (const player of g.players) for (const card of [...player.discard]) exile(g, card);
  }
  function addStack(g, c, name, amount = 1) {
    c.itemStacks ||= {};
    for (let i = 0; i < amount; i++) {
      c.itemStacks[name] = (c.itemStacks[name] || 0) + 1;
      if (name === "hearty")
        for (const seed of trinkets(g, c.owner, 54)) hexHeal(g, c, c.itemStacks.hearty);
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
    for (const seed of trinkets(g, p, 56))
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
    const old = {
      execute: hexExecuteTask,
      options: hexArcanaOptions,
      spell: hexArcanaSpell,
      entry: hexEntry,
      deaths: hexDeaths,
      damage: hexDamageBatch,
      stats: hexStats,
      ready: hexReady,
      actions: hexActiveOptions,
      reset: hexResetInstance,
      affect: hexAffect,
      cast: hexArcanaCast,
      refresh: hexRefresh,
      bot: hexArcanaBotScore,
      choice: hexBotChoiceScore,
    };
    for (const k of [
      {
        id: "inanimate",
        name: "Inanimate",
        description: "Cannot attack; can still retaliate when attacked.",
      },
      { id: "doomed", name: "Doomed", description: "Sacrifice this unit at end of turn." },
    ])
      if (!HEX_KEYWORDS.some((entry) => entry.id === k.id)) HEX_KEYWORDS.push(k);
    hexReady = (g, c) => old.ready(g, c) && (!active(g) || !hexKeyword(c, "inanimate"));
    hexStats = function (g, c, skip = false) {
      const value = old.stats(g, c, skip);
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
    };
    hexRefresh = function (g) {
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
      return old.refresh(g);
    };
    hexAffect = function (
      g,
      owner,
      target,
      effect,
      special = false,
      source = g.effectSource,
      harmful = owner !== target?.owner,
    ) {
      const before = target ? hexWardRemaining(target) : 0;
      const result = old.affect(g, owner, target, effect, special, source, harmful);
      if (active(g) && target && before > hexWardRemaining(target)) {
        const uid = Object.keys(target.townWardGear || {}).find(
          (key) => target.townWardGear[key] > 0,
        );
        if (uid) target.townWardGear[uid]--;
      }
      return result;
    };
    hexArcanaCast = function (g, p, c, option) {
      const result = old.cast(g, p, c, option);
      if (active(g)) recordSpell(g, p, c);
      return result;
    };
    hexEntry = function (g, c) {
      old.entry(g, c);
      if (!active(g) || !hexFind(g, c.uid)) return;
      const allies = g.players[c.owner].board.filter((other) => other && other.uid !== c.uid);
      if (c.id === id(37) && allies.some((other) => hexHasType(other, "Cat")))
        hexElderGrant(g, c, "sprint", 1, 1000000000);
      if (c.id === id(43)) c.sacrificeAtEnd = g.turn;
      if (c.id === id(47)) {
        if (allies.some((other) => hexHasType(other, "Cat")))
          c.attackBonus = (c.attackBonus || 0) + 2;
        if (allies.some((other) => hexHasType(other, "Fish"))) hexShield(g, c, 2);
      }
      if (c.id === id(39))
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
    };
    hexArcanaOptions = function (g, p, c) {
      if (!active(g)) return old.options(g, p, c);
      if ([41, 52, 53, 55].some((n) => c.id === id(n)))
        return units(g, (unit) => c.id !== id(41) || hexHasType(unit, "Cat")).map((unit) => ({
          target: unit.uid,
          label: hexName(unit),
        }));
      if (c.id === id(50)) return [{ label: "Both players draw a new hand" }];
      return old.options(g, p, c);
    };
    hexArcanaSpell = function (g, p, c, option) {
      if (!active(g)) return old.spell(g, p, c, option);
      if (c.id === id(50)) {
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
      if ([41, 52, 53, 55].some((n) => c.id === id(n))) {
        if (!target) return;
        hexAffect(
          g,
          p,
          target,
          () => {
            if (c.id === id(41)) {
              hexBuff(g, target, hexStats(g, target).attack);
              target.townCatnipDue = g.turn;
            }
            if (c.id === id(52)) hexShield(g, target, 1);
            if (c.id === id(53)) {
              addStack(g, target, "hearty");
              hexShield(g, target, target.itemStacks.hearty);
            }
            if (c.id === id(55))
              hexElderGrant(g, target, "stalwart", g.townSpells?.count || 1, g.turn);
          },
          true,
          c,
          false,
        );
        return;
      }
      return old.spell(g, p, c, option);
    };
    hexDamageBatch = function (g, hits) {
      if (!active(g)) return old.damage(g, hits);
      const split = hits.flatMap((hit) => {
        const target = hexFind(g, hit.target);
        const back =
          target &&
          target.slot < hexColumns(g) &&
          g.players[target.owner].board[target.slot + hexColumns(g)];
        if (target && back && gear(target).some((c) => c.id === id(51)) && !hit.townSplit) {
          const amount = Math.floor(hit.amount / 2);
          return [
            { ...hit, amount, townSplit: true },
            { ...hit, amount, target: back.uid, townSplit: true },
          ];
        }
        return [hit];
      });
      const events = old.damage(g, split);
      if (g.winner === null)
        for (const event of events)
          if (event.combat && event.source?.id === id(42) && event.actual > 0)
            chooseUnit(g, event.source.owner, event.source, "heal", { amount: event.actual });
      return events;
    };
    hexDeaths = function (g, noLoss = []) {
      if (!active(g)) return old.deaths(g, noLoss);
      const sources = new Map(
        hexAll(g).map((c) => [c.uid, { ...c, itemGear: [...(c.itemGear || [])] }]),
      );
      const dead = old.deaths(g, noLoss);
      emptyGrave(g);
      for (const c of dead) {
        for (const tomb of trinkets(g, c.owner, 44)) addStack(g, tomb, "rip");
        const source = sources.get(c.lastSource);
        if (source && source.owner !== c.owner && g.winner === null)
          for (const tool of gear(source).filter((equipment) => equipment.id === id(46))) {
            const live = hexFind(g, source.uid) || source;
            shovel(g, live, tool);
          }
      }
      return dead;
    };
    hexActiveOptions = function (g, p) {
      const result = old.actions(g, p);
      if (
        !active(g) ||
        g.active !== p ||
        !["pre", "post"].includes(g.phase) ||
        g.stack.length ||
        g.choice ||
        g.winner !== null
      )
        return result;
      for (const c of trinkets(g, p, 44).filter((card) => (card.itemStacks?.rip || 0) >= 3))
        result.push({
          label: "Tombstone · draw a card",
          preview: c.id,
          task: task(p, "tombstone", { source: c.uid }),
        });
      return result;
    };
    hexExecuteTask = function (g, j) {
      if (!active(g)) return old.execute(g, j);
      const hadGrave = g.field?.id === id(45);
      const p = j.owner,
        pl = g.players[p];
      try {
        if (j.kind === "play" && hexType(j.card, "Spell")) {
          if (j.card.townCountedTurn !== g.turn) recordSpell(g, p, j.card);
          const target = hexFind(g, j.option?.target);
          const trees =
            target && target.owner !== p && hexHasType(target, "Cat")
              ? trinkets(g, target.owner, 40).filter((c) => (c.itemStacks?.scratch || 0) > 0)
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
            for (const pole of gear(c).filter((equipment) => equipment.id === id(48)))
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
            if (source?.id === id(40) && (source.itemStacks?.scratch || 0) > 0) {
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
        const result = old.execute(g, j);
        if (recycled?.itemRecycled && !pl.discard.some((c) => c.uid === recycled.uid))
          for (const cat of pl.board.filter((c) => c?.id === id(36))) {
            cat.attackBonus = (cat.attackBonus || 0) + 1;
            hexVisualEvent(g, "status", { ...hexVisualCard(cat), text: "+1 ATK", positive: true });
          }
        if (
          j.kind === "play" &&
          j.card.id === id(40) &&
          pl.artifacts.some((c) => c?.uid === j.card.uid)
        )
          j.card.itemStacks = { scratch: 3 };
        return result;
      } finally {
        emptyGrave(g, hadGrave);
      }
    };
    hexResetInstance = function (c) {
      old.reset(c);
      for (const key of ["itemStacks", "townCatnipDue", "townWardGear", "townCountedTurn"])
        delete c[key];
    };
    hexArcanaBotScore = function (g, p, c, option) {
      if (!active(g)) return old.bot(g, p, c, option);
      const target = hexFind(g, option?.target);
      if ([41, 52, 53, 55].some((n) => c.id === id(n)))
        return target
          ? (target.owner === p ? 1 : -1) * (c.id === id(41) ? hexStats(g, target).attack : 4)
          : -100;
      if (c.id === id(50))
        return g.players[p].hand.length < 3 && g.players[p].deck.length >= 5 ? 8 : -6;
      return old.bot(g, p, c, option);
    };
    hexBotChoiceScore = function (g, option) {
      const j = option.task;
      if (!active(g) || j?.kind !== "town") return old.choice(g, option);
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
      return old.choice(g, option);
    };
    const base = Hex;
    globalThis.Hex = {
      ...base,
      dispatch(command) {
        const result = base.dispatch(command);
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
      },
    };
  }
  return { install, addStack, emptyGrave };
})();
