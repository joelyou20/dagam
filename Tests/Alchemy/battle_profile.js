"use strict";
globalThis.AlchemyBattleTests = (() => {
  let checks = 0;
  const coverage = new Set();
  const assert = (value, text) => {
    if (!value) throw Error(text);
    checks++;
  };
  const id = (n) => "IT-" + String(n).padStart(3, "0");
  function fresh() {
    const g = hexNewGame(Hex.starter, Hex.starter, 42, { context: { alchemy: true } });
    Object.assign(g, {
      turn: 5,
      phase: "pre",
      active: 0,
      tasks: [],
      stack: [],
      choice: null,
      attacks: [],
      winner: null,
    });
    for (const p of g.players)
      Object.assign(p, {
        hand: [],
        deck: [],
        board: Array(6).fill(null),
        artifacts: [null, null],
        discard: [],
        losses: 0,
        turns: 3,
      });
    return g;
  }
  function card(g, n, p = 0) {
    coverage.add(n);
    return { id: id(n), owner: p, originalOwner: p, uid: "item-test-" + ++g.serial, spent: {} };
  }
  function unit(g, n, p = 0, slot = 0) {
    const c = card(g, n, p),
      d = HEX_CARD[c.id];
    Object.assign(c, {
      slot,
      hp: d.hp,
      maxHp: d.hp,
      mods: [],
      attackBonus: 0,
      shield: 0,
      playedTurn: 0,
      playedOwnerTurn: 0,
    });
    g.players[p].board[slot] = c;
    hexRefresh(g);
    return c;
  }
  function settle(g) {
    for (let n = 0; n < 200; n++) {
      if (g.choice) hexChoose(g, g.choice.player, 0);
      else if (g.stack.length) hexPass(g, g.stack.at(-1).priority);
      else if (g.tasks.length) hexPump(g);
      else return;
    }
    throw Error("Effects did not settle");
  }
  function cast(g, n, target, p = 0, extra = {}) {
    const c = card(g, n, p);
    hexArcanaSpell(g, p, c, { target: target?.uid, ...extra });
    settle(g);
    return c;
  }
  function regressions() {
    assert(
      Hex.dispatch({ op: "catalog" }).cards.length === 21,
      "Exactly the new 21 cards are active",
    );
    {
      const g = fresh(),
        a = unit(g, 5),
        b = unit(g, 6, 1);
      b.hp = 3;
      const rock = card(g, 1);
      assert(
        hexArcanaOptions(g, 0, rock).every((o) => o.target !== a.uid),
        "Rock only targets enemies",
      );
      cast(g, 1, b);
      assert(b.hp === 2, "Rock deals one");
      cast(g, 2, b);
      assert(b.hp === 3, "Carrot heals one");
      const before = hexStats(g, a).attack;
      cast(g, 11, a);
      assert(hexStats(g, a).attack === before + 1, "Wheat grants attack");
      g.turn++;
      assert(hexStats(g, a).attack === before, "Wheat expires at turn end");
      a.eq = card(g, 15);
      assert(hexStats(g, a).attack === before + 2, "Mattock grants two attack");
    }
    {
      const g = fresh(),
        flower = card(g, 3),
        top = card(g, 1),
        bottom = card(g, 2);
      g.players[0].artifacts[0] = flower;
      g.players[0].deck = [top, bottom];
      hexStartEffect(g, flower);
      assert(g.choice.options.length === 2, "Flower gives a real top/bottom decision");
      hexChoose(g, 0, 1);
      settle(g);
      assert(g.players[0].deck[1].uid === top.uid, "Flower puts only top card on bottom");
    }
    {
      const g = fresh(),
        target = unit(g, 6),
        lily = unit(g, 4, 0, 1);
      target.hp = 1;
      target.stunUntil = 99;
      target.burn = { due: 4 };
      target.scars = 1;
      target.mods.push({ attack: -2, until: 99 });
      target.itemSleep = { until: 9 };
      hexEntry(g, lily);
      const index = g.choice.options.findIndex((o) => o.task.target === target.uid);
      hexChoose(g, 0, index);
      settle(g);
      assert(target.hp === 3, "Lily heals fully after removing scars");
      assert(
        !target.stunUntil && !target.burn && !target.itemSleep && hexStats(g, target).attack === 3,
        "Lily clears negative statuses and penalties",
      );
    }
    {
      const g = fresh(),
        carp = unit(g, 5);
      hexEntry(g, carp);
      assert(carp.shield === 0, "Carp does not trigger on its own entry");
      const enemyCarp = unit(g, 5, 1, 0);
      hexEntry(g, enemyCarp);
      assert(
        carp.shield === 0 && enemyCarp.shield === 0,
        "An enemy Carp entry benefits neither itself nor our Carp",
      );
      const enemySturgeon = unit(g, 6, 1, 1);
      hexEntry(g, enemySturgeon);
      assert(
        carp.shield === 0 && enemyCarp.shield === 3,
        "Fish entries trigger only the friendly side's other Carp",
      );
      const secondCarp = unit(g, 5, 0, 2);
      hexEntry(g, secondCarp);
      assert(
        carp.shield === 1 && secondCarp.shield === 0,
        "A second friendly Carp shields the existing Carp only",
      );
      const sturgeon = unit(g, 6, 0, 1),
        back = unit(g, 9, 0, 3);
      hexEntry(g, back);
      assert(carp.shield === 1, "Playing a non-Fish grants no Carp shield");
      hexEntry(g, sturgeon);
      assert(
        carp.shield === 4 && secondCarp.shield === 3 && sturgeon.shield === 2,
        "Sturgeon shields the front and triggers the other friendly Carp",
      );
      assert(back.shield === 0, "Sturgeon does not shield back rank");
    }
    {
      const g = fresh(),
        birch = unit(g, 7),
        back = unit(g, 9, 0, 3),
        oak = unit(g, 8, 0, 1);
      assert(hexStats(g, back).attack === 4, "Birch supports slot behind it");
      g.players[0].board[0] = null;
      assert(hexStats(g, back).attack === 3, "Birch bonus ends when it leaves");
      assert(oak.hp === 6 && hexStats(g, oak).attack === 0, "Oak has its authored stats");
      back.playedTurn = g.turn;
      assert(hexReady(g, back), "Squirrel has Sprint");
      assert(birch.hp === 4, "Birch has four HP");
    }
    {
      const g = fresh(),
        target = unit(g, 8);
      target.hp = 2;
      g.players[0].artifacts = [card(g, 10), card(g, 12)];
      g.players[0].deck = [card(g, 1), card(g, 2)];
      hexDraw(g, 0, 2);
      settle(g);
      assert(target.hp === 4, "Carrot Seeds heals for each actual draw");
      assert(hexStats(g, target).attack === 2, "Wheat Seeds buffs for each actual draw");
      g.turn++;
      assert(hexStats(g, target).attack === 0, "Seed attack buffs expire");
    }
    {
      const g = fresh(),
        crate = unit(g, 13);
      g.players[0].deck = [card(g, 1), card(g, 2)];
      hexDamage(g, [{ target: crate.uid, amount: 1 }]);
      settle(g);
      assert(g.players[0].hand.length === 2, "Destroyed Crate draws two cards");
      assert(g.players[0].losses === 1, "Crate still counts toward defeat");
    }
    {
      const g = fresh(),
        target = unit(g, 6, 1);
      cast(g, 14, target);
      Hex.dispatch({ op: "load", game: g });
      const sleep = Hex.dispatch({ op: "view" }).state.players[1].board[0].statuses.find(
        (s) => s.id === "sleep",
      );
      assert(
        sleep.value === 2,
        "Sleep shows two turns immediately, including before the owner's next turn",
      );
      g.active = 1;
      g.players[1].turns = 4;
      assert(!hexReady(g, target), "Sleep blocks first owner turn");
      g.players[1].turns = 5;
      assert(!hexReady(g, target), "Sleep blocks second owner turn");
      g.players[1].turns = 6;
      assert(hexReady(g, target), "Sleep ends after two owner turns");
      g.active = 0;
      g.players[1].turns = 3;
      cast(g, 14, target);
      hexDamage(g, [{ target: target.uid, amount: 1 }]);
      assert(!target.itemSleep, "HP damage wakes Sleep");
    }
    {
      const g = fresh(),
        insect = unit(g, 19),
        worm = unit(g, 18, 0, 1);
      g.field = card(g, 16);
      assert(hexStats(g, insect).attack === 3, "Soil buffs Insects");
      assert(hexStats(g, worm).attack === 1, "Crawler is not automatically an Insect");
      g.players[0].deck = [card(g, 1)];
      hexEntry(g, insect);
      assert(g.players[0].hand.length === 1, "Butterfly draws on play");
    }
    {
      const g = fresh();
      cast(g, 17, null, 0, { side: 1, slot: 0 });
      assert(g.itemPlates[1][0], "Pressure Plate is saved on an empty slot");
      const victim = unit(g, 6, 1);
      assert(!hexFind(g, victim.uid) && g.players[1].losses === 1, "Plate deals ten on entry");
      const moving = unit(g, 6, 1, 1);
      g.players[1].board[1] = null;
      g.players[1].board[0] = moving;
      moving.slot = 0;
      hexRefresh(g);
      assert(!hexFind(g, moving.uid), "Moving onto the same persistent Plate also triggers it");
    }
    {
      const g = fresh(),
        worm = unit(g, 18),
        fish = card(g, 6);
      g.players[0].discard = [fish];
      const options = hexActiveOptions(g, 0);
      const index = options.findIndex((o) => o.task.op === "worm");
      assert(index >= 0, "Worm exposes its sacrifice ability");
      hexActivate(g, 0, index);
      settle(g);
      assert(!hexFind(g, worm.uid) && g.players[0].losses === 1, "Worm pays its sacrifice cost");
      assert(
        g.players[0].hand.some((c) => c.uid === fish.uid),
        "Worm returns a Fish from your discard",
      );
    }
    {
      const g = fresh(),
        sprite = unit(g, 20);
      assert(
        hexStats(g, sprite).attack === 1 && sprite.shield === 0,
        "Lily Sprite never counts itself",
      );
      unit(g, 4, 1, 0);
      hexRefresh(g);
      assert(
        hexStats(g, sprite).attack === 1 && sprite.shield === 0,
        "Enemy Flower units grant no bonus",
      );
      g.players[0].artifacts[0] = card(g, 3);
      hexRefresh(g);
      assert(
        hexStats(g, sprite).attack === 1 && sprite.shield === 0,
        "The Flower Trinket is not a Flower unit",
      );
      const flower = unit(g, 4, 0, 1);
      hexRefresh(g);
      assert(
        hexStats(g, sprite).attack === 2 && sprite.shield === 1,
        "One other friendly Flower grants exactly one Attack and Shield",
      );
      hexDamage(g, [{ target: sprite.uid, amount: 1 }]);
      hexRefresh(g);
      assert(sprite.shield === 0, "Flower shield is not replenished by refresh");
      g.players[0].board[1] = null;
      hexRefresh(g);
      assert(
        hexStats(g, sprite).attack === 1 && sprite.shield === 0,
        "Leaving friendly Flowers remove their aura contribution",
      );
      assert(flower.hp === 2, "Lily stats remain independent");
    }
    {
      const g = fresh(),
        crow = unit(g, 21),
        front = unit(g, 5, 1),
        back = unit(g, 6, 1, 3);
      g.players[0].discard = [card(g, 8), card(g, 13), card(g, 1)];
      assert(hexStats(g, crow).attack === 3, "Crow counts only discarded Units");
      assert(
        hexLegalTargets(g, crow).some((c) => c.uid === back.uid),
        "Aerial reaches the back rank",
      );
      assert(
        !hexLegalTargets(g, front).some((c) => c.uid === crow.uid),
        "Ground units cannot attack Aerial",
      );
    }
    assert(coverage.size === 21, "Every current card is represented");
    return { checks, cards: [...coverage].sort((a, b) => a - b) };
  }
  function match(seed) {
    Hex.dispatch({ op: "new", seed });
    const g = Hex.dispatch({ op: "save" }).game;
    hexCallCoin(g, "heads");
    hexChooseFirst(g, g.coin.winner);
    hexKeep(g);
    const seen = new Set();
    for (let steps = 0; steps < 1400 && g.winner === null; steps++) {
      for (const p of g.players)
        for (const c of [...p.hand, ...p.board, ...p.discard].filter(Boolean)) seen.add(c.id);
      const side = g.choice?.player ?? g.stack.at(-1)?.priority ?? g.active;
      if (!hexAscendedStep(g, side)) throw Error("AI stalled in " + g.phase);
      if (steps === 1399) throw Error("Match exceeded step limit");
    }
    assert(g.winner !== null, "Practice reaches a result");
    return { seed, winner: g.winner, turn: g.turn, seen: [...seen] };
  }
  function displayFixture() {
    const g = fresh();
    const a = unit(g, 5),
      b = unit(g, 7, 0, 1),
      c = unit(g, 20, 0, 3);
    unit(g, 4, 0, 4);
    unit(g, 21, 0, 5);
    unit(g, 6, 1, 0);
    unit(g, 8, 1, 1);
    unit(g, 13, 1, 2);
    unit(g, 9, 1, 3);
    unit(g, 19, 1, 4);
    unit(g, 18, 1, 5);
    a.eq = card(g, 15);
    b.itemSleep = { until: 4 };
    g.field = card(g, 16);
    g.players[0].artifacts = [card(g, 10), card(g, 12)];
    g.players[1].artifacts = [card(g, 3, 1), null];
    g.players[0].hand = [1, 2, 11, 14, 17].map((n) => card(g, n));
    g.itemPlates = [
      [null, null, { owner: 0, source: card(g, 17) }, null, null, null],
      Array(6).fill(null),
    ];
    hexRefresh(g);
    Hex.dispatch({ op: "load", game: g });
    return { ok: true, sprite: c.uid };
  }
  return { regressions, match, displayFixture };
})();
