"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root = path.resolve(__dirname, "../../..");
const source = (name) =>
  fs.readFileSync(path.join(root, "Resources/Hex/Engine", name + ".js"), "utf8");
const catalog = JSON.parse(
  fs.readFileSync(path.join(root, "Resources/Alchemy/catalog.json")),
).cards;
const starter = JSON.parse(
  fs.readFileSync(path.join(root, "Resources/Hex/item_starter_deck.json")),
);
const clone = (value) => JSON.parse(JSON.stringify(value));
let checks = 0;
function context(cards = catalog, deck = starter) {
  const engine = vm.createContext({ console });
  for (const name of [
    "battle",
    "alchemy-training",
    "item-expansion",
    "town-expansion",
    "shore-expansion",
  ])
    vm.runInContext(source(name), engine, { filename: name + ".js" });
  engine.cards = clone(cards);
  engine.starter = clone(deck);
  vm.runInContext("HexAlchemy.install(cards,starter)", engine);
  return engine;
}
function run(engine, script) {
  return vm.runInContext(script, engine);
}
const engine = context();
run(engine, "Hex.dispatch({op:'new',seed:42})");
const saved = clone(run(engine, "Hex.dispatch({op:'save'}).game"));
for (const mutate of [
  (g) => {
    const c = g.players[0].deck.find((card) => card.card_type !== "Spell");
    Object.assign(c, { owner: 99, slot: 0, hp: 2, maxHp: 2, mods: [] });
    g.players[0].deck = g.players[0].deck.filter((card) => card !== c);
    g.players[0].board[0] = c;
  },
  (g) => {
    g.players[0].deck[1].uid = g.players[0].deck[0].uid;
  },
  (g) => {
    g.players[0].deck[0].eq = clone(g.players[0].deck[1]);
  },
  (g) => {
    g.stack = [{ priority: 99, job: { kind: "noop" } }];
  },
  (g) => {
    g.tasks = [{ kind: "draw", owner: 99 }];
  },
  (g) => {
    g.choice = { player: 99, label: "Bad choice", options: [] };
  },
  (g) => {
    g.field = { id: "missing", uid: "bad-field", owner: 0 };
  },
  (g) => {
    g.players[0].losses = -1;
  },
  (g) => {
    g.players[0].board[0] = {
      ...g.players[0].deck.pop(),
      owner: 0,
      slot: 5,
      hp: 2,
      maxHp: 2,
      mods: [],
    };
  },
  (g) => {
    g.players[0].board[0] = {
      ...g.players[0].deck.pop(),
      owner: 0,
      slot: 0,
      hp: 2,
      maxHp: 2,
      mods: [null],
    };
  },
]) {
  const candidate = clone(saved);
  mutate(candidate);
  engine.candidate = candidate;
  assert.throws(() => run(engine, "Hex.dispatch({op:'load',game:candidate})"));
  assert.equal(
    JSON.stringify(run(engine, "Hex.dispatch({op:'save'}).game")),
    JSON.stringify(saved),
  );
  assert.equal(run(engine, "Hex.dispatch({op:'view'}).state.phase"), "coin");
  checks += 3;
}
// Explicit priorities must win over registration order, and duplicate handlers fail.
run(
  engine,
  `HexRuleHooks.register('order-high','gearCapacity',200,(next,g)=>next(g)+'H');
HexRuleHooks.register('order-low','gearCapacity',100,(next,g)=>next(g)+'L');`,
);
assert.equal(run(engine, "HexRuleHooks.invoke('gearCapacity',[{}])"), "0LH");
assert.throws(() => run(engine, "HexRuleHooks.register('order-low','gearCapacity',100,()=>0)"));
assert.throws(() => run(engine, "HexRuleHooks.register('typo','missingHook',1,()=>0)"));
checks += 3;
// More than 79 cards are accepted when their behaviors are registered.
const extra = {
  ...catalog[7],
  id: "TEST-VANILLA",
  number: 900,
  name: "A new tree",
  battle_behavior: "vanilla",
};
const expanded = context([...catalog, extra]);
assert.equal(run(expanded, "Hex.dispatch({op:'catalog'}).cards.length"), catalog.length + 1);
checks++;
const unknown = clone(catalog);
unknown[0].battle_behavior = "not-implemented";
assert.throws(() => context(unknown), /Unsupported battle behavior/);
checks++;
// Behavior identity is independent of numeric card IDs.
const renamed = clone(catalog);
renamed[0].id = "TEST-ROCK";
const remapped = context(
  renamed,
  starter.map((id) => (id === catalog[0].id ? "TEST-ROCK" : id)),
);
assert.equal(run(remapped, "HexItemContent.cardId('rock')"), "TEST-ROCK");
assert.equal(run(remapped, "Hex.dispatch({op:'catalog'}).cards.some(c=>c.id==='TEST-ROCK')"), true);
checks += 2;
// Multiple authored cards may reuse one behavior without adding an ID branch.
const alias = { ...catalog[0], id: "TEST-ROCK-ALIAS", number: 901, name: "Another rock" };
const reused = context([...catalog, alias]);
assert.equal(
  run(
    reused,
    `(() => {
  const g = hexNewGame(Hex.starter, Hex.starter, 4, {context:{alchemy:true}});
  g.phase='pre';g.turn=3;g.active=0;
  const target={id:'IT-005',uid:'behavior-target',owner:1,originalOwner:1,slot:0,hp:3,maxHp:3,mods:[],spent:{},shield:0};
  g.players[1].board[0]=target;
  hexArcanaSpell(g,0,{id:'TEST-ROCK-ALIAS',uid:'behavior-spell',owner:0},{target:target.uid});
  return target.hp;
})()`,
  ),
  2,
);
checks++;
console.log("Rule boundary, transactional load, hook order and catalog checks passed:", checks);
